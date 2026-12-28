import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'focus_ring.dart';

/// 按钮视觉变体。
enum AppButtonVariant { primary, secondary, ghost, danger }

/// 按钮尺寸刻度（对应高度 32/36/40）。
enum AppButtonSize { small, medium, large }

const _padSmall = 8.0;
const _padMedium = 12.0;
const _padLarge = 16.0;
const _loadingGlyph = 14.0;

class _ButtonPalette {
  const _ButtonPalette({
    required this.background,
    required this.hover,
    required this.active,
    required this.foreground,
    this.border,
  });

  final Color background;
  final Color hover;
  final Color active;
  final Color foreground;
  final Color? border;
}

/// 应用统一按钮：支持四变体、三尺寸、图标、加载与禁用态。
///
/// v3：圆角 `radiusMd`(10)、高度 32/36/40；`primary`/`danger` 为实心，
/// `secondary` 为 `surface` + 1px `borderSubtle`，`ghost` 无底无描边。
class AppButton extends StatefulWidget {
  /// 创建按钮。
  const AppButton({
    super.key,
    required this.label,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.medium,
    this.icon,
    this.loading = false,
    this.onPressed,
    this.autofocus = false,
  });

  /// 按钮文案。
  final String label;

  /// 视觉变体。
  final AppButtonVariant variant;

  /// 尺寸刻度。
  final AppButtonSize size;

  /// 可选前置图标。
  final IconData? icon;

  /// 加载中：显示 spinner、拦截点击并保留原宽。
  final bool loading;

  /// 点击回调；为 null 时禁用。
  final VoidCallback? onPressed;

  /// 是否自动获取初始焦点（用于对话框首个安全操作）。
  final bool autofocus;

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  bool _hovered = false;
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.loading;

  _ButtonPalette _palette(AppTokens t) {
    final disabled = !_enabled;
    switch (widget.variant) {
      case AppButtonVariant.primary:
        return _ButtonPalette(
          background: disabled ? t.bgDisabled : t.primary,
          hover: t.primaryHover,
          active: t.primaryActive,
          foreground: disabled ? t.textDisabled : t.primaryOn,
        );
      case AppButtonVariant.secondary:
        return _ButtonPalette(
          background: disabled ? t.bgDisabled : t.surface,
          hover: t.rowHover,
          active: t.overlayActive,
          foreground: disabled ? t.textDisabled : t.text,
          border: t.borderSubtle,
        );
      case AppButtonVariant.ghost:
        return _ButtonPalette(
          background: t.transparent,
          hover: t.rowHover,
          active: t.overlayActive,
          foreground: disabled ? t.textDisabled : t.text,
        );
      case AppButtonVariant.danger:
        return _ButtonPalette(
          background: disabled ? t.bgDisabled : t.danger,
          hover: t.dangerHover,
          active: t.dangerActive,
          foreground: disabled ? t.textDisabled : t.dangerOn,
        );
    }
  }

  Color _background(_ButtonPalette p, bool disabled) {
    if (disabled) return p.background;
    if (_pressed) return p.active;
    if (_hovered) return p.hover;
    return p.background;
  }

  EdgeInsets _padding(AppTokens t) {
    switch (widget.size) {
      case AppButtonSize.small:
        return EdgeInsets.symmetric(horizontal: _padSmall, vertical: t.space1);
      case AppButtonSize.medium:
        return EdgeInsets.symmetric(horizontal: _padMedium, vertical: t.space1);
      case AppButtonSize.large:
        return EdgeInsets.symmetric(horizontal: _padLarge, vertical: t.space2);
    }
  }

  double _minHeight(AppTokens t) {
    switch (widget.size) {
      case AppButtonSize.small:
        return t.controlMd;
      case AppButtonSize.medium:
        return t.rowStandard;
      case AppButtonSize.large:
        return t.controlLg;
    }
  }

  TextStyle _textStyle(AppTokens t, Color color) {
    final small = widget.size == AppButtonSize.small;
    final strong =
        widget.variant == AppButtonVariant.primary ||
        widget.variant == AppButtonVariant.danger;
    return TextStyle(
      color: color,
      fontFamily: AppTokens.fontText.first,
      fontFamilyFallback: AppTokens.fontText.sublist(1),
      fontSize: small ? t.textCode : t.textBody,
      fontWeight: strong && _enabled ? t.weightSemibold : t.weightMedium,
      height: small ? t.leadingCompact : t.leadingLabel,
      fontFeatures: AppTokens.tabularFeatures,
    );
  }

  Widget _content(AppTokens t, Color fg) {
    final small = widget.size == AppButtonSize.small;
    final iconSize = small ? t.iconSm : 18.0;
    final label = Text(widget.label, style: _textStyle(t, fg));
    if (widget.icon == null) return label;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(widget.icon, size: iconSize, color: fg),
        SizedBox(width: small ? t.space1 : t.space2),
        Flexible(child: label),
      ],
    );
  }

  Widget _loadingRow(AppTokens t, Color fg) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: _loadingGlyph,
          height: _loadingGlyph,
          child: CircularProgressIndicator(strokeWidth: 2, color: fg),
        ),
        SizedBox(width: t.space2),
        Text(widget.label, style: _textStyle(t, fg)),
      ],
    );
  }

  void _setState(VoidCallback change) {
    if (mounted) setState(change);
  }

  BoxDecoration _decoration(
    AppTokens t,
    _ButtonPalette p,
    bool enabled,
    bool highContrast,
  ) {
    final border = p.border;
    return BoxDecoration(
      color: _background(p, !enabled),
      borderRadius: BorderRadius.circular(t.radiusMd),
      border: border == null
          ? null
          : Border.all(color: border, width: highContrast ? 2 : 1),
    );
  }

  Widget _box(
    AppTokens t,
    _ButtonPalette p,
    bool enabled,
    bool highContrast,
    Duration duration,
  ) {
    return AnimatedContainer(
      duration: duration,
      curve: t.easeStandard,
      constraints: BoxConstraints(
        minHeight: _minHeight(t),
        minWidth: t.controlSm,
      ),
      padding: _padding(t),
      decoration: _decoration(t, p, enabled, highContrast),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Opacity(
            opacity: widget.loading ? 0 : 1,
            child: _content(t, p.foreground),
          ),
          if (widget.loading) _loadingRow(t, p.foreground),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final enabled = _enabled;
    final p = _palette(t);
    final highContrast = MediaQuery.highContrastOf(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration = reduceMotion ? Duration.zero : t.durationFast;
    final radius = BorderRadius.circular(t.radiusMd);
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: widget.label,
      liveRegion: widget.loading,
      onTap: enabled ? widget.onPressed : null,
      excludeSemantics: true,
      child: FocusRing(
        borderRadius: radius,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: enabled ? widget.onPressed : null,
            autofocus: widget.autofocus,
            excludeFromSemantics: true,
            borderRadius: radius,
            splashFactory: NoSplash.splashFactory,
            hoverColor: t.transparent,
            highlightColor: t.transparent,
            focusColor: t.transparent,
            onHover: (v) => _setState(() => _hovered = v),
            onHighlightChanged: (v) => _setState(() => _pressed = v),
            child: AnimatedScale(
              scale: _pressed && enabled && !reduceMotion ? 0.98 : 1,
              duration: duration,
              curve: t.easeStandard,
              child: _box(t, p, enabled, highContrast, duration),
            ),
          ),
        ),
      ),
    );
  }
}

const _iconVisualSize = 36.0;
const _iconHitSize = 44.0;

/// 图标按钮：36px 视觉 / 44px 命中区，hover `rowHover`，必填 tooltip。
class AppIconButton extends StatefulWidget {
  /// 创建图标按钮。
  const AppIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onPressed,
    this.color,
    this.iconSize,
    this.autofocus = false,
  });

  /// 图标。
  final IconData icon;

  /// 无障碍标签与提示文案。
  final String tooltip;

  /// 点击回调；为 null 时禁用。
  final VoidCallback? onPressed;

  /// 图标颜色；默认 `textMuted`。
  final Color? color;

  /// 图标尺寸；默认 18。
  final double? iconSize;

  /// 是否自动获取焦点。
  final bool autofocus;

  @override
  State<AppIconButton> createState() => _AppIconButtonState();
}

class _AppIconButtonState extends State<AppIconButton> {
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final enabled = widget.onPressed != null;
    final fg = enabled ? (widget.color ?? t.textMuted) : t.textDisabled;
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: widget.tooltip,
      onTap: widget.onPressed,
      excludeSemantics: true,
      child: Tooltip(
        message: widget.tooltip,
        child: FocusRing(
          borderRadius: BorderRadius.circular(t.radiusFull),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: widget.onPressed,
              autofocus: widget.autofocus,
              excludeFromSemantics: true,
              customBorder: const CircleBorder(),
              splashFactory: NoSplash.splashFactory,
              hoverColor: t.rowHover,
              highlightColor: t.overlayActive,
              focusColor: t.transparent,
              child: SizedBox(
                width: _iconHitSize,
                height: _iconHitSize,
                child: Center(
                  child: SizedBox(
                    width: _iconVisualSize,
                    height: _iconVisualSize,
                    child: Center(
                      child: Icon(
                        widget.icon,
                        size: widget.iconSize ?? 18,
                        color: fg,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
