import 'package:material_ui/material_ui.dart';

import '../../../application/application.dart';
import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';
import '../sessions/session_drawer.dart';
import 'sidebar_bar.dart';
import 'sidebar_common.dart';
import 'sidebar_rail.dart';

/// 左侧导航的三种形态：宽屏常驻侧栏、中屏图标轨、窄屏底部导航。
enum SidebarMode { expanded, rail, bar }

/// 左侧导航：品牌、新建会话、搜索、最近会话、待办/用量/设置、主题三态与连接状态。
class SidebarNav extends StatelessWidget {
  /// 创建导航栏。
  const SidebarNav({
    super.key,
    required this.controller,
    required this.mode,
    required this.actions,
    this.appVersion = '0.3.0',
  });

  /// 应用控制器。
  final AppController controller;

  /// 展示形态。
  final SidebarMode mode;

  /// 导航动作集合。
  final SidebarActions actions;

  /// 品牌行显示的版本号。
  final String appVersion;

  Widget _brand(AppTokens t) {
    final cwd = controller.cwd;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Tooltip(
          message: cwd,
          child: Row(
            key: const Key('sidebar-brand'),
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: t.primary,
                  borderRadius: BorderRadius.circular(t.radiusSm),
                ),
                child: Text(
                  '1t',
                  style: TextStyle(
                    color: t.primaryOn,
                    fontSize: t.textCode,
                    fontWeight: t.weightBold,
                    fontFamily: AppTokens.fontMono.first,
                    fontFamilyFallback: AppTokens.fontMono.sublist(1),
                    height: 1,
                  ),
                ),
              ),
              SizedBox(width: t.space2 + 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      tr('gui.shell.brand'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.sidebarText,
                        fontSize: t.textSection,
                        fontWeight: t.weightSemibold,
                        height: t.lineHeightLg / t.textSection,
                      ),
                    ),
                    Text(
                      'v$appVersion',
                      key: const Key('sidebar-version'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.sidebarTextMuted,
                        fontSize: t.textMeta,
                        height: t.lineHeightXs / t.textMeta,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: t.space2),
        Tooltip(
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
        ),
      ],
    );
  }

  Widget _newSessionButton() {
    return Row(
      children: [
        Expanded(
          child: AppButton(
            key: const Key('new-session-btn'),
            label: tr('gui.shell.newSession'),
            icon: Icons.add,
            onPressed: actions.onNewSession,
          ),
        ),
      ],
    );
  }

  Widget _sessionsHeader(AppTokens t) {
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
              fontWeight: t.weightSemibold,
              height: 1.4,
            ),
          ),
        ),
        Tooltip(
          message: tr('gui.shell.allSessions'),
          excludeFromSemantics: true,
          child: FocusableAction(
            key: const Key('all-sessions-btn'),
            semanticLabel: tr('gui.shell.allSessions'),
            onTap: actions.onOpenSessions,
            child: ExcludeSemantics(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: t.space2,
                  vertical: t.space2,
                ),
                child: Text(
                  tr('gui.shell.allSessions'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.primary,
                    fontSize: t.textMeta,
                    fontWeight: t.weightMedium,
                    height: 1.4,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _row(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required String label,
    String? trailing,
    String? tooltip,
    String? semanticLabel,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: FocusableAction(
        key: key,
        semanticLabel: semanticLabel ?? label,
        onTap: onTap,
        child: ExcludeSemantics(
          child: _SidebarEntry(
            tooltip: tooltip,
            icon: icon,
            label: label,
            trailing: trailing,
          ),
        ),
      ),
    );
  }

  Widget _themeControl(BuildContext context, AppTokens t) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: t.space1),
      child: Row(
        key: const Key('theme-toggle'),
        children: [
          Expanded(
            child: Text(
              tr('gui.shell.theme.label'),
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
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: t.overlayHover,
              borderRadius: BorderRadius.circular(t.radiusFull),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final mode in AppThemeMode.values)
                  _themeSegment(context, t, mode, controller.themeMode == mode),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _themeSegment(
    BuildContext context,
    AppTokens t,
    AppThemeMode mode,
    bool selected,
  ) {
    final tooltip = tr(sidebarThemeKey(mode));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: Tooltip(
        message: tooltip,
        excludeFromSemantics: true,
        child: FocusableAction(
          key: Key('theme-option-${mode.name}'),
          semanticLabel: tooltip,
          selected: selected,
          borderRadius: BorderRadius.circular(t.radiusSm),
          onTap: () => controller.setThemeMode(mode),
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : t.durationFast,
            curve: t.easeStandard,
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: selected
                  ? t.primarySubtle
                  : t.sidebar.withValues(alpha: 0),
              borderRadius: BorderRadius.circular(t.radiusSm),
            ),
            child: Icon(
              sidebarThemeIcon(mode),
              size: t.iconSm,
              color: selected ? t.primary : t.sidebarTextMuted,
            ),
          ),
        ),
      ),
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
        onTap: actions.onOpenDiagnostics,
        child: ExcludeSemantics(
          child: _SidebarEntry(
            height: 28,
            padding: EdgeInsets.symmetric(horizontal: t.space2),
            leading: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: sidebarConnectionColor(t, connection.$2),
                shape: BoxShape.circle,
              ),
            ),
            label: label,
          ),
        ),
      ),
    );
  }

  Widget _expanded(BuildContext context, AppTokens t) {
    final chat = controller.chat;
    final sessions = controller.sessions;
    final connection = sidebarConnection(chat);
    final queryActive = sessions.query.trim().isNotEmpty;
    final showSearch = sessions.items.isNotEmpty || queryActive;
    final statsTrailing = sidebarStatsSummary(chat);
    final statsTooltip = sidebarStatsTooltip(chat);
    return Container(
      key: const Key('sidebar-expanded'),
      decoration: BoxDecoration(
        color: t.sidebar,
        border: Border(right: BorderSide(color: t.borderSubtle)),
      ),
      child: SafeArea(
        right: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _brand(t),
              SizedBox(height: t.space3),
              _newSessionButton(),
              if (showSearch) ...[
                SizedBox(height: t.space3),
                _SessionSearchField(sessions: sessions),
              ],
              SizedBox(height: t.space3),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _sessionsHeader(t),
                      SizedBox(height: t.space1),
                      if (queryActive)
                        Padding(
                          padding: EdgeInsets.only(
                            left: t.space2,
                            bottom: t.space1,
                          ),
                          child: Text(
                            '${sessions.items.length}',
                            key: const Key('session-search-count'),
                            style: TextStyle(
                              color: t.sidebarTextMuted,
                              fontSize: t.textMeta,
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
              Divider(height: 1, color: t.borderSubtle),
              SizedBox(height: t.space2),
              _row(
                context,
                key: const Key('nav-todos'),
                icon: Icons.checklist_outlined,
                label: tr('gui.shell.todos'),
                trailing: sidebarTodosSummary(chat),
                onTap: actions.onOpenTodos,
              ),
              _row(
                context,
                key: const Key('nav-stats'),
                icon: Icons.bar_chart_outlined,
                label: tr('gui.shell.stats'),
                trailing: statsTrailing,
                tooltip: statsTooltip,
                semanticLabel: statsTrailing == null
                    ? tr('gui.shell.stats')
                    : '${tr('gui.shell.stats')} $statsTrailing',
                onTap: actions.onOpenStats,
              ),
              _row(
                context,
                key: const Key('nav-settings'),
                icon: Icons.settings_outlined,
                label: tr('gui.shell.settings'),
                onTap: actions.onOpenSettings,
              ),
              SizedBox(height: t.space2),
              _themeControl(context, t),
              SizedBox(height: t.space1),
              _connectionStatus(t, chat, connection),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (mode == SidebarMode.rail) {
      return SidebarRail(
        controller: controller,
        actions: actions,
        appVersion: appVersion,
      );
    }
    if (mode == SidebarMode.bar) {
      return SidebarBar(controller: controller, actions: actions);
    }
    return ListenableBuilder(
      listenable: Listenable.merge([
        controller,
        controller.chat,
        controller.sessions,
        controller.orchestrator,
      ]),
      builder: (context, _) => _expanded(context, t),
    );
  }
}

const double _sidebarEntryHeight = 36;

class _SidebarEntry extends StatefulWidget {
  const _SidebarEntry({
    this.icon,
    required this.label,
    this.trailing,
    this.tooltip,
    this.leading,
    this.height = _sidebarEntryHeight,
    this.padding = const EdgeInsets.symmetric(horizontal: 10),
  });

  final IconData? icon;
  final Widget? leading;
  final String label;
  final String? trailing;
  final String? tooltip;
  final double height;
  final EdgeInsets padding;

  @override
  State<_SidebarEntry> createState() => _SidebarEntryState();
}

class _SidebarEntryState extends State<_SidebarEntry> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final content = AnimatedContainer(
      duration: reduceMotion ? Duration.zero : t.durationFast,
      curve: t.easeStandard,
      constraints: BoxConstraints(minHeight: widget.height),
      padding: widget.padding,
      decoration: BoxDecoration(
        color: _hovered ? t.overlayHover : t.sidebar.withValues(alpha: 0),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          if (widget.leading != null) widget.leading!,
          if (widget.icon != null)
            Icon(widget.icon, size: 18, color: t.sidebarTextMuted),
          if (widget.leading != null || widget.icon != null)
            SizedBox(width: t.space2 + 2),
          Expanded(
            child: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.sidebarText,
                fontSize: t.textBody,
                fontWeight: t.weightMedium,
                height: t.lineHeightMd / t.textBody,
              ),
            ),
          ),
          if (widget.trailing != null) ...[
            SizedBox(width: t.space2),
            Flexible(
              child: Text(
                widget.trailing!,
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
        ],
      ),
    );
    final body = MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: content,
    );
    final tooltip = widget.tooltip;
    if (tooltip == null) return body;
    return Tooltip(message: tooltip, child: body);
  }
}

class _SessionSearchField extends StatefulWidget {
  const _SessionSearchField({required this.sessions});

  final SessionController sessions;

  @override
  State<_SessionSearchField> createState() => _SessionSearchFieldState();
}

class _SessionSearchFieldState extends State<_SessionSearchField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.sessions.query,
  );

  @override
  void initState() {
    super.initState();
    widget.sessions.addListener(_syncFromController);
  }

  @override
  void didUpdateWidget(covariant _SessionSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.sessions, widget.sessions)) {
      oldWidget.sessions.removeListener(_syncFromController);
      widget.sessions.addListener(_syncFromController);
      _controller.text = widget.sessions.query;
    }
  }

  @override
  void dispose() {
    widget.sessions.removeListener(_syncFromController);
    _controller.dispose();
    super.dispose();
  }

  void _syncFromController() {
    if (!mounted) return;
    if (_controller.text != widget.sessions.query) {
      _controller.value = TextEditingValue(
        text: widget.sessions.query,
        selection: TextSelection.collapsed(
          offset: widget.sessions.query.length,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final radius = BorderRadius.circular(10);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 36),
      child: TextField(
        key: const Key('sidebar-session-search'),
        controller: _controller,
        onChanged: widget.sessions.setQuery,
        style: TextStyle(
          color: t.sidebarText,
          fontSize: t.textBody,
          height: t.lineHeightMd / t.textBody,
        ),
        decoration: InputDecoration(
          hintText: tr('gui.shell.sessionSearch'),
          hintStyle: TextStyle(
            color: t.sidebarTextMuted,
            fontSize: t.textBody,
            height: t.lineHeightMd / t.textBody,
          ),
          prefixIconConstraints: BoxConstraints(minWidth: 34, minHeight: 24),
          prefixIcon: Padding(
            padding: const EdgeInsets.only(left: 10, right: 6),
            child: Icon(Icons.search, size: 16, color: t.sidebarTextMuted),
          ),
          isDense: true,
          filled: true,
          fillColor: t.surface,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 8,
          ),
          border: OutlineInputBorder(
            borderRadius: radius,
            borderSide: BorderSide(color: t.borderSubtle),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: BorderSide(color: t.borderSubtle),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: BorderSide(color: t.focusRing, width: 1.5),
          ),
        ),
      ),
    );
  }
}
