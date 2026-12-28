import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/orchestrator/orchestrator_panel.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

const Map<String, String> _messages = {
  'gui.shared.close': '关闭',
  'gui.orch.panel.title': 'Orchestrator',
  'gui.orch.badge.count': '{count} 子代理',
  'gui.orch.main.title': '主会话',
  'gui.orch.main.wish_label': '愿望',
  'gui.orch.main.permission_label': '权限',
  'gui.orch.main.agent_count': '{count} 子代理',
  'gui.orch.status.queued': '排队等待派发',
  'gui.orch.status.working': '运行中',
  'gui.orch.status.done': '已完成，等待主代理验收',
  'gui.orch.status.error_prefix': '出错：',
  'gui.orch.activity.reading_task': '读取任务提示词…',
  'gui.orch.card.role_label': '角色',
  'gui.orch.card.activity_label': '状态',
  'gui.orch.card.files_label': '文件',
  'gui.orch.card.more_files': '+{count}',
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

  testWidgets('语义：卡片为按钮、带选中态与标签', (tester) async {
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
