part of 'app_theme.dart';

CheckboxThemeData _checkboxTheme(AppTokens t, bool hc) {
  return CheckboxThemeData(
    fillColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) {
        return states.contains(WidgetState.selected) ? t.bgDisabled : _clear(t);
      }
      if (states.contains(WidgetState.selected)) {
        return states.contains(WidgetState.pressed)
            ? t.primaryActive
            : t.primary;
      }
      return _clear(t);
    }),
    checkColor: WidgetStatePropertyAll(t.primaryOn),
    side: BorderSide(color: t.border, width: hc ? 3 : 2),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(t.radiusSm / 2),
    ),
  );
}

RadioThemeData _radioTheme(AppTokens t, bool hc) {
  return RadioThemeData(
    fillColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) return t.textDisabled;
      if (states.contains(WidgetState.selected)) return t.primary;
      return t.border;
    }),
    side: BorderSide(color: t.border, width: hc ? 3 : 2),
  );
}

SwitchThemeData _switchTheme(AppTokens t, bool hc) {
  return SwitchThemeData(
    trackColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) return t.bgDisabled;
      if (states.contains(WidgetState.selected)) {
        return states.contains(WidgetState.hovered)
            ? t.primaryHover
            : t.primary;
      }
      return t.surfaceRaised;
    }),
    thumbColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) return t.textDisabled;
      if (states.contains(WidgetState.selected)) return t.primaryOn;
      return t.border;
    }),
    trackOutlineColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected) ? _clear(t) : t.border,
    ),
    trackOutlineWidth: WidgetStatePropertyAll(hc ? 2 : 1),
  );
}

TabBarThemeData _tabBarTheme(AppTokens t, bool hc) {
  return TabBarThemeData(
    labelColor: t.text,
    unselectedLabelColor: t.textMuted,
    indicatorColor: t.primary,
    dividerColor: t.borderSubtle,
    dividerHeight: hc ? 2 : 1,
    indicatorSize: TabBarIndicatorSize.label,
    labelStyle: _labelStyle(t),
    unselectedLabelStyle: _labelStyle(t),
    overlayColor: WidgetStatePropertyAll(_clear(t)),
  );
}

NavigationRailThemeData _navRailTheme(AppTokens t) {
  return NavigationRailThemeData(
    backgroundColor: t.sidebar,
    elevation: 0,
    indicatorColor: t.sidebarActive,
    indicatorShape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(t.radiusMd),
    ),
    selectedIconTheme: IconThemeData(color: t.sidebarText, size: t.iconMd),
    unselectedIconTheme: IconThemeData(
      color: t.sidebarTextMuted,
      size: t.iconMd,
    ),
    selectedLabelTextStyle: _labelStyle(t).copyWith(color: t.sidebarText),
    unselectedLabelTextStyle: _labelStyle(t)
        .copyWith(color: t.sidebarTextMuted),
  );
}

NavigationDrawerThemeData _navDrawerTheme(AppTokens t) {
  return NavigationDrawerThemeData(
    backgroundColor: t.sidebar,
    surfaceTintColor: _clear(t),
    elevation: 0,
    indicatorColor: t.sidebarActive,
    indicatorShape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(t.radiusMd),
    ),
    labelTextStyle: WidgetStatePropertyAll(
      _labelStyle(t).copyWith(color: t.sidebarText),
    ),
    iconTheme: WidgetStatePropertyAll(
      IconThemeData(size: t.iconMd, color: t.sidebarText),
    ),
  );
}

NavigationBarThemeData _navBarTheme(AppTokens t) {
  return NavigationBarThemeData(
    backgroundColor: t.sidebar,
    surfaceTintColor: _clear(t),
    elevation: 0,
    indicatorColor: t.sidebarActive,
    indicatorShape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(t.radiusMd),
    ),
    labelTextStyle: WidgetStateProperty.resolveWith(
      (states) => _labelStyle(t).copyWith(
        color: states.contains(WidgetState.selected)
            ? t.sidebarText
            : t.sidebarTextMuted,
      ),
    ),
    iconTheme: WidgetStateProperty.resolveWith(
      (states) => IconThemeData(
        size: t.iconMd,
        color: states.contains(WidgetState.selected)
            ? t.sidebarText
            : t.sidebarTextMuted,
      ),
    ),
  );
}
