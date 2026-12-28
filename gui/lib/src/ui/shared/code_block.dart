import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n.dart';
import '../theme/theme.dart';

const double _headerHeight = 32;
const Duration _copyReset = Duration(seconds: 2);

TextStyle _mono(AppTokens t, {Color? color, double? size, double? height}) =>
    TextStyle(
      color: color ?? t.text,
      fontSize: size ?? t.textCode,
      fontFamily: AppTokens.fontMono.first,
      fontFamilyFallback: AppTokens.fallbackMono,
      height: height ?? t.leadingCode,
    );

/// 代码块：`codeBackground` 底、头部 32 高（语言标签 + 复制按钮）、等宽可选中代码。
class CodeBlock extends StatefulWidget {
  /// 创建代码块。
  const CodeBlock({super.key, required this.code, this.language, this.onCopy});

  /// 代码正文。
  final String code;

  /// 语言标签；为空时显示 `gui.chat.code.language`。
  final String? language;

  /// 自定义复制回调；为空时复制到剪贴板并提示。
  final VoidCallback? onCopy;

  @override
  State<CodeBlock> createState() => _CodeBlockState();
}

class _CodeBlockState extends State<CodeBlock> {
  Timer? _reset;
  bool _copied = false;

  @override
  void dispose() {
    _reset?.cancel();
    super.dispose();
  }

  String get _label {
    final lang = widget.language?.trim();
    return lang == null || lang.isEmpty ? tr('gui.chat.code.language') : lang;
  }

  Future<void> _handleCopy(BuildContext context, AppTokens t) async {
    if (widget.onCopy != null) {
      widget.onCopy!();
      return;
    }
    await Clipboard.setData(ClipboardData(text: widget.code));
    if (!context.mounted) return;
    final message = tr('gui.shared.copied');
    SemanticsService.sendAnnouncement(
      View.of(context),
      message,
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(message)));
    _markCopied();
  }

  void _markCopied() {
    if (!mounted) return;
    _reset?.cancel();
    setState(() => _copied = true);
    _reset = Timer(_copyReset, () {
      if (mounted) setState(() => _copied = false);
    });
  }

  Widget _header(BuildContext context, AppTokens t) {
    final tooltip = _copied ? tr('gui.shared.copied') : tr('gui.chat.copyCode');
    return SizedBox(
      height: _headerHeight,
      child: Padding(
        padding: EdgeInsets.only(left: t.space3, right: t.space1),
        child: Row(
          children: [
            Expanded(
              child: Text(
                _label,
                overflow: TextOverflow.ellipsis,
                style: _mono(
                  t,
                  color: t.textMuted,
                  size: t.textMeta,
                  height: t.leadingTight,
                ).copyWith(fontWeight: t.weightMedium),
              ),
            ),
            IconButton(
              onPressed: () => _handleCopy(context, t),
              tooltip: tooltip,
              iconSize: 14,
              color: _copied ? t.successText : t.textMuted,
              padding: EdgeInsets.zero,
              constraints: BoxConstraints(
                minWidth: t.controlMd,
                minHeight: t.controlMd,
              ),
              icon: Icon(_copied ? Icons.check : Icons.copy_outlined),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      container: true,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: t.codeBackground,
          borderRadius: BorderRadius.circular(t.radiusMd),
          border: Border.all(color: t.borderSubtle),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(context, t),
            Container(height: 1, color: t.borderSubtle),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.all(t.space3),
              child: SelectableText(widget.code, style: _mono(t)),
            ),
          ],
        ),
      ),
    );
  }
}

/// 行内代码：`codeInlineBg` 底、圆角 4、等宽 13。
class InlineCode extends StatelessWidget {
  /// 创建行内代码。
  const InlineCode(this.text, {super.key});

  /// 代码文本。
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: t.space1, vertical: 1),
      decoration: BoxDecoration(
        color: t.codeInlineBg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: _mono(t, size: t.textCode, height: t.leadingCode),
      ),
    );
  }
}
