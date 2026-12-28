import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

final _cases = <String, (ThemeData, AppTokens, Brightness, bool)>{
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

bool _hasTabular(TextStyle? s) =>
    s?.fontFeatures?.any((f) => f.feature == 'tnum') ?? false;

ThemeData get _light => AppTheme.light();

void main() {
  test('themeFor resolves all mode, brightness and contrast combinations', () {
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
  });

  for (final entry in _cases.entries) {
    final name = entry.key;
    final (theme, t, brightness, hc) = entry.value;

    test('$name base theme and color scheme come from tokens', () {
      expect(theme.useMaterial3, isTrue);
      expect(theme.brightness, brightness);
      expect(theme.extension<AppTokens>(), same(t));
      expect(theme.textTheme.bodyMedium?.fontFamily, AppTokens.fontText.first);
      expect(
        theme.textTheme.bodyMedium?.fontFamilyFallback,
        AppTokens.fontText.sublist(1),
      );
      expect(theme.colorScheme.primary, t.primary);
      expect(theme.colorScheme.onPrimary, t.primaryOn);
      expect(theme.colorScheme.surface, t.surface);
      expect(theme.colorScheme.onSurface, t.text);
      expect(theme.colorScheme.surfaceContainerLowest, t.canvas);
      expect(theme.colorScheme.error, t.danger);
      expect(theme.colorScheme.outline, t.border);
      expect(theme.colorScheme.outlineVariant, t.borderHairline);
      expect(theme.colorScheme.scrim, t.scrim);
      expect(theme.scaffoldBackgroundColor, t.canvas);
      expect(theme.canvasColor, t.canvas);
      expect(theme.dividerColor, t.divider);
      expect(theme.hoverColor, t.rowHover);
    });

    test('$name text theme matches v3 scale and families', () {
      final text = theme.textTheme;
      expect(text.displayLarge!.fontSize, 26);
      expect(text.displayLarge!.fontWeight, FontWeight.w600);
      expect(text.displayLarge!.height, closeTo(34 / 26, 0.001));
      expect(text.displayLarge!.fontFamily, AppTokens.fontDisplay.first);
      expect(
        text.displayLarge!.fontFamilyFallback,
        AppTokens.fontDisplay.sublist(1),
      );
      expect(text.titleLarge!.fontSize, 18);
      expect(text.titleLarge!.fontWeight, FontWeight.w600);
      expect(text.titleLarge!.height, closeTo(26 / 18, 0.001));
      expect(text.titleLarge!.fontFamily, AppTokens.fontText.first);
      expect(text.titleMedium!.fontSize, 15);
      expect(text.titleMedium!.fontWeight, FontWeight.w600);
      expect(text.bodyLarge!.fontSize, 14);
      expect(text.bodyLarge!.fontWeight, FontWeight.w400);
      expect(text.bodyLarge!.height, closeTo(22 / 14, 0.001));
      expect(text.bodyLarge!.color, t.text);
      expect(text.bodyMedium!.fontSize, 14);
      expect(text.bodySmall!.fontSize, 12);
      expect(text.bodySmall!.height, closeTo(17 / 12, 0.001));
      expect(text.labelLarge!.fontSize, 14);
      expect(text.labelLarge!.fontWeight, FontWeight.w600);
      expect(text.labelMedium!.fontSize, 12);
      expect(text.labelMedium!.fontWeight, FontWeight.w500);
      expect(text.labelSmall!.fontSize, 11);
      expect(text.labelSmall!.fontWeight, FontWeight.w500);
      for (final s in [
        text.displayLarge,
        text.titleLarge,
        text.titleMedium,
        text.bodyLarge,
        text.bodyMedium,
        text.bodySmall,
        text.labelLarge,
        text.labelMedium,
        text.labelSmall,
      ]) {
        expect(_hasTabular(s), isTrue);
      }
    });

    test('$name overlay themes: shadow only, no border except HC', () {
      expect(theme.dialogTheme.backgroundColor, t.surfaceRaised);
      expect(theme.dialogTheme.barrierColor, t.scrim);
      expect(theme.dialogTheme.shadowColor, t.shadowLg.color);
      expect(theme.dialogTheme.elevation, hc ? 0 : 12);
      final dialog = theme.dialogTheme.shape! as RoundedRectangleBorder;
      expect(dialog.borderRadius, BorderRadius.circular(t.radiusXl));
      expect(dialog.side.color, hc ? t.borderOverlay : isNot(t.borderOverlay));
      expect(dialog.side.width, hc ? 2 : 0);
      expect(theme.popupMenuTheme.color, t.surfaceRaised);
      final popup = theme.popupMenuTheme.shape! as RoundedRectangleBorder;
      expect(popup.borderRadius, BorderRadius.circular(t.radiusLg));
      expect(popup.side.width, hc ? 2 : 0);
      expect(theme.snackBarTheme.backgroundColor, t.surfaceRaised);
      final snack = theme.snackBarTheme.shape! as RoundedRectangleBorder;
      expect(snack.borderRadius, BorderRadius.circular(t.radiusLg));
      expect(snack.side.width, hc ? 2 : 0);
    });

    test('$name content surfaces, divider and scrollbar tokens', () {
      expect(theme.cardTheme.color, t.surface);
      expect(theme.cardTheme.elevation, 0);
      final card = theme.cardTheme.shape! as RoundedRectangleBorder;
      expect(card.borderRadius, BorderRadius.circular(t.radiusLg));
      expect(card.side.color, hc ? t.border : t.borderHairline);
      expect(card.side.width, hc ? 2 : 1);
      expect(theme.dividerTheme.color, t.divider);
      expect(theme.dividerTheme.thickness, hc ? 2 : 1);
      final scrollbar = theme.scrollbarTheme;
      expect(scrollbar.thumbColor!.resolve({}), t.scrollbarThumb);
      expect(
        scrollbar.thumbColor!.resolve({WidgetState.hovered}),
        t.scrollbarThumbHover,
      );
      expect(
        scrollbar.thumbColor!.resolve({WidgetState.dragged}),
        t.scrollbarThumbHover,
      );
      expect(theme.chipTheme.side!.color, hc ? t.border : t.borderSubtle);
      final chip = theme.chipTheme.shape! as RoundedRectangleBorder;
      expect(chip.borderRadius, BorderRadius.circular(t.radiusFull));
      expect(theme.listTileTheme.selectedTileColor, t.rowSelected);
      expect(theme.listTileTheme.minTileHeight, t.rowStandard);
      expect(theme.tabBarTheme.dividerColor, t.divider);
      expect(theme.tabBarTheme.indicatorColor, t.primary);
      expect(theme.tooltipTheme.textStyle!.color, t.textInverse);
      expect(theme.progressIndicatorTheme.color, t.primary);
    });

    test('$name navigation themes use sidebar tokens', () {
      expect(theme.navigationRailTheme.backgroundColor, t.sidebar);
      expect(theme.navigationRailTheme.indicatorColor, t.sidebarActive);
      expect(theme.navigationBarTheme.backgroundColor, t.sidebar);
      expect(theme.navigationDrawerTheme.backgroundColor, t.sidebar);
      final shape =
          theme.navigationRailTheme.indicatorShape! as RoundedRectangleBorder;
      expect(shape.borderRadius, BorderRadius.circular(t.radiusSm));
    });

    test('$name buttons: compact radiusMd, hover rowHover, primary only', () {
      final filled = theme.filledButtonTheme.style!;
      expect(filled.backgroundColor!.resolve({}), t.primary);
      expect(
        filled.backgroundColor!.resolve({WidgetState.hovered}),
        t.primaryHover,
      );
      expect(
        filled.backgroundColor!.resolve({WidgetState.pressed}),
        t.primaryActive,
      );
      expect(
        filled.backgroundColor!.resolve({WidgetState.disabled}),
        t.bgDisabled,
      );
      expect(filled.foregroundColor!.resolve({}), t.primaryOn);
      expect(filled.minimumSize!.resolve({}), Size(0, t.controlMd));
      final filledShape = filled.shape!.resolve({})! as RoundedRectangleBorder;
      expect(filledShape.borderRadius, BorderRadius.circular(t.radiusMd));

      final outlined = theme.outlinedButtonTheme.style!;
      expect(outlined.backgroundColor!.resolve({}), t.surface);
      expect(
        outlined.backgroundColor!.resolve({WidgetState.hovered}),
        t.rowHover,
      );
      expect(outlined.side!.resolve({})!.color, hc ? t.border : t.borderSubtle);
      expect(outlined.side!.resolve({})!.width, hc ? 2 : 1);
      final outlinedShape =
          outlined.shape!.resolve({})! as RoundedRectangleBorder;
      expect(outlinedShape.borderRadius, BorderRadius.circular(t.radiusMd));

      final textBtn = theme.textButtonTheme.style!;
      expect(textBtn.backgroundColor!.resolve({}), t.transparent);
      expect(
        textBtn.backgroundColor!.resolve({WidgetState.hovered}),
        t.rowHover,
      );
      expect(textBtn.foregroundColor!.resolve({}), t.primary);

      final icon = theme.iconButtonTheme.style!;
      expect(icon.backgroundColor!.resolve({WidgetState.hovered}), t.rowHover);
      expect(
        icon.backgroundColor!.resolve({WidgetState.selected}),
        t.rowSelected,
      );
      expect(icon.foregroundColor!.resolve({}), t.textMuted);
      expect(icon.side!.resolve({}), BorderSide.none);
    });

    test('$name input theme uses input tokens', () {
      final input = theme.inputDecorationTheme;
      expect(input.filled, isTrue);
      expect(input.fillColor, t.inputBg);
      expect(input.constraints!.minHeight, t.controlMd);
      final focused = input.focusedBorder! as OutlineInputBorder;
      expect(focused.borderSide.color, t.inputBorderFocus);
      expect(focused.borderSide.width, hc ? 3 : 2);
      expect(focused.borderRadius, BorderRadius.circular(t.radiusMd));
      final enabled = input.enabledBorder! as OutlineInputBorder;
      expect(enabled.borderSide.color, t.inputBorder);
      expect(enabled.borderSide.width, hc ? 2 : 1);
      expect(enabled.borderRadius, BorderRadius.circular(t.radiusMd));
      expect(input.hintStyle!.color, t.textMuted);
      expect(input.errorStyle!.color, t.dangerText);
      expect(theme.textSelectionTheme.selectionColor, t.selection);
    });
  }

  test('segmented button uses flat v3 styling', () {
    final t = AppTokens.light;
    final style = _light.segmentedButtonTheme.style!;
    expect(style.backgroundColor!.resolve({}), t.surface);
    expect(style.backgroundColor!.resolve({WidgetState.hovered}), t.rowHover);
    expect(
      style.backgroundColor!.resolve({WidgetState.selected}),
      t.rowSelected,
    );
    expect(style.side!.resolve({}), BorderSide.none);
    final hcStyle = AppTheme.highContrastLight().segmentedButtonTheme.style!;
    expect(hcStyle.side!.resolve({})!.width, 2);
  });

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
}
