import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/orchestrator/orchestrator_panel.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

const Map<String, String> _messages = {
  'gui.shared.retry': '重试',
  'gui.shared.error.unknown': '发生未知错误，请重试',
  'gui.stats.panel.title': '上下文与用量',
  'gui.stats.group.identity': '模型与权限',
  'gui.stats.group.session': '会话信息',
  'gui.stats.model': '模型',
  'gui.stats.provider': '提供方',
  'gui.stats.permission_mode': '权限模式',
  'gui.stats.thinking_level': '思考强度',
  'gui.stats.tokens': 'Token 用量',
  'gui.stats.tokens.input': '输入',
  'gui.stats.tokens.output': '输出',
  'gui.stats.tokens.cache_read': '缓存读',
  'gui.stats.tokens.cache_write': '缓存写',
  'gui.stats.tokens.total': '合计',
  'gui.stats.cost': '估算费用',
  'gui.stats.compactions': '已压缩 {count} 次',
  'gui.stats.session_id': '会话 ID',
  'gui.stats.session_path': '会话路径',
  'gui.stats.cwd': '工作目录',
  'gui.stats.copy': '复制',
  'gui.stats.copied': '已复制',
  'gui.stats.empty.title': '暂无用量数据',
  'gui.stats.error.title': '无法加载用量数据',
  'mode.auto.name': 'auto · 低风险自动通过',
  'thinking.level.high': '高',
  'thinking.desc.high': '深度思考：复杂调试、架构设计与多步重构',
};

void _bindTestTranslator() {
  bindTranslator((key, {Map<String, String>? vars}) {
    var text = _messages[key] ?? key;
    if (vars != null) {
      vars.forEach((k, v) => text = text.replaceAll('{$k}', v));
    }
    return text;
  });
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.light,
  Size size = const Size(340, 900),
  TextScaler textScaler = TextScaler.noScaling,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final theme = brightness == Brightness.dark
      ? AppTheme.dark()
      : AppTheme.light();
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: Scaffold(body: child),
        ),
      ),
    ),
  );
  await tester.pump();
}

int _cardCount(WidgetTester tester) {
  var count = 0;
  bool isCard(Decoration decoration) {
    if (decoration is! BoxDecoration) return false;
    if (decoration.boxShadow?.isNotEmpty ?? false) return true;
    final radius = decoration.borderRadius;
    if (radius is! BorderRadius) return false;
    final r = radius.topLeft.x;
    if (r < 8 || r >= 900) return false;
    final opaque = decoration.color != null && decoration.color!.a > 0;
    return opaque || decoration.border != null;
  }

  bool inButton(Element element) {
    var found = false;
    element.visitAncestorElements((ancestor) {
      if (ancestor.widget is AppButton || ancestor.widget is AppIconButton) {
        found = true;
        return false;
      }
      return true;
    });
    return found;
  }

  for (final element in find.byType(DecoratedBox).evaluate()) {
    if (inButton(element)) continue;
    if (isCard((element.widget as DecoratedBox).decoration)) count++;
  }
  return count;
}

const _snapshot = EngineSessionSnapshot(
  sessionId: 'sess-abc-123',
  cwd: '/work/project',
  model: 'claude-sonnet-5-5',
  provider: 'anthropic',
  mode: PermissionModeOption.auto,
  thinkingLevel: ThinkingOption.high,
  usage: TokenUsageView(
    inputTokens: 1234,
    outputTokens: 567,
    cacheReadTokens: 8900,
    cacheWriteTokens: 12,
  ),
  cost: 0.01234,
  compactionCount: 2,
);

List<String> _selectableTexts(WidgetTester tester) => [
  for (final element in find.byType(SelectableText).evaluate())
    (element.widget as SelectableText).data ?? '',
];

void main() {
  setUpAll(_bindTestTranslator);

  testWidgets('渲染模型、权限、思考强度、token、费用与压缩次数', (tester) async {
    await _pump(
      tester,
      const StatsPanel(
        snapshot: _snapshot,
        sessionPath: '/home/sess-abc-123.jsonl',
      ),
    );
    expect(find.text('claude-sonnet-5-5'), findsOneWidget);
    expect(find.text('anthropic'), findsOneWidget);
    expect(find.text('auto · 低风险自动通过'), findsOneWidget);
    expect(find.text('高'), findsOneWidget);
    expect(find.text('深度思考：复杂调试、架构设计与多步重构'), findsOneWidget);
    expect(find.text('1,234'), findsOneWidget);
    expect(find.text('567'), findsOneWidget);
    expect(find.text('8,900'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('10.7k'), findsOneWidget);
    expect(find.text('\$0.0123'), findsOneWidget);
    expect(find.text('已压缩 2 次'), findsOneWidget);
    final texts = _selectableTexts(tester);
    expect(texts, contains('sess-abc-123'));
    expect(texts, contains('/home/sess-abc-123.jsonl'));
    expect(texts, contains('/work/project'));
  });

  testWidgets('定义列表：分区标题 meta、两列键值、行间 hairline、卡片数 0', (tester) async {
    await _pump(
      tester,
      const StatsPanel(
        snapshot: _snapshot,
        sessionPath: '/home/sess-abc-123.jsonl',
      ),
      size: const Size(420, 1600),
    );
    for (final title in const ['模型与权限', 'Token 用量', '估算费用', '会话信息']) {
      expect(find.text(title), findsOneWidget, reason: title);
      final sectionTitle = tester.widget<Text>(find.text(title));
      expect(sectionTitle.style?.fontSize, 12);
      expect(sectionTitle.style?.color, AppTokens.light.textMuted);
      expect(sectionTitle.style?.fontWeight, AppTokens.light.weightMedium);
    }
    expect(find.text('上下文与用量'), findsNothing);

    final modelLabel = tester.getTopLeft(find.text('模型'));
    final modelValue = tester.getTopLeft(find.text('claude-sonnet-5-5'));
    expect(modelLabel.dx, lessThan(modelValue.dx));
    final modelValueWidget = tester.widget<Text>(
      find.text('claude-sonnet-5-5'),
    );
    expect(modelValueWidget.textAlign, TextAlign.right);

    final input = tester.getTopLeft(find.text('输入'));
    final output = tester.getTopLeft(find.text('输出'));
    expect(input.dy, lessThan(output.dy));
    expect(input.dx, output.dx);
    final read = tester.getTopLeft(find.text('缓存读'));
    final write = tester.getTopLeft(find.text('缓存写'));
    expect(read.dy, lessThan(write.dy));
    expect(read.dx, input.dx);
    expect(find.text('合计'), findsOneWidget);

    final metric = tester.widget<Text>(find.text('1,234'));
    expect(metric.style?.fontFamily, AppTokens.fontMono.first);
    expect(
      metric.style?.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
    final metricWidget = tester.widget<Text>(find.text('1,234'));
    expect(metricWidget.textAlign, TextAlign.right);
    final total = tester.widget<Text>(find.text('10.7k'));
    expect(total.style?.fontSize, 14);
    expect(total.style?.fontWeight, AppTokens.light.weightSemibold);
    final totalLabel = tester.widget<Text>(find.text('合计'));
    expect(totalLabel.style?.fontWeight, AppTokens.light.weightSemibold);
    expect(totalLabel.style?.color, AppTokens.light.text);
    final cost = tester.widget<Text>(find.text('\$0.0123'));
    expect(cost.style?.fontFamily, AppTokens.fontMono.first);
    expect(cost.style?.fontSize, 20);
    expect(cost.style?.fontWeight, AppTokens.light.weightSemibold);
    expect(
      cost.style?.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
    expect(find.byKey(const Key('stats-copy-session_id')), findsOneWidget);
    expect(find.byKey(const Key('stats-copy-cwd')), findsOneWidget);
    expect(find.byKey(const Key('stats-copy-session_path')), findsOneWidget);
    final values = tester.widgetList<SelectableText>(
      find.byType(SelectableText),
    );
    expect(
      values.every(
        (item) => item.style?.fontFamily == AppTokens.fontMono.first,
      ),
      isTrue,
    );
    final dividers = tester.widgetList<Divider>(find.byType(Divider));
    expect(dividers, isNotEmpty);
    expect(
      dividers.every((d) => d.color == AppTokens.light.borderSubtle),
      isTrue,
    );
    expect(_cardCount(tester), 0);
    expect(find.byType(SurfaceCard), findsNothing);
  });

  testWidgets('高费用保留两位小数，空字段显示占位，无卡片', (tester) async {
    await _pump(
      tester,
      const StatsPanel(
        snapshot: EngineSessionSnapshot(
          cost: 2.5,
          model: '',
          provider: '',
          sessionId: '',
          cwd: '',
        ),
      ),
    );
    expect(find.text('\$2.50'), findsOneWidget);
    expect(find.text('—'), findsNWidgets(4));
    expect(find.text('会话路径'), findsNothing);
    expect(_cardCount(tester), 0);
  });

  testWidgets('空态显示暂无用量数据，无卡片', (tester) async {
    await _pump(tester, const StatsPanel());
    expect(find.text('暂无用量数据'), findsOneWidget);
    expect(find.byType(SelectableText), findsNothing);
    expect(find.text('模型与权限'), findsNothing);
    expect(_cardCount(tester), 0);
  });

  testWidgets('错误态显示标题、消息与重试，无卡片', (tester) async {
    var retried = 0;
    await _pump(
      tester,
      StatsPanel(
        snapshot: _snapshot,
        error: 'gui.shared.error.unknown',
        onRetry: () => retried++,
      ),
    );
    expect(find.text('无法加载用量数据'), findsOneWidget);
    expect(find.text('发生未知错误，请重试'), findsOneWidget);
    expect(_cardCount(tester), 0);
    await tester.tap(find.text('重试'));
    expect(retried, 1);
  });

  testWidgets('复制按钮写入剪贴板并显示已复制状态', (tester) async {
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      const StatsPanel(
        snapshot: _snapshot,
        sessionPath: '/home/sess-abc-123.jsonl',
      ),
    );
    expect(find.byTooltip('复制'), findsNWidgets(3));
    await tester.tap(find.byTooltip('复制').first);
    await tester.pump();
    final clipboardCall = calls.firstWhere(
      (call) => call.method == 'Clipboard.setData',
    );
    expect(
      (clipboardCall.arguments as Map<Object?, Object?>)['text'],
      'sess-abc-123',
    );
    expect(find.byTooltip('已复制'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1600));
    expect(find.byTooltip('复制'), findsNWidgets(3));
    handle.dispose();
  });

  testWidgets('200% 文字缩放与亮暗主题下不溢出', (tester) async {
    for (final brightness in Brightness.values) {
      await _pump(
        tester,
        const StatsPanel(
          snapshot: _snapshot,
          sessionPath: '/home/sess-abc-123.jsonl',
        ),
        brightness: brightness,
        size: const Size(300, 2000),
        textScaler: const TextScaler.linear(2.0),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: brightness.name);
    }
  });

  for (final brightness in Brightness.values) {
    testWidgets('文本对比度达标（${brightness.name}）', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        const StatsPanel(
          snapshot: _snapshot,
          sessionPath: '/home/sess-abc-123.jsonl',
        ),
        brightness: brightness,
        size: const Size(360, 1400),
      );
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });
  }
}
