import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n.dart';
import '../theme/theme.dart';

const double _radiusTool = 12;

/// 代码块：语言标签 + 复制按钮 + 等宽可选中代码（横向滚动不换行）。
class CodeBlock extends StatelessWidget {
  /// 创建代码块。
  const CodeBlock({super.key, required this.code, this.language, this.onCopy});

  /// 代码正文。
  final String code;

  /// 语言标签；为空时显示 `gui.chat.code.language`。
  final String? language;

  /// 自定义复制回调；为空时复制到剪贴板并提示。
  final VoidCallback? onCopy;

  String get _label {
    final lang = language?.trim();
    return lang == null || lang.isEmpty ? tr('gui.chat.code.language') : lang;
  }

  Future<void> _handleCopy(BuildContext context, AppTokens t) async {
    if (onCopy != null) {
      onCopy!();
      return;
    }
    await Clipboard.setData(ClipboardData(text: code));
    if (!context.mounted) return;
    final message = tr('gui.shared.copied');
    SemanticsService.sendAnnouncement(
      View.of(context),
      message,
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: t.durationSlow + t.durationSlow,
      ),
    );
  }

  Widget _header(BuildContext context, AppTokens t) {
    return SizedBox(
      height: 34,
      child: Padding(
        padding: EdgeInsets.only(left: t.space3, right: t.space1),
        child: Row(
          children: [
            Expanded(
              child: Text(
                _label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: t.textMeta,
                  fontFamily: AppTokens.fontMono[0],
                  fontFamilyFallback: AppTokens.fontMono.sublist(1),
                  fontWeight: t.weightMedium,
                  height: t.leadingTight,
                ),
              ),
            ),
            IconButton(
              onPressed: () => _handleCopy(context, t),
              tooltip: tr('gui.chat.copyCode'),
              iconSize: 14,
              color: t.textMuted,
              padding: EdgeInsets.zero,
              constraints: BoxConstraints(
                minWidth: t.controlSm,
                minHeight: t.controlSm,
              ),
              icon: const Icon(Icons.copy_all_outlined),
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
          borderRadius: BorderRadius.circular(_radiusTool),
          border: Border.all(color: t.codeBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(context, t),
            Container(height: 1, color: t.codeBorder),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.all(t.space3),
              child: SelectableText(
                code,
                style: TextStyle(
                  color: t.text,
                  fontSize: t.textCode,
                  fontFamily: AppTokens.fontMono[0],
                  fontFamilyFallback: AppTokens.fontMono.sublist(1),
                  height: t.leadingCode,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
