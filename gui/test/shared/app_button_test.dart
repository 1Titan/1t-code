import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

import 'test_helpers.dart';

void main() {
  setUpAll(bindTestTranslator);
  testWidgets('四种变体与三种尺寸均可渲染并触发点击', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      wrapShared(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final variant in AppButtonVariant.values)
              AppButton(
                label: 'btn-${variant.name}',
                variant: variant,
                icon: Icons.add,
                onPressed: () => taps++,
              ),
            for (final size in AppButtonSize.values)
              AppButton(
                label: 'size-${size.name}',
                size: size,
                onPressed: () {},
              ),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    for (final variant in AppButtonVariant.values) {
      await tester.tap(find.text('btn-${variant.name}'));
    }
    expect(taps, 4);
  });

  testWidgets('禁用态不可点击且语义 enabled=false', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(wrapShared(const AppButton(label: 'disabled-btn')));
    await tester.tap(find.text('disabled-btn'));
    expect(
      tester.getSemantics(find.byType(AppButton)),
      isSemantics(
        label: 'disabled-btn',
        isButton: true,
        isEnabled: false,
        hasTapAction: false,
      ),
    );
    handle.dispose();
  });

  testWidgets('加载态显示 spinner、拦截点击并保留 liveRegion 语义', (tester) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(
      wrapShared(
        AppButton(label: 'save-btn', loading: true, onPressed: () => taps++),
      ),
    );
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('save-btn'), findsWidgets);
    await tester.tap(find.byType(AppButton));
    expect(taps, 0);
    final node = tester.getSemantics(find.byType(AppButton));
    expect(node.label, 'save-btn');
    expect(node.flagsCollection.isLiveRegion, isTrue);
    handle.dispose();
  });

  testWidgets('键盘 Enter 激活按钮', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      wrapShared(AppButton(label: 'key-btn', onPressed: () => taps++)),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('减少动画时无异常且仍可渲染', (tester) async {
    await tester.pumpWidget(
      wrapShared(
        AppButton(label: 'calm', onPressed: () {}),
        disableAnimations: true,
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('三档高度 32/36/40、圆角 10 与主按钮主题色', (tester) async {
    await tester.pumpWidget(
      wrapShared(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final size in AppButtonSize.values)
              AppButton(label: 'h-${size.name}', size: size, onPressed: () {}),
          ],
        ),
      ),
    );
    const expected = {
      AppButtonSize.small: 32.0,
      AppButtonSize.medium: 36.0,
      AppButtonSize.large: 40.0,
    };
    for (final entry in expected.entries) {
      final finder = find.ancestor(
        of: find.text('h-${entry.key.name}'),
        matching: find.byType(AppButton),
      );
      expect(
        tester.getSize(finder).height,
        entry.value,
        reason: entry.key.name,
      );
    }
    final box = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(AppButton).first,
        matching: find.byType(AnimatedContainer),
      ),
    );
    final decoration = box.decoration! as BoxDecoration;
    expect(decoration.borderRadius, BorderRadius.circular(10));
    expect(decoration.color, AppTokens.light.primary);
    expect(decoration.border, isNull);
  });

  testWidgets('变体配色：primary/danger 实心，secondary 细边，ghost 无底无框', (tester) async {
    await tester.pumpWidget(
      wrapShared(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final variant in AppButtonVariant.values)
              AppButton(
                label: variant.name,
                variant: variant,
                onPressed: () {},
              ),
          ],
        ),
      ),
    );
    BoxDecoration decorationOf(AppButtonVariant variant) {
      final finder = find.byWidgetPredicate(
        (w) => w is AppButton && w.variant == variant,
      );
      final box = tester.widget<AnimatedContainer>(
        find.descendant(of: finder, matching: find.byType(AnimatedContainer)),
      );
      return box.decoration! as BoxDecoration;
    }

    final t = AppTokens.light;
    final primary = decorationOf(AppButtonVariant.primary);
    expect(primary.color, t.primary);
    final secondary = decorationOf(AppButtonVariant.secondary);
    expect(secondary.color, t.surface);
    expect((secondary.border! as Border).top.color, t.borderSubtle);
    expect((secondary.border! as Border).top.width, 1);
    final ghost = decorationOf(AppButtonVariant.ghost);
    expect(ghost.color, t.transparent);
    expect(ghost.border, isNull);
    final danger = decorationOf(AppButtonVariant.danger);
    expect(danger.color, t.danger);
    expect(danger.border, isNull);
  });

  testWidgets('AppIconButton：36 视觉 / 44 命中、tooltip 语义与禁用态', (tester) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(
      wrapShared(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIconButton(
              icon: Icons.copy,
              tooltip: 'Copy',
              onPressed: () => taps++,
            ),
            const AppIconButton(icon: Icons.close, tooltip: 'Close'),
          ],
        ),
      ),
    );
    expect(find.byTooltip('Copy'), findsOneWidget);
    final size = tester.getSize(find.byType(AppIconButton).first);
    expect(size.width, 44);
    expect(size.height, 44);
    await tester.tap(find.byType(AppIconButton).first);
    expect(taps, 1);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Copy')),
      isSemantics(label: 'Copy', isButton: true, isEnabled: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Close')),
      isSemantics(label: 'Close', isButton: true, isEnabled: false),
    );
    await tester.tap(find.byType(AppIconButton).last);
    expect(taps, 1);
    handle.dispose();
  });

  for (final brightness in Brightness.values) {
    testWidgets('按钮对比度与可点击目标达标（${brightness.name}）', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        wrapShared(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final variant in AppButtonVariant.values)
                AppButton(
                  label: tr('gui.shared.retry'),
                  variant: variant,
                  onPressed: () {},
                ),
            ],
          ),
          brightness: brightness,
        ),
      );
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  }
}
