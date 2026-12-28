part of 'orchestrator_panel.dart';

const _sectionTitleGap = 8.0;
const _copyRowMinHeight = 32.0;

/// 分区标题：meta 12 w500 muted，无底色。
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: orchTextStyle(
            t,
            fontSize: t.textMeta,
            fontWeight: t.weightMedium,
            color: t.textMuted,
            height: t.leadingCompact,
          ).copyWith(letterSpacing: 0.4),
        ),
        const SizedBox(height: _sectionTitleGap),
        child,
      ],
    );
  }
}

/// 定义列表：行间 1px `borderSubtle` 发丝线。
class _DefList extends StatelessWidget {
  const _DefList({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) Divider(height: 1, thickness: 1, color: t.borderSubtle),
          children[i],
        ],
      ],
    );
  }
}

/// 键值两列定义行：label 13 muted 左、value 等宽 13 右/tabular。
class _DefRow extends StatelessWidget {
  const _DefRow({
    required this.label,
    required this.value,
    this.hint,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final String? hint;
  final bool emphasized;

  Widget _valueColumn(AppTokens t, TextStyle valueStyle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value, textAlign: TextAlign.right, style: valueStyle),
        if (hint != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              hint!,
              textAlign: TextAlign.right,
              style: orchTextStyle(
                t,
                fontSize: t.textMicro,
                color: t.textMuted,
                height: t.leadingMicro,
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final labelStyle = orchTextStyle(
      t,
      fontSize: t.textCode,
      color: emphasized ? t.text : t.textMuted,
      fontWeight: emphasized ? t.weightSemibold : t.weightRegular,
      height: t.leadingNormal,
    );
    final valueStyle = orchMonoStyle(
      t,
      fontSize: emphasized ? t.textBody : t.textCode,
      fontWeight: emphasized ? t.weightSemibold : t.weightRegular,
      height: t.leadingNormal,
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _copyRowMinHeight),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: t.space1),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 2, child: Text(label, style: labelStyle)),
            SizedBox(width: t.space3),
            Expanded(flex: 3, child: _valueColumn(t, valueStyle)),
          ],
        ),
      ),
    );
  }
}

/// 可复制字段行：label 左 + 等宽值右 + 扁平复制图标按钮（`stats-copy-<id>`）。
class _CopyRow extends StatefulWidget {
  const _CopyRow({
    required this.fieldId,
    required this.label,
    required this.value,
  });

  final String fieldId;
  final String label;
  final String value;

  @override
  State<_CopyRow> createState() => _CopyRowState();
}

class _CopyRowState extends State<_CopyRow> {
  Timer? _timer;
  bool _copied = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _copy(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    final message = tr('gui.stats.copied');
    SemanticsService.sendAnnouncement(
      View.of(context),
      message,
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
    setState(() => _copied = true);
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  Widget _copyButton(AppTokens t, String tooltip, String value) {
    return Tooltip(
      message: tooltip,
      child: FocusableAction(
        key: Key('stats-copy-${widget.fieldId}'),
        semanticLabel: tooltip,
        borderRadius: BorderRadius.circular(t.radiusSm),
        onTap: () => _copy(value),
        child: ExcludeSemantics(
          child: SizedBox(
            width: 32,
            height: 32,
            child: Center(
              child: Icon(
                _copied ? Icons.check : Icons.copy,
                size: 16,
                color: _copied ? t.successText : t.textMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _valueRow(AppTokens t, String trimmed, String tooltip) {
    final value = SelectableText(
      trimmed,
      textAlign: TextAlign.right,
      style: orchMonoStyle(
        t,
        fontSize: t.textCode,
        height: t.leadingCompact,
        color: t.text,
      ),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Flexible(child: value),
        SizedBox(width: t.space1),
        _copyButton(t, tooltip, trimmed),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final trimmed = widget.value.trim();
    if (trimmed.isEmpty) {
      return _DefRow(label: widget.label, value: _dash);
    }
    final tooltip = _copied ? tr('gui.stats.copied') : tr('gui.stats.copy');
    final label = Text(
      widget.label,
      style: orchTextStyle(
        t,
        fontSize: t.textCode,
        color: t.textMuted,
        height: t.leadingNormal,
      ),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _copyRowMinHeight),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: t.space1),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(flex: 2, child: label),
            SizedBox(width: t.space3),
            Expanded(flex: 3, child: _valueRow(t, trimmed, tooltip)),
          ],
        ),
      ),
    );
  }
}
