import 'package:flutter/semantics.dart' show SemanticsService;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';
import '_dialog_common.dart';
import '_dialog_shell.dart';

/// 信息弹窗：渲染只读 InfoReport 分区内容，支持复制、加载与错误态。
class InfoDialog extends StatefulWidget {
  /// 创建信息弹窗。
  const InfoDialog({
    super.key,
    required this.report,
    this.onRetry,
    this.isLoading = false,
    this.error,
  });

  /// 待展示的信息报告。
  final InfoReport report;

  /// 加载失败时的重试回调。
  final VoidCallback? onRetry;

  /// 是否正在加载报告内容。
  final bool isLoading;

  /// 加载失败的可读错误文案。
  final String? error;

  @override
  State<InfoDialog> createState() => _InfoDialogState();
}

class _InfoDialogState extends State<InfoDialog> {
  bool _copied = false;

  String? get _emptyKey => switch (widget.report.kind) {
    InfoKind.mcp => 'gui.dialog.info.empty.mcp',
    InfoKind.skills => 'gui.dialog.info.empty.skills',
    InfoKind.agents => 'gui.dialog.info.empty.agents',
    InfoKind.todos => 'gui.dialog.info.empty.todos',
    InfoKind.permissions => 'gui.dialog.info.empty.permissions',
    _ => null,
  };

  String _plainText() {
    final blocks = <String>[];
    for (final section in widget.report.sections) {
      final lines = <String>[
        if (section.heading != null && section.heading!.trim().isNotEmpty)
          section.heading!.trim(),
        ...section.lines,
      ];
      if (lines.isNotEmpty) blocks.add(lines.join('\n'));
    }
    return blocks.join('\n\n');
  }

  bool _isEmpty() => _plainText().trim().isEmpty;

  Future<void> _copy() async {
    final text = _plainText();
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() => _copied = true);
    await SemanticsService.sendAnnouncement(
      View.of(context),
      tr('gui.shared.announce.copied'),
      Directionality.of(context),
    );
  }

  Widget _copyButton(AppTokens t) {
    final label = _copied
        ? tr('gui.dialog.common.copied')
        : tr('gui.dialog.common.copy');
    return KeyedSubtree(
      key: const Key('info-copy'),
      child: DialogIconButton(
        label: label,
        icon: _copied ? Icons.check : Icons.copy,
        iconColor: _copied ? t.successText : t.textMuted,
        onPressed: _copy,
      ),
    );
  }

  TextStyle _headingStyle(AppTokens t) => TextStyle(
    color: t.textMuted,
    fontFamily: AppTokens.fontText.first,
    fontFamilyFallback: AppTokens.fontText.sublist(1),
    fontSize: t.textMeta,
    fontWeight: t.weightSemibold,
    letterSpacing: 0.04,
    height: t.lineHeightMeta / t.textMeta,
  );

  TextStyle _monoStyle(AppTokens t, {Color? color}) => TextStyle(
    color: color ?? t.text,
    fontFamily: AppTokens.fontMono.first,
    fontFamilyFallback: AppTokens.fontMono.skip(1).toList(),
    fontSize: t.textCode,
    height: t.leadingCode,
  );

  Widget _section(AppTokens t, InfoSection section) {
    final heading = section.heading?.trim() ?? '';
    return Padding(
      padding: EdgeInsets.only(bottom: t.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (heading.isNotEmpty) ...[
            Semantics(
              header: true,
              child: Text(heading, style: _headingStyle(t)),
            ),
            SizedBox(height: t.space1),
          ],
          for (final line in section.lines)
            Padding(
              padding: EdgeInsets.only(bottom: 2),
              child: SelectableText(
                line.trim().isEmpty ? '—' : line,
                style: _monoStyle(
                  t,
                  color: line.trim().isEmpty ? t.textMuted : null,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _sections(AppTokens t) {
    if (_isEmpty()) {
      final key = _emptyKey;
      if (key == null) {
        return Text('—', style: _monoStyle(t, color: t.textMuted));
      }
      return EmptyState(icon: Icons.inbox_outlined, title: tr(key));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final section in widget.report.sections) _section(t, section),
      ],
    );
  }

  Widget _body(AppTokens t) {
    if (widget.isLoading) {
      return LoadingState(lines: 6, label: tr('gui.dialog.common.loading'));
    }
    final error = widget.error;
    if (error != null) {
      return ErrorState(
        title: tr('gui.dialog.common.errorPrefix'),
        message: describeDialogError(error),
        onRetry: widget.onRetry,
      );
    }
    return _sections(t);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final empty = !widget.isLoading && widget.error == null && _isEmpty();
    return DialogShell(
      title: tr(widget.report.titleKey),
      icon: Icons.info_outline,
      iconTone: BadgeTone.info,
      maxWidth: 680,
      headerAction: empty ? null : _copyButton(t),
      actions: [
        AppButton(
          key: const Key('info-close'),
          label: tr('gui.dialog.common.close'),
          variant: AppButtonVariant.secondary,
          autofocus: true,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ],
      child: _body(t),
    );
  }
}
