part of 'permission_dialog.dart';

({String key, BadgeTone tone, IconData icon}) _riskInfo(RiskLevel risk) {
  return switch (risk) {
    RiskLevel.low => (
      key: 'low',
      tone: BadgeTone.success,
      icon: Icons.verified_user_outlined,
    ),
    RiskLevel.medium => (
      key: 'medium',
      tone: BadgeTone.warning,
      icon: Icons.warning_amber_rounded,
    ),
    RiskLevel.high => (
      key: 'high',
      tone: BadgeTone.danger,
      icon: Icons.error_outline,
    ),
  };
}

extension _PermissionEscHint on _PermissionDialogState {
  Widget _escHint(AppTokens t) {
    return Wrap(
      spacing: t.space2,
      runSpacing: t.space1,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          padding: EdgeInsets.symmetric(horizontal: t.space1, vertical: 2),
          decoration: BoxDecoration(
            color: t.kbdBg,
            borderRadius: BorderRadius.circular(t.radiusSm),
            border: Border.all(color: t.kbdBorder),
          ),
          child: Text(
            'Esc',
            style: TextStyle(
              color: t.textMuted,
              fontSize: t.textMicro,
              fontFamily: AppTokens.fontMono.first,
              fontFamilyFallback: AppTokens.fontMono.skip(1).toList(),
            ),
          ),
        ),
        Text(
          tr('gui.dialog.permission.deny'),
          style: TextStyle(
            color: t.textMuted,
            fontSize: t.textXs,
            height: t.leadingTight,
          ),
        ),
      ],
    );
  }
}

/// 可折叠的脱敏参数摘要行（无边框 + codeBackground 区块）。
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

  void _toggle() => setState(() => _expanded = !_expanded);

  Widget _headerRow(AppTokens t, String label, bool reduceMotion) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 36),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: t.space1),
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
            SizedBox(width: t.space1),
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

  Widget _header(AppTokens t) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final label = _label();
    final radius = BorderRadius.circular(kDialogRowRadius);
    return Semantics(
      button: true,
      expanded: _expanded,
      label: label,
      excludeSemantics: true,
      onTap: _toggle,
      child: FocusRing(
        borderRadius: radius,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: _toggle,
            excludeFromSemantics: true,
            borderRadius: radius,
            hoverColor: t.rowHover,
            splashFactory: NoSplash.splashFactory,
            focusColor: t.transparent,
            child: _headerRow(t, label, reduceMotion),
          ),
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
          ),
          child: SelectableText(
            widget.text,
            style: TextStyle(
              color: t.text,
              fontSize: t.textCode,
              fontFamily: AppTokens.fontMono.first,
              fontFamilyFallback: AppTokens.fontMono.skip(1).toList(),
              height: t.leadingCode,
            ),
          ),
        ),
        if (widget.redacted) ...[
          SizedBox(height: t.space2),
          Row(
            children: [
              Icon(Icons.lock_outline, size: 14, color: t.textMuted),
              SizedBox(width: t.space1),
              Text(
                tr('gui.dialog.permission.redacted'),
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: t.textXs,
                  height: t.leadingTight,
                ),
              ),
            ],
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
