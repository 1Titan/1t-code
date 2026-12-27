import 'dart:io';

import 'package:one_t_code/one_t_code.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  group('鼠标滚轮解析（SGR 1006）', () {
    test('滚轮上/下、修饰键、点击与多事件连续输入', () {
      final p = KeyParser();
      expect(p.feed('\x1b[<64;10;5M').single.type, KeyType.wheelUp);
      expect(p.feed('\x1b[<65;10;5M').single.type, KeyType.wheelDown);
      // 带 Shift 修饰的滚轮（64|4=68、65|4=69）仍然是滚轮
      expect(p.feed('\x1b[<68;1;1M').single.type, KeyType.wheelUp);
      expect(p.feed('\x1b[<69;1;1M').single.type, KeyType.wheelDown);
      // 普通左键点击不触发滚动
      expect(p.feed('\x1b[<0;10;5M').single.type, KeyType.mouse);
      expect(p.feed('\x1b[<0;10;5m').single.type, KeyType.mouse);
      // 连续两个滚轮事件 + 夹杂普通按键
      final ev = p.feed('\x1b[<64;1;1M\x1b[<64;1;1M\x1b[<65;1;1Ma');
      expect(ev.map((e) => e.type).toList(), [KeyType.wheelUp, KeyType.wheelUp, KeyType.wheelDown, KeyType.char]);
      // 不完整序列不崩溃
      expect(() => p.feed('\x1b[<64;10'), returnsNormally);
    });

    test('终端进入/退出不开启鼠标上报，保留原生拖选复制', () {
      // 只检查源码与常量（真实终端行为需人工验证）
      expect(Ansi.altScreenOn, '\x1b[?1049h');
      final src = File('lib/src/tui/terminal.dart').readAsStringSync();
      expect(src, isNot(contains(r'\x1b[?1000h')));
      expect(src, isNot(contains(r'\x1b[?1006h')));
      expect(src, isNot(contains(r'\x1b[?1000l')));
      expect(src, isNot(contains(r'\x1b[?1006l')));
      expect(src, contains('Ansi.altScreenOn'));
      expect(src, contains('Ansi.altScreenOff'));
      expect(src, contains('Ansi.bracketPasteOn'));
    });
  });

  group('模型生成的权限说明（description → modelNote）', () {
    const bash = ToolSpec(name: 'Bash', description: '', inputSchema: {}, risk: Risk.exec);
    const write = ToolSpec(name: 'Write', description: '', inputSchema: {}, risk: Risk.write);

    test('PermissionEngine 把 description 作为 modelNote 附带在决策上', () async {
      final tmp = await Directory.systemTemp.createTemp('1t_note_');
      final e = PermissionEngine(cwd: tmp.path);
      final w = e.evaluate(write, {'file_path': 'a.txt', 'content': 'x', 'description': '创建 a.txt 写入示例内容'});
      expect(w.kind, DecisionKind.ask);
      expect(w.modelNote, '创建 a.txt 写入示例内容');
      final b = e.evaluate(bash, {'command': 'ls -la', 'description': '列出当前目录文件确认结构'});
      expect(b.kind, DecisionKind.ask);
      expect(b.modelNote, '列出当前目录文件确认结构');
      // description 为空白时忽略
      expect(e.evaluate(bash, {'command': 'ls', 'description': '   '}).modelNote, isNull);
      expect(e.evaluate(bash, {'command': 'ls'}).modelNote, isNull);
      // 危险命令仍保留危险原因，同时附带模型说明
      final danger = e.evaluate(bash, {'command': 'rm -rf /', 'description': '清理构建产物'});
      expect(danger.kind, DecisionKind.ask);
      expect(danger.reason, contains('危险命令'));
      expect(danger.modelNote, '清理构建产物');
      await tmp.delete(recursive: true);
    });

    test('引擎把 modelNote 写进 permissionRequested 事件，TUI 可据此展示', () async {
      final h = await EngineHarness.create([
        MockTurn(toolCalls: [
          (
            id: 'c1',
            name: 'Write',
            input: {'file_path': 'out.txt', 'content': 'x', 'description': '新建 out.txt 保存结果'}
          )
        ]),
        const MockTurn(text: '完成'),
      ]);
      h.autoAllow = false;
      await h.engine.submit('写文件');
      final ev = h.events.firstWhere((e) => e.type == EventTypes.permissionRequested);
      expect(ev.data['modelNote'], '新建 out.txt 保存结果');
      expect(ev.data['reason'], '需要确认写入');
      expect(h.asked.single.modelNote, '新建 out.txt 保存结果');
      await h.dispose();
    });

    test('工具 schema 接受 description 参数，系统提示词要求模型填写', () async {
      final reg = buildBuiltinRegistry();
      for (final name in ['Write', 'Edit', 'MultiEdit', 'NotebookEdit', 'WebFetch', 'KillShell', 'Bash', 'Task']) {
        final props = reg[name]!.spec.inputSchema['properties'] as Map;
        expect(props.containsKey('description'), isTrue, reason: name);
      }
      final tmp = await Directory.systemTemp.createTemp('1t_note2_');
      final r = await reg['Write']!.execute(
          {'file_path': 'a.txt', 'content': 'hi', 'description': '创建示例文件'}, ToolContext(cwd: tmp.path, cancel: CancelToken()));
      expect(r.isError, isFalse);
      expect(File('${tmp.path}/a.txt').existsSync(), isTrue);
      await tmp.delete(recursive: true);
      final prompt = buildSystemPrompt(const PromptInput(cwd: '/p', mode: PermissionMode.defaultMode));
      expect(prompt, contains('description 参数'));
      expect(prompt, contains('审批弹窗'));
    });
  });

  group('选择弹窗（模型提问 / 权限确认）', () {
    test('模型提问：问题折行、选项逐行纵向排列、选中项高亮、超长内容不溢出', () {
      final screen = Screen(cols: 80, rows: 24);
      drawChoiceModal(
        screen,
        cols: 80,
        rows: 24,
        spec: const ChoiceModalSpec(
          title: '模型提问',
          details: [
            ('问题', '你希望这个 HTML 文件是什么内容？当前目录没有其他线索，请选择一个方向，我会按你的选择生成完整页面并保存到 index.html。')
          ],
          options: [
            '一个简单示例页（标题+段落+样式），文件名 index.html',
            '用于展示 1t-code 的说明/介绍页',
            '一个空白模板（含基础 HTML5 骨架与少量 CSS）',
            '我来提供具体内容和文件名',
          ],
          selected: 1,
          help: '↑/↓ 选择 · 1-4 直接选择 · Enter 确认 · Esc 取消',
        ),
        theme: Theme.dark,
      );
      final lines = screen.lines;
      for (final l in lines) {
        expect(displayWidth(l), lessThanOrEqualTo(80));
      }
      final plain = lines.map(stripAnsi).toList();
      final joined = plain.join('\n');
      expect(joined, contains('? 模型提问'));
      expect(joined, contains('问题'));
      expect(joined, contains('1. 一个简单示例页'));
      expect(joined, contains('2. 用于展示 1t-code 的说明/介绍页'));
      expect(joined, contains('4. 我来提供具体内容和文件名'));
      // 每个选项独占一行（纵向排列）
      final opt1Row = plain.indexWhere((l) => l.contains('1. 一个简单示例页'));
      final opt2Row = plain.indexWhere((l) => l.contains('2. 用于展示'));
      expect(opt2Row, greaterThan(opt1Row));
      // 选中项（第 2 项）整行带背景高亮
      expect(lines[opt2Row], contains('\x1b[48;5;75m'));
      expect(lines[opt1Row], isNot(contains('\x1b[48;5;75m')));
      expect(joined, contains('╭'));
      expect(joined, contains('╰'));
    });

    test('权限确认：展示说明、工具与长目标（最多 4 行并省略），边框对齐且不再显示「原因」', () {
      final longCmd = 'powershell -NoProfile -Command "\${c=Get-Content -Raw -Encoding UTF8 index.html; ' * 8;
      final screen = Screen(cols: 90, rows: 30);
      drawChoiceModal(
        screen,
        cols: 90,
        rows: 30,
        spec: ChoiceModalSpec(
          title: '需要确认',
          accent: Theme.dark.warning,
          details: [
            ('说明', '统计 index.html 中各标签数量确认页面结构'),
            ('工具', 'Bash（执行命令）'),
            ('目标', longCmd),
          ],
          options: const ['允许一次', '始终允许（记住此类操作）', '拒绝'],
          selected: 0,
          help: '↑/↓ 选择 · Enter 确认 · y 允许 · a 始终允许 · n 拒绝 · Esc 取消',
        ),
        theme: Theme.dark,
      );
      final plain = screen.lines.map(stripAnsi).toList();
      for (final l in screen.lines) {
        expect(displayWidth(l), lessThanOrEqualTo(90));
      }
      final joined = plain.join('\n');
      expect(joined, contains('需要确认'));
      expect(joined, contains('说明'));
      expect(joined, contains('统计 index.html 中各标签数量确认页面结构'));
      expect(joined.contains('原因'), isFalse);
      expect(joined, contains('Bash（执行命令）'));
      expect(joined, contains('其余'));
      expect(joined, contains('已省略'));
      expect(joined, contains('1. 允许一次'));
      expect(joined, contains('3. 拒绝'));
      // 边框对齐：顶边、内容行、底边的可见宽度必须完全一致
      final topIdx = plain.indexWhere((l) => l.contains('╭'));
      final bottomIdx = plain.indexWhere((l) => l.contains('╰'));
      expect(topIdx, greaterThanOrEqualTo(0));
      expect(bottomIdx, greaterThan(topIdx));
      final boxWidth = displayWidth(plain[topIdx].trim());
      expect(displayWidth(plain[bottomIdx].trim()), boxWidth);
      for (var r = topIdx + 1; r < bottomIdx; r++) {
        final trimmed = plain[r].trim();
        if (trimmed.startsWith('│') || trimmed.endsWith('│')) {
          expect(displayWidth(trimmed), boxWidth, reason: '第 $r 行边框错位: $trimmed');
        }
      }
      // 目标最多 4 行，随后是省略提示
      final targetStart = plain.indexWhere((l) => l.contains('目标'));
      final omission = plain.indexWhere((l) => l.contains('其余'));
      expect(targetStart, greaterThan(0));
      expect(omission - targetStart, lessThanOrEqualTo(4));
      // 窄屏也不溢出
      final narrow = Screen(cols: 40, rows: 14);
      drawChoiceModal(
        narrow,
        cols: 40,
        rows: 14,
        spec: const ChoiceModalSpec(
          title: '模型提问',
          details: [
            ('问题', '这是一个比较长的问题，需要在很窄的终端里正确折行并且不超出屏幕宽度。')
          ],
          options: ['选项甲', '选项乙'],
          selected: 0,
          help: 'Enter 确认 · Esc 取消',
        ),
        theme: Theme.dark,
      );
      for (final l in narrow.lines) {
        expect(displayWidth(l), lessThanOrEqualTo(40));
      }
      expect(narrow.lines.map(stripAnsi).join('\n'), contains('选项甲'));
    });
  });

  group('/stats 会话统计', () {
    test('formatSessionStats 包含会话、模型、模式、上下文、token 与费用', () {
      final state = SessionState(
        sessionId: '20261227-152204-abcd',
        cwd: 'D:/work/proj',
        model: 'deepseek-v4.1-flash',
        providerName: 'openai-compatible',
        mode: PermissionMode.auto,
        messages: [Message.user('hi'), Message.assistant('hello')],
        usage: const TokenUsage(inputTokens: 1000, outputTokens: 500, cacheReadTokens: 2000, cacheWriteTokens: 300),
        cost: 0.0123,
        compactionCount: 1,
        lastSeq: 42,
      );
      final now = DateTime(2026, 12, 27, 16, 0, 0);
      final text = formatSessionStats(
        state: state,
        caps: const ProviderCapabilities(contextWindow: 128000),
        contextTokens: 12400,
        provider: 'openai-compatible',
        createdAt: now.subtract(const Duration(minutes: 5)),
        toolCalls: 3,
        now: now,
      );
      expect(text, contains('会话统计'));
      expect(text, contains('20261227-152204-abcd'));
      expect(text, contains('5 分钟'));
      expect(text, contains('openai-compatible · 模型 deepseek-v4.1-flash'));
      expect(text, contains('D:/work/proj'));
      expect(text, contains('auto（'));
      expect(text, contains('2 条 · 工具调用 3 次 · 事件 42 条'));
      expect(text, contains('12.4k / 128.0k tokens（10%）'));
      expect(text, contains('已压缩 1 次'));
      expect(text, contains('输入 1000（缓存读 2000 / 写 300）'));
      expect(text, contains('输出 500'));
      expect(text, contains('合计 3.8k'));
      expect(text, contains(r'$0.0123'));
    });

    test('/stats 已注册为内置命令', () {
      expect(builtinCommands.containsKey('/stats'), isTrue);
      expect(builtinCommands['/stats'], contains('会话统计'));
    });
  });
}
