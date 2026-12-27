import 'dart:convert';
import 'dart:io';

import 'package:one_t_code/one_t_code.dart';

/// 任务：在全新临时目录中执行一段模型脚本，然后验证结果。
class BenchTask {
  final String id;
  final String name;
  final Map<String, String> files;
  final String prompt;
  final List<MockTurn> script;
  final bool Function(String cwd, String answer, SessionState state) verify;
  final PermissionMode mode;
  const BenchTask({
    required this.id,
    required this.name,
    this.files = const {},
    required this.prompt,
    required this.script,
    required this.verify,
    this.mode = PermissionMode.acceptEdits,
  });
}

final List<BenchTask> tasks = [
  BenchTask(
    id: 'edit-fix',
    name: '读文件定位并修复算术 bug',
    files: {'src/calc.dart': 'int add(int a, int b) {\n  return a - b;\n}\n'},
    prompt: '修复 src/calc.dart 里 add 函数的 bug',
    script: [
      MockTurn(toolCalls: [
        (id: 'c1', name: 'Read', input: {'file_path': 'src/calc.dart'})
      ]),
      MockTurn(toolCalls: [
        (id: 'c2', name: 'Edit', input: {'file_path': 'src/calc.dart', 'old_string': 'return a - b;', 'new_string': 'return a + b;'})
      ]),
      const MockTurn(text: '已把减法改为加法并验证。'),
    ],
    verify: (cwd, answer, state) => File('$cwd/src/calc.dart').readAsStringSync().contains('return a + b;'),
  ),
  BenchTask(
    id: 'new-feature',
    name: '新建文件实现函数',
    prompt: '创建 lib/hello.dart 导出 hello()',
    script: [
      MockTurn(toolCalls: [
        (id: 'c1', name: 'Write', input: {'file_path': 'lib/hello.dart', 'content': "String hello() => 'hello 1t';\n"})
      ]),
      const MockTurn(text: '已创建 lib/hello.dart。'),
    ],
    verify: (cwd, answer, state) => File('$cwd/lib/hello.dart').existsSync(),
  ),
  BenchTask(
    id: 'multi-file',
    name: '多文件 Batch 编辑（MultiEdit）',
    files: {
      'a.txt': 'alpha\nbeta\n',
      'b.txt': 'gamma\n',
    },
    prompt: '把 a.txt 和 b.txt 里的词替换掉',
    script: [
      MockTurn(toolCalls: [
        (id: 'c1', name: 'MultiEdit', input: {
          'file_path': 'a.txt',
          'edits': [
            {'old_string': 'alpha', 'new_string': 'ALPHA'},
            {'old_string': 'beta', 'new_string': 'BETA'},
          ],
        })
      ]),
      MockTurn(toolCalls: [
        (id: 'c2', name: 'Edit', input: {'file_path': 'b.txt', 'old_string': 'gamma', 'new_string': 'GAMMA'})
      ]),
      const MockTurn(text: '两个文件都改完了。'),
    ],
    verify: (cwd, answer, state) =>
        File('$cwd/a.txt').readAsStringSync() == 'ALPHA\nBETA\n' && File('$cwd/b.txt').readAsStringSync() == 'GAMMA\n',
  ),
  BenchTask(
    id: 'search-answer',
    name: 'Grep + Glob 定位符号并回答',
    files: {
      'lib/auth.dart': 'class AuthService {\n  bool verify(String token) => token.isNotEmpty;\n}\n',
      'lib/user.dart': 'class User {}\n',
    },
    prompt: 'verify 方法在哪个文件里？',
    script: [
      MockTurn(toolCalls: [
        (id: 'c1', name: 'Grep', input: {'pattern': 'verify\\('})
      ]),
      const MockTurn(toolCalls: [
        (id: 'c2', name: 'Glob', input: {'pattern': 'lib/**/*.dart'})
      ]),
      const MockTurn(text: 'verify 定义在 lib/auth.dart 的 AuthService 中。'),
    ],
    verify: (cwd, answer, state) => answer.contains('lib/auth.dart') && answer.contains('verify'),
  ),
  BenchTask(
    id: 'todo-flow',
    name: 'TodoWrite 规划并完成',
    prompt: '规划并完成任务',
    script: [
      MockTurn(toolCalls: [
        (id: 'c1', name: 'TodoWrite', input: {
          'todos': [
            {'content': '分析需求', 'status': 'completed'},
            {'content': '实现功能', 'status': 'completed'},
          ]
        })
      ]),
      const MockTurn(text: '全部完成。'),
    ],
    verify: (cwd, answer, state) => state.todos.length == 2 && state.todos.every((t) => t.status == 'completed'),
  ),
  BenchTask(
    id: 'shell-verify',
    name: 'Bash 执行命令并读回结果',
    prompt: '生成 out.txt 并确认内容',
    mode: PermissionMode.bypassPermissions,
    script: [
      MockTurn(toolCalls: [
        (id: 'c1', name: 'Bash', input: {'command': 'echo ok_from_shell > out.txt'})
      ]),
      MockTurn(toolCalls: [
        (id: 'c2', name: 'Read', input: {'file_path': 'out.txt'})
      ]),
      const MockTurn(text: 'out.txt 内容为 ok_from_shell。'),
    ],
    verify: (cwd, answer, state) => File('$cwd/out.txt').existsSync() && answer.contains('ok_from_shell'),
  ),
  BenchTask(
    id: 'subagent',
    name: 'Task 子代理完成独立子任务',
    prompt: '委派子代理创建文件',
    script: [
      MockTurn(toolCalls: [
        (id: 'c1', name: 'Task', input: {'prompt': '创建 sub.txt', 'description': '创建文件'})
      ]),
      MockTurn(toolCalls: [
        (id: 'w1', name: 'Write', input: {'file_path': 'sub.txt', 'content': 'by subagent'})
      ]),
      const MockTurn(text: '子代理已创建 sub.txt'),
      const MockTurn(text: '主代理确认完成。'),
    ],
    verify: (cwd, answer, state) => File('$cwd/sub.txt').existsSync() && answer.contains('主代理确认完成'),
  ),
  BenchTask(
    id: 'error-recovery',
    name: '限流错误重试后成功',
    prompt: '回复 ok',
    script: [
      const MockTurn(error: RateLimitedError('429 busy')),
      const MockTurn(text: 'ok'),
    ],
    verify: (cwd, answer, state) => answer.trim() == 'ok' && state.lastError == null,
  ),
];

class BenchResult {
  final String id;
  final String name;
  final bool success;
  final String answer;
  final int turns;
  final int toolCalls;
  final int permissionPrompts;
  final int tokens;
  final double cost;
  final int wallMs;
  final String? error;
  BenchResult({
    required this.id,
    required this.name,
    required this.success,
    required this.answer,
    required this.turns,
    required this.toolCalls,
    required this.permissionPrompts,
    required this.tokens,
    required this.cost,
    required this.wallMs,
    this.error,
  });
}

Future<BenchResult> runTask(BenchTask task) async {
  final dir = await Directory.systemTemp.createTemp('1t_bench_${task.id}_');
  final sw = Stopwatch()..start();
  try {
    for (final e in task.files.entries) {
      final f = File('${dir.path}/${e.key}');
      await f.parent.create(recursive: true);
      await f.writeAsString(e.value);
    }
    final provider = MockProvider(task.script);
    final store = await SessionStore.create(cwd: dir.path, model: 'mock-1', provider: 'mock', home: '${dir.path}/.home');
    final permissions = PermissionEngine(cwd: dir.path, mode: task.mode);
    final settings = Settings(
      provider: 'mock',
      model: 'mock-1',
      maxTurns: 20,
      pricing: const {'mock-1': PricingConfig(input: 3, output: 15, cacheRead: 0.3)},
    );
    final events = <AgentEvent>[];
    late final Engine engine;
    engine = Engine(EngineOptions(
      cwd: dir.path,
      settings: settings,
      provider: provider,
      store: store,
      tools: buildBuiltinRegistry(),
      permissions: permissions,
      sleep: (_) async {},
    ));
    engine.events.listen((e) {
      events.add(e);
      // 模拟用户：所有权限询问都允许
      if (e.type == EventTypes.permissionRequested) {
        engine.answerPermission(true, id: e.data['id'] as String?);
      }
    });
    await engine.start();
    await engine.submit(task.prompt);
    sw.stop();
    final state = engine.state;
    final answer = state.messages.where((m) => m.role == Role.assistant).map((m) => m.plainText).join('\n');
    final success = state.lastError == null && task.verify(dir.path, answer, state);
    final result = BenchResult(
      id: task.id,
      name: task.name,
      success: success,
      answer: answer.trim(),
      turns: events.where((e) => e.type == EventTypes.turnStarted).length,
      toolCalls: events.where((e) => e.type == EventTypes.toolCall).length,
      permissionPrompts: events.where((e) => e.type == EventTypes.permissionRequested).length,
      tokens: state.usage.total,
      cost: state.cost,
      wallMs: sw.elapsedMilliseconds,
      error: state.lastError,
    );
    await engine.dispose();
    return result;
  } on Object catch (e) {
    sw.stop();
    return BenchResult(
      id: task.id,
      name: task.name,
      success: false,
      answer: '',
      turns: 0,
      toolCalls: 0,
      permissionPrompts: 0,
      tokens: 0,
      cost: 0,
      wallMs: sw.elapsedMilliseconds,
      error: '$e',
    );
  } finally {
    try {
      await dir.delete(recursive: true);
    } on FileSystemException {
      // Windows 偶发占用，忽略
    }
  }
}

Future<void> main(List<String> argv) async {
  final jsonOut = argv.contains('--json');
  final results = <BenchResult>[];
  for (final t in tasks) {
    final r = await runTask(t);
    results.add(r);
    if (!jsonOut) {
      stdout.writeln('[${r.success ? 'PASS' : 'FAIL'}] ${r.id.padRight(15)} ${r.wallMs.toString().padLeft(5)}ms  '
          'turns=${r.turns} tools=${r.toolCalls} asks=${r.permissionPrompts} tokens=${r.tokens} '
          'cost=\$${r.cost.toStringAsFixed(5)}${r.error == null ? '' : '  error=${r.error}'}');
    }
  }
  final pass = results.where((r) => r.success).length;
  if (jsonOut) {
    stdout.writeln(const JsonEncoder.withIndent('  ').convert({
      'total': results.length,
      'passed': pass,
      'success_rate': results.isEmpty ? 0 : pass / results.length,
      'tasks': [
        for (final r in results)
          {
            'id': r.id,
            'name': r.name,
            'success': r.success,
            'turns': r.turns,
            'tool_calls': r.toolCalls,
            'permission_prompts': r.permissionPrompts,
            'tokens': r.tokens,
            'cost_usd': r.cost,
            'wall_ms': r.wallMs,
            'error': r.error,
          }
      ],
    }));
  } else {
    final totalMs = results.fold<int>(0, (a, r) => a + r.wallMs);
    final totalTokens = results.fold<int>(0, (a, r) => a + r.tokens);
    final totalCost = results.fold<double>(0, (a, r) => a + r.cost);
    stdout.writeln('\n汇总：$pass/${results.length} 通过；总耗时 ${totalMs}ms；总 token $totalTokens；估算费用 \$${totalCost.toStringAsFixed(5)}');
  }
  exit(pass == results.length ? 0 : 1);
}
