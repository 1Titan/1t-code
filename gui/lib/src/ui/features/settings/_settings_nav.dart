part of 'settings_page.dart';

/// 左侧分组导航项：扁平行（hover `rowHover`、选中 `rowSelected` + 左 2px
/// `primary` 竖条），无描边无阴影。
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
        width: 2,
        decoration: BoxDecoration(
          color: t.primary,
          borderRadius: BorderRadius.circular(1),
        ),
      ),
    );
  }

  Widget _labelRow(AppTokens t) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: t.space3),
      child: Row(
        children: [
          Icon(
            group.icon,
            size: t.iconSm,
            color: selected ? t.primary : t.textMuted,
          ),
          SizedBox(width: t.space2),
          Expanded(
            child: Text(
              tr(group.labelKey),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected ? t.text : t.textMuted,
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
    final radius = BorderRadius.circular(t.radiusSm);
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
                      color: selected ? t.rowSelected : t.transparent,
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

/// 窄屏顶部横向分组 chips：扁平圆角行，选中 `rowSelected` + 文本主色。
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
    final radius = BorderRadius.circular(t.radiusSm);
    return Padding(
      padding: EdgeInsets.only(right: t.space1),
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
              color: selected ? t.rowSelected : t.transparent,
              borderRadius: radius,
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
                    color: selected ? t.text : t.textMuted,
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
