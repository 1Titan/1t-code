import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../application/application.dart';
import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';
import '_dialog_common.dart';
import '_dialog_shell.dart';

part '_resume_parts.dart';

/// 会话选择器弹窗：列出历史会话、搜索、恢复、新建与可选分叉。
class ResumePickerDialog extends StatefulWidget {
  /// 创建会话选择器。
  const ResumePickerDialog({
    super.key,
    required this.sessions,
    required this.onSelect,
    required this.onNew,
    this.onFork,
  });

  /// 会话列表控制器。
  final SessionController sessions;

  /// 选择会话回调；抛出异常表示切换失败。
  final Future<void> Function(String sessionId) onSelect;

  /// 新建会话回调（选择器先关闭）。
  final VoidCallback onNew;

  /// 可选分叉回调。
  final Future<void> Function(String sessionId)? onFork;

  @override
  State<ResumePickerDialog> createState() => _ResumePickerDialogState();
}

class _ResumePickerDialogState extends State<ResumePickerDialog> {
  late final TextEditingController _searchController;
  final ScrollController _scrollController = ScrollController();
  String? _busyId;
  bool _busyIsFork = false;
  String? _actionError;

  SessionController get _sessions => widget.sessions;

  bool get _anyBusy => _busyId != null || _sessions.isSwitching;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: _sessions.query);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_sessions.refresh());
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _newSession() {
    Navigator.of(context).maybePop(false);
    widget.onNew();
  }

  String _switchFailed(Object error) => tr(
    'gui.dialog.resume.switchFailed',
    vars: {'error': describeDialogError(error)},
  );

  Future<void> _runAction(
    SessionSummary session,
    Future<void> Function(String sessionId) action, {
    required bool isFork,
  }) async {
    if (_anyBusy) return;
    setState(() {
      _busyId = session.sessionId;
      _busyIsFork = isFork;
      _actionError = null;
    });
    final errorBefore = _sessions.error;
    try {
      await action(session.sessionId);
      if (!mounted) return;
      final errorAfter = _sessions.error;
      if (errorAfter != null && errorAfter != errorBefore) {
        setState(() {
          _busyId = null;
          _actionError = _switchFailed(errorAfter);
        });
        return;
      }
      Navigator.of(context).maybePop(true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busyId = null;
        _actionError = _switchFailed(error);
      });
    }
  }

  void _select(SessionSummary session) {
    if (session.sessionId == _sessions.activeSessionId) {
      Navigator.of(context).maybePop(false);
      return;
    }
    unawaited(_runAction(session, widget.onSelect, isFork: false));
  }

  void _fork(SessionSummary session) {
    final onFork = widget.onFork;
    if (onFork == null) return;
    unawaited(_runAction(session, onFork, isFork: true));
  }

  Widget _errorBanner(AppTokens t, String message, {VoidCallback? onRetry}) {
    return Padding(
      padding: EdgeInsets.only(bottom: t.space3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DialogErrorBanner(message: message),
          if (onRetry != null) ...[
            SizedBox(height: t.space2),
            Align(
              alignment: Alignment.centerLeft,
              child: AppButton(
                key: const Key('resume-retry'),
                label: tr('gui.dialog.common.retry'),
                icon: Icons.refresh,
                variant: AppButtonVariant.secondary,
                onPressed: onRetry,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(SessionSummary session) {
    final isCurrent = session.sessionId == _sessions.activeSessionId;
    final busy =
        _busyId == session.sessionId ||
        (_sessions.isSwitching && _sessions.switchingTo == session.sessionId);
    final enabled = !_anyBusy;
    final row = _SessionRow(
      key: ValueKey('session-${session.sessionId}'),
      session: session,
      isCurrent: isCurrent,
      busy: busy,
      enabled: enabled,
      onTap: () => _select(session),
    );
    if (widget.onFork == null) return row;
    final t = context.tokens;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: row),
        SizedBox(width: t.space1),
        if (_busyIsFork && _busyId == session.sessionId)
          Padding(
            padding: EdgeInsets.only(right: t.space1),
            child: Semantics(
              label: tr('gui.dialog.common.loading'),
              child: SizedBox(
                width: t.iconSm,
                height: t.iconSm,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: t.primary,
                ),
              ),
            ),
          ),
        DialogIconButton(
          key: ValueKey('session-fork-${session.sessionId}'),
          label: tr('gui.dialog.resume.fork'),
          icon: Icons.call_split,
          visualSize: 28,
          iconSize: 16,
          onPressed: enabled ? () => _fork(session) : null,
        ),
      ],
    );
  }

  Widget _list(AppTokens t, List<SessionSummary> items) {
    final sessionError = _sessions.error;
    final errorText =
        _actionError ??
        (sessionError == null ? null : _switchFailed(sessionError));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (errorText != null)
          _errorBanner(
            t,
            errorText,
            onRetry: _actionError == null
                ? () => unawaited(_sessions.refresh())
                : null,
          ),
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 380),
            child: Scrollbar(
              controller: _scrollController,
              thumbVisibility: true,
              child: ListView.separated(
                key: const Key('resume-list'),
                controller: _scrollController,
                padding: EdgeInsets.zero,
                itemCount: items.length,
                separatorBuilder: (_, _) => SizedBox(height: t.space1 / 2),
                itemBuilder: (context, i) => _row(items[i]),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _empty(AppTokens t) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: t.space6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: t.primarySubtle,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(Icons.forum_outlined, size: 26, color: t.primary),
            ),
            SizedBox(height: t.space3),
            Text(
              tr('gui.session.empty'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: t.text,
                fontSize: t.textTitle,
                fontWeight: t.weightSemibold,
                height: t.lineHeightXl / t.textTitle,
              ),
            ),
            SizedBox(height: t.space4),
            AppButton(
              key: const Key('resume-new'),
              label: tr('gui.dialog.resume.newSession'),
              icon: Icons.add,
              onPressed: _newSession,
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(AppTokens t) {
    final sessions = _sessions;
    if (sessions.isLoading && sessions.items.isEmpty) {
      return DialogSkeleton(
        key: const Key('resume-skeleton'),
        lines: 4,
        lineHeight: 56,
        gap: 2,
        radius: 10,
      );
    }
    if (sessions.error != null && sessions.items.isEmpty) {
      return _errorBanner(
        t,
        _switchFailed(sessions.error!),
        onRetry: () => unawaited(sessions.refresh()),
      );
    }
    if (sessions.items.isEmpty) return _empty(t);
    return _list(t, sessions.items);
  }

  Widget _dialog(AppTokens t, BuildContext context) {
    final sessions = _sessions;
    final isList =
        !(sessions.isLoading && sessions.items.isEmpty) &&
        !(sessions.error != null && sessions.items.isEmpty) &&
        sessions.items.isNotEmpty;
    return DialogShell(
      title: tr('gui.dialog.resume.title'),
      icon: Icons.history,
      iconTone: BadgeTone.info,
      maxWidth: 520,
      scrollable: false,
      actions: [
        AppButton(
          key: const Key('resume-cancel'),
          label: tr('gui.dialog.common.cancel'),
          variant: AppButtonVariant.secondary,
          autofocus: true,
          onPressed: () => Navigator.of(context).maybePop(false),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('resume-search'),
            controller: _searchController,
            onChanged: _sessions.setQuery,
            style: TextStyle(color: t.text, fontSize: t.textMd),
            decoration: dialogInputDecoration(
              t,
              hintText: tr('gui.dialog.resume.search'),
              prefixIcon: Icon(
                Icons.search,
                size: t.iconSm,
                color: t.textMuted,
              ),
            ),
          ),
          SizedBox(height: t.space2),
          if (isList)
            Flexible(child: _body(t))
          else
            SingleChildScrollView(child: _body(t)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ListenableBuilder(
      listenable: _sessions,
      builder: (context, _) => _dialog(t, context),
    );
  }
}
