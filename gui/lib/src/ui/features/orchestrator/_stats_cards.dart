part of 'orchestrator_panel.dart';

class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.title, required this.child});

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
          style: TextStyle(
            color: t.textMuted,
            fontSize: t.textMeta,
            fontWeight: t.weightSemibold,
            letterSpacing: 0.4,
            height: t.leadingCompact,
          ),
        ),
        SizedBox(height: 6),
        Container(
          padding: EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: t.surfaceRaised,
            borderRadius: BorderRadius.circular(_groupCardRadius),
            border: Border.all(color: t.borderHairline),
          ),
          child: child,
        ),
      ],
    );
  }
}

class _KeyValueRow extends StatelessWidget {
  const _KeyValueRow({required this.label, required this.value, this.hint});

  final String label;
  final String value;
  final String? hint;

  Widget _valueColumn(AppTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            color: t.text,
            fontSize: t.textCode,
            height: t.leadingCode,
          ),
        ),
        if (hint != null)
          Text(
            hint!,
            style: TextStyle(
              color: t.textMuted,
              fontSize: t.textMeta,
              height: t.leadingCompact,
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 28),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: _labelColumnWidth,
              child: Text(
                label,
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: t.textMeta,
                  height: t.leadingCompact,
                ),
              ),
            ),
            SizedBox(width: t.space2),
            Expanded(child: _valueColumn(t)),
          ],
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(_metricRadius),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: t.textMuted,
              fontSize: t.textMeta,
              height: t.leadingCompact,
            ),
          ),
          SizedBox(height: t.space1),
          Text(
            value,
            style: orchMonoStyle(
              t,
              fontSize: t.textBody,
              fontWeight: t.weightSemibold,
              height: t.leadingCode,
            ),
          ),
        ],
      ),
    );
  }
}

class _TotalMetric extends StatelessWidget {
  const _TotalMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(_metricRadius),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: t.textMuted,
                fontSize: t.textMeta,
                height: t.leadingCompact,
              ),
            ),
          ),
          SizedBox(width: t.space2),
          Text(
            value,
            style: orchMonoStyle(
              t,
              fontSize: t.textBody + 2,
              fontWeight: t.weightSemibold,
              height: t.leadingCompact,
            ),
          ),
        ],
      ),
    );
  }
}

class _CopyField extends StatefulWidget {
  const _CopyField({
    required this.fieldId,
    required this.label,
    required this.value,
  });

  final String fieldId;
  final String label;
  final String value;

  @override
  State<_CopyField> createState() => _CopyFieldState();
}

class _CopyFieldState extends State<_CopyField> {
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

  Widget _valueRow(AppTokens t, String tooltip) {
    final trimmed = widget.value.trim();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: SelectableText(
            trimmed,
            style: orchMonoStyle(
              t,
              fontSize: t.textMeta,
              height: t.leadingCompact,
              color: t.text,
            ),
          ),
        ),
        SizedBox(width: t.space1),
        AppIconButton(
          key: Key('stats-copy-${widget.fieldId}'),
          icon: _copied ? Icons.check : Icons.copy,
          iconSize: 16,
          tooltip: tooltip,
          color: _copied ? t.successText : t.textMuted,
          onPressed: () => _copy(trimmed),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final trimmed = widget.value.trim();
    final label = Text(
      widget.label,
      style: TextStyle(
        color: t.textMuted,
        fontSize: t.textMeta,
        height: t.leadingCompact,
      ),
    );
    if (trimmed.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          label,
          SizedBox(height: t.space1),
          Text(
            _dash,
            style: TextStyle(
              color: t.text,
              fontSize: t.textCode,
              height: t.leadingCode,
            ),
          ),
        ],
      );
    }
    final tooltip = _copied ? tr('gui.stats.copied') : tr('gui.stats.copy');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        label,
        SizedBox(height: t.space1),
        _valueRow(t, tooltip),
      ],
    );
  }
}
