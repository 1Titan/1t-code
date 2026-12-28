import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

import 'token_test_helpers.dart';

void main() {
  final rows = parseTokenTable();

  group('AppTokens semantic colors (v3)', () {
    test('table parses 70 hex rows plus 7 alpha fields = 77 tokens', () {
      expect(rows.length, 70);
      final expected = {...rows.map((r) => r.name), ...alphaFields};
      expect(expected.length, 77);
    });

    test('field names cover tokens.md semantic table', () {
      final expected = {...rows.map((r) => r.name), ...alphaFields};
      expect(semanticColors(AppTokens.light).keys.toSet(), expected);
      expect(semanticColors(AppTokens.dark).keys.toSet(), expected);
      expect(
        semanticColors(AppTokens.highContrastLight).keys.toSet(),
        expected,
      );
      expect(semanticColors(AppTokens.highContrastDark).keys.toSet(), expected);
    });

    test('light hex values match tokens.md', () {
      final light = semanticColors(AppTokens.light);
      for (final row in rows) {
        expect(hexOf(light[row.name]!), row.light, reason: 'light ${row.name}');
      }
    });

    test('dark hex values match tokens.md', () {
      final dark = semanticColors(AppTokens.dark);
      for (final row in rows) {
        expect(hexOf(dark[row.name]!), row.dark, reason: 'dark ${row.name}');
      }
    });

    test('alpha family hex and alpha match tokens.md tables', () {
      void check(AppTokens t, String rgb, Map<String, double> alphas) {
        for (final entry in alphas.entries) {
          final c = semanticColors(t)[entry.key]!;
          expect(hexOf(c), rgb, reason: entry.key);
          expect(alphaOf(c), closeTo(entry.value * 255, 1), reason: entry.key);
        }
      }

      check(AppTokens.light, '#0f172a', {
        'overlay': 0.48,
        'scrim': 0.48,
        'overlayHover': 0.06,
        'rowHover': 0.06,
        'overlayActive': 0.10,
      });
      check(AppTokens.light, '#1e293b', {
        'borderOverlay': 0.0,
        'transparent': 0.0,
      });
      check(AppTokens.dark, '#02060b', {'overlay': 0.70, 'scrim': 0.70});
      check(AppTokens.dark, '#e7eef7', {
        'overlayHover': 0.07,
        'rowHover': 0.07,
        'overlayActive': 0.10,
      });
      check(AppTokens.dark, '#1e293b', {
        'borderOverlay': 0.0,
        'transparent': 0.0,
      });
      check(AppTokens.highContrastLight, '#7c8ba0', {'borderOverlay': 1.0});
      check(AppTokens.highContrastDark, '#7c8ba0', {'borderOverlay': 1.0});
      expect(semanticColors(AppTokens.highContrastLight)['transparent']!.a, 0);
      expect(semanticColors(AppTokens.highContrastDark)['transparent']!.a, 0);
    });

    test('no pure black in standard palettes', () {
      for (final t in [AppTokens.light, AppTokens.dark]) {
        for (final color in semanticColors(t).values) {
          expect(hexOf(color), isNot('#000000'));
        }
      }
    });

    test('shadows match tokens.md v3 color, offset and blur', () {
      final light = AppTokens.light;
      final dark = AppTokens.dark;
      expect(hexOf(light.shadowSm.color), '#1e293b');
      expect(alphaOf(light.shadowSm.color), closeTo(0.04 * 255, 1));
      expect(light.shadowSm.offset, const Offset(0, 1));
      expect(light.shadowSm.blurRadius, 2);
      expect(alphaOf(light.shadowMd.color), closeTo(0.10 * 255, 1));
      expect(light.shadowMd.offset, const Offset(0, 4));
      expect(light.shadowMd.blurRadius, 16);
      expect(alphaOf(light.shadowLg.color), closeTo(0.16 * 255, 1));
      expect(light.shadowLg.offset, const Offset(0, 12));
      expect(light.shadowLg.blurRadius, 32);

      expect(hexOf(dark.shadowSm.color), '#02070d');
      expect(alphaOf(dark.shadowSm.color), closeTo(0.35 * 255, 1));
      expect(dark.shadowSm.offset, const Offset(0, 1));
      expect(dark.shadowSm.blurRadius, 2);
      expect(alphaOf(dark.shadowMd.color), closeTo(0.50 * 255, 1));
      expect(dark.shadowMd.offset, const Offset(0, 6));
      expect(dark.shadowMd.blurRadius, 16);
      expect(alphaOf(dark.shadowLg.color), closeTo(0.64 * 255, 1));
      expect(dark.shadowLg.offset, const Offset(0, 16));
      expect(dark.shadowLg.blurRadius, 40);
    });

    test('high contrast palettes use documented primitive steps', () {
      final allowed = primitiveHexes();
      for (final t in [
        AppTokens.highContrastLight,
        AppTokens.highContrastDark,
      ]) {
        for (final entry in semanticColors(t).entries) {
          if (alphaFields.contains(entry.key)) continue;
          expect(
            allowed,
            contains(hexOf(entry.value).toLowerCase()),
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
      expect(copy.panel, AppTokens.light.panel);
    });

    test('copyWith overrides v3 group', () {
      final copy = AppTokens.light.copyWith(
        v3: AppTokens.dark.v3.copyWith(inputBorder: AppTokens.light.primary),
      );
      expect(copy.inputBorder, AppTokens.light.primary);
      expect(copy.panel, AppTokens.dark.panel);
      expect(copy.divider, AppTokens.dark.divider);
    });

    test('lerp interpolates between themes and handles null', () {
      expect(AppTokens.light.lerp(null, 0.5), same(AppTokens.light));
      expect(AppTokens.light.lerp(AppTokens.dark, 0).bg, AppTokens.light.bg);
      expect(AppTokens.light.lerp(AppTokens.dark, 1).bg, AppTokens.dark.bg);
      final mid = AppTokens.light.lerp(AppTokens.dark, 0.5);
      expect(mid.bg, Color.lerp(AppTokens.light.bg, AppTokens.dark.bg, 0.5));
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
        mid.rowHover,
        Color.lerp(AppTokens.light.rowHover, AppTokens.dark.rowHover, 0.5),
      );
      expect(
        mid.panel,
        Color.lerp(AppTokens.light.panel, AppTokens.dark.panel, 0.5),
      );
      expect(
        mid.inputBorderFocus,
        Color.lerp(
          AppTokens.light.inputBorderFocus,
          AppTokens.dark.inputBorderFocus,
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
