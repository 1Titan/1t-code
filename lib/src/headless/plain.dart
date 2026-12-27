import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../app/bootstrap.dart';
import '../config/settings.dart';
import '../core/events.dart';
import '../extensions/skill_commands.dart';
import '../providers/mock.dart';

/// `--plain` 线性 REPL：无光标控制、无备用屏，适合受限终端、读屏与重定向。
/// 从 stdin 按行读取输入，按行输出事件文本；权限询问在终端读取 y/n。
Future<int> runPlainRepl({
  required String cwd,
  Settings? settings,
  MockProvider? mock,
  String? resumeSessionId,
  String? modelOverride,
  PermissionMode? modeOverride,
  int? maxTurnsOverride,
  bool loadMcp = true,
  Stream<String>? input,
  IOSink? output,
  IOSink? errorOutput,
  bool interactive = true,
}) async {
  final out = output ?? stdout;
  final err = errorOutput ?? stderr;
  final s = settings ?? await Settings.load(cwd);
  final bundle = await bootstrap(
    cwd: cwd,
    settings: s,
    mock: mock,
    resumeSessionId: resumeSessionId,
    modelOverride: modelOverride,
    modeOverride: modeOverride,
    maxTurnsOverride: maxTurnsOverride,
    loadMcp: loadMcp,
    onStatus: (m) => err.writeln('[1t] $m'),
  );
  final engine = bundle.engine;
  final skillCommands = await discoverSkillCommands(cwd);
  out.writeln('1t-code ${bundle.settings.effectiveModel} · plain 模式（输入 /help 查看命令，/quit 退出）');
  final pendingPermission = <String, Map<String, dynamic>>{};
  final sub = engine.events.listen((e) {
    switch (e.type) {
      case EventTypes.assistantDelta:
        out.write(e.data['text'] ?? '');
      case EventTypes.assistantMessage:
        out.writeln();
      case EventTypes.toolCall:
        err.writeln('[工具] ${e.data['name']} ${_short(e.data['input'])}');
      case EventTypes.toolResult:
        if (e.data['isError'] == true) err.writeln('[工具失败] ${e.data['name']}: ${_short(e.data['content'])}');
      case EventTypes.permissionRequested:
        pendingPermission[e.data['id'] as String? ?? ''] = e.data;
        err.writeln('[需要确认] ${e.data['tool']} → ${e.data['target']}（${e.data['reason']}）');
        if (!interactive) {
          engine.answerPermission(false, id: e.data['id'] as String?);
        } else {
          err.write('允许吗？[y/N] ');
        }
      case EventTypes.error:
        err.writeln('[错误] ${e.data['message']}');
      case EventTypes.info:
        err.writeln('[1t] ${e.data['message']}');
      case EventTypes.taskStarted:
        err.writeln('[后台任务] ${e.data['id']} 已启动：${e.data['command']}');
      case EventTypes.taskCompleted:
        err.writeln('[后台任务] ${e.data['id']} 结束（退出码 ${e.data['exitCode']}）');
      case EventTypes.cancelled:
        err.writeln('[已取消]');
      default:
        break;
    }
  });

  final lines = input ?? stdin.transform(utf8.decoder).transform(const LineSplitter());
  await for (final line in lines) {
    final text = line.trim();
    if (text.isEmpty) continue;
    if (pendingPermission.isNotEmpty && interactive) {
      final id = pendingPermission.keys.last;
      final allow = text.toLowerCase() == 'y' || text.toLowerCase() == 'yes';
      pendingPermission.remove(id);
      engine.answerPermission(allow, id: id);
      continue;
    }
    if (text == '/quit' || text == '/exit') break;
    if (text == '/help') {
      out.writeln('命令：/help /model [name] /mode [mode] /compact /context /cost /quit');
      continue;
    }
    if (text == '/mode') {
      out.writeln('当前权限模式：${engine.state.mode.label}');
      continue;
    }
    if (text.startsWith('/mode ')) {
      final arg = text.substring(6).trim().toLowerCase();
      PermissionMode? target;
      for (final m in PermissionMode.values) {
        if (m.label.toLowerCase() == arg) target = m;
      }
      if (target != null) {
        await engine.setMode(target);
        out.writeln('已切换权限模式：${target.label}');
      } else {
        err.writeln('未知模式：$arg');
      }
      continue;
    }
    if (text.startsWith('/model ')) {
      final m = text.substring(7).trim();
      await engine.setModel(m);
      out.writeln('已切换模型：$m');
      continue;
    }
    if (text == '/cost') {
      out.writeln('用量：${engine.state.usage.total} tokens，估算费用 \$${engine.state.cost.toStringAsFixed(4)}');
      continue;
    }
    if (text == '/compact') {
      try {
        await engine.compact();
      } on Object catch (e) {
        err.writeln('压缩失败：$e');
      }
      continue;
    }
    if (text.startsWith('/')) {
      final space = text.indexOf(' ');
      final cmd = space < 0 ? text : text.substring(0, space);
      final args = space < 0 ? '' : text.substring(space + 1);
      final skill = skillCommands[cmd.substring(1)];
      if (skill != null) {
        await engine.submit(skill.composeMessage(args));
        out.writeln();
        continue;
      }
    }
    await engine.submit(text);
    out.writeln();
  }
  await sub.cancel();
  await bundle.dispose();
  return 0;
}

String _short(Object? v) {
  final s = v.toString().replaceAll('\n', ' ');
  return s.length > 100 ? '${s.substring(0, 100)}...' : s;
}
