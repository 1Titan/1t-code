part of 'composer_bar.dart';

/// 工具栏扁平触发按钮：无描边无底，hover `rowHover`，不进入 Tab 序列。
class _ToolbarTrigger extends StatelessWidget {
  const _ToolbarTrigger({
    required this.label,
    required this.onTap,
    required this.child,
  });

  final String label;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: ExcludeFocus(
        child: Tooltip(
          message: label,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              canRequestFocus: false,
              excludeFromSemantics: true,
              borderRadius: BorderRadius.circular(t.radiusMd),
              hoverColor: t.rowHover,
              highlightColor: t.overlayActive,
              focusColor: t.transparent,
              splashFactory: NoSplash.splashFactory,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: t.controlMd,
                  minHeight: t.controlMd,
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: t.space2),
                  child: Center(widthFactor: 1, child: child),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 圆形发送/停止按钮：36px 视觉 + 4px 命中区，带焦点环与完整语义。
class _SendButton extends StatefulWidget {
  const _SendButton({
    required this.label,
    required this.icon,
    required this.iconSize,
    required this.background,
    required this.hover,
    required this.active,
    required this.foreground,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final double iconSize;
  final Color background;
  final Color hover;
  final Color active;
  final Color foreground;
  final VoidCallback? onPressed;

  @override
  State<_SendButton> createState() => _SendButtonState();
}

class _SendButtonState extends State<_SendButton> {
  bool _hovered = false;
  bool _pressed = false;

  Color _fill() {
    if (widget.onPressed == null) return widget.background;
    if (_pressed) return widget.active;
    if (_hovered) return widget.hover;
    return widget.background;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final enabled = widget.onPressed != null;
    return Semantics(
      key: const Key('composer-send'),
      button: true,
      enabled: enabled,
      label: widget.label,
      onTap: widget.onPressed,
      excludeSemantics: true,
      child: FocusRing(
        borderRadius: BorderRadius.circular(_sendButtonSize),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: widget.onPressed,
            onHover: (value) => setState(() => _hovered = value),
            onHighlightChanged: (value) => setState(() => _pressed = value),
            customBorder: const CircleBorder(),
            excludeFromSemantics: true,
            hoverColor: t.transparent,
            highlightColor: t.transparent,
            focusColor: t.transparent,
            splashFactory: NoSplash.splashFactory,
            child: Padding(
              padding: EdgeInsets.all(t.space1),
              child: AnimatedContainer(
                duration: reduceMotion ? Duration.zero : t.durationFast,
                curve: t.easeStandard,
                width: _sendButtonSize,
                height: _sendButtonSize,
                decoration: BoxDecoration(
                  color: _fill(),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(
                  widget.icon,
                  size: widget.iconSize,
                  color: widget.foreground,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
