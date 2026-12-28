import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

import 'test_helpers.dart';

void main() {
  setUpAll(bindTestTranslator);
  testWidgets('标题、粗体、斜体与行内代码渲染为文本 span', (tester) async {
    await tester.pumpWidget(
      wrapShared(
        const MarkdownView(
          markdown: '# Heading One\n\nPlain **bold** and *italic* with `code`.',
        ),
      ),
    );
    expect(find.byType(SelectableText), findsNWidgets(2));
    final texts = selectableTexts(tester);
    expect(texts[0], 'Heading One');
    expect(texts[1], 'Plain bold and italic with code.');
    final root = tester.widget<SelectableText>(
      find.byType(SelectableText).last,
    );
    final spans = (root.textSpan as TextSpan).children!.cast<TextSpan>();
    expect(spans.any((s) => s.style?.fontWeight == FontWeight.w600), isTrue);
    expect(spans.any((s) => s.style?.fontStyle == FontStyle.italic), isTrue);
    final inline = spans.firstWhere(
      (s) => s.style?.fontFamily == AppTokens.fontMono.first,
    );
    expect(inline.style?.backgroundColor, AppTokens.light.codeInlineBg);
  });

  testWidgets('列表、引用、链接与水平线渲染', (tester) async {
    await tester.pumpWidget(
      wrapShared(
        const MarkdownView(
          markdown: '- first\n- second\n\n1. one\n2. two\n\n> quoted line\n\n---\n\nSee [docs](https://example.com).',
        ),
      ),
    );
    expect(find.text('•'), findsNWidgets(2));
    expect(find.text('1.'), findsOneWidget);
    expect(find.text('2.'), findsOneWidget);
    expect(find.byType(Divider), findsOneWidget);
    final texts = selectableTexts(tester);
    expect(texts, contains('first'));
    expect(texts, contains('second'));
    expect(texts, contains('quoted line'));
    expect(texts.any((s) => s.contains('See docs')), isTrue);
    expect(texts.any((s) => s.contains('https://example.com')), isTrue);
  });

  testWidgets('围栏代码块显示语言标签与复制按钮', (tester) async {
    await tester.pumpWidget(
      wrapShared(const MarkdownView(markdown: '```dart\nfinal x = 1;\n```')),
    );
    expect(find.byType(CodeBlock), findsOneWidget);
    expect(find.text('dart'), findsOneWidget);
    expect(find.byTooltip(tr('gui.chat.copyCode')), findsOneWidget);
    expect(selectableTexts(tester), contains('final x = 1;'));
  });

  testWidgets('未闭合围栏在流式阶段仍渲染为代码块', (tester) async {
    await tester.pumpWidget(
      wrapShared(
        const MarkdownView(
          markdown: 'Before\n\n```python\nprint(1)\nprint(2',
          isStreaming: true,
        ),
      ),
    );
    expect(find.byType(CodeBlock), findsOneWidget);
    expect(find.text('python'), findsOneWidget);
    expect(find.byKey(const Key('markdown-streaming-cursor')), findsOneWidget);
    expect(selectableTexts(tester), contains('print(1)\nprint(2'));
  });

  testWidgets('代码块使用 codeBackground/borderSubtle 与等宽令牌字体', (tester) async {
    await tester.pumpWidget(
      wrapShared(const MarkdownView(markdown: '```dart\nfinal x = 1;\n```')),
    );
    final container = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(CodeBlock),
            matching: find.byType(Container),
          )
          .first,
    );
    final decoration = container.decoration! as BoxDecoration;
    expect(decoration.color, AppTokens.light.codeBackground);
    expect(
      (decoration.border! as Border).top.color,
      AppTokens.light.borderSubtle,
    );
    final code = tester.widget<SelectableText>(
      find.descendant(
        of: find.byType(CodeBlock),
        matching: find.byType(SelectableText),
      ),
    );
    expect(code.style?.fontFamily, AppTokens.fontMono.first);
    expect(code.style?.fontSize, AppTokens.light.textCode);
  });

  testWidgets('GFM 表格降级为等宽文本代码块', (tester) async {
    await tester.pumpWidget(
      wrapShared(
        const MarkdownView(
          markdown: '| name | value |\n| --- | --- |\n| a | 1 |',
        ),
      ),
    );
    expect(find.byType(CodeBlock), findsOneWidget);
    expect(
      selectableTexts(tester).any((s) => s.contains('| name | value |')),
      isTrue,
    );
  });

  testWidgets('未闭合的粗体与行内代码按字面文本渲染', (tester) async {
    await tester.pumpWidget(
      wrapShared(const MarkdownView(markdown: 'unclosed **bold and `code')),
    );
    final texts = selectableTexts(tester);
    expect(texts.single, 'unclosed **bold and `code');
    expect(find.byType(CodeBlock), findsNothing);
  });

  testWidgets('v3 字阶：h1 18 / h2 16 / h3 15，全部 w600', (tester) async {
    await tester.pumpWidget(
      wrapShared(const MarkdownView(markdown: '# 一\n\n## 二\n\n### 三')),
    );
    final texts = tester
        .widgetList<SelectableText>(find.byType(SelectableText))
        .toList();
    expect(texts, hasLength(3));
    final sizes = [18.0, 16.0, 15.0];
    for (var i = 0; i < 3; i++) {
      final style = texts[i].textSpan!.style!;
      expect(style.fontSize, sizes[i], reason: 'h${i + 1}');
      expect(style.fontWeight, FontWeight.w600, reason: 'h${i + 1}');
    }
  });

  testWidgets('v3 正文 14/22，块间距 12', (tester) async {
    await tester.pumpWidget(
      wrapShared(const MarkdownView(markdown: '第一段\n\n第二段')),
    );
    final texts = tester
        .widgetList<SelectableText>(find.byType(SelectableText))
        .toList();
    expect(texts, hasLength(2));
    final style = texts.first.textSpan!.style!;
    expect(style.fontSize, AppTokens.light.textBody);
    expect(style.height! * style.fontSize!, closeTo(22, 0.1));
    final first = tester.getRect(find.byType(SelectableText).first);
    final second = tester.getRect(find.byType(SelectableText).last);
    expect(second.top - first.bottom, closeTo(12, 0.01));
  });

  for (final brightness in Brightness.values) {
    testWidgets('MarkdownView 对比度达标（${brightness.name}）', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        wrapShared(
          const MarkdownView(
            markdown: '# Title\n\nText with **bold** and [link](https://example.com).\n\n- item one\n- item two\n\n```dart\nvar a = 1;\n```',
          ),
          brightness: brightness,
        ),
      );
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });
  }
}
