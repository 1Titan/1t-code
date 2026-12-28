import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

/// WCAG 2.x relative luminance from sRGB channels.
double relativeLuminance(Color color) {
  final argb = color.toARGB32();
  double channel(int value) {
    final s = value / 255.0;
    return s <= 0.04045
        ? s / 12.92
        : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  }

  final r = channel((argb >> 16) & 0xFF);
  final g = channel((argb >> 8) & 0xFF);
  final b = channel(argb & 0xFF);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

/// WCAG 2.x contrast ratio between two opaque colors.
double contrastRatio(Color foreground, Color background) {
  final a = relativeLuminance(foreground);
  final b = relativeLuminance(background);
  final hi = math.max(a, b);
  final lo = math.min(a, b);
  return (hi + 0.05) / (lo + 0.05);
}

/// Alpha-composites [overlay] over the opaque [background].
Color compositeOver(Color overlay, Color background) =>
    Color.alphaBlend(overlay, background);

class _ThemeCase {
  const _ThemeCase(this.name, this.tokens, this.highContrast);

  final String name;
  final AppTokens tokens;
  final bool highContrast;
}

const _cases = [
  _ThemeCase('light', AppTokens.light, false),
  _ThemeCase('dark', AppTokens.dark, false),
  _ThemeCase('highContrastLight', AppTokens.highContrastLight, true),
  _ThemeCase('highContrastDark', AppTokens.highContrastDark, true),
];

void main() {
  group('WCAG contrast math', () {
    test('white on black is 21:1 and identical colors are 1:1', () {
      expect(
        contrastRatio(const Color(0xFFFFFFFF), const Color(0xFF000000)),
        closeTo(21.0, 0.01),
      );
      expect(
        contrastRatio(AppTokens.light.text, AppTokens.light.text),
        closeTo(1.0, 0.001),
      );
    });

    test('reference pairs match tokens.md v2 values', () {
      final t = AppTokens.light;
      expect(contrastRatio(t.text, t.surface), closeTo(17.85, 0.05));
      expect(contrastRatio(t.textMuted, t.canvas), closeTo(5.30, 0.05));
      expect(contrastRatio(t.primary, t.surface), closeTo(4.76, 0.05));
      expect(contrastRatio(t.primaryOn, t.primary), closeTo(4.76, 0.05));
      expect(
        contrastRatio(t.chatUserText, t.chatUserBubble),
        closeTo(15.72, 0.05),
      );
      final d = AppTokens.dark;
      expect(contrastRatio(d.text, d.canvas), closeTo(16.56, 0.05));
      expect(contrastRatio(d.textMuted, d.canvas), closeTo(8.74, 0.05));
      expect(contrastRatio(d.primaryOn, d.primary), closeTo(9.16, 0.05));
    });
  });

  for (final c in _cases) {
    final t = c.tokens;
    final bodyMin = c.highContrast ? 7.0 : 4.5;
    final nonTextMin = c.highContrast ? 4.5 : 3.0;

    group(c.name, () {
      final bodyPairs = <String, List<Color>>{
        'text/canvas': [t.text, t.canvas],
        'textMuted/canvas': [t.textMuted, t.canvas],
        'text/bg': [t.text, t.bg],
        'textMuted/bg': [t.textMuted, t.bg],
        'text/sidebar': [t.text, t.sidebar],
        'textMuted/sidebar': [t.textMuted, t.sidebar],
        'sidebarText/sidebar': [t.sidebarText, t.sidebar],
        'sidebarTextMuted/sidebar': [t.sidebarTextMuted, t.sidebar],
        'sidebarText/sidebarActive': [t.sidebarText, t.sidebarActive],
        'text/sidebarActive': [t.text, t.sidebarActive],
        'text/surface': [t.text, t.surface],
        'textMuted/surface': [t.textMuted, t.surface],
        'text/surfaceRaised': [t.text, t.surfaceRaised],
        'textMuted/surfaceRaised': [t.textMuted, t.surfaceRaised],
        'text/panel': [t.text, t.panel],
        'textMuted/panel': [t.textMuted, t.panel],
        'text/panelHeader': [t.text, t.panelHeader],
        'textMuted/panelHeader': [t.textMuted, t.panelHeader],
        'text/toolbarBg': [t.text, t.toolbarBg],
        'textMuted/toolbarBg': [t.textMuted, t.toolbarBg],
        'text/inputBg': [t.text, t.inputBg],
        'textMuted/inputBg': [t.textMuted, t.inputBg],
        'text/rowSelected': [t.text, t.rowSelected],
        'textMuted/rowSelected': [t.textMuted, t.rowSelected],
        'text/codeInlineBg': [t.text, t.codeInlineBg],
        'textMuted/codeInlineBg': [t.textMuted, t.codeInlineBg],
        'text/rowHoverOverCanvas': [
          t.text,
          compositeOver(t.rowHover, t.canvas),
        ],
        'textMuted/rowHoverOverCanvas': [
          t.textMuted,
          compositeOver(t.rowHover, t.canvas),
        ],
        'text/primarySubtle': [t.text, t.primarySubtle],
        'chatUserText/chatUserBubble': [t.chatUserText, t.chatUserBubble],
        'text/chatAssistantSurface': [t.text, t.chatAssistantSurface],
        'textMuted/chatAssistantSurface': [t.textMuted, t.chatAssistantSurface],
        'text/codeBackground': [t.text, t.codeBackground],
        'text/heroSurface': [t.text, t.heroSurface],
        'textMuted/heroSurface': [t.textMuted, t.heroSurface],
        'textMuted/stepInactive': [t.textMuted, t.stepInactive],
        'badgeNeutralText/badgeNeutralBg': [
          t.badgeNeutralText,
          t.badgeNeutralBg,
        ],
        'text/kbdBg': [t.text, t.kbdBg],
        'textMuted/kbdBg': [t.textMuted, t.kbdBg],
        'successText/successSubtle': [t.successText, t.successSubtle],
        'warningText/warningSubtle': [t.warningText, t.warningSubtle],
        'dangerText/dangerSubtle': [t.dangerText, t.dangerSubtle],
        'infoText/infoSubtle': [t.infoText, t.infoSubtle],
        'textInverse/text': [t.textInverse, t.text],
      };

      test('body text pairs meet ratio', () {
        for (final entry in bodyPairs.entries) {
          final ratio = contrastRatio(entry.value[0], entry.value[1]);
          expect(
            ratio,
            greaterThanOrEqualTo(bodyMin),
            reason:
                '${c.name} ${entry.key} = ${ratio.toStringAsFixed(2)} '
                '(need $bodyMin)',
          );
        }
      });

      final onPairs = <String, List<Color>>{
        'primaryOn/primary': [t.primaryOn, t.primary],
        'primaryOn/primaryHover': [t.primaryOn, t.primaryHover],
        'primaryOn/primaryActive': [t.primaryOn, t.primaryActive],
        'successOn/success': [t.successOn, t.success],
        'successOn/successHover': [t.successOn, t.successHover],
        'successOn/successActive': [t.successOn, t.successActive],
        'warningOn/warning': [t.warningOn, t.warning],
        'warningOn/warningHover': [t.warningOn, t.warningHover],
        'warningOn/warningActive': [t.warningOn, t.warningActive],
        'dangerOn/danger': [t.dangerOn, t.danger],
        'dangerOn/dangerHover': [t.dangerOn, t.dangerHover],
        'dangerOn/dangerActive': [t.dangerOn, t.dangerActive],
        'infoOn/info': [t.infoOn, t.info],
        'infoOn/infoHover': [t.infoOn, t.infoHover],
        'infoOn/infoActive': [t.infoOn, t.infoActive],
      };

      test('on-color foregrounds meet 4.5:1 on every state', () {
        for (final entry in onPairs.entries) {
          final ratio = contrastRatio(entry.value[0], entry.value[1]);
          expect(
            ratio,
            greaterThanOrEqualTo(4.5),
            reason: '${c.name} ${entry.key} = ${ratio.toStringAsFixed(2)}',
          );
        }
      });

      final nonTextPairs = <String, List<Color>>{
        'border/surface': [t.border, t.surface],
        'border/canvas': [t.border, t.canvas],
        'border/bg': [t.border, t.bg],
        'focusRing/surface': [t.focusRing, t.surface],
        'focusRing/canvas': [t.focusRing, t.canvas],
        'focusRing/bg': [t.focusRing, t.bg],
        'focusRing/sidebar': [t.focusRing, t.sidebar],
        'primary/surface': [t.primary, t.surface],
        'primary/canvas': [t.primary, t.canvas],
        'primary/panel': [t.primary, t.panel],
        'scrollbarThumb/surface': [t.scrollbarThumb, t.surface],
        'scrollbarThumb/canvas': [t.scrollbarThumb, t.canvas],
        'scrollbarThumb/sidebar': [t.scrollbarThumb, t.sidebar],
        'scrollbarThumbHover/surface': [t.scrollbarThumbHover, t.surface],
        'scrollbarThumbHover/canvas': [t.scrollbarThumbHover, t.canvas],
        'kbdBorder/kbdBg': [t.kbdBorder, t.kbdBg],
        'kbdBorder/surface': [t.kbdBorder, t.surface],
        'inputBorder/inputBg': [t.inputBorder, t.inputBg],
        'inputBorder/surface': [t.inputBorder, t.surface],
        'inputBorderFocus/inputBg': [t.inputBorderFocus, t.inputBg],
        'inputBorderFocus/surface': [t.inputBorderFocus, t.surface],
        'success/surface': [t.success, t.surface],
        'success/canvas': [t.success, t.canvas],
        'warning/surface': [t.warning, t.surface],
        'warning/canvas': [t.warning, t.canvas],
        'danger/surface': [t.danger, t.surface],
        'danger/canvas': [t.danger, t.canvas],
        'info/surface': [t.info, t.surface],
        'info/canvas': [t.info, t.canvas],
      };

      test('non-text cues meet ratio', () {
        for (final entry in nonTextPairs.entries) {
          final ratio = contrastRatio(entry.value[0], entry.value[1]);
          expect(
            ratio,
            greaterThanOrEqualTo(nonTextMin),
            reason:
                '${c.name} ${entry.key} = ${ratio.toStringAsFixed(2)} '
                '(need $nonTextMin)',
          );
        }
      });

      test('overlay family carries partial alpha', () {
        for (final color in [
          t.overlay,
          t.overlayHover,
          t.overlayActive,
          t.rowHover,
          t.scrim,
        ]) {
          final alpha = (color.toARGB32() >> 24) & 0xFF;
          expect(alpha, greaterThan(0));
          expect(alpha, lessThan(255));
        }
      });

      test('overlay border and transparent placeholders follow theme', () {
        expect(t.transparent.a, 0);
        if (c.highContrast) {
          expect(t.borderOverlay.a, 1);
        } else {
          expect(t.borderOverlay.a, 0);
        }
      });

      test('shadows follow elevation policy', () {
        final shadows = [t.shadowSm, t.shadowMd, t.shadowLg];
        for (final shadow in shadows) {
          if (c.highContrast) {
            expect(shadow.color.a, 0, reason: 'HC drops shadows');
            expect(shadow.blurRadius, 0);
          } else {
            expect(shadow.color.a, greaterThan(0));
          }
        }
      });
    });
  }
}
