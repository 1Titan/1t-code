import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/composer/slash_palette.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

const Map<String, String> _messages = {
  'gui.slash.empty': 'No matching commands. Press Esc to close.',
  'gui.slash.source.builtin': 'Built-in',
  'gui.slash.source.custom': 'Custom',
  'gui.slash.source.skill': 'Skill',
  'gui.cmd.help': 'Show help and shortcuts',
  'gui.cmd.clear': 'Clear the transcript on screen',
  'gui.cmd.new': 'Start a new session',
  'gui.cmd.mode': 'Switch permission mode',
  'gui.cmd.model': 'Switch model',
  'gui.cmd.thinking': 'Adjust thinking level',
  'gui.cmd.resume': 'Resume a past session',
  'gui.cmd.compact': 'Compact context',
  'gui.cmd.stats': 'Show session stats',
  'gui.cmd.context': 'Show context usage',
  'gui.cmd.cost': 'Show usage and cost',
  'gui.cmd.todos': 'Show the to-do list',
  'gui.cmd.skills': 'List available skills',
  'gui.cmd.agents': 'List subagent definitions',
  'gui.cmd.mcp': 'Show MCP server status',
  'gui.cmd.doctor': 'Environment and capability self-check',
  'gui.cmd.permissions': 'View permission rules',
  'gui.cmd.orchestrator': 'Multi-agent wish mode: /orchestrator <wish>',
  'gui.cmd.exit': 'Quit the app',
};

void _bindMessages() {
  bindTranslator((key, {vars}) => _messages[key] ?? key);
}

Widget _wrap(
  Widget child, {
  Brightness brightness = Brightness.light,
  TextScaler textScaler = TextScaler.noScaling,
  bool disableAnimations = false,
  bool highContrast = false,
}) {
  return MaterialApp(
    theme: brightness == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: textScaler,
          disableAnimations: disableAnimations,
          highContrast: highContrast,
          size: const Size(800, 700),
        ),
        child: Scaffold(body: Center(child: child)),
      ),
    ),
  );
}

List<SlashPaletteItem> _mixedItems() => [
  ...buildBuiltinSlashItems('/mo'),
  const SlashPaletteItem(
    id: 'deploy',
    description: 'Deploy the app',
    source: SlashPaletteSource.custom,
    usage: '<env>',
  ),
  const SlashPaletteItem(
    id: 'review',
    description: 'Review skill',
    source: SlashPaletteSource.skill,
    needsArg: true,
  ),
];

List<SlashPaletteItem> _manyItems() => [
  for (var i = 0; i < 12; i++)
    SlashPaletteItem(
      id: 'extra-$i',
      description: 'Description number $i',
      source: SlashPaletteSource.custom,
    ),
];

void main() {
  setUp(_bindMessages);

  testWidgets('buildBuiltinSlashItems 过滤内置命令并忽略缺失的 usage key', (tester) async {
    final items = buildBuiltinSlashItems('/mo');
    expect(items.map((item) => item.id), ['mode', 'model']);
    expect(
      items.every((item) => item.source == SlashPaletteSource.builtin),
      isTrue,
    );
    expect(items.every((item) => item.usage == null), isTrue);
    expect(items.first.description, 'Switch permission mode');
    expect(items.last.input, '/model');
    final all = buildBuiltinSlashItems('/');
    expect(all.length, 19);
    expect(all.map((item) => item.id), contains('permissions'));
  });

  testWidgets('渲染内置与自定义/技能来源徽标，选中项主色底与左竖条', (tester) async {
    final handle = tester.ensureSemantics();
    final items = _mixedItems();
    SlashPaletteItem? selected;
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 420,
          child: SlashPalette(
            items: items,
            highlightedIndex: 1,
            onSelected: (item) => selected = item,
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Custom'), findsOneWidget);
    expect(find.text('Skill'), findsOneWidget);
    expect(find.text('Built-in'), findsNothing, reason: '内置命令不显示来源标签');
    expect(find.byIcon(Icons.terminal), findsNWidgets(items.length));
    final icons = tester.widgetList<Icon>(find.byIcon(Icons.terminal));
    expect(
      icons.where((icon) => icon.color == AppTokens.light.primary).length,
      1,
    );

    final selectedBox = tester.widget<AnimatedContainer>(
      find.byKey(const ValueKey('slash-tile-model')),
    );
    final decoration = selectedBox.decoration! as BoxDecoration;
    expect(decoration.color, AppTokens.light.rowSelected);
    expect(decoration.border, isNull);
    final selectedBar = tester.widget<AnimatedContainer>(
      find.byKey(const ValueKey('slash-tile-bar-model')),
    );
    expect(selectedBar.constraints?.maxWidth, 2);
    final plainBar = tester.widget<AnimatedContainer>(
      find.byKey(const ValueKey('slash-tile-bar-mode')),
    );
    expect(plainBar.constraints?.maxWidth, 0);
    expect(
      tester.getSize(find.byKey(const ValueKey('slash-tile-model'))).height,
      40,
    );

    final selectedSemantics = tester.getSemantics(
      find.byKey(const ValueKey('slash-tile-model')),
    );
    expect(
      selectedSemantics,
      matchesSemantics(
        label: '/model Switch model',
        isButton: true,
        isSelected: true,
        hasSelectedState: true,
        hasTapAction: true,
      ),
    );
    final customSemantics = tester.getSemantics(
      find.byKey(const ValueKey('slash-tile-deploy')),
    );
    expect(customSemantics.label, contains('Deploy the app'));
    expect(customSemantics.label, contains('Custom'));
    expect(customSemantics.label, contains('<env>'));

    await tester.tap(find.byKey(const ValueKey('slash-tile-deploy')));
    expect(selected?.id, 'deploy');
    handle.dispose();
  });

  testWidgets('空结果展示占位文案', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _wrap(
        const SizedBox(
          width: 420,
          child: SlashPalette(
            items: [],
            highlightedIndex: 0,
            onSelected: _noop,
          ),
        ),
      ),
    );
    expect(
      find.text('No matching commands. Press Esc to close.'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.search_off), findsOneWidget);
    handle.dispose();
  });

  testWidgets('浮层外观：surfaceRaised + shadowLg + 圆角 14，普通主题无描边', (tester) async {
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 420,
          child: SlashPalette(
            items: _mixedItems(),
            highlightedIndex: 0,
            onSelected: _noop,
          ),
        ),
      ),
    );
    final palette = tester.widget<Container>(
      find.byKey(const Key('slash-palette')),
    );
    final decoration = palette.decoration! as BoxDecoration;
    expect(decoration.color, AppTokens.light.surfaceRaised);
    expect(
      decoration.borderRadius,
      BorderRadius.circular(AppTokens.light.radiusLg),
    );
    expect(decoration.border, isNull);
    expect(decoration.boxShadow, isNotNull);
    expect(decoration.boxShadow!.single, AppTokens.light.shadowLg);
  });

  testWidgets('高对比主题：零阴影 + borderOverlay 边框', (tester) async {
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 420,
          child: SlashPalette(
            items: _mixedItems(),
            highlightedIndex: 0,
            onSelected: _noop,
          ),
        ),
        highContrast: true,
      ),
    );
    final palette = tester.widget<Container>(
      find.byKey(const Key('slash-palette')),
    );
    final decoration = palette.decoration! as BoxDecoration;
    expect(decoration.boxShadow, isNull);
    expect(decoration.border, isNotNull);
  });

  testWidgets('列表项可被 Tab 聚焦并用 Enter 激活', (tester) async {
    final items = _mixedItems();
    SlashPaletteItem? selected;
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 420,
          child: SlashPalette(
            items: items,
            highlightedIndex: 0,
            onSelected: (item) => selected = item,
          ),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final focusedContext = FocusManager.instance.primaryFocus?.context;
    expect(focusedContext, isNotNull);
    expect(
      focusedContext!.findAncestorWidgetOfExactType<SlashPalette>(),
      isNotNull,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(selected, isNotNull);
  });

  testWidgets('超过 8 项时高度受限、显示滚动条并可滚动到末项且不溢出', (tester) async {
    final items = _manyItems();
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 420,
          child: SlashPalette(
            items: items,
            highlightedIndex: 0,
            onSelected: _noop,
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final paletteSize = tester.getSize(find.byKey(const Key('slash-palette')));
    expect(paletteSize.height, lessThanOrEqualTo(328));
    expect(find.byType(Scrollbar), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey('slash-tile-extra-11')).hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('少于等于 8 项时不显示滚动条', (tester) async {
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 420,
          child: SlashPalette(
            items: _mixedItems(),
            highlightedIndex: 0,
            onSelected: _noop,
          ),
        ),
      ),
    );
    expect(find.byType(Scrollbar), findsNothing);
  });

  testWidgets('暗色主题 + 2.0 文本缩放 + 关闭动画下渲染不溢出', (tester) async {
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 420,
          child: SlashPalette(
            items: _mixedItems(),
            highlightedIndex: 2,
            onSelected: _noop,
          ),
        ),
        brightness: Brightness.dark,
        textScaler: const TextScaler.linear(2.0),
        disableAnimations: true,
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('/mode'), findsOneWidget);
  });

  testWidgets('亮/暗主题面板文本与标签对比度达标', (tester) async {
    for (final tokens in [AppTokens.light, AppTokens.dark]) {
      expect(
        _contrast(tokens.textMuted, tokens.surfaceRaised),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(tokens.text, tokens.rowSelected),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(tokens.badgeNeutralText, tokens.badgeNeutralBg),
        greaterThanOrEqualTo(4.5),
      );
    }
  });
}

double _luminance(Color color) {
  final argb = color.toARGB32();
  double channel(int value) {
    final s = value / 255.0;
    return s <= 0.04045
        ? s / 12.92
        : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  }

  final r = channel((argb >> 16) & 0xFF);
  final g = channel((argb >> 8) & 0xFF);
  final b = channel(argb & 0xFF);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

double _contrast(Color foreground, Color background) {
  final a = _luminance(foreground);
  final b = _luminance(background);
  final hi = math.max(a, b);
  final lo = math.min(a, b);
  return (hi + 0.05) / (lo + 0.05);
}

void _noop(SlashPaletteItem item) {}
