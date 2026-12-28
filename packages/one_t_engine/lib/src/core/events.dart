import 'dart:convert';

/// 权限模式：决定询问/放行策略。
/// 循环顺序：default → acceptEdits → auto → plan → bypassPermissions。
enum PermissionMode {
  defaultMode('default'),
  acceptEdits('acceptEdits'),
  auto('auto'),
  plan('plan'),
  bypassPermissions('bypassPermissions');

  final String label;
  const PermissionMode(this.label);

  /// 中文短标签（用于状态栏与切换提示）。
  String get displayName => switch (this) {
        PermissionMode.defaultMode => 'default · 每次确认',
        PermissionMode.acceptEdits => 'acceptEdits · 自动接受编辑',
        PermissionMode.auto => 'auto · 低风险自动通过',
        PermissionMode.plan => 'plan · 只读规划',
        PermissionMode.bypassPermissions => 'bypassPermissions · 全部放行',
      };

  /// 模式说明。
  String get description => switch (this) {
        PermissionMode.defaultMode => '只读工具自动放行；写入、命令、联网与子代理都需确认',
        PermissionMode.acceptEdits => '工作区内文件编辑自动放行；命令、联网与子代理仍需确认',
        PermissionMode.auto => '工作区写入、普通命令、联网读取与子代理自动放行；只有高危命令与越界写入需确认',
        PermissionMode.plan => '只读调研并给出计划；任何写入与命令都被拒绝',
        PermissionMode.bypassPermissions => '除 deny 规则与高危命令外全部放行（谨慎使用）',
      };

  static PermissionMode parse(String? s) {
    for (final m in PermissionMode.values) {
      if (m.label == s || m.name == s) return m;
    }
    return PermissionMode.defaultMode;
  }

  PermissionMode get next =>
      PermissionMode.values[(index + 1) % PermissionMode.values.length];
}

/// 事件类型常量。
///
/// 各事件 `data` 结构（节选）：
/// - `user_message`: `{text, images?: [{media_type, data}]}`
/// - `tool_result`: `{id, name, content, isError, durationMs, images?: [{media_type, data}]}`
///   `images` 仅当工具返回了图片时出现；reducer 会在 tool 消息之后追加一条 user 图片消息，
///   使下一轮模型请求（Anthropic / OpenAI Chat / OpenAI Responses）能收到图片内容块。
abstract final class EventTypes {
  static const sessionStarted = 'session_started';
  static const userMessage = 'user_message';
  static const turnStarted = 'turn_started';
  static const assistantDelta = 'assistant_delta';
  static const thinkingDelta = 'thinking_delta';
  static const assistantMessage = 'assistant_message';
  static const toolCall = 'tool_call';
  static const toolInputDelta = 'tool_input_delta';
  static const toolProgress = 'tool_progress';
  static const permissionRequested = 'permission_requested';
  static const permissionDecided = 'permission_decided';
  static const toolResult = 'tool_result';
  static const contextCompacted = 'context_compacted';
  static const checkpoint = 'checkpoint';
  static const modeChanged = 'mode_changed';
  static const modelChanged = 'model_changed';
  static const thinkingLevelChanged = 'thinking_level_changed';
  static const todoUpdated = 'todo_updated';
  static const error = 'error';
  static const cancelled = 'cancelled';
  static const turnCompleted = 'turn_completed';
  static const sessionForked = 'session_forked';
  static const rewound = 'rewound';
  static const info = 'info';
  static const taskStarted = 'task_started';
  static const taskCompleted = 'task_completed';
}

/// 持久化与前端共享的统一事件记录。
class AgentEvent {
  final int seq;
  final String type;
  final Map<String, dynamic> data;
  final DateTime at;

  AgentEvent(this.seq, this.type, this.data, {DateTime? at}) : at = at ?? DateTime.now();

  factory AgentEvent.draft(String type, Map<String, dynamic> data) =>
      AgentEvent(0, type, data, at: DateTime.now());

  AgentEvent withSeq(int s) => AgentEvent(s, type, data, at: at);

  Map<String, dynamic> toJson() => {
        'seq': seq,
        'type': type,
        'at': at.toUtc().toIso8601String(),
        'data': data,
      };

  static AgentEvent fromJson(Map<String, dynamic> j) => AgentEvent(
        (j['seq'] as num).toInt(),
        j['type'] as String,
        (j['data'] as Map?)?.cast<String, dynamic>() ?? const {},
        at: DateTime.tryParse(j['at'] as String? ?? '') ?? DateTime.now(),
      );

  String toJsonLine() => jsonEncode(toJson());
}
