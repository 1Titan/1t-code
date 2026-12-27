import 'dart:async';
import 'dart:io';

import 'package:one_t_code/one_t_code.dart';
import 'package:test/test.dart';

/// 慢速 provider：先吐一段文本，之后延迟结束；用于验证运行中 dispose 不崩溃。
class _SlowProvider implements ModelProvider {
  @override
  String get name => 'slow';
  @override
  ProviderCapabilities capabilities(String model) => const ProviderCapabilities();
  @override
  Stream<ModelEvent> stream(ModelRequest request) {
    final c = StreamController<ModelEvent>();
    Future(() async {
      c.add(const TextDelta('开始处理…'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (!c.isClosed) {
        c.add(const DoneEvent('end_turn'));
        await c.close();
      }
    });
    return c.stream;
  }
}

void main() {
  group('会话恢复后 transcript 回填', () {
    test('seedFromMessages 还原用户/助手/思考/工具调用与结果', () {
      final m = TranscriptModel();
      m.seedFromMessages([
        Message.user('修复 bug'),
        Message(Role.assistant, [
          ThinkingBlock('先看代码'),
          TextBlock('我先读文件'),
          ToolUseBlock(id: 't1', name: 'Read', input: {'file_path': 'a.dart'}),
          ToolUseBlock(id: 't2', name: 'Edit', input: {'file_path': 'a.dart', 'old_string': 'x', 'new_string': 'y'}),
        ]),
        Message(Role.tool, [ToolResultBlock(toolUseId: 't1', content: '     1\tline', isError: false)]),
        Message(Role.tool, [ToolResultBlock(toolUseId: 't2', content: 'Edited a.dart', isError: false)]),
        Message(Role.assistant, [TextBlock('修好了。')]),
        Message.user('[此前对话已压缩，摘要如下]\n之前做了很多事'),
      ]);
      expect(m.running, isFalse);
      expect(m.items.whereType<UserItem>().length, 1);
      expect(m.items.whereType<AssistantItem>().length, 2);
      final tools = m.items.whereType<ToolItem>().toList();
      expect(tools.length, 2);
      expect(tools[0].status, 'done');
      expect(tools[0].content, contains('line'));
      expect(tools[1].hasDiff, isTrue);
      expect(tools[1].diffOld, 'x');
      expect(tools[1].diffNew, 'y');
      expect(m.items.whereType<InfoItem>().last.text, contains('上下文已压缩'));
      final lines = m.renderLines(80, Theme.dark).map(stripAnsi).join('\n');
      expect(lines, contains('修复 bug'));
      expect(lines, contains('我先读文件'));
      expect(lines, contains('修好了。'));
      expect(lines, contains('✓ Read(a.dart)'));
      expect(lines, contains('✓ Edit(a.dart)'));
    });

    test('resume 启动的 TuiApp 会把历史填充到界面（/resume 切换后不再空白）', () async {
      final tmp = await Directory.systemTemp.createTemp('1t_seed_');
      final dataHome = Directory('${tmp.path}/data')..createSync();
      setDataHomeOverride(dataHome.path);
      try {
        final cwd = Directory('${tmp.path}/proj')..createSync();
        // 会话 A：用 MockProvider 产生两轮消息
        final settings = Settings(provider: 'mock', model: 'mock-1');
        final a = await bootstrap(
            cwd: cwd.path, settings: settings, mock: MockProvider([const MockTurn(text: '第一轮回答')]), loadMcp: false);
        await a.engine.submit('你好');
        final sid = a.engine.state.sessionId;
        await a.dispose();
        // 以 resume 方式重新启动（模拟 /resume 切换后的入口循环）
        final b = await bootstrap(
            cwd: cwd.path, settings: settings, mock: MockProvider(const []), resumeSessionId: sid, loadMcp: false);
        expect(b.engine.state.sessionId, sid);
        expect(b.engine.state.messages.length, 2);
        final app = TuiApp(b);
        expect(app.transcript.items.whereType<UserItem>().single.text, '你好');
        expect(app.transcript.items.whereType<AssistantItem>().single.text, '第一轮回答');
        await b.dispose();
      } finally {
        setDataHomeOverride(null);
        try {
          await tmp.delete(recursive: true);
        } on FileSystemException {
          // ignore
        }
      }
    });
  });

  group('运行中 dispose 不崩溃（/resume 切换回归）', () {
    test('回合进行中调用 dispose：等待收尾、不向已关闭事件流添加事件', () async {
      final dir = await Directory.systemTemp.createTemp('1t_disp_');
      final store = await SessionStore.create(cwd: dir.path, model: 'm', provider: 'slow', home: '${dir.path}/h');
      final engine = Engine(EngineOptions(
        cwd: dir.path,
        settings: Settings(provider: 'mock', model: 'm'),
        provider: _SlowProvider(),
        store: store,
        tools: buildBuiltinRegistry(),
        permissions: PermissionEngine(cwd: dir.path),
      ));
      await engine.start();
      final events = <AgentEvent>[];
      engine.events.listen(events.add);
      final run = engine.submit('开始').catchError((Object _) {});
      await Future<void>.delayed(const Duration(milliseconds: 80));
      // 模拟用户此时在 /resume 选择器里切换会话：旧引擎被 dispose
      await engine.dispose().timeout(const Duration(seconds: 6));
      await run.timeout(const Duration(seconds: 6));
      // 关闭后不再收到事件，也没有未捕获异常
      final countAfterClose = events.length;
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(events.length, countAfterClose);
      expect(events.any((e) => e.type == EventTypes.userMessage), isTrue);
      await dir.delete(recursive: true);
    }, timeout: const Timeout(Duration(seconds: 30)));
  });

  group('思考过程展示', () {
    test('思考结束显示更多预览（多行），并在之后空一行再显示工具调用', () {
      final m = TranscriptModel();
      final longThinking = List.generate(12, (i) => '第 $i 步思考：先检查文件 $i 的内容，再决定下一步动作。').join('\n');
      m.apply(AgentEvent(1, EventTypes.userMessage, {'text': '做事'}));
      m.apply(AgentEvent(2, EventTypes.thinkingDelta, {'text': longThinking}));
      m.apply(AgentEvent(3, EventTypes.assistantMessage, {'blocks': [{'type': 'thinking', 'thinking': longThinking}]}));
      m.apply(AgentEvent(4, EventTypes.toolCall, {'id': 't1', 'name': 'Read', 'input': {'file_path': 'a.txt'}}));
      m.apply(AgentEvent(5, EventTypes.toolResult, {'id': 't1', 'name': 'Read', 'content': '     1\tx', 'isError': false, 'durationMs': 1}));
      final lines = m.renderLines(60, Theme.noColor);
      final thinkIdx = lines.indexWhere((l) => l.contains('✻ 已思考'));
      expect(thinkIdx, greaterThan(0));
      // 预览超过 1 行（旧版只有一行摘要）且最多 8 行
      final previewEnd = thinkIdx + 1;
      var count = 0;
      while (previewEnd + count < lines.length && lines[previewEnd + count].trim().isNotEmpty && !lines[previewEnd + count].contains('Read(')) {
        count++;
      }
      expect(count, greaterThanOrEqualTo(3));
      expect(count, lessThanOrEqualTo(9)); // 最多 8 行预览 + 1 行省略号
      expect(lines.sublist(thinkIdx, thinkIdx + 1 + count).join('\n'), contains('第 0 步思考'));
      // 思考块之后有空行
      final toolIdx = lines.indexWhere((l) => l.contains('Read('));
      expect(toolIdx, greaterThan(thinkIdx));
      expect(lines[toolIdx - 1], isEmpty);
      expect(lines[toolIdx - 2].trim(), isNotEmpty);
    });

    test('流式思考中显示最近的多行内容', () {
      final m = TranscriptModel();
      final thinking = List.generate(10, (i) => 'stream line $i').join('\n');
      m.apply(AgentEvent(1, EventTypes.thinkingDelta, {'text': thinking}));
      final lines = m.renderLines(50, Theme.noColor);
      expect(lines.first, contains('✻ 思考中…'));
      expect(lines.first, contains('已思考 ${thinking.length} 字'));
      final preview = lines.skip(1).where((l) => l.trim().isNotEmpty).toList();
      expect(preview.length, greaterThanOrEqualTo(3));
      expect(preview.length, lessThanOrEqualTo(9)); // 最多 8 行预览 + 1 行省略号
      expect(lines.join('\n'), contains('stream line 9')); // 流式看最近的
    });

    test('有正文的助手消息：正文后附带思考预览，之后空一行', () {
      final m = TranscriptModel();
      m.apply(AgentEvent(1, EventTypes.thinkingDelta, {'text': '一段比较长的思考内容，决定写一个文件并运行测试。'}));
      m.apply(AgentEvent(2, EventTypes.assistantDelta, {'text': '好的，我来处理。'}));
      m.apply(AgentEvent(3, EventTypes.assistantMessage, {
        'blocks': [
          {'type': 'thinking', 'thinking': '一段比较长的思考内容，决定写一个文件并运行测试。'},
          {'type': 'text', 'text': '好的，我来处理。'},
        ]
      }));
      m.apply(AgentEvent(4, EventTypes.toolCall, {'id': 't1', 'name': 'Glob', 'input': {'pattern': '*.dart'}}));
      m.apply(AgentEvent(5, EventTypes.toolResult, {'id': 't1', 'name': 'Glob', 'content': 'a.dart', 'isError': false, 'durationMs': 0}));
      final lines = m.renderLines(70, Theme.noColor);
      final joined = lines.join('\n');
      expect(joined, contains('好的，我来处理。'));
      expect(joined, contains('✻ 已思考'));
      expect(joined, contains('决定写一个文件并运行测试'));
      final globIdx = lines.indexWhere((l) => l.contains('Glob('));
      expect(lines[globIdx - 1], isEmpty);
    });
  });

  group('TODO 右侧边栏', () {
    test('宽度规则：没有任务或屏幕过窄时不显示', () {
      expect(todoSidebarWidth(120, 0), 0);
      expect(todoSidebarWidth(60, 3), 0);
      expect(todoSidebarWidth(120, 3), inInclusiveRange(24, 34));
      expect(todoSidebarWidth(80, 1), inInclusiveRange(24, 34));
    });

    test('侧边栏内容：标题进度、状态图标、折行、超出行数时提示剩余，宽度不超限', () {
      final todos = [
        const TodoItem(content: '梳理需求与约束', status: 'completed'),
        const TodoItem(content: '编写一个比较长的任务标题用来验证折行是否正常工作', status: 'in_progress'),
        for (var i = 0; i < 8; i++) TodoItem(content: '剩余任务 $i', status: 'pending'),
      ];
      const w = 26;
      final lines = buildTodoSidebarLines(todos: todos, width: w, maxRows: 8, theme: Theme.dark);
      expect(lines.length, lessThanOrEqualTo(8));
      for (final l in lines) {
        expect(displayWidth(l), lessThanOrEqualTo(w), reason: stripAnsi(l));
      }
      final plain = lines.map(stripAnsi).toList();
      expect(plain.first, contains('任务'));
      expect(plain.first, contains('1/${todos.length}'));
      expect(plain.join('\n'), contains('☑ 梳理需求与约束'));
      expect(plain.join('\n'), contains('◐ 编写一个比较长的任务'));
      // 放不下的任务：要么显示剩余提示，要么被截断但不超过 maxRows
      expect(lines.length, 8);
      // 无颜色主题不输出 ANSI
      final noColor = buildTodoSidebarLines(todos: todos, width: w, maxRows: 6, theme: Theme.noColor);
      expect(noColor.any((l) => l.contains('\x1b[')), isFalse);
      // 空列表返回空
      expect(buildTodoSidebarLines(todos: const [], width: w, maxRows: 5, theme: Theme.dark), isEmpty);
    });

    test('全部任务都放得下时完整显示且不出现省略提示', () {
      final todos = [
        const TodoItem(content: 'A', status: 'completed'),
        const TodoItem(content: 'B', status: 'in_progress'),
        const TodoItem(content: 'C', status: 'pending'),
      ];
      final lines = buildTodoSidebarLines(todos: todos, width: 24, maxRows: 10, theme: Theme.dark).map(stripAnsi).toList();
      expect(lines.length, 4);
      expect(lines.join('\n'), contains('1/3'));
      expect(lines.join('\n'), contains('☑ A'));
      expect(lines.join('\n'), contains('◐ B'));
      expect(lines.join('\n'), contains('☐ C'));
      expect(lines.join('\n'), isNot(contains('还有')));
    });
  });

  group('模型上下文窗口目录', () {
    test('按模型给出真实上下文大小，而不是所有模型默认 128k', () {
      int? ctx(String m) => lookupModelSpec(m)?.contextWindow;
      // Anthropic
      expect(ctx('claude-sonnet-4-5'), 200000);
      expect(ctx('claude-opus-5'), 1000000);
      expect(ctx('claude-sonnet-4-6'), 1000000);
      // OpenAI
      expect(ctx('gpt-5'), 400000);
      expect(ctx('gpt-5-codex'), 400000);
      expect(ctx('gpt-5.4'), 1048576);
      expect(ctx('gpt-5.4-mini'), 400000);
      expect(ctx('gpt-4.1'), 1047576);
      expect(ctx('gpt-4o'), 128000);
      expect(ctx('o3'), 200000);
      // Gemini
      expect(ctx('gemini-2.5-pro'), 1048576);
      expect(ctx('gemini-3-pro'), 1048576);
      // DeepSeek（含用户当前使用的模型名）
      expect(ctx('deepseek-v4.1-flash-1214'), 1000000);
      expect(ctx('deepseek-chat'), 65536);
      expect(ctx('deepseek-r1'), 65536);
      // Qwen
      expect(ctx('qwen3-coder-next'), 262144);
      expect(ctx('qwen3-coder-plus'), 262144);
      expect(ctx('qwen3.5-plus'), 1000000);
      expect(ctx('qwen-plus'), 1000000);
      expect(ctx('qwen3-max'), 262144);
      // Kimi / GLM / Grok / Llama / Mistral
      expect(ctx('kimi-k2.5'), 262144);
      expect(ctx('kimi-k3'), 1000000);
      expect(ctx('glm-5'), 200000);
      expect(ctx('glm-5.2'), 1000000);
      expect(ctx('glm-4.6'), 200000);
      expect(ctx('grok-4.3'), 1000000);
      expect(ctx('grok-4.5'), 500000);
      expect(ctx('llama-3.3-70b'), 131072);
      expect(ctx('mistral-large-3'), 262144);
      // 未知模型：目录不命中
      expect(lookupModelSpec('my-private-model-xyz'), isNull);
    });

    test('provider capabilities 使用目录值；未知模型按保守默认；配置可覆盖', () {
      final chat = OpenAiChatProvider(apiKey: '', baseUrl: 'http://x');
      expect(chat.capabilities('deepseek-v4.1-flash-1214').contextWindow, 1000000);
      expect(chat.capabilities('qwen3-coder-next').contextWindow, 262144);
      expect(chat.capabilities('deepseek-chat').contextWindow, 65536);
      // 未知模型使用保守默认 64k（不是统一的 128k）
      expect(chat.capabilities('unknown-model').contextWindow, 64000);
      final anthropic = AnthropicProvider(apiKey: 'k');
      expect(anthropic.capabilities('claude-sonnet-4-5').contextWindow, 200000);
      expect(anthropic.capabilities('claude-opus-5').contextWindow, 1000000);
      final responses = OpenAiResponsesProvider(apiKey: 'k');
      expect(responses.capabilities('gpt-5').contextWindow, 400000);
      expect(responses.capabilities('gpt-4.1').contextWindow, 1047576);

      // 配置覆盖：models.<name> 精确优先，'*' 兜底
      final overridden = OverriddenProvider(chat, const {
        '*': ModelOverride(contextWindow: 32000),
        'deepseek-v4.1-flash-1214': ModelOverride(contextWindow: 500000, maxOutputTokens: 16384),
      });
      expect(overridden.capabilities('deepseek-v4.1-flash-1214').contextWindow, 500000);
      expect(overridden.capabilities('deepseek-v4.1-flash-1214').maxOutputTokens, 16384);
      expect(overridden.capabilities('some-other-model').contextWindow, 32000);
      expect(overridden.capabilities('qwen3-coder-next').contextWindow, 32000);

      // 从 settings JSON 解析 models 覆盖
      final pc = ProviderConfig.fromJson({
        'type': 'openai-compatible',
        'baseUrl': 'http://x',
        'models': {
          'my-model': {'contextWindow': 200000, 'maxOutputTokens': 8192}
        },
      });
      expect(pc.models['my-model']?.contextWindow, 200000);
    });
  });
}
