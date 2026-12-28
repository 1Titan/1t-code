import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/infrastructure/engine_gateway.dart';

/// 构造与领域契约一致的引擎事件、设置、会话与子代理视图夹具。
abstract final class EventFixtures {
  static final DateTime _epoch = DateTime.utc(2026, 1, 1);

  /// 生成一个事件视图；默认时间为基准时间加 [seq] 秒。
  static EngineEventView event(
    String type,
    Map<String, dynamic> data, {
    int seq = 0,
    DateTime? at,
  }) => EngineEventView(
    seq: seq,
    type: type,
    data: data,
    at: at ?? _epoch.add(Duration(seconds: seq)),
  );

  /// `session_started` 事件。
  static EngineEventView sessionStarted({
    String sessionId = 'session-1',
    String cwd = '/work',
    String model = 'claude-sonnet-4-5',
    String provider = 'anthropic',
    String mode = 'default',
    int seq = 0,
  }) => event(EngineEventTypes.sessionStarted, {
    'sessionId': sessionId,
    'cwd': cwd,
    'model': model,
    'provider': provider,
    'mode': mode,
  }, seq: seq);

  /// `user_message` 事件。
  static EngineEventView userMessage(String text, {int seq = 0}) =>
      event(EngineEventTypes.userMessage, {'text': text}, seq: seq);

  /// `turn_started` 事件。
  static EngineEventView turnStarted({int seq = 0}) =>
      event(EngineEventTypes.turnStarted, const {}, seq: seq);

  /// `assistant_delta` 事件。
  static EngineEventView assistantDelta(String text, {int seq = 0}) =>
      event(EngineEventTypes.assistantDelta, {'text': text}, seq: seq);

  /// `thinking_delta` 事件。
  static EngineEventView thinkingDelta(String text, {int seq = 0}) =>
      event(EngineEventTypes.thinkingDelta, {'text': text}, seq: seq);

  /// `assistant_message` 事件。
  static EngineEventView assistantMessage(
    String text, {
    String? thinking,
    int seq = 0,
  }) {
    final blocks = <Map<String, dynamic>>[
      {'type': 'text', 'text': text},
    ];
    if (thinking != null) {
      blocks.insert(0, {'type': 'thinking', 'thinking': thinking});
    }
    return event(EngineEventTypes.assistantMessage, {
      'blocks': blocks,
    }, seq: seq);
  }

  /// `tool_call` 事件。
  static EngineEventView toolCall(
    String id,
    String name,
    Map<String, dynamic> input, {
    int seq = 0,
    Map<String, dynamic>? diff,
  }) {
    final data = <String, dynamic>{'id': id, 'name': name, 'input': input};
    if (diff != null) data['diff'] = diff;
    return event(EngineEventTypes.toolCall, data, seq: seq);
  }

  /// `tool_input_delta` 事件。
  static EngineEventView toolInputDelta(
    String delta, {
    String id = '',
    String name = 'Bash',
    int? index = 0,
    int seq = 0,
  }) => event(EngineEventTypes.toolInputDelta, {
    'id': id,
    'name': name,
    'index': index,
    'delta': delta,
  }, seq: seq);

  /// `tool_progress` 事件。
  static EngineEventView toolProgress(
    String id,
    int line,
    int total, {
    int seq = 0,
  }) => event(EngineEventTypes.toolProgress, {
    'id': id,
    'line': line,
    'total': total,
  }, seq: seq);

  /// `permission_requested` 事件。
  static EngineEventView permissionRequested({
    required String id,
    String tool = 'Bash',
    String target = 'rm -rf build',
    String reason = '需要清理构建目录',
    String risk = 'medium',
    Map<String, dynamic> input = const {},
    String? modelNote,
    int seq = 0,
  }) {
    final data = <String, dynamic>{
      'id': id,
      'tool': tool,
      'target': target,
      'reason': reason,
      'risk': risk,
      'input': input,
    };
    if (modelNote != null) data['modelNote'] = modelNote;
    return event(EngineEventTypes.permissionRequested, data, seq: seq);
  }

  /// `permission_decided` 事件。
  static EngineEventView permissionDecided(
    String id, {
    bool allow = true,
    String by = 'user',
    int seq = 0,
  }) => event(EngineEventTypes.permissionDecided, {
    'id': id,
    'allow': allow,
    'by': by,
  }, seq: seq);

  /// `tool_result` 事件。
  static EngineEventView toolResult(
    String id, {
    String content = 'ok',
    bool isError = false,
    int durationMs = 120,
    int seq = 0,
  }) => event(EngineEventTypes.toolResult, {
    'id': id,
    'content': content,
    'isError': isError,
    'durationMs': durationMs,
  }, seq: seq);

  /// `context_compacted` 事件。
  static EngineEventView contextCompacted({int removed = 4, int seq = 0}) =>
      event(EngineEventTypes.contextCompacted, {'removed': removed}, seq: seq);

  /// `mode_changed` 事件。
  static EngineEventView modeChanged(String mode, {int seq = 0}) =>
      event(EngineEventTypes.modeChanged, {'mode': mode}, seq: seq);

  /// `model_changed` 事件。
  static EngineEventView modelChanged(String model, {int seq = 0}) =>
      event(EngineEventTypes.modelChanged, {'model': model}, seq: seq);

  /// `thinking_level_changed` 事件。
  static EngineEventView thinkingLevelChanged(String level, {int seq = 0}) =>
      event(EngineEventTypes.thinkingLevelChanged, {'level': level}, seq: seq);

  /// `todo_updated` 事件。
  static EngineEventView todoUpdated(
    List<Map<String, dynamic>> todos, {
    int seq = 0,
  }) => event(EngineEventTypes.todoUpdated, {'todos': todos}, seq: seq);

  /// `error` 事件。
  static EngineEventView error(String message, {int seq = 0}) =>
      event(EngineEventTypes.error, {'message': message}, seq: seq);

  /// `cancelled` 事件。
  static EngineEventView cancelled({int seq = 0}) =>
      event(EngineEventTypes.cancelled, const {}, seq: seq);

  /// `turn_completed` 事件。
  static EngineEventView turnCompleted({
    int inputTokens = 100,
    int outputTokens = 50,
    double cost = 0.0123,
    int seq = 0,
  }) => event(EngineEventTypes.turnCompleted, {
    'usage': {
      'input_tokens': inputTokens,
      'output_tokens': outputTokens,
      'cache_read_tokens': 0,
      'cache_write_tokens': 0,
    },
    'cost': cost,
  }, seq: seq);

  /// `info` 事件。
  static EngineEventView info(String message, {int seq = 0}) =>
      event(EngineEventTypes.info, {'message': message}, seq: seq);

  /// 默认只读设置视图。
  static GuiSettings defaultSettings({
    AppThemeMode theme = AppThemeMode.system,
    AppLanguage language = AppLanguage.system,
    String provider = 'anthropic',
    String model = 'claude-sonnet-4-5',
  }) => GuiSettings(
    theme: theme,
    language: language,
    provider: provider,
    model: model,
    baseUrl: null,
    apiKeyEnv: null,
    permissionMode: PermissionModeOption.defaultMode,
    maxTurns: 50,
    autoCompact: true,
    compactThreshold: 0.8,
    sandbox: true,
    allowPrivateFetch: false,
    allowedDirs: const [],
    updateUrl: null,
    outputStyle: null,
    searchUrl: null,
    loadedFrom: const [],
  );

  /// 会话摘要夹具。
  static SessionSummary sessionSummary({
    required String sessionId,
    String title = '会话',
    String cwd = '/work',
    String model = 'claude-sonnet-4-5',
    String provider = 'anthropic',
    int eventCount = 4,
    DateTime? updatedAt,
  }) {
    final at = updatedAt ?? DateTime.utc(2026, 1, 1, 12);
    return SessionSummary(
      sessionId: sessionId,
      title: title,
      cwd: cwd,
      model: model,
      provider: provider,
      createdAt: at.subtract(const Duration(hours: 1)),
      updatedAt: at,
      eventCount: eventCount,
    );
  }

  /// 子代理卡片夹具。
  static AgentCardView agentCard({
    required String agentId,
    int index = 1,
    String name = 'agent',
    String role = 'implementer',
    AgentStatus status = AgentStatus.working,
    int? durationMs,
    int? startedAtMs,
    String activity = '运行中…',
    String detail = '',
    List<String> files = const [],
    String taskPromptPreview = '任务',
    String? errorMessage,
    bool isSelected = false,
  }) => AgentCardView(
    agentId: agentId,
    index: index,
    name: name,
    role: role,
    status: status,
    activity: AgentActivity(kicker: activity, detail: detail),
    durationMs: durationMs,
    startedAtMs: startedAtMs,
    files: files,
    taskPromptPreview: taskPromptPreview,
    errorMessage: errorMessage,
    isSelected: isSelected,
  );

  /// Orchestrator 视图夹具。
  static OrchestratorView orchestratorView({
    bool active = true,
    String wish = '实现功能',
    PermissionModeOption permissionMode = PermissionModeOption.auto,
    List<AgentCardView> agents = const [],
    String? batchSummary,
  }) => OrchestratorView(
    active: active,
    wish: wish,
    permissionMode: permissionMode,
    agents: agents,
    batchSummary: batchSummary,
  );
}
