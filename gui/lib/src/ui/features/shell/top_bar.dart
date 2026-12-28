import 'package:material_ui/material_ui.dart';

import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';
import 'sidebar_common.dart';

part 'top_bar_agents.dart';

/// 顶部栏运行态。
enum RunState { idle, thinking, tool, running }

const double _topBarHeight = 52;
const double _flatHeight = 32;
const double _stopSize = 32;
const double _agentChipHeight = 26;

/// 顶部栏：会话标题与副标题、停止按钮、模型/权限/思考扁平按钮、子代理标签与检查器开关。
class TopBar extends StatelessWidget {
  /// 创建顶部栏。
  const TopBar({
    super.key,
    required this.title,
    required this.subtitle,
    required this.modelLabel,
    required this.permissionMode,
    required this.thinkingLevel,
    required this.runState,
    required this.onToggleSidebar,
    required this.onToggleInspector,
    required this.onStop,
    required this.onSelectModel,
    required this.onSelectMode,
    required this.onSelectThinking,
    this.showSidebarToggle = false,
    this.inspectorCollapsed = false,
    this.agents = const [],
    this.selectedAgentId,
    this.onSelectAgent,
  });

  /// 会话标题。
  final String title;

  /// 副标题（`短路径 · provider/模型`）。
  final String subtitle;

  /// 模型短标签。
  final String modelLabel;

  /// 当前权限模式。
  final PermissionModeOption permissionMode;

  /// 当前思考强度。
  final ThinkingOption thinkingLevel;

  /// 当前运行态。
  final RunState runState;

  /// 子代理标签列表（Orchestrator 激活时非空）。
  final List<AgentChip> agents;

  /// 当前选中的子代理 id。
  final String? selectedAgentId;

  /// 是否显示侧栏开关（仅 medium/compact）。
  final bool showSidebarToggle;

  /// 检查器是否已折叠（折叠时开关高亮）。
  final bool inspectorCollapsed;

  /// 切换侧栏回调。
  final VoidCallback onToggleSidebar;

  /// 切换检查器回调。
  final VoidCallback onToggleInspector;

  /// 停止运行回调。
  final VoidCallback onStop;

  /// 打开模型选择器。
  final VoidCallback onSelectModel;

  /// 打开权限模式菜单。
  final VoidCallback onSelectMode;

  /// 打开思考强度选择器。
  final VoidCallback onSelectThinking;

  /// 选中子代理回调。
  final ValueChanged<String?>? onSelectAgent;

  bool get _running => runState != RunState.idle;

  String _modeLabel() => permissionModeLabel(permissionMode);

  String? _runKey() => switch (runState) {
    RunState.idle => null,
    RunState.thinking => 'gui.chat.thinking.active',
    RunState.tool => 'gui.chat.tool.status.running',
    RunState.running => 'gui.chat.streaming',
  };

  Widget _subtitleRow(AppTokens t) {
    final runKey = _runKey();
    return Row(
      children: [
        Flexible(
          child: Text(
            subtitle,
            key: const Key('top-bar-subtitle'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.textMuted,
              fontSize: t.textMeta,
              height: 1.4,
            ),
          ),
        ),
        if (runKey != null)
          Text(
            ' · ${tr(runKey)}',
            key: const Key('top-bar-run-state'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.primary,
              fontSize: t.textMeta,
              fontWeight: t.weightMedium,
              height: 1.4,
            ),
          ),
      ],
    );
  }

  Widget _titleBlock(AppTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Tooltip(
          message: title,
          child: Text(
            title,
            key: const Key('top-bar-title'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.text,
              fontSize: t.textSection,
              fontWeight: t.weightSemibold,
              height: t.lineHeightLg / t.textSection,
            ),
          ),
        ),
        _subtitleRow(t),
      ],
    );
  }

  Widget _flatButton(
    AppTokens t, {
    required Key key,
    required IconData icon,
    required String label,
    required String semanticLabel,
    required String tooltip,
    required VoidCallback onTap,
    Color? foreground,
    double maxLabelWidth = 180,
  }) {
    return Tooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: FocusableAction(
        key: key,
        semanticLabel: semanticLabel,
        borderRadius: BorderRadius.circular(t.radiusSm),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _flatHeight),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: t.space2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: t.iconSm, color: foreground ?? t.textMuted),
                SizedBox(width: t.space1 + 2),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxLabelWidth),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: foreground ?? t.text,
                      fontSize: t.textSm,
                      fontWeight: t.weightMedium,
                      height: 1.3,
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

  Widget _stopButton(AppTokens t) {
    if (!_running) return const SizedBox.shrink();
    final label = tr('gui.shell.stop');
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: FocusableAction(
        key: const Key('stop-btn'),
        semanticLabel: label,
        borderRadius: BorderRadius.circular(t.radiusFull),
        onTap: onStop,
        child: Container(
          width: _stopSize,
          height: _stopSize,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: t.danger, shape: BoxShape.circle),
          child: Icon(Icons.stop_rounded, size: 16, color: t.dangerOn),
        ),
      ),
    );
  }

  Widget _modelButton(AppTokens t) {
    return _flatButton(
      t,
      key: const Key('badge-model'),
      icon: Icons.memory,
      label: modelLabel,
      semanticLabel: modelLabel,
      tooltip: modelLabel,
      onTap: onSelectModel,
      maxLabelWidth: 160,
    );
  }

  Widget _modeButton(AppTokens t) {
    final mode = permissionMode;
    final danger = mode == PermissionModeOption.bypassPermissions;
    final plan = mode == PermissionModeOption.plan;
    final auto = mode == PermissionModeOption.auto;
    final fg = danger
        ? t.dangerText
        : plan
        ? t.infoText
        : auto
        ? t.successText
        : null;
    return _flatButton(
      t,
      key: const Key('badge-mode'),
      icon: danger ? Icons.warning_amber_rounded : Icons.shield_outlined,
      label: permissionModeShortLabel(mode),
      semanticLabel: _modeLabel(),
      tooltip: _modeLabel(),
      onTap: onSelectMode,
      foreground: fg,
      maxLabelWidth: 140,
    );
  }

  Widget _thinkingButton(AppTokens t) {
    final label =
        '${tr('gui.thinking.shortLabel')}：${tr('gui.thinking.${thinkingLevel.name}')}';
    return _flatButton(
      t,
      key: const Key('badge-thinking'),
      icon: Icons.psychology_outlined,
      label: label,
      semanticLabel: label,
      tooltip: tr('gui.thinking.label'),
      onTap: onSelectThinking,
      maxLabelWidth: 110,
    );
  }

  List<Widget> _trailingControls(AppTokens t) {
    return [
      _modelButton(t),
      SizedBox(width: t.space1),
      _modeButton(t),
      SizedBox(width: t.space1),
      _thinkingButton(t),
      if (agents.isNotEmpty) ...[
        SizedBox(width: t.space1),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 160),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: _agentChips(t),
          ),
        ),
      ],
      SizedBox(width: t.space1),
    ];
  }

  Widget _inspectorToggle(AppTokens t) {
    return AppIconButton(
      key: const Key('inspector-toggle'),
      icon: Icons.tune,
      tooltip: tr('gui.shell.inspector.toggle'),
      color: inspectorCollapsed ? t.primary : t.textMuted,
      iconSize: 16,
      onPressed: onToggleInspector,
    );
  }

  Widget _sidebarToggle(AppTokens t) {
    if (!showSidebarToggle) return const SizedBox.shrink();
    return AppIconButton(
      key: const Key('sidebar-toggle'),
      icon: Icons.menu,
      tooltip: tr('gui.shell.sidebar.toggle'),
      iconSize: 18,
      onPressed: onToggleSidebar,
    );
  }

  Widget _wideLayout(AppTokens t) {
    return Container(
      constraints: const BoxConstraints(minHeight: _topBarHeight - 1),
      padding: EdgeInsets.symmetric(horizontal: t.space4),
      child: Row(
        children: [
          _sidebarToggle(t),
          Expanded(child: _titleBlock(t)),
          SizedBox(width: t.space2),
          _stopButton(t),
          ..._trailingControls(t),
          _inspectorToggle(t),
        ],
      ),
    );
  }

  Widget _narrowLayout(AppTokens t) {
    return Padding(
      padding: EdgeInsets.fromLTRB(t.space3, t.space2, t.space3, t.space2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _sidebarToggle(t),
              Expanded(child: _titleBlock(t)),
              _stopButton(t),
            ],
          ),
          SizedBox(height: t.space1),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [..._trailingControls(t), _inspectorToggle(t)],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      decoration: BoxDecoration(
        color: t.canvas,
        border: Border(bottom: BorderSide(color: t.borderHairline)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(1);
          final wide = constraints.maxWidth >= 720 * scale;
          return wide ? _wideLayout(t) : _narrowLayout(t);
        },
      ),
    );
  }
}
