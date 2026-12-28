import 'package:material_ui/material_ui.dart';

import '../../../application/application.dart';
import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';

/// 侧栏/底部导航向应用控制器转发的动作集合。
final class SidebarActions {
  /// 创建动作集合。
  const SidebarActions({
    required this.onNewSession,
    required this.onOpenSession,
    required this.onOpenSessions,
    required this.onOpenTodos,
    required this.onOpenStats,
    required this.onOpenSettings,
    required this.onOpenDiagnostics,
    this.onShowChat,
  });

  /// 新建会话（外壳负责确认）。
  final VoidCallback onNewSession;

  /// 打开指定历史会话。
  final ValueChanged<String> onOpenSession;

  /// 打开全部会话抽屉/选择器。
  final VoidCallback onOpenSessions;

  /// 打开待办页签。
  final VoidCallback onOpenTodos;

  /// 打开用量页签。
  final VoidCallback onOpenStats;

  /// 打开设置页。
  final VoidCallback onOpenSettings;

  /// 打开诊断信息弹窗。
  final VoidCallback onOpenDiagnostics;

  /// 窄屏返回对话视图。
  final VoidCallback? onShowChat;
}

/// 主题模式对应的界面文案 key。
String sidebarThemeKey(AppThemeMode mode) => switch (mode) {
  AppThemeMode.system => 'gui.shell.theme.auto',
  AppThemeMode.light => 'gui.shell.theme.light',
  AppThemeMode.dark => 'gui.shell.theme.dark',
};

/// 主题模式对应的图标。
IconData sidebarThemeIcon(AppThemeMode mode) => switch (mode) {
  AppThemeMode.system => Icons.brightness_auto_outlined,
  AppThemeMode.light => Icons.light_mode_outlined,
  AppThemeMode.dark => Icons.dark_mode_outlined,
};

/// 循环切换顺序：跟随系统 → 浅色 → 深色 → 跟随系统。
AppThemeMode sidebarNextTheme(AppThemeMode mode) => switch (mode) {
  AppThemeMode.system => AppThemeMode.light,
  AppThemeMode.light => AppThemeMode.dark,
  AppThemeMode.dark => AppThemeMode.system,
};

/// 切换主题并持久化。
void cycleSidebarTheme(AppController controller) =>
    controller.setThemeMode(sidebarNextTheme(controller.themeMode));

/// 权限模式的本地化显示名（优先 `gui.permissionMode.*`，缺失时回退旧 `mode.*.name`）。
String permissionModeLabel(PermissionModeOption mode) {
  final key = 'gui.permissionMode.${mode.label}';
  final translated = tr(key);
  return translated == key ? tr('mode.${mode.label}.name') : translated;
}

/// 权限模式的短标签：去掉括号内的说明（如「标准（每次确认）」→「标准」）。
String permissionModeShortLabel(PermissionModeOption mode) {
  final full = permissionModeLabel(mode);
  final stripped = full.replaceFirst(RegExp(r'\s*[（(].*$'), '').trim();
  if (stripped.isNotEmpty) return stripped;
  final index = full.indexOf('·');
  final short = index < 0 ? full : full.substring(0, index);
  return short.trim().isEmpty ? full : short.trim();
}

/// 连接状态徽章的文案 key、语气与图标（图标形状区分状态，不只靠颜色）。
(String, BadgeTone, IconData) sidebarConnection(ChatController chat) {
  if (chat.partialFailures.isNotEmpty) {
    return (
      'gui.shell.connection.mcpWarning',
      BadgeTone.warning,
      Icons.cloud_off_outlined,
    );
  }
  if (chat.isAttached) {
    return (
      'gui.shell.connection.connected',
      BadgeTone.success,
      Icons.cloud_done_outlined,
    );
  }
  final status = chat.connectionStatus?.trim() ?? '';
  if (status.isNotEmpty) {
    return (
      'gui.shell.connection.error',
      BadgeTone.danger,
      Icons.cloud_off_outlined,
    );
  }
  return (
    'gui.shell.connection.connecting',
    BadgeTone.info,
    Icons.cloud_sync_outlined,
  );
}

/// 连接状态的本地化文案（含 `{count}` 等占位符）。
String sidebarConnectionLabel(
  ChatController chat,
  (String, BadgeTone, IconData) connection,
) {
  final key = connection.$1;
  if (key == 'gui.shell.connection.mcpWarning') {
    return tr(key, vars: {'count': '${chat.partialFailures.length}'});
  }
  return tr(key);
}

/// 连接状态圆点的颜色（颜色仅辅助，文案始终可见）。
Color sidebarConnectionColor(AppTokens tokens, BadgeTone tone) =>
    switch (tone) {
      BadgeTone.success => tokens.success,
      BadgeTone.info => tokens.info,
      BadgeTone.warning => tokens.warning,
      BadgeTone.danger => tokens.danger,
      BadgeTone.neutral => tokens.textMuted,
    };

/// 待办完成进度摘要（`done/total`），无待办时为 null。
String? sidebarTodosSummary(ChatController chat) {
  final todos = chat.todos;
  if (todos.isEmpty) return null;
  final done = todos.where((todo) => todo.status == 'completed').length;
  return '$done/${todos.length}';
}

/// 用量摘要（带单位的 tokens 文本），无用量时为 null。
String? sidebarStatsSummary(ChatController chat) {
  final total = chat.usage.total;
  if (total <= 0) return null;
  return tr('gui.shell.stats.tokens', vars: {'tokens': formatTokens(total)});
}

/// 用量入口 tooltip（tokens + 费用），无用量时为 null。
String? sidebarStatsTooltip(ChatController chat) {
  final total = chat.usage.total;
  if (total <= 0) return null;
  return tr(
    'gui.shell.stats.tooltip',
    vars: {'tokens': formatTokens(total), 'cost': formatCost(chat.cost)},
  );
}

/// 路径的短展示形式（最后两级目录）。
String sidebarShortPath(String path) {
  final parts = path
      .split(RegExp(r'[\\/]'))
      .where((segment) => segment.isNotEmpty)
      .toList(growable: false);
  if (parts.isEmpty) return path;
  if (parts.length == 1) return parts.first;
  return '${parts[parts.length - 2]}/${parts.last}';
}
