part of 'app_tokens.dart';

/// Studio Ink v3 semantic color fields introduced in tokens.md §3.1.
///
/// Held in a nested value object so `AppTokens` keeps a manageable surface;
/// all 20 colors are exposed on `AppTokens` through forwarding getters.
@immutable
class AppTokensV3 {
  /// Creates the v3 semantic color group.
  const AppTokensV3({
    required this.panel,
    required this.panelHeader,
    required this.rowHover,
    required this.rowSelected,
    required this.bubbleAssist,
    required this.codeInlineBg,
    required this.divider,
    required this.scrim,
    required this.badgeNeutralBg,
    required this.badgeNeutralText,
    required this.kbdBg,
    required this.kbdBorder,
    required this.scrollbarThumb,
    required this.scrollbarThumbHover,
    required this.toolbarBg,
    required this.inputBg,
    required this.inputBorder,
    required this.inputBorderFocus,
    required this.borderOverlay,
    required this.transparent,
  });

  /// Flat panel surface (inspector / settings content).
  final Color panel;

  /// Panel header / toolbar tinted surface.
  final Color panelHeader;

  /// Row hover overlay (alias of overlayHover).
  final Color rowHover;

  /// Selected row background (alias of primarySubtle).
  final Color rowSelected;

  /// Deprecated assistant bubble background; not used in v3.
  final Color bubbleAssist;

  /// Inline code chip background.
  final Color codeInlineBg;

  /// 1px inner/group divider.
  final Color divider;

  /// Modal scrim (alias of overlay).
  final Color scrim;

  /// Neutral badge background.
  final Color badgeNeutralBg;

  /// Neutral badge text.
  final Color badgeNeutralText;

  /// Keycap background.
  final Color kbdBg;

  /// Keycap border (>=3:1).
  final Color kbdBorder;

  /// Scrollbar thumb default.
  final Color scrollbarThumb;

  /// Scrollbar thumb hover/drag.
  final Color scrollbarThumbHover;

  /// Top bar / toolbar background.
  final Color toolbarBg;

  /// Tonal input background.
  final Color inputBg;

  /// Input default border.
  final Color inputBorder;

  /// Input focused border / ring.
  final Color inputBorderFocus;

  /// Overlay border placeholder (transparent normally, hairline in HC).
  final Color borderOverlay;

  /// Fully transparent placeholder color.
  final Color transparent;

  /// Returns a copy with the given fields replaced.
  AppTokensV3 copyWith({
    Color? panel,
    Color? panelHeader,
    Color? rowHover,
    Color? rowSelected,
    Color? bubbleAssist,
    Color? codeInlineBg,
    Color? divider,
    Color? scrim,
    Color? badgeNeutralBg,
    Color? badgeNeutralText,
    Color? kbdBg,
    Color? kbdBorder,
    Color? scrollbarThumb,
    Color? scrollbarThumbHover,
    Color? toolbarBg,
    Color? inputBg,
    Color? inputBorder,
    Color? inputBorderFocus,
    Color? borderOverlay,
    Color? transparent,
  }) {
    return AppTokensV3(
      panel: panel ?? this.panel,
      panelHeader: panelHeader ?? this.panelHeader,
      rowHover: rowHover ?? this.rowHover,
      rowSelected: rowSelected ?? this.rowSelected,
      bubbleAssist: bubbleAssist ?? this.bubbleAssist,
      codeInlineBg: codeInlineBg ?? this.codeInlineBg,
      divider: divider ?? this.divider,
      scrim: scrim ?? this.scrim,
      badgeNeutralBg: badgeNeutralBg ?? this.badgeNeutralBg,
      badgeNeutralText: badgeNeutralText ?? this.badgeNeutralText,
      kbdBg: kbdBg ?? this.kbdBg,
      kbdBorder: kbdBorder ?? this.kbdBorder,
      scrollbarThumb: scrollbarThumb ?? this.scrollbarThumb,
      scrollbarThumbHover: scrollbarThumbHover ?? this.scrollbarThumbHover,
      toolbarBg: toolbarBg ?? this.toolbarBg,
      inputBg: inputBg ?? this.inputBg,
      inputBorder: inputBorder ?? this.inputBorder,
      inputBorderFocus: inputBorderFocus ?? this.inputBorderFocus,
      borderOverlay: borderOverlay ?? this.borderOverlay,
      transparent: transparent ?? this.transparent,
    );
  }

  /// Interpolates two v3 color groups.
  AppTokensV3 lerp(covariant AppTokensV3? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppTokensV3(
      panel: l(panel, other.panel),
      panelHeader: l(panelHeader, other.panelHeader),
      rowHover: l(rowHover, other.rowHover),
      rowSelected: l(rowSelected, other.rowSelected),
      bubbleAssist: l(bubbleAssist, other.bubbleAssist),
      codeInlineBg: l(codeInlineBg, other.codeInlineBg),
      divider: l(divider, other.divider),
      scrim: l(scrim, other.scrim),
      badgeNeutralBg: l(badgeNeutralBg, other.badgeNeutralBg),
      badgeNeutralText: l(badgeNeutralText, other.badgeNeutralText),
      kbdBg: l(kbdBg, other.kbdBg),
      kbdBorder: l(kbdBorder, other.kbdBorder),
      scrollbarThumb: l(scrollbarThumb, other.scrollbarThumb),
      scrollbarThumbHover: l(scrollbarThumbHover, other.scrollbarThumbHover),
      toolbarBg: l(toolbarBg, other.toolbarBg),
      inputBg: l(inputBg, other.inputBg),
      inputBorder: l(inputBorder, other.inputBorder),
      inputBorderFocus: l(inputBorderFocus, other.inputBorderFocus),
      borderOverlay: l(borderOverlay, other.borderOverlay),
      transparent: l(transparent, other.transparent),
    );
  }
}
