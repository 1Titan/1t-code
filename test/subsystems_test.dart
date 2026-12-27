import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:one_t_code/one_t_code.dart';
import 'package:test/test.dart';

import 'helpers.dart';

Future<({HttpServer server, List<Map<String, dynamic>> bodies})> _startCaptureServer() async {
  final bodies = <Map<String, dynamic>>[];
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((req) async {
    final text = await utf8.decoder.bind(req).join();
    try {
      bodies.add((jsonDecode(text) as Map).cast<String, dynamic>());
    } on FormatException {
      bodies.add({});
    }
    req.response.headers.contentType = ContentType('text', 'event-stream', charset: 'utf-8');
    req.response.write('event: response.completed\n'
        'data: {"type":"response.completed","response":{"usage":{"input_tokens":1,"output_tokens":1}}}\n\n');
    await req.response.close();
  });
  return (server: server, bodies: bodies);
}

void main() {
  group('思考强度挡位与 JSON 序列化', () {
    test('挡位对应真实 JSON 值', () {
      expect(ThinkingLevel.values.map((l) => l.label).toList(), ['off', 'low', 'medium', 'high', 'max']);
      expect(ThinkingLevel.off.anthropicJson, {'type': 'disabled'});
      expect(ThinkingLevel.low.anthropicJson, {'type': 'enabled', 'budget_tokens': 1024});
      expect(ThinkingLevel.medium.anthropicJson, {'type': 'enabled', 'budget_tokens': 4096});
      expect(ThinkingLevel.high.anthropicJson, {'type': 'enabled', 'budget_tokens': 12000});
      expect(ThinkingLevel.max.anthropicJson, {'type': 'enabled', 'budget_tokens': 24000});
      expect(ThinkingLevel.off.effort, 'none');
      expect(ThinkingLevel.medium.effort, 'medium');
      expect(ThinkingLevel.max.effort, 'xhigh');
      expect(ThinkingLevel.high.openAiReasoningJson, {'effort': 'high'});
      expect(ThinkingLevel.parse('High'), ThinkingLevel.high);
      expect(ThinkingLevel.parse('最高'), ThinkingLevel.max);
      expect(ThinkingLevel.parse('bogus'), ThinkingLevel.medium);
      expect(ThinkingLevel.medium.jsonPreview, contains('budget_tokens=4096'));
      expect(ThinkingLevel.medium.jsonPreview, contains('reasoning.effort="medium"'));
    });

    test('Anthropic 请求体：thinking 字段、预算上限与能力开关', () {
      final p = AnthropicProvider(apiKey: 'k');
      final base = ModelRequest(
        model: 'claude-sonnet-4-5',
        system: '',
        messages: [Message.user('hi')],
        tools: const [],
        thinking: ThinkingLevel.high,
      );
      final body = p.buildBody(base);
      expect(body['thinking'], {'type': 'enabled', 'budget_tokens': 12000});
      // budget 必须小于 max_tokens
      final capped = p.buildBody(ModelRequest(
        model: 'claude-sonnet-4-5',
        system: '',
        messages: [Message.user('hi')],
        tools: const [],
        maxTokens: 2000,
        thinking: ThinkingLevel.high,
      ));
      expect(capped['thinking'], {'type': 'enabled', 'budget_tokens': 1999});
      // max_tokens 太小时退回关闭
      final tooSmall = p.buildBody(ModelRequest(
        model: 'claude-sonnet-4-5',
        system: '',
        messages: [Message.user('hi')],
        tools: const [],
        maxTokens: 1024,
        thinking: ThinkingLevel.high,
      ));
      expect(tooSmall['thinking'], {'type': 'disabled'});
      // 关闭挡位
      final off = p.buildBody(ModelRequest(
        model: 'claude-sonnet-4-5',
        system: '',
        messages: [Message.user('hi')],
        tools: const [],
        thinking: ThinkingLevel.off,
      ));
      expect(off['thinking'], {'type': 'disabled'});
      // 未指定挡位/模型不支持 thinking 时不发送该字段
      expect(p.buildBody(base).containsKey('thinking'), isTrue);
      final noThink = AnthropicProvider(apiKey: 'k', modelCapabilities: const {
        'plain-model': ProviderCapabilities(supportsThinking: false),
      });
      expect(
        noThink
            .buildBody(ModelRequest(
              model: 'plain-model',
              system: '',
              messages: [Message.user('hi')],
              tools: const [],
              thinking: ThinkingLevel.high,
            ))
            .containsKey('thinking'),
        isFalse,
      );
    });

    test('OpenAI Chat 请求体：reasoning_effort', () {
      final p = OpenAiChatProvider(apiKey: 'k', baseUrl: 'http://localhost');
      ModelRequest req(ThinkingLevel? t) => ModelRequest(
            model: 'm',
            system: '',
            messages: [Message.user('hi')],
            tools: const [],
            thinking: t,
          );
      expect(p.buildBody(req(ThinkingLevel.high))['reasoning_effort'], 'high');
      expect(p.buildBody(req(ThinkingLevel.off))['reasoning_effort'], 'none');
      expect(p.buildBody(req(ThinkingLevel.max))['reasoning_effort'], 'xhigh');
      expect(p.buildBody(req(null)).containsKey('reasoning_effort'), isFalse);
    });

    test('OpenAI Responses 请求体：reasoning.effort', () async {
      final srv = await _startCaptureServer();
      try {
        final p = OpenAiResponsesProvider(apiKey: 'k', baseUrl: 'http://127.0.0.1:${srv.server.port}');
        await p
            .stream(ModelRequest(
              model: 'gpt-5',
              system: '',
              messages: [Message.user('hi')],
              tools: const [],
              thinking: ThinkingLevel.max,
            ))
            .toList();
        await p
            .stream(ModelRequest(
              model: 'gpt-5',
              system: '',
              messages: [Message.user('hi')],
              tools: const [],
              thinking: null,
            ))
            .toList();
        expect(srv.bodies[0]['reasoning'], {'effort': 'xhigh'});
        expect(srv.bodies[1].containsKey('reasoning'), isFalse);
      } finally {
        await srv.server.close(force: true);
      }
    });

    test('引擎切换思考挡位：发出事件并用于后续请求', () async {
      final h = await EngineHarness.create([const MockTurn(text: '一'), const MockTurn(text: '二')]);
      expect(h.engine.thinkingLevel, ThinkingLevel.medium);
      await h.engine.submit('第一轮');
      expect(h.provider.requests[0].thinking, ThinkingLevel.medium);

      await h.engine.setThinkingLevel(ThinkingLevel.max);
      expect(h.engine.state.thinkingLevel, ThinkingLevel.max);
      expect(h.events.where((e) => e.type == EventTypes.thinkingLevelChanged).single.data['level'], 'max');

      await h.engine.submit('第二轮');
      expect(h.provider.requests[1].thinking, ThinkingLevel.max);
      expect(h.provider.requests[1].messages.last.plainText, '第二轮');
      await h.dispose();
    });
  });

  group('/thinking 覆盖组件', () {
    test('磁吸挡位吸附与移动', () {
      expect(snapThinkingIndex(1.4, 5), 1);
      expect(snapThinkingIndex(1.5, 5), 2);
      expect(snapThinkingIndex(-3, 5), 0);
      expect(snapThinkingIndex(99, 5), 4);
      final o = ThinkingOverlay(ThinkingLevel.medium);
      expect(o.index, 2);
      o.moveBy(-1);
      expect(o.level, ThinkingLevel.low);
      o.moveBy(-10);
      expect(o.level, ThinkingLevel.off);
      o.setLabel('最高');
      expect(o.level, ThinkingLevel.max);
      o.moveBy(1);
      expect(o.level, ThinkingLevel.max);
      o.snapTo(3.6);
      expect(o.level, ThinkingLevel.max);
      expect(o.setLabel('不存在'), isFalse);
      expect(o.level, ThinkingLevel.max);
    });

    test('绘制覆盖整个输入栏区域且不越界', () {
      for (final theme in [Theme.dark, Theme.noColor]) {
        for (final height in [3, 4, 5, 6]) {
          final screen = Screen(cols: 80, rows: 24);
          for (var r = 0; r < 24; r++) {
            screen.put(r, 0, 'old-line-$r');
          }
          final overlay = ThinkingOverlay(ThinkingLevel.medium);
          drawThinkingOverlay(screen, top: 18, height: height, cols: 80, overlay: overlay, theme: theme);
          for (var r = 18; r < 18 + height; r++) {
            expect(screen.lines[r], isNot(contains('old-line-$r')));
            expect(displayWidth(screen.lines[r]), lessThanOrEqualTo(80));
          }
          expect(screen.lines[17], contains('old-line-17'));
          if (18 + height < 24) {
            expect(screen.lines[18 + height], contains('old-line-${18 + height}'));
          }
          final drawn = screen.lines.sublist(18, 18 + height).join('\n');
          expect(drawn, contains('思考强度'));
          for (final l in ThinkingLevel.values) {
            expect(drawn, contains(l.displayName));
          }
          expect(drawn, contains('budget_tokens=4096'));
          expect(drawn, contains('reasoning.effort="medium"'));
          if (theme == Theme.noColor) expect(drawn.contains('\x1b['), isFalse);
        }
      }
      // 高度 5 时展示挡位说明
      final screen = Screen(cols: 100, rows: 24);
      drawThinkingOverlay(
          screen, top: 10, height: 5, cols: 100, overlay: ThinkingOverlay(ThinkingLevel.low), theme: Theme.dark);
      expect(screen.lines.sublist(10, 15).join('\n'), contains(ThinkingLevel.low.description));
      expect(screen.lines.sublist(10, 15).join('\n'), contains('budget_tokens=1024'));
    });

    test('/thinking 已注册为内置命令', () {
      expect(builtinCommands.containsKey('/thinking'), isTrue);
    });
  });

  group('项目指令自动注入（CLAUDE.md / AGENTS.md / 1t.md）', () {
    test('每次请求重新读取；同轮工具修改文件后下一次请求立即生效', () async {
      final h = await EngineHarness.create([
        MockTurn(toolCalls: [
          (
            id: 'w1',
            name: 'Write',
            input: {'file_path': '1t.md', 'content': '# 项目规则 v2', 'description': '更新项目规则'}
          )
        ]),
        const MockTurn(text: '完成'),
      ]);
      File('${h.dir.path}/CLAUDE.md').writeAsStringSync('Claude 规则 v1');
      File('${h.dir.path}/AGENTS.md').writeAsStringSync('AGENTS 规则 v1');
      File('${h.dir.path}/1t.md').writeAsStringSync('项目 1t 规则 v1');

      await h.engine.submit('更新规则');
      expect(h.provider.requests.length, 2);
      final first = h.provider.requests[0].system;
      expect(first, contains('Claude 规则 v1'));
      expect(first, contains('AGENTS 规则 v1'));
      expect(first, contains('项目 1t 规则 v1'));
      final second = h.provider.requests[1].system;
      expect(second, contains('# 项目规则 v2'));
      expect(second, isNot(contains('项目 1t 规则 v1')));
      await h.dispose();
    });

    test('跨轮次：新增、修改、删除都在下一次请求反映，且不重复注入', () async {
      final h = await EngineHarness.create([const MockTurn(text: 'a'), const MockTurn(text: 'b')]);
      File('${h.dir.path}/CLAUDE.md').writeAsStringSync('claude-one');
      File('${h.dir.path}/AGENTS.md').writeAsStringSync('agents-one');

      await h.engine.submit('第一轮');
      final first = h.provider.requests[0].system;
      expect(first, contains('claude-one'));
      expect(first, contains('agents-one'));
      expect('claude-one'.allMatches(first).length, 1);

      File('${h.dir.path}/CLAUDE.md').writeAsStringSync('claude-two');
      File('${h.dir.path}/AGENTS.md').deleteSync();
      File('${h.dir.path}/1t.md').writeAsStringSync('one-t-new');

      await h.engine.submit('第二轮');
      final second = h.provider.requests[1].system;
      expect(second, contains('claude-two'));
      expect(second, isNot(contains('claude-one')));
      expect(second, isNot(contains('agents-one')));
      expect(second, contains('one-t-new'));
      await h.dispose();
    });
  });

  group('Skill 命令化（.agent/skills/*/SKILL.md）', () {
    test('扫描 .agent/skills/<目录名>/SKILL.md，目录名即命令名；不扫描 .agents/skills', () async {
      final ws = await Directory.systemTemp.createTemp('1t_skillcmd_');
      addTearDown(() async {
        try {
          await ws.delete(recursive: true);
        } on FileSystemException {
          // 忽略
        }
      });
      Directory('${ws.path}/.agent/skills/deploy').createSync(recursive: true);
      File('${ws.path}/.agent/skills/deploy/SKILL.md').writeAsStringSync(
          '---\nname: 忽略此名\ndescription: "部署到测试环境"\n---\n# 部署步骤\n1. 构建\n2. 发布');
      Directory('${ws.path}/.agent/skills/empty').createSync(recursive: true);
      File('${ws.path}/.agent/skills/empty/SKILL.md').writeAsStringSync('---\nname: empty\n---\n   \n');
      Directory('${ws.path}/.agents/skills/plural').createSync(recursive: true);
      File('${ws.path}/.agents/skills/plural/SKILL.md').writeAsStringSync('plural body');

      final cmds = await discoverSkillCommands(ws.path);
      expect(cmds.keys.toList(), ['deploy']);
      final deploy = cmds['deploy']!;
      expect(deploy.name, 'deploy');
      expect(deploy.description, '部署到测试环境');
      expect(deploy.body, contains('# 部署步骤'));
      expect(deploy.body, isNot(contains('name: 忽略此名')));
      expect(deploy.path, endsWith('SKILL.md'));

      final withArgs = deploy.composeMessage('  发布到 staging  ');
      expect(withArgs, startsWith('<skill name="deploy" path="${deploy.path}">'));
      expect(withArgs, contains('# 部署步骤'));
      expect(withArgs, contains('</skill>'));
      expect(withArgs, endsWith('用户消息：发布到 staging'));
      final noArgs = deploy.composeMessage('  ');
      expect(noArgs, contains('用户消息：请按该 skill 的说明执行。'));
    });

    test('plain REPL 输入 /xxx 时把 SKILL.md 与用户消息一并发送给模型', () async {
      final tmp = await Directory.systemTemp.createTemp('1t_skillplain_');
      setDataHomeOverride('${tmp.path}/data');
      addTearDown(() async {
        setDataHomeOverride(null);
        try {
          await tmp.delete(recursive: true);
        } on FileSystemException {
          // 忽略
        }
      });
      Directory('${tmp.path}/ws/.agent/skills/demo').createSync(recursive: true);
      File('${tmp.path}/ws/.agent/skills/demo/SKILL.md').writeAsStringSync('---\ndescription: 演示\n---\nSKILL-BODY-1');
      final outText = StringBuffer();
      final errText = StringBuffer();
      final mock = MockProvider([const MockTurn(text: '按 skill 处理完毕')]);
      final c = StreamController<List<int>>();
      final outSink = IOSink(c.sink);
      final c2 = StreamController<List<int>>();
      final errSink = IOSink(c2.sink);
      final f1 = c.stream.transform(utf8.decoder).join();
      final f2 = c2.stream.transform(utf8.decoder).join();
      final code = await runPlainRepl(
        cwd: '${tmp.path}/ws',
        settings: Settings(provider: 'mock', model: 'mock-1'),
        mock: mock,
        input: Stream.fromIterable(['/demo 处理这个问题', '/quit']),
        output: outSink,
        errorOutput: errSink,
        interactive: false,
        loadMcp: false,
      );
      await outSink.flush();
      await outSink.close();
      await errSink.flush();
      await errSink.close();
      await c.close();
      await c2.close();
      outText.write(await f1);
      errText.write(await f2);
      expect(code, 0);
      expect(mock.requests, isNotEmpty);
      final sent = mock.requests.first.messages.last.plainText;
      expect(sent, contains('<skill name="demo"'));
      expect(sent, contains('SKILL-BODY-1'));
      expect(sent, endsWith('用户消息：处理这个问题'));
      expect(outText.toString(), contains('按 skill 处理完毕'));
    });
  });

  group('指令遵循与记忆静默', () {
    test('系统提示词约束寒暄不调用工具、不扫描项目；项目指令注明仅作背景参考', () {
      final prompt = buildSystemPrompt(const PromptInput(cwd: '/p', mode: PermissionMode.defaultMode));
      expect(prompt, contains('寒暄'));
      expect(prompt, contains('不要调用任何工具'));
      expect(prompt, contains('不擅自扩大范围'));
      expect(prompt, contains('<thinking>'));
      final mem = formatMemoryFiles(const [MemoryFile('/p/AGENTS.md', '启动协议：扫描项目')]);
      expect(mem, contains('仅作为相关任务的背景规则参考'));
      expect(mem, contains('不需要执行其中的启动、扫描或加载流程'));
      final draft = buildMemoryDraftPrompt(
        currentMemory: '',
        input: const TurnMemoryInput(cwd: '/p', sessionId: 's', userMessage: '你好', assistantReply: '你好'),
      );
      expect(draft, contains('寒暄问候'));
      expect(draft, contains('不要写入记忆'));
    });
  });

  group('思考顺序、动画与流式落盘性能', () {
    test('思考块显示在正文之前；流式阶段同时显示动画图标与已思考字数', () {
      final m = TranscriptModel();
      m.apply(AgentEvent(1, EventTypes.userMessage, {'text': '你好'}));
      m.apply(AgentEvent(2, EventTypes.thinkingDelta, {'text': '用户说你好'}));
      final streaming = m.renderLines(80, Theme.noColor, frame: 0).map(stripAnsi).toList();
      expect(streaming.indexWhere((l) => l.contains('✻ 思考中…')), greaterThanOrEqualTo(0));
      expect(streaming.join('\n'), contains('已思考 ${'用户说你好'.length} 字'));
      // 动画：不同 frame 图标会变化
      final f1 = m.renderLines(80, Theme.noColor, frame: 1).join('\n');
      expect(f1, contains('${TranscriptModel.thinkingGlyph(1)} 思考中…'));
      expect(TranscriptModel.thinkingGlyph(0), isNot(TranscriptModel.thinkingGlyph(1)));

      // 正文开始流式输出：思考仍在上方，正文在下，且带光标
      m.apply(AgentEvent(3, EventTypes.assistantDelta, {'text': '你好！'}));
      final both = m.renderLines(80, Theme.noColor).map(stripAnsi).toList();
      final thinkIdx = both.indexWhere((l) => l.contains('思考中…'));
      final textIdx = both.indexWhere((l) => l.contains('你好！'));
      expect(thinkIdx, greaterThanOrEqualTo(0));
      expect(textIdx, greaterThan(thinkIdx));

      // 结束后：思考块仍在正文上方，之间有空白行
      m.apply(AgentEvent(4, EventTypes.assistantMessage, {
        'blocks': [
          {'type': 'thinking', 'thinking': '用户说你好'},
          {'type': 'text', 'text': '你好！'}
        ]
      }));
      final done = m.renderLines(80, Theme.noColor).map(stripAnsi).toList();
      final doneThink = done.indexWhere((l) => l.contains('✻ 已思考'));
      final doneText = done.indexWhere((l) => l.contains('你好！'));
      expect(doneThink, greaterThanOrEqualTo(0));
      expect(doneText, greaterThan(doneThink));
      expect(done.sublist(doneThink, doneText).any((l) => l.isEmpty), isTrue);
    });

    test('流式增量事件不逐条重写会话文件，结构性事件/显式 flush 时一次落盘', () async {
      final tmp = await Directory.systemTemp.createTemp('1t_sess_perf_');
      addTearDown(() async {
        try {
          await tmp.delete(recursive: true);
        } on FileSystemException {
          // 忽略
        }
      });
      final home = '${tmp.path}/home';
      final store = await SessionStore.create(cwd: tmp.path, model: 'm', provider: 'mock', home: home);
      await store.append(AgentEvent.draft(EventTypes.userMessage, {'text': '问题'}));
      final before = File(store.filePath).readAsStringSync();
      for (var i = 0; i < 500; i++) {
        await store.append(AgentEvent.draft(EventTypes.assistantDelta, {'text': '字'}));
      }
      // 500 个增量后文件未被逐条重写
      expect(File(store.filePath).readAsStringSync(), before);
      expect(store.lastSeq, 501);
      // 结构性事件（assistant_message）触发一次性落盘，包含全部增量
      await store.append(AgentEvent.draft(EventTypes.assistantMessage, {
        'blocks': [
          {'type': 'text', 'text': '字' * 500}
        ]
      }));
      final saved = jsonDecode(File(store.filePath).readAsStringSync()) as Map;
      expect((saved['events'] as List).length, 502);
      // flush 落盘尾部增量
      await store.append(AgentEvent.draft(EventTypes.thinkingDelta, {'text': '尾'}));
      await store.flush();
      final saved2 = jsonDecode(File(store.filePath).readAsStringSync()) as Map;
      expect((saved2['events'] as List).length, 503);
    });
  });

  group('信息弹窗（/stats、/context 等展示类命令）', () {
    test('长文本自动折行、可滚动窗口与位置提示、窄屏与无 ANSI 都不溢出', () {
      final lines = <String>[
        '会话统计',
        for (var i = 0; i < 30; i++) '  row $i ${'很长的说明内容' * 8}',
      ];
      final modal = InfoModalState('会话统计', lines);
      final screen = Screen(cols: 80, rows: 24);
      drawInfoModal(screen, cols: 80, rows: 24, modal: modal, theme: Theme.noColor);
      final out = screen.lines.join('\n');
      for (final l in screen.lines) {
        expect(displayWidth(l), lessThanOrEqualTo(80));
      }
      expect(out, contains('会话统计'));
      expect(out, contains('row 0'));
      expect(out, matches(RegExp(r'\d+-\d+ / \d+')));
      expect(out, contains('关闭'));
      // 有边框的弹窗行：去掉行首空格后应首尾为竖线/圆角
      final boxRows = screen.lines.where((l) => l.trim().isNotEmpty).toList();
      expect(boxRows.first.trimLeft().startsWith('╭'), isTrue);
      expect(boxRows.any((l) => l.trimLeft().startsWith('╰')), isTrue);
      // 长行被折成多行（不会单行超宽）
      expect(out.split('\n').where((l) => l.contains('很长的说明内容')).length, greaterThan(10));

      // 向下滚动后显示后面的行，前面的行消失
      modal.scroll = 25;
      final screen2 = Screen(cols: 80, rows: 24);
      drawInfoModal(screen2, cols: 80, rows: 24, modal: modal, theme: Theme.noColor);
      final out2 = screen2.lines.join('\n');
      expect(out2, isNot(contains('row 0 ')));
      expect(out2, contains('row '));

      // 窄屏不溢出，滚动位置收敛
      modal.scroll = 999999;
      final narrow = Screen(cols: 30, rows: 10);
      drawInfoModal(narrow, cols: 30, rows: 10, modal: modal, theme: Theme.noColor);
      for (final l in narrow.lines) {
        expect(displayWidth(l), lessThanOrEqualTo(30));
      }
      expect(narrow.lines.join('\n').contains('\x1b['), isFalse);

      // 短内容不显示滚动指示
      final short = InfoModalState('上下文', ['约 1200 / 200000 tokens（0.6%）', '消息 4 条']);
      final s3 = Screen(cols: 80, rows: 24);
      drawInfoModal(s3, cols: 80, rows: 24, modal: short, theme: Theme.noColor);
      expect(s3.lines.join('\n'), contains('约 1200 / 200000 tokens（0.6%）'));
      expect(s3.lines.join('\n'), isNot(matches(RegExp(r'\d+-\d+ / \d+'))));
    });
  });

  group('共享输入流（/resume 重建 TUI 不重复订阅 stdin）', () {
    test('同一广播流可被先后两个监听者消费，取消前者不影响后者', () async {
      final src = StreamController<List<int>>();
      final shared = SharedInput()..start(src.stream);
      final first = <String>[];
      final sub1 = shared.stream.listen(first.add);
      src.add(utf8.encode('a'));
      await Future<void>.delayed(Duration.zero);
      expect(first, ['a']);
      // 模拟第一个 TUI 退出：取消监听后再建第二个 TUI 监听
      await sub1.cancel();
      final second = <String>[];
      final sub2 = shared.stream.listen(second.add);
      src.add(utf8.encode('hello'));
      await Future<void>.delayed(Duration.zero);
      expect(second, ['hello']);
      expect(src.hasListener, isTrue);
      await sub2.cancel();
      await shared.close();
      await src.close();
    });
  });

  group('滚轮滚动与文件写入实时逐行显示', () {
    test('Ctrl+P / Ctrl+N 解析为历史消息键（不再用 Up/Down 切换历史）', () {
      final p = KeyParser();
      final ev = p.feed('\x10\x0e');
      expect(ev.map((e) => e.type).toList(), [KeyType.ctrlP, KeyType.ctrlN]);
    });

    test('模型生成工具参数时就流式逐行显示（不等 toolCall/写入完成），完成后复用同一卡片', () {
      final m = TranscriptModel();
      m.apply(AgentEvent(1, EventTypes.userMessage, {'text': '写文件'}));
      // 模型的 Write 参数分片到达：第一片包含 file_path 与 content 的前两行
      m.apply(AgentEvent(2, EventTypes.toolInputDelta, {
        'id': 'call_w1',
        'name': 'Write',
        'index': 0,
        'delta': '{"file_path":"demo.txt","content":"第一行\\n第二',
      }));
      var out = m.renderLines(80, Theme.noColor).map(stripAnsi).join('\n');
      expect(out, contains('Write(demo.txt)'));
      expect(out, contains('+ 第一行'));
      expect(out, contains('+ 第二'));
      expect(out, contains('正在生成写入内容'));
      expect(out.contains('正在生成参数'), isFalse);
      expect(extractPartialJsonString('{"content":"a\\nb\\u4e', 'content'), 'a\nb');

      // 更多分片持续到达，逐行增长
      m.apply(AgentEvent(3, EventTypes.toolInputDelta, {
        'id': 'call_w1',
        'name': 'Write',
        'index': 0,
        'delta': '行\\n第三行\\n第四行"}',
      }));
      out = m.renderLines(80, Theme.noColor).map(stripAnsi).join('\n');
      expect(out, contains('+ 第二行'));
      expect(out, contains('+ 第三行'));
      expect(out, contains('+ 第四行'));
      expect(out, contains('第 4 行'));

      // toolCall 到达：复用流式卡片（不出现重复卡片），进入执行阶段
      m.apply(AgentEvent(4, EventTypes.toolCall, {
        'id': 'call_w1',
        'name': 'Write',
        'input': {'file_path': 'demo.txt', 'content': '第一行\n第二行\n第三行\n第四行'},
        'diff': {'new': '第一行\n第二行\n第三行\n第四行', 'new_file': true}
      }));
      expect(m.items.whereType<ToolItem>().length, 1);
      expect(m.items.whereType<ToolItem>().single.status, 'running');
      expect(m.items.whereType<ToolItem>().single.summary, 'demo.txt');
      // 其他工具流式显示已接收参数字符数
      final m2 = TranscriptModel();
      m2.apply(AgentEvent(1, EventTypes.toolInputDelta, {
        'id': 'call_b1',
        'name': 'Bash',
        'index': 0,
        'delta': '{"command":"ls -',
      }));
      expect(m2.renderLines(80, Theme.noColor, expandTools: false).join('\n'), contains('正在生成参数'));
    });

    test('Write/Edit 运行中逐行显示；超过显示上限后自动滚动并标出当前行', () {
      final lines = List.generate(20, (i) => 'content line $i').join('\n');
      final m = TranscriptModel();
      m.apply(AgentEvent(1, EventTypes.toolCall, {
        'id': 't1',
        'name': 'Write',
        'input': {'file_path': 'a.txt'},
        'diff': {'new': lines, 'new_file': true}
      }));
      m.apply(AgentEvent(2, EventTypes.toolProgress, {'id': 't1', 'phase': 'write', 'line': 3, 'total': 20}));
      var rendered = m.renderLines(80, Theme.noColor).map(stripAnsi).join('\n');
      expect(rendered, contains('+ content line 0'));
      expect(rendered, contains('+ content line 2'));
      expect(rendered, isNot(contains('content line 3')));
      expect(rendered, contains('正在写入：第 3/20 行'));

      // 超过折叠显示上限（8 行）：只显示最近的 8 行（第 5–12 行），标出窗口与当前行
      m.apply(AgentEvent(3, EventTypes.toolProgress, {'id': 't1', 'phase': 'write', 'line': 12, 'total': 20}));
      rendered = m.renderLines(80, Theme.noColor).map(stripAnsi).join('\n');
      expect(rendered, contains('前面 4 行已折叠'));
      expect(rendered, isNot(contains('+ content line 3')));
      expect(rendered, contains('+ content line 4'));
      expect(rendered, contains('+ content line 11'));
      expect(rendered, isNot(contains('+ content line 12')));
      expect(rendered, contains('正在写入：第 12/20 行（显示第 5–12 行）'));

      // 完成后恢复正常 diff 展示（不再显示运行中进度）
      m.apply(AgentEvent(4, EventTypes.toolResult, {'id': 't1', 'name': 'Write', 'content': 'ok', 'isError': false, 'durationMs': 5}));
      rendered = m.renderLines(80, Theme.noColor).map(stripAnsi).join('\n');
      expect(rendered, isNot(contains('正在写入')));
    });

    test('Write/Edit 执行时逐行发出 toolProgress 事件，写入文件内容完整', () async {
      final content = List.generate(5, (i) => 'line $i').join('\n');
      final h = await EngineHarness.create([
        MockTurn(toolCalls: [
          (
            id: 'w1',
            name: 'Write',
            input: {'file_path': 'out.txt', 'content': content, 'description': '写入测试文件'}
          )
        ]),
        const MockTurn(text: '完成'),
      ], mode: PermissionMode.acceptEdits);
      await h.engine.submit('写文件');
      expect(File('${h.dir.path}/out.txt').readAsStringSync(), content);
      final progress = h.events.where((e) => e.type == EventTypes.toolProgress).toList();
      expect(progress.map((e) => e.data['line']).toList(), [1, 2, 3, 4, 5]);
      expect(progress.every((e) => e.data['total'] == 5 && e.data['id'] == 'w1'), isTrue);
      await h.dispose();

      final h2 = await EngineHarness.create([
        MockTurn(toolCalls: [
          (
            id: 'e1',
            name: 'Edit',
            input: {
              'file_path': 'out.txt',
              'old_string': 'line 2',
              'new_string': 'new A\nnew B\nnew C',
              'description': '替换内容'
            }
          )
        ]),
        const MockTurn(text: '改完'),
      ], mode: PermissionMode.acceptEdits);
      File('${h2.dir.path}/out.txt').writeAsStringSync('line 0\nline 1\nline 2\nline 3\nline 4');
      await h2.engine.submit('编辑文件');
      expect(File('${h2.dir.path}/out.txt').readAsStringSync(), 'line 0\nline 1\nnew A\nnew B\nnew C\nline 3\nline 4');
      final editProgress = h2.events.where((e) => e.type == EventTypes.toolProgress).toList();
      expect(editProgress.map((e) => e.data['line']).toList(), [1, 2, 3]);
      expect(editProgress.every((e) => e.data['phase'] == 'edit' && e.data['total'] == 3), isTrue);
      await h2.dispose();
    });
  });

  group('项目 MCP 配置（.1t-code/mcp.json）', () {
    test('解析标准 mcpServers 格式：stdio / http / sse 别名 / disabled / 校验告警', () {
      final parsed = parseStandardMcpConfig(jsonEncode({
        'mcpServers': {
          'local': {
            'command': 'npx',
            'args': ['-y', 'server-fs', '/tmp'],
            'env': {'DEBUG': '1'}
          },
          'remote': {
            'type': 'http',
            'url': 'https://example.com/mcp',
            'headers': {'Authorization': 'Bearer x'}
          },
          'legacy': {'type': 'sse', 'url': 'https://example.com/sse'},
          'off': {'command': 'x', 'disabled': true},
          'bad': {'type': 'stdio'},
          'wrong': 'not-a-map',
        },
        r'$schema': 'https://example.com/schema.json',
      }));
      expect(parsed.servers.keys, containsAll(['local', 'remote', 'legacy']));
      expect(parsed.servers.containsKey('off'), isFalse);
      expect(parsed.servers['local']!.type, 'stdio');
      expect(parsed.servers['local']!.command, 'npx');
      expect(parsed.servers['local']!.args, ['-y', 'server-fs', '/tmp']);
      expect(parsed.servers['local']!.env['DEBUG'], '1');
      expect(parsed.servers['remote']!.type, 'http');
      expect(parsed.servers['remote']!.url, 'https://example.com/mcp');
      expect(parsed.servers['remote']!.headers['Authorization'], 'Bearer x');
      expect(parsed.servers['legacy']!.type, 'http');
      expect(parsed.warnings.any((w) => w.contains('bad')), isTrue);
      expect(parsed.warnings.any((w) => w.contains('wrong')), isTrue);
      // 语法错误/缺少外层对象仅告警不崩溃
      expect(parseStandardMcpConfig('{broken').warnings.single, contains('不是合法 JSON'));
      expect(parseStandardMcpConfig('{"command":"x"}').warnings.single, contains('mcpServers'));
    });

    test('加载项目 .1t-code/mcp.json 并接入 MCP 服务器注册工具', () async {
      final tmp = await Directory.systemTemp.createTemp('1t_mcpjson_');
      setDataHomeOverride('${tmp.path}/data');
      addTearDown(() async {
        setDataHomeOverride(null);
        try {
          await tmp.delete(recursive: true);
        } on FileSystemException {
          // 忽略
        }
      });
      final ws = Directory('${tmp.path}/ws')..createSync();
      Directory('${ws.path}/.1t-code').createSync();
      final fixture = File('test/fixtures/fake_mcp_server.dart').absolute.path;
      File('${ws.path}/.1t-code/mcp.json').writeAsStringSync(jsonEncode({
        'mcpServers': {
          'fromfile': {
            'command': Platform.resolvedExecutable,
            'args': ['run', fixture],
          },
          'disabledOne': {'command': 'x', 'disabled': true},
        }
      }));
      final loaded = await loadProjectMcpConfig(ws.path);
      expect(loaded.servers.keys, ['fromfile']);
      expect(loaded.warnings, isEmpty);

      final bundle = await bootstrap(
        cwd: ws.path,
        settings: Settings(provider: 'mock', model: 'mock-1'),
        mock: MockProvider([const MockTurn(text: 'ok')]),
        loadMcp: true,
      );
      addTearDown(() async => bundle.dispose());
      expect(bundle.mcp, isNotNull);
      expect(bundle.mcp!.clients.map((c) => c.serverName), contains('fromfile'));
      expect(bundle.engine.options.tools.names(), contains('mcp__fromfile__echo'));
      final echo = bundle.engine.options.tools['mcp__fromfile__echo']!;
      final res = await echo.execute({'text': 'from-json'}, ToolContext(cwd: ws.path, cancel: CancelToken()));
      expect(res.isError, isFalse);
      expect(res.content, contains('echo:from-json'));
    }, timeout: const Timeout(Duration(seconds: 90)));
  });

  group('界面国际化（跟随系统语言）', () {
    tearDown(() => I18n.setOverride(null));

    test('locale 归一化与翻译表回退', () {
      I18n.setOverride('zh_CN');
      expect(I18n.locale, 'zh');
      expect(tr('cmd.help'), '显示帮助');
      I18n.setOverride('en_US');
      expect(I18n.locale, 'en');
      expect(tr('cmd.help'), 'Show help');
      expect(tr('thinking.level.high'), 'High');
      expect(tr('session.entered', vars: {'id': 's1', 'n': '3'}), contains('session s1'));
      expect(tr('no.such.key'), 'no.such.key');
      I18n.setOverride(null);
      expect(I18n.detectSystemLocale(), isNotEmpty);
      expect(['zh', 'en'], contains(I18n.locale));
    });

    test('英文模式：内置命令说明、思考覆盖组件与 TODO 侧边栏均为英文', () {
      I18n.setOverride('en');
      expect(builtinCommands['/help'], 'Show help');
      expect(builtinCommands['/quit'], 'Quit');
      final screen = Screen(cols: 80, rows: 24);
      drawThinkingOverlay(
          screen, top: 10, height: 5, cols: 80, overlay: ThinkingOverlay(ThinkingLevel.medium), theme: Theme.noColor);
      final drawn = screen.lines.sublist(10, 15).join('\n');
      expect(drawn, contains('Thinking level'));
      expect(drawn, contains('Off'));
      expect(drawn, contains('Medium'));
      expect(drawn, contains('Enter confirm'));
      final sidebar = buildTodoSidebarLines(
        todos: const [TodoItem(content: 'do thing', status: 'pending')],
        width: 20,
        maxRows: 4,
        theme: Theme.noColor,
      );
      expect(sidebar.join('\n'), contains('Tasks'));

      I18n.setOverride('zh');
      expect(builtinCommands['/help'], '显示帮助');
      final zhScreen = Screen(cols: 80, rows: 24);
      drawThinkingOverlay(
          zhScreen, top: 10, height: 5, cols: 80, overlay: ThinkingOverlay(ThinkingLevel.medium), theme: Theme.noColor);
      expect(zhScreen.lines.sublist(10, 15).join('\n'), contains('思考强度'));
    });
  });

  group('垃圾注释检测与写入拦截', () {
    test('识别分隔装饰注释、复述代码注释与被注释掉的代码，不误伤文档注释与有效注释', () {
      const code = '''
/// 公开 API 文档注释
// 为什么需要缓存：每个 token 都重写文件会拖慢流式输出
// ---------- renderer ----------
final a = 1; // 定义变量
// ---- 初始化 ----
// final old = compute();
// 返回结果
// ======== 模块 ========
final url = "http://example.com // not a comment";
''';
      final findings = findJunkComments(code, filePath: 'lib/a.dart');
      expect(findings.map((f) => f.line).toList(), [3, 4, 5, 6, 7, 8]);
      expect(findings.map((f) => f.reason).join('\n'), contains('装饰性分隔注释'));
      expect(findings.map((f) => f.reason).join('\n'), contains('无信息量'));
      expect(findings.map((f) => f.reason).join('\n'), contains('注释掉的废弃代码'));
      // 非代码文件不检查；Python 支持 # 注释
      expect(findJunkComments('// ---------- x ----------', filePath: 'README.md'), isEmpty);
      expect(findJunkComments('# ----- init -----\nx = 1', filePath: 'a.py').single.reason, contains('分隔'));
      expect(findJunkComments('// 为什么需要保留这个分支：兼容旧版协议', filePath: 'a.dart'), isEmpty);
    });

    test('Write / Edit / PreciseEdit 在写入前拒绝垃圾注释，不修改文件', () async {
      final tmp = await Directory.systemTemp.createTemp('1t_lint_');
      addTearDown(() async {
        try {
          await tmp.delete(recursive: true);
        } on FileSystemException {
          // 忽略
        }
      });
      final reg = buildBuiltinRegistry();
      final ctx = ToolContext(cwd: tmp.path, cancel: CancelToken());

      final w = await reg['Write']!.execute({
        'file_path': 'a.dart',
        'content': 'void main() {}\n// ---------- renderer ----------\n',
        'description': '写入文件'
      }, ctx);
      expect(w.isError, isTrue);
      expect(w.content, contains('检测到垃圾注释'));
      expect(File('${tmp.path}/a.dart').existsSync(), isFalse);

      File('${tmp.path}/a.dart').writeAsStringSync('final a = 1;\n');
      final e = await reg['Edit']!.execute({
        'file_path': 'a.dart',
        'old_string': 'final a = 1;',
        'new_string': 'final a = 2;\n// 定义变量',
        'description': '编辑文件'
      }, ctx);
      expect(e.isError, isTrue);
      expect(e.content, contains('检测到垃圾注释'));
      expect(File('${tmp.path}/a.dart').readAsStringSync(), 'final a = 1;\n');

      final pe = await reg['PreciseEdit']!.execute({
        'file_path': 'a.dart',
        'start_line': 1,
        'new_text': '// ----- 初始化 -----\nfinal a = 3;',
        'description': '精准编辑'
      }, ctx);
      expect(pe.isError, isTrue);
      expect(pe.content, contains('检测到垃圾注释'));
      expect(File('${tmp.path}/a.dart').readAsStringSync(), 'final a = 1;\n');

      // 合法注释可以通过
      final ok = await reg['Edit']!.execute({
        'file_path': 'a.dart',
        'old_string': 'final a = 1;',
        'new_string': '// 为什么用常量：协议规定的默认上限\nfinal a = 2;',
        'description': '编辑文件'
      }, ctx);
      expect(ok.isError, isFalse);
    });
  });

  group('精准编辑子系统（PreciseEdit）', () {
    test('按行号直接替换、配合 Read include_hash 校验；过期哈希与越界不改文件', () async {
      final tmp = await Directory.systemTemp.createTemp('1t_precise_');
      addTearDown(() async {
        try {
          await tmp.delete(recursive: true);
        } on FileSystemException {
          // 忽略
        }
      });
      final file = File('${tmp.path}/a.txt');
      final original = List.generate(10, (i) => 'line $i').join('\n');
      file.writeAsStringSync(original);
      final reg = buildBuiltinRegistry();
      expect(reg.has('PreciseEdit'), isTrue);
      final ctx = ToolContext(cwd: tmp.path, cancel: CancelToken());

      // Read include_hash 给出目标行范围的 sha256
      final read = await reg['Read']!.execute({'file_path': 'a.txt', 'offset': 3, 'limit': 2, 'include_hash': true}, ctx);
      final m = RegExp(r'sha256: ([0-9a-f]{64})').firstMatch(read.content)!;
      final hash = m.group(1)!;

      final engine = PreciseEditEngine();
      final ok = await engine.editRange(
        absPath: file.path,
        startLine: 3,
        endLine: 4,
        newText: 'NEW A\nNEW B\nNEW C',
        expectedSha256: hash,
      );
      expect(ok.ok, isTrue);
      expect(ok.metadata['line_count'], 11);
      expect(ok.metadata['lines_written'], 3);
      expect(file.readAsStringSync(),
          'line 0\nline 1\nNEW A\nNEW B\nNEW C\nline 4\nline 5\nline 6\nline 7\nline 8\nline 9');
      expect(engine.cachedIndexes, 1);

      // 过期哈希：拒绝修改并返回当前行内容
      final stale = await engine.editRange(
        absPath: file.path,
        startLine: 3,
        endLine: 5,
        newText: 'X',
        expectedSha256: hash,
      );
      expect(stale.ok, isFalse);
      expect(stale.content, contains('目标行已变化'));
      expect(file.readAsStringSync(), contains('NEW C'));
      // 越界
      final oob = await engine.editRange(absPath: file.path, startLine: 1, endLine: 99, newText: 'x');
      expect(oob.ok, isFalse);
      expect(oob.content, contains('超出文件'));

      // 删除行（new_text 为空）
      final del = await engine.editRange(absPath: file.path, startLine: 3, endLine: 5, newText: '');
      expect(del.ok, isTrue);
      expect(file.readAsStringSync(), 'line 0\nline 1\nline 4\nline 5\nline 6\nline 7\nline 8\nline 9');

      // 通过工具入口执行（含 schema 校验与快照回调）
      final toolRes = await reg['PreciseEdit']!.execute(
        {'file_path': 'a.txt', 'start_line': 1, 'end_line': 2, 'new_text': 'HEAD', 'description': '替换开头两行'},
        ctx,
      );
      expect(toolRes.isError, isFalse);
      expect(file.readAsStringSync().split('\n').first, 'HEAD');
    });

    test('相比 Edit 的 old_string，精准编辑请求体显著更小（省 token）', () {
      final oldBlock = List.generate(40, (i) => '    final value$i = computeSomething($i, "long text");').join('\n');
      final editInput = jsonEncode({'file_path': 'big.dart', 'old_string': oldBlock, 'new_string': oldBlock.replaceAll('value', 'result')});
      final preciseInput = jsonEncode({
        'file_path': 'big.dart',
        'start_line': 120,
        'end_line': 159,
        'new_text': oldBlock.replaceAll('value', 'result'),
        'expected_sha256': 'a' * 64,
      });
      expect(preciseInput.length, lessThan(editInput.length * 0.7));
    });
  });

  group('项目引导由模型创建与增量硬性规则', () {
    test('bootstrap 启动时不会代为创建 AGENTS.md / CLAUDE.md / 项目 skill', () async {
      final tmp = await Directory.systemTemp.createTemp('1t_boot_noguidance_');
      setDataHomeOverride('${tmp.path}/data');
      addTearDown(() async {
        setDataHomeOverride(null);
        try {
          await tmp.delete(recursive: true);
        } on FileSystemException {
          // 忽略
        }
      });
      final ws = Directory('${tmp.path}/ws')..createSync();
      File('${ws.path}/main.dart').writeAsStringSync('void main() {}');
      final bundle = await bootstrap(
        cwd: ws.path,
        settings: Settings(provider: 'mock', model: 'mock-1'),
        mock: MockProvider([const MockTurn(text: 'ok')]),
        loadMcp: false,
      );
      addTearDown(() async => bundle.dispose());
      expect(File('${ws.path}/AGENTS.md').existsSync(), isFalse);
      expect(File('${ws.path}/CLAUDE.md').existsSync(), isFalse);
      expect(Directory('${ws.path}/.agent/skills').existsSync(), isFalse);
      expect(Directory('${ws.path}/.claude/skills').existsSync(), isFalse);
      // 由系统提示词指示模型在首次处理任务时自行检测并创建
      final prompt = buildSystemPrompt(PromptInput(
        cwd: ws.path,
        mode: PermissionMode.defaultMode,
        skills: bundle.engine.options.skills?.index ?? const [],
      ));
      expect(prompt, contains('由你使用 Write 工具创建'));
      expect(prompt, contains('程序启动时不会代你创建'));
      expect(prompt, contains('寒暄类消息不要触发该检测'));
    });

    test('CLAUDE.md 中的 @../AGENTS.md 引用会展开为父目录 AGENTS.md 内容', () async {
      final root = await Directory.systemTemp.createTemp('1t_import_');
      addTearDown(() async {
        try {
          await root.delete(recursive: true);
        } on FileSystemException {
          // 忽略
        }
      });
      final proj = Directory('${root.path}/proj')..createSync();
      File('${root.path}/AGENTS.md').writeAsStringSync('PARENT-RULE-CONTENT');
      File('${proj.path}/CLAUDE.md').writeAsStringSync('@../AGENTS.md\n');
      final files = await loadProjectInstructionFiles(proj.path);
      final claude = files.firstWhere((f) => f.path.endsWith('CLAUDE.md'));
      expect(claude.content, contains('PARENT-RULE-CONTENT'));
      expect(claude.content, isNot(contains('@../AGENTS.md')));
    });

    test('系统提示词增量插入五条硬性规则；已有同类规则不重复插入', () {
      final base = buildSystemPrompt(const PromptInput(cwd: '/p', mode: PermissionMode.defaultMode));
      expect(base, contains('# 硬性规则（必须遵守）'));
      expect(base, contains('`CLAUDE.md` 的内容只能是 `@../AGENTS.md`'));
      expect(base, contains('`.agent/skills/` 或 `.claude/skills/`'));
      expect(base, contains('禁止生成垃圾注释'));
      expect(base, contains('每个子模块'));
      expect(base, contains('禁止讨好用户'));
      expect(base, contains('回复前自动逐条检查是否违反以上规则'));

      // 现有可能已存在的规则（比如项目记忆中的表述）不重复插入
      final withMemory = buildSystemPrompt(const PromptInput(
        cwd: '/p',
        mode: PermissionMode.defaultMode,
        memoryFiles: [
          MemoryFile('/p/AGENTS.md', '项目要求：禁止讨好用户；禁止生成垃圾注释。')
        ],
      ));
      expect('禁止讨好用户'.allMatches(withMemory).length, 1);
      expect('禁止生成垃圾注释'.allMatches(withMemory).length, 1);
      // 其余未覆盖的规则仍然增量插入
      expect(withMemory, contains('每个子模块'));
      expect(withMemory, contains('`CLAUDE.md` 的内容只能是 `@../AGENTS.md`'));
      expect(withMemory, contains('回复前自动逐条检查'));
    });
  });

  group('记忆文件 ~/.1t-code/1t.md 更新', () {
    test('记忆路径在用户主目录的 .1t-code 下', () {
      expect(userMemoryPath(home: '/home/alice').replaceAll('\\', '/'), '/home/alice/.1t-code/1t.md');
    });

    test('草稿 + 校对两阶段更新，去掉代码围栏并保留原记忆依据', () async {
      final tmp = await Directory.systemTemp.createTemp('1t_mem_');
      final store = MemoryStore('${tmp.path}/.1t-code/1t.md');
      addTearDown(() async {
        try {
          await tmp.delete(recursive: true);
        } on FileSystemException {
          // 忽略
        }
      });
      await store.write('# 项目记忆\n- 旧事实');
      final prompts = <String>[];
      final out = await updateMemoryFile(
        store: store,
        input: const TurnMemoryInput(
          cwd: '/work/proj',
          sessionId: 's1',
          userMessage: '帮我修复解析器的空指针',
          assistantReply: '已定位并修复 src/parser.dart 的空指针判断。',
          usedSkills: [(name: 'sol-language-syntax', description: '多语言语法规范')],
          usedTools: ['Read', 'Edit'],
        ),
        complete: (prompt) async {
          prompts.add(prompt);
          if (prompts.length == 1) return '```markdown\n# 项目记忆\n- 旧事实\n- 用户要求修复解析器空指针（草稿）\n```';
          return '# 项目记忆\n- 旧事实\n- 用户要求修复解析器空指针，已修正 src/parser.dart 的判断。\n';
        },
      );
      expect(out.updated, isTrue);
      expect(prompts.length, 2);
      expect(prompts[0], contains('帮我修复解析器的空指针'));
      expect(prompts[0], contains('已定位并修复'));
      expect(prompts[0], contains('sol-language-syntax'));
      expect(prompts[0], contains('多语言语法规范'));
      expect(prompts[0], contains('旧事实'));
      expect(prompts[1], contains('病句'));
      expect(prompts[1], contains('错误理解'));
      expect(prompts[1], contains('草稿'));
      final saved = File('${tmp.path}/.1t-code/1t.md').readAsStringSync();
      expect(saved, '# 项目记忆\n- 旧事实\n- 用户要求修复解析器空指针，已修正 src/parser.dart 的判断。\n');
      expect(saved, isNot(contains('```')));
    });

    test('草稿未通过校验时保留原文件；校对失败时退回草稿', () async {
      final tmp = await Directory.systemTemp.createTemp('1t_mem2_');
      final store = MemoryStore('${tmp.path}/mem/1t.md');
      addTearDown(() async {
        try {
          await tmp.delete(recursive: true);
        } on FileSystemException {
          // 忽略
        }
      });
      await store.write('# 项目记忆\n- 原内容');
      final input = const TurnMemoryInput(cwd: '/p', sessionId: 's', userMessage: 'u', assistantReply: 'a');

      var calls = 0;
      final rejected = await updateMemoryFile(
        store: store,
        input: input,
        complete: (prompt) async {
          calls++;
          return '抱歉，我无法完成这个请求。';
        },
      );
      expect(rejected.updated, isFalse);
      expect(calls, 1);
      expect(File('${tmp.path}/mem/1t.md').readAsStringSync(), '# 项目记忆\n- 原内容');

      var n = 0;
      final fallback = await updateMemoryFile(
        store: store,
        input: input,
        complete: (prompt) async {
          n++;
          if (n == 1) return '# 项目记忆\n- 草稿内容';
          throw StateError('proofread failed');
        },
      );
      expect(fallback.updated, isTrue);
      expect(File('${tmp.path}/mem/1t.md').readAsStringSync().trim(), '# 项目记忆\n- 草稿内容');
    });

    test('sanitizeMemoryOutput / isValidMemoryOutput', () {
      expect(sanitizeMemoryOutput('```markdown\n# A\n- b\n```'), '# A\n- b\n');
      expect(sanitizeMemoryOutput('  # A\r\n- b  '), '# A\n- b\n');
      expect(isValidMemoryOutput('# A\n- b'), isTrue);
      expect(isValidMemoryOutput('   '), isFalse);
      expect(isValidMemoryOutput('抱歉，我不能'), isFalse);
      expect(isValidMemoryOutput('纯文字没有结构'), isFalse);
      expect(isValidMemoryOutput('# A', maxChars: 2), isFalse);
    });

    test('引擎每完成一轮任务调用记忆更新，并传入用户消息、回复与实际使用的 skills/工具', () async {
      final inputs = <TurnMemoryInput>[];
      final tmp = await Directory.systemTemp.createTemp('1t_mem3_');
      addTearDown(() async {
        try {
          await tmp.delete(recursive: true);
        } on FileSystemException {
          // 忽略
        }
      });
      final skill = Skill(
        name: 'demo',
        description: '演示技能',
        body: '按步骤执行',
        dir: '${tmp.path}/skills/demo',
        source: 'project',
      );
      final h = await EngineHarness.create(
        [
          MockTurn(toolCalls: [
            (id: 's1', name: 'Skill', input: {'name': 'demo'})
          ]),
          const MockTurn(text: '已按 demo skill 完成'),
        ],
        skills: SkillRegistry([skill]),
        onTurnComplete: (input) async {
          inputs.add(input);
          return '记忆已更新';
        },
      );
      await h.engine.submit('请使用 demo skill 处理');
      // 记忆维护在后台静默执行：回合完成后异步触发，需要等待其收尾
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(inputs.length, 1);
      expect(h.events.where((e) => e.type == EventTypes.turnCompleted).length, 1);
      expect(inputs.single.userMessage, '请使用 demo skill 处理');
      expect(inputs.single.assistantReply, '已按 demo skill 完成');
      expect(inputs.single.usedSkills.map((s) => s.name).toList(), ['demo']);
      expect(inputs.single.usedSkills.single.description, '演示技能');
      expect(inputs.single.usedTools, contains('Skill'));
      // 记忆更新静默：不向对话流输出任何提示
      expect(h.events.where((e) => e.type == EventTypes.info).isEmpty, isTrue);
      await h.dispose();
    });

    test('记忆更新抛异常静默失败：不影响任务完成，也不输出对话提示', () async {
      final h = await EngineHarness.create(
        [const MockTurn(text: '完成了')],
        onTurnComplete: (input) async => throw const ProviderError('boom', status: 500),
      );
      await h.engine.submit('做事');
      expect(h.engine.state.lastError, isNull);
      expect(h.events.where((e) => e.type == EventTypes.turnCompleted).length, 1);
      expect(h.events.where((e) => e.type == EventTypes.info).isEmpty, isTrue);
      await h.dispose();
    });

    test('记忆维护在回合结束后后台静默运行：不阻塞回复、不产生对话/思考事件', () async {
      final gate = Completer<void>();
      var called = false;
      final h = await EngineHarness.create(
        [const MockTurn(text: '最终回答')],
        onTurnComplete: (input) async {
          called = true;
          await gate.future;
          return '后台记忆已更新';
        },
      );
      await h.engine.submit('你好').timeout(const Duration(seconds: 3));
      // 回合已完成，而记忆回调尚在后台等待，不阻塞界面
      expect(h.events.where((e) => e.type == EventTypes.turnCompleted).length, 1);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(called, isTrue);
      expect(h.events.where((e) => e.type == EventTypes.info).isEmpty, isTrue);
      expect(h.events.where((e) => e.type == EventTypes.assistantDelta).isNotEmpty, isTrue);
      gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await h.dispose();
    });
  });
}
