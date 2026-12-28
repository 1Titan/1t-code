/// 引擎事件的只读视图；由基础设施层把根包 `AgentEvent` 转换而来。
final class EngineEventView {
  /// 创建事件视图。
  const EngineEventView({
    required this.seq,
    required this.type,
    required this.data,
    required this.at,
  });

  /// 会话内单调递增序号。
  final int seq;

  /// 事件类型，取值为 [EngineEventTypes] 常量。
  final String type;

  /// 事件载荷。
  final Map<String, dynamic> data;

  /// 事件时间。
  final DateTime at;
}

/// 事件类型常量，与根包 `EventTypes` 逐字一致。
abstract final class EngineEventTypes {
  /// 会话启动。
  static const sessionStarted = 'session_started';

  /// 用户提交消息。
  static const userMessage = 'user_message';

  /// 模型回合开始。
  static const turnStarted = 'turn_started';

  /// 助手正文增量。
  static const assistantDelta = 'assistant_delta';

  /// 助手思考增量。
  static const thinkingDelta = 'thinking_delta';

  /// 助手消息定稿。
  static const assistantMessage = 'assistant_message';

  /// 工具调用开始。
  static const toolCall = 'tool_call';

  /// 工具参数流式增量。
  static const toolInputDelta = 'tool_input_delta';

  /// 工具执行进度。
  static const toolProgress = 'tool_progress';

  /// 请求用户授权。
  static const permissionRequested = 'permission_requested';

  /// 授权结果已决定。
  static const permissionDecided = 'permission_decided';

  /// 工具结果返回。
  static const toolResult = 'tool_result';

  /// 上下文已压缩。
  static const contextCompacted = 'context_compacted';

  /// 文件快照元数据。
  static const checkpoint = 'checkpoint';

  /// 权限模式变化。
  static const modeChanged = 'mode_changed';

  /// 模型变化。
  static const modelChanged = 'model_changed';

  /// 思考强度变化。
  static const thinkingLevelChanged = 'thinking_level_changed';

  /// 待办列表更新。
  static const todoUpdated = 'todo_updated';

  /// 错误。
  static const error = 'error';

  /// 当前任务被取消。
  static const cancelled = 'cancelled';

  /// 回合结束。
  static const turnCompleted = 'turn_completed';

  /// 会话已 fork。
  static const sessionForked = 'session_forked';

  /// 会话已回退。
  static const rewound = 'rewound';

  /// 提示信息。
  static const info = 'info';

  /// 后台任务启动。
  static const taskStarted = 'task_started';

  /// 后台任务结束。
  static const taskCompleted = 'task_completed';
}

/// 工具权限风险等级。
enum RiskLevel { low, medium, high }

/// 权限模式；与根包 `PermissionMode` 循环顺序一致。
enum PermissionModeOption {
  defaultMode('default'),
  acceptEdits('acceptEdits'),
  auto('auto'),
  plan('plan'),
  bypassPermissions('bypassPermissions');

  /// 创建权限模式选项。
  const PermissionModeOption(this.label);

  /// 与根包 `PermissionMode.label` 一致的稳定标识。
  final String label;

  /// 解析持久化值或事件值；无法识别时回退到 [defaultMode]。
  static PermissionModeOption parse(String? raw) {
    for (final option in values) {
      if (option.label == raw || option.name == raw) return option;
    }
    return PermissionModeOption.defaultMode;
  }

  /// 循环切换到下一个模式。
  PermissionModeOption get next => values[(index + 1) % values.length];
}

/// 思考强度挡位；`effort` 与 `budgetTokens` 对应根包 `ThinkingLevel`。
enum ThinkingOption {
  off('none', 0),
  low('low', 1024),
  medium('medium', 4096),
  high('high', 12000),
  max('xhigh', 24000);

  /// 创建思考挡位选项。
  const ThinkingOption(this.effort, this.budgetTokens);

  /// OpenAI `reasoning.effort` / `reasoning_effort` 取值。
  final String effort;

  /// Anthropic `thinking.budget_tokens` 取值；0 表示关闭。
  final int budgetTokens;

  /// 稳定标识（配置与事件使用）。
  String get label => name;

  /// 解析持久化值或事件值；无法识别时回退到 [medium]。
  static ThinkingOption parse(String? raw) {
    final value = raw?.trim().toLowerCase();
    if (value == null || value.isEmpty) return ThinkingOption.medium;
    for (final option in values) {
      if (option.name == value || option.effort == value) return option;
    }
    return ThinkingOption.medium;
  }
}

/// Token 用量视图。
final class TokenUsageView {
  /// 创建用量视图。
  const TokenUsageView({
    this.inputTokens = 0,
    this.outputTokens = 0,
    this.cacheReadTokens = 0,
    this.cacheWriteTokens = 0,
  });

  /// 从根包 `TokenUsage.toJson()` 结构解析。
  factory TokenUsageView.fromJson(Map<String, dynamic> json) => TokenUsageView(
    inputTokens: (json['input_tokens'] as num?)?.toInt() ?? 0,
    outputTokens: (json['output_tokens'] as num?)?.toInt() ?? 0,
    cacheReadTokens: (json['cache_read_tokens'] as num?)?.toInt() ?? 0,
    cacheWriteTokens: (json['cache_write_tokens'] as num?)?.toInt() ?? 0,
  );

  /// 输入 token。
  final int inputTokens;

  /// 输出 token。
  final int outputTokens;

  /// 缓存读取 token。
  final int cacheReadTokens;

  /// 缓存写入 token。
  final int cacheWriteTokens;

  /// 全部 token 合计。
  int get total =>
      inputTokens + outputTokens + cacheReadTokens + cacheWriteTokens;

  /// 两个用量逐项相加。
  TokenUsageView operator +(TokenUsageView other) => TokenUsageView(
    inputTokens: inputTokens + other.inputTokens,
    outputTokens: outputTokens + other.outputTokens,
    cacheReadTokens: cacheReadTokens + other.cacheReadTokens,
    cacheWriteTokens: cacheWriteTokens + other.cacheWriteTokens,
  );
}

/// 待办事项视图。
final class TodoView {
  /// 创建待办视图。
  const TodoView({
    required this.content,
    this.status = 'pending',
    this.activeForm,
  });

  /// 从根包 `TodoItem.toJson()` 结构解析。
  factory TodoView.fromJson(Map<String, dynamic> json) => TodoView(
    content: json['content'] as String? ?? '',
    status: json['status'] as String? ?? 'pending',
    activeForm: json['activeForm'] as String?,
  );

  /// 待办内容。
  final String content;

  /// 状态：`pending` / `in_progress` / `completed`。
  final String status;

  /// 进行中时展示的主动语态文案。
  final String? activeForm;
}

/// 会话快照视图，对应根包 `SessionState`。
final class EngineSessionSnapshot {
  /// 创建会话快照。
  const EngineSessionSnapshot({
    this.sessionId = '',
    this.cwd = '',
    this.model = '',
    this.provider = '',
    this.mode = PermissionModeOption.defaultMode,
    this.thinkingLevel = ThinkingOption.medium,
    this.todos = const [],
    this.usage = const TokenUsageView(),
    this.cost = 0,
    this.compactionCount = 0,
    this.running = false,
  });

  /// 会话 id。
  final String sessionId;

  /// 工作目录。
  final String cwd;

  /// 当前模型。
  final String model;

  /// 当前模型提供方。
  final String provider;

  /// 权限模式。
  final PermissionModeOption mode;

  /// 思考强度。
  final ThinkingOption thinkingLevel;

  /// 当前待办列表。
  final List<TodoView> todos;

  /// 累计用量。
  final TokenUsageView usage;

  /// 估算费用（美元）。
  final double cost;

  /// 已压缩次数。
  final int compactionCount;

  /// 是否正在运行回合。
  final bool running;
}

/// 用户对权限请求的回答。
final class PermissionAnswer {
  /// 创建权限回答。
  const PermissionAnswer({
    required this.id,
    required this.allow,
    this.always = false,
  });

  /// 权限请求 id。
  final String id;

  /// 是否允许。
  final bool allow;

  /// 是否始终允许本次会话中的同类请求。
  final bool always;
}

/// 信息弹窗的内容类型。
enum InfoKind {
  help,
  stats,
  context,
  cost,
  todos,
  skills,
  agents,
  mcp,
  doctor,
  permissions,
}

/// 信息弹窗中的一个分组区块。
final class InfoSection {
  /// 创建分组区块。
  const InfoSection({this.heading, required this.lines});

  /// 分组标题；无标题时为 null。
  final String? heading;

  /// 分组内的文本行。
  final List<String> lines;
}

/// 信息弹窗的只读报告。
final class InfoReport {
  /// 创建信息报告。
  const InfoReport({
    required this.kind,
    required this.titleKey,
    required this.sections,
  });

  /// 报告类型。
  final InfoKind kind;

  /// 标题的 i18n key。
  final String titleKey;

  /// 分组内容。
  final List<InfoSection> sections;
}
