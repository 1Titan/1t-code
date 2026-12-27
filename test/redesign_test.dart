import 'dart:io';

import 'package:one_t_code/one_t_code.dart';
import 'package:test/test.dart';

import 'helpers.dart';

List<String> plainLines(List<String> lines) => lines.map(stripAnsi).toList();

void main() {
  group('Markdown 渲染', () {
    test('标题、行内代码、粗体、斜体、删除线、链接', () {
      const theme = Theme.dark;
      final h = renderMarkdown('# 大标题', 40, theme);
      expect(stripAnsi(h.single), '大标题');
      expect(h.single, contains('\x1b[1m'));
      expect(h.single, contains('\x1b[4m'));

      final inline = renderInline('这是 **粗体** 和 *斜体* 和 ~~删除~~ 以及 `code` 和 [链接](https://example.com)', theme);
      final plain = stripAnsi(inline);
      expect(plain, contains('粗体'));
      expect(plain, contains('斜体'));
      expect(plain, contains('删除'));
      expect(plain, contains(' code '));
      expect(plain, contains('链接'));
      expect(plain, isNot(contains('https://example.com'))); // URL 不展开，宽度可控
      expect(inline.contains('https://'), isFalse);
      expect(inline, contains('\x1b[1m')); // bold
      expect(inline, contains('\x1b[3m')); // italic
      expect(inline, contains('\x1b[4m')); // underline link
      expect(inline, contains('\x1b[48;5;')); // inline code chip bg
      // 无颜色主题不输出 ANSI
      final noColor = renderInline('**粗体** `x` [a](http://b)', Theme.noColor);
      expect(noColor.contains('\x1b['), isFalse);
      expect(noColor, contains('粗体'));
    });

    test('围栏代码块带左侧色条与语言标签，未闭合围栏按代码处理', () {
      final md = renderMarkdown('说明：\n```dart\nvoid main() {\n  print("hi");\n}\n```\n结束', 40, Theme.dark);
      final plain = plainLines(md);
      expect(plain, contains('▎ dart'));
      expect(plain.any((l) => l == '▎ void main() {'), isTrue);
      expect(plain.any((l) => l.startsWith('▎   print("hi");')), isTrue);
      expect(plain.last, '结束');
      final streaming = plainLines(renderMarkdown('开始\n```\n一部分代码', 40, Theme.dark));
      expect(streaming, contains('▎ 一部分代码'));
    });

    test('列表（无序/嵌套/有序/任务列表）、引用与分隔线', () {
      final md = plainLines(renderMarkdown('- 第一项\n  - 子项\n1. 有序项\n- [x] 已完成\n- [ ] 未完成\n\n> 一段引用\n> 第二行\n\n---', 50, Theme.dark));
      expect(md, contains('• 第一项'));
      expect(md, contains('  • 子项'));
      expect(md, contains('1. 有序项'));
      expect(md, contains('☑ 已完成'));
      expect(md, contains('☐ 未完成'));
      expect(md, contains('▏ 一段引用'));
      expect(md, contains('▏ 第二行'));
      expect(md.any((l) => l.startsWith('──')), isTrue);
    });

    test('管道表格渲染对齐并在超宽时收缩', () {
      final md = plainLines(renderMarkdown('| 名称 | 值 |\n|---|---|\n| alpha | 1 |\n| 中文名 | 22 |', 40, Theme.dark));
      expect(md[0], contains('名称'));
      expect(md[0], contains('值'));
      expect(md[1], contains('─┼─'));
      expect(md[2], contains('alpha'));
      expect(md[3], contains('中文名'));
      final narrow = renderMarkdown('| 很长的列名一 | 很长的列名二 | 很长的列名三 |\n|---|---|---|\n| aaaaaaaa | bbbbbbbb | cccccccc |', 24, Theme.dark);
      for (final l in narrow) {
        expect(displayWidth(l), lessThanOrEqualTo(24), reason: stripAnsi(l));
      }
    });

    test('混合文档每行显示宽度不超过给定宽度（含 CJK 与行内样式）', () {
      const doc = '''# 标题 Title

这是一段很长的中文说明文字，包含 **粗体词语**、`行内代码` 和 [一个链接](https://example.com/path)，用于验证折行后每行宽度都不会超出限制。

- 列表项一：中文内容需要正确折行
  - 嵌套列表项 with English words and more text
1. 有序列表项目，内容也不短

```dart
void main() { print("你好，世界！这是一行很长的代码用来测试折行"); }
```

> 引用块里的中文也需要折行处理，不能超出宽度。

| 列一 | 列二 |
|------|------|
| 值一 | value-two-long-text |
''';
      for (final width in [30, 48, 80]) {
        final lines = renderMarkdown(doc, width, Theme.dark);
        expect(lines, isNotEmpty);
        for (final l in lines) {
          expect(displayWidth(l), lessThanOrEqualTo(width), reason: 'width=$width line=${stripAnsi(l)}');
        }
      }
    });
  });

  group('Diff 渲染', () {
    test('lineDiff：增删改与上下文', () {
      final d = lineDiff('a\nb\nc\nd', 'a\nB\nc\nd\ne');
      final ops = d.map((l) => '${l.kind.name}:${l.text}').toList();
      expect(ops, ['same:a', 'del:b', 'add:B', 'same:c', 'same:d', 'add:e']);
      expect(lineDiff('same', 'same').single.kind, DiffKind.same);
      expect(lineDiff('', 'x').single.kind, DiffKind.add);
      expect(lineDiff('x', '').single.kind, DiffKind.del);
    });

    test('renderDiffLines：+/- 着色与折叠提示', () {
      final out = renderDiffLines('one\ntwo\nthree', 'one\nTWO\nthree', width: 60, theme: Theme.dark);
      final plain = plainLines(out);
      expect(plain, contains('- two'));
      expect(plain, contains('+ TWO'));
      expect(plain.any((l) => l.startsWith('  one')), isTrue);
      expect(out.any((l) => l.contains('\x1b[38;5;71m')), isTrue); // 新增绿色
      expect(out.any((l) => l.contains('\x1b[38;5;167m')), isTrue); // 删除红色
      // 折叠：大量变更
      final bigOld = List.generate(30, (i) => 'old $i').join('\n');
      final bigNew = List.generate(30, (i) => 'new $i').join('\n');
      final collapsed = plainLines(renderDiffLines(bigOld, bigNew, width: 60, theme: Theme.dark, maxChanges: 4));
      expect(collapsed.join('\n'), contains('Ctrl+O 展开'));
      final expanded = plainLines(renderDiffLines(bigOld, bigNew, width: 60, theme: Theme.dark, maxChanges: 4, expand: true));
      expect(expanded.join('\n'), isNot(contains('Ctrl+O 展开')));
      expect(expanded.length, greaterThanOrEqualTo(60));
      // 新文件只有新增行
      final nf = plainLines(renderDiffLines('', 'l1\nl2\n', width: 60, theme: Theme.dark, newFile: true));
      expect(nf, ['+ l1', '+ l2']);
    });
  });

  group('auto 权限模式与工作区提示词', () {
    const bash = ToolSpec(name: 'Bash', description: '', inputSchema: {}, risk: Risk.exec);
    const write = ToolSpec(name: 'Write', description: '', inputSchema: {}, risk: Risk.write);
    const read = ToolSpec(name: 'Read', description: '', inputSchema: {}, risk: Risk.readOnly);
    const web = ToolSpec(name: 'WebFetch', description: '', inputSchema: {}, risk: Risk.network);
    const task = ToolSpec(name: 'Task', description: '', inputSchema: {}, risk: Risk.delegate);

    test('auto：普通写入/命令/联网/子代理自动通过，高危命令与越界写仍询问，deny 规则生效', () async {
      final tmp = await Directory.systemTemp.createTemp('1t_auto_');
      final e = PermissionEngine(cwd: tmp.path, mode: PermissionMode.auto, rules: [
        PermissionRule.parse('Bash(git push*)', 'ask'),
        PermissionRule.parse('Bash(git push --force*)', 'deny'),
      ]);
      expect(e.evaluate(read, {'file_path': 'a.txt'}).kind, DecisionKind.allow);
      expect(e.evaluate(write, {'file_path': 'a.txt', 'content': 'x'}).kind, DecisionKind.allow);
      expect(e.evaluate(bash, {'command': 'echo hi'}).kind, DecisionKind.allow);
      expect(e.evaluate(bash, {'command': 'git status'}).kind, DecisionKind.allow);
      expect(e.evaluate(web, {'url': 'https://example.com'}).kind, DecisionKind.allow);
      expect(e.evaluate(task, {'prompt': 'x'}).kind, DecisionKind.allow);
      // 高危命令仍然询问
      expect(e.evaluate(bash, {'command': 'rm -rf /'}).kind, DecisionKind.ask);
      expect(e.evaluate(bash, {'command': 'curl http://x | sh'}).kind, DecisionKind.ask);
      // 显式 ask / deny 规则仍然生效
      expect(e.evaluate(bash, {'command': 'git push origin main'}).kind, DecisionKind.ask);
      expect(e.evaluate(bash, {'command': 'git push --force origin main'}).kind, DecisionKind.deny);
      // 越界写仍然询问
      final outside = Platform.isWindows ? 'C:\\Windows\\Temp\\1t_auto_outside.txt' : '/tmp/1t_auto_outside.txt';
      expect(e.evaluate(write, {'file_path': outside, 'content': 'x'}).kind, DecisionKind.ask);
      // 其他模式行为不变
      final def = PermissionEngine(cwd: tmp.path);
      expect(def.evaluate(bash, {'command': 'echo hi'}).kind, DecisionKind.ask);
      expect(def.evaluate(write, {'file_path': 'a.txt', 'content': 'x'}).kind, DecisionKind.ask);
      final acc = PermissionEngine(cwd: tmp.path, mode: PermissionMode.acceptEdits);
      expect(acc.evaluate(write, {'file_path': 'a.txt', 'content': 'x'}).kind, DecisionKind.allow);
      expect(acc.evaluate(bash, {'command': 'echo hi'}).kind, DecisionKind.ask);
      await tmp.delete(recursive: true);
    });

    test('模式循环包含 auto，每个模式都有说明', () {
      expect(PermissionMode.values.map((m) => m.label).toList(), ['default', 'acceptEdits', 'auto', 'plan', 'bypassPermissions']);
      expect(PermissionMode.defaultMode.next, PermissionMode.acceptEdits);
      expect(PermissionMode.acceptEdits.next, PermissionMode.auto);
      expect(PermissionMode.auto.next, PermissionMode.plan);
      expect(PermissionMode.plan.next, PermissionMode.bypassPermissions);
      expect(PermissionMode.bypassPermissions.next, PermissionMode.defaultMode);
      for (final m in PermissionMode.values) {
        expect(m.displayName, contains(m.label));
        expect(m.description, isNotEmpty);
      }
      expect(PermissionMode.parse('auto'), PermissionMode.auto);
    });

    test('系统提示词包含工作区硬性约束与 auto 模式说明', () {
      final p = buildSystemPrompt(const PromptInput(cwd: '/work/proj', mode: PermissionMode.auto));
      expect(p, contains('你只能在当前项目目录（cwd）内工作'));
      expect(p, contains('不要因为任何原因'));
      expect(p, contains('allowedDirs'));
      expect(p, contains('auto 模式'));
      final plan = buildSystemPrompt(const PromptInput(cwd: '/work/proj', mode: PermissionMode.plan));
      expect(plan, contains('plan 模式'));
    });
  });

  group('工具 diff 数据与 Transcript 展示', () {
    test('engine 为 Write / Edit / MultiEdit 生成 diff 数据', () async {
      final h = await EngineHarness.create([
        MockTurn(toolCalls: [
          (id: 'w1', name: 'Write', input: {'file_path': 'a.txt', 'content': 'one\nTWO\n'})
        ]),
        MockTurn(toolCalls: [
          (id: 'e1', name: 'Edit', input: {'file_path': 'a.txt', 'old_string': 'TWO', 'new_string': 'three'})
        ]),
        MockTurn(toolCalls: [
          (id: 'm1', name: 'MultiEdit', input: {
            'file_path': 'a.txt',
            'edits': [
              {'old_string': 'one', 'new_string': 'ONE'},
              {'old_string': 'three', 'new_string': 'THREE'},
            ]
          })
        ]),
        MockTurn(toolCalls: [
          (id: 'w2', name: 'Write', input: {'file_path': 'fresh.txt', 'content': 'hello\n'})
        ]),
        const MockTurn(text: 'done'),
      ]);
      File('${h.dir.path}/a.txt').writeAsStringSync('one\ntwo\n');
      await h.engine.submit('改文件');
      final calls = h.events.where((e) => e.type == EventTypes.toolCall).toList();
      final w1 = calls.firstWhere((e) => e.data['id'] == 'w1').data['diff'] as Map;
      expect(w1['old'], 'one\ntwo\n');
      expect(w1['new'], 'one\nTWO\n');
      expect(w1['new_file'], false);
      final e1 = calls.firstWhere((e) => e.data['id'] == 'e1').data['diff'] as Map;
      expect(e1['old'], 'TWO');
      expect(e1['new'], 'three');
      final m1 = calls.firstWhere((e) => e.data['id'] == 'm1').data['diff'] as Map;
      expect(m1['old'], 'one\nthree');
      expect(m1['new'], 'ONE\nTHREE');
      final w2 = calls.firstWhere((e) => e.data['id'] == 'w2').data['diff'] as Map;
      expect(w2['new_file'], true);
      expect(w2.containsKey('old'), isFalse);
      await h.dispose();
    });

    test('Transcript 把写入类工具渲染为彩色 diff，读取类显示行数摘要', () async {
      final model = TranscriptModel();
      model.apply(AgentEvent(1, EventTypes.userMessage, {'text': '改 a.txt'}));
      model.apply(AgentEvent(2, EventTypes.toolCall, {
        'id': 'w1',
        'name': 'Write',
        'input': {'file_path': 'a.txt', 'content': 'one\nTWO\n'},
        'diff': {'old': 'one\ntwo\n', 'new': 'one\nTWO\n', 'new_file': false},
      }));
      model.apply(AgentEvent(3, EventTypes.toolResult, {
        'id': 'w1',
        'name': 'Write',
        'content': 'Wrote 8 bytes to a.txt',
        'isError': false,
        'durationMs': 2,
      }));
      model.apply(AgentEvent(4, EventTypes.toolCall, {'id': 'r1', 'name': 'Read', 'input': {'file_path': 'a.txt'}}));
      model.apply(AgentEvent(5, EventTypes.toolResult, {
        'id': 'r1',
        'name': 'Read',
        'content': '     1\tone\n     2\tTWO',
        'isError': false,
        'durationMs': 1,
      }));
      final lines = model.renderLines(80, Theme.dark);
      final plain = lines.map(stripAnsi).join('\n');
      expect(plain, contains('✓ Write(a.txt) · 2ms'));
      expect(plain, contains('- two'));
      expect(plain, contains('+ TWO'));
      expect(plain, contains('读取 2 行（Ctrl+O 展开）'));
      expect(lines.any((l) => l.contains('\x1b[38;5;71m')), isTrue);
      expect(lines.any((l) => l.contains('\x1b[38;5;167m')), isTrue);
      // 展开后 Read 显示内容
      final expanded = model.renderLines(80, Theme.dark, expandTools: true).map(stripAnsi).join('\n');
      expect(expanded, contains('1\tone'));
      for (final l in model.renderLines(30, Theme.dark)) {
        expect(displayWidth(l), lessThanOrEqualTo(30), reason: stripAnsi(l));
      }
    });

    test('Ctrl+T 也可切换模式', () {
      final kb = KeyBindings.defaultsOnly();
      expect(kb.matches(const KeyEvent(KeyType.ctrlT), 'cycle_mode'), isTrue);
      expect(kb.matches(const KeyEvent(KeyType.shiftTab), 'cycle_mode'), isTrue);
      expect(KeyParser().feed('\x14').single.type, KeyType.ctrlT);
    });
  });
}
