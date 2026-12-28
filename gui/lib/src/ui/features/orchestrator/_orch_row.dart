import 'package:material_ui/material_ui.dart';

import '../../shared/shared.dart';
import '../../theme/theme.dart';

const _indicatorWidth = 2.0;

/// 行式可选外壳：无卡片/描边/阴影。
///
/// hover 使用 `rowHover`，选中行使用 `rowSelected` 底 + 左侧 2px `primary`
/// 竖条；焦点环走共享 `FocusRing`；语义为按钮 + 选中态 + 标签。
class OrchRow extends StatelessWidget {
  /// 创建行式可选外壳。
  const OrchRow({
    super.key,
    required this.selected,
    required this.semanticLabel,
    required this.onTap,
    required this.child,
    this.minHeight = 56,
  });

  /// 是否选中。
  final bool selected;

  /// 屏幕阅读器标签。
  final String semanticLabel;

  /// 点击/键盘激活回调。
  final VoidCallback onTap;

  /// 行内容。
  final Widget child;

  /// 行最小高度。
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final radius = BorderRadius.circular(t.radiusSm);
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: semanticLabel,
      onTap: onTap,
      child: FocusRing(
        borderRadius: radius,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            excludeFromSemantics: true,
            borderRadius: radius,
            hoverColor: t.rowHover,
            highlightColor: t.overlayActive,
            focusColor: t.transparent,
            splashFactory: NoSplash.splashFactory,
            child: _RowSurface(
              selected: selected,
              radius: radius,
              minHeight: minHeight,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// 行背景层：选中 `rowSelected` + 左 2px `primary` 竖条，普通行透明。
class _RowSurface extends StatelessWidget {
  /// 创建行背景层。
  const _RowSurface({
    required this.selected,
    required this.radius,
    required this.child,
    required this.minHeight,
  });

  /// 是否选中。
  final bool selected;

  /// 行圆角（`radiusSm`）。
  final BorderRadius radius;

  /// 行内容。
  final Widget child;

  /// 行最小高度。
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return DecoratedBox(
      key: const Key('orch-row-bg'),
      decoration: BoxDecoration(
        color: selected ? t.rowSelected : t.transparent,
        borderRadius: radius,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: minHeight),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: t.space3,
                  vertical: t.space2,
                ),
                child: child,
              ),
            ),
            if (selected)
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                child: SizedBox(
                  key: const Key('orch-row-indicator'),
                  width: _indicatorWidth,
                  child: ColoredBox(color: t.primary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 细发丝分隔线（行间）。
class OrchDivider extends StatelessWidget {
  /// 创建发丝分隔线。
  const OrchDivider({super.key, this.color});

  /// 分隔线颜色；默认 `divider`。
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Divider(height: 1, thickness: 1, color: color ?? t.divider);
  }
}
