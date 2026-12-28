import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

/// 包裹 `MaterialApp`（应用主题与中/英文参数）并泵出 [home]；
/// 同时把翻译器绑定为恒等映射，便于断言 i18n key。
Future<void> pumpApp(
  WidgetTester tester, {
  required Widget home,
  AppThemeMode themeMode = AppThemeMode.light,
  AppLanguage language = AppLanguage.zh,
}) async {
  bindTranslator((String key, {Map<String, String>? vars}) => key);
  final locale = language == AppLanguage.en
      ? const Locale('en')
      : const Locale('zh');
  final mode = switch (themeMode) {
    AppThemeMode.light => ThemeMode.light,
    AppThemeMode.dark => ThemeMode.dark,
    AppThemeMode.system => ThemeMode.system,
  };
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: mode,
      locale: locale,
      home: home,
    ),
  );
}
