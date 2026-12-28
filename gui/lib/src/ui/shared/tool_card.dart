import 'dart:convert';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/domain.dart';
import '../../l10n.dart';
import '../theme/theme.dart';
import 'focus_ring.dart';
import 'status_badge.dart';

const double _radiusTool = 12;
const double _radiusCode = 8;
const double _codeMaxHeight = 288;

enum _DiffKind { add, del, context }

typedef _DiffLine = ({_DiffKind kind, String text});

const Map<ToolStatus, ({BadgeTone tone, IconData icon})> _visuals = {
  ToolStatus.pending: (tone: BadgeTone.neutral, icon: Icons.schedule),
  ToolStatus.running: (tone: BadgeTone.info, icon: Icons.autorenew),
  ToolStatus.success: (
    tone: BadgeTone.success,
    icon: Icons.check_circle_outline,
  ),
  ToolStatus.error: (tone: BadgeTone.danger, icon: Icons.error_outline),
  ToolStatus.denied: (tone: BadgeTone.warning, icon: Icons.block),
};

TextStyle _monoStyle(AppTokens t, {Color? color, double? size}) => TextStyle(
  color: color ?? t.text,
  fontSize: size ?? t.textCode,
  fontFamily: AppTokens.fontMono[0],
  fontFamilyFallback: AppTokens.fontMono.sublist(1),
  height: t.leadingCode,
);

TextStyle _metaStyle(AppTokens t, {FontWeight? weight}) => TextStyle(
  color: t.textMuted,
  fontSize: t.textMeta,
  fontWeight: weight ?? t.weightMedium,
  height: t.leadingTight,
);

List<_DiffLine> _computeDiff(String oldText, String newText) {
  final a = oldText.isEmpty ? const <String>[] : oldText.split('\n');
  final b = newText.isEmpty ? const <String>[] : newText.split('\n');
  final n = a.length, m = b.length;
  if (n * m > 40000) {
    return [
      for (final line in a) (kind: _DiffKind.del, text: line),
      for (final line in b) (kind: _DiffKind.add, text: line),
    ];
  }
  final lcs = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      lcs[i][j] = a[i] == b[j]
          ? lcs[i + 1][j + 1] + 1
          : (lcs[i + 1][j] >= lcs[i][j + 1] ? lcs[i + 1][j] : lcs[i][j + 1]);
    }
  }
  final out = <_DiffLine>[];
  var i = 0, j = 0;
  while (i < n || j < m) {
    if (i < n && j < m && a[i] == b[j]) {
      out.add((kind: _DiffKind.context, text: a[i]));
      i++;
      j++;
    } else if (j >= m || (i < n && lcs[i + 1][j] >= lcs[i][j + 1])) {
      out.add((kind: _DiffKind.del, text: a[i]));
      i++;
    } else {
      out.add((kind: _DiffKind.add, text: b[j]));
      j++;
    }
  }
  return out;
}

/// 工具调用卡片：统一 r12 浮起表面、状态药丸、输入/输出折叠、diff、进度与打码。
class ToolCard extends StatefulWidget {
  /// 创建工具卡片。
  const ToolCard({super.key, required this.item, this.onCopy});

  /// 工具条目。
  final ToolItem item;

  /// 自定义复制回调；为空时复制脱敏后的详情到剪贴板。
  final VoidCallback? onCopy;

  @override
  State<ToolCard> createState() => _ToolCardState();
}

class _ToolCardState extends State<ToolCard> {
  late bool _expanded =
      widget.item.status == ToolStatus.error ||
      widget.item.status == ToolStatus.denied;

  @override
  void didUpdateWidget(ToolCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final status = widget.item.status;
    if (oldWidget.item.status != status &&
        (status == ToolStatus.error || status == ToolStatus.denied)) {
      _expanded = true;
    }
  }

  String get _summary => widget.item.summary.isEmpty
      ? widget.item.name
      : '${widget.item.name} ${widget.item.summary}';

  String _inputText() =>
      const JsonEncoder.withIndent('  ')
          .convert(redactSecrets(widget.item.input));

  String _details() {
    final item = widget.item;
    final buffer = StringBuffer(_summary);
    if (item.input.isNotEmpty) {
      buffer.write('\n\n${tr('gui.chat.tool.input')}:\n${_inputText()}');
    }
    if (item.output.isNotEmpty) {
      buffer.write('\n\n${tr('gui.chat.tool.output')}:\n${item.output}');
    }
    return buffer.toString();
  }

  Future<void> _copy(BuildContext context, AppTokens t) async {
    if (widget.onCopy != null) {
      widget.onCopy!();
      return;
    }
    await Clipboard.setData(ClipboardData(text: _details()));
    if (!context.mounted) return;
    final message = tr('gui.shared.copied');
    final dir = Directionality.maybeOf(context) ?? TextDirection.ltr;
    SemanticsService.sendAnnouncement(View.of(context), message, dir);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(message), duration: t.durationSlow * 5),
    );
  }

  String _statusLabel(ToolStatus status) =>
      tr('gui.chat.tool.status.${status.name}');

  Widget _titleRow(AppTokens t, ToolItem item) {
    final spans = [
      TextSpan(
        text: item.name,
        style: _monoStyle(t).copyWith(fontWeight: t.weightSemibold),
      ),
      if (item.summary.isNotEmpty)
        TextSpan(
          text: ' ${item.summary}',
          style: _monoStyle(t, color: t.textMuted),
        ),
    ];
    return Text.rich(
      TextSpan(children: spans),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _headerContent(AppTokens t, ToolItem item) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Row(
      children: [
        AnimatedRotation(
          turns: _expanded ? 0.25 : 0,
          duration: reduceMotion ? Duration.zero : t.durationFast,
          child: Icon(Icons.chevron_right, size: t.iconSm, color: t.textMuted),
        ),
        SizedBox(width: t.space1),
        CircleAvatar(
          radius: 12,
          backgroundColor: t.primarySubtle,
          child: Icon(Icons.build_outlined, size: 14, color: t.primary),
        ),
        SizedBox(width: t.space2),
        Expanded(
          flex: 3,
          child: Tooltip(message: _summary, child: _titleRow(t, item)),
        ),
        Flexible(
          flex: 2,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (item.durationMs > 0) ...[
                  Text(
                    tr(
                      'gui.chat.tool.duration',
                      vars: {'duration': formatDuration(item.durationMs)},
                    ),
                    style: _metaStyle(t),
                  ),
                  SizedBox(width: t.space2),
                ],
                StatusBadge(
                  label: _statusLabel(item.status),
                  tone: _visuals[item.status]!.tone,
                  icon: _visuals[item.status]!.icon,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _header(AppTokens t) {
    return Row(
      children: [
        Expanded(
          child: FocusableAction(
            onTap: () => setState(() => _expanded = !_expanded),
            expanded: _expanded,
            semanticLabel: '$_summary, ${_statusLabel(widget.item.status)}',
            borderRadius: BorderRadius.circular(_radiusTool),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: EdgeInsets.only(left: t.space3, right: t.space1),
                child: _headerContent(t, widget.item),
              ),
            ),
          ),
        ),
        IconButton(
          key: const Key('tool-copy'),
          onPressed: () => _copy(context, t),
          tooltip: tr('gui.chat.copyTool'),
          iconSize: 14,
          color: t.textMuted,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          icon: const Icon(Icons.copy_all_outlined),
        ),
      ],
    );
  }

  Widget _codeBox(AppTokens t, String text, {required bool isError}) =>
      Container(
        constraints: const BoxConstraints(maxHeight: _codeMaxHeight),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isError ? t.dangerSubtle : t.surface,
          borderRadius: BorderRadius.circular(_radiusCode),
          border: Border.all(color: isError ? t.danger : t.codeBorder),
        ),
        child: SingleChildScrollView(
          child: SelectableText(
            text,
            style: _monoStyle(t, color: isError ? t.dangerText : t.text),
          ),
        ),
      );

  Widget _progress(AppTokens t) {
    final line = widget.item.progressLine!, total = widget.item.progressTotal!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: t.space3),
        LinearProgressIndicator(
          value: (line / total).clamp(0.0, 1.0),
          minHeight: 4,
          color: t.primary,
          backgroundColor: t.overlayHover,
          borderRadius: BorderRadius.circular(t.radiusFull),
        ),
        SizedBox(height: t.space1),
        Text(
          tr(
            'gui.chat.tool.progress',
            vars: {'line': '$line', 'total': '$total'},
          ),
          style: _metaStyle(t),
        ),
      ],
    );
  }

  Widget _diffRow(_DiffLine line, AppTokens t) {
    final isAdd = line.kind == _DiffKind.add;
    final isDel = line.kind == _DiffKind.del;
    final prefix = isAdd ? '+' : (isDel ? '-' : ' ');
    final bg = isAdd ? t.successSubtle : (isDel ? t.dangerSubtle : null);
    final color = isAdd ? t.successText : (isDel ? t.dangerText : t.text);
    return ColoredBox(
      color: bg ?? t.surface.withValues(alpha: 0),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: t.space2, vertical: 2),
        child: Text(
          '$prefix ${line.text}',
          softWrap: false,
          style: _monoStyle(t, color: color, size: t.textMeta),
        ),
      ),
    );
  }

  Widget _diffSection(AppTokens t, ToolDiff diff) {
    final lines = _computeDiff(diff.oldText, diff.newText);
    final added = lines.where((l) => l.kind == _DiffKind.add).length;
    final removed = lines.where((l) => l.kind == _DiffKind.del).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: t.space3),
        if (diff.isNewFile)
          Padding(
            padding: EdgeInsets.only(bottom: t.space2),
            child: StatusBadge(
              label: tr('gui.chat.tool.newFile'),
              tone: BadgeTone.info,
              icon: Icons.note_add_outlined,
            ),
          ),
        Padding(
          padding: EdgeInsets.only(bottom: t.space2),
          child: Text(
            '+$added ${tr('gui.chat.tool.diff.added')}  '
            '-$removed ${tr('gui.chat.tool.diff.removed')}',
            style: _metaStyle(t),
          ),
        ),
        Container(
          constraints: const BoxConstraints(maxHeight: _codeMaxHeight),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(_radiusCode),
            border: Border.all(color: t.codeBorder),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [for (final line in lines) _diffRow(line, t)],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _body(AppTokens t) {
    final item = widget.item;
    final isError = item.status == ToolStatus.error;
    final empty = item.output.trim().isEmpty;
    return Padding(
      padding: EdgeInsets.fromLTRB(t.space3, 0, t.space3, t.space3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (item.input.isNotEmpty) ...[
            SizedBox(height: t.space3),
            Text(
              tr('gui.chat.tool.input'),
              style: _metaStyle(t, weight: t.weightSemibold),
            ),
            SizedBox(height: t.space2),
            _codeBox(t, _inputText(), isError: false),
          ],
          if (item.progressLine != null &&
              item.progressTotal != null &&
              item.progressTotal! > 0)
            _progress(t),
          if (item.diff != null) _diffSection(t, item.diff!),
          SizedBox(height: t.space3),
          Text(
            isError
                ? tr('gui.chat.tool.errorOutput')
                : tr('gui.chat.tool.output'),
            style: _metaStyle(t, weight: t.weightSemibold),
          ),
          SizedBox(height: t.space2),
          empty
              ? Text(
                  tr('gui.chat.tool.emptyOutput'),
                  style: TextStyle(color: t.textMuted, fontSize: t.textSm),
                )
              : _codeBox(t, item.output, isError: isError),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final status = widget.item.status;
    final borderColor = status == ToolStatus.error
        ? t.danger
        : (status == ToolStatus.denied ? t.warning : t.borderSubtle);
    return Container(
      decoration: BoxDecoration(
        color: t.surfaceRaised,
        borderRadius: BorderRadius.circular(_radiusTool),
        border: Border.all(color: borderColor),
        boxShadow: MediaQuery.highContrastOf(context) ? null : [t.shadowSm],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(t),
          if (_expanded) ...[
            Container(height: 1, color: t.borderSubtle),
            _body(t),
          ],
        ],
      ),
    );
  }
}
