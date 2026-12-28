import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

/// 平面表面容器：默认 `surface` 底 + `borderHairline`、无阴影，圆角 `radiusLg`(14)。
///
/// [selected] 时改用 `rowSelected` 底与 `primary` 描边（高对比 2px）。
/// [elevated] 仅用于浮层且必须 `bordered: false`（断言禁止描边与阴影叠加），
/// 高对比主题无阴影。
class SurfaceCard extends StatelessWidget {
  /// 创建表面卡片。
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding,
    this.selected = false,
    this.elevated = false,
    this.bordered = true,
    this.radius,
  }) : assert(!(elevated && bordered), 'elevated 与 bordered 不可同时为 true');

  /// 卡片内容。
  final Widget child;

  /// 内边距；默认 `space4`。
  final EdgeInsets? padding;

  /// 是否选中（附带 `Semantics(selected: true)`）。
  final bool selected;

  /// 是否添加浮层阴影（`shadowSm`，仅 `bordered: false` 时生效）。
  final bool elevated;

  /// 是否绘制 1px `borderHairline` 描边（选中态始终绘制 `primary` 描边）。
  final bool bordered;

  /// 圆角；默认 `radiusLg`(14)。
  final double? radius;

  Widget _content(AppTokens t) =>
      Padding(padding: padding ?? EdgeInsets.all(t.space4), child: child);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final highContrast = MediaQuery.highContrastOf(context);
    final edge = highContrast ? 2.0 : 1.0;
    final Border? border;
    if (selected) {
      border = Border.all(color: t.primary, width: edge);
    } else if (bordered) {
      border = Border.all(color: t.borderHairline, width: highContrast ? 2 : 1);
    } else {
      border = null;
    }
    final showShadow = elevated && !selected && !highContrast;
    return Semantics(
      container: true,
      selected: selected,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: selected ? t.rowSelected : t.surface,
          borderRadius: BorderRadius.circular(radius ?? t.radiusLg),
          border: border,
          boxShadow: showShadow ? [t.shadowSm] : null,
        ),
        child: _content(t),
      ),
    );
  }
}
