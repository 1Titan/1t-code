import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../config/settings.dart';

class HookOutcome {
  final bool blocked;
  final String? reason;
  final String? context;
  const HookOutcome({this.blocked = false, this.reason, this.context});
  static const pass = HookOutcome();
}

/// Hooks 生命周期点。
abstract final class HookEvents {
  static const sessionStart = 'SessionStart';
  static const userPromptSubmit = 'UserPromptSubmit';
  static const preToolUse = 'PreToolUse';
  static const postToolUse = 'PostToolUse';
  static const stop = 'Stop';
  static const subagentStop = 'SubagentStop';
  static const preCompact = 'PreCompact';
  static const notification = 'Notification';
}

/// 通过外部 shell 命令执行 hooks：stdin 传入 JSON，stdout 读取 JSON 决策。
class HookRunner {
  final Settings settings;
  final String cwd;
  HookRunner(this.settings, this.cwd);

  List<HookConfig> _hooksFor(String event) => settings.hooksFor(event);

  Future<HookOutcome> run(String event, Map<String, dynamic> payload) async {
    final hooks = _hooksFor(event);
    if (hooks.isEmpty) return HookOutcome.pass;
    final combinedContext = StringBuffer();
    for (final hook in hooks) {
      if (hook.command.trim().isEmpty) continue;
      final outcome = await _runOne(hook, event, payload);
      if (outcome.blocked) return outcome;
      if (outcome.context != null) combinedContext.writeln(outcome.context);
    }
    return HookOutcome(context: combinedContext.isEmpty ? null : combinedContext.toString().trimRight());
  }

  Future<HookOutcome> _runOne(HookConfig hook, String event, Map<String, dynamic> payload) async {
    final Process process;
    try {
      if (Platform.isWindows) {
        // Windows：把命令拆成可执行文件 + 参数，再交给 runInShell（cmd.exe /c）执行，
        // 避免 Dart 对整串命令里的引号做反斜杠转义而被 cmd 原样当成字符。
        final parts = splitWindowsCommand(hook.command.trim());
        if (parts.isEmpty) return HookOutcome.pass;
        process = await Process.start(parts.first, parts.sublist(1), workingDirectory: cwd, runInShell: true);
      } else {
        process = await Process.start('/bin/sh', ['-c', hook.command], workingDirectory: cwd, runInShell: false);
      }
    } on ProcessException catch (e) {
      return hook.blockOnError ? HookOutcome(blocked: true, reason: 'hook 启动失败：${e.message}') : HookOutcome.pass;
    }
    process.stdin.add(utf8.encode(jsonEncode({'hook_event_name': event, 'cwd': cwd, ...payload})));
    try {
      await process.stdin.close();
    } on SocketException {
      // 进程可能已退出
    } on IOException {
    }
    final stdoutF = process.stdout.transform(const Utf8Decoder(allowMalformed: true)).join();
    final stderrF = process.stderr.transform(const Utf8Decoder(allowMalformed: true)).join();
    int exitCode;
    try {
      final results = await Future.wait([stdoutF, stderrF, process.exitCode])
          .timeout(Duration(milliseconds: hook.timeoutMs));
      exitCode = results[2] as int;
      final out = (results[0] as String).trim();
      if (exitCode != 0) {
        return hook.blockOnError
            ? HookOutcome(blocked: true, reason: 'hook 退出码 $exitCode')
            : HookOutcome.pass;
      }
      if (out.isEmpty) return HookOutcome.pass;
      try {
        final j = jsonDecode(out);
        if (j is Map) {
          final decision = j['decision']?.toString();
          final blocked = decision == 'block' || decision == 'deny';
          return HookOutcome(
            blocked: blocked,
            reason: j['reason']?.toString(),
            context: j['context']?.toString() ?? j['additionalContext']?.toString(),
          );
        }
      } on FormatException {
        // 非 JSON 输出忽略
      }
      return HookOutcome.pass;
    } on TimeoutException {
      process.kill();
      return hook.blockOnError
          ? HookOutcome(blocked: true, reason: 'hook 超时（${hook.timeoutMs}ms）')
          : HookOutcome.pass;
    }
  }
}

/// 按引号规则拆分 Windows 命令行（支持双引号/单引号包裹的参数）。
List<String> splitWindowsCommand(String command) {
  final out = <String>[];
  final sb = StringBuffer();
  String? quote;
  var hasToken = false;
  for (final r in command.runes) {
    final c = String.fromCharCode(r);
    if (quote != null) {
      if (c == quote) {
        quote = null;
      } else {
        sb.write(c);
      }
    } else if (c == '"' || c == "'") {
      quote = c;
      hasToken = true;
    } else if (c == ' ' || c == '	') {
      if (hasToken || sb.isNotEmpty) {
        out.add(sb.toString());
        sb.clear();
        hasToken = false;
      }
    } else {
      sb.write(c);
      hasToken = true;
    }
  }
  if (hasToken || sb.isNotEmpty) out.add(sb.toString());
  return out;
}
