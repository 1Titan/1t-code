import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../app/bootstrap.dart';
import '../config/settings.dart';
import '../core/events.dart';
import '../providers/mock.dart';

class HeadlessResult {
  final int exitCode;
  final String sessionId;
  final String text;
  final String? error;
  final bool timedOut;
  const HeadlessResult({
    required this.exitCode,
    required this.sessionId,
    required this.text,
    this.error,
    this.timedOut = false,
  });
}

/// 非交互执行：复用同一引擎与事件流。
/// outputFormat: text | json | stream-json
/// 退出码：0 成功；1 错误；2 需要审批（非交互下被拒绝）；3 超时。
Future<HeadlessResult> runHeadless({
  required String cwd,
  required String prompt,
  String outputFormat = 'text',
  PermissionMode? mode,
  int? maxTurns,
  String? model,
  String? provider,
  String? resume,
  Settings? settings,
  MockProvider? mock,
  IOSink? out,
  IOSink? err,
  bool loadMcp = true,
  Duration? timeout,
}) async {
  final stdoutSink = out ?? stdout;
  final stderrSink = err ?? stderr;
  var s = settings ?? await Settings.load(cwd);
  if (provider != null) s = s.copyWith(provider: provider);
  if (mode != null) s = s.copyWith(permissionMode: mode);

  final AppBundle bundle;
  try {
    bundle = await bootstrap(
      cwd: cwd,
      settings: s,
      mock: mock,
      resumeSessionId: resume,
      modelOverride: model,
      modeOverride: mode,
      maxTurnsOverride: maxTurns,
      loadMcp: loadMcp,
      onStatus: (m) => stderrSink.writeln('[1t] $m'),
    );
  } on Object catch (e) {
    stderrSink.writeln('[1t] 启动失败：$e');
    return HeadlessResult(exitCode: 1, sessionId: '', text: '', error: '$e');
  }

  final engine = bundle.engine;
  final textBuf = StringBuffer();
  final collected = <Map<String, dynamic>>[];
  // 补发监听建立前已经发生的事件（如 session_started）
  for (final e in engine.history) {
    if (outputFormat == 'stream-json') {
      stdoutSink.writeln(e.toJsonLine());
    } else {
      collected.add(e.toJson());
    }
  }
  var permissionDenied = false;
  var sawError = false;
  String? lastError;

  final sub = engine.events.listen((e) {
    if (outputFormat == 'stream-json') {
      stdoutSink.writeln(e.toJsonLine());
    } else {
      collected.add(e.toJson());
    }
    switch (e.type) {
      case EventTypes.permissionRequested:
        // 非交互模式无法确认：默认拒绝并继续
        permissionDenied = true;
        engine.answerPermission(false);
      case EventTypes.assistantMessage:
        final blocks = (e.data['blocks'] as List?) ?? const [];
        for (final b in blocks.whereType<Map>()) {
          if (b['type'] == 'text') {
            final t = b['text'] as String? ?? '';
            textBuf.writeln(t);
            if (outputFormat == 'text') stdoutSink.writeln(t);
          }
        }
      case EventTypes.error:
        sawError = true;
        lastError = e.data['message'] as String?;
        stderrSink.writeln('[1t] 错误：${e.data['message']}');
      case EventTypes.info:
        if (outputFormat == 'text') stderrSink.writeln('[1t] ${e.data['message']}');
      case EventTypes.toolCall:
        if (outputFormat == 'text') {
          stderrSink.writeln('[工具] ${e.data['name']} ${_short(e.data['input'])}');
        }
      case EventTypes.toolResult:
        if (outputFormat == 'text' && e.data['isError'] == true) {
          stderrSink.writeln('[工具失败] ${e.data['name']}: ${_short(e.data['content'])}');
        }
      case EventTypes.cancelled:
        if (outputFormat == 'text') stderrSink.writeln('[1t] 已取消');
    }
  });

  var timedOut = false;
  Timer? timer;
  if (timeout != null) {
    timer = Timer(timeout, () {
      timedOut = true;
      engine.cancel();
    });
  }
  try {
    await engine.submit(prompt);
  } on Object catch (e) {
    sawError = true;
    lastError = '$e';
    stderrSink.writeln('[1t] 执行异常：$e');
  } finally {
    timer?.cancel();
  }
  await Future<void>.delayed(const Duration(milliseconds: 20));
  await sub.cancel();
  if (timedOut) {
    stderrSink.writeln('[1t] 超时：达到 ${timeout!.inSeconds} 秒上限，已取消');
  }

  final state = engine.state;
  final resultText = textBuf.toString().trim();

  if (outputFormat == 'json') {
    stdoutSink.writeln(jsonEncode({
      'session_id': state.sessionId,
      'result': resultText,
      'is_error': sawError,
      'error': lastError,
      'permission_denied': permissionDenied,
      'timed_out': timedOut,
      'usage': state.usage.toJson(),
      'cost': state.cost,
      'events': collected,
    }));
  } else if (outputFormat == 'text') {
    stderrSink.writeln('[1t] 会话 ${state.sessionId} · ${state.usage.total} tokens · \$${state.cost.toStringAsFixed(4)}');
  }

  await bundle.dispose();
  final code = timedOut
      ? 3
      : (sawError && resultText.isEmpty ? 1 : (permissionDenied && resultText.isEmpty ? 2 : (sawError ? 1 : 0)));
  return HeadlessResult(
    exitCode: code,
    sessionId: state.sessionId,
    text: resultText,
    error: lastError,
    timedOut: timedOut,
  );
}

String _short(Object? v) {
  final s = v.toString().replaceAll('\n', ' ');
  return s.length > 100 ? '${s.substring(0, 100)}...' : s;
}

/// 为 headless 演示与测试构造一个简单的回显脚本。
MockProvider echoMock(String prompt) => MockProvider([
      MockTurn(text: '收到：$prompt'),
    ]);
