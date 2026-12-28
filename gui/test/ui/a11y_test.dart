import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/ui/features/chat/chat_view.dart';
import 'package:one_t_code_gui/src/ui/features/settings/settings_page.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';

import '../support/support.dart';

void _setView(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Widget _scaled(Widget child, {required bool largeText}) => Builder(
  builder: (context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: largeText
          ? const TextScaler.linear(2.0)
          : TextScaler.noScaling,
      disableAnimations: largeText,
    ),
    child: child,
  ),
);

ChatController _createChat() {
  final binding = FakeEngineBinding();
  final chat = ChatController(binding: binding, host: FakeChatHost());
  addTearDown(chat.dispose);
  binding.emitAll([
    EventFixtures.userMessage('请解释这段代码', seq: 1),
    EventFixtures.thinkingDelta('先分析上下文', seq: 2),
    EventFixtures.assistantDelta('这是解释内容。', seq: 3),
    EventFixtures.info('后台任务完成', seq: 4),
    EventFixtures.error('网络中断', seq: 5),
  ]);
  return chat;
}

Future<AppController> _createSettingsController() async {
  final controller = AppController(gateway: FakeEngineGateway(), cwd: '/work');
  addTearDown(controller.dispose);
  await controller.initialize();
  return controller;
}

void main() {
  for (final mode in [AppThemeMode.light, AppThemeMode.dark]) {
    testWidgets('对话页无障碍断言达标（${mode.name}）', (tester) async {
      final handle = tester.ensureSemantics();
      _setView(tester, const Size(800, 700));
      final chat = _createChat();
      await pumpApp(
        tester,
        themeMode: mode,
        home: Scaffold(
          body: ChatView(controller: chat, onRetry: () {}),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('gui.chat.transcriptLabel'), findsWidgets);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  }

  testWidgets('确认对话框具备语义标签、对比度与点击目标达标', (tester) async {
    final handle = tester.ensureSemantics();
    _setView(tester, const Size(900, 700));
    await pumpApp(
      tester,
      home: _scaled(
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: AppButton(
                label: 'gui.dialog.open',
                onPressed: () => showAppDialog<void>(
                  context: context,
                  builder: (_) => ConfirmDialog(
                    title: 'gui.confirm.newSession.title',
                    message: 'gui.confirm.newSession.body',
                    confirmLabel: 'gui.confirm.newSession.action',
                    cancelLabel: 'gui.shared.cancel',
                    onConfirm: () {},
                  ),
                ),
              ),
            ),
          ),
        ),
        largeText: false,
      ),
    );
    await tester.tap(find.text('gui.dialog.open'));
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel(RegExp('gui.confirm.newSession.title')),
      findsWidgets,
    );
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  for (final mode in [AppThemeMode.light, AppThemeMode.dark]) {
    testWidgets('设置页无障碍断言达标（${mode.name}）', (tester) async {
      final handle = tester.ensureSemantics();
      _setView(tester, const Size(1000, 900));
      final controller = await _createSettingsController();
      await pumpApp(
        tester,
        themeMode: mode,
        home: _scaled(
          SettingsPage(controller: controller, onBack: () {}),
          largeText: false,
        ),
      );
      await tester.pumpAndSettle();
      // 保存栏仅在脏状态下渲染：进入模型分组并修改输入触发 dirty。
      await tester.tap(find.byKey(const Key('settings-nav-model')));
      await tester.pumpAndSettle();
      final providerField = find.descendant(
        of: find.byKey(const Key('settings-field-provider')),
        matching: find.byType(TextField),
      );
      await tester.ensureVisible(providerField);
      await tester.pumpAndSettle();
      await tester.enterText(providerField, 'mock');
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('gui.settings.save')), findsWidgets);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  }

  testWidgets('200% 文字缩放下对话页与设置页不溢出', (tester) async {
    _setView(tester, const Size(600, 800));
    final chat = _createChat();
    await pumpApp(
      tester,
      themeMode: AppThemeMode.dark,
      home: _scaled(
        Scaffold(
          body: ChatView(controller: chat, onRetry: () {}),
        ),
        largeText: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'ChatView');

    final controller = await _createSettingsController();
    await pumpApp(
      tester,
      themeMode: AppThemeMode.dark,
      home: _scaled(
        SettingsPage(controller: controller, onBack: () {}),
        largeText: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'SettingsPage');
    await tester.drag(
      find.byKey(const Key('settings-scroll')),
      const Offset(0, -1200),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'SettingsPage scrolled');
  });
}
