import 'package:material_ui/material_ui.dart';

import '../../../l10n.dart';
import '../../theme/theme.dart';

/// 将形如 `gui.*` 的 key 翻译为界面文案；普通文本原样返回。
String orchLocalize(String raw) {
  if (raw.isEmpty) return raw;
  return tr(raw);
}

/// 等宽数字文本样式（mono + fallback + tabular figures）。
TextStyle orchMonoStyle(
  AppTokens t, {
  Color? color,
  double? fontSize,
  FontWeight? fontWeight,
  double? height,
}) => TextStyle(
  color: color ?? t.text,
  fontSize: fontSize ?? t.textMeta,
  fontWeight: fontWeight,
  fontFamily: AppTokens.fontMono.first,
  fontFamilyFallback: AppTokens.fallbackMono,
  height: height ?? t.leadingCompact,
  fontFeatures: AppTokens.tabularFeatures,
);

/// 文本样式快捷构造：正文字族 + tabular figures，字号/字重/颜色显式传入。
TextStyle orchTextStyle(
  AppTokens t, {
  required double fontSize,
  Color? color,
  FontWeight? fontWeight,
  double? height,
}) => TextStyle(
  color: color ?? t.text,
  fontFamily: AppTokens.fontText.first,
  fontFamilyFallback: AppTokens.fallbackText,
  fontSize: fontSize,
  fontWeight: fontWeight,
  height: height ?? t.leadingCompact,
  fontFeatures: AppTokens.tabularFeatures,
);

/// 小型行内 spinner；减少动画时改为静态图标。
class OrchBusyGlyph extends StatelessWidget {
  /// 创建忙碌指示。
  const OrchBusyGlyph({
    super.key,
    required this.color,
    required this.reduceMotion,
    this.icon = Icons.autorenew,
  });

  /// 指示颜色（语义令牌）。
  final Color color;

  /// 是否处于减少动画模式。
  final bool reduceMotion;

  /// 减少动画时显示的静态图标。
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (reduceMotion) {
      return Icon(icon, size: t.iconSm, color: color);
    }
    return SizedBox(
      width: t.iconSm,
      height: t.iconSm,
      child: CircularProgressIndicator(strokeWidth: 2, color: color),
    );
  }
}
