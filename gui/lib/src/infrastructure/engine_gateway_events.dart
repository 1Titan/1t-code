part of 'engine_gateway.dart';

/// 把根包事件转换为 GUI 只读事件视图。
EngineEventView eventViewFromAgentEvent(AgentEvent event) => EngineEventView(
  seq: event.seq,
  type: event.type,
  data: event.data,
  at: event.at,
);

/// 把根包会话状态转换为 GUI 会话快照。
EngineSessionSnapshot snapshotFromState(
  SessionState state, {
  required String fallbackModel,
  required String fallbackProvider,
}) => EngineSessionSnapshot(
  sessionId: state.sessionId,
  cwd: state.cwd,
  model: state.model.isNotEmpty ? state.model : fallbackModel,
  provider: state.providerName.isNotEmpty
      ? state.providerName
      : fallbackProvider,
  mode: permissionModeOptionFrom(state.mode),
  thinkingLevel: thinkingOptionFrom(state.thinkingLevel),
  todos: [
    for (final todo in state.todos)
      TodoView(
        content: todo.content,
        status: todo.status,
        activeForm: todo.activeForm,
      ),
  ],
  usage: TokenUsageView(
    inputTokens: state.usage.inputTokens,
    outputTokens: state.usage.outputTokens,
    cacheReadTokens: state.usage.cacheReadTokens,
    cacheWriteTokens: state.usage.cacheWriteTokens,
  ),
  cost: state.cost,
  compactionCount: state.compactionCount,
  running: state.running,
);

/// 把根包权限模式映射为 GUI 选项。
PermissionModeOption permissionModeOptionFrom(PermissionMode mode) =>
    PermissionModeOption.parse(mode.label);

/// 把 GUI 权限模式选项映射回根包权限模式。
PermissionMode permissionModeFromOption(PermissionModeOption option) =>
    PermissionMode.parse(option.label);

/// 把根包思考强度映射为 GUI 选项。
ThinkingOption thinkingOptionFrom(ThinkingLevel level) =>
    ThinkingOption.parse(level.label);

/// 把 GUI 思考强度选项映射回根包思考强度。
ThinkingLevel thinkingLevelFromOption(ThinkingOption option) =>
    switch (option) {
      ThinkingOption.off => ThinkingLevel.off,
      ThinkingOption.low => ThinkingLevel.low,
      ThinkingOption.medium => ThinkingLevel.medium,
      ThinkingOption.high => ThinkingLevel.high,
      ThinkingOption.max => ThinkingLevel.max,
    };

/// 把根包会话元数据映射为会话摘要。
SessionSummary sessionSummaryFromMeta(SessionMeta meta) => SessionSummary(
  sessionId: meta.sessionId,
  title: meta.title,
  cwd: meta.cwd,
  model: meta.model,
  provider: meta.provider,
  createdAt: meta.createdAt,
  updatedAt: meta.updatedAt,
  eventCount: meta.eventCount,
);

GuiSettings _settingsView(Settings settings, AppLanguage language) =>
    GuiSettings(
      theme: AppThemeMode.parse(settings.theme),
      language: language,
      provider: settings.provider,
      model: settings.effectiveModel,
      baseUrl: settings.baseUrl,
      apiKeyEnv: settings.apiKeyEnv,
      permissionMode: permissionModeOptionFrom(settings.permissionMode),
      maxTurns: settings.maxTurns,
      autoCompact: settings.autoCompact,
      compactThreshold: settings.compactThreshold,
      sandbox: settings.sandbox,
      allowPrivateFetch: settings.allowPrivateFetch,
      allowedDirs: List<String>.unmodifiable(settings.allowedDirs),
      updateUrl: settings.updateUrl,
      outputStyle: settings.outputStyle,
      searchUrl: settings.searchUrl,
      loadedFrom: List<String>.unmodifiable(settings.loadedFrom),
    );

List<ModelOption> _modelOptions(List<ModelInfo> models) => [
  for (final model in models) ModelOption(id: model.id, label: model.label),
];

bool _sessionMatches(SessionMeta meta, String needle) {
  final fields = [meta.title, meta.sessionId, meta.model, meta.provider];
  return fields.any((field) => field.toLowerCase().contains(needle));
}

bool _isSubagentPermissionPrompt(String question, List<String>? options) {
  if (question.startsWith('子代理「') && question.contains('请求使用')) return true;
  if (options == null || options.length != 3) return false;
  return options[0] == '允许' && options[1] == '始终允许' && options[2] == '拒绝';
}

String _firstLine(String text) {
  for (final line in text.split('\n')) {
    final trimmed = line.trim();
    if (trimmed.isNotEmpty) return trimmed;
  }
  return '';
}

String _t(String key, {Map<String, String>? vars}) => I18n.t(key, vars: vars);

Future<T> _guardGateway<T>(Future<T> Function() action) async {
  try {
    return await action();
  } on GatewayException {
    rethrow;
  } on HarnessError catch (error) {
    throw GatewayException(message: error.userMessage(), detail: error.message);
  } on Object catch (error) {
    throw GatewayException(message: error.toString());
  }
}
