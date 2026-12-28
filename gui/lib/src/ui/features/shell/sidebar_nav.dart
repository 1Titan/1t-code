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

part 'sidebar_nav_parts.dart';
part 'sidebar_nav_controls.dart';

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

  @override
  Widget build(BuildContext context) {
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
      builder: (context, _) => _SidebarExpanded(
        controller: controller,
        actions: actions,
        appVersion: appVersion,
      ),
    );
  }
}
