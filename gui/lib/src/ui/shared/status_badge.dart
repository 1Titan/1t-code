import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'focus_ring.dart';

/// 状态徽标语气。
enum BadgeTone { neutral, info, success, warning, danger }

const _badgeHeight = 22.0;
const _badgeDenseHeight = 18.0;

/// 状态徽标：图标 + 文字 + 弱底色三重编码，可选点击动作。
class StatusBadge extends StatelessWidget {
  /// 创建状态徽标。
  const StatusBadge({
    super.key,
    required this.label,
    this.tone = BadgeTone.neutral,
    this.icon,
    this.leading,
    this.onTap,
    this.dense = false,
  });

  /// 徽标文案。
  final String label;

  /// 语义语气。
  final BadgeTone tone;

  /// 可选前置图标；装饰图标不参与语义。
  final IconData? icon;

  /// 可选自定义前置（如 spinner），优先于 [icon] 绘于最前。
  final Widget? leading;

  /// 点击回调；为空时徽标为纯展示。
  final VoidCallback? onTap;

  /// 紧凑尺寸（卡片内小号）：padding `h6 v1`。
  final bool dense;

  /// 语气弱底色。
  static Color backgroundFor(AppTokens t, BadgeTone tone) {
    switch (tone) {
      case BadgeTone.neutral:
        return t.overlayHover;
      case BadgeTone.info:
        return t.infoSubtle;
      case BadgeTone.success:
        return t.successSubtle;
      case BadgeTone.warning:
        return t.warningSubtle;
      case BadgeTone.danger:
        return t.dangerSubtle;
    }
  }

  /// 语气前景色（深字）。
  static Color foregroundFor(AppTokens t, BadgeTone tone) {
    switch (tone) {
      case BadgeTone.neutral:
        return t.text;
      case BadgeTone.info:
        return t.infoText;
      case BadgeTone.success:
        return t.successText;
      case BadgeTone.warning:
        return t.warningText;
      case BadgeTone.danger:
        return t.dangerText;
    }
  }

  /// 语气边框色。
  static Color borderFor(AppTokens t, BadgeTone tone) {
    switch (tone) {
      case BadgeTone.neutral:
        return t.borderSubtle;
      case BadgeTone.info:
        return t.info.withValues(alpha: 0.25);
      case BadgeTone.success:
        return t.success.withValues(alpha: 0.25);
      case BadgeTone.warning:
        return t.warning.withValues(alpha: 0.25);
      case BadgeTone.danger:
        return t.danger.withValues(alpha: 0.25);
    }
  }

  Widget _content(AppTokens t, Color fg) {
    final text = Text(
      label,
      style: TextStyle(
        color: fg,
        fontSize: t.textMeta,
        fontWeight: t.weightMedium,
        height: t.leadingCompact,
      ),
    );
    final children = <Widget>[];
    if (leading != null) {
      children.add(SizedBox(width: 12, height: 12, child: leading));
    } else if (icon != null) {
      children.add(Icon(icon, size: t.textMeta, color: fg));
    }
    if (children.isNotEmpty) children.add(SizedBox(width: t.space1));
    children.add(Flexible(child: text));
    return Row(mainAxisSize: MainAxisSize.min, children: children);
  }

  Widget _chip(AppTokens t, Color fg) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundFor(t, tone),
        borderRadius: BorderRadius.circular(t.radiusFull),
        border: Border.all(color: borderFor(t, tone)),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: dense ? _badgeDenseHeight : _badgeHeight,
          minWidth: dense ? _badgeDenseHeight : _badgeHeight,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: dense ? 6 : t.space2,
            vertical: dense ? 1 : 2,
          ),
          child: _content(t, fg),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final fg = foregroundFor(t, tone);
    final chip = _chip(t, fg);
    if (onTap == null) {
      return Semantics(
        container: true,
        label: label,
        excludeSemantics: true,
        child: chip,
      );
    }
    return FocusableAction(
      onTap: onTap,
      semanticLabel: label,
      borderRadius: BorderRadius.circular(t.radiusFull),
      child: ExcludeSemantics(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: t.space1),
          child: chip,
        ),
      ),
    );
  }
}
