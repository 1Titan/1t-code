import 'package:material_ui/material_ui.dart';

part 'app_tokens_themes.dart';

/// Semantic design tokens for the 1t-code desktop GUI (Studio Ink v2).
///
/// This library is the single place that holds final color values. Component
/// and feature code reads tokens through `context.tokens` and never references
/// raw primitives or hex literals. Values follow `gui/docs/design/tokens.md`.
@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    required this.bg,
    required this.canvas,
    required this.sidebar,
    required this.sidebarText,
    required this.sidebarTextMuted,
    required this.sidebarActive,
    required this.surface,
    required this.surfaceRaised,
    required this.text,
    required this.textMuted,
    required this.textDisabled,
    required this.textInverse,
    required this.bgDisabled,
    required this.border,
    required this.borderHairline,
    required this.borderSubtle,
    required this.focusRing,
    required this.selection,
    required this.primary,
    required this.primaryHover,
    required this.primaryActive,
    required this.primaryOn,
    required this.primarySubtle,
    required this.success,
    required this.successHover,
    required this.successActive,
    required this.successSubtle,
    required this.successText,
    required this.successOn,
    required this.warning,
    required this.warningHover,
    required this.warningActive,
    required this.warningSubtle,
    required this.warningText,
    required this.warningOn,
    required this.danger,
    required this.dangerHover,
    required this.dangerActive,
    required this.dangerSubtle,
    required this.dangerText,
    required this.dangerOn,
    required this.info,
    required this.infoHover,
    required this.infoActive,
    required this.infoSubtle,
    required this.infoText,
    required this.infoOn,
    required this.overlay,
    required this.overlayHover,
    required this.overlayActive,
    required this.chatUserBubble,
    required this.chatUserText,
    required this.chatAssistantSurface,
    required this.codeBackground,
    required this.codeBorder,
    required this.heroSurface,
    required this.stepInactive,
    required this.shadowSm,
    required this.shadowMd,
    required this.shadowLg,
  });

  final Color bg;

  /// v2 page canvas (= [bg]); keep `bg` for legacy callers.
  final Color canvas;

  /// v2 left sidebar background.
  final Color sidebar;
  final Color sidebarText;
  final Color sidebarTextMuted;
  final Color sidebarActive;

  final Color surface;
  final Color surfaceRaised;
  final Color text;
  final Color textMuted;
  final Color textDisabled;
  final Color textInverse;
  final Color bgDisabled;

  /// Interactive control border (>=3:1).
  final Color border;

  /// v2 1px decorative panel / card / dialog hairline.
  final Color borderHairline;
  final Color borderSubtle;
  final Color focusRing;
  final Color selection;
  final Color primary;
  final Color primaryHover;
  final Color primaryActive;
  final Color primaryOn;
  final Color primarySubtle;
  final Color success;
  final Color successHover;
  final Color successActive;
  final Color successSubtle;
  final Color successText;
  final Color successOn;
  final Color warning;
  final Color warningHover;
  final Color warningActive;
  final Color warningSubtle;
  final Color warningText;
  final Color warningOn;
  final Color danger;
  final Color dangerHover;
  final Color dangerActive;
  final Color dangerSubtle;
  final Color dangerText;
  final Color dangerOn;
  final Color info;
  final Color infoHover;
  final Color infoActive;
  final Color infoSubtle;
  final Color infoText;
  final Color infoOn;
  final Color overlay;
  final Color overlayHover;
  final Color overlayActive;
  final Color chatUserBubble;
  final Color chatUserText;
  final Color chatAssistantSurface;
  final Color codeBackground;
  final Color codeBorder;
  final Color heroSurface;
  final Color stepInactive;
  final BoxShadow shadowSm;
  final BoxShadow shadowMd;
  final BoxShadow shadowLg;

  /// State aliases from `a11y-i18n.md` §2 mapped onto semantic tokens.
  Color get primaryWeak => primarySubtle;
  Color get dangerWeak => dangerSubtle;
  Color get disabledBg => bgDisabled;
  Color get disabledText => textDisabled;
  Color get surfaceHover => overlayHover;
  Color get surfaceActive => overlayActive;
  Color get borderStrong => border;

  /// Font family stacks (v2: Segoe UI Variable Display, Chinese fallback
  /// Microsoft YaHei UI; mono Cascadia Code / Consolas).
  static const List<String> fontSans = [
    'Segoe UI Variable Display',
    'Segoe UI',
    'Microsoft YaHei UI',
  ];
  static const List<String> fontMono = [
    'Cascadia Code',
    'Consolas',
    'Microsoft YaHei UI',
  ];

  double get space1 => 4;
  double get space2 => 8;
  double get space3 => 12;
  double get space4 => 16;
  double get space5 => 20;
  double get space6 => 24;
  double get space7 => 28;
  double get space8 => 32;
  double get space9 => 36;
  double get space10 => 40;
  double get space11 => 44;
  double get space12 => 48;
  double get space13 => 52;
  double get space14 => 56;

  double get radiusSm => 8;
  double get radiusMd => 14;
  double get radiusLg => 20;
  double get radiusFull => 9999;

  /// Semantic type scale sizes (tokens.md §4.4).
  double get textMeta => 12;
  double get textCode => 13;
  double get textBody => 14;
  double get textSection => 15;
  double get textTitle => 20;
  double get textDisplay => 30;

  /// Legacy size aliases mapped onto the v2 scale.
  double get textXs => 12;
  double get textSm => 13;
  double get textMd => 14;
  double get textLg => 15;
  double get textXl => 20;
  double get text2xl => 30;
  double get text3xl => 36;

  /// Line heights paired with the v2 type scale.
  double get lineHeightXs => 17;
  double get lineHeightSm => 20;
  double get lineHeightMd => 22;
  double get lineHeightLg => 22;
  double get lineHeightXl => 28;
  double get lineHeight2xl => 38;
  double get lineHeight3xl => 44;

  double get leadingTight => 1.27;
  double get leadingCompact => 1.40;
  double get leadingDense => 1.42;
  double get leadingSnug => 1.47;
  double get leadingCode => 1.54;
  double get leadingNormal => 1.57;
  double get leadingRelaxed => 1.70;

  FontWeight get weightRegular => FontWeight.w400;
  FontWeight get weightMedium => FontWeight.w500;
  FontWeight get weightSemibold => FontWeight.w600;
  FontWeight get weightBold => FontWeight.w700;

  double get focusRingWidth => 2;
  double get focusRingOffset => 2;

  Duration get durationFast => const Duration(milliseconds: 150);
  Duration get durationBase => const Duration(milliseconds: 200);
  Duration get durationSlow => const Duration(milliseconds: 300);

  Cubic get easeStandard => const Cubic(0.2, 0, 0, 1);
  Cubic get easeEmphasized => const Cubic(0.05, 0.7, 0.1, 1);

  double get breakpointSm => 600;
  double get breakpointMd => 900;
  double get breakpointLg => 1200;
  double get breakpointXl => 1600;

  double get controlSm => 32;
  double get controlMd => 40;
  double get controlLg => 48;

  double get iconSm => 16;
  double get iconMd => 20;
  double get iconLg => 24;

  double get zBase => 0;
  double get zDropdown => 1000;
  double get zSticky => 1100;
  double get zModal => 1300;
  double get zToast => 1400;

  static const AppTokens light = _lightTokens;
  static const AppTokens dark = _darkTokens;
  static const AppTokens highContrastLight = _highContrastLightTokens;
  static const AppTokens highContrastDark = _highContrastDarkTokens;

  @override
  AppTokens copyWith({
    Color? bg,
    Color? canvas,
    Color? sidebar,
    Color? sidebarText,
    Color? sidebarTextMuted,
    Color? sidebarActive,
    Color? surface,
    Color? surfaceRaised,
    Color? text,
    Color? textMuted,
    Color? textDisabled,
    Color? textInverse,
    Color? bgDisabled,
    Color? border,
    Color? borderHairline,
    Color? borderSubtle,
    Color? focusRing,
    Color? selection,
    Color? primary,
    Color? primaryHover,
    Color? primaryActive,
    Color? primaryOn,
    Color? primarySubtle,
    Color? success,
    Color? successHover,
    Color? successActive,
    Color? successSubtle,
    Color? successText,
    Color? successOn,
    Color? warning,
    Color? warningHover,
    Color? warningActive,
    Color? warningSubtle,
    Color? warningText,
    Color? warningOn,
    Color? danger,
    Color? dangerHover,
    Color? dangerActive,
    Color? dangerSubtle,
    Color? dangerText,
    Color? dangerOn,
    Color? info,
    Color? infoHover,
    Color? infoActive,
    Color? infoSubtle,
    Color? infoText,
    Color? infoOn,
    Color? overlay,
    Color? overlayHover,
    Color? overlayActive,
    Color? chatUserBubble,
    Color? chatUserText,
    Color? chatAssistantSurface,
    Color? codeBackground,
    Color? codeBorder,
    Color? heroSurface,
    Color? stepInactive,
    BoxShadow? shadowSm,
    BoxShadow? shadowMd,
    BoxShadow? shadowLg,
  }) {
    return AppTokens(
      bg: bg ?? this.bg,
      canvas: canvas ?? this.canvas,
      sidebar: sidebar ?? this.sidebar,
      sidebarText: sidebarText ?? this.sidebarText,
      sidebarTextMuted: sidebarTextMuted ?? this.sidebarTextMuted,
      sidebarActive: sidebarActive ?? this.sidebarActive,
      surface: surface ?? this.surface,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      text: text ?? this.text,
      textMuted: textMuted ?? this.textMuted,
      textDisabled: textDisabled ?? this.textDisabled,
      textInverse: textInverse ?? this.textInverse,
      bgDisabled: bgDisabled ?? this.bgDisabled,
      border: border ?? this.border,
      borderHairline: borderHairline ?? this.borderHairline,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      focusRing: focusRing ?? this.focusRing,
      selection: selection ?? this.selection,
      primary: primary ?? this.primary,
      primaryHover: primaryHover ?? this.primaryHover,
      primaryActive: primaryActive ?? this.primaryActive,
      primaryOn: primaryOn ?? this.primaryOn,
      primarySubtle: primarySubtle ?? this.primarySubtle,
      success: success ?? this.success,
      successHover: successHover ?? this.successHover,
      successActive: successActive ?? this.successActive,
      successSubtle: successSubtle ?? this.successSubtle,
      successText: successText ?? this.successText,
      successOn: successOn ?? this.successOn,
      warning: warning ?? this.warning,
      warningHover: warningHover ?? this.warningHover,
      warningActive: warningActive ?? this.warningActive,
      warningSubtle: warningSubtle ?? this.warningSubtle,
      warningText: warningText ?? this.warningText,
      warningOn: warningOn ?? this.warningOn,
      danger: danger ?? this.danger,
      dangerHover: dangerHover ?? this.dangerHover,
      dangerActive: dangerActive ?? this.dangerActive,
      dangerSubtle: dangerSubtle ?? this.dangerSubtle,
      dangerText: dangerText ?? this.dangerText,
      dangerOn: dangerOn ?? this.dangerOn,
      info: info ?? this.info,
      infoHover: infoHover ?? this.infoHover,
      infoActive: infoActive ?? this.infoActive,
      infoSubtle: infoSubtle ?? this.infoSubtle,
      infoText: infoText ?? this.infoText,
      infoOn: infoOn ?? this.infoOn,
      overlay: overlay ?? this.overlay,
      overlayHover: overlayHover ?? this.overlayHover,
      overlayActive: overlayActive ?? this.overlayActive,
      chatUserBubble: chatUserBubble ?? this.chatUserBubble,
      chatUserText: chatUserText ?? this.chatUserText,
      chatAssistantSurface: chatAssistantSurface ?? this.chatAssistantSurface,
      codeBackground: codeBackground ?? this.codeBackground,
      codeBorder: codeBorder ?? this.codeBorder,
      heroSurface: heroSurface ?? this.heroSurface,
      stepInactive: stepInactive ?? this.stepInactive,
      shadowSm: shadowSm ?? this.shadowSm,
      shadowMd: shadowMd ?? this.shadowMd,
      shadowLg: shadowLg ?? this.shadowLg,
    );
  }

  @override
  AppTokens lerp(covariant AppTokens? other, double t) {
    if (other == null) {
      return this;
    }
    return _lerpColors(this, other, t).copyWith(
      shadowSm: _lerpShadow(shadowSm, other.shadowSm, t),
      shadowMd: _lerpShadow(shadowMd, other.shadowMd, t),
      shadowLg: _lerpShadow(shadowLg, other.shadowLg, t),
    );
  }
}

Color _lerpColor(Color a, Color b, double t) => Color.lerp(a, b, t)!;

BoxShadow _lerpShadow(BoxShadow a, BoxShadow b, double t) =>
    BoxShadow.lerp(a, b, t)!;

AppTokens _lerpColors(AppTokens a, AppTokens b, double t) {
  Color l(Color x, Color y) => _lerpColor(x, y, t);
  return a.copyWith(
    bg: l(a.bg, b.bg),
    canvas: l(a.canvas, b.canvas),
    sidebar: l(a.sidebar, b.sidebar),
    sidebarText: l(a.sidebarText, b.sidebarText),
    sidebarTextMuted: l(a.sidebarTextMuted, b.sidebarTextMuted),
    sidebarActive: l(a.sidebarActive, b.sidebarActive),
    surface: l(a.surface, b.surface),
    surfaceRaised: l(a.surfaceRaised, b.surfaceRaised),
    text: l(a.text, b.text),
    textMuted: l(a.textMuted, b.textMuted),
    textDisabled: l(a.textDisabled, b.textDisabled),
    textInverse: l(a.textInverse, b.textInverse),
    bgDisabled: l(a.bgDisabled, b.bgDisabled),
    border: l(a.border, b.border),
    borderHairline: l(a.borderHairline, b.borderHairline),
    borderSubtle: l(a.borderSubtle, b.borderSubtle),
    focusRing: l(a.focusRing, b.focusRing),
    selection: l(a.selection, b.selection),
    primary: l(a.primary, b.primary),
    primaryHover: l(a.primaryHover, b.primaryHover),
    primaryActive: l(a.primaryActive, b.primaryActive),
    primaryOn: l(a.primaryOn, b.primaryOn),
    primarySubtle: l(a.primarySubtle, b.primarySubtle),
    success: l(a.success, b.success),
    successHover: l(a.successHover, b.successHover),
    successActive: l(a.successActive, b.successActive),
    successSubtle: l(a.successSubtle, b.successSubtle),
    successText: l(a.successText, b.successText),
    successOn: l(a.successOn, b.successOn),
    warning: l(a.warning, b.warning),
    warningHover: l(a.warningHover, b.warningHover),
    warningActive: l(a.warningActive, b.warningActive),
    warningSubtle: l(a.warningSubtle, b.warningSubtle),
    warningText: l(a.warningText, b.warningText),
    warningOn: l(a.warningOn, b.warningOn),
    danger: l(a.danger, b.danger),
    dangerHover: l(a.dangerHover, b.dangerHover),
    dangerActive: l(a.dangerActive, b.dangerActive),
    dangerSubtle: l(a.dangerSubtle, b.dangerSubtle),
    dangerText: l(a.dangerText, b.dangerText),
    dangerOn: l(a.dangerOn, b.dangerOn),
    info: l(a.info, b.info),
    infoHover: l(a.infoHover, b.infoHover),
    infoActive: l(a.infoActive, b.infoActive),
    infoSubtle: l(a.infoSubtle, b.infoSubtle),
    infoText: l(a.infoText, b.infoText),
    infoOn: l(a.infoOn, b.infoOn),
    overlay: l(a.overlay, b.overlay),
    overlayHover: l(a.overlayHover, b.overlayHover),
    overlayActive: l(a.overlayActive, b.overlayActive),
    chatUserBubble: l(a.chatUserBubble, b.chatUserBubble),
    chatUserText: l(a.chatUserText, b.chatUserText),
    chatAssistantSurface: l(a.chatAssistantSurface, b.chatAssistantSurface),
    codeBackground: l(a.codeBackground, b.codeBackground),
    codeBorder: l(a.codeBorder, b.codeBorder),
    heroSurface: l(a.heroSurface, b.heroSurface),
    stepInactive: l(a.stepInactive, b.stepInactive),
  );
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
