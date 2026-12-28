part of 'app_theme.dart';

BorderSide _panelSide(AppTokens t, bool hc) =>
    BorderSide(color: hc ? t.border : t.borderHairline, width: hc ? 2 : 1);

DialogThemeData _dialogTheme(AppTokens t, bool hc) {
  return DialogThemeData(
    backgroundColor: t.surfaceRaised,
    surfaceTintColor: t.surfaceRaised,
    shadowColor: t.shadowLg.color,
    elevation: hc ? 0 : 12,
    barrierColor: t.overlay,
    iconColor: t.textMuted,
    titleTextStyle: _titleStyle(t),
    contentTextStyle: _bodyStyle(t),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(t.radiusLg),
      side: _panelSide(t, hc),
    ),
  );
}

CardThemeData _cardTheme(AppTokens t, bool hc) {
  return CardThemeData(
    color: t.surface,
    surfaceTintColor: _clear(t),
    shadowColor: t.shadowSm.color,
    elevation: 0,
    margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(t.radiusLg),
      side: _panelSide(t, hc),
    ),
  );
}

PopupMenuThemeData _popupMenuTheme(AppTokens t, bool hc) {
  return PopupMenuThemeData(
    color: t.surfaceRaised,
    surfaceTintColor: t.surfaceRaised,
    shadowColor: t.shadowMd.color,
    elevation: hc ? 0 : 4,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(t.radiusMd),
      side: _panelSide(t, hc),
    ),
    textStyle: _labelStyle(t),
    labelTextStyle: WidgetStatePropertyAll(_labelStyle(t)),
    iconColor: t.text,
    iconSize: t.iconMd,
  );
}

MenuThemeData _menuTheme(AppTokens t, bool hc) {
  return MenuThemeData(
    style: MenuStyle(
      backgroundColor: WidgetStatePropertyAll(t.surfaceRaised),
      surfaceTintColor: WidgetStatePropertyAll(t.surfaceRaised),
      shadowColor: WidgetStatePropertyAll(t.shadowMd.color),
      elevation: WidgetStatePropertyAll(hc ? 0.0 : 4.0),
      padding: WidgetStatePropertyAll(EdgeInsets.all(t.space1)),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(t.radiusMd),
          side: _panelSide(t, hc),
        ),
      ),
    ),
  );
}

SnackBarThemeData _snackBarTheme(AppTokens t, bool hc) {
  return SnackBarThemeData(
    backgroundColor: t.surfaceRaised,
    contentTextStyle: _bodyStyle(t),
    actionTextColor: t.primary,
    disabledActionTextColor: t.textDisabled,
    closeIconColor: t.textMuted,
    elevation: hc ? 0 : 6,
    behavior: SnackBarBehavior.floating,
    insetPadding: EdgeInsets.all(t.space4),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(t.radiusMd),
      side: _panelSide(t, hc),
    ),
  );
}

TooltipThemeData _tooltipTheme(AppTokens t, bool hc) {
  return TooltipThemeData(
    decoration: BoxDecoration(
      color: t.text,
      borderRadius: BorderRadius.circular(t.radiusSm),
      border: Border.all(color: hc ? t.border : t.text, width: hc ? 2 : 1),
    ),
    textStyle: _metaStyle(t).copyWith(color: t.textInverse),
    padding: EdgeInsets.symmetric(horizontal: t.space2, vertical: t.space1),
    waitDuration: t.durationSlow,
    exitDuration: t.durationFast,
  );
}

ChipThemeData _chipTheme(AppTokens t, bool hc, Brightness brightness) {
  return ChipThemeData(
    backgroundColor: t.surface,
    selectedColor: t.primarySubtle,
    disabledColor: t.bgDisabled,
    checkmarkColor: t.primary,
    showCheckmark: true,
    labelStyle: _labelStyle(t),
    secondaryLabelStyle: _labelStyle(t),
    side: BorderSide(color: t.border, width: hc ? 2 : 1),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(t.radiusFull),
    ),
    padding: EdgeInsets.symmetric(horizontal: t.space2, vertical: t.space1),
    elevation: 0,
    pressElevation: 0,
    brightness: brightness,
  );
}

ListTileThemeData _listTileTheme(AppTokens t) {
  return ListTileThemeData(
    tileColor: t.surface,
    selectedTileColor: t.primarySubtle,
    textColor: t.text,
    iconColor: t.textMuted,
    selectedColor: t.primary,
    titleTextStyle: _bodyStyle(t),
    subtitleTextStyle: _metaStyle(t).copyWith(color: t.textMuted),
    leadingAndTrailingTextStyle: _metaStyle(t).copyWith(color: t.textMuted),
    contentPadding: EdgeInsets.symmetric(horizontal: t.space3),
    horizontalTitleGap: t.space2,
    minTileHeight: t.controlMd,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(t.radiusMd),
    ),
  );
}

DividerThemeData _dividerTheme(AppTokens t, bool hc) {
  return DividerThemeData(
    color: hc ? t.border : t.borderSubtle,
    thickness: hc ? 2 : 1,
    space: 0,
  );
}

ScrollbarThemeData _scrollbarTheme(AppTokens t, bool hc) {
  return ScrollbarThemeData(
    thickness: WidgetStatePropertyAll(hc ? t.space3 : t.space2),
    radius: Radius.circular(t.radiusFull),
    thumbColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.dragged) ||
          states.contains(WidgetState.hovered)) {
        return t.textMuted;
      }
      return t.border;
    }),
    trackColor: WidgetStatePropertyAll(_clear(t)),
    trackBorderColor: WidgetStatePropertyAll(_clear(t)),
  );
}

ProgressIndicatorThemeData _progressTheme(AppTokens t) {
  return ProgressIndicatorThemeData(
    color: t.primary,
    linearTrackColor: t.bgDisabled,
    circularTrackColor: t.bgDisabled,
  );
}
