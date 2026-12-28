import 'package:material_ui/material_ui.dart';

import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../theme/theme.dart';
import '_orch_common.dart';
import '_selectable_card.dart';
import '_status_indicator.dart';

const _maxVisibleFiles = 3;
const _chipMaxWidth = 200.0;

/// 单张子代理卡片：编号/名称、状态药丸与耗时、角色、活动、负责文件与错误信息。
class AgentCardTile extends StatelessWidget {
  /// 创建子代理卡片。
  const AgentCardTile({
    super.key,
    required this.card,
    required this.selected,
    required this.onTap,
  });

  /// 卡片视图数据。
  final AgentCardView card;

  /// 是否为当前选中卡片。
  final bool selected;

  /// 选中回调。
  final VoidCallback onTap;

  int? get _durationMs =>
      card.status == AgentStatus.queued ? null : card.durationMs;

  Widget _header(AppTokens t, bool reduceMotion) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Padding(
            padding: EdgeInsets.only(top: t.space1),
            child: Text(
              '#${card.index} ${card.name}',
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
        ),
        SizedBox(width: t.space2),
        Flexible(
          flex: 3,
          child: AgentStatusIndicator(
            status: card.status,
            durationMs: _durationMs,
            reduceMotion: reduceMotion,
          ),
        ),
      ],
    );
  }

  String _activityText() {
    final activity = card.activity;
    final kicker = orchLocalize(activity.kicker).trim();
    final detail = activity.detail.trim();
    if (card.status == AgentStatus.error) {
      final message = card.errorMessage ?? detail;
      return '${tr('gui.orch.status.error_prefix')}$message';
    }
    if (kicker.isNotEmpty && detail.isNotEmpty) return '$kicker $detail';
    if (kicker.isNotEmpty) return kicker;
    if (detail.isNotEmpty) return detail;
    switch (card.status) {
      case AgentStatus.queued:
        return orchStatusLabel(AgentStatus.queued);
      case AgentStatus.working:
        return tr('gui.orch.activity.running');
      case AgentStatus.waitingPermission:
        return orchStatusLabel(AgentStatus.waitingPermission);
      case AgentStatus.done:
        return orchStatusLabel(AgentStatus.done);
      case AgentStatus.error:
        return orchStatusLabel(AgentStatus.error);
      case AgentStatus.cancelled:
        return orchStatusLabel(AgentStatus.cancelled);
    }
  }

  Widget _activity(AppTokens t, bool reduceMotion) {
    final color = orchStatusColor(t, card.status);
    final showSpinner = card.status == AgentStatus.working && !reduceMotion;
    final glyph = showSpinner
        ? OrchBusyGlyph(color: color, reduceMotion: reduceMotion)
        : Icon(orchStatusIcon(card.status), size: t.iconSm, color: color);
    final text = _activityText();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: t.space1),
          child: SizedBox(width: t.iconSm, height: t.iconSm, child: glyph),
        ),
        SizedBox(width: t.space2),
        Expanded(
          child: Tooltip(
            message: text,
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: t.textMeta,
                height: t.leadingCompact,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _chip(AppTokens t, String text) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _chipMaxWidth),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: t.overlayHover,
          borderRadius: BorderRadius.circular(t.radiusSm),
          border: Border.all(color: t.borderSubtle),
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: orchMonoStyle(t, color: t.text),
        ),
      ),
    );
  }

  Widget _files(AppTokens t) {
    final visible = card.files.take(_maxVisibleFiles).toList();
    final hidden = card.files.skip(_maxVisibleFiles).toList();
    return Wrap(
      spacing: t.space1,
      runSpacing: t.space1,
      children: [
        for (final file in visible) _chip(t, file),
        if (hidden.isNotEmpty)
          Tooltip(
            message: hidden.join('\n'),
            child: _chip(
              t,
              tr(
                'gui.orch.card.more_files',
                vars: {'count': '${hidden.length}'},
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final summary =
        '#${card.index} ${card.name} '
        '${orchStatusSummary(card.status, _durationMs)}';
    return OrchSelectableCard(
      selected: selected,
      error: card.status == AgentStatus.error,
      semanticLabel: summary,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _header(t, reduceMotion),
          SizedBox(height: t.space2),
          OrchLabeledRow(
            label: tr('gui.orch.card.role_label'),
            child: Text(
              card.role,
              style: TextStyle(
                color: t.textMuted,
                fontSize: t.textMeta,
                height: t.leadingCompact,
              ),
            ),
          ),
          SizedBox(height: t.space1),
          OrchLabeledRow(
            label: tr('gui.orch.card.activity_label'),
            child: _activity(t, reduceMotion),
          ),
          if (card.files.isNotEmpty) ...[
            SizedBox(height: t.space1),
            OrchLabeledRow(
              label: tr('gui.orch.card.files_label'),
              child: _files(t),
            ),
          ],
        ],
      ),
    );
  }
}
