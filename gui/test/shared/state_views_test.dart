import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

import 'test_helpers.dart';

void main() {
  setUpAll(bindTestTranslator);
  testWidgets('LoadingState 300ms 内不显示，超过后显示骨架', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      wrapShared(const LoadingState(label: 'loading-sessions')),
    );
    expect(find.byKey(const Key('skeleton-shimmer')), findsNothing);
    expect(find.bySemanticsLabel('loading-sessions'), findsNothing);
    await tester.pump(const Duration(milliseconds: 299));
    expect(find.byKey(const Key('skeleton-shimmer')), findsNothing);
    await tester.pump(const Duration(milliseconds: 2));
    expect(find.byKey(const Key('skeleton-shimmer')), findsOneWidget);
    expect(find.bySemanticsLabel('loading-sessions'), findsOneWidget);
    // 卸载以释放重复动画控制器。
    await tester.pumpWidget(const SizedBox.shrink());
    handle.dispose();
  });

  testWidgets('LoadingState 非骨架模式显示 spinner 与文案', (tester) async {
    await tester.pumpWidget(
      wrapShared(const LoadingState(label: 'working', skeleton: false)),
    );
    await tester.pump(const Duration(milliseconds: 310));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('working'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('LoadingState 减少动画时骨架静态', (tester) async {
    await tester.pumpWidget(
      wrapShared(const LoadingState(), disableAnimations: true),
    );
    await tester.pump(const Duration(milliseconds: 310));
    expect(find.byKey(const Key('skeleton-shimmer')), findsNothing);
    expect(find.byType(FractionallySizedBox), findsNWidgets(3));
  });

  testWidgets('SurfaceCard 默认平面：surface + hairline、圆角 14、无阴影', (tester) async {
    await tester.pumpWidget(
      wrapShared(
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(width: 200, child: SurfaceCard(child: Text('plain'))),
            SizedBox(height: 8),
            SizedBox(
              width: 200,
              child: SurfaceCard(
                selected: true,
                bordered: false,
                radius: 16,
                child: Text('picked'),
              ),
            ),
            SizedBox(height: 8),
            SizedBox(
              width: 200,
              child: SurfaceCard(
                bordered: false,
                elevated: true,
                child: Text('floating'),
              ),
            ),
            SizedBox(height: 8),
            SizedBox(
              width: 200,
              child: SurfaceCard(bordered: false, child: Text('bare')),
            ),
          ],
        ),
      ),
    );
    BoxDecoration decorationOf(String label) {
      final box = tester.widget<DecoratedBox>(
        find
            .ancestor(of: find.text(label), matching: find.byType(DecoratedBox))
            .first,
      );
      return box.decoration as BoxDecoration;
    }

    final t = AppTokens.light;
    final plain = decorationOf('plain');
    expect(plain.color, t.surface);
    expect(plain.borderRadius, BorderRadius.circular(14));
    expect((plain.border! as Border).top.color, t.borderHairline);
    expect(plain.boxShadow, isNull);

    final picked = decorationOf('picked');
    expect(picked.color, t.rowSelected);
    expect(picked.borderRadius, BorderRadius.circular(16));
    expect((picked.border! as Border).top.color, t.primary);

    final floating = decorationOf('floating');
    expect(floating.border, isNull);
    expect(floating.boxShadow, isNotEmpty);

    final bare = decorationOf('bare');
    expect(bare.border, isNull);
    expect(bare.boxShadow, isNull);
  });

  testWidgets('SurfaceCard 禁止 elevated 与 bordered 叠加', (tester) async {
    expect(
      () => SurfaceCard(elevated: true, child: const SizedBox()),
      throwsAssertionError,
    );
  });

  testWidgets('EmptyState 渲染线性图标、标题、说明与操作', (tester) async {
    var primary = 0;
    var secondary = 0;
    await tester.pumpWidget(
      wrapShared(
        EmptyState(
          icon: Icons.chat_bubble_outline,
          title: tr('gui.todos.empty.title'),
          body: tr('gui.todos.empty.body'),
          primaryAction: AppButton(label: 'start', onPressed: () => primary++),
          secondaryAction: AppButton(
            label: 'more',
            variant: AppButtonVariant.ghost,
            onPressed: () => secondary++,
          ),
        ),
      ),
    );
    expect(find.text(tr('gui.todos.empty.title')), findsOneWidget);
    expect(find.text(tr('gui.todos.empty.body')), findsOneWidget);
    final icon = tester.widget<Icon>(find.byIcon(Icons.chat_bubble_outline));
    expect(icon.size, 24);
    expect(icon.color, AppTokens.light.textMuted);
    final title = tester.widget<Text>(find.text(tr('gui.todos.empty.title')));
    expect(title.style!.fontSize, 18);
    expect(title.style!.fontWeight, FontWeight.w600);
    final body = tester.widget<Text>(find.text(tr('gui.todos.empty.body')));
    expect(body.style!.fontSize, 13);
    expect(body.style!.color, AppTokens.light.textMuted);
    await tester.tap(find.text('start'));
    await tester.tap(find.text('more'));
    expect(primary, 1);
    expect(secondary, 1);
  });

  testWidgets('LoadingState 骨架条使用 rowHover 与 radiusSm', (tester) async {
    await tester.pumpWidget(
      wrapShared(const LoadingState(delay: Duration.zero)),
    );
    await tester.pump(const Duration(milliseconds: 1));
    final containers = tester.widgetList<Container>(
      find.descendant(
        of: find.byType(LoadingState),
        matching: find.byType(Container),
      ),
    );
    final bars = containers
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .toList();
    expect(bars, isNotEmpty);
    for (final decoration in bars) {
      expect(decoration.color, AppTokens.light.rowHover);
      expect(decoration.borderRadius, BorderRadius.circular(6));
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('ErrorState 展示详情并触发重试与次操作', (tester) async {
    var retries = 0;
    var extras = 0;
    await tester.pumpWidget(
      wrapShared(
        ErrorState(
          title: tr('gui.chat.error.title'),
          message: tr('gui.shared.error.unknown'),
          detail: 'gateway timeout',
          onRetry: () => retries++,
          secondaryAction: AppButton(
            label: 'settings',
            variant: AppButtonVariant.secondary,
            onPressed: () => extras++,
          ),
        ),
      ),
    );
    expect(find.text(tr('gui.chat.error.title')), findsOneWidget);
    expect(find.text(tr('gui.shared.error.unknown')), findsOneWidget);
    expect(find.text('gateway timeout'), findsOneWidget);
    final errorIcon = tester.widget<Icon>(find.byIcon(Icons.error_outline));
    expect(errorIcon.size, 24);
    expect(errorIcon.color, AppTokens.light.dangerText);
    await tester.tap(find.text(tr('gui.shared.retry')));
    await tester.tap(find.text('settings'));
    expect(retries, 1);
    expect(extras, 1);
  });

  testWidgets('PartialFailureBanner 列出失败项并响应重试/关闭', (tester) async {
    var retries = 0;
    var dismissed = 0;
    await tester.pumpWidget(
      wrapShared(
        PartialFailureBanner(
          items: const ['mcp: server-a', 'mcp: server-b'],
          onRetry: () => retries++,
          onDismiss: () => dismissed++,
        ),
      ),
    );
    expect(find.text('mcp: server-a'), findsOneWidget);
    expect(find.text('mcp: server-b'), findsOneWidget);
    await tester.tap(find.text(tr('gui.shared.retry')));
    await tester.tap(find.byTooltip(tr('gui.shared.close')));
    expect(retries, 1);
    expect(dismissed, 1);
  });

  for (final brightness in Brightness.values) {
    testWidgets('StateViews 对比度达标（${brightness.name}）', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        wrapShared(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              EmptyState(
                icon: Icons.inbox_outlined,
                title: tr('gui.chat.empty.title'),
                body: tr('gui.chat.empty.body'),
              ),
              ErrorState(
                title: tr('gui.chat.error.title'),
                message: tr('gui.shared.error.unknown'),
                onRetry: () {},
              ),
              PartialFailureBanner(
                items: [tr('gui.shell.partialFailures.mcp')],
              ),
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
