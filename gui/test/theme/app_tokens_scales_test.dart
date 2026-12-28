import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

void main() {
  group('AppTokens scales (v3)', () {
    final t = AppTokens.light;

    test('spacing follows 4px base scale', () {
      expect(
        [
          t.space1,
          t.space2,
          t.space3,
          t.space4,
          t.space5,
          t.space6,
          t.space7,
          t.space8,
          t.space9,
          t.space10,
          t.space11,
          t.space12,
          t.space13,
          t.space14,
        ],
        [4, 8, 12, 16, 20, 24, 28, 32, 36, 40, 44, 48, 52, 56],
      );
    });

    test('radius scale is 6 / 10 / 14 / 20 / full', () {
      expect(
        [t.radiusSm, t.radiusMd, t.radiusLg, t.radiusXl, t.radiusFull],
        [6, 10, 14, 20, 9999],
      );
    });

    test('type scale sizes match tokens.md v3', () {
      expect(
        [
          t.textMicro,
          t.textMeta,
          t.textCode,
          t.textBody,
          t.textSection,
          t.textTitle,
          t.textDisplay,
        ],
        [11, 12, 13, 14, 15, 18, 26],
      );
      expect(
        [
          t.textXs,
          t.textSm,
          t.textMd,
          t.textLg,
          t.textXl,
          t.text2xl,
          t.text3xl,
        ],
        [12, 13, 14, 15, 18, 26, 26],
      );
    });

    test('line heights and multipliers match tokens.md v3', () {
      expect(
        [
          t.lineHeightXs,
          t.lineHeightSm,
          t.lineHeightMd,
          t.lineHeightLg,
          t.lineHeightXl,
          t.lineHeight2xl,
          t.lineHeight3xl,
        ],
        [17, 20, 22, 22, 26, 34, 34],
      );
      expect(
        [
          t.lineHeightMicro,
          t.lineHeightMeta,
          t.lineHeightCode,
          t.lineHeightBody,
          t.lineHeightSection,
          t.lineHeightTitle,
          t.lineHeightDisplay,
        ],
        [15, 17, 20, 22, 22, 26, 34],
      );
      expect(
        [
          t.leadingTight,
          t.leadingCompact,
          t.leadingLabel,
          t.leadingDense,
          t.leadingMicro,
          t.leadingSnug,
          t.leadingCode,
          t.leadingNormal,
          t.leadingRelaxed,
        ],
        [1.31, 1.44, 1.43, 1.42, 1.36, 1.47, 1.54, 1.57, 1.70],
      );
    });

    test('weights cap titles at w600 while retaining bold alias', () {
      expect(
        [t.weightRegular, t.weightMedium, t.weightSemibold, t.weightBold],
        [FontWeight.w400, FontWeight.w500, FontWeight.w600, FontWeight.w700],
      );
      expect(t.focusRingWidth, 2);
      expect(t.focusRingOffset, 2);
    });

    test('font family stacks match tokens.md v3', () {
      expect(AppTokens.fontDisplay, [
        'Segoe UI Variable Display',
        'Segoe UI',
        'Microsoft YaHei UI',
      ]);
      expect(AppTokens.fontText, [
        'Segoe UI Variable Text',
        'Segoe UI',
        'Microsoft YaHei UI',
      ]);
      expect(AppTokens.fontSans, AppTokens.fontText);
      expect(AppTokens.fallbackDisplay, ['Segoe UI', 'Microsoft YaHei UI']);
      expect(AppTokens.fallbackText, ['Segoe UI', 'Microsoft YaHei UI']);
      expect(AppTokens.fontMono, [
        'Cascadia Code',
        'Consolas',
        'Microsoft YaHei UI',
      ]);
      expect(AppTokens.fallbackMono, ['Consolas', 'Microsoft YaHei UI']);
      expect(AppTokens.tabularFeatures, [const FontFeature.tabularFigures()]);
    });

    test('controls, rows and hit sizes follow v3 tokens', () {
      expect(
        [
          t.controlSm,
          t.controlMd,
          t.controlLg,
          t.rowCompact,
          t.rowStandard,
          t.rowComfortable,
          t.hitMin,
          t.kbdHeight,
          t.contentMaxWidth,
        ],
        [28, 32, 40, 28, 36, 48, 40, 18, 760],
      );
      expect([t.iconSm, t.iconMd, t.iconLg], [16, 20, 24]);
    });

    test('motion, breakpoints and z follow tokens.md', () {
      expect(
        [
          t.durationFast.inMilliseconds,
          t.durationBase.inMilliseconds,
          t.durationSlow.inMilliseconds,
        ],
        [150, 200, 300],
      );
      expect(
        [t.easeStandard, t.easeEmphasized],
        [const Cubic(0.2, 0, 0, 1), const Cubic(0.05, 0.7, 0.1, 1)],
      );
      expect(
        [t.breakpointSm, t.breakpointMd, t.breakpointLg, t.breakpointXl],
        [600, 900, 1200, 1600],
      );
      expect(
        [t.zBase, t.zDropdown, t.zSticky, t.zModal, t.zToast],
        [0, 1000, 1100, 1300, 1400],
      );
    });

    test('state aliases map onto semantic tokens', () {
      final d = AppTokens.dark;
      expect(d.primaryWeak, d.primarySubtle);
      expect(d.dangerWeak, d.dangerSubtle);
      expect(d.disabledBg, d.bgDisabled);
      expect(d.disabledText, d.textDisabled);
      expect(d.surfaceHover, d.rowHover);
      expect(d.surfaceActive, d.overlayActive);
      expect(d.borderStrong, d.border);
      expect(d.canvas, d.bg);
      expect(d.scrim, d.overlay);
      expect(d.rowHover, d.overlayHover);
      expect(d.rowSelected, d.primarySubtle);
      expect(d.divider, d.borderSubtle);
      expect(d.inputBorder, d.border);
      expect(d.inputBorderFocus, d.focusRing);
    });
  });
}
