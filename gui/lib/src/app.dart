import 'package:material_ui/material_ui.dart';

import 'application/application.dart';
import 'domain/domain.dart';
import 'l10n.dart';
import 'ui/features/dialogs/onboarding_screen.dart';
import 'ui/features/settings/settings_page.dart';
import 'ui/features/shell/app_shell.dart';
import 'ui/shared/shared.dart';
import 'ui/theme/theme.dart';

/// 应用级依赖注入作用域：向子树提供 [AppController] 并随其通知重建依赖者。
class AppScope extends InheritedNotifier<AppController> {
  /// 创建作用域。
  const AppScope({
    super.key,
    required AppController controller,
    required super.child,
  }) : super(notifier: controller);

  /// 读取最近的作用域控制器；不存在时抛出断言。
  static AppController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope.of() requires an AppScope ancestor');
    return scope!.notifier!;
  }

  /// 读取最近的作用域控制器；不存在时返回 null。
  static AppController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()?.notifier;
}

/// 应用根组件：启动引导、主题/语言切换、首次引导与顶层路由。
class OneTApp extends StatefulWidget {
  /// 创建应用根组件。
  const OneTApp({
    super.key,
    required this.controller,
    this.appVersion = '0.3.0',
  });

  /// 应用控制器（由组合根构造并注入）。
  final AppController controller;

  /// 根包版本号（侧栏品牌行显示）。
  final String appVersion;

  @override
  State<OneTApp> createState() => _OneTAppState();
}

class _OneTAppState extends State<OneTApp> {
  @override
  void initState() {
    super.initState();
    widget.controller.initialize();
  }

  @override
  void dispose() {
    widget.controller.dispose();
    super.dispose();
  }

  ThemeMode _themeMode(AppThemeMode mode) => switch (mode) {
    AppThemeMode.system => ThemeMode.system,
    AppThemeMode.light => ThemeMode.light,
    AppThemeMode.dark => ThemeMode.dark,
  };

  Locale? _locale(AppLanguage language) => switch (language) {
    AppLanguage.system => null,
    AppLanguage.zh => const Locale('zh'),
    AppLanguage.en => const Locale('en'),
  };

  Future<void> _submitOnboarding(OnboardingDraft draft) async {
    final controller = widget.controller;
    final json = draft.toSettingsJson();
    final provider = json['provider'] as String? ?? draft.provider.name;
    await controller.saveSettings(
      GuiSettingsPatch(
        provider: provider,
        model: draft.model,
        baseUrl: draft.baseUrl,
        apiKeyEnv: draft.apiKeyEnv.isEmpty ? null : draft.apiKeyEnv,
      ),
    );
    final settingsError = controller.settingsError;
    if (settingsError != null) {
      throw StateError(settingsError);
    }
    if (draft.hasApiKey && draft.apiKeyEnv.isNotEmpty) {
      await controller.saveCredential(draft.apiKeyEnv, draft.apiKey);
    }
    await controller.completeOnboarding();
    final bootError = controller.bootError;
    if (bootError != null) throw StateError(bootError);
  }

  void _skipOnboarding() {
    widget.controller.completeOnboarding();
  }

  Widget _bootLoading() {
    return Scaffold(
      body: Center(
        child: LoadingState(label: tr('gui.shell.loading.workspace')),
      ),
    );
  }

  Widget _bootError(AppController controller) {
    final raw = controller.bootError ?? '';
    final message = raw.startsWith('gui.') ? tr(raw) : raw;
    return Scaffold(
      body: Center(
        child: ErrorState(
          title: tr('gui.app.bootError.title'),
          message: message,
          onRetry: controller.retryBootstrap,
          secondaryAction: AppButton(
            label: tr('gui.settings.title'),
            icon: Icons.settings_outlined,
            variant: AppButtonVariant.secondary,
            onPressed: () => controller.setNav(AppNav.settings),
          ),
        ),
      ),
    );
  }

  Widget _home(AppController controller) {
    if (controller.isBooting) return _bootLoading();
    if (controller.bootError != null) return _bootError(controller);
    if (controller.needsOnboarding) {
      return OnboardingScreen(
        onSubmit: _submitOnboarding,
        onSkip: _skipOnboarding,
        checkCredential: controller.credentialStatus,
      );
    }
    if (controller.nav == AppNav.settings) {
      return SettingsPage(controller: controller);
    }
    return AppShell(controller: controller, appVersion: widget.appVersion);
  }

  Widget _buildMaterialApp(AppController controller) {
    return MaterialApp(
      title: tr('gui.app.title'),
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: _themeMode(controller.themeMode),
      locale: _locale(controller.language),
      supportedLocales: const [Locale('zh'), Locale('en')],
      // Material 3 l10n delegates (SDK flutter_localizations + material_ui).
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        final content = child ?? const SizedBox.shrink();
        if (!media.highContrast) return content;
        final brightness = switch (controller.themeMode) {
          AppThemeMode.light => Brightness.light,
          AppThemeMode.dark => Brightness.dark,
          AppThemeMode.system => media.platformBrightness,
        };
        final theme = brightness == Brightness.dark
            ? AppTheme.highContrastDark()
            : AppTheme.highContrastLight();
        return Theme(data: theme, child: content);
      },
      home: _home(controller),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      controller: widget.controller,
      child: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) => _buildMaterialApp(widget.controller),
      ),
    );
  }
}
