import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

String _hex(Color color) {
  final rgb = color.toARGB32() & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0')}';
}

int _alpha(Color color) => (color.toARGB32() >> 24) & 0xFF;

Map<String, Color> _semantic(AppTokens t) => {
  'bg': t.bg,
  'canvas': t.canvas,
  'sidebar': t.sidebar,
  'sidebarText': t.sidebarText,
  'sidebarTextMuted': t.sidebarTextMuted,
  'sidebarActive': t.sidebarActive,
  'surface': t.surface,
  'surfaceRaised': t.surfaceRaised,
  'text': t.text,
  'textMuted': t.textMuted,
  'textDisabled': t.textDisabled,
  'textInverse': t.textInverse,
  'bgDisabled': t.bgDisabled,
  'border': t.border,
  'borderHairline': t.borderHairline,
  'borderSubtle': t.borderSubtle,
  'focusRing': t.focusRing,
  'selection': t.selection,
  'primary': t.primary,
  'primaryHover': t.primaryHover,
  'primaryActive': t.primaryActive,
  'primaryOn': t.primaryOn,
  'primarySubtle': t.primarySubtle,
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
  'overlay': t.overlay,
  'overlayHover': t.overlayHover,
  'overlayActive': t.overlayActive,
  'chatUserBubble': t.chatUserBubble,
  'chatUserText': t.chatUserText,
  'chatAssistantSurface': t.chatAssistantSurface,
  'codeBackground': t.codeBackground,
  'codeBorder': t.codeBorder,
  'heroSurface': t.heroSurface,
  'stepInactive': t.stepInactive,
};

class _TokenRow {
  const _TokenRow(this.name, this.light, this.dark);

  final String name;
  final String light;
  final String dark;
}

List<_TokenRow> _parseTokenTable() {
  final source = File('docs/design/tokens.md').readAsStringSync();
  final row = RegExp(
    r'^\|\s*`([A-Za-z]+)`(?:（新）)?\s*\|\s*`(#[0-9a-f]{6})`\s*\|\s*`(#[0-9a-f]{6})`\s*\|',
    multiLine: true,
  );
  final byName = <String, _TokenRow>{};
  for (final m in row.allMatches(source)) {
    final name = m.group(1)!;
    byName.putIfAbsent(name, () => _TokenRow(name, m.group(2)!, m.group(3)!));
  }
  return byName.values.toList();
}

Set<String> _primitiveHexes() {
  final source = File('docs/design/tokens.md').readAsStringSync();
  return RegExp(r'#[0-9a-fA-F]{6}')
      .allMatches(source)
      .map((m) => m.group(0)!.toLowerCase())
      .toSet();
}

void main() {
  final rows = _parseTokenTable();
  const alphaFields = ['overlay', 'overlayHover', 'overlayActive'];

  group('AppTokens semantic colors', () {
    test('table parsed with 54 hex rows plus 3 overlay rows', () {
      expect(rows.length, 54);
      final expected = {...rows.map((r) => r.name), ...alphaFields};
      expect(expected.length, 57);
    });

    test('field names cover tokens.md semantic table', () {
      final expected = {...rows.map((r) => r.name), ...alphaFields};
      expect(_semantic(AppTokens.light).keys.toSet(), expected);
      expect(_semantic(AppTokens.dark).keys.toSet(), expected);
    });

    test('light hex values match tokens.md', () {
      final light = _semantic(AppTokens.light);
      for (final row in rows) {
        expect(_hex(light[row.name]!), row.light, reason: 'light ${row.name}');
      }
    });

    test('dark hex values match tokens.md', () {
      final dark = _semantic(AppTokens.dark);
      for (final row in rows) {
        expect(_hex(dark[row.name]!), row.dark, reason: 'dark ${row.name}');
      }
    });

    test('overlay family hex and alpha match tokens.md scrim values', () {
      final light = AppTokens.light;
      final dark = AppTokens.dark;
      expect(_hex(light.overlay), '#0f172a');
      expect(_alpha(light.overlay), closeTo(0.48 * 255, 1));
      expect(_hex(dark.overlay), '#02060b');
      expect(_alpha(dark.overlay), closeTo(0.70 * 255, 1));

      expect(_hex(light.overlayHover), '#0f172a');
      expect(_alpha(light.overlayHover), closeTo(0.06 * 255, 1));
      expect(_hex(light.overlayActive), '#0f172a');
      expect(_alpha(light.overlayActive), closeTo(0.10 * 255, 1));

      expect(_hex(dark.overlayHover), '#e7eef7');
      expect(_alpha(dark.overlayHover), closeTo(0.07 * 255, 1));
      expect(_hex(dark.overlayActive), '#e7eef7');
      expect(_alpha(dark.overlayActive), closeTo(0.10 * 255, 1));
    });

    test('no pure black in standard palettes', () {
      for (final t in [AppTokens.light, AppTokens.dark]) {
        for (final color in _semantic(t).values) {
          expect(_hex(color), isNot('#000000'));
        }
      }
    });

    test('shadows match tokens.md v2 color, offset and blur', () {
      final light = AppTokens.light;
      final dark = AppTokens.dark;
      expect(_hex(light.shadowSm.color), '#1e293b');
      expect(_alpha(light.shadowSm.color), closeTo(0.08 * 255, 1));
      expect(light.shadowSm.offset, const Offset(0, 1));
      expect(light.shadowSm.blurRadius, 3);
      expect(_alpha(light.shadowMd.color), closeTo(0.12 * 255, 1));
      expect(light.shadowMd.offset, const Offset(0, 4));
      expect(light.shadowMd.blurRadius, 16);
      expect(_alpha(light.shadowLg.color), closeTo(0.18 * 255, 1));
      expect(light.shadowLg.offset, const Offset(0, 12));
      expect(light.shadowLg.blurRadius, 32);

      expect(_hex(dark.shadowSm.color), '#02070d');
      expect(_alpha(dark.shadowSm.color), closeTo(0.45 * 255, 1));
      expect(dark.shadowSm.offset, const Offset(0, 1));
      expect(dark.shadowSm.blurRadius, 3);
      expect(_alpha(dark.shadowMd.color), closeTo(0.55 * 255, 1));
      expect(dark.shadowMd.offset, const Offset(0, 6));
      expect(dark.shadowMd.blurRadius, 16);
      expect(_alpha(dark.shadowLg.color), closeTo(0.68 * 255, 1));
      expect(dark.shadowLg.offset, const Offset(0, 16));
      expect(dark.shadowLg.blurRadius, 40);
    });

    test('high contrast palettes use documented primitive steps', () {
      final allowed = _primitiveHexes();
      for (final t in [
        AppTokens.highContrastLight,
        AppTokens.highContrastDark,
      ]) {
        for (final entry in _semantic(t).entries) {
          if (alphaFields.contains(entry.key)) continue;
          expect(
            allowed,
            contains(_hex(entry.value).toLowerCase()),
            reason: 'HC ${entry.key} must come from the primitive ramp',
          );
        }
      }
      expect(AppTokens.highContrastLight.text, isNot(AppTokens.light.text));
      expect(
        AppTokens.highContrastDark.textMuted,
        isNot(AppTokens.dark.textMuted),
      );
    });
  });

  group('AppTokens scales', () {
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

    test('radius, typography, weights and leading match v2 tokens.md', () {
      expect(
        [t.radiusSm, t.radiusMd, t.radiusLg, t.radiusFull],
        [8, 14, 20, 9999],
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
        [12, 13, 14, 15, 20, 30, 36],
      );
      expect(
        [
          t.textMeta,
          t.textCode,
          t.textBody,
          t.textSection,
          t.textTitle,
          t.textDisplay,
        ],
        [12, 13, 14, 15, 20, 30],
      );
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
        [17, 20, 22, 22, 28, 38, 44],
      );
      expect(
        [
          t.leadingTight,
          t.leadingCompact,
          t.leadingDense,
          t.leadingSnug,
          t.leadingCode,
          t.leadingNormal,
          t.leadingRelaxed,
        ],
        [1.27, 1.40, 1.42, 1.47, 1.54, 1.57, 1.70],
      );
      expect(
        [t.weightRegular, t.weightMedium, t.weightSemibold, t.weightBold],
        [FontWeight.w400, FontWeight.w500, FontWeight.w600, FontWeight.w700],
      );
      expect(t.focusRingWidth, 2);
      expect(t.focusRingOffset, 2);
    });

    test('font families match tokens.md v2', () {
      expect(AppTokens.fontSans, [
        'Segoe UI Variable Display',
        'Segoe UI',
        'Microsoft YaHei UI',
      ]);
      expect(AppTokens.fontMono, [
        'Cascadia Code',
        'Consolas',
        'Microsoft YaHei UI',
      ]);
    });

    test('motion, breakpoints, controls, icons and z match tokens.md', () {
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
      expect([t.controlSm, t.controlMd, t.controlLg], [32, 40, 48]);
      expect([t.iconSm, t.iconMd, t.iconLg], [16, 20, 24]);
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
      expect(d.surfaceHover, d.overlayHover);
      expect(d.surfaceActive, d.overlayActive);
      expect(d.borderStrong, d.border);
      expect(d.canvas, d.bg);
    });
  });

  group('AppTokens copyWith and lerp', () {
    test('copyWith overrides only requested fields', () {
      final copy = AppTokens.light.copyWith(
        primary: AppTokens.dark.primary,
        sidebar: AppTokens.dark.sidebar,
        codeBackground: AppTokens.dark.codeBackground,
      );
      expect(copy.primary, AppTokens.dark.primary);
      expect(copy.sidebar, AppTokens.dark.sidebar);
      expect(copy.codeBackground, AppTokens.dark.codeBackground);
      expect(copy.bg, AppTokens.light.bg);
      expect(copy.canvas, AppTokens.light.canvas);
      expect(copy.text, AppTokens.light.text);
    });

    test('lerp interpolates between themes and handles null', () {
      expect(AppTokens.light.lerp(null, 0.5), same(AppTokens.light));
      expect(AppTokens.light.lerp(AppTokens.dark, 0).bg, AppTokens.light.bg);
      expect(AppTokens.light.lerp(AppTokens.dark, 1).bg, AppTokens.dark.bg);
      expect(
        AppTokens.light.lerp(AppTokens.dark, 0.5).bg,
        Color.lerp(AppTokens.light.bg, AppTokens.dark.bg, 0.5),
      );
      final mid = AppTokens.light.lerp(AppTokens.dark, 0.5);
      expect(
        mid.sidebar,
        Color.lerp(AppTokens.light.sidebar, AppTokens.dark.sidebar, 0.5),
      );
      expect(
        mid.chatUserBubble,
        Color.lerp(
          AppTokens.light.chatUserBubble,
          AppTokens.dark.chatUserBubble,
          0.5,
        ),
      );
      expect(
        mid.overlayHover,
        Color.lerp(
          AppTokens.light.overlayHover,
          AppTokens.dark.overlayHover,
          0.5,
        ),
      );
      expect(
        mid.shadowLg.offset,
        Offset.lerp(
          AppTokens.light.shadowLg.offset,
          AppTokens.dark.shadowLg.offset,
          0.5,
        ),
      );
    });
  });

  group('AppTheme', () {
    final cases = <String, (ThemeData, AppTokens, Brightness, bool)>{
      'light': (AppTheme.light(), AppTokens.light, Brightness.light, false),
      'dark': (AppTheme.dark(), AppTokens.dark, Brightness.dark, false),
      'highContrastLight': (
        AppTheme.highContrastLight(),
        AppTokens.highContrastLight,
        Brightness.light,
        true,
      ),
      'highContrastDark': (
        AppTheme.highContrastDark(),
        AppTokens.highContrastDark,
        Brightness.dark,
        true,
      ),
    };

    test(
      'themeFor resolves all mode, brightness and contrast combinations',
      () {
        expect(
          AppTheme.themeFor(
            AppThemeMode.light,
            Brightness.dark,
          ).extension<AppTokens>(),
          same(AppTokens.light),
        );
        expect(
          AppTheme.themeFor(
            AppThemeMode.dark,
            Brightness.light,
          ).extension<AppTokens>(),
          same(AppTokens.dark),
        );
        expect(
          AppTheme.themeFor(
            AppThemeMode.system,
            Brightness.dark,
            highContrast: true,
          ).extension<AppTokens>(),
          same(AppTokens.highContrastDark),
        );
        expect(
          AppTheme.themeFor(
            AppThemeMode.system,
            Brightness.light,
          ).extension<AppTokens>(),
          same(AppTokens.light),
        );
        expect(
          AppTheme.themeFor(
            AppThemeMode.light,
            Brightness.light,
            highContrast: true,
          ).extension<AppTokens>(),
          same(AppTokens.highContrastLight),
        );
      },
    );

    for (final entry in cases.entries) {
      final name = entry.key;
      final (theme, t, brightness, hc) = entry.value;

      test('$name builds Material 3 ThemeData from tokens', () {
        expect(theme.useMaterial3, isTrue);
        expect(theme.brightness, brightness);
        expect(theme.extension<AppTokens>(), same(t));
        expect(
          theme.textTheme.bodyMedium?.fontFamily,
          AppTokens.fontSans.first,
        );
        expect(
          theme.textTheme.bodyMedium?.fontFamilyFallback,
          AppTokens.fontSans.sublist(1),
        );
        expect(theme.colorScheme.primary, t.primary);
        expect(theme.colorScheme.onPrimary, t.primaryOn);
        expect(theme.colorScheme.surface, t.surface);
        expect(theme.colorScheme.onSurface, t.text);
        expect(theme.colorScheme.surfaceContainerLowest, t.canvas);
        expect(theme.colorScheme.error, t.danger);
        expect(theme.colorScheme.outline, t.border);
        expect(theme.colorScheme.outlineVariant, t.borderHairline);
        expect(theme.colorScheme.scrim, t.overlay);
        expect(theme.scaffoldBackgroundColor, t.canvas);
        expect(theme.canvasColor, t.canvas);

        final text = theme.textTheme;
        expect(text.displayLarge!.fontSize, t.text2xl);
        expect(text.displayLarge!.fontWeight, t.weightBold);
        expect(text.displayLarge!.height, closeTo(38 / 30, 0.001));
        expect(text.titleLarge!.fontSize, t.textXl);
        expect(text.titleLarge!.fontWeight, t.weightSemibold);
        expect(text.titleLarge!.height, closeTo(28 / 20, 0.001));
        expect(text.titleMedium!.fontSize, t.textLg);
        expect(text.titleMedium!.fontWeight, t.weightSemibold);
        expect(text.bodyLarge!.fontSize, t.textMd);
        expect(text.bodyLarge!.fontWeight, t.weightRegular);
        expect(text.bodyLarge!.height, closeTo(22 / 14, 0.001));
        expect(text.bodyLarge!.color, t.text);
        expect(text.bodyMedium!.fontSize, t.textMd);
        expect(text.bodySmall!.fontSize, t.textXs);
        expect(text.bodySmall!.height, closeTo(17 / 12, 0.001));
        expect(text.labelLarge!.fontSize, t.textMd);
        expect(text.labelLarge!.fontWeight, t.weightSemibold);
        expect(text.labelMedium!.fontSize, t.textMd);
        expect(text.labelSmall!.fontSize, t.textXs);
        expect(text.labelSmall!.fontWeight, t.weightMedium);
        expect(text.bodyLarge!.fontFamily, AppTokens.fontSans.first);
        expect(
          text.bodyLarge!.fontFamilyFallback,
          AppTokens.fontSans.sublist(1),
        );

        expect(theme.dialogTheme.backgroundColor, t.surfaceRaised);
        expect(theme.dialogTheme.barrierColor, t.overlay);
        expect(theme.dialogTheme.elevation, hc ? 0 : 12);
        final dialogShape = theme.dialogTheme.shape! as RoundedRectangleBorder;
        expect(dialogShape.borderRadius, BorderRadius.circular(t.radiusLg));
        expect(dialogShape.side.color, hc ? t.border : t.borderHairline);
        expect(dialogShape.side.width, hc ? 2 : 1);
        expect(theme.cardTheme.color, t.surface);
        final cardShape = theme.cardTheme.shape! as RoundedRectangleBorder;
        expect(cardShape.side.color, hc ? t.border : t.borderHairline);
        expect(theme.dividerTheme.color, hc ? t.border : t.borderSubtle);
      });

      test('$name button, input and control themes resolve token states', () {
        final filled = theme.filledButtonTheme.style!;
        expect(
          filled.backgroundColor!.resolve({WidgetState.disabled}),
          t.bgDisabled,
        );
        expect(
          filled.backgroundColor!.resolve({WidgetState.pressed}),
          t.primaryActive,
        );
        expect(
          filled.backgroundColor!.resolve({WidgetState.hovered}),
          t.primaryHover,
        );
        expect(filled.backgroundColor!.resolve({}), t.primary);
        expect(filled.foregroundColor!.resolve({}), t.primaryOn);
        expect(
          filled.foregroundColor!.resolve({WidgetState.disabled}),
          t.textDisabled,
        );
        expect(filled.minimumSize!.resolve({}), Size(0, t.controlMd));
        final filledShape =
            filled.shape!.resolve({})! as RoundedRectangleBorder;
        expect(filledShape.borderRadius, BorderRadius.circular(t.radiusMd));

        final outlinedSide = theme.outlinedButtonTheme.style!.side!.resolve(
          {},
        )!;
        expect(outlinedSide.color, t.border);
        expect(outlinedSide.width, hc ? 2 : 1);
        expect(
          theme.outlinedButtonTheme.style!.backgroundColor!.resolve({
            WidgetState.hovered,
          }),
          t.overlayHover,
        );
        expect(
          theme.textButtonTheme.style!.backgroundColor!.resolve({
            WidgetState.hovered,
          }),
          t.overlayHover,
        );
        expect(
          theme.iconButtonTheme.style!.backgroundColor!.resolve({
            WidgetState.hovered,
          }),
          t.overlayHover,
        );

        final input = theme.inputDecorationTheme;
        expect(input.fillColor, t.surface);
        final focused = input.focusedBorder! as OutlineInputBorder;
        expect(focused.borderSide.color, t.focusRing);
        expect(focused.borderSide.width, hc ? 3 : 2);
        expect(focused.borderRadius, BorderRadius.circular(t.radiusMd));
        final enabled = input.enabledBorder! as OutlineInputBorder;
        expect(enabled.borderSide.color, t.border);
        expect(enabled.borderSide.width, hc ? 2 : 1);
        expect(enabled.borderRadius, BorderRadius.circular(t.radiusMd));
        expect(input.hintStyle!.color, t.textMuted);
        expect(input.errorStyle!.color, t.dangerText);
        expect(theme.textSelectionTheme.selectionColor, t.selection);

        final scrollbar = theme.scrollbarTheme;
        expect(
          scrollbar.thumbColor!.resolve({WidgetState.hovered}),
          t.textMuted,
        );
        expect(scrollbar.thumbColor!.resolve({}), t.border);
        expect(theme.tooltipTheme.textStyle!.color, t.textInverse);
        expect(theme.tabBarTheme.indicatorColor, t.primary);
        expect(theme.navigationRailTheme.backgroundColor, t.sidebar);
        expect(theme.navigationRailTheme.indicatorColor, t.sidebarActive);
        expect(theme.navigationBarTheme.backgroundColor, t.sidebar);
        expect(theme.navigationDrawerTheme.backgroundColor, t.sidebar);
        expect(theme.chipTheme.side!.color, t.border);
        final chipShape = theme.chipTheme.shape! as RoundedRectangleBorder;
        expect(chipShape.borderRadius, BorderRadius.circular(t.radiusFull));
        expect(theme.snackBarTheme.backgroundColor, t.surfaceRaised);
        expect(theme.popupMenuTheme.color, t.surfaceRaised);
        expect(theme.listTileTheme.selectedTileColor, t.primarySubtle);
      });
    }

    test('no color literals outside app_tokens library', () {
      final dir = Directory('lib/src/ui/theme');
      final files = dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .where(
            (f) =>
                !f.path.endsWith('app_tokens.dart') &&
                !f.path.endsWith('app_tokens_themes.dart'),
          );
      final literal = RegExp(r'Color\(0x|#[0-9a-fA-F]{6}\b|Colors\.\w+');
      for (final file in files) {
        final source = file.readAsStringSync();
        expect(
          literal.hasMatch(source),
          isFalse,
          reason: '${file.path} must not hold raw color values',
        );
        expect(
          source.contains('primitive'),
          isFalse,
          reason: '${file.path} must not reference primitive tokens',
        );
      }
    });
  });

  group('BuildContext.tokens', () {
    testWidgets('reads the active Theme extension', (tester) async {
      AppTokens? seen;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Builder(
            builder: (context) {
              seen = context.tokens;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(seen, same(AppTokens.dark));
    });

    testWidgets('falls back to brightness tokens without extension', (
      tester,
    ) async {
      AppTokens? seen;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: Brightness.dark),
          home: Builder(
            builder: (context) {
              seen = context.tokens;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(seen, same(AppTokens.dark));
    });
  });
}
