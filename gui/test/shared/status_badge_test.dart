import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

import 'test_helpers.dart';

void main() {
  setUpAll(bindTestTranslator);
  testWidgets('各语气徽标均包含图标与文字', (tester) async {
    await tester.pumpWidget(
      wrapShared(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final tone in BadgeTone.values)
              StatusBadge(
                label: 'badge-${tone.name}',
                tone: tone,
                icon: Icons.circle_outlined,
              ),
          ],
        ),
      ),
    );
    for (final tone in BadgeTone.values) {
      final finder = find.byWidgetPredicate(
        (w) => w is StatusBadge && w.tone == tone,
      );
      expect(finder, findsOneWidget);
      expect(
        find.descendant(of: finder, matching: find.byType(Icon)),
        findsOneWidget,
      );
      expect(find.text('badge-${tone.name}'), findsOneWidget);
    }
  });

  testWidgets('可点击徽标具备按钮语义与点击回调', (tester) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(
      wrapShared(
        StatusBadge(
          label: 'auto',
          tone: BadgeTone.info,
          icon: Icons.info_outline,
          onTap: () => taps++,
        ),
      ),
    );
    await tester.tap(find.byType(StatusBadge));
    expect(taps, 1);
    expect(
      tester.getSemantics(find.byType(StatusBadge)),
      isSemantics(label: 'auto', isButton: true, hasTapAction: true),
    );
    handle.dispose();
  });

  testWidgets('胶囊圆角、最小高度 22、dense 更紧凑且支持 leading', (tester) async {
    await tester.pumpWidget(
      wrapShared(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const StatusBadge(
              label: 'normal',
              tone: BadgeTone.success,
              icon: Icons.check,
            ),
            const StatusBadge(
              label: 'compact',
              tone: BadgeTone.neutral,
              dense: true,
              leading: Icon(Icons.circle, size: 12),
            ),
          ],
        ),
      ),
    );
    final normal = tester.getSize(find.byType(StatusBadge).first);
    final compact = tester.getSize(find.byType(StatusBadge).last);
    expect(normal.height, greaterThanOrEqualTo(22));
    expect(compact.height, lessThan(normal.height));
    final box = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byType(StatusBadge).first,
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    final decoration = box.decoration as BoxDecoration;
    expect(decoration.borderRadius, BorderRadius.circular(9999));
    expect(decoration.color, AppTokens.light.successSubtle);
    expect(decoration.border, isNull);
  });

  testWidgets('v3 无描边：中性用 badgeNeutral*，文字为 micro 11 w500', (tester) async {
    await tester.pumpWidget(
      wrapShared(
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            StatusBadge(label: 'neutral', tone: BadgeTone.neutral),
            StatusBadge(label: 'danger', tone: BadgeTone.danger),
          ],
        ),
      ),
    );
    final t = AppTokens.light;
    BoxDecoration decorationOf(String label) {
      final finder = find.byWidgetPredicate(
        (w) => w is StatusBadge && w.label == label,
      );
      final box = tester.widget<DecoratedBox>(
        find.descendant(of: finder, matching: find.byType(DecoratedBox)).first,
      );
      return box.decoration as BoxDecoration;
    }

    expect(decorationOf('neutral').color, t.badgeNeutralBg);
    expect(decorationOf('neutral').border, isNull);
    expect(decorationOf('danger').color, t.dangerSubtle);
    expect(decorationOf('danger').border, isNull);
    final neutralText = tester.widget<Text>(find.text('neutral'));
    expect(neutralText.style!.color, t.badgeNeutralText);
    expect(neutralText.style!.fontSize, t.textMicro);
    expect(neutralText.style!.fontWeight, FontWeight.w500);
  });

  for (final brightness in Brightness.values) {
    testWidgets('徽标对比度达标（${brightness.name}）', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        wrapShared(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final tone in BadgeTone.values)
                StatusBadge(label: tone.name, tone: tone, icon: Icons.check),
            ],
          ),
          brightness: brightness,
        ),
      );
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });
  }
}
