import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:one_t_engine/one_t_engine.dart';
import 'package:test/test.dart';

import 'helpers.dart';

class CancelTestProvider implements ModelProvider {
  @override
  String get name => 'cancel-test';
  @override
  ProviderCapabilities capabilities(String model) => const ProviderCapabilities();
  @override
  Stream<ModelEvent> stream(ModelRequest request) {
    final c = StreamController<ModelEvent>();
    request.cancel?.addListener(() {
      if (!c.isClosed) {
        c.add(const ModelErrorEvent(CancelledError()));
        c.close();
      }
    });
    Future(() async {
      c.add(const TextDelta('部分输出'));
      await Future<void>.delayed(const Duration(seconds: 3));
      if (!c.isClosed) {
        c.add(const DoneEvent('end_turn'));
        await c.close();
      }
    });
    return c.stream;
  }
}

void main() {
  test('简单文本回复：事件顺序、状态与用量', () async {
    final h = await EngineHarness.create([
      const MockTurn(text: '你好，我是助手', inputTokens: 20, outputTokens: 10),
    ]);
    await h.engine.submit('hi');
    final types = h.events.map((e) => e.type).toList();
    expect(types, containsAllInOrder([
      EventTypes.sessionStarted,
      EventTypes.userMessage,
      EventTypes.turnStarted,
      EventTypes.assistantDelta,
      EventTypes.assistantMessage,
      EventTypes.turnCompleted,
    ]));
    expect(h.engine.state.messages.length, 2);
    expect(h.engine.state.messages.last.plainText, '你好，我是助手');
    expect(h.engine.state.usage.total, 30);
    expect(h.engine.state.running, false);
    // 第二个请求带上系统提示词与历史
    final req = h.provider.lastRequest;
    expect(req.system, contains('1t-code'));
    expect(req.messages.length, 1);
    expect(h.provider.requests.single.model, 'mock-1');
    await h.dispose();
  });

  test('工具循环：Read 自动放行，结果回传模型，再得到最终回复', () async {
    final h = await EngineHarness.create([
      MockTurn(toolCalls: [
        (id: 'c1', name: 'Read', input: {'file_path': 'data.txt'})
      ]),
      const MockTurn(text: '文件里写的是 hello'),
    ]);
    File('${h.dir.path}/data.txt').writeAsStringSync('hello\n');
    await h.engine.submit('读 data.txt');
    expect(h.asked, isEmpty); // 只读工具不问
    final result = h.events.firstWhere((e) => e.type == EventTypes.toolResult);
    expect(result.data['isError'], false);
    expect(result.data['content'], contains('hello'));
    expect(h.engine.state.messages.length, 4);
    expect(h.provider.requests.length, 2);
    // 第二次请求的历史里包含 tool_use 与 tool_result
    final second = h.provider.requests[1].messages;
    expect(second.last.blocks.single, isA<ToolResultBlock>());
    expect(h.engine.state.messages.last.plainText, '文件里写的是 hello');
    await h.dispose();
  });

  test('写工具触发权限询问，用户拒绝后把拒绝结果回传模型', () async {
    final h = await EngineHarness.create([
      MockTurn(toolCalls: [
        (id: 'c1', name: 'Write', input: {'file_path': 'out.txt', 'content': 'x'})
      ]),
      const MockTurn(text: '好的，不写了'),
    ]);
    h.autoAllow = false;
    await h.engine.submit('写文件');
    expect(h.asked.length, 1);
    expect(h.asked.single.tool, 'Write');
    expect(h.engine.state.messages.whereType<Message>().any((m) => m.plainText.contains('好的')), isTrue);
    final tr = h.events.firstWhere((e) => e.type == EventTypes.toolResult);
    expect(tr.data['isError'], true);
    expect(tr.data['content'], contains('拒绝'));
    expect(File('${h.dir.path}/out.txt').existsSync(), isFalse);
    expect(h.events.where((e) => e.type == EventTypes.permissionRequested).length, 1);
    expect(h.events.where((e) => e.type == EventTypes.permissionDecided).single.data['allow'], false);
    await h.dispose();
  });

  test('用户选择始终允许：写入成功、生成会话规则并持久化到项目配置', () async {
    final h = await EngineHarness.create([
      MockTurn(toolCalls: [
        (id: 'c1', name: 'Write', input: {'file_path': 'out.txt', 'content': 'hello'})
      ]),
      const MockTurn(text: '完成'),
    ]);
    h.autoAllow = true;
    h.autoAlways = true;
    await h.engine.submit('写文件');
    expect(File('${h.dir.path}/out.txt').readAsStringSync(), 'hello');
    expect(h.permissions.rules.any((r) => r.tool == 'Write' && r.action == DecisionKind.allow), isTrue);
    final settingsFile = File('${h.dir.path}/.1t-code/settings.local.json');
    expect(settingsFile.existsSync(), isTrue);
    final saved = jsonDecode(settingsFile.readAsStringSync()) as Map;
    expect((saved['permissions']['allow'] as List), contains('Write'));
    // 写前快照事件应在 toolResult 之前
    final cpIdx = h.events.indexWhere((e) => e.type == EventTypes.checkpoint);
    final trIdx = h.events.indexWhere((e) => e.type == EventTypes.toolResult);
    expect(cpIdx, greaterThan(0));
    expect(cpIdx, lessThan(trIdx));
    await h.dispose();
  });

  test('plan 模式拒绝写工具，不弹权限询问', () async {
    final h = await EngineHarness.create([
      MockTurn(toolCalls: [
        (id: 'c1', name: 'Write', input: {'file_path': 'x.txt', 'content': 'x'})
      ]),
      const MockTurn(text: 'plan 模式不能写，给你计划'),
    ], mode: PermissionMode.plan);
    await h.engine.submit('写');
    expect(h.asked, isEmpty);
    final tr = h.events.firstWhere((e) => e.type == EventTypes.toolResult);
    expect(tr.data['isError'], true);
    expect(tr.data['content'], contains('plan'));
    expect(File('${h.dir.path}/x.txt').existsSync(), isFalse);
    await h.dispose();
  });

  test('未知工具调用返回错误结果并继续', () async {
    final h = await EngineHarness.create([
      MockTurn(toolCalls: [(id: 'c1', name: 'Nope', input: {})]),
      const MockTurn(text: 'ok'),
    ]);
    await h.engine.submit('go');
    final tr = h.events.firstWhere((e) => e.type == EventTypes.toolResult);
    expect(tr.data['isError'], true);
    expect(tr.data['content'], contains('未知工具'));
    expect(h.engine.state.lastError, isNull);
    await h.dispose();
  });

  test('工具参数非法：由 schema 拦截并回传错误给模型', () async {
    final h = await EngineHarness.create([
      MockTurn(toolCalls: [
        (id: 'c1', name: 'Read', input: {'wrong': true})
      ]),
      const MockTurn(text: '修正参数'),
    ]);
    await h.engine.submit('go');
    final tr = h.events.firstWhere((e) => e.type == EventTypes.toolResult);
    expect(tr.data['isError'], true);
    expect(tr.data['content'], contains('参数校验失败'));
    await h.dispose();
  });

  test('可重试错误自动重试后成功', () async {
    final h = await EngineHarness.create([
      const MockTurn(error: RateLimitedError('busy')),
      const MockTurn(text: '重试成功'),
    ]);
    await h.engine.submit('hi');
    expect(h.provider.requests.length, 2);
    expect(h.events.where((e) => e.type == EventTypes.info).map((e) => e.data['message']).join(), contains('重试'));
    expect(h.engine.state.messages.last.plainText, '重试成功');
    expect(h.engine.state.lastError, isNull);
    await h.dispose();
  });

  test('不可重试错误直接结束并上报', () async {
    final h = await EngineHarness.create([
      const MockTurn(error: AuthError('bad key')),
    ]);
    await h.engine.submit('hi');
    expect(h.provider.requests.length, 1);
    final err = h.events.firstWhere((e) => e.type == EventTypes.error);
    expect(err.data['message'], contains('API Key'));
    expect(h.engine.state.running, false);
    expect(h.engine.state.lastError, contains('API Key'));
    await h.dispose();
  });

  test('达到最大轮次时结束并报错', () async {
    final h = await EngineHarness.create([
      MockTurn(toolCalls: [
        (id: 'c1', name: 'Glob', input: {'pattern': '*.nothing'})
      ]),
      MockTurn(toolCalls: [
        (id: 'c2', name: 'Glob', input: {'pattern': '*.nothing'})
      ]),
      const MockTurn(text: 'unused'),
    ], maxTurns: 2);
    await h.engine.submit('loop');
    final err = h.events.firstWhere((e) => e.type == EventTypes.error);
    expect(err.data['message'], contains('最大轮次'));
    await h.dispose();
  });

  test('取消：中间态被中断并发出 cancelled 与 turnCompleted', () async {
    final dir = await Directory.systemTemp.createTemp('1t_cancel_');
    final store = await SessionStore.create(cwd: dir.path, model: 'm', provider: 'p', home: '${dir.path}/h');
    final engine = Engine(EngineOptions(
      cwd: dir.path,
      settings: Settings(provider: 'mock', model: 'm'),
      provider: CancelTestProvider(),
      store: store,
      tools: buildBuiltinRegistry(),
      permissions: PermissionEngine(cwd: dir.path),
      sleep: (_) async {},
    ));
    final events = <AgentEvent>[];
    engine.events.listen(events.add);
    await engine.start();
    final f = engine.submit('hi');
    await Future<void>.delayed(const Duration(milliseconds: 200));
    engine.cancel();
    await f.timeout(const Duration(seconds: 5));
    expect(events.any((e) => e.type == EventTypes.cancelled), isTrue);
    expect(events.any((e) => e.type == EventTypes.turnCompleted), isTrue);
    expect(engine.state.running, false);
    await engine.dispose();
    await dir.delete(recursive: true);
  });

  test('TodoWrite 更新状态并发出 todoUpdated 事件', () async {
    final h = await EngineHarness.create([
      MockTurn(toolCalls: [
        (id: 'c1', name: 'TodoWrite', input: {
          'todos': [
            {'content': '步骤一', 'status': 'in_progress'},
            {'content': '步骤二', 'status': 'pending'},
          ]
        })
      ]),
      const MockTurn(text: '已记录'),
    ]);
    await h.engine.submit('plan');
    expect(h.engine.state.todos.length, 2);
    expect(h.engine.state.todos.first.content, '步骤一');
    expect(h.events.any((e) => e.type == EventTypes.todoUpdated), isTrue);
    await h.dispose();
  });

  test('Skill 工具从发现的 skills 加载正文', () async {
    final dir = await Directory('${Directory.systemTemp.path}').createTemp('1t_skill_');
    Directory('${dir.path}/.agent/skills/demo').createSync(recursive: true);
    File('${dir.path}/.agent/skills/demo/SKILL.md')
        .writeAsStringSync('---\nname: demo\ndescription: 演示用 skill\ntools: Read\n---\n# Demo 正文\n按步骤执行。\n');
    final skills = await SkillRegistry.discover(dir.path, home: '${dir.path}/home');
    expect(skills.find('demo')?.description, '演示用 skill');
    expect(skills.index.single.name, 'demo');
    await dir.delete(recursive: true);
  });

  test('Task 子代理拥有独立上下文并只回传最终文本', () async {
    final h = await EngineHarness.create([
      MockTurn(toolCalls: [
        (id: 'c1', name: 'Task', input: {'prompt': '子任务：查一下', 'description': '查询'})
      ]),
      const MockTurn(text: '子代理结果：42'),
      const MockTurn(text: '主代理最终回答'),
    ]);
    h.autoAllow = true;
    await h.engine.submit('请委派');
    final tr = h.events.firstWhere((e) => e.type == EventTypes.toolResult);
    expect(tr.data['isError'], false);
    expect(tr.data['content'], '子代理结果：42');
    // 子代理请求使用独立上下文：首条是子任务，且不包含主代理的历史消息
    expect(h.provider.requests[1].messages.first.plainText, '子任务：查一下');
    expect(h.provider.requests[1].messages.any((m) => m.plainText.contains('请委派')), isFalse);
    expect(h.engine.state.messages.last.plainText, '主代理最终回答');
    await h.dispose();
  });

  test('PreToolUse hook 可以阻止工具执行', () async {
    final fixture = File('test/fixtures/hook_block.dart').absolute.path.replaceAll('/', Platform.pathSeparator);
    final settings = Settings(
      provider: 'mock',
      model: 'mock-1',
      hooks: {
        HookEvents.preToolUse: [HookConfig(command: '${Platform.resolvedExecutable} "$fixture"', timeoutMs: 20000)],
      },
    );
    final h = await EngineHarness.create([
      MockTurn(toolCalls: [
        (id: 'c1', name: 'Read', input: {'file_path': 'a.txt'})
      ]),
      const MockTurn(text: 'hook 阻止了'),
    ], settings: settings, hooksBuilder: (cwd, s) => HookRunner(s, cwd));
    File('${h.dir.path}/a.txt').writeAsStringSync('secret');
    await h.engine.submit('read');
    final tr = h.events.firstWhere((e) => e.type == EventTypes.toolResult);
    expect(tr.data['isError'], true);
    expect(tr.data['content'], contains('hook'));
    expect(tr.data['content'], contains('blocked by test hook'));
    await h.dispose();
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('自动压缩：超过阈值时调用摘要并发出 contextCompacted', () async {
    final settings = Settings(provider: 'mock', model: 'mock-1', compactThreshold: 0.0000001, maxTurns: 10);
    final h = await EngineHarness.create([
      MockTurn(toolCalls: [
        (id: 'c1', name: 'Glob', input: {'pattern': '*.zzz'})
      ]),
      const MockTurn(text: '第一次完成'),
      const MockTurn(text: '- 摘要：用户做了某件事'),
      const MockTurn(text: '第二次完成'),
    ], settings: settings);
    await h.engine.submit('first');
    expect(h.engine.state.messages.length, 4);
    await h.engine.submit('second');
    final compacted = h.events.where((e) => e.type == EventTypes.contextCompacted).toList();
    expect(compacted, isNotEmpty);
    expect(compacted.first.data['summary'], contains('摘要'));
    expect(h.engine.state.compactionCount, 1);
    expect(h.engine.state.messages.first.plainText, contains('摘要'));
    expect(h.engine.state.messages.last.plainText, '第二次完成');
    await h.dispose();
  });

  test('resume：从事件日志重放状态', () async {
    final h = await EngineHarness.create([
      const MockTurn(text: '第一轮'),
    ]);
    await h.engine.submit('hello');
    final events = await h.store.loadEvents();
    final store2 = await SessionStore.open(h.store.sessionId, home: '${h.dir.path}/home');
    final engine2 = Engine(EngineOptions(
      cwd: h.dir.path,
      settings: Settings(provider: 'mock', model: 'mock-1'),
      provider: MockProvider([const MockTurn(text: '第二轮')]),
      store: store2,
      tools: buildBuiltinRegistry(),
      permissions: PermissionEngine(cwd: h.dir.path),
    ));
    await engine2.restoreFrom(events);
    expect(engine2.state.messages.length, 2);
    expect(engine2.state.messages.last.plainText, '第一轮');
    expect(engine2.state.running, false);
    await engine2.start();
    await engine2.submit('继续');
    expect(engine2.state.messages.length, 4);
    expect(engine2.state.messages.last.plainText, '第二轮');
    await engine2.dispose();
    await h.dispose();
  });
}
