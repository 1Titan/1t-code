import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../core/events.dart';
import '../core/models.dart';
import '../sandbox/sandbox.dart';
import 'tool.dart';

class BackgroundTask {
  final String id;
  final String command;
  final Process process;
  final DateTime startedAt;
  final StringBuffer _buffer = StringBuffer();
  int _readOffset = 0;
  int? exitCode;
  bool killed = false;
  bool get done => exitCode != null;
  BackgroundTask(this.id, this.command, this.process) : startedAt = DateTime.now();

  void append(List<int> bytes) {
    if (_buffer.length > 200000) {
      final s = _buffer.toString();
      _buffer
        ..clear()
        ..write(s.substring(s.length - 100000));
      if (_readOffset > _buffer.length) _readOffset = 0;
    }
    _buffer.write(utf8.decode(bytes, allowMalformed: true));
  }

  /// 读取自上次调用以来新增的输出；clear=true 时同时标记已读位置。
  ({String output, bool done, int? exitCode}) read({bool clear = false}) {
    final all = _buffer.toString();
    final out = _readOffset >= all.length ? '' : all.substring(_readOffset);
    if (clear) _readOffset = all.length;
    return (output: out, done: done, exitCode: exitCode);
  }

  String statusLabel() => killed ? 'killed' : (done ? 'done($exitCode)' : 'running');
}

/// 后台任务管理：Bash(run_in_background=true) 启动，BashOutput 读取，KillShell 终止。
class BackgroundManager {
  final Map<String, BackgroundTask> _tasks = {};
  final void Function(String type, Map<String, dynamic> data)? onEvent;
  final SandboxInfo? Function()? sandbox;
  int _next = 1;

  BackgroundManager({this.onEvent, this.sandbox});

  List<BackgroundTask> list() => _tasks.values.toList();

  Future<BackgroundTask> start(String command, String cwd) async {
    final id = 'bg_${_next++}';
    final List<String> cmd;
    if (Platform.isWindows) {
      cmd = ['cmd.exe', '/c', command];
    } else {
      cmd = ['/bin/sh', '-c', command];
    }
    var finalCmd = cmd;
    final sb = sandbox?.call();
    if (sb != null && sb.available) finalCmd = sb.wrap(cmd, cwd);
    final process = await Process.start(finalCmd.first, finalCmd.sublist(1), workingDirectory: cwd, runInShell: false);
    final task = BackgroundTask(id, command, process);
    _tasks[id] = task;
    process.stdout.listen(task.append);
    process.stderr.listen(task.append);
    onEvent?.call(EventTypes.taskStarted, {'id': id, 'command': command});
    unawaited(process.exitCode.then((code) {
      task.exitCode = code;
      onEvent?.call(EventTypes.taskCompleted, {'id': id, 'exitCode': code, 'killed': task.killed});
    }));
    return task;
  }

  BackgroundTask? get(String id) => _tasks[id];

  bool kill(String id) {
    final t = _tasks[id];
    if (t == null || t.done) return false;
    t.killed = true;
    try {
      t.process.kill();
    } on Object {
      return false;
    }
    return true;
  }

  Future<void> killAll() async {
    for (final t in _tasks.values) {
      if (!t.done) {
        try {
          t.process.kill();
        } on Object {
          // 忽略
        }
      }
    }
  }
}

class BashOutputTool extends BaseTool {
  @override
  final ToolSpec spec = const ToolSpec(
    name: 'BashOutput',
    description: '读取后台任务的输出（自上次读取以来新增的部分）与运行状态。',
    risk: Risk.readOnly,
    inputSchema: {
      'type': 'object',
      'properties': {
        'task_id': {'type': 'string', 'minLength': 1},
        'clear': {'type': 'boolean', 'description': '为 true 时把已读位置推进到末尾'},
      },
      'required': ['task_id'],
      'additionalProperties': false,
    },
  );

  @override
  Future<ToolResult> run(Map<String, dynamic> input, ToolContext ctx) async {
    final bg = ctx.background;
    if (bg == null) return ToolResult.error('当前运行模式不支持后台任务');
    final task = bg.get(input['task_id'] as String);
    if (task == null) return ToolResult.error('未找到后台任务：${input['task_id']}');
    final r = task.read(clear: input['clear'] == true);
    final out = r.output.trimRight();
    final footer = '[task ${task.id} ${task.statusLabel()}${r.exitCode == null ? '' : ' exit=${r.exitCode}'}]';
    return ToolResult('${out.isEmpty ? '(无新输出)' : out}\n$footer');
  }
}

class KillShellTool extends BaseTool {
  @override
  final ToolSpec spec = const ToolSpec(
    name: 'KillShell',
    description: '终止一个运行中的后台任务。',
    risk: Risk.exec,
    inputSchema: {
      'type': 'object',
      'properties': {
        'task_id': {'type': 'string', 'minLength': 1},
        'description': {'type': 'string', 'description': '一句简短中文说明：为什么要终止这个后台任务'},
      },
      'required': ['task_id'],
      'additionalProperties': false,
    },
  );

  @override
  Future<ToolResult> run(Map<String, dynamic> input, ToolContext ctx) async {
    final bg = ctx.background;
    if (bg == null) return ToolResult.error('当前运行模式不支持后台任务');
    final id = input['task_id'] as String;
    final task = bg.get(id);
    if (task == null) return ToolResult.error('未找到后台任务：$id');
    if (task.done) return ToolResult('后台任务 $id 已结束（${task.statusLabel()}）');
    final ok = bg.kill(id);
    return ok ? ToolResult('已终止后台任务 $id') : ToolResult.error('无法终止后台任务 $id');
  }
}
