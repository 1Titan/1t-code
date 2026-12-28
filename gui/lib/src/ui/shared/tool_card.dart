import 'dart:convert';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/domain.dart';
import '../../l10n.dart';
import '../theme/theme.dart';
import 'focus_ring.dart';
import 'status_badge.dart';

const double _headerMinHeight = 36;
const double _codeMaxHeight = 280;
const double _bodyIndent = 28;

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
  fontFamily: AppTokens.fontMono.first,
  fontFamilyFallback: AppTokens.fallbackMono,
  height: t.leadingCode,
);

TextStyle _metaStyle(AppTokens t, {FontWeight? weight}) => TextStyle(
  color: t.textMuted,
  fontSize: t.textMeta,
  fontWeight: weight ?? t.weightMedium,
  height: t.leadingTight,
  fontFeatures: AppTokens.tabularFeatures,
);

IconData _glyphFor(String name) {
  final n = name.toLowerCase();
  if (n.contains('bash') || n.contains('shell')) return Icons.terminal;
  if (n.contains('write') || n.contains('edit')) return Icons.edit_outlined;
  if (n.contains('read')) return Icons.description_outlined;
  if (n.contains('search') || n.contains('grep')) return Icons.search;
  return Icons.build_outlined;
}

List<_DiffLine> _computeDiff(String oldText, String newText) {
  final a = oldText.isEmpty ? const <String>[] : oldText.split('\n');
  final b = newText.isEmpty ? const <String>[] : newText.split('\n');
  final n = a.length, m = b.length, out = <_DiffLine>[];
  if (n * m > 40000) {
    out.addAll(a.map((t) => (kind: _DiffKind.del, text: t)));
    out.addAll(b.map((t) => (kind: _DiffKind.add, text: t)));
    return out;
  }
  final lcs = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      final down = lcs[i + 1][j], right = lcs[i][j + 1];
      lcs[i][j] = a[i] == b[j] ? down + 1 : (down >= right ? down : right);
    }
  }
  var i = 0, j = 0;
  while (i < n || j < m) {
    if (i < n && j < m && a[i] == b[j]) {
      out.add((kind: _DiffKind.context, text: a[i++]));
      j++;
    } else if (j >= m || (i < n && lcs[i + 1][j] >= lcs[i][j + 1])) {
      out.add((kind: _DiffKind.del, text: a[i++]));
    } else {
      out.add((kind: _DiffKind.add, text: b[j++]));
    }
  }
  return out;
}

/// 工具调用行式条目：单行摘要（状态图标+文字、耗时、chevron），展开显示输入/输出/diff。
class ToolCard extends StatefulWidget {
  /// 创建工具行。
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
    final item = widget.item, buffer = StringBuffer(_summary);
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
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(message)));
  }

  String _statusLabel(ToolStatus status) =>
      tr('gui.chat.tool.status.${status.name}');

  Widget _titleRow(AppTokens t, ToolItem item) {
    final nameStyle = _monoStyle(t).copyWith(fontWeight: t.weightSemibold);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: item.name, style: nameStyle),
          if (item.summary.isNotEmpty)
            TextSpan(
              text: ' ${item.summary}',
              style: _monoStyle(t, color: t.textMuted),
            ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _trailing(AppTokens t, ToolItem item) {
    final visual = _visuals[item.status]!;
    final duration = tr(
      'gui.chat.tool.duration',
      vars: {'duration': formatDuration(item.durationMs)},
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (item.durationMs > 0) ...[
          Text(duration, style: _metaStyle(t)),
          SizedBox(width: t.space2),
        ],
        StatusBadge(
          label: _statusLabel(item.status),
          tone: visual.tone,
          icon: visual.icon,
        ),
      ],
    );
  }

  Widget _headerContent(AppTokens t, ToolItem item) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Row(
      children: [
        Icon(_glyphFor(item.name), size: t.iconSm, color: t.textMuted),
        SizedBox(width: t.space2),
        Expanded(
          child: Tooltip(message: _summary, child: _titleRow(t, item)),
        ),
        SizedBox(width: t.space2),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: _trailing(t, item),
          ),
        ),
        SizedBox(width: t.space1),
        AnimatedRotation(
          turns: _expanded ? 0.25 : 0,
          duration: reduceMotion ? Duration.zero : t.durationFast,
          child: Icon(Icons.chevron_right, size: t.iconSm, color: t.textMuted),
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
            borderRadius: BorderRadius.circular(t.radiusSm),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: _headerMinHeight),
              child: Padding(
                padding: EdgeInsets.only(left: t.space2),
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
          constraints: BoxConstraints(
            minWidth: t.controlMd,
            minHeight: t.controlMd,
          ),
          icon: const Icon(Icons.copy_all_outlined),
        ),
      ],
    );
  }

  Widget _sectionLabel(AppTokens t, String text) => Padding(
    padding: EdgeInsets.only(bottom: t.space1),
    child: Text(text, style: _metaStyle(t, weight: t.weightSemibold)),
  );

  Widget _codeBox(AppTokens t, String text, {required bool isError}) =>
      Container(
        constraints: const BoxConstraints(maxHeight: _codeMaxHeight),
        padding: EdgeInsets.all(t.space2 + 2),
        decoration: BoxDecoration(
          color: isError ? t.dangerSubtle : t.codeBackground,
          borderRadius: BorderRadius.circular(t.radiusSm),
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
    final label = tr(
      'gui.chat.tool.progress',
      vars: {'line': '$line', 'total': '$total'},
    );
    return Padding(
      padding: EdgeInsets.only(bottom: t.space3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LinearProgressIndicator(
            value: (line / total).clamp(0.0, 1.0),
            minHeight: 4,
            color: t.primary,
            backgroundColor: t.overlayHover,
            borderRadius: BorderRadius.circular(t.radiusFull),
          ),
          SizedBox(height: t.space1),
          Text(label, style: _metaStyle(t)),
        ],
      ),
    );
  }

  Widget _diffRow(_DiffLine line, AppTokens t) {
    final isAdd = line.kind == _DiffKind.add,
        isDel = line.kind == _DiffKind.del;
    final prefix = isAdd ? '+' : (isDel ? '-' : ' ');
    final bg = isAdd
        ? t.successSubtle
        : (isDel ? t.dangerSubtle : t.codeBackground);
    final color = isAdd ? t.successText : (isDel ? t.dangerText : t.text);
    return ColoredBox(
      color: bg,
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
    return Padding(
      padding: EdgeInsets.only(bottom: t.space3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: t.space2,
            runSpacing: t.space1,
            children: [
              if (diff.isNewFile)
                StatusBadge(
                  label: tr('gui.chat.tool.newFile'),
                  tone: BadgeTone.info,
                  icon: Icons.note_add_outlined,
                ),
              Text(
                '+$added ${tr('gui.chat.tool.diff.added')}  '
                '-$removed ${tr('gui.chat.tool.diff.removed')}',
                style: _metaStyle(t),
              ),
            ],
          ),
          SizedBox(height: t.space2),
          Container(
            constraints: const BoxConstraints(maxHeight: _codeMaxHeight),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: t.codeBackground,
              borderRadius: BorderRadius.circular(t.radiusSm),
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
      ),
    );
  }

  Widget _body(AppTokens t) {
    final item = widget.item;
    final isError = item.status == ToolStatus.error;
    final empty = item.output.trim().isEmpty;
    final hasProgress =
        item.progressLine != null && (item.progressTotal ?? 0) > 0;
    return Padding(
      padding: EdgeInsets.fromLTRB(_bodyIndent, t.space2, t.space2, t.space3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (item.input.isNotEmpty) ...[
            _sectionLabel(t, tr('gui.chat.tool.input')),
            _codeBox(t, _inputText(), isError: false),
            SizedBox(height: t.space3),
          ],
          if (hasProgress) _progress(t),
          if (item.diff != null) _diffSection(t, item.diff!),
          _sectionLabel(
            t,
            tr(isError ? 'gui.chat.tool.errorOutput' : 'gui.chat.tool.output'),
          ),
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
    final barColor = status == ToolStatus.error
        ? t.danger
        : (status == ToolStatus.denied ? t.warning : null);
    final column = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(t),
        if (_expanded) ...[
          Padding(
            padding: EdgeInsets.only(left: _bodyIndent),
            child: Container(height: 1, color: t.borderHairline),
          ),
          _body(t),
        ],
      ],
    );
    return barColor == null
        ? column
        : DecoratedBox(
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: barColor, width: 2)),
            ),
            child: column,
          );
  }
}
