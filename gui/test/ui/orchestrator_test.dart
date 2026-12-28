import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/orchestrator/orchestrator_panel.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

const Map<String, String> _messages = {
  'gui.shared.retry': '重试',
  'gui.shared.loading': '正在加载…',
  'gui.shared.copied': '已复制',
  'gui.shared.error.unknown': '发生未知错误，请重试',
  'gui.orch.panel.title': 'Orchestrator',
  'gui.orch.badge.count': '{count} 个子代理',
  'gui.orch.main.title': '主会话',
  'gui.orch.main.wish_label': '愿望',
  'gui.orch.wish.placeholder': '等待输入愿望…',
  'gui.orch.waiting_dispatch': '等待主代理拆解并派发子代理…',
  'gui.orch.empty.title': '尚未开启多智能体模式',
  'gui.orch.empty.body': '主代理会把愿望拆解为并行子任务，并在这里显示每个子代理的进度',
  'gui.orch.empty.start': '启动 Orchestrator',
  'gui.orch.empty.copyCommand': '复制命令',
  'gui.orch.status.queued': '排队中',
  'gui.orch.status.working': '运行中',
  'gui.orch.status.done': '已完成',
  'gui.orch.status.cancelled': '已取消',
  'gui.orch.status.error_prefix': '错误：',
  'gui.orch.status.waiting_permission': '等待权限确认',
  'gui.orch.activity.reading_task': '读取任务提示词…',
  'gui.orch.activity.tool_done': '已完成，继续推理中…',
  'gui.orch.card.more_files': '+{count}',
  'gui.orch.batch.summary': '{done} 已完成 · {failed} 失败 · {cancelled} 已取消',
  'gui.orch.error.load_title': '无法加载子代理面板',
  'gui.orch.exit': '退出多智能体模式',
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
  Size size = const Size(360, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.noScaling,
            disableAnimations: false,
          ),
          child: Scaffold(body: child),
        ),
      ),
    ),
  );
  await tester.pump();
}

int _cardCount(WidgetTester tester) {
  bool isCard(Decoration d) =>
      d is BoxDecoration &&
      ((d.boxShadow?.isNotEmpty ?? false) ||
          (d.borderRadius is BorderRadius &&
              (d.borderRadius! as BorderRadius).topLeft.x >= 8 &&
              (d.borderRadius! as BorderRadius).topLeft.x < 900 &&
              ((d.color?.a ?? 0) > 0 || d.border != null)));
  var count = 0;
  for (final element in find.byType(DecoratedBox).evaluate()) {
    var inButton = false;
    element.visitAncestorElements((ancestor) {
      if (ancestor.widget is AppButton || ancestor.widget is AppIconButton) {
        inButton = true;
        return false;
      }
      return true;
    });
    if (inButton) continue;
    if (isCard((element.widget as DecoratedBox).decoration)) count++;
  }
  return count;
}

const _activityNone = AgentActivity(kicker: '', detail: '');

AgentCardView _agent(
  String id,
  int index,
  String name,
  String role,
  AgentStatus status, {
  int? ms,
  AgentActivity activity = _activityNone,
  List<String> files = const [],
  String? error,
}) => AgentCardView(
  agentId: id,
  index: index,
  name: name,
  role: role,
  status: status,
  durationMs: ms,
  activity: activity,
  files: files,
  errorMessage: error,
);

List<AgentCardView> _allStatusAgents() => [
  _agent('a1', 1, 'core-engine', 'implementer', AgentStatus.queued),
  _agent(
    'a2',
    2,
    'docs',
    'writer',
    AgentStatus.working,
    ms: 2300,
    activity: const AgentActivity(
      kicker: 'gui.orch.activity.reading_task',
      detail: '',
    ),
    files: const ['lib/a.dart', 'lib/b.dart', 'lib/c.dart', 'lib/d.dart'],
  ),
  _agent(
    'a3',
    3,
    'release',
    'reviewer',
    AgentStatus.waitingPermission,
    ms: 5000,
    activity: const AgentActivity(
      kicker: 'gui.orch.status.waiting_permission',
      detail: 'Bash → rm -rf',
    ),
    files: const ['CHANGELOG.md'],
  ),
  _agent(
    'a4',
    4,
    'tests',
    'tester',
    AgentStatus.done,
    ms: 65000,
    activity: const AgentActivity(
      kicker: 'gui.orch.activity.tool_done',
      detail: '',
    ),
  ),
  _agent(
    'a5',
    5,
    'lint',
    'reviewer',
    AgentStatus.error,
    ms: 1200,
    activity: const AgentActivity(kicker: '', detail: 'tool failed'),
    error: 'boom failed',
  ),
  _agent(
    'a6',
    6,
    'legacy',
    'writer',
    AgentStatus.cancelled,
    ms: 800,
    activity: const AgentActivity(
      kicker: 'gui.orch.status.cancelled',
      detail: '',
    ),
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

  testWidgets('行式结构：选中 rowSelected + 2px 竖条、行高≥56、卡片数 0', (tester) async {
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
              matching: find.byKey(const Key('orch-row-bg')),
            )
            .first,
      );
      return box.decoration as BoxDecoration;
    }

    final selected = decorationOf('orch-agent-a2');
    expect(selected.color, AppTokens.light.rowSelected);
    expect(selected.borderRadius, BorderRadius.circular(6));
    expect(selected.border, isNull);
    expect(selected.boxShadow, isNull);
    final plain = decorationOf('orch-agent-a1');
    expect(plain.color, AppTokens.light.transparent);
    expect(plain.border, isNull);
    final indicator = find.descendant(
      of: find.byKey(const ValueKey('orch-agent-a2')),
      matching: find.byKey(const Key('orch-row-indicator')),
    );
    expect(tester.widget<SizedBox>(indicator).width, 2);
    final bar = find.descendant(
      of: find.byKey(const ValueKey('orch-agent-a2')),
      matching: find.byType(ColoredBox),
    );
    expect(tester.widget<ColoredBox>(bar).color, AppTokens.light.primary);
    for (final key in const ['orch-agent-a1', 'orch-main-card']) {
      expect(
        find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byKey(const Key('orch-row-indicator')),
        ),
        findsNothing,
      );
    }
    final ink = tester.widget<InkWell>(
      find
          .descendant(
            of: find.byKey(const ValueKey('orch-agent-a1')),
            matching: find.byType(InkWell),
          )
          .first,
    );
    expect(ink.hoverColor, AppTokens.light.rowHover);
    expect(ink.borderRadius, BorderRadius.circular(6));
    expect(
      tester.getSize(find.byKey(const ValueKey('orch-agent-a2'))).height,
      greaterThanOrEqualTo(56),
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('orch-main-card'))).height,
      greaterThanOrEqualTo(56),
    );
    expect(_cardCount(tester), 0);
    Color colorOf(String label) =>
        tester.widget<Text>(find.text(label)).style!.color!;
    expect(colorOf('运行中'), AppTokens.light.infoText);
    expect(colorOf('已完成'), AppTokens.light.successText);
    expect(colorOf('错误'), AppTokens.light.dangerText);
    expect(colorOf('等待权限确认'), AppTokens.light.warningText);
    expect(colorOf('排队中'), AppTokens.light.badgeNeutralText);
    expect(colorOf('已取消'), AppTokens.light.badgeNeutralText);
  });

  testWidgets('激活态渲染主会话行与六种状态子代理行详情', (tester) async {
    await _pump(
      tester,
      OrchestratorPanel(view: _activeView(), onSelectAgent: (_) {}),
      size: const Size(420, 2400),
    );
    expect(find.text('6 个子代理'), findsOneWidget);
    expect(find.text('主会话'), findsOneWidget);
    expect(find.text('重构登录模块'), findsOneWidget);
    expect(find.text('auto · 低风险自动通过'), findsOneWidget);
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
    for (final status in const ['排队中', '运行中', '等待权限确认', '已完成', '错误', '已取消']) {
      expect(find.text(status), findsOneWidget, reason: status);
    }
    for (final duration in const ['2.3s', '5.0s', '1m 05s', '1.2s', '0.8s']) {
      expect(find.text(duration), findsOneWidget, reason: duration);
    }
    expect(find.text('读取任务提示词…'), findsOneWidget);
    expect(find.textContaining('Bash → rm -rf'), findsOneWidget);
    expect(find.textContaining('已完成，继续推理中…'), findsOneWidget);
    expect(find.text('错误：boom failed'), findsOneWidget);
    expect(find.text('implementer'), findsOneWidget);
    expect(find.text('writer'), findsNWidgets(2));
    expect(find.text('lib/a.dart'), findsOneWidget);
    expect(find.text('lib/d.dart'), findsNothing);
    expect(find.text('+1'), findsOneWidget);
    expect(find.text('角色'), findsNothing);
    expect(find.text('文件'), findsNothing);
    expect(_cardCount(tester), 0);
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
    expect(_cardCount(tester), 0);
  });

  testWidgets('点击行回调选中 id，主会话回调 null', (tester) async {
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
    expect(find.byTooltip('退出多智能体模式'), findsOneWidget);
    await tester.tap(exitButton);
    expect(exited, 1);
    await _pump(
      tester,
      OrchestratorPanel(view: _activeView(), onSelectAgent: (_) {}),
    );
    expect(find.byKey(const Key('orch-exit-btn')), findsNothing);
  });

  testWidgets('部分失败显示扁平批次汇总行', (tester) async {
    final agents = [
      _agent('a1', 1, 'ok', 'implementer', AgentStatus.done),
      _agent('a2', 2, 'bad', 'implementer', AgentStatus.error, error: 'failed'),
      _agent('a3', 3, 'gone', 'implementer', AgentStatus.cancelled),
    ];
    await _pump(
      tester,
      OrchestratorPanel(
        view: OrchestratorView(
          active: true,
          agents: agents,
          permissionMode: PermissionModeOption.auto,
        ),
        onSelectAgent: (_) {},
      ),
      size: const Size(420, 1400),
    );
    expect(find.text('1 已完成 · 1 失败 · 1 已取消'), findsOneWidget);
    expect(_cardCount(tester), 0);
    await _pump(
      tester,
      OrchestratorPanel(
        view: OrchestratorView(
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
