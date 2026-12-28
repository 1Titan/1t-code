import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/chat/thinking_panel.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

Future<void> _pumpPanel(
  WidgetTester tester,
  ThinkingPanel panel, {
  AppThemeMode themeMode = AppThemeMode.light,
  TextScaler textScaler = TextScaler.noScaling,
  bool disableAnimations = false,
  Size size = const Size(800, 600),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final theme = themeMode == AppThemeMode.dark
      ? AppTheme.dark()
      : AppTheme.light();
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: textScaler,
            disableAnimations: disableAnimations,
          ),
          child: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: panel,
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUp(() {
    bindTranslator((key, {vars}) {
      if (key == 'gui.chat.thinking.duration' && vars != null) {
        return 'Took ${vars['duration']}';
      }
      return key;
    });
  });

  testWidgets('流式条目默认展开并显示 spinner 与进行中文案', (tester) async {
    final handle = tester.ensureSemantics();
    final item = ThinkingItem(text: '逐步分析', isStreaming: true);
    await _pumpPanel(tester, ThinkingPanel(item: item));

    expect(find.text('gui.chat.thinking.title'), findsOneWidget);
    expect(find.text('gui.chat.thinking.active'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(SelectableText), findsOneWidget);

    final semantics = tester.getSemantics(
      find.bySemanticsLabel(RegExp('gui.chat.thinking.title')),
    );
    expect(
      semantics,
      isSemantics(
        isButton: true,
        hasExpandedState: true,
        isExpanded: true,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('点击头部可折叠与展开并更新语义状态', (tester) async {
    final handle = tester.ensureSemantics();
    final item = ThinkingItem(text: '逐步分析', isStreaming: true);
    await _pumpPanel(tester, ThinkingPanel(item: item));
    expect(find.byType(SelectableText), findsOneWidget);

    await tester.tap(find.text('gui.chat.thinking.title'));
    await tester.pump();
    expect(find.byType(SelectableText), findsNothing);
    var semantics = tester.getSemantics(
      find.bySemanticsLabel(RegExp('gui.chat.thinking.title')),
    );
    expect(semantics, isSemantics(isExpanded: false));

    await tester.tap(find.text('gui.chat.thinking.title'));
    await tester.pump();
    expect(find.byType(SelectableText), findsOneWidget);
    semantics = tester.getSemantics(
      find.bySemanticsLabel(RegExp('gui.chat.thinking.title')),
    );
    expect(semantics, isSemantics(isExpanded: true));
    handle.dispose();
  });

  testWidgets('完成条目默认折叠并显示耗时', (tester) async {
    final handle = tester.ensureSemantics();
    final item = ThinkingItem(
      text: '已完成思考',
      duration: const Duration(milliseconds: 2300),
    );
    await _pumpPanel(tester, ThinkingPanel(item: item));

    expect(find.byType(SelectableText), findsNothing);
    expect(find.text('Took 2.3s'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    final semantics = tester.getSemantics(
      find.bySemanticsLabel(RegExp('gui.chat.thinking.title')),
    );
    expect(semantics, isSemantics(isExpanded: false));
    expect(semantics.label, contains('2.3s'));
    handle.dispose();
  });

  testWidgets('流式转完成后自动折叠；用户手动展开后保持展开', (tester) async {
    final auto = ThinkingItem(text: '自动', isStreaming: true);
    await _pumpPanel(
      tester,
      ThinkingPanel(key: const ValueKey('auto'), item: auto),
    );
    expect(find.byType(SelectableText), findsOneWidget);
    auto.isStreaming = false;
    auto.duration = const Duration(milliseconds: 800);
    await _pumpPanel(
      tester,
      ThinkingPanel(key: const ValueKey('auto'), item: auto),
    );
    expect(find.byType(SelectableText), findsNothing);

    final manual = ThinkingItem(text: '手动', isStreaming: true);
    await _pumpPanel(
      tester,
      ThinkingPanel(key: const ValueKey('manual'), item: manual),
    );
    await tester.tap(find.text('gui.chat.thinking.title'));
    await tester.pump();
    await tester.tap(find.text('gui.chat.thinking.title'));
    await tester.pump();
    expect(find.byType(SelectableText), findsOneWidget);
    manual.isStreaming = false;
    manual.duration = const Duration(milliseconds: 1200);
    await _pumpPanel(
      tester,
      ThinkingPanel(key: const ValueKey('manual'), item: manual),
    );
    expect(find.byType(SelectableText), findsOneWidget);
    expect(find.text('Took 1.2s'), findsOneWidget);
  });

  testWidgets('减少动画时进度指示为静态图标', (tester) async {
    final item = ThinkingItem(text: '静态', isStreaming: true);
    await _pumpPanel(
      tester,
      ThinkingPanel(item: item),
      disableAnimations: true,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byIcon(Icons.hourglass_top), findsOneWidget);
  });

  testWidgets('超长内容限高滚动、200% 缩放与双主题不溢出', (tester) async {
    for (final mode in [AppThemeMode.light, AppThemeMode.dark]) {
      final item = ThinkingItem(
        text: '很长的思考内容\n' * 80,
        duration: const Duration(seconds: 12),
      );
      await _pumpPanel(
        tester,
        ThinkingPanel(item: item, initiallyExpanded: true),
        themeMode: mode,
        textScaler: const TextScaler.linear(2.0),
        disableAnimations: true,
        size: const Size(600, 800),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsNWidgets(2));
    }
  });

  testWidgets('v3 行式：无卡片/阴影/边框，展开为 2px 竖线 + muted 文本', (tester) async {
    final item = ThinkingItem(
      text: '思考正文',
      duration: const Duration(milliseconds: 4200),
    );
    await _pumpPanel(tester, ThinkingPanel(item: item));
    expect(find.byType(SurfaceCard), findsNothing);
    expect(
      tester.getSize(find.byType(FocusableAction)).height,
      lessThanOrEqualTo(40),
    );
    for (final element in find.byType(Container).evaluate()) {
      final decoration = (element.widget as Container).decoration;
      if (decoration is BoxDecoration) {
        expect(decoration.boxShadow, isNull);
        expect(decoration.color, isNot(AppTokens.light.surfaceRaised));
      }
    }
    expect(find.text('Took 4.2s'), findsOneWidget);

    await tester.tap(find.text('gui.chat.thinking.title'));
    await tester.pump();
    expect(find.text('思考正文'), findsOneWidget);
    final bars = find.byWidgetPredicate((w) {
      if (w is! Container) return false;
      final decoration = w.decoration;
      if (decoration is! BoxDecoration) return false;
      final border = decoration.border;
      return border is Border && border.left.width == 2;
    });
    expect(bars, findsOneWidget);
  });

  testWidgets('可访问性：对比度与有标签点击目标', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpPanel(
      tester,
      ThinkingPanel(
        item: ThinkingItem(
          text: '思考过程正文',
          duration: const Duration(seconds: 2),
        ),
        initiallyExpanded: true,
      ),
    );
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}
