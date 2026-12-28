import 'package:material_ui/material_ui.dart';

import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';

/// 顶部栏运行态。
enum RunState { idle, thinking, tool, running }

/// 顶部栏中的子代理状态标签数据。
final class AgentChip {
  /// 创建子代理标签。
  const AgentChip({
    required this.id,
    required this.number,
    required this.status,
    this.selected = false,
    this.name = '',
  });

  /// 子代理 id。
  final String id;

  /// 显示编号（从 1 开始）。
  final int number;

  /// 子代理状态。
  final AgentStatus status;

  /// 是否为当前选中项。
  final bool selected;

  /// 子代理名称（用于提示）。
  final String name;
}

const double _topBarHeight = 56;
const double _pillHeight = 30;
const double _pillRadius = 10;
const double _iconButtonSize = 36;
const double _agentChipHeight = 26;
const double _agentChipRadius = 9999;

/// 顶部栏：会话标题与副标题、运行停止、模型/权限/思考药丸、子代理标签与检查器开关。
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

  String _modeLabel() => tr('mode.${permissionMode.label}.name');

  String _modeShortLabel() {
    final full = _modeLabel();
    final index = full.indexOf('·');
    final short = index < 0 ? full : full.substring(0, index);
    return short.trim().isEmpty ? full : short.trim();
  }

  String? _runKey() => switch (runState) {
    RunState.idle => null,
    RunState.thinking => 'gui.chat.thinking.active',
    RunState.tool => 'gui.chat.tool.status.running',
    RunState.running => 'gui.chat.streaming',
  };

  Widget _titleBlock(AppTokens t) {
    final runKey = _runKey();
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
        Row(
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
        ),
      ],
    );
  }

  Widget _iconButton(
    AppTokens t, {
    required Key key,
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    bool highlight = false,
  }) {
    return Tooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: FocusableAction(
        key: key,
        semanticLabel: tooltip,
        onTap: onPressed,
        child: ExcludeSemantics(
          child: _IconHover(
            size: _iconButtonSize,
            highlight: highlight,
            child: Icon(
              icon,
              size: 18,
              color: highlight ? t.primary : t.textMuted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _stopButton(BuildContext context, AppTokens t) {
    if (!_running) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(right: t.space1),
      child: AppButton(
        key: const Key('stop-btn'),
        label: tr('gui.shell.stop'),
        icon: Icons.stop,
        size: AppButtonSize.small,
        variant: AppButtonVariant.danger,
        onPressed: onStop,
      ),
    );
  }

  Widget _pill(
    AppTokens t, {
    required Key key,
    required IconData icon,
    required String label,
    required String semanticLabel,
    required String tooltip,
    required VoidCallback onTap,
    Color? background,
    Color? foreground,
    Color? border,
    double maxLabelWidth = 220,
  }) {
    final bg = background ?? t.surfaceRaised;
    final fg = foreground ?? t.text;
    final borderColor = border ?? t.borderSubtle;
    return Tooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: FocusableAction(
        key: key,
        semanticLabel: semanticLabel,
        onTap: onTap,
        child: ExcludeSemantics(
          child: _PillSurface(
            background: bg,
            foreground: fg,
            border: borderColor,
            icon: icon,
            label: label,
            maxLabelWidth: maxLabelWidth,
          ),
        ),
      ),
    );
  }

  Widget _modelPill(AppTokens t) {
    return _pill(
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

  Widget _modePill(AppTokens t) {
    final mode = permissionMode;
    final danger = mode == PermissionModeOption.bypassPermissions;
    final plan = mode == PermissionModeOption.plan;
    final auto = mode == PermissionModeOption.auto;
    return _pill(
      t,
      key: const Key('badge-mode'),
      icon: danger ? Icons.warning_amber_rounded : Icons.shield_outlined,
      label: _modeShortLabel(),
      semanticLabel: _modeLabel(),
      tooltip: _modeLabel(),
      onTap: onSelectMode,
      background: danger
          ? t.dangerSubtle
          : plan
          ? t.infoSubtle
          : auto
          ? t.successSubtle
          : null,
      foreground: danger
          ? t.dangerText
          : plan
          ? t.infoText
          : auto
          ? t.successText
          : null,
      border: danger
          ? t.danger.withValues(alpha: 0.35)
          : plan
          ? t.info.withValues(alpha: 0.35)
          : auto
          ? t.success.withValues(alpha: 0.35)
          : null,
      maxLabelWidth: 140,
    );
  }

  Widget _thinkingPill(AppTokens t) {
    return _pill(
      t,
      key: const Key('badge-thinking'),
      icon: Icons.psychology_outlined,
      label: tr('gui.thinking.${thinkingLevel.name}'),
      semanticLabel: tr('gui.thinking.${thinkingLevel.name}'),
      tooltip: tr('gui.thinking.label'),
      onTap: onSelectThinking,
      maxLabelWidth: 100,
    );
  }

  Widget _agentChip(AppTokens t, AgentChip chip) {
    final (IconData icon, Color color) = switch (chip.status) {
      AgentStatus.queued => (Icons.schedule, t.textMuted),
      AgentStatus.working => (Icons.autorenew, t.infoText),
      AgentStatus.waitingPermission => (Icons.lock_clock, t.warningText),
      AgentStatus.done => (Icons.check_circle_outline, t.successText),
      AgentStatus.error => (Icons.error_outline, t.dangerText),
      AgentStatus.cancelled => (Icons.cancel_outlined, t.textMuted),
    };
    final selected = chip.selected || chip.id == selectedAgentId;
    final label = '#${chip.number}';
    return Tooltip(
      message: chip.name.isEmpty ? label : chip.name,
      excludeFromSemantics: true,
      child: FocusableAction(
        key: Key('agent-chip-${chip.id}'),
        semanticLabel: chip.name.isEmpty ? label : '${chip.name} $label',
        onTap: onSelectAgent == null ? null : () => onSelectAgent!(chip.id),
        child: ExcludeSemantics(
          child: Container(
            height: _agentChipHeight,
            padding: EdgeInsets.symmetric(horizontal: t.space2),
            decoration: BoxDecoration(
              color: selected ? t.primarySubtle : t.surfaceRaised,
              borderRadius: BorderRadius.circular(_agentChipRadius),
              border: Border.all(color: selected ? t.primary : t.borderSubtle),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 12, color: selected ? t.primary : color),
                SizedBox(width: t.space1),
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? t.primary : t.text,
                    fontSize: t.textMeta,
                    fontWeight: t.weightMedium,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _agentChips(AppTokens t) {
    return Tooltip(
      message: tr('gui.orch.cycle_hint'),
      excludeFromSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < agents.length; i++) ...[
            if (i > 0) SizedBox(width: t.space1),
            _agentChip(t, agents[i]),
          ],
        ],
      ),
    );
  }

  Widget _pillsRow(AppTokens t, {required bool includeSidebarToggle}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (includeSidebarToggle)
          _iconButton(
            t,
            key: const Key('sidebar-toggle'),
            icon: Icons.menu,
            tooltip: tr('gui.shell.sidebar.toggle'),
            onPressed: onToggleSidebar,
          ),
        _modelPill(t),
        SizedBox(width: t.space1 + 2),
        _modePill(t),
        SizedBox(width: t.space1 + 2),
        _thinkingPill(t),
        if (agents.isNotEmpty) ...[
          SizedBox(width: t.space1 + 2),
          _agentChips(t),
        ],
        SizedBox(width: t.space1 + 2),
        _iconButton(
          t,
          key: const Key('inspector-toggle'),
          icon: Icons.tune,
          tooltip: tr('gui.shell.inspector.toggle'),
          onPressed: onToggleInspector,
          highlight: inspectorCollapsed,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      decoration: BoxDecoration(
        color: t.canvas,
        border: Border(bottom: BorderSide(color: t.borderSubtle)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(1);
          final wide = constraints.maxWidth >= 720 * scale;
          if (wide) {
            return Container(
              constraints: const BoxConstraints(minHeight: _topBarHeight - 1),
              padding: EdgeInsets.symmetric(horizontal: t.space6),
              child: Row(
                children: [
                  if (showSidebarToggle)
                    _iconButton(
                      t,
                      key: const Key('sidebar-toggle'),
                      icon: Icons.menu,
                      tooltip: tr('gui.shell.sidebar.toggle'),
                      onPressed: onToggleSidebar,
                    ),
                  Expanded(child: _titleBlock(t)),
                  SizedBox(width: t.space2),
                  _stopButton(context, t),
                  _modelPill(t),
                  SizedBox(width: t.space1 + 2),
                  _modePill(t),
                  SizedBox(width: t.space1 + 2),
                  _thinkingPill(t),
                  if (agents.isNotEmpty) ...[
                    SizedBox(width: t.space1 + 2),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: 160),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: _agentChips(t),
                      ),
                    ),
                  ],
                  SizedBox(width: t.space1 + 2),
                  _iconButton(
                    t,
                    key: const Key('inspector-toggle'),
                    icon: Icons.tune,
                    tooltip: tr('gui.shell.inspector.toggle'),
                    onPressed: onToggleInspector,
                    highlight: inspectorCollapsed,
                  ),
                ],
              ),
            );
          }
          return Padding(
            padding: EdgeInsets.fromLTRB(
              t.space4,
              t.space2,
              t.space4,
              t.space2,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (showSidebarToggle)
                      _iconButton(
                        t,
                        key: const Key('sidebar-toggle'),
                        icon: Icons.menu,
                        tooltip: tr('gui.shell.sidebar.toggle'),
                        onPressed: onToggleSidebar,
                      ),
                    Expanded(child: _titleBlock(t)),
                    _stopButton(context, t),
                  ],
                ),
                SizedBox(height: t.space1),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  reverse: true,
                  child: _pillsRow(t, includeSidebarToggle: false),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PillSurface extends StatefulWidget {
  const _PillSurface({
    required this.background,
    required this.foreground,
    required this.border,
    required this.icon,
    required this.label,
    required this.maxLabelWidth,
  });

  final Color background;
  final Color foreground;
  final Color border;
  final IconData icon;
  final String label;
  final double maxLabelWidth;

  @override
  State<_PillSurface> createState() => _PillSurfaceState();
}

class _PillSurfaceState extends State<_PillSurface> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : t.durationFast,
        curve: t.easeStandard,
        height: _pillHeight,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: _hovered
              ? Color.alphaBlend(t.overlayHover, widget.background)
              : widget.background,
          borderRadius: BorderRadius.circular(_pillRadius),
          border: Border.all(color: widget.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(widget.icon, size: 16, color: widget.foreground),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: widget.maxLabelWidth),
              child: Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: widget.foreground,
                  fontSize: t.textMeta,
                  fontWeight: t.weightMedium,
                  height: 1.2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IconHover extends StatefulWidget {
  const _IconHover({
    required this.child,
    required this.size,
    this.highlight = false,
  });

  final Widget child;
  final double size;
  final bool highlight;

  @override
  State<_IconHover> createState() => _IconHoverState();
}

class _IconHoverState extends State<_IconHover> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final background = widget.highlight
        ? (_hovered
              ? Color.alphaBlend(t.overlayHover, t.primarySubtle)
              : t.primarySubtle)
        : (_hovered ? t.overlayHover : t.canvas.withValues(alpha: 0));
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : t.durationFast,
        curve: t.easeStandard,
        width: widget.size,
        height: widget.size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: background, shape: BoxShape.circle),
        child: widget.child,
      ),
    );
  }
}
