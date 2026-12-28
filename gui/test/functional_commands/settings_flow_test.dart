/// 设置页真实链路：修改 model/theme/permissionMode/maxTurns 保存落盘，
/// 重新 AppController.initialize 读取一致；非法输入校验不落盘；主题即时生效。
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code/one_t_code.dart'
    hide
        AssistantItem,
        Theme,
        ToolItem,
        TranscriptModel,
        UserItem,
        toolSummary,
        tr;
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/settings/settings_page.dart';

import '_harness.dart';

Finder _settingsField(String name) => find.descendant(
  of: find.byKey(Key('settings-field-$name')),
  matching: find.byType(EditableText),
);

Future<void> _openSettings(
  WidgetTester tester,
  AppController controller,
) async {
  controller.setNav(AppNav.settings);
  await tester.pumpAndSettle();
  expect(find.byType(SettingsPage), findsOneWidget);
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pump();
}

void main() {
  testWidgets(
    '设置页修改 model/theme/permissionMode/maxTurns 保存落盘，重新 initialize 读取一致',
    (tester) async {
      final env = FunctionalEnv.create();
      addTearDown(env.dispose);
      final controller = await pumpRealApp(tester, env, MockProvider(const []));
      await _openSettings(tester, controller);

      // 主题切换即时生效并写盘。
      await _tapVisible(tester, find.byKey(const Key('settings-theme-dark')));
      await pumpReal(
        tester,
        () =>
            controller.themeMode == AppThemeMode.dark &&
            env.readSettingsJson()['theme'] == 'dark',
        reason: '主题切换写盘',
      );
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.dark,
      );
      expect(
        Theme.of(tester.element(find.byType(SettingsPage))).brightness,
        Brightness.dark,
      );

      // 修改模型、权限模式和最大轮数。
      await tester.enterText(_settingsField('model'), 'mock-3');
      await tester.pump();
      await _tapVisible(
        tester,
        find.byKey(const Key('settings-permission-auto')),
      );
      await tester.enterText(_settingsField('maxTurns'), '12');
      await tester.pump();
      expect(find.byKey(const Key('settings-save')), findsOneWidget);

      await tester.tap(find.byKey(const Key('settings-save')));
      await tester.pump();
      await pumpReal(
        tester,
        () =>
            controller.settings?.model == 'mock-3' &&
            controller.settings?.permissionMode == PermissionModeOption.auto &&
            controller.settings?.maxTurns == 12 &&
            controller.settings?.theme == AppThemeMode.dark,
        reason: '设置保存并回读',
      );
      expect(find.text(tr('gui.settings.saved')), findsOneWidget);

      final json = env.readSettingsJson();
      expect(json['model'], 'mock-3');
      expect(json['theme'], 'dark');
      expect(json['permissionMode'], 'auto');
      expect(json['maxTurns'], 12);
      expect(File(env.settingsPath).existsSync(), isTrue);

      // 让 SnackBar 定时器自然结束，再卸载应用。
      await tester.pump(const Duration(seconds: 4));
      await unmountRealApp(tester, controller);

      // 全新网关 + AppController 重新 initialize 后读取一致。
      await tester.runAsync(() async {
        final reloaded = await env.createController(MockProvider(const []));
        final settings = reloaded.settings!;
        expect(settings.model, 'mock-3');
        expect(settings.theme, AppThemeMode.dark);
        expect(settings.permissionMode, PermissionModeOption.auto);
        expect(settings.maxTurns, 12);
        expect(reloaded.themeMode, AppThemeMode.dark);
        await reloaded.dispose();
      });
      expect(controller.chat.sessionId, isNotNull);
    },
  );

  testWidgets('非法输入（maxTurns / baseUrl）校验失败：显示字段错误且不写盘', (tester) async {
    final env = FunctionalEnv.create();
    addTearDown(env.dispose);
    final before = File(env.settingsPath).readAsStringSync();
    final controller = await pumpRealApp(tester, env, MockProvider(const []));
    await _openSettings(tester, controller);

    await tester.enterText(_settingsField('maxTurns'), '0');
    await tester.pump();
    await tester.enterText(_settingsField('baseUrl'), 'not-a-url');
    await tester.pump();

    await tester.tap(find.byKey(const Key('settings-save')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('settings-error-maxTurns')), findsOneWidget);
    expect(find.byKey(const Key('settings-error-baseUrl')), findsOneWidget);
    expect(
      find.text(
        tr(
          'gui.settings.fieldIntRange',
          vars: const {'min': '1', 'max': '1000'},
        ),
      ),
      findsOneWidget,
    );
    expect(find.text(tr('gui.settings.fieldUrl')), findsOneWidget);
    expect(find.text(tr('gui.settings.saved')), findsNothing);
    expect(File(env.settingsPath).readAsStringSync(), before);
    expect(controller.settings!.maxTurns, 50);
    expect(controller.settings!.baseUrl, isNull);

    // 非法 compactThreshold 同样拦截。
    await tester.enterText(_settingsField('baseUrl'), '');
    await tester.enterText(_settingsField('maxTurns'), '12');
    await tester.enterText(_settingsField('compactThreshold'), '0.99');
    await tester.pump();
    await tester.tap(find.byKey(const Key('settings-save')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('settings-error-compactThreshold')),
      findsOneWidget,
    );
    expect(File(env.settingsPath).readAsStringSync(), before);

    await unmountRealApp(tester, controller);
  });
}
