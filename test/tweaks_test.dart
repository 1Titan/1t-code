import 'dart:convert';
import 'dart:io';

import 'package:one_t_code/one_t_code.dart';
import 'package:test/test.dart';

void main() {
  group('移除输出 token 上限', () {
    test('ModelRequest 默认不设 maxTokens；Anthropic 用模型最大输出，其余 provider 不发送该字段', () async {
      const req = ModelRequest(model: 'm', system: '', messages: [], tools: []);
      expect(req.maxTokens, isNull);

      // Anthropic：未指定时取能力表的 maxOutputTokens，显式指定时以指定为准
      final ap = AnthropicProvider(apiKey: 'k');
      expect(ap.buildBody(req)['max_tokens'], 64000);
      expect(ap.buildBody(const ModelRequest(model: 'm', system: '', messages: [], tools: [], maxTokens: 100))['max_tokens'], 100);

      // OpenAI Chat 兼容：null 时不带 max_tokens
      final cp = OpenAiChatProvider(apiKey: '', baseUrl: 'http://127.0.0.1:1');
      expect(cp.buildBody(req).containsKey('max_tokens'), isFalse);
      expect(cp.buildBody(const ModelRequest(model: 'm', system: '', messages: [], tools: [], maxTokens: 100))['max_tokens'], 100);

      // OpenAI Responses：null 时不带 max_output_tokens
      final captured = <Map<String, dynamic>>[];
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((r) async {
        captured.add((jsonDecode(await utf8.decoder.bind(r).join()) as Map).cast<String, dynamic>());
        r.response.headers.contentType = ContentType('text', 'event-stream', charset: 'utf-8');
        r.response.write('event: response.completed\ndata: {"type":"response.completed","response":{"usage":{"input_tokens":1,"output_tokens":1}}}\n\n');
        await r.response.close();
      });
      final rp = OpenAiResponsesProvider(apiKey: 'k', baseUrl: 'http://127.0.0.1:${server.port}');
      await rp.stream(req).toList();
      await rp.stream(const ModelRequest(model: 'm', system: '', messages: [], tools: [], maxTokens: 77)).toList();
      expect(captured[0].containsKey('max_output_tokens'), isFalse);
      expect(captured[1]['max_output_tokens'], 77);
      await server.close(force: true);
    });

    test('旧配置里的 maxTokens 被忽略且不报错', () async {
      final tmp = await Directory.systemTemp.createTemp('1t_maxtok_');
      final home = Directory('${tmp.path}/home')..createSync();
      Directory('${home.path}/.1t-code').createSync();
      File('${home.path}/.1t-code/settings.json').writeAsStringSync('{"provider":"mock","model":"mock-1","maxTokens":123}');
      final s = await Settings.load(tmp.path, home: home.path);
      expect(s.maxTurns, 50); // 其他字段不受影响，加载成功
      expect(s.effectiveModel, 'mock-1');
      await tmp.delete(recursive: true);
    });
  });

  group('工具输出预览：不产生多余空行，折叠不折行、展开才折行', () {
    TranscriptModel buildModel(String content) {
      final m = TranscriptModel();
      m.apply(AgentEvent(1, EventTypes.toolCall, {'id': 't1', 'name': 'Bash', 'input': {'command': 'echo hi'}}));
      m.apply(AgentEvent(2, EventTypes.toolResult, {
        'id': 't1',
        'name': 'Bash',
        'content': content,
        'isError': false,
        'durationMs': 5,
      }));
      return m;
    }

    test('输出以换行开头时，紧跟标题显示第一行非空内容（没有空行）', () {
      final m = buildModel('\nline1\nline2\nline3\nline4\nline5');
      final plain = m.renderLines(60, Theme.dark).map(stripAnsi).toList();
      final head = plain.indexWhere((l) => l.contains('Bash('));
      expect(head, greaterThanOrEqualTo(0));
      expect(plain[head + 1].trim(), '⎿ line1');
      expect(plain[head + 2].trim(), 'line2');
      expect(plain[head + 3].trim(), 'line3');
      expect(plain[head + 4], contains('+2 行（Ctrl+O 展开）'));
      // 标题与详情之间没有空行
      expect(plain[head + 1].trim(), isNotEmpty);
    });

    test('折叠时每个输出行只占一行（超宽用省略号），展开时才折行', () {
      final long = 'x' * 200;
      final m = buildModel('short\n$long\nend');
      final collapsed = m.renderLines(40, Theme.dark).map(stripAnsi).toList();
      final head = collapsed.indexWhere((l) => l.contains('Bash('));
      // 折叠：3 行输出 → 3 行详情，没有换行膨胀
      final details = collapsed.sublist(head + 1);
      expect(details.length, 3);
      for (final l in details) {
        expect(displayWidth(l), lessThanOrEqualTo(40), reason: l);
      }
      expect(details[1], contains('…'));
      // 展开：长行被折成多行并显示完整内容
      final expanded = m.renderLines(40, Theme.dark, expandTools: true).map(stripAnsi).toList();
      final eHead = expanded.indexWhere((l) => l.contains('Bash('));
      final eDetails = expanded.sublist(eHead + 1);
      expect(eDetails.length, greaterThan(3));
      expect(eDetails.join().replaceAll(' ', '').contains('x' * 200), isTrue);
      for (final l in expanded) {
        expect(displayWidth(l), lessThanOrEqualTo(40), reason: l);
      }
    });

    test('全是空行的输出不产生空白详情', () {
      final m = buildModel('\n\n\n');
      final plain = m.renderLines(60, Theme.dark).map(stripAnsi).toList();
      final head = plain.indexWhere((l) => l.contains('Bash('));
      expect(plain.length, head + 1);
    });
  });

  group('会话选择器（/resume）', () {
    List<SessionMeta> makeSessions(int n) => [
          for (var i = 0; i < n; i++)
            SessionMeta(
              sessionId: '20261227-1522${i.toString().padLeft(2, '0')}-s$i',
              cwd: 'D:/work/proj$i',
              model: 'm',
              provider: 'p',
              createdAt: DateTime(2026, 12, 27, 15, 0),
              updatedAt: DateTime(2026, 12, 27, 15, 20 + i),
              title: '会话标题 $i',
            ),
        ];

    test('pickerWindowTop 保证选中项始终在可见窗口内', () {
      expect(pickerWindowTop(selected: 0, top: 0, visibleCount: 4, total: 10), 0);
      expect(pickerWindowTop(selected: 4, top: 0, visibleCount: 4, total: 10), 1);
      expect(pickerWindowTop(selected: 9, top: 0, visibleCount: 4, total: 10), 6);
      expect(pickerWindowTop(selected: 2, top: 5, visibleCount: 4, total: 10), 2);
      expect(pickerWindowTop(selected: 0, top: 0, visibleCount: 4, total: 3), 0);
    });

    test('独立整页展示会话列表：选中项整行高亮、窗口滚动、底部提示与宽度约束', () {
      final sessions = makeSessions(6);
      final screen = Screen(cols: 80, rows: 9);
      drawSessionPicker(screen,
          cols: 80, rows: 9, sessions: sessions, selected: 4, top: 0, theme: Theme.dark);
      final plain = screen.lines.map(stripAnsi).toList();
      for (final l in screen.lines) {
        expect(displayWidth(l), lessThanOrEqualTo(80));
      }
      final joined = plain.join('\n');
      expect(joined, contains('选择要恢复的会话'));
      expect(joined, contains('共 6 个'));
      // selected=4 时窗口应为 1..4（可见 4 条），第 1 条滚出
      expect(joined, contains('会话标题 1'));
      expect(joined, contains('会话标题 4'));
      expect(joined.contains('会话标题 0'), isFalse);
      expect(joined, contains('显示 2-5 / 6'));
      expect(joined, contains('Enter 进入该会话'));
      // 选中行整行带背景高亮，且只高亮一行
      final highlighted = screen.lines.where((l) => l.contains('\x1b[48;5;75m')).toList();
      expect(highlighted.length, 1);
      expect(stripAnsi(highlighted.single), contains('会话标题 4'));
    });

    test('无标题会话显示占位文案', () {
      final s = SessionMeta(
        sessionId: '20261227-000000-abcd',
        cwd: 'D:/p',
        model: 'm',
        provider: 'p',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1, 10, 30),
        title: '   ',
      );
      final screen = Screen(cols: 60, rows: 10);
      drawSessionPicker(screen, cols: 60, rows: 10, sessions: [s], selected: 0, top: 0, theme: Theme.noColor);
      final plain = screen.lines.map(stripAnsi).join('\n');
      expect(plain, contains('（无标题）'));
      expect(plain, contains('20261227-000000-abcd'));
      expect(plain, contains('共 1 个'));
    });
  });

  group('弹窗边框与内容宽度', () {
    test('极窄屏幕（30 列）下弹窗也不溢出且边框对齐', () {
      final screen = Screen(cols: 30, rows: 12);
      drawChoiceModal(
        screen,
        cols: 30,
        rows: 12,
        spec: const ChoiceModalSpec(
          title: '模型提问',
          details: [('问题', '这是一个很长很长的问题，需要在极窄的终端里正确折行并保持边框对齐。')],
          options: ['第一个非常长的选项文本需要折行显示', '选项二'],
          selected: 0,
          help: 'Enter 确认 · Esc 取消',
        ),
        theme: Theme.dark,
      );
      for (final l in screen.lines) {
        expect(displayWidth(l), lessThanOrEqualTo(30));
      }
      final plain = screen.lines.map(stripAnsi).toList();
      final topIdx = plain.indexWhere((l) => l.contains('╭'));
      final bottomIdx = plain.indexWhere((l) => l.contains('╰'));
      expect(topIdx, greaterThanOrEqualTo(0));
      final w = displayWidth(plain[topIdx].trim());
      expect(displayWidth(plain[bottomIdx].trim()), w);
      for (var r = topIdx + 1; r < bottomIdx; r++) {
        final t = plain[r].trim();
        if (t.isNotEmpty) expect(displayWidth(t), w, reason: '第 $r 行: $t');
      }
    });

    test('超长标题被截断，不影响边框宽度', () {
      final screen = Screen(cols: 50, rows: 12);
      drawChoiceModal(
        screen,
        cols: 50,
        rows: 12,
        spec: const ChoiceModalSpec(
          title: '这是一个非常非常非常非常非常非常非常非常长的标题',
          options: ['确定'],
          selected: 0,
          help: '',
        ),
        theme: Theme.dark,
      );
      for (final l in screen.lines) {
        expect(displayWidth(l), lessThanOrEqualTo(50));
      }
      final plain = screen.lines.map(stripAnsi).toList();
      final topIdx = plain.indexWhere((l) => l.contains('╭'));
      final bottomIdx = plain.indexWhere((l) => l.contains('╰'));
      expect(displayWidth(plain[topIdx].trim()), displayWidth(plain[bottomIdx].trim()));
    });
  });
}
