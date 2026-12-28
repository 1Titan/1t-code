import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

import 'test_helpers.dart';

BoxDecoration? _dialogCard(WidgetTester tester, AppTokens t) {
  final boxes = tester.widgetList<DecoratedBox>(
    find.descendant(
      of: find.byType(AppDialog),
      matching: find.byType(DecoratedBox),
    ),
  );
  for (final box in boxes) {
    final d = box.decoration;
    if (d is BoxDecoration &&
        d.color == t.surfaceRaised &&
        d.borderRadius == BorderRadius.circular(t.radiusXl)) {
      return d;
    }
  }
  return null;
}

Future<void> _pumpHost(
  WidgetTester tester, {
  required FocusNode triggerNode,
  required void Function(BuildContext) onOpen,
  Brightness brightness = Brightness.light,
}) async {
  await tester.pumpWidget(
    wrapShared(
      Builder(
        builder: (context) => ElevatedButton(
          focusNode: triggerNode,
          onPressed: () => onOpen(context),
          child: const Text('open'),
        ),
      ),
      brightness: brightness,
    ),
  );
}

void main() {
  setUpAll(bindTestTranslator);
  testWidgets('ConfirmDialog 默认聚焦取消、Tab 不逃逸、Esc 关闭并回焦', (tester) async {
    final handle = tester.ensureSemantics();
    final triggerNode = FocusNode();
    addTearDown(triggerNode.dispose);
    var confirmed = 0;
    await _pumpHost(
      tester,
      triggerNode: triggerNode,
      onOpen: (context) => showAppDialog<bool>(
        context: context,
        builder: (_) => ConfirmDialog(
          title: tr('gui.confirm.newSession.title'),
          message: tr('gui.confirm.newSession.body'),
          confirmLabel: tr('gui.confirm.newSession.action'),
          cancelLabel: tr('gui.shared.cancel'),
          onConfirm: () => confirmed++,
        ),
      ),
    );
    triggerNode.requestFocus();
    await tester.pump();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(ConfirmDialog), findsOneWidget);
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<ConfirmDialog>(),
      isNotNull,
    );
    for (var i = 0; i < 8; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<ConfirmDialog>(),
        isNotNull,
        reason: 'Tab #$i 逃出了对话框',
      );
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.pump();
    expect(find.byType(ConfirmDialog), findsNothing);
    expect(triggerNode.hasFocus, isTrue);
    expect(confirmed, 0);
    handle.dispose();
  });

  testWidgets('ConfirmDialog 取消返回 false，确认调用回调并返回 true', (tester) async {
    final triggerNode = FocusNode();
    addTearDown(triggerNode.dispose);
    var confirmed = 0;
    bool? result;
    await _pumpHost(
      tester,
      triggerNode: triggerNode,
      onOpen: (context) async {
        result = await showAppDialog<bool>(
          context: context,
          builder: (_) => ConfirmDialog(
            title: 'Delete session?',
            message: 'This cannot be undone.',
            confirmLabel: 'Delete session',
            tone: ConfirmTone.danger,
            onConfirm: () => confirmed++,
          ),
        );
      },
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('gui.shared.cancel')));
    await tester.pumpAndSettle();
    expect(result, isFalse);
    expect(confirmed, 0);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete session'));
    await tester.pumpAndSettle();
    expect(result, isTrue);
    expect(confirmed, 1);
    expect(find.byType(ConfirmDialog), findsNothing);
  });

  testWidgets('AppDialog 图标槽位、trailing 与 onClose 生效且保持语义', (tester) async {
    final handle = tester.ensureSemantics();
    final triggerNode = FocusNode();
    addTearDown(triggerNode.dispose);
    var closed = 0;
    await _pumpHost(
      tester,
      triggerNode: triggerNode,
      onOpen: (context) => showAppDialog<void>(
        context: context,
        builder: (dialogContext) => AppDialog(
          title: 'Title',
          message: 'Message',
          icon: Icons.lock_outline,
          iconTone: BadgeTone.warning,
          trailing: const StatusBadge(label: '1 / 3', dense: true),
          onClose: () {
            closed++;
            Navigator.of(dialogContext).maybePop();
          },
          maxWidth: 640,
          child: const Text('body'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    expect(find.text('1 / 3'), findsOneWidget);
    expect(find.byTooltip(tr('gui.shared.close')), findsOneWidget);
    final dialog = tester.widget<AppDialog>(find.byType(AppDialog));
    expect(dialog.maxWidth, 640);
    await tester.tap(find.byTooltip(tr('gui.shared.close')));
    await tester.pumpAndSettle();
    expect(closed, 1);
    expect(find.byType(AppDialog), findsNothing);
    handle.dispose();
  });

  testWidgets('ConfirmDialog 按语气选择图标与 440 宽度', (tester) async {
    for (final tone in ConfirmTone.values) {
      await tester.pumpWidget(
        wrapShared(
          ConfirmDialog(
            title: 'Confirm',
            confirmLabel: 'OK',
            tone: tone,
            onConfirm: () {},
          ),
        ),
      );
      final dialog = tester.widget<AppDialog>(find.byType(AppDialog));
      expect(dialog.maxWidth, 440);
      expect(
        dialog.icon,
        tone == ConfirmTone.danger
            ? Icons.warning_amber_rounded
            : Icons.help_outline,
      );
      expect(
        dialog.iconTone,
        tone == ConfirmTone.danger ? BadgeTone.danger : BadgeTone.info,
      );
    }
  });

  testWidgets('AppDialog 具备标题语义并渲染主体与操作', (tester) async {
    final handle = tester.ensureSemantics();
    final triggerNode = FocusNode();
    addTearDown(triggerNode.dispose);
    await _pumpHost(
      tester,
      triggerNode: triggerNode,
      onOpen: (context) => showAppDialog<void>(
        context: context,
        builder: (_) => AppDialog(
          title: 'Info',
          message: 'Details here',
          actions: [
            AppButton(
              label: 'close',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
          child: const Text('body-content'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Info'), findsOneWidget);
    expect(find.text('Details here'), findsOneWidget);
    expect(find.text('body-content'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Info')), findsWidgets);
    handle.dispose();
  });

  testWidgets('AppDialog v3 浮层：圆角 20、仅阴影不描边、内联 20 图标', (tester) async {
    final triggerNode = FocusNode();
    addTearDown(triggerNode.dispose);
    await _pumpHost(
      tester,
      triggerNode: triggerNode,
      onOpen: (context) => showAppDialog<void>(
        context: context,
        builder: (_) => AppDialog(
          title: 'Inspect',
          icon: Icons.lock_outline,
          iconTone: BadgeTone.warning,
          actions: [
            AppButton(
              label: 'ok',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final t = AppTokens.light;
    final card = _dialogCard(tester, t);
    expect(card, isNotNull);
    expect(card!.border, isNull);
    expect(card.boxShadow, [t.shadowLg]);
    final icon = tester.widget<Icon>(find.byIcon(Icons.lock_outline));
    expect(icon.size, 20);
    expect(icon.color, t.warningText);
    expect(
      find.ancestor(
        of: find.byIcon(Icons.lock_outline),
        matching: find.byType(Container),
      ),
      findsNothing,
    );
  });

  testWidgets('AppDialog 高对比：borderOverlay 2px 描边且无阴影', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.highContrastLight(),
        home: MediaQuery(
          data: const MediaQueryData(highContrast: true),
          child: AppDialog(
            title: 'HC',
            icon: Icons.warning_amber_rounded,
            iconTone: BadgeTone.danger,
          ),
        ),
      ),
    );
    final t = AppTokens.highContrastLight;
    final card = _dialogCard(tester, t);
    expect(card, isNotNull);
    expect(card!.boxShadow, isNull);
    final border = card.border! as Border;
    expect(border.top.color, t.borderOverlay);
    expect(border.top.width, 2);
  });

  for (final brightness in Brightness.values) {
    testWidgets('ConfirmDialog 对比度达标（${brightness.name}）', (tester) async {
      final handle = tester.ensureSemantics();
      final triggerNode = FocusNode();
      addTearDown(triggerNode.dispose);
      await _pumpHost(
        tester,
        triggerNode: triggerNode,
        brightness: brightness,
        onOpen: (context) => showAppDialog<void>(
          context: context,
          builder: (_) => ConfirmDialog(
            title: tr('gui.confirm.newSession.title'),
            message: tr('gui.confirm.newSession.body'),
            confirmLabel: tr('gui.confirm.newSession.action'),
            onConfirm: () {},
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  }
}
