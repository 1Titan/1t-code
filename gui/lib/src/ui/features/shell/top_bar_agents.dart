part of 'top_bar.dart';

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

extension _TopBarAgents on TopBar {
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
        selected: selected,
        borderRadius: BorderRadius.circular(t.radiusSm),
        onTap: onSelectAgent == null ? null : () => onSelectAgent!(chip.id),
        child: Container(
          height: _agentChipHeight,
          padding: EdgeInsets.symmetric(horizontal: t.space2),
          decoration: BoxDecoration(
            color: selected ? t.rowSelected : t.transparent,
            borderRadius: BorderRadius.circular(t.radiusSm),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 12, color: selected ? t.primary : color),
              SizedBox(width: t.space1),
              Text(
                label,
                style: TextStyle(
                  color: selected ? t.text : t.textMuted,
                  fontSize: t.textMeta,
                  fontWeight: t.weightMedium,
                  fontFeatures: AppTokens.tabularFeatures,
                  height: 1.2,
                ),
              ),
            ],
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
}
