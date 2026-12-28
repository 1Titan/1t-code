part of 'sidebar_nav.dart';

/// 扁平行按钮：32/36 高、无描边无阴影，hover 走 `rowHover`。
class _FlatRowButton extends StatelessWidget {
  const _FlatRowButton({
    required this.actionKey,
    required this.icon,
    required this.label,
    required this.onTap,
    this.trailing,
    this.tooltip,
    this.semanticLabel,
    this.iconColor,
    this.height = _entryHeight,
    this.radius,
  });

  final Key actionKey;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? trailing;
  final String? tooltip;
  final String? semanticLabel;
  final Color? iconColor;
  final double height;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final body = FocusableAction(
      key: actionKey,
      semanticLabel: semanticLabel ?? label,
      borderRadius: BorderRadius.circular(radius ?? t.radiusSm),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              Icon(
                icon,
                size: t.iconSm,
                color: iconColor ?? t.sidebarTextMuted,
              ),
              SizedBox(width: t.space2),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.sidebarText,
                    fontSize: t.textSm,
                    fontWeight: t.weightMedium,
                    height: 1.4,
                  ),
                ),
              ),
              if (trailing != null) ...[
                SizedBox(width: t.space2),
                Flexible(
                  child: Text(
                    trailing!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.sidebarTextMuted,
                      fontSize: t.textMeta,
                      fontFeatures: AppTokens.tabularFeatures,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    final tip = tooltip;
    if (tip == null) return body;
    return Tooltip(message: tip, excludeFromSemantics: true, child: body);
  }
}

class _ThemeIconButton extends StatelessWidget {
  const _ThemeIconButton({
    super.key,
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  final AppThemeMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final tooltip = tr(sidebarThemeKey(mode));
    return Tooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: FocusableAction(
        semanticLabel: tooltip,
        selected: selected,
        borderRadius: BorderRadius.circular(t.radiusSm),
        onTap: onTap,
        child: SizedBox(
          width: _themeIconSize,
          height: _themeIconSize,
          child: Center(
            child: Icon(
              sidebarThemeIcon(mode),
              size: t.iconSm,
              color: selected ? t.primary : t.sidebarTextMuted,
            ),
          ),
        ),
      ),
    );
  }
}

class _SessionSearchField extends StatefulWidget {
  const _SessionSearchField({required this.sessions});

  final SessionController sessions;

  @override
  State<_SessionSearchField> createState() => _SessionSearchFieldState();
}

class _SessionSearchFieldState extends State<_SessionSearchField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.sessions.query,
  );

  @override
  void initState() {
    super.initState();
    widget.sessions.addListener(_syncFromController);
  }

  @override
  void didUpdateWidget(covariant _SessionSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.sessions, widget.sessions)) {
      oldWidget.sessions.removeListener(_syncFromController);
      widget.sessions.addListener(_syncFromController);
      _controller.text = widget.sessions.query;
    }
  }

  @override
  void dispose() {
    widget.sessions.removeListener(_syncFromController);
    _controller.dispose();
    super.dispose();
  }

  void _syncFromController() {
    if (!mounted) return;
    if (_controller.text != widget.sessions.query) {
      _controller.value = TextEditingValue(
        text: widget.sessions.query,
        selection: TextSelection.collapsed(
          offset: widget.sessions.query.length,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final radius = BorderRadius.circular(t.radiusSm);
    final textStyle = TextStyle(
      color: t.sidebarText,
      fontSize: t.textSm,
      height: 1.4,
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _searchHeight),
      child: TextField(
        key: const Key('sidebar-session-search'),
        controller: _controller,
        onChanged: widget.sessions.setQuery,
        style: textStyle,
        decoration: InputDecoration(
          hintText: tr('gui.shell.sessionSearch'),
          hintStyle: textStyle.copyWith(color: t.sidebarTextMuted),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 30,
            minHeight: 20,
          ),
          prefixIcon: Padding(
            padding: const EdgeInsets.only(left: 8, right: 6),
            child: Icon(Icons.search, size: 16, color: t.sidebarTextMuted),
          ),
          isDense: true,
          filled: false,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 7,
          ),
          border: OutlineInputBorder(
            borderRadius: radius,
            borderSide: BorderSide(color: t.borderSubtle),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: BorderSide(color: t.borderSubtle),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: BorderSide(color: t.focusRing, width: 1.5),
          ),
        ),
      ),
    );
  }
}
