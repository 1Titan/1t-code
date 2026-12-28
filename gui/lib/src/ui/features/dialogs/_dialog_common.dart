import 'package:material_ui/material_ui.dart';

import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';

/// 列表行、输入框与行内控件共用的圆角（v3 行档 8）。
const double kDialogRowRadius = 8;

/// 弹层列表行最小高度。
const double kDialogRowHeight = 44;

/// 弹层输入框高度。
const double kDialogFieldHeight = 40;

/// 把回调抛出的错误转为界面可读文案；不暴露异常类名与堆栈。
String describeDialogError(Object error) {
  if (error is String) {
    final text = error.trim();
    if (text.startsWith('gui.')) return tr(text);
    if (text.isNotEmpty) return text;
  }
  try {
    final dynamic dynamicError = error;
    final Object? message = dynamicError.message;
    if (message is String && message.trim().isNotEmpty) {
      return message.startsWith('gui.') ? tr(message) : message;
    }
  } on Object {
    // 非端口异常没有 message 字段时回退到通用文案。
  }
  return tr('gui.shared.error.unknown');
}

/// 语气对应的（弱底色、前景色、强调色）三元组。
({Color bg, Color fg, Color accent}) dialogToneColors(
  AppTokens t,
  BadgeTone tone,
) {
  return switch (tone) {
    BadgeTone.neutral => (bg: t.overlayHover, fg: t.text, accent: t.border),
    BadgeTone.info => (bg: t.infoSubtle, fg: t.infoText, accent: t.info),
    BadgeTone.success => (
      bg: t.successSubtle,
      fg: t.successText,
      accent: t.success,
    ),
    BadgeTone.warning => (
      bg: t.warningSubtle,
      fg: t.warningText,
      accent: t.warning,
    ),
    BadgeTone.danger => (
      bg: t.dangerSubtle,
      fg: t.dangerText,
      accent: t.danger,
    ),
  };
}

/// 统一的输入框装饰：高 40、r8、`inputBg` 底、`inputBorder` 1px，聚焦 2px。
InputDecoration dialogInputDecoration(
  AppTokens t, {
  String? hintText,
  Widget? prefixIcon,
  Widget? suffixIcon,
}) {
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(kDialogRowRadius),
        borderSide: BorderSide(color: color, width: width),
      );
  return InputDecoration(
    hintText: hintText,
    hintStyle: TextStyle(
      color: t.textMuted,
      fontSize: t.textMd,
      height: t.leadingNormal,
    ),
    prefixIcon: prefixIcon,
    suffixIcon: suffixIcon,
    prefixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 36),
    suffixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
    filled: true,
    fillColor: t.inputBg,
    isDense: true,
    contentPadding: EdgeInsets.symmetric(horizontal: t.space3, vertical: 10),
    border: border(t.inputBorder),
    enabledBorder: border(t.inputBorder),
    focusedBorder: border(t.inputBorderFocus, 2),
    errorBorder: border(t.danger),
    focusedErrorBorder: border(t.danger, 2),
  );
}

/// 头部/行内小图标按钮：32 视觉、44 命中区、FocusRing 与语义标签。
class DialogIconButton extends StatelessWidget {
  /// 创建图标按钮。
  const DialogIconButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.iconColor,
    this.visualSize = 32,
    this.iconSize = 18,
  });

  /// 语义标签与 tooltip。
  final String label;

  /// 图标。
  final IconData icon;

  /// 点击回调；为 null 时禁用。
  final VoidCallback? onPressed;

  /// 图标颜色；默认 `textMuted`。
  final Color? iconColor;

  /// 视觉直径。
  final double visualSize;

  /// 图标尺寸。
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final enabled = onPressed != null;
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      onTap: onPressed,
      child: Tooltip(
        message: label,
        child: FocusableAction(
          semanticLabel: label,
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: SizedBox(
              width: visualSize,
              height: visualSize,
              child: Center(
                child: Icon(
                  icon,
                  size: iconSize,
                  color: enabled ? (iconColor ?? t.textMuted) : t.textDisabled,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DialogSkeleton extends StatefulWidget {
  /// 创建骨架占位。
  const DialogSkeleton({
    super.key,
    this.lines = 6,
    this.lineHeight = kDialogRowHeight,
    this.gap = 2,
    this.radius = 6,
  });

  /// 行数。
  final int lines;

  /// 每行高度。
  final double lineHeight;

  /// 行间距。
  final double gap;

  /// 行圆角。
  final double radius;

  @override
  State<DialogSkeleton> createState() => _DialogSkeletonState();
}

class _DialogSkeletonState extends State<DialogSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animate = !MediaQuery.disableAnimationsOf(context);
    if (animate && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!animate && _pulse.isAnimating) {
      _pulse.stop();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Widget _bars(AppTokens t) {
    return Semantics(
      label: tr('gui.dialog.common.loading'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < widget.lines; i++) ...[
            if (i > 0) SizedBox(height: widget.gap),
            Container(
              height: widget.lineHeight,
              decoration: BoxDecoration(
                color: t.rowHover,
                borderRadius: BorderRadius.circular(widget.radius),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final bars = _bars(t);
    if (MediaQuery.disableAnimationsOf(context)) return bars;
    return FadeTransition(
      opacity: Tween<double>(
        begin: 0.45,
        end: 1,
      ).animate(CurvedAnimation(parent: _pulse, curve: t.easeStandard)),
      child: bars,
    );
  }
}

/// 内联错误提示：左侧 2px danger 竖条 + 图标 + 文字 + liveRegion。
class DialogErrorBanner extends StatelessWidget {
  /// 创建错误提示条。
  const DialogErrorBanner({super.key, required this.message});

  /// 错误说明文案。
  final String message;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      container: true,
      liveRegion: true,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: 2, child: ColoredBox(color: t.danger)),
            SizedBox(width: t.space2),
            Padding(
              padding: EdgeInsets.symmetric(vertical: t.space1),
              child: Icon(
                Icons.error_outline,
                size: t.iconSm,
                color: t.dangerText,
              ),
            ),
            SizedBox(width: t.space2),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: t.space1),
                child: Text(
                  message,
                  style: TextStyle(
                    color: t.dangerText,
                    fontSize: t.textCode,
                    height: t.leadingNormal,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
