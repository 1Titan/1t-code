import 'package:material_ui/material_ui.dart';

import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../theme/theme.dart';
import '_agent_row.dart';
import '_orch_common.dart';
import '_orch_row.dart';

/// 主会话行：标题「主会话」+ 权限模式 meta，第二行愿望截断；点击回到主会话。
class MainSessionCard extends StatelessWidget {
  /// 创建主会话行。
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

  String _permissionLabel() => tr('mode.${view.permissionMode.label}.name');

  Widget _permission(AppTokens t, double contentWidth) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: contentWidth),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.shield_outlined, size: 12, color: t.textMuted),
          SizedBox(width: t.space1),
          Flexible(
            child: Text(
              _permissionLabel(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: orchTextStyle(
                t,
                fontSize: t.textMeta,
                color: t.textMuted,
                height: t.leadingCompact,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _wish(AppTokens t) {
    final wish = view.wish.trim();
    if (wish.isEmpty) {
      return Text(
        tr('gui.orch.wish.placeholder'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: orchTextStyle(
          t,
          fontSize: t.textCode,
          color: t.textMuted,
          height: t.leadingCompact,
        ).copyWith(fontStyle: FontStyle.italic),
      );
    }
    return Tooltip(
      message: wish,
      child: Text(
        wish,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: orchTextStyle(t, fontSize: t.textCode, height: t.leadingCompact),
      ),
    );
  }

  Widget _rowContent(AppTokens t, double contentWidth, String title) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(
            Icons.chat_bubble_outline,
            size: t.iconSm,
            color: selected ? t.primary : t.textMuted,
          ),
        ),
        SizedBox(width: t.space2),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: t.space2,
                runSpacing: t.space1,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: orchTextStyle(
                      t,
                      fontSize: t.textBody,
                      fontWeight: t.weightSemibold,
                      height: t.leadingSnug,
                    ),
                  ),
                  _permission(t, contentWidth),
                ],
              ),
              SizedBox(height: t.space1),
              _wish(t),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final title = tr('gui.orch.main.title');
    return OrchRow(
      selected: selected,
      semanticLabel: title,
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, constraints) =>
            _rowContent(t, constraints.maxWidth - t.iconSm - t.space2, title),
      ),
    );
  }
}

/// Orchestrator 已激活态的内容：部分失败汇总行 + 主会话行 + 子代理行列表。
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
      child: Padding(
        padding: EdgeInsets.only(bottom: t.space2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.warning_amber_rounded, size: 14, color: t.warningText),
            SizedBox(width: t.space2),
            Expanded(
              child: Text(
                summary,
                style: orchTextStyle(
                  t,
                  fontSize: t.textMeta,
                  color: t.warningText,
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
    return Padding(
      padding: EdgeInsets.symmetric(vertical: t.space3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: SizedBox(
              width: 12,
              height: 12,
              child: OrchBusyGlyph(
                color: t.textMuted,
                reduceMotion: reduceMotion,
                icon: Icons.hub_outlined,
              ),
            ),
          ),
          SizedBox(width: t.space2),
          Expanded(
            child: Text(
              tr('gui.orch.waiting_dispatch'),
              style: orchTextStyle(
                t,
                fontSize: t.textMeta,
                color: t.textMuted,
                height: t.leadingCompact,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _agentRows(bool reduceMotion) {
    final rows = <Widget>[];
    for (final card in view.agents) {
      rows
        ..add(const OrchDivider())
        ..add(
          AgentRowTile(
            key: ValueKey('orch-agent-${card.agentId}'),
            card: card,
            selected: card.isSelected || view.selectedAgentId == card.agentId,
            onTap: () => onSelectAgent(card.agentId),
          ),
        );
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_hasPartialFailure) _batchBanner(t),
        MainSessionCard(
          key: const ValueKey('orch-main-card'),
          view: view,
          selected: view.selectedAgentId == null,
          onTap: () => onSelectAgent(null),
        ),
        if (view.agents.isEmpty) ...[
          const OrchDivider(),
          _waitingDispatch(t, reduceMotion),
        ] else
          ..._agentRows(reduceMotion),
      ],
    );
  }
}
