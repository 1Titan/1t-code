import 'package:material_ui/material_ui.dart';

import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';
import '_orch_common.dart';

final _trailingColon = RegExp(r'[:：]\s*$');

/// 子代理状态的本地化短标签（2–4 字，错误取 `error_prefix` 去掉冒号）。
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
      final raw = tr('gui.orch.status.error_prefix');
      final trimmed = raw.replaceAll(_trailingColon, '').trim();
      return trimmed.isEmpty ? raw : trimmed;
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

/// 状态对应的图标/强调色。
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

/// 轻量状态徽标：图标形状 + 短标签（`StatusBadge` 弱底，无描边）。
class AgentStatusBadge extends StatelessWidget {
  /// 创建状态徽标。
  const AgentStatusBadge({
    super.key,
    required this.status,
    required this.reduceMotion,
  });

  /// 子代理状态。
  final AgentStatus status;

  /// 是否减少动画。
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final tone = orchStatusBadgeTone(status);
    final fg = StatusBadge.foregroundFor(t, tone);
    final bg = StatusBadge.backgroundFor(t, tone);
    final showSpinner = status == AgentStatus.working && !reduceMotion;
    final glyph = showSpinner
        ? SizedBox(
            width: 12,
            height: 12,
            child: OrchBusyGlyph(color: fg, reduceMotion: false),
          )
        : Icon(orchStatusIcon(status), size: 12, color: fg);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(t.radiusFull),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(child: glyph),
            SizedBox(width: t.space1),
            Flexible(
              child: Text(
                orchStatusLabel(status),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: orchTextStyle(
                  t,
                  fontSize: t.textMeta,
                  fontWeight: t.weightMedium,
                  color: fg,
                  height: t.leadingCompact,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
