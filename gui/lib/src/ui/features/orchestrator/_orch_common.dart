import 'package:material_ui/material_ui.dart';

import '../../../l10n.dart';
import '../../theme/theme.dart';

const _labelColumnWidth = 56.0;

/// 将形如 `gui.*` 的 key 翻译为界面文案；普通文本原样返回。
String orchLocalize(String raw) {
  if (raw.isEmpty) return raw;
  return tr(raw);
}

/// 等宽数字文本样式（mono + tabular figures）。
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
  fontFamilyFallback: AppTokens.fontMono.skip(1).toList(),
  height: height ?? t.leadingCompact,
  fontFeatures: const [FontFeature.tabularFigures()],
);

/// 行内「弱化标签 + 内容」行：标签列宽 56，内容自适应换行。
class OrchLabeledRow extends StatelessWidget {
  /// 创建标签行。
  const OrchLabeledRow({super.key, required this.label, required this.child});

  /// 左侧标签文案。
  final String label;

  /// 右侧内容。
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: _labelColumnWidth,
          child: Text(
            label,
            style: TextStyle(
              color: t.textMuted,
              fontSize: t.textMeta,
              fontWeight: t.weightMedium,
              height: t.leadingCompact,
            ),
          ),
        ),
        SizedBox(width: t.space2),
        Expanded(child: child),
      ],
    );
  }
}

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
