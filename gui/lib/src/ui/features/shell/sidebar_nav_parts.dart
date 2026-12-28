part of 'sidebar_nav.dart';

const double _brandSize = 24;
const double _newSessionHeight = 36;
const double _searchHeight = 32;
const double _entryHeight = 32;
const double _themeIconSize = 28;
const double _smallIconButton = 28;

/// 宽屏常驻侧栏：发丝线边界 + 扁平行列表，不再使用卡片容器。
class _SidebarExpanded extends StatelessWidget {
  const _SidebarExpanded({
    required this.controller,
    required this.actions,
    required this.appVersion,
  });

  final AppController controller;
  final SidebarActions actions;
  final String appVersion;

  Widget _brandMark(AppTokens t) {
    return Container(
      width: _brandSize,
      height: _brandSize,
      alignment: Alignment.center,
      // 字标用更深的主色底（primaryActive），白字/深字对比度均 ≥ 6.8:1。
      decoration: BoxDecoration(
        color: t.primaryActive,
        borderRadius: BorderRadius.circular(t.radiusSm),
      ),
      child: Text(
        '1t',
        style: TextStyle(
          color: t.primaryOn,
          fontSize: t.textCode,
          fontWeight: t.weightSemibold,
          fontFamily: AppTokens.fontMono.first,
          fontFamilyFallback: AppTokens.fallbackMono,
          height: 1,
        ),
      ),
    );
  }

  Widget _brandRow(AppTokens t) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 36),
      child: Row(
        key: const Key('sidebar-brand'),
        children: [
          _brandMark(t),
          SizedBox(width: t.space2),
          Expanded(
            child: Text(
              tr('gui.shell.brand'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.sidebarText,
                fontSize: t.textBody,
                fontWeight: t.weightSemibold,
                height: 1.4,
              ),
            ),
          ),
          SizedBox(width: t.space2),
          Text(
            'v$appVersion',
            key: const Key('sidebar-version'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.sidebarTextMuted,
              fontSize: t.textMicro,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _cwdLine(AppTokens t, String cwd) {
    return Tooltip(
      message: cwd,
      child: Row(
        children: [
          Icon(Icons.folder_outlined, size: 12, color: t.sidebarTextMuted),
          SizedBox(width: t.space1),
          Expanded(
            child: Text(
              sidebarShortPath(cwd),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.sidebarTextMuted,
                fontSize: t.textMeta,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _brand(BuildContext context, AppTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [_brandRow(t), _cwdLine(t, controller.cwd)],
    );
  }

  Widget _sessionsHeader(AppTokens t) {
    final tooltip = tr('gui.shell.allSessions');
    return Row(
      children: [
        Expanded(
          child: Text(
            tr('gui.shell.recentSessions'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.sidebarTextMuted,
              fontSize: t.textMeta,
              fontWeight: t.weightMedium,
              height: 1.4,
            ),
          ),
        ),
        Tooltip(
          message: tooltip,
          excludeFromSemantics: true,
          child: FocusableAction(
            key: const Key('all-sessions-btn'),
            semanticLabel: tooltip,
            borderRadius: BorderRadius.circular(t.radiusSm),
            onTap: actions.onOpenSessions,
            child: SizedBox(
              width: _smallIconButton,
              height: _smallIconButton,
              child: Icon(
                Icons.unfold_more,
                size: t.iconSm,
                color: t.sidebarTextMuted,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _themeIcons(BuildContext context, AppTokens t) {
    return Row(
      key: const Key('theme-toggle'),
      children: [
        for (final mode in AppThemeMode.values)
          _ThemeIconButton(
            key: Key('theme-option-${mode.name}'),
            mode: mode,
            selected: controller.themeMode == mode,
            onTap: () => controller.setThemeMode(mode),
          ),
      ],
    );
  }

  Widget _connectionStatus(
    AppTokens t,
    ChatController chat,
    (String, BadgeTone, IconData) connection,
  ) {
    final label = sidebarConnectionLabel(chat, connection);
    return Tooltip(
      message: chat.connectionStatus ?? label,
      excludeFromSemantics: true,
      child: FocusableAction(
        key: const Key('connection-status'),
        semanticLabel: label,
        borderRadius: BorderRadius.circular(t.radiusSm),
        onTap: actions.onOpenDiagnostics,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _entryHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                Icon(
                  connection.$3,
                  size: 14,
                  color: sidebarConnectionColor(t, connection.$2),
                ),
                SizedBox(width: t.space1 + 2),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.sidebarTextMuted,
                      fontSize: t.textMeta,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _footer(
    BuildContext context,
    AppTokens t,
    ChatController chat,
    (String, BadgeTone, IconData) connection,
  ) {
    final statsTrailing = sidebarStatsSummary(chat);
    final statsTooltip = sidebarStatsTooltip(chat);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Divider(height: 1, color: t.borderHairline),
        SizedBox(height: t.space1),
        _FlatRowButton(
          actionKey: const Key('nav-todos'),
          icon: Icons.checklist_outlined,
          label: tr('gui.shell.todos'),
          trailing: sidebarTodosSummary(chat),
          onTap: actions.onOpenTodos,
        ),
        _FlatRowButton(
          actionKey: const Key('nav-stats'),
          icon: Icons.bar_chart_outlined,
          label: tr('gui.shell.stats'),
          trailing: statsTrailing,
          tooltip: statsTooltip,
          semanticLabel: statsTrailing == null
              ? tr('gui.shell.stats')
              : '${tr('gui.shell.stats')} $statsTrailing',
          onTap: actions.onOpenStats,
        ),
        _FlatRowButton(
          actionKey: const Key('nav-settings'),
          icon: Icons.settings_outlined,
          label: tr('gui.shell.settings'),
          onTap: actions.onOpenSettings,
        ),
        SizedBox(height: t.space1),
        _themeIcons(context, t),
        SizedBox(height: t.space1),
        _connectionStatus(t, chat, connection),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final chat = controller.chat;
    final sessions = controller.sessions;
    final connection = sidebarConnection(chat);
    final queryActive = sessions.query.trim().isNotEmpty;
    final showSearch = sessions.items.isNotEmpty || queryActive;
    return Container(
      key: const Key('sidebar-expanded'),
      decoration: BoxDecoration(
        color: t.sidebar,
        border: Border(right: BorderSide(color: t.borderHairline)),
      ),
      child: SafeArea(
        right: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _brand(context, t),
              SizedBox(height: t.space2),
              _FlatRowButton(
                actionKey: const Key('new-session-btn'),
                icon: Icons.add,
                iconColor: t.primary,
                label: tr('gui.shell.newSession'),
                radius: t.radiusMd,
                height: _newSessionHeight,
                onTap: actions.onNewSession,
              ),
              if (showSearch) ...[
                SizedBox(height: t.space2),
                _SessionSearchField(sessions: sessions),
              ],
              SizedBox(height: t.space2),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _sessionsHeader(t),
                      if (queryActive)
                        Padding(
                          padding: const EdgeInsets.only(left: 10, top: 2),
                          child: Text(
                            '${sessions.items.length}',
                            key: const Key('session-search-count'),
                            style: TextStyle(
                              color: t.sidebarTextMuted,
                              fontSize: t.textMeta,
                              fontFeatures: AppTokens.tabularFeatures,
                              height: 1.4,
                            ),
                          ),
                        ),
                      SessionList(
                        sessions: sessions,
                        onOpen: actions.onOpenSession,
                        onNewSession: actions.onNewSession,
                        maxItems: queryActive ? null : 5,
                        isRunning: chat.isRunning,
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: t.space2),
              _footer(context, t, chat, connection),
            ],
          ),
        ),
      ),
    );
  }
}
