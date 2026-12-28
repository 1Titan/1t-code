import 'package:material_ui/material_ui.dart';

part 'app_tokens_themes.dart';
part 'app_tokens_v3.dart';
part 'app_tokens_lerp.dart';
part 'app_tokens_motion.dart';

/// Semantic design tokens for the 1t-code desktop GUI (Studio Ink v3).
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
    required this.v3,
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

  /// 1px decorative panel / dialog hairline.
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
  final AppTokensV3 v3;
  final BoxShadow shadowSm;
  final BoxShadow shadowMd;
  final BoxShadow shadowLg;

  /// Studio Ink v3 semantic color group (20 fields from tokens.md §3.1).
  Color get panel => v3.panel;
  Color get panelHeader => v3.panelHeader;
  Color get rowHover => v3.rowHover;
  Color get rowSelected => v3.rowSelected;
  Color get bubbleAssist => v3.bubbleAssist;
  Color get codeInlineBg => v3.codeInlineBg;
  Color get divider => v3.divider;
  Color get scrim => v3.scrim;
  Color get badgeNeutralBg => v3.badgeNeutralBg;
  Color get badgeNeutralText => v3.badgeNeutralText;
  Color get kbdBg => v3.kbdBg;
  Color get kbdBorder => v3.kbdBorder;
  Color get scrollbarThumb => v3.scrollbarThumb;
  Color get scrollbarThumbHover => v3.scrollbarThumbHover;
  Color get toolbarBg => v3.toolbarBg;
  Color get inputBg => v3.inputBg;
  Color get inputBorder => v3.inputBorder;
  Color get inputBorderFocus => v3.inputBorderFocus;
  Color get borderOverlay => v3.borderOverlay;
  Color get transparent => v3.transparent;

  /// State aliases from `a11y-i18n.md` §2 mapped onto semantic tokens.
  Color get primaryWeak => primarySubtle;
  Color get dangerWeak => dangerSubtle;
  Color get disabledBg => bgDisabled;
  Color get disabledText => textDisabled;
  Color get surfaceHover => rowHover;
  Color get surfaceActive => overlayActive;
  Color get borderStrong => border;

  /// Font family stacks (tokens.md §4.4 v3).
  ///
  /// `fontFamily` only accepts a single family; always pair `.first` with
  /// `fontFamilyFallback: stack.sublist(1)`. `fontSans` is a legacy alias of
  /// [fontText].
  static const List<String> fontDisplay = [
    'Segoe UI Variable Display',
    'Segoe UI',
    'Microsoft YaHei UI',
  ];
  static const List<String> fontText = [
    'Segoe UI Variable Text',
    'Segoe UI',
    'Microsoft YaHei UI',
  ];
  static const List<String> fontSans = fontText;
  static const List<String> fontMono = [
    'Cascadia Code',
    'Consolas',
    'Microsoft YaHei UI',
  ];

  /// Fallback-only slices of the family stacks.
  static const List<String> fallbackDisplay = [
    'Segoe UI',
    'Microsoft YaHei UI',
  ];
  static const List<String> fallbackText = ['Segoe UI', 'Microsoft YaHei UI'];
  static const List<String> fallbackMono = ['Consolas', 'Microsoft YaHei UI'];

  /// Tabular figures for numeric UI (counters, durations, tokens, costs).
  static const List<FontFeature> tabularFeatures = [
    FontFeature.tabularFigures(),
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

  /// Radii: 6 / 10 / 14 / 20 / full (tokens.md §4.3 v3).
  double get radiusSm => 6;
  double get radiusMd => 10;
  double get radiusLg => 14;
  double get radiusXl => 20;
  double get radiusFull => 9999;

  /// Semantic type scale sizes (tokens.md §4.4 v3).
  double get textMicro => 11;
  double get textMeta => 12;
  double get textCode => 13;
  double get textBody => 14;
  double get textSection => 15;
  double get textTitle => 18;
  double get textDisplay => 26;

  /// Legacy size aliases mapped onto the v3 scale.
  double get textXs => 12;
  double get textSm => 13;
  double get textMd => 14;
  double get textLg => 15;
  double get textXl => 18;
  double get text2xl => 26;
  double get text3xl => 26;

  /// Semantic line heights paired with the v3 type scale.
  double get lineHeightMicro => 15;
  double get lineHeightMeta => 17;
  double get lineHeightCode => 20;
  double get lineHeightBody => 22;
  double get lineHeightSection => 22;
  double get lineHeightTitle => 26;
  double get lineHeightDisplay => 34;

  /// Legacy line heights mapped onto the v3 scale.
  double get lineHeightXs => 17;
  double get lineHeightSm => 20;
  double get lineHeightMd => 22;
  double get lineHeightLg => 22;
  double get lineHeightXl => 26;
  double get lineHeight2xl => 34;
  double get lineHeight3xl => 34;

  double get leadingTight => 1.31;
  double get leadingCompact => 1.44;
  double get leadingLabel => 1.43;
  double get leadingDense => 1.42;
  double get leadingMicro => 1.36;
  double get leadingSnug => 1.47;
  double get leadingCode => 1.54;
  double get leadingNormal => 1.57;
  double get leadingRelaxed => 1.70;

  FontWeight get weightRegular => FontWeight.w400;
  FontWeight get weightMedium => FontWeight.w500;
  FontWeight get weightSemibold => FontWeight.w600;

  /// Retained for compatibility; v3 UI titles cap at w600.
  FontWeight get weightBold => FontWeight.w700;

  double get focusRingWidth => 2;
  double get focusRingOffset => 2;

  double get controlSm => 28;
  double get controlMd => 32;
  double get controlLg => 40;
  double get rowCompact => 28;
  double get rowStandard => 36;
  double get rowComfortable => 48;
  double get hitMin => 40;
  double get kbdHeight => 18;
  double get contentMaxWidth => 760;

  double get iconSm => 16;
  double get iconMd => 20;
  double get iconLg => 24;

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
    AppTokensV3? v3,
    BoxShadow? shadowSm,
    BoxShadow? shadowMd,
    BoxShadow? shadowLg,
  }) {
    return _copyTokens(
      this,
      bg: bg,
      canvas: canvas,
      sidebar: sidebar,
      sidebarText: sidebarText,
      sidebarTextMuted: sidebarTextMuted,
      sidebarActive: sidebarActive,
      surface: surface,
      surfaceRaised: surfaceRaised,
      text: text,
      textMuted: textMuted,
      textDisabled: textDisabled,
      textInverse: textInverse,
      bgDisabled: bgDisabled,
      border: border,
      borderHairline: borderHairline,
      borderSubtle: borderSubtle,
      focusRing: focusRing,
      selection: selection,
      primary: primary,
      primaryHover: primaryHover,
      primaryActive: primaryActive,
      primaryOn: primaryOn,
      primarySubtle: primarySubtle,
      success: success,
      successHover: successHover,
      successActive: successActive,
      successSubtle: successSubtle,
      successText: successText,
      successOn: successOn,
      warning: warning,
      warningHover: warningHover,
      warningActive: warningActive,
      warningSubtle: warningSubtle,
      warningText: warningText,
      warningOn: warningOn,
      danger: danger,
      dangerHover: dangerHover,
      dangerActive: dangerActive,
      dangerSubtle: dangerSubtle,
      dangerText: dangerText,
      dangerOn: dangerOn,
      info: info,
      infoHover: infoHover,
      infoActive: infoActive,
      infoSubtle: infoSubtle,
      infoText: infoText,
      infoOn: infoOn,
      overlay: overlay,
      overlayHover: overlayHover,
      overlayActive: overlayActive,
      chatUserBubble: chatUserBubble,
      chatUserText: chatUserText,
      chatAssistantSurface: chatAssistantSurface,
      codeBackground: codeBackground,
      codeBorder: codeBorder,
      heroSurface: heroSurface,
      stepInactive: stepInactive,
      v3: v3,
      shadowSm: shadowSm,
      shadowMd: shadowMd,
      shadowLg: shadowLg,
    );
  }

  @override
  AppTokens lerp(covariant AppTokens? other, double t) {
    if (other == null) return this;
    return _lerpTokens(this, other, t);
  }
}
