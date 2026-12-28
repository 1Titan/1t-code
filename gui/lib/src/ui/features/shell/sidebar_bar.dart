import 'package:material_ui/material_ui.dart';

import '../../../application/application.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';
import 'sidebar_common.dart';

typedef _BarItemSpec = ({
  Key key,
  IconData icon,
  String label,
  VoidCallback onTap,
  bool selected,
});

/// 紧凑宽度底部导航：对话 / 会话 / 检查器 / 设置 / 主题 + 连接状态。
class SidebarBar extends StatelessWidget {
  /// 创建底部导航。
  const SidebarBar({
    super.key,
    required this.controller,
    required this.actions,
  });

  /// 应用控制器。
  final AppController controller;

  /// 导航动作集合。
  final SidebarActions actions;

  Widget _item(BuildContext context, _BarItemSpec spec) {
    final t = context.tokens;
    return Expanded(
      child: FocusableAction(
        key: spec.key,
        semanticLabel: spec.label,
        onTap: spec.onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: t.space12),
          padding: EdgeInsets.symmetric(
            horizontal: t.space1,
            vertical: t.space2,
          ),
          color: spec.selected
              ? t.sidebarActive
              : t.sidebar.withValues(alpha: 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                spec.icon,
                size: t.iconMd,
                color: spec.selected ? t.primary : t.sidebarText,
              ),
              SizedBox(height: t.space1),
              Text(
                spec.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: spec.selected ? t.sidebarText : t.sidebarTextMuted,
                  fontSize: t.textXs,
                  fontWeight: spec.selected ? t.weightSemibold : t.weightMedium,
                  height: t.leadingNormal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      key: const Key('compact-bottom-nav'),
      decoration: BoxDecoration(
        color: t.sidebar,
        border: Border(top: BorderSide(color: t.borderHairline)),
      ),
      child: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([
            controller,
            controller.chat,
            controller.sessions,
            controller.orchestrator,
          ]),
          builder: (context, _) {
            final connection = sidebarConnection(controller.chat);
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                ..._primaryItems(context),
                _connectionItem(t, connection),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _primaryItems(BuildContext context) {
    final List<_BarItemSpec> specs = [
      (
        key: const Key('bar-chat'),
        icon: Icons.chat_bubble_outline,
        label: tr('gui.chat.transcriptLabel'),
        onTap: () => actions.onShowChat?.call(),
        selected: true,
      ),
      (
        key: const Key('bar-sessions'),
        icon: Icons.forum_outlined,
        label: tr('gui.shell.sessions'),
        onTap: actions.onOpenSessions,
        selected: false,
      ),
      (
        key: const Key('bar-inspector'),
        icon: Icons.tune,
        label: tr('gui.shell.inspector.toggle'),
        onTap: actions.onOpenTodos,
        selected: false,
      ),
      (
        key: const Key('bar-settings'),
        icon: Icons.settings_outlined,
        label: tr('gui.shell.settings'),
        onTap: actions.onOpenSettings,
        selected: false,
      ),
      (
        key: const Key('bar-theme'),
        icon: sidebarThemeIcon(controller.themeMode),
        label: tr(sidebarThemeKey(controller.themeMode)),
        onTap: () => cycleSidebarTheme(controller),
        selected: false,
      ),
    ];
    return [for (final spec in specs) _item(context, spec)];
  }

  Widget _connectionItem(
    AppTokens t,
    (String, BadgeTone, IconData) connection,
  ) {
    return Tooltip(
      message: sidebarConnectionLabel(controller.chat, connection),
      child: FocusableAction(
        key: const Key('connection-status'),
        semanticLabel: sidebarConnectionLabel(controller.chat, connection),
        onTap: actions.onOpenDiagnostics,
        child: SizedBox(
          width: t.space12,
          child: Icon(connection.$3, size: t.iconSm, color: t.textMuted),
        ),
      ),
    );
  }
}
