import 'package:material_ui/material_ui.dart';

import '../../../application/application.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';
import 'sidebar_common.dart';

typedef _RailItemSpec = ({
  Key key,
  IconData icon,
  String label,
  VoidCallback onTap,
  String? badge,
});

/// 中屏图标轨导航（72px：图标 + tooltip，快捷键说明见 shell 文档）。
class SidebarRail extends StatelessWidget {
  /// 创建图标轨导航。
  const SidebarRail({
    super.key,
    required this.controller,
    required this.actions,
    this.appVersion = '0.3.0',
  });

  /// 应用控制器。
  final AppController controller;

  /// 导航动作集合。
  final SidebarActions actions;

  /// 品牌提示中展示的版本号。
  final String appVersion;

  Widget _item(BuildContext context, _RailItemSpec spec) {
    final t = context.tokens;
    return Padding(
      padding: EdgeInsets.only(bottom: t.space1),
      child: Tooltip(
        message: spec.label,
        child: FocusableAction(
          key: spec.key,
          semanticLabel: spec.label,
          onTap: spec.onTap,
          child: SizedBox(
            width: t.space12,
            height: t.space12,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(spec.icon, size: t.iconMd, color: t.sidebarText),
                if (spec.badge != null)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Text(
                      spec.badge!,
                      style: TextStyle(
                        color: t.sidebarTextMuted,
                        fontSize: t.textXs,
                        fontWeight: t.weightSemibold,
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

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      key: const Key('sidebar-rail'),
      decoration: BoxDecoration(
        color: t.sidebar,
        border: Border(right: BorderSide(color: t.borderHairline)),
      ),
      child: SafeArea(
        right: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([
            controller,
            controller.chat,
            controller.sessions,
            controller.orchestrator,
          ]),
          builder: (context, _) => _content(context, t),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, AppTokens t) {
    final connection = sidebarConnection(controller.chat);
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(vertical: t.space3),
      child: Column(
        children: [
          _brand(t),
          SizedBox(height: t.space3),
          ..._primaryItems(context),
          SizedBox(height: t.space8),
          ..._secondaryItems(context, connection),
        ],
      ),
    );
  }

  Widget _brand(AppTokens t) {
    return Tooltip(
      message: '${tr('gui.shell.brand')} v$appVersion',
      child: ExcludeSemantics(
        child: Icon(
          Icons.terminal,
          key: const Key('sidebar-brand'),
          size: t.iconMd + 4,
          color: t.primary,
        ),
      ),
    );
  }

  List<Widget> _primaryItems(BuildContext context) {
    final List<_RailItemSpec> specs = [
      (
        key: const Key('new-session-btn'),
        icon: Icons.add,
        label: tr('gui.shell.newSession'),
        onTap: actions.onNewSession,
        badge: null,
      ),
      (
        key: const Key('all-sessions-btn'),
        icon: Icons.forum_outlined,
        label: tr('gui.shell.sessions'),
        onTap: actions.onOpenSessions,
        badge: null,
      ),
      (
        key: const Key('nav-todos'),
        icon: Icons.checklist_outlined,
        label: tr('gui.shell.todos'),
        onTap: actions.onOpenTodos,
        badge: sidebarTodosSummary(controller.chat),
      ),
      (
        key: const Key('nav-stats'),
        icon: Icons.bar_chart_outlined,
        label: tr('gui.shell.stats'),
        onTap: actions.onOpenStats,
        badge: null,
      ),
    ];
    return [for (final spec in specs) _item(context, spec)];
  }

  List<Widget> _secondaryItems(
    BuildContext context,
    (String, BadgeTone, IconData) connection,
  ) {
    final List<_RailItemSpec> specs = [
      (
        key: const Key('nav-settings'),
        icon: Icons.settings_outlined,
        label: tr('gui.shell.settings'),
        onTap: actions.onOpenSettings,
        badge: null,
      ),
      (
        key: const Key('theme-toggle'),
        icon: sidebarThemeIcon(controller.themeMode),
        label: tr(sidebarThemeKey(controller.themeMode)),
        onTap: () => cycleSidebarTheme(controller),
        badge: null,
      ),
      (
        key: const Key('connection-status'),
        icon: connection.$3,
        label: sidebarConnectionLabel(controller.chat, connection),
        onTap: actions.onOpenDiagnostics,
        badge: null,
      ),
    ];
    return [for (final spec in specs) _item(context, spec)];
  }
}
