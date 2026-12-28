import 'package:material_ui/material_ui.dart';

import '../../../application/application.dart';
import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';

/// 当前界面的语言代码（`zh` / `en`），用于相对时间等格式化。
String uiLanguageOf(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'en' ? 'en' : 'zh';

String _twoDigits(int value) => value.toString().padLeft(2, '0');

/// 会话列表标题：优先使用标题，空标题回退「新对话 · MM-DD」。
String sessionListTitle(SessionSummary session) {
  final title = session.title.trim();
  if (title.isNotEmpty) return title;
  final local = session.updatedAt.toLocal();
  final date = '${_twoDigits(local.month)}-${_twoDigits(local.day)}';
  return '${tr('gui.session.untitled')} · $date';
}

/// 会话列表副标题：`相对时间 · 模型`。
String sessionListSubtitle(SessionSummary session, String language) {
  final relative = formatRelativeTime(session.updatedAt, language: language);
  final model = session.model.trim();
  return model.isEmpty ? relative : '$relative · $model';
}

/// 会话列表：展示 [SessionController] 的加载/错误/空/列表状态，可复用于侧栏与抽屉。
class SessionList extends StatelessWidget {
  /// 创建会话列表。
  const SessionList({
    super.key,
    required this.sessions,
    required this.onOpen,
    required this.onNewSession,
    this.maxItems,
    this.isRunning = false,
  });

  /// 会话控制器。
  final SessionController sessions;

  /// 打开指定会话的回调（传入 sessionId）。
  final ValueChanged<String> onOpen;

  /// 新建会话回调。
  final VoidCallback onNewSession;

  /// 最多展示的条目数；为空时展示全部。
  final int? maxItems;

  /// 当前活动会话是否正在运行（活动行显示脉冲点）。
  final bool isRunning;

  String _localizeError(String raw) => raw.startsWith('gui.') ? tr(raw) : raw;

  Widget _empty(AppTokens t) {
    final queryActive = sessions.query.trim().isNotEmpty;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: t.space4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr('gui.session.empty'),
            style: TextStyle(
              color: t.sidebarTextMuted,
              fontSize: t.textSm,
              height: t.leadingNormal,
            ),
          ),
          if (!queryActive) ...[
            SizedBox(height: t.space2),
            Align(
              alignment: Alignment.centerLeft,
              child: AppButton(
                key: const Key('session-empty-new'),
                label: tr('gui.shell.newSession'),
                icon: Icons.add,
                size: AppButtonSize.small,
                variant: AppButtonVariant.secondary,
                onPressed: onNewSession,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _errorState(AppTokens t, String error) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: t.space3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _localizeError(error),
            style: TextStyle(
              color: t.dangerText,
              fontSize: t.textSm,
              height: t.leadingNormal,
            ),
          ),
          SizedBox(height: t.space2),
          AppButton(
            key: const Key('session-list-retry'),
            label: tr('gui.shared.retry'),
            size: AppButtonSize.small,
            variant: AppButtonVariant.secondary,
            onPressed: sessions.refresh,
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, AppTokens t) {
    final all = sessions.items;
    if (sessions.isLoading && all.isEmpty) {
      return LoadingState(lines: 3, delay: Duration.zero);
    }
    final error = sessions.error;
    if (error != null && all.isEmpty) return _errorState(t, error);
    if (all.isEmpty) return _empty(t);
    final language = uiLanguageOf(context);
    final limit = maxItems;
    final visible = limit == null || all.length <= limit
        ? all
        : all.sublist(0, limit);
    final active = sessions.activeSessionId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final session in visible)
          _SessionRow(
            session: session,
            title: sessionListTitle(session),
            subtitle: sessionListSubtitle(session, language),
            selected: session.sessionId == active,
            running: isRunning && session.sessionId == active,
            onTap: () => onOpen(session.sessionId),
          ),
        if (error != null)
          Padding(
            padding: EdgeInsets.only(top: t.space1),
            child: Text(
              _localizeError(error),
              style: TextStyle(
                color: t.dangerText,
                fontSize: t.textXs,
                height: t.leadingNormal,
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ListenableBuilder(
      listenable: sessions,
      builder: (context, _) => _body(context, t),
    );
  }
}

class _SessionRow extends StatefulWidget {
  const _SessionRow({
    required this.session,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.running,
    required this.onTap,
  });

  final SessionSummary session;
  final String title;
  final String subtitle;
  final bool selected;
  final bool running;
  final VoidCallback onTap;

  @override
  State<_SessionRow> createState() => _SessionRowState();
}

class _SessionRowState extends State<_SessionRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final selected = widget.selected;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration = reduceMotion ? Duration.zero : t.durationFast;
    final background = selected
        ? t.sidebarActive
        : _hovered
        ? t.overlayHover
        : t.sidebar.withValues(alpha: 0);
    final semanticLabel = widget.subtitle.isEmpty
        ? widget.title
        : '${widget.title}, ${widget.subtitle}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Tooltip(
        message: widget.title,
        excludeFromSemantics: true,
        waitDuration: const Duration(milliseconds: 600),
        child: FocusableAction(
          key: Key('session-item-${widget.session.sessionId}'),
          semanticLabel: semanticLabel,
          selected: selected,
          borderRadius: BorderRadius.circular(_sessionRowRadius),
          onTap: widget.onTap,
          child: MouseRegion(
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: AnimatedContainer(
              duration: duration,
              curve: t.easeStandard,
              constraints: BoxConstraints(minHeight: t.space12 + t.space1),
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(_sessionRowRadius),
              ),
              child: Stack(
                children: [
                  if (selected)
                    Positioned(
                      left: 6,
                      top: 10,
                      bottom: 10,
                      child: Container(
                        width: 3,
                        decoration: BoxDecoration(
                          color: t.primary,
                          borderRadius: BorderRadius.circular(t.radiusFull),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
                    child: _texts(t),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _texts(AppTokens t) {
    final selected = widget.selected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: t.sidebarText,
                  fontSize: t.textBody,
                  fontWeight: selected ? t.weightSemibold : t.weightMedium,
                  height: t.leadingNormal,
                ),
              ),
            ),
            if (widget.running) ...[
              SizedBox(width: t.space1 + 2),
              _RunningDot(color: t.primary),
            ],
          ],
        ),
        Text(
          widget.subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: t.sidebarTextMuted,
            fontSize: t.textMeta,
            height: t.lineHeightXs / t.textMeta,
          ),
        ),
      ],
    );
  }
}

const double _sessionRowRadius = 10;
const double _runningDotSize = 6;

class _RunningDot extends StatelessWidget {
  const _RunningDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('session-running-dot'),
      width: _runningDotSize,
      height: _runningDotSize,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

/// 会话抽屉内容：标题、关闭、搜索框、会话列表与新建会话按钮（medium/compact 复用）。
class SessionDrawer extends StatefulWidget {
  /// 创建会话抽屉。
  const SessionDrawer({
    super.key,
    required this.sessions,
    required this.onOpen,
    required this.onNewSession,
    required this.onClose,
  });

  /// 会话控制器。
  final SessionController sessions;

  /// 打开指定会话的回调。
  final ValueChanged<String> onOpen;

  /// 新建会话回调。
  final VoidCallback onNewSession;

  /// 关闭抽屉回调。
  final VoidCallback onClose;

  @override
  State<SessionDrawer> createState() => _SessionDrawerState();
}

class _SessionDrawerState extends State<SessionDrawer> {
  late final TextEditingController _search;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: widget.sessions.query);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) => widget.sessions.setQuery(value);

  Widget _header(AppTokens t) {
    return Row(
      children: [
        Expanded(
          child: Text(
            tr('gui.shell.sessions'),
            style: TextStyle(
              color: t.sidebarText,
              fontSize: t.textSection,
              fontWeight: t.weightSemibold,
              height: t.leadingNormal,
            ),
          ),
        ),
        FocusRing(
          child: IconButton(
            key: const Key('session-drawer-close'),
            tooltip: tr('gui.shared.close'),
            onPressed: widget.onClose,
            icon: Icon(Icons.close, size: t.iconMd),
          ),
        ),
      ],
    );
  }

  Widget _searchField(AppTokens t) {
    return TextField(
      key: const Key('session-drawer-search'),
      controller: _search,
      onChanged: _onQueryChanged,
      style: TextStyle(color: t.text, fontSize: t.textBody),
      decoration: InputDecoration(
        hintText: tr('gui.shell.sessionSearch'),
        prefixIcon: Icon(Icons.search, size: t.iconSm, color: t.textMuted),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      key: const Key('session-drawer'),
      color: t.sidebar,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(t.space4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(t),
              SizedBox(height: t.space3),
              _searchField(t),
              SizedBox(height: t.space3),
              Expanded(
                child: SingleChildScrollView(
                  child: SessionList(
                    sessions: widget.sessions,
                    onOpen: widget.onOpen,
                    onNewSession: widget.onNewSession,
                  ),
                ),
              ),
              SizedBox(height: t.space3),
              AppButton(
                key: const Key('session-drawer-new'),
                label: tr('gui.shell.newSession'),
                icon: Icons.add,
                onPressed: widget.onNewSession,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
