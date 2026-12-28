part of 'resume_picker_dialog.dart';

class _SessionRow extends StatelessWidget {
  const _SessionRow({
    super.key,
    required this.session,
    required this.isCurrent,
    required this.busy,
    required this.enabled,
    required this.onTap,
  });

  final SessionSummary session;
  final bool isCurrent;
  final bool busy;
  final bool enabled;
  final VoidCallback? onTap;

  String _title() {
    final title = session.title.trim();
    if (title.isNotEmpty) return title;
    final id = session.sessionId;
    return id.length <= 8 ? id : id.substring(0, 8);
  }

  String _relative(BuildContext context) {
    final diff = DateTime.now().difference(session.updatedAt);
    if (!diff.isNegative && diff.inMinutes < 1) {
      return tr('gui.dialog.resume.updatedJustNow');
    }
    final language = Localizations.maybeLocaleOf(context)?.languageCode ?? 'zh';
    return formatRelativeTime(session.updatedAt, language: language);
  }

  String _absolute(BuildContext context) {
    final language = Localizations.maybeLocaleOf(context)?.languageCode ?? 'zh';
    return formatAbsoluteTime(session.updatedAt, language: language);
  }

  TextStyle _metaStyle(AppTokens t) =>
      TextStyle(color: t.textMuted, fontSize: t.textXs, height: t.leadingTight);

  Widget _meta(AppTokens t, BuildContext context) {
    return Wrap(
      spacing: t.space2,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Tooltip(
          message: _absolute(context),
          child: Text(_relative(context), style: _metaStyle(t)),
        ),
        if (session.model.trim().isNotEmpty)
          Text(session.model, style: _metaStyle(t)),
        if (session.provider.trim().isNotEmpty)
          Text(session.provider, style: _metaStyle(t)),
        Text(
          tr(
            'gui.dialog.resume.eventsCount',
            vars: {'count': '${session.eventCount}'},
          ),
          style: _metaStyle(t),
        ),
      ],
    );
  }

  Widget _leading(AppTokens t) {
    if (!busy) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(right: t.space2),
      child: Semantics(
        label: tr('gui.dialog.common.loading'),
        child: SizedBox(
          width: t.iconSm,
          height: t.iconSm,
          child: CircularProgressIndicator(strokeWidth: 2, color: t.primary),
        ),
      ),
    );
  }

  Widget _titleRow(AppTokens t) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _leading(t),
        Expanded(
          child: Text(
            _title(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.text,
              fontSize: t.textMd,
              fontWeight: t.weightSemibold,
              height: t.leadingNormal,
            ),
          ),
        ),
        if (isCurrent) ...[
          SizedBox(width: t.space2),
          StatusBadge(
            label: tr('gui.dialog.common.current'),
            tone: BadgeTone.info,
            icon: Icons.check,
          ),
        ],
      ],
    );
  }

  Widget _body(AppTokens t, BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 3,
          height: 20,
          margin: EdgeInsets.only(top: 2, right: t.space2),
          decoration: BoxDecoration(
            color: isCurrent ? t.primary : t.primary.withValues(alpha: 0),
            borderRadius: BorderRadius.circular(t.radiusFull),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [_titleRow(t), SizedBox(height: 2), _meta(t, context)],
          ),
        ),
      ],
    );
  }

  Widget _surface(AppTokens t, BuildContext context) {
    return FocusRing(
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: enabled ? onTap : null,
          excludeFromSemantics: true,
          borderRadius: BorderRadius.circular(10),
          hoverColor: t.overlayHover,
          splashFactory: NoSplash.splashFactory,
          focusColor: t.surface.withValues(alpha: 0),
          child: Ink(
            decoration: BoxDecoration(
              color: isCurrent
                  ? t.primarySubtle
                  : t.surface.withValues(alpha: 0),
              borderRadius: BorderRadius.circular(10),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: t.space3,
                  vertical: t.space2,
                ),
                child: _body(t, context),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      container: true,
      selected: isCurrent,
      button: true,
      label: _title(),
      excludeSemantics: true,
      onTap: enabled ? onTap : null,
      child: _surface(t, context),
    );
  }
}
