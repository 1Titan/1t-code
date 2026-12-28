import 'package:material_ui/material_ui.dart';

import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';
import '_orch_common.dart';

/// 子代理状态的本地化短标签。
String orchStatusLabel(AgentStatus status) {
  switch (status) {
    case AgentStatus.queued:
      return tr('gui.orch.status.queued');
    case AgentStatus.working:
      return tr('gui.orch.status.working');
    case AgentStatus.waitingPermission:
      return tr('gui.orch.status.waiting_permission');
    case AgentStatus.done:
      return tr('gui.orch.status.done');
    case AgentStatus.error:
      return tr('gui.orch.status.error_prefix');
    case AgentStatus.cancelled:
      return tr('gui.orch.status.cancelled');
  }
}

/// 状态文字与耗时拼接（如 `运行中 · 2.3s`）；排队中不显示耗时。
String orchStatusSummary(AgentStatus status, int? durationMs) {
  final label = orchStatusLabel(status);
  if (durationMs == null || status == AgentStatus.queued) return label;
  return '$label · ${formatDuration(durationMs)}';
}

/// 状态对应的徽标语气（收敛为 success/warning/danger/info + neutral）。
BadgeTone orchStatusBadgeTone(AgentStatus status) {
  switch (status) {
    case AgentStatus.working:
      return BadgeTone.info;
    case AgentStatus.waitingPermission:
      return BadgeTone.warning;
    case AgentStatus.done:
      return BadgeTone.success;
    case AgentStatus.error:
      return BadgeTone.danger;
    case AgentStatus.queued:
    case AgentStatus.cancelled:
      return BadgeTone.neutral;
  }
}

/// 状态对应的活动文案颜色。
Color orchStatusColor(AppTokens t, AgentStatus status) {
  switch (status) {
    case AgentStatus.working:
      return t.infoText;
    case AgentStatus.waitingPermission:
      return t.warningText;
    case AgentStatus.done:
      return t.successText;
    case AgentStatus.error:
      return t.dangerText;
    case AgentStatus.queued:
    case AgentStatus.cancelled:
      return t.textMuted;
  }
}

/// 状态的形状图标（不仅靠颜色区分）。
IconData orchStatusIcon(AgentStatus status) {
  switch (status) {
    case AgentStatus.queued:
      return Icons.schedule;
    case AgentStatus.working:
      return Icons.autorenew;
    case AgentStatus.waitingPermission:
      return Icons.lock_clock;
    case AgentStatus.done:
      return Icons.check_circle_outline;
    case AgentStatus.error:
      return Icons.error_outline;
    case AgentStatus.cancelled:
      return Icons.cancel_outlined;
  }
}

/// 状态指示药丸：图标（运行中为 spinner）+ 状态文字 + 耗时，语气色淡底深字。
class AgentStatusIndicator extends StatelessWidget {
  /// 创建状态指示。
  const AgentStatusIndicator({
    super.key,
    required this.status,
    required this.durationMs,
    required this.reduceMotion,
  });

  /// 子代理状态。
  final AgentStatus status;

  /// 耗时（毫秒）；未知或排队时为 null。
  final int? durationMs;

  /// 是否减少动画。
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final tone = orchStatusBadgeTone(status);
    final showSpinner = status == AgentStatus.working && !reduceMotion;
    final spinner = showSpinner
        ? SizedBox(
            width: 12,
            height: 12,
            child: OrchBusyGlyph(
              color: StatusBadge.foregroundFor(t, tone),
              reduceMotion: false,
            ),
          )
        : null;
    return StatusBadge(
      label: orchStatusSummary(status, durationMs),
      tone: tone,
      icon: showSpinner ? null : orchStatusIcon(status),
      leading: spinner,
    );
  }
}
