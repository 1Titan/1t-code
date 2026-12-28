import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../core/models.dart';
import 'tool.dart';

const int _maxOutputBytes = 64 * 1024;

/// 非交互 Shell 命令执行；POSIX 用 /bin/sh，Windows 用 cmd.exe。
/// 若提供沙箱且可用，命令会在沙箱包装下运行。
class BashTool extends BaseTool {
  final String? shellOverride;

  BashTool({this.shellOverride});

  @override
  final ToolSpec spec = const ToolSpec(
    name: 'Bash',
    description:
        '执行非交互 shell 命令并返回标准输出与标准错误（默认超时 120 秒，输出上限 64KB，超出截断）。',
    risk: Risk.exec,
    inputSchema: {
      'type': 'object',
      'properties': {
        'command': {'type': 'string', 'minLength': 1, 'description': '要执行的命令'},
        'timeout_ms': {'type': 'integer', 'minimum': 1000, 'maximum': 600000, 'description': '超时毫秒，默认 120000'},
        'description': {'type': 'string', 'description': '命令用途的简短说明'},
        'run_in_background': {'type': 'boolean', 'description': '为 true 时立即返回后台任务 id，用 BashOutput 读输出、KillShell 终止'},
      },
      'required': ['command'],
      'additionalProperties': false,
    },
  );

  List<String> _commandLine(String command) {
    if (Platform.isWindows) {
      return [shellOverride ?? 'cmd.exe', '/c', command];
    }
    return [shellOverride ?? '/bin/sh', '-c', command];
  }

  @override
  Future<ToolResult> run(Map<String, dynamic> input, ToolContext ctx) async {
    final command = input['command'] as String;
    if (input['run_in_background'] == true) {
      final bg = ctx.background;
      if (bg == null) return ToolResult.error('当前运行模式不支持后台任务');
      try {
        final task = await bg.start(command, ctx.cwd);
        return ToolResult(
            'Started background task ${task.id}: $command\n用 BashOutput(task_id: "${task.id}") 查看输出，KillShell(task_id: "${task.id}") 终止。',
            metadata: {'taskId': task.id});
      } on ProcessException catch (e) {
        return ToolResult.error('无法启动后台命令：${e.message}');
      }
    }
    final timeoutMs = (input['timeout_ms'] as int?) ?? 120000;
    var cmd = _commandLine(command);
    var sandboxed = false;
    final sandbox = ctx.sandbox;
    if (sandbox != null && sandbox.available) {
      cmd = sandbox.wrap(cmd, ctx.cwd);
      sandboxed = true;
    }
    final sw = Stopwatch()..start();
    final Process process;
    try {
      process = await Process.start(
        cmd.first,
        cmd.sublist(1),
        workingDirectory: ctx.cwd,
        runInShell: false,
      );
    } on ProcessException catch (e) {
      return ToolResult.error('无法启动命令：${e.message}');
    }

    final out = BytesBuilder(copy: false);
    var truncatedOut = false;
    var truncatedErr = false;
    final errBuf = StringBuffer();

    void addOut(List<int> data) {
      if (out.length >= _maxOutputBytes) {
        truncatedOut = true;
        return;
      }
      final remain = _maxOutputBytes - out.length;
      if (data.length > remain) {
        out.add(data.sublist(0, remain));
        truncatedOut = true;
      } else {
        out.add(data);
      }
    }

    final subOut = process.stdout.listen(addOut);
    final errBytes = <int>[];
    final subErr = process.stderr.listen((d) {
      if (errBytes.length < _maxOutputBytes) {
        final remain = _maxOutputBytes - errBytes.length;
        errBytes.addAll(d.length > remain ? d.sublist(0, remain) : d);
      } else {
        truncatedErr = true;
      }
    });

    var timedOut = false;
    var cancelled = false;
    final timer = Timer(Duration(milliseconds: timeoutMs), () {
      timedOut = true;
      process.kill();
    });
    void onCancel() {
      cancelled = true;
      process.kill();
    }

    ctx.cancel.addListener(onCancel);
    int exitCode;
    try {
      exitCode = await process.exitCode;
    } finally {
      timer.cancel();
      ctx.cancel.removeListener(onCancel);
      await subOut.cancel();
      await subErr.cancel();
    }
    sw.stop();

    final stdoutText = utf8.decode(out.takeBytes(), allowMalformed: true).trimRight();
    final stderrText = (utf8.decode(errBytes, allowMalformed: true).trimRight()) + errBuf.toString();
    final sb = StringBuffer();
    if (stdoutText.isNotEmpty) sb.writeln(stdoutText);
    if (stderrText.isNotEmpty) {
      if (sb.isNotEmpty) sb.writeln();
      sb.writeln('[stderr]');
      sb.writeln(stderrText);
    }
    if (timedOut) {
      sb.writeln('[超时] 命令在 ${timeoutMs}ms 后被终止');
    }
    if (cancelled) {
      sb.writeln('[已取消] 命令被用户中断');
    }
    if (truncatedOut || truncatedErr) {
      sb.writeln('[输出已截断] 超过 $_maxOutputBytes 字节');
    }
    sb.writeln('[exit code: $exitCode, ${sw.elapsedMilliseconds}ms${sandboxed ? ', sandboxed' : ''}]');
    final isError = exitCode != 0 || timedOut || cancelled;
    return ToolResult(sb.toString().trimRight(),
        isError: isError,
        metadata: {
          'exitCode': exitCode,
          'durationMs': sw.elapsedMilliseconds,
          'timedOut': timedOut,
          'sandboxed': sandboxed,
        });
  }
}
