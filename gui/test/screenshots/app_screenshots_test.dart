import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code/one_t_code.dart' show I18n;
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';

import '../support/support.dart';
import 'screenshot_harness.dart';

/// 常规 `flutter test` 下跳过；`--update-goldens` 或 `SCREENSHOTS=1` 时运行。
final bool _skip = !screenshotsEnabled;

Future<void> _pressCtrl(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

/// 注入对话事件并展开思考面板（思考完成后默认折叠）。
Future<FakeEngineGateway> _pumpConversation(
  WidgetTester tester, {
  AppThemeMode theme = AppThemeMode.light,
}) async {
  final gateway = createScreenshotGateway(theme: theme);
  await pumpDesktopApp(tester, gateway: gateway);
  gateway.lastBinding!.emitAll(conversationEvents());
  await tester.pump();
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('composer-input')), '');
  await tester.pump();
  if (find.text('思考过程').evaluate().isNotEmpty) {
    await tester.tap(find.text('思考过程'));
    await tester.pumpAndSettle();
  }
  return gateway;
}

void main() {
  setUpAll(loadScreenshotFonts);
  tearDownAll(() => I18n.setOverride(null));

  testWidgets('首次引导页（浅色）', (tester) async {
    final gateway = createScreenshotGateway(onboarding: true);
    await pumpDesktopApp(tester, gateway: gateway);
    await captureScreen(tester, 'onboarding_light');
    await disposeDesktopApp(tester);
  }, skip: _skip);

  testWidgets('首次引导页（深色）', (tester) async {
    final gateway = createScreenshotGateway(
      onboarding: true,
      theme: AppThemeMode.dark,
    );
    await pumpDesktopApp(tester, gateway: gateway);
    await captureScreen(tester, 'onboarding_dark');
    await disposeDesktopApp(tester);
  }, skip: _skip);

  testWidgets('对话主界面空状态（浅色）', (tester) async {
    final gateway = createScreenshotGateway();
    await pumpDesktopApp(tester, gateway: gateway);
    await captureScreen(tester, 'chat_empty_light');
    await disposeDesktopApp(tester);
  }, skip: _skip);

  testWidgets('对话主界面空状态（深色）', (tester) async {
    final gateway = createScreenshotGateway(theme: AppThemeMode.dark);
    await pumpDesktopApp(tester, gateway: gateway);
    await captureScreen(tester, 'chat_empty_dark');
    await disposeDesktopApp(tester);
  }, skip: _skip);

  testWidgets('对话进行中：用户/思考/工具/助手（浅色）', (tester) async {
    await _pumpConversation(tester);
    await captureScreen(tester, 'chat_conversation_with_tool_light');
    await disposeDesktopApp(tester);
  }, skip: _skip);

  testWidgets('对话进行中：用户/思考/工具/助手（深色）', (tester) async {
    await _pumpConversation(tester, theme: AppThemeMode.dark);
    await captureScreen(tester, 'chat_conversation_with_tool_dark');
    await disposeDesktopApp(tester);
  }, skip: _skip);

  testWidgets('权限确认对话框（浅色）', (tester) async {
    final gateway = createScreenshotGateway();
    await pumpDesktopApp(tester, gateway: gateway);
    gateway.lastBinding!.emitAll([
      EventFixtures.sessionStarted(model: 'claude-sonnet-4-5', seq: 0),
      EventFixtures.userMessage('清理构建产物并重新生成 Windows 发布包。', seq: 1),
      EventFixtures.turnStarted(seq: 2),
      EventFixtures.permissionRequested(
        id: 'perm-1',
        tool: 'Bash',
        target: 'rm -rf build && flutter build windows --release',
        reason: '需要清理旧的构建目录，然后重新生成 Windows 发布包。',
        risk: 'medium',
        input: {
          'command': 'rm -rf build && flutter build windows --release',
          'description': '清理并重建发布产物',
        },
        modelNote: '该命令会删除 build 目录中的所有文件。',
        seq: 3,
      ),
    ]);
    await tester.pumpAndSettle();
    await captureScreen(tester, 'permission_dialog_light');
    await disposeDesktopApp(tester);
  }, skip: _skip);

  testWidgets('权限确认对话框（深色）', (tester) async {
    final gateway = createScreenshotGateway(theme: AppThemeMode.dark);
    await pumpDesktopApp(tester, gateway: gateway);
    gateway.lastBinding!.emitAll([
      EventFixtures.sessionStarted(model: 'claude-sonnet-4-5', seq: 0),
      EventFixtures.userMessage('清理构建产物并重新生成 Windows 发布包。', seq: 1),
      EventFixtures.turnStarted(seq: 2),
      EventFixtures.permissionRequested(
        id: 'perm-1',
        tool: 'Bash',
        target: 'rm -rf build && flutter build windows --release',
        reason: '需要清理旧的构建目录，然后重新生成 Windows 发布包。',
        risk: 'medium',
        input: {
          'command': 'rm -rf build && flutter build windows --release',
          'description': '清理并重建发布产物',
        },
        modelNote: '该命令会删除 build 目录中的所有文件。',
        seq: 3,
      ),
    ]);
    await tester.pumpAndSettle();
    await captureScreen(tester, 'permission_dialog_dark');
    await disposeDesktopApp(tester);
  }, skip: _skip);

  for (final entry in [
    (name: 'light', theme: AppThemeMode.light),
    (name: 'dark', theme: AppThemeMode.dark),
  ]) {
    testWidgets('模型选择对话框（${entry.name}）', (tester) async {
      final gateway = createScreenshotGateway(theme: entry.theme);
      await pumpDesktopApp(tester, gateway: gateway);
      final binding = gateway.lastBinding!;
      binding.modelsResult.addAll(const [
        ModelOption(id: 'claude-sonnet-4-5', label: 'Claude Sonnet 4.5'),
        ModelOption(id: 'claude-opus-4-5', label: 'Claude Opus 4.5'),
        ModelOption(id: 'claude-haiku-4-5', label: 'Claude Haiku 4.5'),
        ModelOption(id: 'gpt-5-codex', label: 'GPT-5 Codex'),
      ]);
      binding.emit(
        EventFixtures.sessionStarted(model: 'claude-sonnet-4-5', seq: 0),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('badge-model')));
      await tester.pumpAndSettle();
      await captureScreen(tester, 'model_picker_${entry.name}');
      await disposeDesktopApp(tester);
    }, skip: _skip);
  }

  testWidgets('恢复会话对话框（浅色）', (tester) async {
    final gateway = createScreenshotGateway();
    final controller = await pumpDesktopApp(tester, gateway: gateway);
    controller.openSessionPicker(null);
    await tester.pumpAndSettle();
    await captureScreen(tester, 'resume_picker_light');
    await disposeDesktopApp(tester);
  }, skip: _skip);

  testWidgets('设置页（浅色）', (tester) async {
    final gateway = createScreenshotGateway();
    final controller = await pumpDesktopApp(tester, gateway: gateway);
    controller.setNav(AppNav.settings);
    await tester.pumpAndSettle();
    await captureScreen(tester, 'settings_light');
    await disposeDesktopApp(tester);
  }, skip: _skip);

  testWidgets('设置页（深色）', (tester) async {
    final gateway = createScreenshotGateway(theme: AppThemeMode.dark);
    final controller = await pumpDesktopApp(tester, gateway: gateway);
    controller.setNav(AppNav.settings);
    await tester.pumpAndSettle();
    await captureScreen(tester, 'settings_dark');
    await disposeDesktopApp(tester);
  }, skip: _skip);

  for (final entry in [
    (name: 'light', theme: AppThemeMode.light),
    (name: 'dark', theme: AppThemeMode.dark),
  ]) {
    testWidgets('Orchestrator 子代理面板（${entry.name}）', (tester) async {
      final orchestratorBinding = FakeOrchestratorBinding(
        snapshot: EventFixtures.orchestratorView(
          wish: '重构登录模块并补充回归测试',
          agents: sampleAgentCards(),
          batchSummary: '1 完成 · 1 出错 · 0 取消',
        ),
      );
      final gateway = createScreenshotGateway(
        theme: entry.theme,
        orchestratorBinding: orchestratorBinding,
      );
      final controller = await pumpDesktopApp(tester, gateway: gateway);
      await controller.startOrchestrator('重构登录模块并补充回归测试');
      // 运行中的子代理带有无限旋转的 spinner，不能用 pumpAndSettle。
      await tester.pump();
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      controller.setInspectorTab(InspectorTab.agents);
      await tester.pump();
      await captureScreen(tester, 'orchestrator_panel_${entry.name}');
      await disposeDesktopApp(tester);
    }, skip: _skip);
  }

  testWidgets('斜杠命令面板打开状态（浅色）', (tester) async {
    final gateway = createScreenshotGateway();
    await pumpDesktopApp(tester, gateway: gateway);
    await tester.enterText(find.byKey(const Key('composer-input')), '/');
    await tester.pumpAndSettle();
    await captureScreen(tester, 'slash_palette_light');
    await disposeDesktopApp(tester);
  }, skip: _skip);

  testWidgets('全局命令面板（Ctrl+K，过滤 model）', (tester) async {
    final gateway = createScreenshotGateway();
    await pumpDesktopApp(tester, gateway: gateway);
    await tester.tap(find.byKey(const Key('composer-input')));
    await tester.pump();
    await _pressCtrl(tester, LogicalKeyboardKey.keyK);
    expect(find.byKey(const Key('command-palette')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('command-palette-input')),
      'model',
    );
    await tester.pumpAndSettle();
    await captureScreen(tester, 'command_palette_light');
    await disposeDesktopApp(tester);
  }, skip: _skip);

  testWidgets('待办面板（浅色）', (tester) async {
    final gateway = createScreenshotGateway();
    final controller = await pumpDesktopApp(tester, gateway: gateway);
    gateway.lastBinding!.emitAll([
      EventFixtures.sessionStarted(model: 'claude-sonnet-4-5', seq: 0),
      EventFixtures.turnStarted(seq: 1),
      EventFixtures.todoUpdated(const [
        {'content': '定位设置页颜色令牌', 'status': 'completed'},
        {
          'content': '调整深色主题 textMuted 对比度',
          'status': 'in_progress',
          'activeForm': '正在调整 textMuted 对比度',
        },
        {'content': '补充对比度回归测试', 'status': 'pending'},
      ], seq: 2),
    ]);
    // 运行中会话带有 spinner，不能用 pumpAndSettle。
    await tester.pump();
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    controller.setInspectorTab(InspectorTab.todos);
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await captureScreen(tester, 'todos_light');
    await disposeDesktopApp(tester);
  }, skip: _skip);

  testWidgets('用量统计面板（浅色）', (tester) async {
    final gateway = createScreenshotGateway();
    final controller = await pumpDesktopApp(tester, gateway: gateway);
    gateway.lastBinding!.emitAll(conversationEvents());
    await tester.pump();
    await tester.pumpAndSettle();
    controller.setInspectorTab(InspectorTab.stats);
    await tester.pumpAndSettle();
    await captureScreen(tester, 'stats_light');
    await disposeDesktopApp(tester);
  }, skip: _skip);
}
