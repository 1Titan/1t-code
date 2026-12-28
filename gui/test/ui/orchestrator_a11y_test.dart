import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/orchestrator/orchestrator_panel.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

const Map<String, String> _messages = {
  'gui.shared.close': '关闭',
  'gui.shared.retry': '重试',
  'gui.shared.loading': '正在加载…',
  'gui.shared.copied': '已复制',
  'gui.shared.error.unknown': '发生未知错误，请重试',
  'gui.orch.panel.title': 'Orchestrator',
  'gui.orch.badge.count': '{count} 个子代理',
  'gui.orch.main.title': '主会话',
  'gui.orch.main.wish_label': '愿望',
  'gui.orch.main.permission_label': '权限',
  'gui.orch.main.agent_count': '{count} 个子代理',
  'gui.orch.wish.placeholder': '等待输入愿望…',
  'gui.orch.empty.title': '尚未开启多智能体模式',
  'gui.orch.empty.body': '主代理会把愿望拆解为并行子任务，并在这里显示每个子代理的进度',
  'gui.orch.empty.start': '启动 Orchestrator',
  'gui.orch.empty.copyCommand': '复制命令',
  'gui.orch.error.load_title': '无法加载子代理面板',
  'gui.orch.status.queued': '排队中',
  'gui.orch.status.working': '运行中',
  'gui.orch.status.done': '已完成',
  'gui.orch.status.cancelled': '已取消',
  'gui.orch.status.error_prefix': '错误：',
  'gui.orch.status.waiting_permission': '等待权限确认',
  'gui.orch.activity.reading_task': '读取任务提示词…',
  'gui.orch.card.role_label': '角色',
  'gui.orch.card.activity_label': '状态',
  'gui.orch.card.files_label': '文件',
  'gui.orch.card.more_files': '+{count}',
  'mode.auto.name': 'auto · 低风险自动通过',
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
  Size size = const Size(420, 2400),
  TextScaler textScaler = TextScaler.noScaling,
  bool disableAnimations = false,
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
          data: MediaQuery.of(context).copyWith(
            textScaler: textScaler,
            disableAnimations: disableAnimations,
          ),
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

const _agents = [
  AgentCardView(
    agentId: 'a1',
    index: 1,
    name: 'core-engine',
    role: 'implementer',
    status: AgentStatus.queued,
    activity: AgentActivity(kicker: '', detail: ''),
  ),
  AgentCardView(
    agentId: 'a2',
    index: 2,
    name: 'docs',
    role: 'writer',
    status: AgentStatus.working,
    durationMs: 2300,
    activity: AgentActivity(
      kicker: 'gui.orch.activity.reading_task',
      detail: '',
    ),
    files: ['lib/a.dart', 'lib/b.dart', 'lib/c.dart', 'lib/d.dart'],
  ),
  AgentCardView(
    agentId: 'a3',
    index: 3,
    name: 'lint',
    role: 'reviewer',
    status: AgentStatus.error,
    durationMs: 1200,
    activity: AgentActivity(kicker: '', detail: 'tool failed'),
    errorMessage: 'boom failed',
  ),
];

OrchestratorView _view({String? selected}) => OrchestratorView(
  active: true,
  wish: '重构登录模块',
  permissionMode: PermissionModeOption.auto,
  agents: _agents,
  selectedAgentId: selected,
);

void main() {
  setUpAll(_bindTestTranslator);

  testWidgets('减少动画时运行中显示静态图标而非 spinner', (tester) async {
    await _pump(
      tester,
      OrchestratorPanel(view: _view(), onSelectAgent: (_) {}),
    );
    expect(find.byType(CircularProgressIndicator), findsWidgets);

    await _pump(
      tester,
      OrchestratorPanel(view: _view(), onSelectAgent: (_) {}),
      disableAnimations: true,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('语义：行为按钮、带选中态与标签，卡片数 0', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      OrchestratorPanel(
        view: _view(selected: 'a2'),
        onSelectAgent: (_) {},
      ),
    );
    final main = tester.getSemantics(
      find.byKey(const ValueKey('orch-main-card')),
    );
    expect(
      main,
      isSemantics(isButton: true, hasTapAction: true, isSelected: false),
    );
    expect(main.label, contains('主会话'));
    final selected = tester.getSemantics(
      find.byKey(const ValueKey('orch-agent-a2')),
    );
    expect(
      selected,
      isSemantics(isButton: true, hasTapAction: true, isSelected: true),
    );
    expect(selected.label, startsWith('#2 docs 运行中 · 2.3s'));
    final other = tester.getSemantics(
      find.byKey(const ValueKey('orch-agent-a1')),
    );
    expect(other, isSemantics(isButton: true, isSelected: false));
    expect(_cardCount(tester), 0);
    expect(find.byType(SurfaceCard), findsNothing);
    handle.dispose();
  });

  testWidgets('200% 文字缩放与亮暗主题下不溢出', (tester) async {
    for (final brightness in Brightness.values) {
      await _pump(
        tester,
        OrchestratorPanel(
          view: _view(selected: 'a2'),
          onSelectAgent: (_) {},
          onExit: () {},
        ),
        brightness: brightness,
        size: const Size(320, 2400),
        textScaler: const TextScaler.linear(2.0),
        disableAnimations: true,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: brightness.name);
    }
  });

  testWidgets('空态 200% 缩放不溢出且卡片数 0', (tester) async {
    await _pump(
      tester,
      OrchestratorPanel(
        view: const OrchestratorView(permissionMode: PermissionModeOption.auto),
        onSelectAgent: (_) {},
      ),
      size: const Size(300, 1200),
      textScaler: const TextScaler.linear(2.0),
      disableAnimations: true,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_cardCount(tester), 0);
  });

  testWidgets('未激活：左对齐空态、命令 chip 与复制，无卡片大圆底', (tester) async {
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
    var started = 0;
    await _pump(
      tester,
      OrchestratorPanel(
        view: const OrchestratorView(permissionMode: PermissionModeOption.auto),
        onSelectAgent: (_) {},
        onStartWish: () => started++,
      ),
      size: const Size(360, 800),
    );
    expect(find.text('Orchestrator'), findsOneWidget);
    expect(find.text('0 个子代理'), findsOneWidget);
    expect(find.text('尚未开启多智能体模式'), findsOneWidget);
    expect(find.text('主代理会把愿望拆解为并行子任务，并在这里显示每个子代理的进度'), findsOneWidget);
    expect(find.text('/orchestrator <愿望>'), findsOneWidget);
    expect(find.text('auto · 低风险自动通过'), findsNothing);
    expect(find.text('启动 Orchestrator'), findsNothing);
    expect(find.byKey(const Key('orch-exit-btn')), findsNothing);
    expect(started, 0);
    final chipFinder = find.byKey(const Key('orch-empty-command'));
    expect(chipFinder, findsOneWidget);
    final chip = tester.widget<Container>(chipFinder);
    final decoration = chip.decoration! as BoxDecoration;
    expect(decoration.color, AppTokens.light.codeInlineBg);
    expect(decoration.borderRadius, BorderRadius.circular(6));
    expect(decoration.border, isNull);
    expect(decoration.boxShadow, isNull);
    final command = tester.widget<Text>(find.text('/orchestrator <愿望>'));
    expect(command.style?.fontFamily, AppTokens.fontMono.first);
    expect(command.style?.fontSize, 13);
    final emptyIcon = tester.widget<Icon>(find.byIcon(Icons.hub_outlined));
    expect(emptyIcon.size, AppTokens.light.iconMd);
    final title = tester.widget<Text>(find.text('尚未开启多智能体模式'));
    expect(title.style?.fontSize, 15);
    expect(title.style?.fontWeight, AppTokens.light.weightSemibold);
    expect(_cardCount(tester), 0);
    expect(find.byType(SurfaceCard), findsNothing);
    expect(find.byTooltip('复制命令'), findsOneWidget);
    await tester.tap(find.byKey(const Key('orch-empty-copy')));
    await tester.pump();
    final call = calls.firstWhere((c) => c.method == 'Clipboard.setData');
    expect(
      (call.arguments as Map<Object?, Object?>)['text'],
      '/orchestrator <愿望>',
    );
    expect(find.byTooltip('已复制'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pump(const Duration(seconds: 3));
    expect(find.byTooltip('复制命令'), findsOneWidget);
  });

  testWidgets('未提供 onStartWish 时不渲染开始按钮', (tester) async {
    await _pump(
      tester,
      OrchestratorPanel(view: const OrchestratorView(), onSelectAgent: (_) {}),
      size: const Size(360, 800),
    );
    expect(find.text('启动 Orchestrator'), findsNothing);
    expect(find.byKey(const Key('orch-empty-command')), findsOneWidget);
  });

  testWidgets('错误态显示标题、消息与重试，卡片数 0', (tester) async {
    var retried = 0;
    await _pump(
      tester,
      OrchestratorPanel(
        view: const OrchestratorView(),
        onSelectAgent: (_) {},
        error: 'gui.shared.error.unknown',
        onRetry: () => retried++,
      ),
      size: const Size(360, 800),
    );
    expect(find.text('无法加载子代理面板'), findsOneWidget);
    expect(find.text('发生未知错误，请重试'), findsOneWidget);
    expect(_cardCount(tester), 0);
    await tester.tap(find.text('重试'));
    expect(retried, 1);
  });

  testWidgets('加载态延迟后显示骨架', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      OrchestratorPanel(
        view: const OrchestratorView(active: true),
        onSelectAgent: (_) {},
        loading: true,
      ),
      size: const Size(360, 800),
    );
    expect(find.bySemanticsLabel('正在加载…'), findsNothing);
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.bySemanticsLabel('正在加载…'), findsOneWidget);
    expect(_cardCount(tester), 0);
    handle.dispose();
  });

  for (final brightness in Brightness.values) {
    testWidgets('文本对比度达标（${brightness.name}）', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        OrchestratorPanel(
          view: _view(selected: 'a2'),
          onSelectAgent: (_) {},
          onExit: () {},
        ),
        brightness: brightness,
      );
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });
  }
}
