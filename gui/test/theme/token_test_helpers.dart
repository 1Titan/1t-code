import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

/// `#rrggbb` of the color's RGB channels (alpha ignored).
String hexOf(Color color) {
  final rgb = color.toARGB32() & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0')}';
}

/// 8-bit alpha channel of the color.
int alphaOf(Color color) => (color.toARGB32() >> 24) & 0xFF;

/// All 77 semantic color fields exposed by [AppTokens].
Map<String, Color> semanticColors(AppTokens t) => {
  'bg': t.bg,
  'canvas': t.canvas,
  'sidebar': t.sidebar,
  'sidebarText': t.sidebarText,
  'sidebarTextMuted': t.sidebarTextMuted,
  'sidebarActive': t.sidebarActive,
  'surface': t.surface,
  'surfaceRaised': t.surfaceRaised,
  'panel': t.panel,
  'panelHeader': t.panelHeader,
  'text': t.text,
  'textMuted': t.textMuted,
  'textDisabled': t.textDisabled,
  'textInverse': t.textInverse,
  'bgDisabled': t.bgDisabled,
  'border': t.border,
  'borderHairline': t.borderHairline,
  'borderSubtle': t.borderSubtle,
  'divider': t.divider,
  'focusRing': t.focusRing,
  'selection': t.selection,
  'toolbarBg': t.toolbarBg,
  'inputBg': t.inputBg,
  'inputBorder': t.inputBorder,
  'inputBorderFocus': t.inputBorderFocus,
  'codeInlineBg': t.codeInlineBg,
  'primary': t.primary,
  'primaryHover': t.primaryHover,
  'primaryActive': t.primaryActive,
  'primaryOn': t.primaryOn,
  'primarySubtle': t.primarySubtle,
  'rowHover': t.rowHover,
  'rowSelected': t.rowSelected,
  'chatUserBubble': t.chatUserBubble,
  'chatUserText': t.chatUserText,
  'chatAssistantSurface': t.chatAssistantSurface,
  'bubbleAssist': t.bubbleAssist,
  'codeBackground': t.codeBackground,
  'codeBorder': t.codeBorder,
  'heroSurface': t.heroSurface,
  'stepInactive': t.stepInactive,
  'success': t.success,
  'successHover': t.successHover,
  'successActive': t.successActive,
  'successSubtle': t.successSubtle,
  'successText': t.successText,
  'successOn': t.successOn,
  'warning': t.warning,
  'warningHover': t.warningHover,
  'warningActive': t.warningActive,
  'warningSubtle': t.warningSubtle,
  'warningText': t.warningText,
  'warningOn': t.warningOn,
  'danger': t.danger,
  'dangerHover': t.dangerHover,
  'dangerActive': t.dangerActive,
  'dangerSubtle': t.dangerSubtle,
  'dangerText': t.dangerText,
  'dangerOn': t.dangerOn,
  'info': t.info,
  'infoHover': t.infoHover,
  'infoActive': t.infoActive,
  'infoSubtle': t.infoSubtle,
  'infoText': t.infoText,
  'infoOn': t.infoOn,
  'badgeNeutralBg': t.badgeNeutralBg,
  'badgeNeutralText': t.badgeNeutralText,
  'kbdBg': t.kbdBg,
  'kbdBorder': t.kbdBorder,
  'scrollbarThumb': t.scrollbarThumb,
  'scrollbarThumbHover': t.scrollbarThumbHover,
  'overlay': t.overlay,
  'overlayHover': t.overlayHover,
  'overlayActive': t.overlayActive,
  'scrim': t.scrim,
  'borderOverlay': t.borderOverlay,
  'transparent': t.transparent,
};

/// Semantic tokens whose alpha is < 1 / transparent and therefore skipped by
/// the high-contrast "must come from primitive ramp" check.
const alphaFields = [
  'overlay',
  'overlayHover',
  'overlayActive',
  'rowHover',
  'scrim',
  'borderOverlay',
  'transparent',
];

/// One opaque hex row parsed from tokens.md.
class TokenRow {
  const TokenRow(this.name, this.light, this.dark);

  final String name;
  final String light;
  final String dark;
}

/// Parses `| \`name\` | \`#hex\` | \`#hex\` |` rows from tokens.md.
List<TokenRow> parseTokenTable() {
  final source = File('docs/design/tokens.md').readAsStringSync();
  final row = RegExp(
    r'^\|\s*`([A-Za-z]+)`(?:（新）)?\s*\|\s*`(#[0-9a-f]{6})`\s*\|\s*`(#[0-9a-f]{6})`\s*\|',
    multiLine: true,
  );
  final byName = <String, TokenRow>{};
  for (final m in row.allMatches(source)) {
    final name = m.group(1)!;
    byName.putIfAbsent(name, () => TokenRow(name, m.group(2)!, m.group(3)!));
  }
  return byName.values.toList();
}

/// Every hex literal mentioned in tokens.md (used as the primitive ramp set).
Set<String> primitiveHexes() {
  final source = File('docs/design/tokens.md').readAsStringSync();
  return RegExp(r'#[0-9a-fA-F]{6}')
      .allMatches(source)
      .map((m) => m.group(0)!.toLowerCase())
      .toSet();
}
