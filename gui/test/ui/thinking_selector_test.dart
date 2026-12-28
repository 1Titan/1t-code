import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/composer/thinking_selector.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

const Map<String, String> _messages = {
  'gui.thinking.label': 'Thinking',
  'gui.thinking.shortLabel': 'Thinking',
  'gui.thinking.off': 'Off',
  'gui.thinking.low': 'Low',
  'gui.thinking.medium': 'Medium',
  'gui.thinking.high': 'High',
  'gui.thinking.max': 'Max',
  'thinking.desc.off': 'No extended thinking; answer directly',
  'thinking.desc.low': 'Light thinking',
  'thinking.desc.medium': 'Balanced thinking',
  'thinking.desc.high': 'Deep thinking',
  'thinking.desc.max': 'Maximum budget',
  'gui.shared.loading': 'Loading…',
};

void _bindMessages() {
  bindTranslator((key, {vars}) => _messages[key] ?? key);
}

Widget _wrap(
  Widget child, {
  Brightness brightness = Brightness.light,
  TextScaler textScaler = TextScaler.noScaling,
  bool disableAnimations = false,
}) {
  return MaterialApp(
    theme: brightness == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: textScaler,
          disableAnimations: disableAnimations,
          size: const Size(800, 700),
        ),
        child: Scaffold(body: Center(child: child)),
      ),
    ),
  );
}

void main() {
  setUp(_bindMessages);

  testWidgets('扁平按钮显示当前挡位，点击打开菜单，选择新挡位回调且当前挡位不回调', (tester) async {
    final calls = <ThinkingOption>[];
    await tester.pumpWidget(
      _wrap(ThinkingSelector(value: ThinkingOption.off, onSelected: calls.add)),
    );
    expect(find.text('Thinking · Off'), findsOneWidget);
    expect(
      find.byTooltip('No extended thinking; answer directly'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('thinking-segmented')), findsNothing);

    await tester.tap(find.byKey(const Key('thinking-dropdown')));
    await tester.pumpAndSettle();
    for (final label in ['Off', 'Low', 'Medium', 'High', 'Max']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('Deep thinking'), findsOneWidget);

    await tester.tap(find.text('Off'));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);

    await tester.tap(find.byKey(const Key('thinking-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('High'));
    await tester.pumpAndSettle();
    expect(calls, [ThinkingOption.high]);
  });

  testWidgets('键盘左右键循环切换挡位', (tester) async {
    final calls = <ThinkingOption>[];
    await tester.pumpWidget(
      _wrap(ThinkingSelector(value: ThinkingOption.off, onSelected: calls.add)),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(calls, [ThinkingOption.low]);

    await tester.pumpWidget(
      _wrap(ThinkingSelector(value: ThinkingOption.off, onSelected: calls.add)),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(calls, [ThinkingOption.low, ThinkingOption.max]);
  });

  testWidgets('语义：分组标签与选中项 isSelected', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _wrap(ThinkingSelector(value: ThinkingOption.medium, onSelected: _noop)),
    );
    expect(find.bySemanticsLabel('Thinking'), findsOneWidget);
    final pill = tester.getSemantics(
      find.byKey(const Key('thinking-dropdown')),
    );
    expect(pill.label, 'Thinking · Medium');
    await tester.tap(find.byKey(const Key('thinking-dropdown')));
    await tester.pumpAndSettle();
    final selected = tester.getSemantics(find.text('Medium'));
    expect(selected, isSemantics(isSelected: true));
    final other = tester.getSemantics(find.text('Low'));
    expect(other, isSemantics(isSelected: false));
    handle.dispose();
  });

  testWidgets('默认无描边无底，hover 使用 rowHover 与按钮圆角', (tester) async {
    await tester.pumpWidget(
      _wrap(ThinkingSelector(value: ThinkingOption.medium, onSelected: _noop)),
    );
    final pill = find.byKey(const Key('thinking-dropdown'));
    final material = tester.widget<Material>(
      find.descendant(of: pill, matching: find.byType(Material)).first,
    );
    expect(material.type, MaterialType.transparency);
    expect(material.shape, isNull);
    final ink = tester.widget<InkWell>(
      find.descendant(of: pill, matching: find.byType(InkWell)).first,
    );
    expect(ink.hoverColor, AppTokens.light.rowHover);
    expect(ink.borderRadius, BorderRadius.circular(AppTokens.light.radiusMd));
    final bordered = tester
        .widgetList<DecoratedBox>(
          find.descendant(of: pill, matching: find.byType(DecoratedBox)),
        )
        .where((box) {
          final decoration = box.decoration;
          return decoration is BoxDecoration && decoration.border != null;
        });
    expect(bordered, isEmpty, reason: '思考按钮不应有描边');
  });

  testWidgets('禁用态不打开菜单不触发回调，加载态显示进度并拦截点击', (tester) async {
    final calls = <ThinkingOption>[];
    await tester.pumpWidget(
      _wrap(
        ThinkingSelector(
          value: ThinkingOption.off,
          onSelected: calls.add,
          disabled: true,
        ),
      ),
    );
    await tester.tap(
      find.byKey(const Key('thinking-dropdown')),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(find.text('High'), findsNothing);
    expect(calls, isEmpty);

    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _wrap(
        ThinkingSelector(
          value: ThinkingOption.off,
          onSelected: calls.add,
          loading: true,
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.bySemanticsLabel('Loading…'), findsOneWidget);
    await tester.tap(
      find.byKey(const Key('thinking-dropdown')),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(calls, isEmpty);
    handle.dispose();
  });

  testWidgets('暗色主题 + 2.0 文本缩放 + 关闭动画下渲染不溢出', (tester) async {
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 240,
          child: ThinkingSelector(
            value: ThinkingOption.high,
            onSelected: _noop,
          ),
        ),
        brightness: Brightness.dark,
        textScaler: const TextScaler.linear(2.0),
        disableAnimations: true,
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('thinking-dropdown')), findsOneWidget);
  });
}

void _noop(ThinkingOption option) {}
