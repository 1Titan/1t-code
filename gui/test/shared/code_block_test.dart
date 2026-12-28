import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

import 'test_helpers.dart';

void main() {
  setUpAll(bindTestTranslator);

  testWidgets('v3：codeBackground 底、borderSubtle 描边、radiusMd 圆角、32 高头部', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrapShared(const CodeBlock(code: 'final x = 1;', language: 'dart')),
    );
    expect(find.text('dart'), findsOneWidget);
    expect(find.byTooltip(tr('gui.chat.copyCode')), findsOneWidget);
    expect(selectableTexts(tester), contains('final x = 1;'));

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
    expect(decoration.borderRadius, BorderRadius.circular(10));
    expect(
      (decoration.border! as Border).top.color,
      AppTokens.light.borderSubtle,
    );
    expect(decoration.boxShadow, isNull);

    final header = tester.widget<SizedBox>(
      find
          .descendant(
            of: find.byType(CodeBlock),
            matching: find.byType(SizedBox),
          )
          .first,
    );
    expect(header.height, 32);

    final code = tester.widget<SelectableText>(
      find.descendant(
        of: find.byType(CodeBlock),
        matching: find.byType(SelectableText),
      ),
    );
    expect(code.style?.fontFamily, AppTokens.fontMono.first);
    expect(code.style?.fontFamilyFallback, AppTokens.fallbackMono);
    expect(code.style?.fontSize, AppTokens.light.textCode);
  });

  testWidgets('onCopy 回调被调用', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      wrapShared(CodeBlock(code: 'x', onCopy: () => calls++)),
    );
    await tester.tap(find.byTooltip(tr('gui.chat.copyCode')));
    await tester.pump();
    expect(calls, 1);
  });

  testWidgets('默认复制：写入剪贴板、2 秒内显示已复制、随后复位', (tester) async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          calls.add(call);
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(wrapShared(const CodeBlock(code: 'hello')));
    await tester.tap(find.byTooltip(tr('gui.chat.copyCode')));
    await tester.pump();
    await tester.pump();
    final setData = calls.firstWhere((c) => c.method == 'Clipboard.setData');
    expect((setData.arguments as Map)['text'], 'hello');
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(find.byTooltip(tr('gui.shared.copied')), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.byIcon(Icons.check), findsNothing);
    expect(find.byTooltip(tr('gui.chat.copyCode')), findsOneWidget);
    // 让 SnackBar 自动关闭，避免残留计时器。
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('空语言回退到默认标签', (tester) async {
    await tester.pumpWidget(wrapShared(const CodeBlock(code: 'x')));
    expect(find.text(tr('gui.chat.code.language')), findsOneWidget);
  });

  testWidgets('200% 缩放与减少动画不溢出', (tester) async {
    await tester.pumpWidget(
      wrapShared(
        const CodeBlock(
          code: 'final veryLongIdentifier = 123;',
          language: 'dart',
        ),
        textScaler: const TextScaler.linear(2.0),
        disableAnimations: true,
      ),
    );
    expect(tester.takeException(), isNull);
  });

  for (final brightness in Brightness.values) {
    testWidgets('CodeBlock 对比度达标（${brightness.name}）', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        wrapShared(
          const CodeBlock(code: 'final x = 1;', language: 'dart'),
          brightness: brightness,
        ),
      );
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });
  }
}
