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
  'gui.shared.close': '关闭',
  'gui.shared.loading': '正在加载…',
  'gui.shared.copied': '已复制',
  'gui.shared.current': '当前',
  'gui.shared.error.unknown': '发生未知错误，请重试',
  'gui.orch.panel.title': 'Orchestrator',
  'gui.orch.badge.count': '{count} 子代理',
  'gui.orch.main.title': '主会话',
  'gui.orch.main.wish_label': '愿望',
  'gui.orch.main.permission_label': '权限',
  'gui.orch.main.agent_count': '{count} 子代理',
  'gui.orch.wish.placeholder': '等待输入愿望…',
  'gui.orch.waiting_dispatch': '等待主代理拆解并派发子代理…',
  'gui.orch.empty.title': '尚未开启多智能体模式',
  'gui.orch.empty.body': '主代理会把愿望拆解为并行子任务，并在这里显示每个子代理的进度',
  'gui.orch.empty.start': '用 Orchestrator 开始',
  'gui.orch.empty.copyCommand': '复制命令',
  'gui.orch.empty.enter_wish_hint': '用 /orchestrator <愿望> 开始',
  'gui.orch.status.queued': '排队等待派发',
  'gui.orch.status.working': '运行中',
  'gui.orch.status.done': '已完成，等待主代理验收',
  'gui.orch.status.cancelled': '已取消',
  'gui.orch.status.error_prefix': '出错：',
  'gui.orch.status.waiting_permission': '等待权限确认：',
  'gui.orch.activity.reading_task': '读取任务提示词…',
  'gui.orch.activity.tool_done': '已完成，继续推理中…',
  'gui.orch.card.role_label': '角色',
  'gui.orch.card.activity_label': '状态',
  'gui.orch.card.files_label': '文件',
  'gui.orch.card.more_files': '+{count}',
  'gui.orch.batch.summary': '{done} 完成 · {failed} 出错 · {cancelled} 取消',
  'gui.orch.error.load_title': '无法加载子代理面板',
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
  Size size = const Size(360, 800),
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

const _activityNone = AgentActivity(kicker: '', detail: '');

List<AgentCardView> _allStatusAgents() => const [
  AgentCardView(
    agentId: 'a1',
    index: 1,
    name: 'core-engine',
    role: 'implementer',
    status: AgentStatus.queued,
    activity: _activityNone,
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
    name: 'release',
    role: 'reviewer',
    status: AgentStatus.waitingPermission,
    durationMs: 5000,
    activity: AgentActivity(
      kicker: 'gui.orch.status.waiting_permission',
      detail: 'Bash → rm -rf',
    ),
    files: ['CHANGELOG.md'],
  ),
  AgentCardView(
    agentId: 'a4',
    index: 4,
    name: 'tests',
    role: 'tester',
    status: AgentStatus.done,
    durationMs: 65000,
    activity: AgentActivity(kicker: 'gui.orch.activity.tool_done', detail: ''),
  ),
  AgentCardView(
    agentId: 'a5',
    index: 5,
    name: 'lint',
    role: 'reviewer',
    status: AgentStatus.error,
    durationMs: 1200,
    activity: AgentActivity(kicker: '', detail: 'tool failed'),
    errorMessage: 'boom failed',
  ),
  AgentCardView(
    agentId: 'a6',
    index: 6,
    name: 'legacy',
    role: 'writer',
    status: AgentStatus.cancelled,
    durationMs: 800,
    activity: AgentActivity(kicker: 'gui.orch.status.cancelled', detail: ''),
  ),
];

OrchestratorView _activeView({
  String? selected,
  List<AgentCardView>? agents,
  String wish = '重构登录模块',
}) => OrchestratorView(
  active: true,
  wish: wish,
  permissionMode: PermissionModeOption.auto,
  agents: agents ?? _allStatusAgents(),
  selectedAgentId: selected,
);

void main() {
  setUpAll(_bindTestTranslator);

  testWidgets('未激活显示空态、命令药丸与复制动作', (tester) async {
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
    );
    expect(find.text('Orchestrator'), findsOneWidget);
    expect(find.text('0 子代理'), findsOneWidget);
    expect(find.text('尚未开启多智能体模式'), findsOneWidget);
    expect(find.text('主代理会把愿望拆解为并行子任务，并在这里显示每个子代理的进度'), findsOneWidget);
    expect(find.text('/orchestrator <愿望>'), findsOneWidget);
    expect(find.text('auto'), findsOneWidget);
    expect(find.byKey(const Key('orch-empty-command')), findsOneWidget);
    expect(find.byKey(const Key('orch-exit-btn')), findsNothing);
    expect(find.text('用 Orchestrator 开始'), findsNothing);
    expect(started, 0);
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
    );
    expect(find.text('用 Orchestrator 开始'), findsNothing);
    expect(find.text('尚未开启多智能体模式'), findsOneWidget);
    expect(find.byKey(const Key('orch-empty-command')), findsOneWidget);
  });

  testWidgets('卡片 14 圆角、选中左竖条与 primarySubtle/primary，状态药丸语气', (tester) async {
    await _pump(
      tester,
      OrchestratorPanel(
        view: _activeView(selected: 'a2'),
        onSelectAgent: (_) {},
      ),
      size: const Size(420, 2400),
    );
    BoxDecoration decorationOf(String key) {
      final box = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byKey(ValueKey(key)),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      return box.decoration as BoxDecoration;
    }

    final selected = decorationOf('orch-agent-a2');
    expect(selected.color, AppTokens.light.primarySubtle);
    expect(selected.borderRadius, BorderRadius.circular(14));
    expect((selected.border! as Border).top.color, AppTokens.light.primary);
    final plain = decorationOf('orch-agent-a1');
    expect(plain.color, AppTokens.light.surfaceRaised);
    expect((plain.border! as Border).top.color, AppTokens.light.borderHairline);
    final bar = find.descendant(
      of: find.byKey(const ValueKey('orch-agent-a2')),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.constraints?.minWidth == 3 &&
            widget.constraints?.maxWidth == 3,
      ),
    );
    expect(bar, findsOneWidget);

    StatusBadge badgeWith(String label) => tester.widget<StatusBadge>(
      find.byWidgetPredicate(
        (widget) => widget is StatusBadge && widget.label == label,
      ),
    );
    expect(badgeWith('运行中 · 2.3s').tone, BadgeTone.info);
    expect(badgeWith('已完成，等待主代理验收 · 1m 05s').tone, BadgeTone.success);
    expect(badgeWith('出错： · 1.2s').tone, BadgeTone.danger);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is StatusBadge && widget.label == '排队等待派发',
      ),
      findsWidgets,
    );
  });

  testWidgets('激活态渲染主会话与六种状态子代理卡片详情', (tester) async {
    await _pump(
      tester,
      OrchestratorPanel(view: _activeView(), onSelectAgent: (_) {}),
      size: const Size(420, 2400),
    );
    expect(find.text('6 子代理'), findsNWidgets(2));
    expect(find.text('主会话'), findsOneWidget);
    expect(find.text('重构登录模块'), findsOneWidget);
    expect(find.text('auto'), findsOneWidget);
    for (final title in const [
      '#1 core-engine',
      '#2 docs',
      '#3 release',
      '#4 tests',
      '#5 lint',
      '#6 legacy',
    ]) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    expect(find.text('排队等待派发'), findsWidgets);
    expect(find.textContaining('运行中 · 2.3s'), findsOneWidget);
    expect(find.textContaining('等待权限确认： · 5.0s'), findsOneWidget);
    expect(find.textContaining('已完成，等待主代理验收 · 1m 05s'), findsOneWidget);
    expect(find.textContaining('已取消 · 0.8s'), findsOneWidget);
    expect(find.text('读取任务提示词…'), findsOneWidget);
    expect(find.textContaining('Bash → rm -rf'), findsOneWidget);
    expect(find.text('出错：boom failed'), findsOneWidget);
    expect(find.text('implementer'), findsOneWidget);
    expect(find.text('lib/a.dart'), findsOneWidget);
    expect(find.text('lib/d.dart'), findsNothing);
    expect(find.text('+1'), findsOneWidget);
    expect(find.text('角色'), findsNWidgets(6));
    expect(find.text('文件'), findsNWidgets(2));
  });

  testWidgets('激活但无子代理时显示等待派发与愿望占位', (tester) async {
    await _pump(
      tester,
      OrchestratorPanel(
        view: const OrchestratorView(
          active: true,
          permissionMode: PermissionModeOption.auto,
        ),
        onSelectAgent: (_) {},
      ),
    );
    expect(find.text('等待主代理拆解并派发子代理…'), findsOneWidget);
    expect(find.text('等待输入愿望…'), findsOneWidget);
  });

  testWidgets('点击卡片回调选中 id，主会话回调 null', (tester) async {
    final calls = <String?>[];
    await _pump(
      tester,
      OrchestratorPanel(
        view: _activeView(selected: 'a2'),
        onSelectAgent: calls.add,
        onExit: () {},
      ),
    );
    await tester.tap(find.byKey(const ValueKey('orch-main-card')));
    expect(calls, [null]);
    await tester.ensureVisible(find.byKey(const ValueKey('orch-agent-a1')));
    await tester.tap(find.byKey(const ValueKey('orch-agent-a1')));
    await tester.ensureVisible(find.byKey(const ValueKey('orch-agent-a2')));
    await tester.tap(find.byKey(const ValueKey('orch-agent-a2')));
    expect(calls, [null, 'a1', 'a2']);
  });

  testWidgets('退出按钮仅在激活且提供回调时显示并触发', (tester) async {
    var exited = 0;
    await _pump(
      tester,
      OrchestratorPanel(
        view: _activeView(),
        onSelectAgent: (_) {},
        onExit: () => exited++,
      ),
    );
    final exitButton = find.byKey(const Key('orch-exit-btn'));
    expect(exitButton, findsOneWidget);
    await tester.tap(exitButton);
    expect(exited, 1);

    await _pump(
      tester,
      OrchestratorPanel(view: _activeView(), onSelectAgent: (_) {}),
    );
    expect(find.byKey(const Key('orch-exit-btn')), findsNothing);
  });

  testWidgets('错误态显示标题、消息与重试', (tester) async {
    var retried = 0;
    await _pump(
      tester,
      OrchestratorPanel(
        view: const OrchestratorView(),
        onSelectAgent: (_) {},
        error: 'gui.shared.error.unknown',
        onRetry: () => retried++,
      ),
    );
    expect(find.text('无法加载子代理面板'), findsOneWidget);
    expect(find.text('发生未知错误，请重试'), findsOneWidget);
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
    );
    expect(find.bySemanticsLabel('正在加载…'), findsNothing);
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.bySemanticsLabel('正在加载…'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('部分失败显示批次汇总条', (tester) async {
    const agents = [
      AgentCardView(
        agentId: 'a1',
        index: 1,
        name: 'ok',
        role: 'implementer',
        status: AgentStatus.done,
        activity: _activityNone,
      ),
      AgentCardView(
        agentId: 'a2',
        index: 2,
        name: 'bad',
        role: 'implementer',
        status: AgentStatus.error,
        activity: _activityNone,
        errorMessage: 'failed',
      ),
      AgentCardView(
        agentId: 'a3',
        index: 3,
        name: 'gone',
        role: 'implementer',
        status: AgentStatus.cancelled,
        activity: _activityNone,
      ),
    ];
    await _pump(
      tester,
      OrchestratorPanel(
        view: const OrchestratorView(
          active: true,
          agents: agents,
          permissionMode: PermissionModeOption.auto,
        ),
        onSelectAgent: (_) {},
      ),
      size: const Size(420, 1400),
    );
    expect(find.text('1 完成 · 1 出错 · 1 取消'), findsOneWidget);

    await _pump(
      tester,
      OrchestratorPanel(
        view: const OrchestratorView(
          active: true,
          agents: agents,
          batchSummary: '自定义汇总',
        ),
        onSelectAgent: (_) {},
      ),
      size: const Size(420, 1400),
    );
    expect(find.text('自定义汇总'), findsOneWidget);
  });
}
