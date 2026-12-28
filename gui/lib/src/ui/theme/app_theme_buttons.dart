part of 'app_theme.dart';

ButtonStyle _filledButtonStyle(AppTokens t, bool highContrast) {
  return ButtonStyle(
    elevation: const WidgetStatePropertyAll(0),
    backgroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) return t.bgDisabled;
      if (states.contains(WidgetState.pressed)) return t.primaryActive;
      if (states.contains(WidgetState.hovered)) return t.primaryHover;
      return t.primary;
    }),
    foregroundColor: WidgetStateProperty.resolveWith(
      (states) =>
          states.contains(WidgetState.disabled) ? t.textDisabled : t.primaryOn,
    ),
    overlayColor: WidgetStatePropertyAll(_clear(t)),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(t.radiusMd)),
    ),
    minimumSize: WidgetStatePropertyAll(Size(0, t.controlMd)),
    padding: WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: t.space3, vertical: t.space1),
    ),
    textStyle: WidgetStatePropertyAll(_labelStyle(t)),
    animationDuration: t.durationFast,
  );
}

ButtonStyle _outlinedButtonStyle(AppTokens t, bool highContrast) {
  return ButtonStyle(
    elevation: const WidgetStatePropertyAll(0),
    backgroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) return t.bgDisabled;
      if (states.contains(WidgetState.pressed)) return t.overlayActive;
      if (states.contains(WidgetState.hovered)) return t.rowHover;
      return t.surface;
    }),
    foregroundColor: WidgetStateProperty.resolveWith(
      (states) =>
          states.contains(WidgetState.disabled) ? t.textDisabled : t.text,
    ),
    overlayColor: WidgetStatePropertyAll(_clear(t)),
    side: WidgetStateProperty.resolveWith((states) {
      if (highContrast) {
        final color = states.contains(WidgetState.disabled)
            ? t.borderSubtle
            : t.border;
        return BorderSide(color: color, width: 2);
      }
      return BorderSide(color: t.borderSubtle, width: 1);
    }),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(t.radiusMd)),
    ),
    minimumSize: WidgetStatePropertyAll(Size(0, t.controlMd)),
    padding: WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: t.space3, vertical: t.space1),
    ),
    textStyle: WidgetStatePropertyAll(_labelStyle(t)),
    animationDuration: t.durationFast,
  );
}

ButtonStyle _textButtonStyle(AppTokens t, bool highContrast) {
  return ButtonStyle(
    backgroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) return t.bgDisabled;
      if (states.contains(WidgetState.pressed)) return t.overlayActive;
      if (states.contains(WidgetState.hovered)) return t.rowHover;
      return _clear(t);
    }),
    foregroundColor: WidgetStateProperty.resolveWith(
      (states) =>
          states.contains(WidgetState.disabled) ? t.textDisabled : t.primary,
    ),
    overlayColor: WidgetStatePropertyAll(_clear(t)),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(t.radiusMd)),
    ),
    minimumSize: WidgetStatePropertyAll(Size(0, t.controlMd)),
    padding: WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: t.space3, vertical: t.space1),
    ),
    textStyle: WidgetStatePropertyAll(_labelStyle(t)),
    animationDuration: t.durationFast,
  );
}

ButtonStyle _iconButtonStyle(AppTokens t, bool highContrast) {
  return ButtonStyle(
    minimumSize: WidgetStatePropertyAll(Size(t.controlMd, t.controlMd)),
    padding: WidgetStatePropertyAll(EdgeInsets.all(t.space2)),
    iconSize: WidgetStatePropertyAll(t.iconMd),
    foregroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) return t.textDisabled;
      if (states.contains(WidgetState.pressed)) return t.primaryActive;
      if (states.contains(WidgetState.selected)) return t.primary;
      return t.textMuted;
    }),
    backgroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) return _clear(t);
      if (states.contains(WidgetState.pressed)) return t.overlayActive;
      if (states.contains(WidgetState.selected)) return t.rowSelected;
      if (states.contains(WidgetState.hovered)) return t.rowHover;
      return _clear(t);
    }),
    overlayColor: WidgetStatePropertyAll(_clear(t)),
    side: const WidgetStatePropertyAll(BorderSide.none),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(t.radiusMd)),
    ),
    animationDuration: t.durationFast,
  );
}

ButtonStyle _segmentedButtonStyle(AppTokens t, bool highContrast) {
  return ButtonStyle(
    backgroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) return t.bgDisabled;
      if (states.contains(WidgetState.selected)) return t.rowSelected;
      if (states.contains(WidgetState.pressed)) return t.overlayActive;
      if (states.contains(WidgetState.hovered)) return t.rowHover;
      return t.surface;
    }),
    foregroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) return t.textDisabled;
      if (states.contains(WidgetState.selected)) return t.primary;
      return t.text;
    }),
    overlayColor: WidgetStatePropertyAll(_clear(t)),
    side: WidgetStatePropertyAll(
      highContrast ? BorderSide(color: t.border, width: 2) : BorderSide.none,
    ),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(t.radiusMd)),
    ),
    minimumSize: WidgetStatePropertyAll(Size(0, t.controlMd)),
    padding: WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: t.space3, vertical: t.space1),
    ),
    textStyle: WidgetStatePropertyAll(_labelStyle(t)),
    animationDuration: t.durationFast,
  );
}

OutlineInputBorder _outlineBorder(AppTokens t, Color color, double width) {
  return OutlineInputBorder(
    borderRadius: BorderRadius.circular(t.radiusMd),
    borderSide: BorderSide(color: color, width: width),
  );
}

InputDecorationThemeData _inputTheme(AppTokens t, bool hc) {
  final base = hc ? 1.0 : 0.0;
  return InputDecorationThemeData(
    filled: true,
    fillColor: t.inputBg,
    isDense: true,
    contentPadding: EdgeInsets.symmetric(
      horizontal: t.space3,
      vertical: t.space1,
    ),
    constraints: BoxConstraints(minHeight: t.controlMd),
    hintStyle: _bodyStyle(t).copyWith(color: t.textMuted),
    labelStyle: _labelStyle(t).copyWith(color: t.textMuted),
    floatingLabelStyle: _labelStyle(t).copyWith(color: t.primary),
    helperStyle: _metaStyle(t).copyWith(color: t.textMuted),
    errorStyle: _metaStyle(t).copyWith(color: t.dangerText),
    errorMaxLines: 3,
    border: _outlineBorder(t, t.inputBorder, 1 + base),
    enabledBorder: _outlineBorder(t, t.inputBorder, 1 + base),
    focusedBorder: _outlineBorder(t, t.inputBorderFocus, 2 + base),
    errorBorder: _outlineBorder(t, t.danger, 1 + base),
    focusedErrorBorder: _outlineBorder(t, t.danger, 2 + base),
    disabledBorder: _outlineBorder(t, t.borderSubtle, 1 + base),
    prefixIconColor: t.textMuted,
    suffixIconColor: t.textMuted,
  );
}

TextSelectionThemeData _textSelectionTheme(AppTokens t) {
  return TextSelectionThemeData(
    cursorColor: t.primary,
    selectionColor: t.selection,
    selectionHandleColor: t.primary,
  );
}
