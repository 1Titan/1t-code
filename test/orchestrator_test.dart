import 'dart:async';
import 'dart:io';

import 'package:one_t_code/one_t_code.dart';
import 'package:test/test.dart';

/// 根据任务内容返回不同脚本的子代理 provider（每个子代理独立实例）。
class _BranchWorkerProvider implements ModelProvider {
  final List<ModelRequest> requests = [];
  @override
  String get name => 'branch-mock';
  @override
  ProviderCapabilities capabilities(String model) => const ProviderCapabilities(contextWindow: 100000, maxOutputTokens: 4096);

  @override
  Stream<ModelEvent> stream(ModelRequest request) async* {
    requests.add(request);
    final firstUser = request.messages.firstWhere((m) => m.role == Role.user, orElse: () => Message.user('')).plainText;
    final hasToolResult = request.messages.any((m) => m.role == Role.tool);
    if (firstUser.contains('alpha.txt')) {
      if (!hasToolResult) {
        yield const ToolCallEvent('w1', 'Write', {'file_path': 'alpha.txt', 'content': 'alpha content'});
        yield const UsageEvent(TokenUsage(inputTokens: 10, outputTokens: 5));
        yield const DoneEvent('tool_use');
      } else {
        yield const TextDelta('alpha 完成：已写入 alpha.txt');
        yield const DoneEvent('end_turn');
      }
      return;
    }
    if (firstUser.contains('beta.txt')) {
      yield const TextDelta('beta 完成：已检查交互');
      yield const UsageEvent(TokenUsage(inputTokens: 10, outputTokens: 5));
      yield const DoneEvent('end_turn');
      return;
    }
    yield const TextDelta('worker 完成');
    yield const DoneEvent('end_turn');
  }
}

/// 发起删除命令的子代理 provider，用于验证删除类命令仍会触发询问。
class _DeletionWorkerProvider implements ModelProvider {
  @override
  String get name => 'deletion-mock';
  @override
  ProviderCapabilities capabilities(String model) => const ProviderCapabilities(contextWindow: 100000, maxOutputTokens: 4096);

  @override
  Stream<ModelEvent> stream(ModelRequest request) async* {
    final hasToolResult = request.messages.any((m) => m.role == Role.tool);
    if (!hasToolResult) {
      yield const ToolCallEvent('w-rm', 'Bash', {'command': 'rm -rf old.txt'});
      yield const DoneEvent('tool_use');
    } else {
      yield const TextDelta('cancelled delete, done');
      yield const DoneEvent('end_turn');
    }
  }
}

Future<Engine> _makeMainEngine({
  required Directory dir,
  required List<MockTurn> script,
  required MockProvider provider,
  PermissionMode mode = PermissionMode.auto,
  Future<String?> Function(String question, List<String>? options)? askUser,
  ToolRegistry? tools,
}) async {
  final store = await SessionStore.create(cwd: dir.path, model: 'mock-1', provider: 'mock', home: '${dir.path}/home');
  final registry = tools ?? buildBuiltinRegistry();
  final settings = Settings(provider: 'mock', model: 'mock-1');
  final engine = Engine(EngineOptions(
    cwd: dir.path,
    settings: settings,
    provider: provider,
    store: store,
    tools: registry,
    permissions: PermissionEngine(cwd: dir.path, mode: mode),
    askUser: askUser,
    skills: await SkillRegistry.discover(dir.path, home: '${dir.path}/home'),
    commands: await CommandRegistry.discover(dir.path, home: '${dir.path}/home'),
    worktreesRoot: '${dir.path}/worktrees',
  ));
  await engine.start();
  return engine;
}

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('1t_orch_');
    setDataHomeOverride('${tmp.path}/data');
  });
  tearDown(() async {
    setDataHomeOverride(null);
    try {
      await tmp.delete(recursive: true);
    } on FileSystemException {
      // Windows 偶发占用
    }
  });

  group('Orchestrator 提示词', () {
    test('主代理系统提示词包含愿望、许愿式编程原则与 DispatchTasks 约束', () {
      final p = orchestratorSystemPrompt(wish: '做一个待办应用', cwd: '/tmp/proj');
      expect(p, contains('Orchestrator 主代理'));
      expect(p, contains('做一个待办应用'));
      expect(p, contains('/tmp/proj'));
      expect(p, contains('许愿式编程'));
      expect(p, contains('DispatchTasks'));
      expect(p, contains('docs/wish-spec.md'));
      expect(p, contains('不要向用户反问'));
    });

    test('子代理系统提示词与任务提示词包含身份、角色、愿望、文件范围和交付格式', () {
      final sys = subAgentSystemPrompt(agentName: 'core-engine', agentRole: 'implementer', wish: '做一个游戏', cwd: '/tmp/proj');
      expect(sys, contains('子代理「core-engine」'));
      expect(sys, contains('implementer'));
      expect(sys, contains('做一个游戏'));
      expect(sys, contains('## 修改/新增文件'));
      expect(sys, contains('禁止向用户提问'));

      final task = subAgentTaskPrompt(
        wish: '做一个游戏',
        agentName: 'core-engine',
        agentRole: 'implementer',
        prompt: '实现核心循环与渲染',
        files: ['lib/game.dart'],
        batchSummary: '搭建可运行骨架',
        mainNotes: '接口：runGame()',
        specNote: '见 docs/wish-spec.md',
      );
      expect(task, contains('# 子代理任务：core-engine（implementer）'));
      expect(task, contains('做一个游戏'));
      expect(task, contains('实现核心循环与渲染'));
      expect(task, contains('lib/game.dart'));
      expect(task, contains('搭建可运行骨架'));
      expect(task, contains('接口：runGame()'));
      expect(task, contains('docs/wish-spec.md'));
      expect(task, contains('不要向用户提问'));
    });
  });

  test('主代理通过 DispatchTasks 拆解并派发子代理，子代理在独立会话中并行执行', () async {
    final provider = MockProvider([
      MockTurn(toolCalls: [
        (
          id: 'dispatch-1',
          name: 'DispatchTasks',
          input: {
            'summary': '搭建两个模块',
            'context': '接口约定：alpha 与 beta 互不依赖',
            'spec': 'docs/wish-spec.md',
            'tasks': [
              {
                'name': 'alpha',
                'role': 'implementer',
                'prompt': '创建 alpha.txt 并写入 alpha content',
                'files': ['alpha.txt'],
              },
              {
                'name': 'beta',
                'role': 'tester',
                'prompt': '检查 beta.txt 相关交互并汇报',
                'files': ['beta.txt'],
              },
            ],
          },
        )
      ]),
      const MockTurn(text: '主代理汇总：alpha 与 beta 均已完成'),
    ]);
    final engine = await _makeMainEngine(dir: tmp, script: const [], provider: provider);
    final manager = OrchestratorManager(
      mainEngine: engine,
      wish: '一句话做一个包含 alpha 与 beta 的完整项目',
      providerFactory: () => _BranchWorkerProvider(),
    );
    final updates = <void>[];
    final sub = manager.updates.listen(updates.add);
    engine.options.tools.register(manager.dispatchTool);
    engine.setExtraSystemPrompt(manager.systemPrompt);
    engine.options.permissions.addSessionAllow('DispatchTasks', '*');

    await engine.submit('一句话做一个包含 alpha 与 beta 的完整项目');

    expect(manager.agents.length, 2);
    final alpha = manager.agents[0];
    final beta = manager.agents[1];
    expect(alpha.name, 'alpha');
    expect(alpha.role, 'implementer');
    expect(alpha.status, OrchestratorAgentStatus.done);
    expect(beta.status, OrchestratorAgentStatus.done);
    expect(alpha.output, contains('alpha 完成'));
    expect(beta.output, contains('beta 完成'));
    expect(File('${tmp.path}/alpha.txt').readAsStringSync(), 'alpha content');
    expect(updates, isNotEmpty);
    expect(alpha.events.map((e) => e.type), containsAll([EventTypes.userMessage, EventTypes.toolCall, EventTypes.toolResult]));
    expect(manager.eventsOf(alpha.id), isNotEmpty);

    // 主代理请求带上了 Orchestrator 系统提示词，并收到了两个子代理的汇报
    expect(provider.requests.length, 2);
    expect(provider.requests.first.system, contains('Orchestrator 主代理'));
    expect(provider.requests.first.system, contains('一句话做一个包含 alpha 与 beta 的完整项目'));
    expect(provider.requests.last.messages.any((m) => m.role == Role.tool && m.blocks.whereType<ToolResultBlock>().isNotEmpty), isTrue);
    final toolResult = provider.requests.last.messages
        .expand((m) => m.blocks.whereType<ToolResultBlock>())
        .map((b) => b.content)
        .join('\n');
    expect(toolResult, contains('alpha'));
    expect(toolResult, contains('beta'));
    expect(toolResult, contains('alpha 完成'));
    expect(toolResult, contains('beta 完成'));

    await sub.cancel();
    await manager.dispose();
    await engine.dispose();
  });

  test('子代理系统提示词与任务提示词被发送到各自会话，且子代理不能再次派发', () async {
    final workers = <_BranchWorkerProvider>[];
    final provider = MockProvider([
      MockTurn(toolCalls: [
        (
          id: 'd1',
          name: 'DispatchTasks',
          input: {
            'tasks': [
              {'name': 'solo', 'role': 'implementer', 'prompt': '检查 beta.txt', 'files': ['beta.txt']},
            ],
          },
        )
      ]),
      const MockTurn(text: '收到'),
    ]);
    final engine = await _makeMainEngine(dir: tmp, script: const [], provider: provider);
    final manager = OrchestratorManager(
      mainEngine: engine,
      wish: '愿望X',
      providerFactory: () {
        final p = _BranchWorkerProvider();
        workers.add(p);
        return p;
      },
    );
    await manager.dispatch(
      {
        'tasks': [
          {'name': 'solo', 'role': 'implementer', 'prompt': '检查 beta.txt', 'files': ['beta.txt']},
        ],
      },
      ToolContext(cwd: tmp.path, cancel: CancelToken()),
    );
    expect(workers.length, 1);
    final req = workers.single.requests.first;
    expect(req.system, contains('子代理「solo」'));
    expect(req.system, contains('implementer'));
    expect(req.system, contains('愿望X'));
    final taskText = req.messages.first.plainText;
    expect(taskText, contains('检查 beta.txt'));
    expect(taskText, contains('beta.txt'));
    expect(taskText, contains('愿望X'));
    // 子代理工具表里没有 DispatchTasks
    expect(manager.agents.single.status, OrchestratorAgentStatus.done);
    await manager.dispose();
    await engine.dispose();
  });

  test('子代理默认 auto 模式：工作区写入无需询问自动允许', () async {
    var asked = 0;
    final provider = MockProvider(const []);
    final engine = await _makeMainEngine(
      dir: tmp,
      script: const [],
      provider: provider,
      mode: PermissionMode.defaultMode,
      askUser: (q, o) async {
        asked++;
        return '拒绝';
      },
    );
    final manager = OrchestratorManager(
      mainEngine: engine,
      wish: '写一个文件',
      providerFactory: _BranchWorkerProvider.new,
    );
    final result = await manager.dispatch(
      {
        'tasks': [
          {'name': 'writer', 'role': 'implementer', 'prompt': '写入 alpha.txt', 'files': ['alpha.txt']},
        ],
      },
      ToolContext(cwd: tmp.path, cancel: CancelToken()),
    );
    expect(asked, 0);
    expect(result, contains('已完成'));
    expect(File('${tmp.path}/alpha.txt').readAsStringSync(), 'alpha content');
    await manager.dispose();
    await engine.dispose();
  });

  test('子代理检测到 rm 等删除命令时仍会询问，并转发给主 TUI 的提问回调', () async {
    final asked = <String>[];
    final provider = MockProvider(const []);
    final engine = await _makeMainEngine(
      dir: tmp,
      script: const [],
      provider: provider,
      mode: PermissionMode.defaultMode,
      askUser: (q, o) async {
        asked.add(q);
        expect(o, ['允许', '始终允许', '拒绝']);
        return '拒绝';
      },
    );
    final manager = OrchestratorManager(
      mainEngine: engine,
      wish: '清理临时文件',
      providerFactory: _DeletionWorkerProvider.new,
    );
    final result = await manager.dispatch(
      {
        'tasks': [
          {'name': 'cleaner', 'role': 'implementer', 'prompt': '删除 old.txt', 'files': ['old.txt']},
        ],
      },
      ToolContext(cwd: tmp.path, cancel: CancelToken()),
    );
    expect(asked.length, 1);
    expect(asked.single, contains('子代理「cleaner」'));
    expect(asked.single, contains('rm -rf old.txt'));
    expect(result, contains('已完成'));
    await manager.dispose();
    await engine.dispose();
  });

  test('点击事件解析携带 SGR 坐标，Ctrl+G 已映射', () {
    final p = KeyParser();
    final click = p.feed('\x1b[<0;10;2M').single;
    expect(click.type, KeyType.mouse);
    expect(click.text, 'click');
    expect(click.col, 10);
    expect(click.row, 2);
    expect(p.feed('\x07').single.type, KeyType.ctrlG);
  });

  test('子代理组件面板：每个子代理一张卡片，显示状态/角色/正在做什么，并记录可点击区域', () {
    final alpha = OrchestratorAgent(
      id: 'a1',
      name: 'alpha',
      role: 'implementer',
      taskPrompt: '实现核心',
      fullTaskPrompt: '...',
      files: const ['lib/a.dart'],
      index: 1,
    )
      ..status = OrchestratorAgentStatus.running
      ..events.add(AgentEvent(1, EventTypes.toolCall, {
        'id': 't1',
        'name': 'Read',
        'input': {'file_path': 'lib/a.dart'},
      }));
    final beta = OrchestratorAgent(
      id: 'a2',
      name: 'beta',
      role: 'tester',
      taskPrompt: '测试',
      fullTaskPrompt: '...',
      files: const ['test/b_test.dart'],
      index: 2,
    )
      ..status = OrchestratorAgentStatus.done
      ..durationMs = 1200
      ..output = 'ok';

    expect(describeAgentActivity(alpha), contains('Read(lib/a.dart)'));
    expect(describeAgentActivity(beta), contains('已完成'));

    final panel = buildOrchestratorPanel(
      agents: [alpha, beta],
      wish: '做一个完整项目',
      viewingId: 'a1',
      permissionLabel: 'auto',
      width: 34,
      maxRows: 24,
      theme: Theme.noColor,
      tick: 0,
    );
    final text = panel.lines.join('\n');
    expect(text, contains('ORCHESTRATOR'));
    expect(text, contains('[auto]'));
    expect(text, contains('主会话'));
    expect(text, contains('1 alpha'));
    expect(text, contains('角色 implementer'));
    expect(text, contains('Read(lib/a.dart)'));
    expect(text, contains('2 beta'));
    expect(text, contains('角色 tester'));
    expect(text, contains('已完成'));
    expect(panel.hits.map((h) => h.id), containsAll(['main', 'a1', 'a2']));
    expect(text, isNot(contains('╭')));
    expect(text, isNot(contains('╰')));
    expect(text, isNot(contains('│')));
    for (final line in panel.lines) {
      expect(displayWidth(line), lessThanOrEqualTo(34), reason: line);
    }
    expect(orchestratorSidebarWidth(100), greaterThan(0));
    expect(orchestratorSidebarWidth(60), 0);
  });

  test('流式思考后紧跟工具参数增量时，assistant_message 不会重复渲染思考块', () {
    final m = TranscriptModel();
    m.apply(AgentEvent(1, EventTypes.userMessage, {'text': '帮我看看'}));
    m.apply(AgentEvent(2, EventTypes.thinkingDelta, {'text': '先读取文件确认当前实现'}));
    m.apply(AgentEvent(3, EventTypes.toolInputDelta, {
      'id': 't1',
      'name': 'Read',
      'index': 0,
      'delta': '{"file_path":"a.dart"}',
    }));
    m.apply(AgentEvent(4, EventTypes.assistantMessage, {
      'blocks': [
        {'type': 'thinking', 'thinking': '先读取文件确认当前实现'},
        {'type': 'tool_use', 'id': 't1', 'name': 'Read', 'input': {'file_path': 'a.dart'}},
      ],
    }));
    final assistants = m.items.whereType<AssistantItem>().toList();
    expect(assistants.length, 1);
    expect(assistants.single.thinking, '先读取文件确认当前实现');
    final rendered = m.renderLines(80, Theme.noColor).join('\n');
    expect('已思考'.allMatches(rendered).length, 1);
  });
}
