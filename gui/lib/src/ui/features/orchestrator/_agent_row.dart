import 'package:material_ui/material_ui.dart';

import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../theme/theme.dart';
import '_orch_common.dart';
import '_orch_row.dart';
import '_status_indicator.dart';

const _maxVisibleFiles = 3;
const _chipMaxWidth = 200.0;

/// 子代理行：左侧状态图标 + 编号/名称、状态徽标与耗时；第二行角色、当前活动
/// 与负责文件微文本 chips；错误单独以 danger 文本行呈现。
class AgentRowTile extends StatelessWidget {
  /// 创建子代理行。
  const AgentRowTile({
    super.key,
    required this.card,
    required this.selected,
    required this.onTap,
  });

  /// 行视图数据。
  final AgentCardView card;

  /// 是否为当前选中行。
  final bool selected;

  /// 选中回调。
  final VoidCallback onTap;

  int? get _durationMs =>
      card.status == AgentStatus.queued ? null : card.durationMs;

  String _activityText() {
    final activity = card.activity;
    final kicker = orchLocalize(activity.kicker).trim();
    final detail = activity.detail.trim();
    if (kicker.isNotEmpty && detail.isNotEmpty) return '$kicker $detail';
    if (kicker.isNotEmpty) return kicker;
    if (detail.isNotEmpty) return detail;
    switch (card.status) {
      case AgentStatus.queued:
      case AgentStatus.waitingPermission:
      case AgentStatus.done:
      case AgentStatus.error:
      case AgentStatus.cancelled:
        return '';
      case AgentStatus.working:
        return tr('gui.orch.activity.running');
    }
  }

  String _errorText() {
    final message = card.errorMessage ?? card.activity.detail.trim();
    return '${tr('gui.orch.status.error_prefix')}$message';
  }

  Widget _titleRow(AppTokens t, bool reduceMotion, double contentWidth) {
    final duration = _durationMs;
    return Wrap(
      spacing: t.space2,
      runSpacing: t.space1,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: contentWidth),
          child: Text(
            '#${card.index} ${card.name}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: orchTextStyle(
              t,
              fontSize: t.textBody,
              fontWeight: t.weightSemibold,
              height: t.leadingSnug,
            ),
          ),
        ),
        AgentStatusBadge(status: card.status, reduceMotion: reduceMotion),
        if (duration != null)
          Text(
            formatDuration(duration),
            style: orchMonoStyle(t, fontSize: t.textMeta, color: t.textMuted),
          ),
      ],
    );
  }

  Widget _activity(AppTokens t, double contentWidth, bool reduceMotion) {
    final text = _activityText();
    final working = card.status == AgentStatus.working;
    final showSpinner = working && !reduceMotion;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: contentWidth),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showSpinner)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: SizedBox(
                width: 12,
                height: 12,
                child: OrchBusyGlyph(color: t.primary, reduceMotion: false),
              ),
            ),
          if (showSpinner) SizedBox(width: t.space1),
          Flexible(
            child: Tooltip(
              message: text,
              child: Text(
                text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: orchTextStyle(
                  t,
                  fontSize: t.textMeta,
                  color: t.textMuted,
                  height: t.leadingCompact,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(AppTokens t, String text) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _chipMaxWidth),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: t.codeInlineBg,
          borderRadius: BorderRadius.circular(t.radiusSm),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: t.space1, vertical: 1),
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: orchMonoStyle(
              t,
              fontSize: t.textMicro,
              height: t.leadingMicro,
              color: t.textMuted,
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _fileChips(AppTokens t) {
    final visible = card.files.take(_maxVisibleFiles).toList();
    final hidden = card.files.skip(_maxVisibleFiles).toList();
    return [
      for (final file in visible) _chip(t, file),
      if (hidden.isNotEmpty)
        Tooltip(
          message: hidden.join('\n'),
          child: _chip(
            t,
            tr('gui.orch.card.more_files', vars: {'count': '${hidden.length}'}),
          ),
        ),
    ];
  }

  Widget _secondLine(AppTokens t, double contentWidth, bool reduceMotion) {
    final activity = _activityText();
    final showActivity =
        card.status != AgentStatus.error &&
        activity.isNotEmpty &&
        activity != orchStatusLabel(card.status);
    return Wrap(
      spacing: t.space2,
      runSpacing: t.space1,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          card.role,
          style: orchTextStyle(
            t,
            fontSize: t.textMeta,
            color: t.textMuted,
            height: t.leadingCompact,
          ),
        ),
        if (showActivity) _activity(t, contentWidth, reduceMotion),
        ..._fileChips(t),
      ],
    );
  }

  Widget _errorLine(AppTokens t, double contentWidth) {
    final text = _errorText();
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: contentWidth),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, size: 14, color: t.dangerText),
          SizedBox(width: t.space1),
          Expanded(
            child: Tooltip(
              message: text,
              child: Text(
                text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: orchTextStyle(
                  t,
                  fontSize: t.textMeta,
                  color: t.dangerText,
                  height: t.leadingCompact,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final summary =
        '#${card.index} ${card.name} '
        '${orchStatusSummary(card.status, _durationMs)}';
    return OrchRow(
      selected: selected,
      semanticLabel: summary,
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final contentWidth = constraints.maxWidth - t.iconSm - t.space2;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  orchStatusIcon(card.status),
                  size: t.iconSm,
                  color: orchStatusColor(t, card.status),
                ),
              ),
              SizedBox(width: t.space2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _titleRow(t, reduceMotion, contentWidth),
                    SizedBox(height: t.space1),
                    _secondLine(t, contentWidth, reduceMotion),
                    if (card.status == AgentStatus.error) ...[
                      SizedBox(height: t.space1),
                      _errorLine(t, contentWidth),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
