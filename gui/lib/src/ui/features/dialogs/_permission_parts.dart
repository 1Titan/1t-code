part of 'permission_dialog.dart';

/// 可折叠的脱敏参数摘要行。
class _InputSummary extends StatefulWidget {
  const _InputSummary({
    super.key,
    required this.count,
    required this.text,
    required this.redacted,
  });

  final int count;
  final String text;
  final bool redacted;

  @override
  State<_InputSummary> createState() => _InputSummaryState();
}

class _InputSummaryState extends State<_InputSummary> {
  bool _expanded = false;

  String _label() => tr(
    'gui.dialog.permission.inputSummary',
    vars: {'count': '${widget.count}'},
  );

  Widget _header(AppTokens t) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final label = _label();
    return FocusableAction(
      semanticLabel: label,
      expanded: _expanded,
      onTap: () => setState(() => _expanded = !_expanded),
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: EdgeInsets.symmetric(horizontal: t.space3),
        decoration: BoxDecoration(
          color: t.overlayHover,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            AnimatedRotation(
              turns: _expanded ? 0.25 : 0,
              duration: reduceMotion ? Duration.zero : t.durationFast,
              curve: t.easeStandard,
              child: Icon(
                Icons.chevron_right,
                size: t.iconMd,
                color: t.textMuted,
              ),
            ),
            SizedBox(width: t.space2),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: t.text,
                  fontSize: t.textCode,
                  fontWeight: t.weightMedium,
                  height: t.leadingTight,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _expandedBody(AppTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: t.space2),
        Container(
          padding: EdgeInsets.all(t.space3),
          decoration: BoxDecoration(
            color: t.codeBackground,
            borderRadius: BorderRadius.circular(t.radiusSm),
            border: Border.all(color: t.codeBorder),
          ),
          child: SelectableText(
            widget.text,
            style: TextStyle(
              color: t.text,
              fontSize: t.textCode,
              fontFamily: AppTokens.fontMono.join(','),
              height: t.leadingCode,
            ),
          ),
        ),
        if (widget.redacted) ...[
          SizedBox(height: t.space2),
          Align(
            alignment: Alignment.centerLeft,
            child: StatusBadge(
              label: tr('gui.dialog.permission.redacted'),
              icon: Icons.lock_outline,
              tone: BadgeTone.info,
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [_header(t), if (_expanded) _expandedBody(t)],
    );
  }
}
