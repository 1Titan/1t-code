import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/app.dart';
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/infrastructure/engine_gateway.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/dialogs/onboarding_screen.dart';
import 'package:one_t_code_gui/src/ui/features/settings/settings_page.dart';
import 'package:one_t_code_gui/src/ui/features/shell/app_shell.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

import 'support/support.dart';

/// 在 `loadSettings` 前加门闸的网关包装，用于观察启动加载态。
final class _GatedGateway implements EngineGateway {
  _GatedGateway(this.inner);

  final FakeEngineGateway inner;
  final Completer<void> gate = Completer<void>();

  @override
  Future<GuiSettings> loadSettings(String cwd) async {
    await gate.future;
    return inner.loadSettings(cwd);
  }

  @override
  Future<void> saveSettings(GuiSettingsPatch patch) =>
      inner.saveSettings(patch);

  @override
  Future<void> saveTheme(AppThemeMode theme) => inner.saveTheme(theme);

  @override
  Future<AppLanguage> loadLanguage() => inner.loadLanguage();

  @override
  Future<void> saveLanguage(AppLanguage language) =>
      inner.saveLanguage(language);

  @override
  Future<bool> needsOnboarding(String cwd) => inner.needsOnboarding(cwd);

  @override
  Future<CredentialStatus> credentialStatus(String envName) =>
      inner.credentialStatus(envName);

  @override
  Future<void> saveCredential(String envName, String value) =>
      inner.saveCredential(envName, value);

  @override
  Future<List<SessionSummary>> listSessions({
    required String cwd,
    String? query,
  }) => inner.listSessions(cwd: cwd, query: query);

  @override
  Future<List<ModelOption>> listModels() => inner.listModels();

  @override
  Future<EngineBinding> openSession(OpenSessionRequest request) =>
      inner.openSession(request);

  @override
  void setLanguage(AppLanguage language) => inner.setLanguage(language);

  @override
  String translate(String key, {Map<String, String>? vars}) =>
      inner.translate(key, vars: vars);

  @override
  Future<void> dispose() => inner.dispose();
}

String _translate(String key, {Map<String, String>? vars}) {
  const overrides = {
    'gui.app.title': '1t-code',
    'gui.confirm.newSession.title': 'Discard and start new?',
    'gui.confirm.newSession.action': 'Discard and start new',
    'gui.confirm.stopRun.title': 'Stop the current task?',
    'gui.confirm.stopRun.action': 'Stop current task',
    'gui.shared.retry': 'Retry',
    'gui.app.bootError.title': 'Startup failed',
  };
  var text = overrides[key] ?? key.split('.').last;
  if (vars != null) {
    for (final entry in vars.entries) {
      text = text.replaceAll('{}', entry.value);
    }
  }
  return text;
}

Future<AppController> _pumpOneT(
  WidgetTester tester,
  EngineGateway gateway, {
  Size size = const Size(1280, 860),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  bindTranslator(_translate);
  final controller = AppController(gateway: gateway, cwd: '/work');
  await tester.pumpWidget(OneTApp(controller: controller));
  return controller;
}

Future<void> _teardown(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 10));
}

Future<void> _pressCtrl(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('启动期间显示加载壳，完成后进入 AppShell 并可通过 AppScope 读取控制器', (tester) async {
    final inner = FakeEngineGateway();
    final gateway = _GatedGateway(inner);
    final controller = await _pumpOneT(tester, gateway);
    await tester.pump();
    expect(find.byType(LoadingState), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
    gateway.gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(LoadingState), findsNothing);
    expect(find.byType(AppShell), findsOneWidget);
    final context = tester.element(find.byType(AppShell));
    expect(AppScope.of(context), same(controller));
    expect(AppScope.maybeOf(context), same(controller));
    await _teardown(tester);
  });

  testWidgets('启动失败显示 ErrorState，重试后恢复', (tester) async {
    final gateway = FakeEngineGateway();
    gateway.fail('loadSettings', const GatewayException(message: 'boom'));
    final controller = await _pumpOneT(tester, gateway);
    await tester.pumpAndSettle();
    expect(find.byType(ErrorState), findsOneWidget);
    // 启动错误页使用专属标题 key（不是对话错误「回复中断」）。
    expect(find.text('Startup failed'), findsOneWidget);
    expect(find.text('boom'), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
    expect(controller.bootError, 'boom');
    gateway.clearFailure('loadSettings');
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byType(AppShell), findsOneWidget);
    expect(controller.bootError, isNull);
    expect(gateway.calls, contains('openSession:new'));
    await _teardown(tester);
  });

  testWidgets('needsOnboarding 路由到 OnboardingScreen，跳过后打开会话', (tester) async {
    final gateway = FakeEngineGateway()..onboardingNeeded = true;
    final controller = await _pumpOneT(tester, gateway);
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
    await tester.tap(find.byKey(const Key('onboarding-skip')));
    await tester.pumpAndSettle();
    expect(find.byType(AppShell), findsOneWidget);
    expect(controller.needsOnboarding, isFalse);
    expect(gateway.openRequests, hasLength(1));
    await _teardown(tester);
  });

  testWidgets('Onboarding 使用 Mock 提交配置并进入 AppShell', (tester) async {
    final gateway = FakeEngineGateway()..onboardingNeeded = true;
    await _pumpOneT(tester, gateway);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('onboarding-provider-mock')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('onboarding-finish')));
    await tester.pumpAndSettle();
    expect(find.byType(AppShell), findsOneWidget);
    expect(gateway.calls, contains('saveSettings'));
    expect(gateway.settings.provider, 'mock');
    expect(gateway.settings.model, 'mock-1');
    await _teardown(tester);
  });

  testWidgets('主题/语言切换更新 MaterialApp，Ctrl+, 打开设置页', (tester) async {
    final gateway = FakeEngineGateway();
    final controller = await _pumpOneT(tester, gateway);
    await tester.pumpAndSettle();
    expect(find.byType(AppShell), findsOneWidget);
    final appFinder = find.byType(MaterialApp);
    expect(tester.widget<MaterialApp>(appFinder).title, '1t-code');

    await controller.setThemeMode(AppThemeMode.dark);
    await tester.pumpAndSettle();
    expect(tester.widget<MaterialApp>(appFinder).themeMode, ThemeMode.dark);
    final shellContext = tester.element(find.byType(AppShell));
    expect(Theme.of(shellContext).brightness, Brightness.dark);
    expect(gateway.calls, contains('saveTheme:dark'));

    await controller.setLanguage(AppLanguage.zh);
    await tester.pumpAndSettle();
    expect(tester.widget<MaterialApp>(appFinder).locale, const Locale('zh'));
    expect(gateway.calls, contains('saveLanguage:zh'));

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await _pressCtrl(tester, LogicalKeyboardKey.comma);
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(controller.nav, AppNav.settings);
    await _teardown(tester);
  });

  testWidgets('暗色设置与高对比/禁用动画模式应用对应主题', (tester) async {
    final darkGateway = FakeEngineGateway(
      settings: EventFixtures.defaultSettings(theme: AppThemeMode.dark),
    );
    final controller = await _pumpOneT(tester, darkGateway);
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(AppShell))).brightness,
      Brightness.dark,
    );
    await controller.setThemeMode(AppThemeMode.light);
    await _teardown(tester);

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(
          highContrast: true,
          disableAnimations: true,
        );
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final hcGateway = FakeEngineGateway();
    await _pumpOneT(tester, hcGateway);
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(AppShell));
    expect(MediaQuery.highContrastOf(context), isTrue);
    expect(MediaQuery.disableAnimationsOf(context), isTrue);
    final tokens = Theme.of(context).extension<AppTokens>();
    expect(tokens, isNotNull);
    expect(tokens!.focusRing, AppTokens.highContrastLight.focusRing);
    expect(tokens.bg, AppTokens.highContrastLight.bg);
    expect(Theme.of(context).brightness, Brightness.light);
    await _teardown(tester);
  });

  testWidgets('MaterialApp 注册中英文本地化委托，中文 locale 与日期格式生效', (tester) async {
    final gateway = FakeEngineGateway();
    final controller = await _pumpOneT(tester, gateway);
    await tester.pumpAndSettle();
    final appFinder = find.byType(MaterialApp);
    final app = tester.widget<MaterialApp>(appFinder);
    expect(
      app.supportedLocales,
      containsAll([const Locale('zh'), const Locale('en')]),
    );
    expect(app.localizationsDelegates, isNotNull);
    expect(app.localizationsDelegates!.length, greaterThanOrEqualTo(3));

    await controller.setLanguage(AppLanguage.zh);
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(AppShell));
    expect(Localizations.localeOf(context), const Locale('zh'));
    final recent = DateTime.now().subtract(const Duration(seconds: 5));
    expect(
      formatRelativeTime(recent, now: DateTime.now(), language: 'zh'),
      '刚刚',
    );
    expect(
      formatRelativeTime(recent, now: DateTime.now(), language: 'en'),
      'just now',
    );
    final old = DateTime(2026, 1, 2, 9, 5);
    expect(formatAbsoluteTime(old, language: 'zh'), '2026-01-02 09:05');
    expect(formatAbsoluteTime(old, language: 'en'), 'Jan 2, 2026 09:05');
    await _teardown(tester);
  });
}
