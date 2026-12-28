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

  testWidgets('SurfaceCard 默认 14 圆角、hairline 描边、无阴影，selected/elevated 可切换', (
    tester,
  ) async {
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
                elevated: true,
                radius: 16,
                child: Text('picked'),
              ),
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

    final plain = decorationOf('plain');
    expect(plain.color, AppTokens.light.surfaceRaised);
    expect(plain.borderRadius, BorderRadius.circular(14));
    expect((plain.border! as Border).top.color, AppTokens.light.borderHairline);
    expect(plain.boxShadow, isNull);
    final picked = decorationOf('picked');
    expect(picked.color, AppTokens.light.primarySubtle);
    expect(picked.borderRadius, BorderRadius.circular(16));
    expect((picked.border! as Border).top.color, AppTokens.light.primary);
    expect(picked.boxShadow, isNotEmpty);
  });

  testWidgets('EmptyState 渲染图标、标题、说明与操作', (tester) async {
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
    final iconBox = tester.getSize(
      find
          .ancestor(
            of: find.byIcon(Icons.chat_bubble_outline),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(iconBox, const Size(56, 56));
    await tester.tap(find.text('start'));
    await tester.tap(find.text('more'));
    expect(primary, 1);
    expect(secondary, 1);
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
