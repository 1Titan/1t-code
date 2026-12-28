import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

/// 表面卡片：默认 `surfaceRaised` + `borderHairline` + 14 圆角，无阴影。
///
/// [selected] 时改用 `primarySubtle` 底与 1px `primary` 描边（高对比 2px）；
/// [elevated] 为 true 时才叠加轻阴影（高对比主题无阴影）。
class SurfaceCard extends StatelessWidget {
  /// 创建表面卡片。
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding,
    this.selected = false,
    this.elevated = false,
    this.radius,
  });

  /// 卡片内容。
  final Widget child;

  /// 内边距；默认 `space4`。
  final EdgeInsets? padding;

  /// 是否选中（附带 `Semantics(selected: true)`）。
  final bool selected;

  /// 是否添加轻阴影（`shadowSm`）。
  final bool elevated;

  /// 圆角；默认 `radiusMd`（14），设置卡片可传 16。
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final highContrast = MediaQuery.highContrastOf(context);
    final borderWidth = highContrast ? 2.0 : 1.0;
    return Semantics(
      container: true,
      selected: selected,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: selected ? t.primarySubtle : t.surfaceRaised,
          borderRadius: BorderRadius.circular(radius ?? t.radiusMd),
          border: Border.all(
            color: selected ? t.primary : t.borderHairline,
            width: borderWidth,
          ),
          boxShadow: elevated && !highContrast ? [t.shadowSm] : null,
        ),
        child: Padding(
          padding: padding ?? EdgeInsets.all(t.space4),
          child: child,
        ),
      ),
    );
  }
}
