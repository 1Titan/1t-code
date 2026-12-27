import 'package:one_t_code/one_t_code.dart';
import 'package:test/test.dart';

void main() {
  group('显示宽度', () {
    test('CJK、emoji、组合字符与 ANSI', () {
      expect(runeWidth('a'.codeUnitAt(0)), 1);
      expect(runeWidth('中'.codeUnitAt(0)), 2);
      expect(runeWidth(0x0301), 0); // combining accent
      expect(displayWidth('中文ab'), 6);
      expect(displayWidth('\x1b[31m中文\x1b[0m'), 4);
      expect(displayWidth('😀'), 2);
      expect(displayWidth('ｅ'), 2); // fullwidth
    });

    test('truncateToWidth 保持宽度且不切断宽字符', () {
      expect(truncateToWidth('abcdef', 4), 'abc…');
      expect(displayWidth(truncateToWidth('中文中文中文', 6)), lessThanOrEqualTo(6));
      expect(truncateToWidth('中文', 4), '中文');
      final colored = truncateToWidth('\x1b[31mabcdef\x1b[0m', 4);
      expect(displayWidth(colored), 4);
      expect(colored, endsWith('\x1b[0m'));
      expect(truncateToWidth('abc', 0), '');
    });

    test('padToWidth 补齐与超长截断', () {
      expect(padToWidth('中', 4), '中  ');
      expect(displayWidth(padToWidth('abcdefgh', 5)), 5);
    });

    test('wrapToWidth 按显示宽度换行', () {
      final lines = wrapToWidth('中文中文中文', 4);
      expect(lines.length, 3);
      for (final l in lines) {
        expect(displayWidth(l), lessThanOrEqualTo(4));
      }
      expect(wrapToWidth('a\nb', 10), ['a', 'b']);
      final longAscii = wrapToWidth('abcdefghij', 4);
      expect(longAscii, ['abcd', 'efgh', 'ij']);
    });
  });

  group('KeyParser', () {
    test('方向键、Shift+Tab、控制键与普通字符', () {
      final p = KeyParser();
      final ev = p.feed('\x1b[A\x1b[B\x1b[C\x1b[D\x1b[Z\x03\x0c\x7f\r\tx');
      expect(ev.map((e) => e.type).toList(), [
        KeyType.up,
        KeyType.down,
        KeyType.right,
        KeyType.left,
        KeyType.shiftTab,
        KeyType.ctrlC,
        KeyType.ctrlL,
        KeyType.backspace,
        KeyType.enter,
        KeyType.tab,
        KeyType.char,
      ]);
      expect(ev.last.text, 'x');
    });

    test('Alt+Enter、自定义 CSI 序列跳过、PageUp/PageDown', () {
      final p = KeyParser();
      expect(p.feed('\x1b\r').single.type, KeyType.enter);
      expect(p.feed('\x1b\r').single.alt, isTrue);
      expect(p.feed('\x1b[5~').single.type, KeyType.pageUp);
      expect(p.feed('\x1b[6~').single.type, KeyType.pageDown);
      expect(p.feed('\x1b[1;5C').isEmpty, isTrue); // 未知序列整段跳过
    });

    test('bracketed paste 跨 chunk', () {
      final p = KeyParser();
      expect(p.feed('\x1b[200~hello '), isEmpty);
      final ev = p.feed('world\x1b[201~');
      expect(ev.single.type, KeyType.paste);
      expect(ev.single.text, 'hello world');
    });

    test('多字节字符与代理对', () {
      final p = KeyParser();
      final ev = p.feed('中😀');
      expect(ev.map((e) => e.text).toList(), ['中', '😀']);
    });

    test('lone ESC 与 CRLF', () {
      final p = KeyParser();
      expect(p.feed('\x1b').single.type, KeyType.escape);
      expect(p.feed('\r\n').single.type, KeyType.enter);
    });
  });

  group('InputEditor', () {
    test('插入、删除、Emoji 代理对删除', () {
      final e = InputEditor();
      e.insert('ab😀cd');
      expect(e.cursor, 'ab😀cd'.length);
      e.moveLeft();
      e.backspace();
      expect(e.text, 'ab😀d');
      e.moveLeft();
      e.deleteForward();
      expect(e.text, 'abd');
      e.moveHome();
      expect(e.cursor, 0);
      e.moveEnd();
      expect(e.cursor, 3);
    });

    test('多行编辑与换行', () {
      final e = InputEditor();
      e.insert('line1');
      e.insertNewline();
      e.insert('line2');
      expect(e.text, 'line1\nline2');
      e.moveHome(); // 行首
      expect(e.cursor, 6);
      e.moveHome(); // 再按回到开头
      expect(e.cursor, 0);
    });

    test('历史记录：去重、前后导航与草稿恢复', () {
      final e = InputEditor();
      e.setText('first');
      e.commitHistory();
      e.setText('second');
      e.commitHistory();
      e.setText('second');
      e.commitHistory(); // 去重
      expect(e.history, ['first', 'second']);
      e.setText('draft');
      expect(e.historyPrev(), isTrue);
      expect(e.text, 'second');
      expect(e.historyPrev(), isTrue);
      expect(e.text, 'first');
      expect(e.historyNext(), isTrue);
      expect(e.text, 'second');
      expect(e.historyNext(), isTrue);
      expect(e.text, 'draft');
      e.commitHistory();
      expect(e.history, ['first', 'second', 'draft']);
    });

    test('光标在折行输入中的位置（CJK 宽字符）', () {
      final e = InputEditor();
      e.insert('中文abc');
      final pos = e.cursorPosition(4);
      // 中文占 4 列 -> 换行，abc 在第二行
      expect(pos.row, 1);
      expect(pos.col, 3);
      final lines = e.renderLines(4);
      expect(lines.length, 2);
      expect(displayWidth(lines[0]), 4);
    });
  });

  group('Screen 与 FrameRenderer', () {
    test('put 写入不越界、按宽度截断', () {
      final s = Screen(cols: 10, rows: 3);
      s.put(0, 0, 'hello world');
      expect(displayWidth(s.lines[0]), 10);
      s.put(1, 2, '中文中文');
      expect(displayWidth(s.lines[1]), lessThanOrEqualTo(10));
      s.put(5, 0, 'ignored');
      expect(s.lines.length, 3);
    });

    test('FrameRenderer 只输出变化行，invalidate 后全量重绘', () {
      final s = Screen(cols: 5, rows: 3);
      s.put(0, 0, 'aaa');
      final r = FrameRenderer();
      final f1 = r.render(s);
      expect(f1, contains('aaa'));
      expect(f1, contains('\x1b[?2026h'));
      s.put(0, 0, 'bbb');
      final f2 = r.render(s);
      expect(f2, contains('bbb'));
      expect(f2, isNot(contains('aaa')));
      // 第二次只重写第 1 行
      expect('\x1b[1;1H'.allMatches(f2).length, 1);
      expect(f2, isNot(contains('\x1b[2;1H')));
      final f3 = r.render(s, forceFull: true);
      expect(f3, contains('\x1b[2J'));
      r.invalidate();
      final f4 = r.render(s);
      expect(f4, contains('\x1b[2J'));
    });
  });

  group('TranscriptModel', () {
    AgentEvent ev(int seq, String type, Map<String, dynamic> data) => AgentEvent(seq, type, data);

    test('事件投影为 transcript 条目', () {
      final m = TranscriptModel();
      m.apply(ev(1, EventTypes.userMessage, {'text': '修 bug'}));
      expect(m.running, isTrue);
      m.apply(ev(2, EventTypes.assistantDelta, {'text': '先看看'}));
      m.apply(ev(3, EventTypes.assistantDelta, {'text': '代码'}));
      m.apply(ev(4, EventTypes.assistantMessage, {
        'blocks': [
          {'type': 'text', 'text': '先看看代码'},
          {'type': 'tool_use', 'id': 't1', 'name': 'Read', 'input': {'file_path': 'a.dart'}},
        ]
      }));
      m.apply(ev(5, EventTypes.toolCall, {'id': 't1', 'name': 'Read', 'input': {'file_path': 'a.dart'}, 'risk': 'readOnly'}));
      m.apply(ev(6, EventTypes.toolResult, {'id': 't1', 'name': 'Read', 'content': 'line1\nline2', 'isError': false, 'durationMs': 12}));
      m.apply(ev(7, EventTypes.assistantDelta, {'text': '完成'}));
      m.apply(ev(8, EventTypes.assistantMessage, {'blocks': [{'type': 'text', 'text': '完成'}]}));
      m.apply(ev(9, EventTypes.turnCompleted, {'usage': {}, 'cost': 0}));

      expect(m.running, isFalse);
      expect(m.items.length, 4); // user, assistant, tool, assistant
      final tool = m.items.whereType<ToolItem>().single;
      expect(tool.status, 'done');
      expect(tool.summary, 'a.dart');
      expect(tool.durationMs, 12);
      final assistants = m.items.whereType<AssistantItem>().toList();
      expect(assistants.first.text, '先看看代码');
      expect(assistants.last.text, '完成');
    });

    test('渲染行宽不超过给定宽度（含 CJK 与代码块）', () {
      final m = TranscriptModel();
      m.addInfo('提示信息', error: true);
      m.addInfo('普通信息');
      m.apply(ev(1, EventTypes.userMessage, {'text': '请帮我检查一下这个非常长的中文问题描述是否会导致终端换行错位的问题'}));
      m.apply(ev(2, EventTypes.assistantDelta, {'text': '好的，下面是代码：\n```dart\nvoid main() { print("你好世界"); }\n```\n结束。'}));
      m.apply(ev(3, EventTypes.assistantMessage, {
        'blocks': [
          {
            'type': 'text',
            'text': '好的，下面是代码：\n```dart\nvoid main() { print("你好世界"); }\n```\n结束。'
          }
        ]
      }));
      m.apply(ev(4, EventTypes.toolCall, {'id': 'x', 'name': 'Bash', 'input': {'command': 'echo 很长的命令' * 8}}));
      m.apply(ev(5, EventTypes.toolResult, {'id': 'x', 'name': 'Bash', 'content': 'o' * 500, 'isError': true, 'durationMs': 5}));
      const width = 30;
      final lines = m.renderLines(width, Theme.dark);
      expect(lines, isNotEmpty);
      for (final l in lines) {
        expect(displayWidth(l), lessThanOrEqualTo(width), reason: l);
      }
      final noColorLines = m.renderLines(width, Theme.noColor);
      expect(noColorLines.any((l) => l.contains('\x1b[')), isFalse);
    });

    test('toolSummary 提取主参数', () {
      expect(toolSummary('Bash', {'command': 'ls -la'}), 'ls -la');
      expect(toolSummary('Edit', {'file_path': 'a/b.dart'}), 'a/b.dart');
      expect(toolSummary('Grep', {'pattern': 'foo'}), 'foo');
      expect(toolSummary('TodoWrite', {'todos': [1, 2, 3]}), '3 项');
      expect(toolSummary('Bash', {'command': 'a' * 200}).length, lessThanOrEqualTo(81));
    });
  });
}
