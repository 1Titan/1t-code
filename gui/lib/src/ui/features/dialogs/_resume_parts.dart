part of 'resume_picker_dialog.dart';

const double _resumeRowHeight = 52;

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

  String _metaText(BuildContext context) {
    return [
      _relative(context),
      if (session.model.trim().isNotEmpty) session.model.trim(),
      tr(
        'gui.dialog.resume.eventsCount',
        vars: {'count': '${session.eventCount}'},
      ),
    ].join(' · ');
  }

  TextStyle _metaStyle(AppTokens t) => TextStyle(
    color: t.textMuted,
    fontSize: t.textMeta,
    height: t.lineHeightMeta / t.textMeta,
    fontFeatures: AppTokens.tabularFeatures,
  );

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
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _leading(t),
        Expanded(
          child: Text(
            _title(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.text,
              fontSize: t.textMd,
              fontWeight: t.weightSemibold,
              height: t.leadingTight,
            ),
          ),
        ),
        if (isCurrent) ...[
          SizedBox(width: t.space2),
          Text(
            tr('gui.shared.current'),
            style: TextStyle(
              color: t.primary,
              fontSize: t.textMicro,
              fontWeight: t.weightMedium,
              height: t.leadingCompact,
            ),
          ),
        ],
      ],
    );
  }

  Widget _body(AppTokens t, BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _titleRow(t),
        SizedBox(height: 2),
        Tooltip(
          message: _absolute(context),
          child: Text(
            _metaText(context),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: _metaStyle(t),
          ),
        ),
      ],
    );
  }

  Widget _surface(AppTokens t, BuildContext context, BorderRadius radius) {
    return Ink(
      decoration: BoxDecoration(
        color: isCurrent ? t.rowSelected : t.transparent,
        borderRadius: radius,
      ),
      child: Stack(
        children: [
          if (isCurrent)
            Positioned(
              left: 0,
              top: 8,
              bottom: 8,
              width: 2,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: t.primary,
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
            ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _resumeRowHeight),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: t.space3, vertical: 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: _body(t, context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final radius = BorderRadius.circular(kDialogRowRadius);
    return Semantics(
      container: true,
      selected: isCurrent,
      button: true,
      label: _title(),
      excludeSemantics: true,
      onTap: enabled ? onTap : null,
      child: FocusRing(
        borderRadius: radius,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: enabled ? onTap : null,
            excludeFromSemantics: true,
            borderRadius: radius,
            hoverColor: t.rowHover,
            splashFactory: NoSplash.splashFactory,
            focusColor: t.transparent,
            child: _surface(t, context, radius),
          ),
        ),
      ),
    );
  }
}
