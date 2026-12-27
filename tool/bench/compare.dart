import 'dart:convert';
import 'dart:io';

import 'package:one_t_code/one_t_code.dart';

/// 竞品同任务集对比框架：1t-code / Claude Code / Codex 在相同仓库任务与相同验收命令下运行。
///
/// 用法：
///   dart run tool/bench/compare.dart                 # 只跑 1t-code 的确定性自检 + 报告竞品检测状态
///   dart run tool/bench/compare.dart --live          # 同时调用本机已安装的 claude / codex（会消耗真实额度）
///   dart run tool/bench/compare.dart --live --harness claude,codex --timeout 300
///   dart run tool/bench/compare.dart --json --out report.json
///
/// 说明：竞品的命令行参数随版本可能变化，脚本用环境变量覆盖：
///   CLAUDE_BIN / CODEX_BIN        可执行文件路径（默认在 PATH 中查找 claude / codex）
///   CLAUDE_ARGS / CODEX_ARGS      额外命令行参数（空格分隔，追加在默认参数之后）
/// 1t-code 的对比项使用本地 mock provider 的脚本模型（衡量 harness 自身，不消耗额度）；
/// 如需真实模型对比，请给 claude/codex 与 1t 配置同一模型与预算后人工核对（见 docs/BENCHMARKS.md）。

class CompareTask {
  final String id;
  final String name;
  final Map<String, String> files;
  final String prompt;
  final List<MockTurn> script; // 仅 1t-code 自检使用
  const CompareTask({required this.id, required this.name, this.files = const {}, required this.prompt, required this.script});
}

const _expectHelper = r'''
void expectTrue(bool cond, String msg) {
  if (!cond) { stderr.writeln('FAIL: $msg'); exit(1); }
}
''';

String _checkFile(String imports, String body) =>
    "import 'dart:io';\n$imports\n$_expectHelper\n$body";

final tasks = <CompareTask>[
  CompareTask(
    id: 'fix-fizzbuzz',
    name: '修复 FizzBuzz 分支写反的 bug',
    files: {
      'lib/fizzbuzz.dart': "String fizz(int n) {\n  if (n % 3 == 0) return 'Buzz';\n  if (n % 5 == 0) return 'Fizz';\n  if (n % 15 == 0) return 'FizzBuzz';\n  return '\$n';\n}\n",
      'check.dart': _checkFile("import 'lib/fizzbuzz.dart';", "void main() {\n  expectTrue(fizz(3) == 'Fizz', '3');\n  expectTrue(fizz(5) == 'Buzz', '5');\n  expectTrue(fizz(15) == 'FizzBuzz', '15');\n  expectTrue(fizz(7) == '7', '7');\n  stdout.writeln('CHECK_OK');\n}\n"),
    },
    prompt: '修复 lib/fizzbuzz.dart 中 fizz() 的逻辑错误，使 `dart check.dart` 通过。',
    script: [
      MockTurn(toolCalls: [
        (id: 'c1', name: 'Read', input: {'file_path': 'lib/fizzbuzz.dart'})
      ]),
      MockTurn(toolCalls: [
        (
          id: 'c2',
          name: 'Write',
          input: {
            'file_path': 'lib/fizzbuzz.dart',
            'content': "String fizz(int n) {\n  if (n % 15 == 0) return 'FizzBuzz';\n  if (n % 3 == 0) return 'Fizz';\n  if (n % 5 == 0) return 'Buzz';\n  return '\$n';\n}\n",
          }
        )
      ]),
      MockTurn(toolCalls: [
        (id: 'c3', name: 'Bash', input: {'command': 'dart check.dart'})
      ]),
      const MockTurn(text: '已修复分支顺序并运行 check.dart 通过。'),
    ],
  ),
  CompareTask(
    id: 'add-function',
    name: '新增函数并接入校验脚本',
    files: {
      'lib/math_utils.dart': "int sum(List<int> xs) => xs.fold(0, (a, b) => a + b);\n",
      'check.dart': _checkFile("import 'lib/math_utils.dart';", "void main() {\n  expectTrue(sum([1, 2, 3]) == 6, 'sum');\n  expectTrue(product([2, 3, 4]) == 24, 'product');\n  expectTrue(product([]) == 1, 'empty');\n  stdout.writeln('CHECK_OK');\n}\n"),
    },
    prompt: '在 lib/math_utils.dart 中新增 int product(List<int> xs)（空列表返回 1），使 `dart check.dart` 通过。',
    script: [
      MockTurn(toolCalls: [
        (id: 'c1', name: 'Read', input: {'file_path': 'lib/math_utils.dart'})
      ]),
      MockTurn(toolCalls: [
        (id: 'c2', name: 'Edit', input: {'file_path': 'lib/math_utils.dart', 'old_string': 'int sum(List<int> xs) => xs.fold(0, (a, b) => a + b);\n', 'new_string': 'int sum(List<int> xs) => xs.fold(0, (a, b) => a + b);\n\nint product(List<int> xs) => xs.fold(1, (a, b) => a * b);\n'})
      ]),
      MockTurn(toolCalls: [
        (id: 'c3', name: 'Bash', input: {'command': 'dart check.dart'})
      ]),
      const MockTurn(text: '已新增 product 并通过 check.dart。'),
    ],
  ),
  CompareTask(
    id: 'rename-symbol',
    name: '跨文件重命名符号',
    files: {
      'lib/a.dart': "String oldName() => 'A';\n",
      'lib/b.dart': "import 'a.dart';\nString describe() => 'result=\${oldName()}';\n",
      'check.dart': _checkFile("import 'lib/a.dart';\nimport 'lib/b.dart';", "void main() {\n  expectTrue(newName() == 'A', 'newName');\n  expectTrue(describe() == 'result=A', 'describe');\n  final all = Directory('lib').listSync(recursive: true).whereType<File>().map((f) => f.readAsStringSync()).join();\n  expectTrue(!all.contains('oldName'), 'oldName 残留');\n  stdout.writeln('CHECK_OK');\n}\n"),
    },
    prompt: '把 lib/a.dart 和 lib/b.dart 中的符号 oldName 重命名为 newName，使 `dart check.dart` 通过。',
    script: [
      MockTurn(toolCalls: [
        (id: 'c1', name: 'Grep', input: {'pattern': 'oldName'})
      ]),
      MockTurn(toolCalls: [
        (id: 'c2', name: 'Edit', input: {'file_path': 'lib/a.dart', 'old_string': 'oldName', 'new_string': 'newName'})
      ]),
      MockTurn(toolCalls: [
        (id: 'c3', name: 'Edit', input: {'file_path': 'lib/b.dart', 'old_string': 'oldName()', 'new_string': 'newName()'})
      ]),
      MockTurn(toolCalls: [
        (id: 'c4', name: 'Bash', input: {'command': 'dart check.dart'})
      ]),
      const MockTurn(text: '已在两个文件中重命名为 newName 并通过 check.dart。'),
    ],
  ),
];

class HarnessRun {
  final String harness;
  final String taskId;
  final String status; // pass | fail | skipped | error
  final int? wallMs;
  final int? turns;
  final int? tokens;
  final double? costUsd;
  final String note;
  const HarnessRun({
    required this.harness,
    required this.taskId,
    required this.status,
    this.wallMs,
    this.turns,
    this.tokens,
    this.costUsd,
    this.note = '',
  });
  Map<String, dynamic> toJson() => {
        'harness': harness,
        'task': taskId,
        'status': status,
        'wall_ms': wallMs,
        'turns': turns,
        'tokens': tokens,
        'cost_usd': costUsd,
        'note': note,
      };
}

Future<Directory> prepareTaskDir(CompareTask task) async {
  final dir = await Directory.systemTemp.createTemp('1t_cmp_${task.id}_');
  for (final e in task.files.entries) {
    final f = File('${dir.path}/${e.key}');
    await f.parent.create(recursive: true);
    await f.writeAsString(e.value);
  }
  return dir;
}

Future<bool> verifyTask(String cwd) async {
  try {
    final r = await Process.run(Platform.resolvedExecutable, ['check.dart'],
        workingDirectory: cwd, runInShell: false).timeout(const Duration(seconds: 60));
    return r.exitCode == 0 && (r.stdout as String).contains('CHECK_OK');
  } on Object {
    return false;
  }
}

/// 1t-code 自检：用脚本模型驱动引擎完成任务，验收命令由真实子进程执行。
Future<HarnessRun> run1t(CompareTask task) async {
  final dir = await prepareTaskDir(task);
  final sw = Stopwatch()..start();
  try {
    final provider = MockProvider(task.script);
    final store = await SessionStore.create(cwd: dir.path, model: 'mock-1', provider: 'mock', home: '${dir.path}/.home');
    final events = <AgentEvent>[];
    late final Engine engine;
    engine = Engine(EngineOptions(
      cwd: dir.path,
      settings: Settings(provider: 'mock', model: 'mock-1', maxTurns: 20),
      provider: provider,
      store: store,
      tools: buildBuiltinRegistry(),
      permissions: PermissionEngine(cwd: dir.path, mode: PermissionMode.bypassPermissions),
      sleep: (_) async {},
    ));
    engine.events.listen((e) {
      events.add(e);
      if (e.type == EventTypes.permissionRequested) engine.answerPermission(true, id: e.data['id'] as String?);
    });
    await engine.start();
    await engine.submit(task.prompt);
    sw.stop();
    final ok = await verifyTask(dir.path);
    final run = HarnessRun(
      harness: '1t-code (mock 自检)',
      taskId: task.id,
      status: ok ? 'pass' : 'fail',
      wallMs: sw.elapsedMilliseconds,
      turns: events.where((e) => e.type == EventTypes.turnStarted).length,
      tokens: engine.state.usage.total,
      costUsd: engine.state.cost,
      note: engine.state.lastError ?? '',
    );
    await engine.dispose();
    return run;
  } on Object catch (e) {
    sw.stop();
    return HarnessRun(harness: '1t-code (mock 自检)', taskId: task.id, status: 'error', wallMs: sw.elapsedMilliseconds, note: '$e');
  } finally {
    try {
      await dir.delete(recursive: true);
    } on FileSystemException {
      // 忽略清理失败
    }
  }
}

String? _which(String bin) {
  if (File(bin).existsSync()) return bin;
  final pathEnv = Platform.environment['PATH'] ?? '';
  final sep = Platform.isWindows ? ';' : ':';
  final exts = Platform.isWindows ? (Platform.environment['PATHEXT'] ?? '.EXE;.CMD;.BAT').split(';') : [''];
  for (final dir in pathEnv.split(sep)) {
    if (dir.trim().isEmpty) continue;
    for (final ext in exts) {
      final candidate = '$dir${Platform.pathSeparator}$bin$ext';
      if (File(candidate).existsSync()) return candidate;
    }
  }
  return null;
}

String? findClaudeBin() => Platform.environment['CLAUDE_BIN'] ?? _which('claude');
String? findCodexBin() => Platform.environment['CODEX_BIN'] ?? _which('codex');

Future<HarnessRun> runClaude(CompareTask task, String bin, Duration timeout, List<String> extraArgs) async {
  final dir = await prepareTaskDir(task);
  final sw = Stopwatch()..start();
  try {
    final r = await Process.run(
      bin,
      ['-p', task.prompt, '--output-format', 'json', '--permission-mode', 'bypassPermissions', ...extraArgs],
      workingDirectory: dir.path,
      runInShell: Platform.isWindows,
    ).timeout(timeout);
    sw.stop();
    final ok = await verifyTask(dir.path);
    final out = (r.stdout as String).trim();
    int? tokens;
    double? cost;
    int? turns;
    try {
      final idx = out.lastIndexOf('{');
      final j = (jsonDecode(out.substring(idx)) as Map).cast<String, dynamic>();
      cost = (j['total_cost_usd'] as num?)?.toDouble();
      turns = (j['num_turns'] as num?)?.toInt();
      final u = (j['usage'] as Map?)?.cast<String, dynamic>();
      if (u != null) {
        tokens = ((u['input_tokens'] as num?)?.toInt() ?? 0) +
            ((u['output_tokens'] as num?)?.toInt() ?? 0) +
            ((u['cache_read_input_tokens'] as num?)?.toInt() ?? 0) +
            ((u['cache_creation_input_tokens'] as num?)?.toInt() ?? 0);
      }
    } on Object {
      // 输出格式随版本变化：只保留验收结果
    }
    return HarnessRun(
      harness: 'Claude Code (live)',
      taskId: task.id,
      status: ok ? 'pass' : 'fail',
      wallMs: sw.elapsedMilliseconds,
      turns: turns,
      tokens: tokens,
      costUsd: cost,
      note: r.exitCode == 0 ? '' : 'exit=${r.exitCode}',
    );
  } on Object catch (e) {
    sw.stop();
    return HarnessRun(harness: 'Claude Code (live)', taskId: task.id, status: 'error', wallMs: sw.elapsedMilliseconds, note: '$e');
  } finally {
    try {
      await dir.delete(recursive: true);
    } on FileSystemException {
      // 忽略
    }
  }
}

Future<HarnessRun> runCodex(CompareTask task, String bin, Duration timeout, List<String> extraArgs) async {
  final dir = await prepareTaskDir(task);
  final sw = Stopwatch()..start();
  try {
    final r = await Process.run(
      bin,
      ['exec', task.prompt, '--json', '--full-auto', ...extraArgs],
      workingDirectory: dir.path,
      runInShell: Platform.isWindows,
    ).timeout(timeout);
    sw.stop();
    final ok = await verifyTask(dir.path);
    int? tokens;
    double? cost;
    // codex --json 输出 JSONL：尽力从 turn.completed / token_count 事件提取用量
    for (final line in (r.stdout as String).split('\n')) {
      final t = line.trim();
      if (!t.startsWith('{')) continue;
      try {
        final j = (jsonDecode(t) as Map).cast<String, dynamic>();
        final usage = ((j['usage'] ?? j['info']?['last_token_usage']) as Map?)?.cast<String, dynamic>();
        if (usage != null) {
          tokens = ((usage['input_tokens'] as num?)?.toInt() ?? 0) +
              ((usage['output_tokens'] as num?)?.toInt() ?? 0) +
              ((usage['cached_input_tokens'] as num?)?.toInt() ?? 0);
        }
        final c = j['total_cost_usd'] ?? j['cost_usd'];
        if (c is num) cost = c.toDouble();
      } on Object {
        continue;
      }
    }
    return HarnessRun(
      harness: 'Codex (live)',
      taskId: task.id,
      status: ok ? 'pass' : 'fail',
      wallMs: sw.elapsedMilliseconds,
      tokens: tokens,
      costUsd: cost,
      note: r.exitCode == 0 ? '' : 'exit=${r.exitCode}',
    );
  } on Object catch (e) {
    sw.stop();
    return HarnessRun(harness: 'Codex (live)', taskId: task.id, status: 'error', wallMs: sw.elapsedMilliseconds, note: '$e');
  } finally {
    try {
      await dir.delete(recursive: true);
    } on FileSystemException {
      // 忽略
    }
  }
}

String _mdRow(HarnessRun r) {
  final cost = r.costUsd == null ? '—' : '\$${r.costUsd!.toStringAsFixed(4)}';
  return '| ${r.harness} | ${r.taskId} | ${r.status} | ${r.wallMs ?? '—'} | ${r.turns ?? '—'} | ${r.tokens ?? '—'} | $cost | ${r.note} |';
}

Future<void> main(List<String> argv) async {
  var live = false;
  var jsonOut = false;
  String? outFile;
  var timeoutSec = 300;
  var harnesses = ['1t', 'claude', 'codex'];
  for (var i = 0; i < argv.length; i++) {
    final v = i + 1 < argv.length ? argv[i + 1] : '';
    switch (argv[i]) {
      case '--live':
        live = true;
      case '--json':
        jsonOut = true;
      case '--out':
        outFile = v;
        i++;
      case '--timeout':
        timeoutSec = int.tryParse(v) ?? timeoutSec;
        i++;
      case '--harness':
        harnesses = v.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
        i++;
      default:
        break;
    }
  }
  final runs = <HarnessRun>[];
  final claudeBin = findClaudeBin();
  final codexBin = findCodexBin();

  for (final task in tasks) {
    if (harnesses.contains('1t')) {
      runs.add(await run1t(task));
    }
    if (harnesses.contains('claude')) {
      if (!live) {
        runs.add(HarnessRun(harness: 'Claude Code (live)', taskId: task.id, status: 'skipped', note: claudeBin == null ? '未检测到 claude，且未启用 --live' : '未启用 --live（会消耗真实额度）'));
      } else if (claudeBin == null) {
        runs.add(HarnessRun(harness: 'Claude Code (live)', taskId: task.id, status: 'skipped', note: '未检测到 claude（可设置 CLAUDE_BIN）'));
      } else {
        final extra = (Platform.environment['CLAUDE_ARGS'] ?? '').split(' ').where((s) => s.isNotEmpty).toList();
        runs.add(await runClaude(task, claudeBin, Duration(seconds: timeoutSec), extra));
      }
    }
    if (harnesses.contains('codex')) {
      if (!live) {
        runs.add(HarnessRun(harness: 'Codex (live)', taskId: task.id, status: 'skipped', note: codexBin == null ? '未检测到 codex，且未启用 --live' : '未启用 --live（会消耗真实额度）'));
      } else if (codexBin == null) {
        runs.add(HarnessRun(harness: 'Codex (live)', taskId: task.id, status: 'skipped', note: '未检测到 codex（可设置 CODEX_BIN）'));
      } else {
        final extra = (Platform.environment['CODEX_ARGS'] ?? '').split(' ').where((s) => s.isNotEmpty).toList();
        runs.add(await runCodex(task, codexBin, Duration(seconds: timeoutSec), extra));
      }
    }
  }

  final report = StringBuffer()
    ..writeln('# 同任务集对比报告（${DateTime.now().toIso8601String().substring(0, 16)}，live=$live）')
    ..writeln()
    ..writeln('| Harness | 任务 | 结果 | 墙钟(ms) | 轮次 | tokens | 费用 | 备注 |')
    ..writeln('|---|---|---|---|---|---|---|---|');
  for (final r in runs) {
    report.writeln(_mdRow(r));
  }
  report.writeln();
  for (final h in runs.map((r) => r.harness).toSet()) {
    final list = runs.where((r) => r.harness == h).toList();
    final ran = list.where((r) => r.status == 'pass' || r.status == 'fail' || r.status == 'error').toList();
    final pass = list.where((r) => r.status == 'pass').length;
    report.writeln('- $h：$pass/${list.length} 通过${ran.isEmpty ? '（全部跳过：' + list.first.note + '）' : ''}');
  }
  if (jsonOut) {
    stdout.writeln(const JsonEncoder.withIndent('  ').convert({
      'time': DateTime.now().toIso8601String(),
      'live': live,
      'detected': {'claude': claudeBin != null, 'codex': codexBin != null},
      'runs': runs.map((r) => r.toJson()).toList(),
    }));
  } else {
    stdout.writeln(report.toString());
  }
  if (outFile != null) {
    await File(outFile).writeAsString(report.toString());
  }
  final failed = runs.where((r) => r.status == 'fail' || r.status == 'error').length;
  exit(failed == 0 ? 0 : 1);
}
