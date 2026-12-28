import 'package:material_ui/material_ui.dart';

import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';
import '_agent_card.dart';
import '_orch_common.dart';
import '_selectable_card.dart';

const _waitingDiameter = 56.0;
const _bannerRadius = 10.0;

/// 主会话卡片：愿望摘要、权限模式与子代理数量，可点击回到主会话。
class MainSessionCard extends StatelessWidget {
  /// 创建主会话卡片。
  const MainSessionCard({
    super.key,
    required this.view,
    required this.selected,
    required this.onTap,
  });

  /// Orchestrator 视图。
  final OrchestratorView view;

  /// 是否选中主会话。
  final bool selected;

  /// 点击回调。
  final VoidCallback onTap;

  Widget _wish(AppTokens t) {
    final wish = view.wish.trim();
    if (wish.isEmpty) {
      return Text(
        tr('gui.orch.wish.placeholder'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: t.textMuted,
          fontSize: t.textMeta,
          fontStyle: FontStyle.italic,
          height: t.leadingCompact,
        ),
      );
    }
    return Tooltip(
      message: wish,
      child: Text(
        wish,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: t.text,
          fontSize: t.textMeta,
          height: t.leadingCompact,
        ),
      ),
    );
  }

  Widget _permission(AppTokens t) {
    return Wrap(
      spacing: t.space2,
      runSpacing: t.space1,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        StatusBadge(
          label: view.permissionMode.label,
          tone: BadgeTone.neutral,
          icon: Icons.shield_outlined,
          dense: true,
        ),
        Text(
          tr(
            'gui.orch.main.agent_count',
            vars: {'count': '${view.agents.length}'},
          ),
          style: TextStyle(
            color: t.textMuted,
            fontSize: t.textMeta,
            height: t.leadingCompact,
          ),
        ),
      ],
    );
  }

  Widget _titleRow(AppTokens t, String title) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.text,
              fontSize: t.textBody,
              fontWeight: t.weightSemibold,
              height: t.leadingNormal,
            ),
          ),
        ),
        if (selected) ...[
          SizedBox(width: t.space2),
          StatusBadge(
            label: tr('gui.shared.current'),
            tone: BadgeTone.info,
            icon: Icons.check,
            dense: true,
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final title = tr('gui.orch.main.title');
    return OrchSelectableCard(
      selected: selected,
      semanticLabel: title,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _titleRow(t, title),
          SizedBox(height: t.space2),
          OrchLabeledRow(
            label: tr('gui.orch.main.wish_label'),
            child: _wish(t),
          ),
          SizedBox(height: t.space1),
          OrchLabeledRow(
            label: tr('gui.orch.main.permission_label'),
            child: _permission(t),
          ),
        ],
      ),
    );
  }
}

/// Orchestrator 已激活态的内容：部分失败汇总条 + 主会话卡片 + 子代理卡片列表。
class OrchContent extends StatelessWidget {
  /// 创建已激活内容。
  const OrchContent({
    super.key,
    required this.view,
    required this.onSelectAgent,
  });

  /// Orchestrator 视图。
  final OrchestratorView view;

  /// 选中子代理的回调；null 表示主会话。
  final ValueChanged<String?> onSelectAgent;

  int _count(AgentStatus status) =>
      view.agents.where((card) => card.status == status).length;

  bool get _hasPartialFailure =>
      _count(AgentStatus.error) > 0 || _count(AgentStatus.cancelled) > 0;

  Widget _batchBanner(AppTokens t) {
    final failed = _count(AgentStatus.error);
    final cancelled = _count(AgentStatus.cancelled);
    final summary =
        view.batchSummary ??
        tr(
          'gui.orch.batch.summary',
          vars: {
            'done': '${_count(AgentStatus.done)}',
            'failed': '$failed',
            'cancelled': '$cancelled',
          },
        );
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: t.warningSubtle,
          borderRadius: BorderRadius.circular(_bannerRadius),
          border: Border.all(color: t.warning.withValues(alpha: 0.3)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.warning_amber_rounded, size: 14, color: t.warningText),
            SizedBox(width: t.space2),
            Expanded(
              child: Text(
                summary,
                style: TextStyle(
                  color: t.warningText,
                  fontSize: t.textMeta,
                  height: t.leadingCompact,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _waitingDispatch(AppTokens t, bool reduceMotion) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: t.space3),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: _waitingDiameter,
              height: _waitingDiameter,
              decoration: BoxDecoration(
                color: t.primarySubtle,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: SizedBox(
                width: 20,
                height: 20,
                child: OrchBusyGlyph(
                  color: t.primary,
                  reduceMotion: reduceMotion,
                  icon: Icons.hub_outlined,
                ),
              ),
            ),
            SizedBox(height: t.space3),
            Text(
              tr('gui.orch.waiting_dispatch'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: t.textMuted,
                fontSize: t.textMeta,
                height: t.leadingNormal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_hasPartialFailure) ...[
          _batchBanner(t),
          SizedBox(height: t.space2),
        ],
        MainSessionCard(
          key: const ValueKey('orch-main-card'),
          view: view,
          selected: view.selectedAgentId == null,
          onTap: () => onSelectAgent(null),
        ),
        SizedBox(height: t.space2),
        if (view.agents.isEmpty)
          _waitingDispatch(t, reduceMotion)
        else
          for (var i = 0; i < view.agents.length; i++) ...[
            if (i > 0) SizedBox(height: t.space2),
            AgentCardTile(
              key: ValueKey('orch-agent-${view.agents[i].agentId}'),
              card: view.agents[i],
              selected:
                  view.agents[i].isSelected ||
                  view.selectedAgentId == view.agents[i].agentId,
              onTap: () => onSelectAgent(view.agents[i].agentId),
            ),
          ],
      ],
    );
  }
}
