part of 'app_tokens.dart';

/// Motion, breakpoint and z-index scale getters for [AppTokens].
extension AppTokensMotion on AppTokens {
  /// Motion durations (150 / 200 / 300 ms).
  Duration get durationFast => const Duration(milliseconds: 150);
  Duration get durationBase => const Duration(milliseconds: 200);
  Duration get durationSlow => const Duration(milliseconds: 300);

  /// Easing curves.
  Cubic get easeStandard => const Cubic(0.2, 0, 0, 1);
  Cubic get easeEmphasized => const Cubic(0.05, 0.7, 0.1, 1);

  /// Window size-class breakpoints.
  double get breakpointSm => 600;
  double get breakpointMd => 900;
  double get breakpointLg => 1200;
  double get breakpointXl => 1600;

  /// Layer scale.
  double get zBase => 0;
  double get zDropdown => 1000;
  double get zSticky => 1100;
  double get zModal => 1300;
  double get zToast => 1400;
}

/// Reads the active [AppTokens] from the nearest [Theme].
extension AppTokensContext on BuildContext {
  AppTokens get tokens {
    final theme = Theme.of(this);
    return theme.extension<AppTokens>() ??
        (theme.brightness == Brightness.dark
            ? AppTokens.dark
            : AppTokens.light);
  }
}
