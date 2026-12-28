import 'package:material_ui/material_ui.dart';

import '../../domain/domain.dart';
import 'app_tokens.dart';

part 'app_theme_buttons.dart';
part 'app_theme_controls.dart';
part 'app_theme_surfaces.dart';

/// Primary UI font (first entry of [AppTokens.fontSans]).
const String _fontFamily = 'Segoe UI Variable Display';

/// Fallback stack after the primary font (includes Chinese Microsoft YaHei UI).
final List<String> _fontFallback = AppTokens.fontSans.sublist(1);

/// Builds Material 3 [ThemeData] from [AppTokens].
///
/// Every color, radius, spacing and duration comes from the token set; no
/// color literal lives in this file. High contrast variants add stronger
/// borders (2px, focus 3px) and drop shadows in favor of outlines.
abstract final class AppTheme {
  static ThemeData light() => _build(AppTokens.light, Brightness.light, false);

  static ThemeData dark() => _build(AppTokens.dark, Brightness.dark, false);

  static ThemeData highContrastLight() =>
      _build(AppTokens.highContrastLight, Brightness.light, true);

  static ThemeData highContrastDark() =>
      _build(AppTokens.highContrastDark, Brightness.dark, true);

  static ThemeData themeFor(
    AppThemeMode mode,
    Brightness brightness, {
    bool highContrast = false,
  }) {
    switch (mode) {
      case AppThemeMode.light:
        return highContrast ? highContrastLight() : light();
      case AppThemeMode.dark:
        return highContrast ? highContrastDark() : dark();
      case AppThemeMode.system:
        final useDark = brightness == Brightness.dark;
        if (highContrast) {
          return useDark ? highContrastDark() : highContrastLight();
        }
        return useDark ? dark() : light();
    }
  }

  static ThemeData _build(
    AppTokens t,
    Brightness brightness,
    bool highContrast,
  ) {
    final base = _baseTheme(t, brightness);
    final buttons = _withButtonThemes(base, t, highContrast);
    final surfaces = _withSurfaceThemes(buttons, t, highContrast, brightness);
    return _withControlThemes(surfaces, t, highContrast);
  }

  static ThemeData _baseTheme(AppTokens t, Brightness brightness) {
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: _fontFamily,
      fontFamilyFallback: _fontFallback,
      colorScheme: _colorScheme(t, brightness),
      textTheme: _textTheme(t),
      extensions: [t],
      scaffoldBackgroundColor: t.canvas,
      canvasColor: t.canvas,
      cardColor: t.surface,
      dividerColor: t.borderSubtle,
      disabledColor: t.textDisabled,
      hintColor: t.textMuted,
      focusColor: t.focusRing,
      hoverColor: t.overlayHover,
      highlightColor: t.overlayActive,
      splashColor: t.overlayHover,
      shadowColor: t.shadowMd.color,
      iconTheme: IconThemeData(color: t.text, size: t.iconMd),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.standard,
    );
  }

  static ThemeData _withButtonThemes(
    ThemeData base,
    AppTokens t,
    bool highContrast,
  ) {
    return base.copyWith(
      filledButtonTheme: FilledButtonThemeData(
        style: _filledButtonStyle(t, highContrast),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: _filledButtonStyle(t, highContrast),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: _outlinedButtonStyle(t, highContrast),
      ),
      textButtonTheme: TextButtonThemeData(
        style: _textButtonStyle(t, highContrast),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: _iconButtonStyle(t, highContrast),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: _segmentedButtonStyle(t, highContrast),
      ),
      inputDecorationTheme: _inputTheme(t, highContrast),
      textSelectionTheme: _textSelectionTheme(t),
    );
  }

  static ThemeData _withSurfaceThemes(
    ThemeData base,
    AppTokens t,
    bool highContrast,
    Brightness brightness,
  ) {
    return base.copyWith(
      dialogTheme: _dialogTheme(t, highContrast),
      cardTheme: _cardTheme(t, highContrast),
      popupMenuTheme: _popupMenuTheme(t, highContrast),
      menuTheme: _menuTheme(t, highContrast),
      snackBarTheme: _snackBarTheme(t, highContrast),
      tooltipTheme: _tooltipTheme(t, highContrast),
      chipTheme: _chipTheme(t, highContrast, brightness),
      listTileTheme: _listTileTheme(t),
      dividerTheme: _dividerTheme(t, highContrast),
      scrollbarTheme: _scrollbarTheme(t, highContrast),
      progressIndicatorTheme: _progressTheme(t),
    );
  }

  static ThemeData _withControlThemes(
    ThemeData base,
    AppTokens t,
    bool highContrast,
  ) {
    return base.copyWith(
      checkboxTheme: _checkboxTheme(t, highContrast),
      radioTheme: _radioTheme(t, highContrast),
      switchTheme: _switchTheme(t, highContrast),
      tabBarTheme: _tabBarTheme(t, highContrast),
      navigationRailTheme: _navRailTheme(t),
      navigationDrawerTheme: _navDrawerTheme(t),
      navigationBarTheme: _navBarTheme(t),
    );
  }

  static ColorScheme _colorScheme(AppTokens t, Brightness brightness) {
    return ColorScheme(
      brightness: brightness,
      primary: t.primary,
      onPrimary: t.primaryOn,
      primaryContainer: t.primarySubtle,
      onPrimaryContainer: t.text,
      secondary: t.primary,
      onSecondary: t.primaryOn,
      secondaryContainer: t.primarySubtle,
      onSecondaryContainer: t.text,
      tertiary: t.info,
      onTertiary: t.infoOn,
      tertiaryContainer: t.infoSubtle,
      onTertiaryContainer: t.infoText,
      error: t.danger,
      onError: t.dangerOn,
      errorContainer: t.dangerSubtle,
      onErrorContainer: t.dangerText,
      surface: t.surface,
      onSurface: t.text,
      onSurfaceVariant: t.textMuted,
      surfaceDim: t.canvas,
      surfaceBright: t.surfaceRaised,
      surfaceContainerLowest: t.canvas,
      surfaceContainerLow: t.surface,
      surfaceContainer: t.surface,
      surfaceContainerHigh: t.surfaceRaised,
      surfaceContainerHighest: t.surfaceRaised,
      outline: t.border,
      outlineVariant: t.borderHairline,
      shadow: t.shadowMd.color,
      scrim: t.overlay,
      inverseSurface: t.text,
      onInverseSurface: t.textInverse,
      inversePrimary: t.primary,
      surfaceTint: t.surface,
    );
  }

  static TextTheme _textTheme(AppTokens t) {
    return TextTheme(
      displayLarge: _displayStyle(t),
      displayMedium: _style(
        t,
        size: t.text2xl,
        weight: t.weightSemibold,
        lineHeight: t.lineHeight2xl,
        letterSpacing: -0.6,
      ),
      displaySmall: _titleStyle(t),
      headlineLarge: _titleStyle(t),
      headlineMedium: _sectionStyle(t),
      headlineSmall: _sectionStyle(t),
      titleLarge: _titleStyle(t),
      titleMedium: _sectionStyle(t),
      titleSmall: _bodyStrongStyle(t),
      bodyLarge: _bodyStyle(t),
      bodyMedium: _bodyStyle(t),
      bodySmall: _smallStyle(t),
      labelLarge: _bodyStrongStyle(t),
      labelMedium: _labelStyle(t),
      labelSmall: _metaStyle(t),
    );
  }
}

TextStyle _style(
  AppTokens t, {
  required double size,
  required FontWeight weight,
  required double lineHeight,
  double letterSpacing = 0,
  Color? color,
  String fontFamily = _fontFamily,
}) {
  return TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: _fontFallback,
    fontSize: size,
    fontWeight: weight,
    height: lineHeight / size,
    letterSpacing: letterSpacing,
    color: color ?? t.text,
  );
}

/// display 30/38 w700 ls -0.6 (typography.display).
TextStyle _displayStyle(AppTokens t) => _style(
  t,
  size: t.text2xl,
  weight: t.weightBold,
  lineHeight: t.lineHeight2xl,
  letterSpacing: -0.6,
);

/// title 20/28 w600 ls -0.2 (typography.title).
TextStyle _titleStyle(AppTokens t) => _style(
  t,
  size: t.textXl,
  weight: t.weightSemibold,
  lineHeight: t.lineHeightXl,
  letterSpacing: -0.2,
);

/// section 15/22 w600 (typography.section).
TextStyle _sectionStyle(AppTokens t) => _style(
  t,
  size: t.textLg,
  weight: t.weightSemibold,
  lineHeight: t.lineHeightLg,
);

/// body 14/22 w400 (typography.body).
TextStyle _bodyStyle(AppTokens t) => _style(
  t,
  size: t.textMd,
  weight: t.weightRegular,
  lineHeight: t.lineHeightMd,
);

/// bodyStrong 14/22 w600 (typography.bodyStrong).
TextStyle _bodyStrongStyle(AppTokens t) => _style(
  t,
  size: t.textMd,
  weight: t.weightSemibold,
  lineHeight: t.lineHeightMd,
);

/// label 14/20 w600 (typography.label).
TextStyle _labelStyle(AppTokens t) => _style(
  t,
  size: t.textMd,
  weight: t.weightSemibold,
  lineHeight: t.lineHeightSm,
);

/// meta 12/17 w500 (typography.meta).
TextStyle _metaStyle(AppTokens t) => _style(
  t,
  size: t.textXs,
  weight: t.weightMedium,
  lineHeight: t.lineHeightXs,
);

/// Compact small body 12/17 w400.
TextStyle _smallStyle(AppTokens t) => _style(
  t,
  size: t.textXs,
  weight: t.weightRegular,
  lineHeight: t.lineHeightXs,
);

Color _clear(AppTokens t) => t.surface.withValues(alpha: 0);
