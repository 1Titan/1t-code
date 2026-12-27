import '../core/models.dart';
import '../core/state.dart';

String _fmtTokens(int n) {
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}k';
  return '$n';
}

/// `/stats` 展示的会话统计文本（纯函数，便于测试）。
String formatSessionStats({
  required SessionState state,
  required ProviderCapabilities caps,
  required int contextTokens,
  required String provider,
  required DateTime? createdAt,
  int toolCalls = 0,
  DateTime? now,
}) {
  final cwd = state.cwd;
  final mode = state.mode;
  final ctxPct = caps.contextWindow <= 0 ? 0 : (contextTokens * 100 / caps.contextWindow).round();
  String age = '';
  if (createdAt != null) {
    final d = (now ?? DateTime.now()).difference(createdAt);
    if (d.inHours > 0) {
      age = '（已运行 ${d.inHours} 小时 ${d.inMinutes % 60} 分钟）';
    } else if (d.inMinutes > 0) {
      age = '（已运行 ${d.inMinutes} 分钟）';
    } else {
      age = '（已运行 ${d.inSeconds} 秒）';
    }
  }
  final u = state.usage;
  return [
    '会话统计',
    '  会话 ID     ${state.sessionId}$age',
    '  Provider    $provider · 模型 ${state.model}',
    '  工作目录    $cwd',
    '  权限模式    ${mode.label}（${mode.description}）',
    '  消息数量    ${state.messages.length} 条 · 工具调用 $toolCalls 次 · 事件 ${state.lastSeq} 条',
    '  上下文      约 ${_fmtTokens(contextTokens)} / ${_fmtTokens(caps.contextWindow)} tokens（$ctxPct%）· 已压缩 ${state.compactionCount} 次',
    '  Token 用量  输入 ${u.inputTokens}（缓存读 ${u.cacheReadTokens} / 写 ${u.cacheWriteTokens}）· 输出 ${u.outputTokens} · 合计 ${_fmtTokens(u.total)}',
    '  估算费用    \$${state.cost.toStringAsFixed(4)}',
  ].join('\n');
}
