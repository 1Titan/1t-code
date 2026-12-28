import 'package:material_ui/material_ui.dart';

import '../../shared/shared.dart';
import '../../theme/theme.dart';

const _barInset = 8.0;
const _barWidth = 3.0;

/// 可选中的卡片外壳：左侧强调条 + 选中边框/底色 + 键盘焦点环 + 按钮/选中语义。
class OrchSelectableCard extends StatelessWidget {
  /// 创建可选卡片。
  const OrchSelectableCard({
    super.key,
    required this.selected,
    required this.semanticLabel,
    required this.onTap,
    required this.child,
    this.error = false,
  });

  /// 是否选中。
  final bool selected;

  /// 屏幕阅读器标签。
  final String semanticLabel;

  /// 点击/键盘激活回调。
  final VoidCallback onTap;

  /// 卡片内容。
  final Widget child;

  /// 是否出错（未选中时使用危险边框）。
  final bool error;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final highContrast = MediaQuery.highContrastOf(context);
    final radius = BorderRadius.circular(t.radiusMd);
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: semanticLabel,
      onTap: onTap,
      child: FocusRing(
        borderRadius: radius,
        child: _surface(t, highContrast, radius),
      ),
    );
  }

  Widget _surface(AppTokens t, bool highContrast, BorderRadius radius) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        excludeFromSemantics: true,
        borderRadius: radius,
        hoverColor: t.overlayHover,
        highlightColor: t.overlayActive,
        focusColor: t.focusRing.withValues(alpha: 0),
        splashFactory: NoSplash.splashFactory,
        child: DecoratedBox(
          decoration: _decoration(t, highContrast, radius),
          child: ClipRRect(borderRadius: radius, child: _stack(t)),
        ),
      ),
    );
  }

  BoxDecoration _decoration(
    AppTokens t,
    bool highContrast,
    BorderRadius radius,
  ) {
    final borderColor = selected
        ? t.primary
        : (error ? t.danger.withValues(alpha: 0.3) : t.borderHairline);
    final borderWidth = highContrast ? 2.0 : 1.0;
    return BoxDecoration(
      color: selected ? t.primarySubtle : t.surfaceRaised,
      borderRadius: radius,
      border: Border.all(color: borderColor, width: borderWidth),
      boxShadow: highContrast ? null : [t.shadowSm],
    );
  }

  Widget _stack(AppTokens t) {
    return Stack(
      children: [
        Padding(padding: EdgeInsets.all(t.space3), child: child),
        if (selected)
          Positioned(
            left: 0,
            top: _barInset,
            bottom: _barInset,
            child: Container(
              width: _barWidth,
              decoration: BoxDecoration(
                color: t.primary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
      ],
    );
  }
}
