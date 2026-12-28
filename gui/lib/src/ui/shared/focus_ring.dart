import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

/// 键盘 focus-visible 焦点环：仅键盘导航聚焦后代时绘制 `inputBorderFocus` 描边。
///
/// v3：2px `inputBorderFocus`（= `focusRing`）+ 2px 偏移（高对比 3px），
/// 向外绘制不改变布局尺寸，不被子级 clip 裁切。
class FocusRing extends StatefulWidget {
  /// 创建焦点环容器。
  const FocusRing({super.key, required this.child, this.borderRadius});

  /// 被包裹的可聚焦内容。
  final Widget child;

  /// 跟随子组件的圆角；默认 `radiusMd`。
  final BorderRadius? borderRadius;

  @override
  State<FocusRing> createState() => _FocusRingState();
}

class _FocusRingState extends State<FocusRing> {
  bool _focused = false;

  void _onFocusChange(bool focused) {
    if (_focused != focused) setState(() => _focused = focused);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final highlight =
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    final visible = _focused && highlight;
    final highContrast = MediaQuery.highContrastOf(context);
    final width = highContrast ? 3.0 : tokens.focusRingWidth;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: _onFocusChange,
      child: CustomPaint(
        foregroundPainter: visible
            ? _FocusRingPainter(
                color: tokens.inputBorderFocus,
                width: width,
                offset: tokens.focusRingOffset,
                borderRadius:
                    widget.borderRadius ??
                    BorderRadius.circular(tokens.radiusMd),
              )
            : null,
        child: widget.child,
      ),
    );
  }
}

class _FocusRingPainter extends CustomPainter {
  const _FocusRingPainter({
    required this.color,
    required this.width,
    required this.offset,
    required this.borderRadius,
  });

  final Color color;
  final double width;
  final double offset;
  final BorderRadius borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final inflate = offset + width / 2;
    final rect = Rect.fromLTWH(0, 0, size.width, size.height).inflate(inflate);
    final radius = Radius.circular(borderRadius.topLeft.x + inflate);
    final rrect = RRect.fromRectAndRadius(rect, radius);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = color;
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _FocusRingPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.width != width ||
      oldDelegate.offset != offset ||
      oldDelegate.borderRadius != borderRadius;
}

/// 可聚焦点击表面：封装 hover/active 反馈、Enter/Space 激活、焦点环与按钮语义。
class FocusableAction extends StatelessWidget {
  /// 创建可聚焦点击表面。
  const FocusableAction({
    super.key,
    required this.child,
    this.onTap,
    this.semanticLabel,
    this.expanded,
    this.selected,
    this.borderRadius,
  });

  /// 内容。
  final Widget child;

  /// 激活回调；为 null 时呈禁用态且不可聚焦。
  final VoidCallback? onTap;

  /// 屏幕阅读器标签；提供时子节点语义被排除，避免重复朗读。
  final String? semanticLabel;

  /// 展开状态语义；非折叠控件传 null。
  final bool? expanded;

  /// 选中状态语义；非可选中控件传 null。
  final bool? selected;

  /// 圆角；默认 `radiusMd`。
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final enabled = onTap != null;
    final radius = borderRadius ?? BorderRadius.circular(tokens.radiusMd);
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: semanticLabel,
      expanded: expanded,
      selected: selected,
      onTap: onTap,
      excludeSemantics: semanticLabel != null,
      child: FocusRing(
        borderRadius: radius,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            excludeFromSemantics: true,
            borderRadius: radius,
            hoverColor: tokens.rowHover,
            highlightColor: tokens.overlayActive,
            focusColor: tokens.transparent,
            splashFactory: NoSplash.splashFactory,
            child: child,
          ),
        ),
      ),
    );
  }
}
