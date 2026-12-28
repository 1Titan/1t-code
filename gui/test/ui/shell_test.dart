import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/dialogs/info_dialog.dart';
import 'package:one_t_code_gui/src/ui/features/dialogs/permission_dialog.dart';
import 'package:one_t_code_gui/src/ui/features/dialogs/question_dialog.dart';
import 'package:one_t_code_gui/src/ui/features/shell/app_shell.dart';
import 'package:one_t_code_gui/src/ui/features/shell/inspector_panel.dart';
import 'package:one_t_code_gui/src/ui/features/shell/top_bar.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

import '../support/support.dart';

String _translate(String key, {Map<String, String>? vars}) {
  const overrides = {
    'gui.app.title': '1t-code',
    'gui.shell.brand': '1t-code',
    'gui.shell.newSession': '新建会话',
    'gui.shell.sessionSearch': '搜索会话',
    'gui.shell.recentSessions': '最近会话',
    'gui.shell.untitledChat': '新对话',
    'gui.shell.allSessions': '全部会话…',
    'gui.shell.todos': '待办',
    'gui.shell.stats': '用量',
    'gui.shell.settings': '设置',
    'gui.shell.stop': '停止',
    'gui.shell.inspector.title': '工作台',
    'gui.shell.inspector.toggle': '折叠或展开检查器',
    'gui.shell.inspector.tabs.orchestrator': '子代理',
    'gui.shell.inspector.tabs.todos': '待办',
    'gui.shell.inspector.tabs.stats': '用量',
    'gui.shell.theme.label': '主题',
    'gui.shell.theme.auto': '跟随系统',
    'gui.shell.theme.light': '浅色',
    'gui.shell.theme.dark': '深色',
    'gui.shell.connection.connected': '已连接',
    'gui.shell.connection.connecting': '连接中…',
    'gui.shell.connection.mcpWarning': '{count} 个 MCP 服务未连接',
    'gui.shell.stats.tokens': '{tokens} tokens',
    'gui.shell.stats.tooltip': '用量 {tokens} tokens · 费用 {cost}',
    'gui.shell.skipToMain': '跳到主内容',
    'gui.session.untitled': '新对话',
    'gui.session.empty': '暂无会话',
    'gui.palette.search': '搜索命令、会话或模型…',
    'gui.palette.group.builtin': '内置命令',
    'gui.palette.group.custom': '自定义命令',
    'gui.palette.group.sessions': '会话',
    'gui.palette.group.models': '模型',
    'gui.palette.hint.navigate': '↑↓ 选择',
    'gui.palette.hint.run': 'Enter 执行',
    'gui.palette.hint.close': 'Esc 关闭',
    'gui.slash.empty': '没有匹配的命令',
    'gui.slash.source.builtin': '内置',
    'gui.slash.source.custom': '自定义',
    'gui.confirm.newSession.title': 'Discard and start new?',
    'gui.confirm.newSession.action': 'Discard and start new',
    'gui.confirm.stopRun.title': 'Stop the current task?',
    'gui.confirm.stopRun.action': 'Stop current task',
    'gui.shared.retry': 'Retry',
    'gui.chat.thinking.active': '思考中…',
    'gui.chat.tool.status.running': '执行工具…',
    'gui.chat.streaming': '正在生成…',
    'gui.permissionMode.default': '标准（每次确认）',
    'gui.permissionMode.acceptEdits': '自动接受编辑',
    'gui.permissionMode.auto': '低风险自动通过',
    'gui.permissionMode.plan': '只读规划',
    'gui.permissionMode.bypassPermissions': '绕过权限',
    'gui.thinking.shortLabel': '思考',
    'gui.thinking.medium': '中',
    'gui.app.bootError.title': '启动失败',
  };
  var text = overrides[key] ?? key.split('.').last;
  if (vars != null) {
    for (final entry in vars.entries) {
      text = text.replaceAll('{${entry.key}}', entry.value);
    }
  }
  return text;
}

Future<AppController> _pumpShell(
  WidgetTester tester, {
  Size size = const Size(1400, 900),
  FakeEngineGateway? gateway,
  TextScaler textScaler = TextScaler.noScaling,
  bool disableAnimations = false,
  bool highContrast = false,
  Brightness brightness = Brightness.light,
  Locale locale = const Locale('zh'),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  bindTranslator(_translate);
  final gw = gateway ?? FakeEngineGateway();
  if (gw.sessions.isEmpty) {
    gw.sessions = [
      EventFixtures.sessionSummary(sessionId: 'session-1', title: '当前会话'),
      EventFixtures.sessionSummary(sessionId: 'session-2', title: '历史会话'),
    ];
  }
  final controller = AppController(gateway: gw, cwd: '/work');
  await controller.initialize();
  final theme = brightness == Brightness.dark
      ? AppTheme.dark()
      : AppTheme.light();
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      locale: locale,
      supportedLocales: const [Locale('zh'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          textScaler: textScaler,
          disableAnimations: disableAnimations,
          highContrast: highContrast,
          platformBrightness: brightness,
        ),
        child: AppShell(controller: controller),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

Future<void> _dispose(WidgetTester tester, AppController controller) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await controller.dispose();
}

Future<void> _pressCtrl(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool shift = false,
}) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(key);
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

String _focusDescription() {
  final node = FocusManager.instance.primaryFocus;
  if (node == null) return '<none>';
  final parts = <String>[];
  if (node.debugLabel != null && node.debugLabel!.isNotEmpty) {
    parts.add(node.debugLabel!);
  }
  final context = node.context;
  if (context != null) {
    context.visitAncestorElements((element) {
      final key = element.widget.key;
      if (key is ValueKey<String>) {
        parts.add(key.value);
        return false;
      }
      return true;
    });
  }
  return parts.isEmpty ? '<unknown>' : parts.join(' | ');
}

Future<String> _pressTab(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.pump();
  return _focusDescription();
}

void main() {
  testWidgets('三档宽度分别渲染底部导航、图标轨与常驻侧栏/检查器', (tester) async {
    final controller = await _pumpShell(tester);
    expect(find.byKey(const Key('sidebar-expanded')), findsOneWidget);
    expect(find.byKey(const Key('inspector-panel')), findsOneWidget);
    expect(find.byKey(const Key('sidebar-rail')), findsNothing);
    expect(find.byKey(const Key('compact-bottom-nav')), findsNothing);
    // expanded 不再显示汉堡；v3 顶栏 52、侧栏 264、检查器 min(30%, 320)。
    expect(find.byKey(const Key('sidebar-toggle')), findsNothing);
    final sidebar = tester.getSize(find.byKey(const Key('sidebar-expanded')));
    expect(sidebar.width, 264);
    final inspector = tester.getSize(find.byKey(const Key('inspector-panel')));
    expect(inspector.width, 320);
    final topBar = tester.getSize(find.byType(TopBar).first);
    expect(topBar.height, 52);

    tester.view.physicalSize = const Size(900, 800);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sidebar-rail')), findsOneWidget);
    expect(find.byKey(const Key('sidebar-expanded')), findsNothing);
    expect(find.byKey(const Key('compact-bottom-nav')), findsNothing);
    expect(find.byKey(const Key('sidebar-toggle')), findsOneWidget);

    tester.view.physicalSize = const Size(480, 800);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('compact-bottom-nav')), findsOneWidget);
    expect(find.byKey(const Key('sidebar-expanded')), findsNothing);
    expect(find.byKey(const Key('sidebar-rail')), findsNothing);
    expect(find.byKey(const Key('inspector-panel')), findsNothing);
    expect(find.byKey(const Key('sidebar-toggle')), findsOneWidget);
    await _dispose(tester, controller);
  });

  testWidgets('侧栏品牌、搜索、最近会话、用量单位与主题三态', (tester) async {
    final gateway = FakeEngineGateway();
    final controller = await _pumpShell(tester, gateway: gateway);
    expect(find.byKey(const Key('sidebar-brand')), findsOneWidget);
    expect(find.byKey(const Key('sidebar-version')), findsOneWidget);
    expect(find.text('v0.3.0'), findsOneWidget);
    expect(find.byKey(const Key('new-session-btn')), findsOneWidget);
    expect(find.byKey(const Key('sidebar-session-search')), findsOneWidget);
    expect(find.text('最近会话'), findsOneWidget);
    expect(find.byKey(const Key('all-sessions-btn')), findsOneWidget);
    // v3：选中会话行左侧 2px 主色竖条 + 勾选图标（不只靠颜色）。
    final selectedBar = find.descendant(
      of: find.byKey(const Key('session-item-session-1')),
      matching: find.byKey(const Key('session-selected-bar')),
    );
    expect(selectedBar, findsOneWidget);
    expect(tester.getSize(selectedBar).width, 2);
    expect(
      find.descendant(
        of: find.byKey(const Key('session-item-session-1')),
        matching: find.byIcon(Icons.check),
      ),
      findsOneWidget,
    );
    // 未选中行没有竖条；旧版勾选圆图标已移除。
    expect(
      find.descendant(
        of: find.byKey(const Key('session-item-session-2')),
        matching: find.byKey(const Key('session-selected-bar')),
      ),
      findsNothing,
    );
    expect(find.byIcon(Icons.check_circle_outline), findsNothing);
    // 搜索行为 32 高细线输入，无卡片底。
    expect(
      tester.getSize(find.byKey(const Key('sidebar-session-search'))).height,
      lessThanOrEqualTo(36),
    );

    // 用量：无用量不显示；产生用量后显示带单位 tokens，tooltip 含费用。
    expect(find.textContaining('tokens'), findsNothing);
    gateway.lastBinding!.emit(
      EventFixtures.turnCompleted(
        inputTokens: 20,
        outputTokens: 40,
        cost: 0,
        seq: 1,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('60 tokens'), findsOneWidget);
    expect(find.textContaining('\$0.0000'), findsNothing);
    final statsTooltip = tester.widget<Tooltip>(
      find
          .ancestor(of: find.text('60 tokens'), matching: find.byType(Tooltip))
          .first,
    );
    expect(statsTooltip.message, contains('60 tokens'));
    expect(statsTooltip.message, contains('\$0.0000'));

    // 搜索框过滤会话。
    await tester.enterText(
      find.byKey(const Key('sidebar-session-search')),
      '历史',
    );
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('session-item-session-2')), findsOneWidget);
    expect(find.byKey(const Key('session-item-session-1')), findsNothing);

    // 主题三态控件直接设置模式。
    await tester.tap(find.byKey(const Key('theme-option-dark')));
    await tester.pumpAndSettle();
    expect(controller.themeMode, AppThemeMode.dark);
    await tester.tap(find.byKey(const Key('theme-option-light')));
    await tester.pumpAndSettle();
    expect(controller.themeMode, AppThemeMode.light);
    expect(find.byKey(const Key('connection-status')), findsOneWidget);
    await _dispose(tester, controller);
  });

  testWidgets('顶栏：标题回退新对话、副标题、无重复品牌与汉堡，药丸可点', (tester) async {
    final gateway = FakeEngineGateway();
    gateway.sessions = [
      EventFixtures.sessionSummary(sessionId: 'session-1', title: ''),
      EventFixtures.sessionSummary(sessionId: 'session-2', title: '历史会话'),
    ];
    final controller = await _pumpShell(tester, gateway: gateway);
    expect(find.byKey(const Key('top-bar-title')), findsOneWidget);
    // 标题回退「新对话」，不再回退「1t-code」。
    expect(
      tester.widget<Text>(find.byKey(const Key('top-bar-title'))).data,
      '新对话',
    );
    final subtitle = tester.widget<Text>(
      find.byKey(const Key('top-bar-subtitle')),
    );
    expect(subtitle.data, contains('work'));
    // 侧栏品牌出现一次，顶栏不重复。
    expect(find.text('1t-code'), findsOneWidget);
    expect(find.byKey(const Key('top-bar-title')), findsOneWidget);
    // v3：顶栏为扁平按钮（高 32、无底无描边容器），权限模式显示本地化短标签。
    expect(tester.getSize(find.byKey(const Key('badge-model'))).height, 32);
    expect(
      find.descendant(
        of: find.byKey(const Key('badge-model')),
        matching: find.byType(DecoratedBox),
      ),
      findsNothing,
    );
    expect(find.text('标准'), findsOneWidget);
    expect(find.text('default'), findsNothing);
    expect(find.text('思考：中'), findsOneWidget);

    final binding = gateway.lastBinding!;
    binding.modelsResult.add(const ModelOption(id: 'm-1', label: 'Model 1'));

    await tester.tap(find.byKey(const Key('badge-mode')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('mode-option-plan')), findsOneWidget);
    await tester.tap(find.byKey(const Key('mode-option-plan')));
    await tester.pumpAndSettle();
    expect(binding.modes, [PermissionModeOption.plan]);

    await tester.tap(find.byKey(const Key('badge-thinking')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('thinking-option-high')));
    await tester.pumpAndSettle();
    expect(binding.thinkingSelections, [ThinkingOption.high]);

    await tester.tap(find.byKey(const Key('badge-model')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('model-option-m-1')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('model-option-m-1')));
    await tester.pumpAndSettle();
    expect(binding.modelSelections, ['m-1']);

    // 检查器标题为「工作台」并带折叠按钮。
    expect(find.text('工作台'), findsOneWidget);
    expect(find.byKey(const Key('inspector-collapse')), findsOneWidget);
    await tester.tap(find.byKey(const Key('inspector-toggle')));
    await tester.pumpAndSettle();
    expect(controller.inspectorCollapsed, isTrue);
    expect(find.byKey(const Key('inspector-panel')), findsNothing);
    await tester.tap(find.byKey(const Key('inspector-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inspector-panel')), findsOneWidget);
    await _dispose(tester, controller);
  });

  testWidgets('启动后无初始焦点时全局快捷键立即可用', (tester) async {
    final gateway = FakeEngineGateway();
    final controller = await _pumpShell(tester, gateway: gateway);
    final binding = gateway.lastBinding!;

    // 不先按 Tab/点击，直接 Ctrl+K 打开命令面板。
    await _pressCtrl(tester, LogicalKeyboardKey.keyK);
    expect(find.byKey(const Key('command-palette')), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('command-palette')), findsNothing);

    await _pressCtrl(tester, LogicalKeyboardKey.keyB);
    expect(controller.sidebarCollapsed, isTrue);
    await _pressCtrl(tester, LogicalKeyboardKey.keyB);
    expect(controller.sidebarCollapsed, isFalse);

    await _pressCtrl(tester, LogicalKeyboardKey.keyB, shift: true);
    expect(controller.inspectorCollapsed, isTrue);
    await _pressCtrl(tester, LogicalKeyboardKey.keyB, shift: true);
    expect(controller.inspectorCollapsed, isFalse);

    // Ctrl+. 请求停止（先进入运行态）。
    binding.emit(EventFixtures.turnStarted(seq: 1));
    await tester.pumpAndSettle();
    await _pressCtrl(tester, LogicalKeyboardKey.period);
    expect(find.text('Stop the current task?'), findsOneWidget);
    await tester.tap(find.text('Stop current task'));
    await tester.pumpAndSettle();
    expect(binding.cancelCount, 1);

    // Ctrl+, 打开设置。
    await _pressCtrl(tester, LogicalKeyboardKey.comma);
    expect(controller.nav, AppNav.settings);
    await _dispose(tester, controller);
  });

  testWidgets('Ctrl+N 在当前会话有消息时先确认再新建', (tester) async {
    final gateway = FakeEngineGateway();
    final controller = await _pumpShell(tester, gateway: gateway);
    gateway.lastBinding!.emit(EventFixtures.userMessage('hello', seq: 1));
    await tester.pumpAndSettle();
    await _pressCtrl(tester, LogicalKeyboardKey.keyN);
    expect(find.text('Discard and start new?'), findsOneWidget);
    await tester.tap(find.text('Discard and start new'));
    await tester.pumpAndSettle();
    expect(gateway.openRequests.length, 2);
    expect(controller.chat.items, isEmpty);
    await _dispose(tester, controller);
  });

  testWidgets('Tab 顺序：跳过链接 → 侧栏 → 顶栏 → transcript → composer → inspector', (
    tester,
  ) async {
    final controller = await _pumpShell(tester);
    final order = <String>[];
    for (var i = 0; i < 32; i++) {
      order.add((await _pressTab(tester)).split(' | ').first);
    }
    expect(order.first, 'skip-to-main');
    // 侧栏最后一项后直接进入顶栏，不再停留在 main-content 容器。
    expect(
      order.indexOf('badge-model'),
      order.indexOf('connection-status') + 1,
    );

    int indexOfFirst(Set<String> keys) => order.indexWhere(keys.contains);
    final sidebarKeys = {
      'new-session-btn',
      'sidebar-session-search',
      'all-sessions-btn',
      'session-item-session-1',
      'session-item-session-2',
      'nav-todos',
      'nav-stats',
      'nav-settings',
      'theme-option-system',
      'theme-option-light',
      'theme-option-dark',
      'connection-status',
    };
    final topbarKeys = {
      'badge-model',
      'badge-mode',
      'badge-thinking',
      'inspector-toggle',
    };
    final inspectorKeys = {
      'inspector-tab-agents',
      'inspector-tab-todos',
      'inspector-tab-stats',
    };
    final firstSidebar = indexOfFirst(sidebarKeys);
    final firstTopbar = indexOfFirst(topbarKeys);
    final lastTopbar = order.lastIndexWhere(topbarKeys.contains);
    final composerInput = order.indexOf('composer-input');
    final firstInspector = indexOfFirst(inspectorKeys);

    expect(firstSidebar, greaterThanOrEqualTo(0));
    expect(firstTopbar, greaterThan(firstSidebar));
    expect(composerInput, greaterThan(lastTopbar));
    expect(firstInspector, greaterThan(composerInput));
    // 循环回到 skip-to-main。
    expect(order.where((key) => key == 'skip-to-main').length, greaterThan(1));
    await _dispose(tester, controller);
  });

  testWidgets('跳过到主内容：首个焦点、按钮语义与激活后移动到 main-content', (tester) async {
    final handle = tester.ensureSemantics();
    final controller = await _pumpShell(tester);
    await _pressTab(tester);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'skip-to-main');
    final node = tester.getSemantics(find.byKey(const Key('skip-to-main')));
    expect(node, isSemantics(isButton: true, hasTapAction: true));
    expect(node.label, contains('跳到主内容'));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'main-content');
    handle.dispose();
    await _dispose(tester, controller);
  });

  testWidgets('会话项语义：单选按钮节点、无重复标题', (tester) async {
    final handle = tester.ensureSemantics();
    final controller = await _pumpShell(tester);
    final selected = tester.getSemantics(
      find.byKey(const Key('session-item-session-1')),
    );
    expect(
      selected,
      isSemantics(isButton: true, hasTapAction: true, isSelected: true),
    );
    expect(selected.label, contains('当前会话'));
    expect(RegExp('当前会话').allMatches(selected.label).length, 1);
    final other = tester.getSemantics(
      find.byKey(const Key('session-item-session-2')),
    );
    expect(other, isSemantics(isButton: true, hasTapAction: true));
    handle.dispose();
    await _dispose(tester, controller);
  });

  testWidgets('发送后顶栏与会话标题更新', (tester) async {
    final gateway = FakeEngineGateway();
    gateway.sessions = [
      EventFixtures.sessionSummary(sessionId: 'session-1', title: ''),
    ];
    final controller = await _pumpShell(tester, gateway: gateway);
    expect(
      tester.widget<Text>(find.byKey(const Key('top-bar-title'))).data,
      '新对话',
    );
    final callsBefore = gateway.calls.where((c) => c == 'listSessions:').length;
    gateway.lastBinding!.emitAll([
      EventFixtures.userMessage('你好，介绍一下你自己', seq: 1),
      EventFixtures.turnStarted(seq: 2),
      EventFixtures.assistantDelta('好的', seq: 3),
      EventFixtures.turnCompleted(seq: 4),
    ]);
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('top-bar-title'))).data,
      '你好，介绍一下你自己',
    );
    expect(controller.sessions.items.first.title, '你好，介绍一下你自己');
    final callsAfter = gateway.calls.where((c) => c == 'listSessions:').length;
    expect(callsAfter, greaterThan(callsBefore));
    await _dispose(tester, controller);
  });

  testWidgets('命令面板：600 宽、新占位、分组、可滚动、底部提示与空结果', (tester) async {
    final gateway = FakeEngineGateway();
    final controller = await _pumpShell(
      tester,
      gateway: gateway,
      size: const Size(1400, 720),
    );
    gateway.lastBinding!.modelsResult.add(
      const ModelOption(id: 'm-1', label: 'Model 1'),
    );
    await _pressCtrl(tester, LogicalKeyboardKey.keyK);
    expect(find.byKey(const Key('command-palette')), findsOneWidget);
    final panel = tester.getSize(find.byKey(const Key('command-palette')));
    expect(panel.width, 600);
    expect(panel.height, lessThanOrEqualTo(720 * 0.60));
    // 占位为新 key，不再是「搜索模型」。
    final field = tester.widget<TextField>(
      find.byKey(const Key('command-palette-input')),
    );
    expect(field.decoration!.hintText, '搜索命令、会话或模型…');
    // 分组标题与合并后的底部提示（` · ` 分隔单行）。
    expect(find.text('内置命令'), findsOneWidget);
    expect(find.text('↑↓ 选择 · Enter 执行 · Esc 关闭'), findsOneWidget);
    expect(find.byKey(const Key('palette-result-count')), findsOneWidget);
    // 内置命令不显示来源标签（修复「内置」裁切）。
    expect(
      find.descendant(
        of: find.byKey(const Key('command-palette')),
        matching: find.text('内置'),
      ),
      findsNothing,
    );
    // 行高 44。
    final firstRow = tester.getSize(find.byKey(const Key('palette-item-0')));
    expect(firstRow.height, greaterThanOrEqualTo(44));
    // 列表可滚动（默认内置命令超过可视高度）。
    final scrollable = find.descendant(
      of: find.byKey(const Key('command-palette')),
      matching: find.byType(Scrollable),
    );
    expect(scrollable, findsWidgets);
    // 默认视口不出现半行裁切：最后完整可见行底部不超过列表底边。
    final listRect = tester.getRect(
      find.descendant(
        of: find.byKey(const Key('command-palette')),
        matching: find.byType(ListView),
      ),
    );
    final firstRect = tester.getRect(find.byKey(const Key('palette-item-0')));
    final secondRect = tester.getRect(find.byKey(const Key('palette-item-1')));
    final rowHeight = secondRect.top - firstRect.top;
    expect(rowHeight, greaterThanOrEqualTo(44));
    var lastIndex = 0;
    while (true) {
      final next = find.byKey(Key('palette-item-${lastIndex + 1}'));
      if (next.evaluate().isEmpty) break;
      final rect = tester.getRect(next);
      if (rect.top >= listRect.bottom - 0.5) break;
      lastIndex++;
    }
    final lastRect = tester.getRect(find.byKey(Key('palette-item-$lastIndex')));
    expect(lastRect.bottom, lessThanOrEqualTo(listRect.bottom + 0.5));
    expect(lastRect.top, lessThan(listRect.bottom));

    // 模型分组：过滤后显示「模型」分组标题。
    await tester.enterText(
      find.byKey(const Key('command-palette-input')),
      'Model 1',
    );
    await tester.pump();
    expect(find.text('模型'), findsOneWidget);

    // 键盘向下移动后回车执行 /help（过滤 help 后）。
    await tester.enterText(
      find.byKey(const Key('command-palette-input')),
      'help',
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('command-palette')), findsNothing);
    expect(find.byType(InfoDialog), findsOneWidget);
    expect(gateway.lastBinding!.infoRequests, contains(InfoKind.help));
    await tester.tap(find.byKey(const Key('info-close')));
    await tester.pumpAndSettle();

    // 空结果态。
    await _pressCtrl(tester, LogicalKeyboardKey.keyK);
    await tester.enterText(
      find.byKey(const Key('command-palette-input')),
      'zzzz-no-match',
    );
    await tester.pump();
    expect(find.text('没有匹配的命令'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('command-palette')), findsNothing);
    await _dispose(tester, controller);
  });

  testWidgets('permission_requested 弹出 PermissionDialog 并回答允许', (tester) async {
    final gateway = FakeEngineGateway();
    final controller = await _pumpShell(tester, gateway: gateway);
    final binding = gateway.lastBinding!;
    binding.emit(
      EventFixtures.permissionRequested(
        id: 'perm-1',
        tool: 'Bash',
        target: 'ls',
        seq: 1,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PermissionDialog), findsOneWidget);
    await tester.tap(find.byKey(const Key('permission-allow-once')));
    await tester.pumpAndSettle();
    expect(find.byType(PermissionDialog), findsNothing);
    expect(binding.permissionAnswers, hasLength(1));
    expect(binding.permissionAnswers.single.id, 'perm-1');
    expect(binding.permissionAnswers.single.allow, isTrue);
    expect(binding.permissionAnswers.single.always, isFalse);
    await _dispose(tester, controller);
  });

  testWidgets('权限弹窗关闭后无前置焦点时回退到 composer 输入框', (tester) async {
    final gateway = FakeEngineGateway();
    final controller = await _pumpShell(tester, gateway: gateway);
    final binding = gateway.lastBinding!;
    binding.emit(EventFixtures.permissionRequested(id: 'perm-1', seq: 1));
    await tester.pumpAndSettle();
    expect(find.byType(PermissionDialog), findsOneWidget);
    await tester.tap(find.byKey(const Key('permission-deny')));
    await tester.pumpAndSettle();
    expect(find.byType(PermissionDialog), findsNothing);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'composer-input');
    await _dispose(tester, controller);
  });

  testWidgets('askUser 提问弹出 QuestionDialog 并返回所选答案', (tester) async {
    final gateway = FakeEngineGateway();
    final controller = await _pumpShell(tester, gateway: gateway);
    final askUser = gateway.openRequests.single.askUser!;
    final answer = askUser(
      const AskUserPrompt(
        id: 'q-1',
        question: 'Pick one',
        options: ['Alpha', 'Beta'],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(QuestionDialog), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('question-option-Beta')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('question-submit')));
    await tester.pumpAndSettle();
    expect(await answer, 'Beta');
    expect(find.byType(QuestionDialog), findsNothing);
    await _dispose(tester, controller);
  });

  testWidgets('dialogRequest 打开 InfoDialog 并加载报告', (tester) async {
    final gateway = FakeEngineGateway();
    final controller = await _pumpShell(tester, gateway: gateway);
    controller.chat.requestDialog(
      const ChatDialogRequest(
        kind: ChatDialogKind.stats,
        infoKind: InfoKind.stats,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(InfoDialog), findsOneWidget);
    expect(gateway.lastBinding!.infoRequests, contains(InfoKind.stats));
    await tester.tap(find.byKey(const Key('info-close')));
    await tester.pumpAndSettle();
    expect(find.byType(InfoDialog), findsNothing);
    await _dispose(tester, controller);
  });

  testWidgets('主题切换、暗色主题与 partial failure 横幅', (tester) async {
    final gateway = FakeEngineGateway();
    final controller = await _pumpShell(tester, gateway: gateway);
    final binding = gateway.lastBinding!;
    binding.emit(EventFixtures.userMessage('hi', seq: 1));
    gateway.openRequests.single.onStatus?.call('MCP server down');
    await tester.pumpAndSettle();
    expect(find.byType(PartialFailureBanner), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(PartialFailureBanner),
        matching: find.text('MCP server down'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('theme-option-light')));
    await tester.pumpAndSettle();
    expect(controller.themeMode, AppThemeMode.light);
    expect(gateway.calls, contains('saveTheme:light'));
    await _dispose(tester, controller);

    final darkController = await _pumpShell(
      tester,
      brightness: Brightness.dark,
    );
    final context = tester.element(find.byType(AppShell));
    expect(Theme.of(context).brightness, Brightness.dark);
    await _dispose(tester, darkController);
  });

  testWidgets('停止按钮弹出确认并在确认后取消运行', (tester) async {
    final gateway = FakeEngineGateway();
    final controller = await _pumpShell(tester, gateway: gateway);
    final binding = gateway.lastBinding!;
    binding.emit(EventFixtures.turnStarted(seq: 1));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('stop-btn')), findsOneWidget);
    // v3：停止按钮为 32px 圆形。
    expect(
      tester.getSize(find.byKey(const Key('stop-btn'))),
      const Size(32, 32),
    );
    await tester.tap(find.byKey(const Key('stop-btn')));
    await tester.pumpAndSettle();
    expect(find.text('Stop the current task?'), findsOneWidget);
    await tester.tap(find.text('Stop current task'));
    await tester.pumpAndSettle();
    expect(binding.cancelCount, 1);
    await _dispose(tester, controller);
  });

  testWidgets('compact 会话抽屉：焦点移入、Tab 不逃逸、Esc 关闭并归还焦点', (tester) async {
    final gateway = FakeEngineGateway();
    final controller = await _pumpShell(
      tester,
      gateway: gateway,
      size: const Size(480, 800),
    );
    // 先让背景控件获得焦点（底部导航）。
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final before = FocusManager.instance.primaryFocus;
    expect(before, isNotNull);
    await _pressCtrl(tester, LogicalKeyboardKey.keyB);
    expect(find.byKey(const Key('session-drawer')), findsOneWidget);
    final drawerElement = tester.element(
      find.byKey(const Key('session-drawer')),
    );
    bool focusInsideDrawer() {
      final context = FocusManager.instance.primaryFocus?.context;
      if (context == null) return false;
      var inside = false;
      context.visitAncestorElements((element) {
        if (identical(element, drawerElement)) {
          inside = true;
          return false;
        }
        return true;
      });
      return inside;
    }

    expect(focusInsideDrawer(), isTrue);
    for (var i = 0; i < 8; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(focusInsideDrawer(), isTrue, reason: 'Tab 不应逃逸抽屉');
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('session-drawer')), findsNothing);
    expect(FocusManager.instance.primaryFocus, same(before));
    await _dispose(tester, controller);
  });

  testWidgets('medium 检查器抽屉：Esc 关闭并归还焦点', (tester) async {
    final gateway = FakeEngineGateway();
    final controller = await _pumpShell(
      tester,
      gateway: gateway,
      size: const Size(900, 800),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final before = FocusManager.instance.primaryFocus;
    await _pressCtrl(tester, LogicalKeyboardKey.keyB, shift: true);
    expect(find.byKey(const Key('inspector-panel')), findsOneWidget);
    expect(find.byKey(const Key('inspector-close')), findsOneWidget);
    expect(find.byKey(const Key('inspector-title')), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inspector-panel')), findsNothing);
    expect(FocusManager.instance.primaryFocus, same(before));
    await _dispose(tester, controller);
  });

  testWidgets('textScaler 2.0 与禁用动画在紧凑/展开宽度下不溢出', (tester) async {
    final controller = await _pumpShell(
      tester,
      size: const Size(480, 900),
      textScaler: const TextScaler.linear(2.0),
      disableAnimations: true,
    );
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('compact-bottom-nav')), findsOneWidget);
    await _dispose(tester, controller);

    final wide = await _pumpShell(
      tester,
      size: const Size(1280, 900),
      textScaler: const TextScaler.linear(2.0),
      disableAnimations: true,
      highContrast: true,
    );
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('sidebar-expanded')), findsOneWidget);
    await _dispose(tester, wide);
  });

  testWidgets('检查器直接组件：标题、折叠按钮与页签切换', (tester) async {
    final gateway = FakeEngineGateway();
    final controller = await _pumpShell(tester, gateway: gateway);
    expect(find.byType(InspectorPanel), findsOneWidget);
    expect(find.text('工作台'), findsOneWidget);
    // 折叠按钮 tooltip 保留。
    final collapse = tester.widget<IconButton>(
      find.byKey(const Key('inspector-collapse')),
    );
    expect(collapse.tooltip, '折叠或展开检查器');
    await tester.tap(find.byKey(const Key('inspector-tab-todos')));
    await tester.pumpAndSettle();
    expect(controller.inspectorTab, InspectorTab.todos);
    await tester.tap(find.byKey(const Key('inspector-tab-stats')));
    await tester.pumpAndSettle();
    expect(controller.inspectorTab, InspectorTab.stats);
    await _dispose(tester, controller);
  });

  testWidgets('窄宽顶栏两行排布不溢出', (tester) async {
    final gateway = FakeEngineGateway();
    final controller = await _pumpShell(
      tester,
      gateway: gateway,
      size: const Size(760, 800),
    );
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('badge-model')), findsOneWidget);
    expect(find.byKey(const Key('inspector-toggle')), findsOneWidget);
    await _dispose(tester, controller);
  });

  testWidgets('会话列表相对时间随 locale 切换中文/英文日期格式', (tester) async {
    final zhController = await _pumpShell(tester, locale: const Locale('zh'));
    expect(find.textContaining('2026-01-01'), findsWidgets);
    await _dispose(tester, zhController);

    final enController = await _pumpShell(tester, locale: const Locale('en'));
    expect(find.textContaining('Jan 1, 2026'), findsWidgets);
    await _dispose(tester, enController);
  });
}
