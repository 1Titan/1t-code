part of 'settings_page.dart';

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.group,
    required this.selected,
    required this.onTap,
  });

  final _SettingsGroupDef group;
  final bool selected;
  final VoidCallback onTap;

  Widget _bar(AppTokens t) {
    return Positioned(
      left: 0,
      top: 8,
      bottom: 8,
      child: Container(
        width: 3,
        decoration: BoxDecoration(
          color: t.primary,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  Widget _labelRow(AppTokens t) {
    final fg = selected ? t.text : t.textMuted;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: t.space3),
      child: Row(
        children: [
          Icon(group.icon, size: 16, color: selected ? t.primary : t.textMuted),
          SizedBox(width: t.space2),
          Expanded(
            child: Text(
              tr(group.labelKey),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: t.textBody,
                fontWeight: selected ? t.weightSemibold : t.weightMedium,
                height: t.leadingNormal,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final radius = BorderRadius.circular(_kControlRadius);
    return Padding(
      padding: EdgeInsets.only(bottom: 2),
      child: FocusableAction(
        key: Key('settings-nav-${group.id}'),
        semanticLabel: tr(group.labelKey),
        selected: selected,
        borderRadius: radius,
        onTap: onTap,
        child: ExcludeSemantics(
          child: SizedBox(
            height: _kNavItemHeight,
            child: Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: selected
                          ? t.primarySubtle
                          : t.surface.withValues(alpha: 0),
                      borderRadius: radius,
                    ),
                  ),
                ),
                if (selected) _bar(t),
                _labelRow(t),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavChip extends StatelessWidget {
  const _NavChip({
    required this.group,
    required this.selected,
    required this.onTap,
  });

  final _SettingsGroupDef group;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final radius = BorderRadius.circular(t.radiusFull);
    return Padding(
      padding: EdgeInsets.only(right: t.space2),
      child: FocusableAction(
        key: Key('settings-nav-${group.id}'),
        semanticLabel: tr(group.labelKey),
        selected: selected,
        borderRadius: radius,
        onTap: onTap,
        child: ExcludeSemantics(
          child: Container(
            height: 32,
            padding: EdgeInsets.symmetric(horizontal: t.space3),
            decoration: BoxDecoration(
              color: selected ? t.primarySubtle : t.surface,
              borderRadius: radius,
              border: Border.all(color: selected ? t.primary : t.borderSubtle),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  group.icon,
                  size: 14,
                  color: selected ? t.primary : t.textMuted,
                ),
                SizedBox(width: t.space1),
                Text(
                  tr(group.labelKey),
                  style: TextStyle(
                    color: selected ? t.primary : t.text,
                    fontSize: t.textCode,
                    fontWeight: selected ? t.weightSemibold : t.weightMedium,
                    height: t.leadingCode,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
