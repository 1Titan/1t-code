import 'dart:collection';

import 'engine_contract.dart';
import 'tool_summary.dart';
import 'transcript_item.dart';

/// 把引擎事件流投影为对话区状态（纯 Dart，语义与根包 TUI `TranscriptModel` 一致）。
final class TranscriptModel {
  final List<TranscriptItem> _items = [];
  late final UnmodifiableListView<TranscriptItem> _itemsView =
      UnmodifiableListView(_items);
  final List<TodoView> _todos = [];
  late final UnmodifiableListView<TodoView> _todosView = UnmodifiableListView(
    _todos,
  );
  final Set<String> _pendingPermissionIds = <String>{};
  late final UnmodifiableSetView<String> _pendingPermissionView =
      UnmodifiableSetView(_pendingPermissionIds);
  final Map<ThinkingItem, DateTime> _thinkingStartedAt =
      <ThinkingItem, DateTime>{};

  late final Map<String, void Function(EngineEventView)> _handlers = {
    EngineEventTypes.sessionStarted: _onSessionStarted,
    EngineEventTypes.userMessage: _onUserMessage,
    EngineEventTypes.turnStarted: _onTurnStarted,
    EngineEventTypes.assistantDelta: _onAssistantDelta,
    EngineEventTypes.thinkingDelta: _onThinkingDelta,
    EngineEventTypes.assistantMessage: _onAssistantMessage,
    EngineEventTypes.toolCall: _onToolCall,
    EngineEventTypes.toolInputDelta: _onToolInputDelta,
    EngineEventTypes.toolProgress: _onToolProgress,
    EngineEventTypes.permissionRequested: _onPermissionRequested,
    EngineEventTypes.permissionDecided: _onPermissionDecided,
    EngineEventTypes.toolResult: _onToolResult,
    EngineEventTypes.contextCompacted: _onContextCompacted,
    EngineEventTypes.checkpoint: _onNoEntry,
    EngineEventTypes.modeChanged: _onModeChanged,
    EngineEventTypes.modelChanged: _onModelChanged,
    EngineEventTypes.thinkingLevelChanged: _onThinkingLevelChanged,
    EngineEventTypes.todoUpdated: _onTodoUpdated,
    EngineEventTypes.error: _onError,
    EngineEventTypes.cancelled: _onCancelled,
    EngineEventTypes.turnCompleted: _onTurnCompleted,
    EngineEventTypes.sessionForked: _onNoEntry,
    EngineEventTypes.rewound: _onNoEntry,
    EngineEventTypes.info: _onInfo,
    EngineEventTypes.taskStarted: _onTaskEvent,
    EngineEventTypes.taskCompleted: _onTaskEvent,
  };

  /// 当前对话条目（按产生顺序，只读视图）。
  List<TranscriptItem> get items => _itemsView;

  /// 当前待办列表（最近一次全量替换，只读视图）。
  List<TodoView> get todos => _todosView;

  /// 等待用户回答的权限请求 id（按到达顺序，只读视图）。
  Set<String> get pendingPermissionIds => _pendingPermissionView;

  /// 是否正在执行回合。
  bool running = false;

  /// 每次事件或清空都会递增，供界面判断是否需要重建。
  int revision = 0;

  /// 累计 token 用量。
  TokenUsageView usage = const TokenUsageView();

  /// 最近一轮费用（美元）。
  double cost = 0;

  /// 当前权限模式。
  PermissionModeOption mode = PermissionModeOption.defaultMode;

  /// 当前思考强度。
  ThinkingOption thinkingLevel = ThinkingOption.medium;

  /// 当前模型。
  String? model;

  /// 当前会话 id（来自 `session_started`）。
  String? sessionId;

  /// 当前工作目录（来自 `session_started`）。
  String? cwd;

  /// 当前模型提供方（来自 `session_started`）。
  String? provider;

  /// 上下文已压缩次数。
  int compactionCount = 0;

  /// 最近一次错误信息。
  String? lastError;

  /// 应用单个事件并递增 [revision]；未知事件类型只递增 revision。
  void apply(EngineEventView event) {
    revision++;
    _handlers[event.type]?.call(event);
  }

  /// 清空全部条目与状态并回到初始值。
  void clear() {
    _items.clear();
    _todos.clear();
    _pendingPermissionIds.clear();
    _thinkingStartedAt.clear();
    running = false;
    usage = const TokenUsageView();
    cost = 0;
    mode = PermissionModeOption.defaultMode;
    thinkingLevel = ThinkingOption.medium;
    model = sessionId = cwd = provider = null;
    compactionCount = 0;
    lastError = null;
    revision++;
  }

  /// 清空后按顺序重放事件流，用于恢复会话、fork 或 rewind。
  void replay(Iterable<EngineEventView> events) {
    clear();
    for (final event in events) {
      apply(event);
    }
  }

  void _onSessionStarted(EngineEventView event) {
    final data = event.data;
    sessionId = data['sessionId'] as String? ?? sessionId;
    cwd = data['cwd'] as String? ?? cwd;
    model = data['model'] as String? ?? model;
    provider = data['provider'] as String? ?? provider;
    final modeLabel = data['mode'] as String?;
    if (modeLabel != null) mode = PermissionModeOption.parse(modeLabel);
  }

  void _onUserMessage(EngineEventView event) {
    final data = event.data;
    final raw = data['images'];
    final images = <ChatImage>[
      if (raw is List)
        for (final img in raw.whereType<Map>())
          ChatImage.fromJson(img.cast<String, dynamic>()),
    ];
    final text = data['text'] as String? ?? '';
    _items.add(UserItem(text: text, images: images, at: event.at));
    running = true;
    lastError = null;
  }

  void _onTurnStarted(EngineEventView event) => running = true;

  void _onAssistantDelta(EngineEventView event) {
    final last = _items.isEmpty ? null : _items.last;
    if (last is ThinkingItem && last.isStreaming) {
      _finalizeThinking(last, event.at);
    }
    final assistant = last is AssistantItem && last.isStreaming
        ? last
        : _addAssistant(streaming: true);
    if (last is ThinkingItem && (assistant.thinking ?? '').isEmpty) {
      assistant.thinking = last.text;
    }
    assistant.text += event.data['text'] as String? ?? '';
  }

  void _onThinkingDelta(EngineEventView event) {
    final last = _items.isEmpty ? null : _items.last;
    ThinkingItem item;
    if (last is ThinkingItem && last.isStreaming) {
      item = last;
    } else {
      item = ThinkingItem(isStreaming: true);
      _thinkingStartedAt[item] = event.at;
      _items.add(item);
    }
    item.text += event.data['text'] as String? ?? '';
  }

  void _onAssistantMessage(EngineEventView event) {
    final blocks = event.data['blocks'];
    final text = _blocksText(blocks, 'text');
    final thinking = _blocksText(blocks, 'thinking');
    final open = _findOpenAssistant();
    final assistant = open ?? _addAssistant(streaming: false);
    if (assistant.text.isEmpty && text.isNotEmpty) {
      assistant.text = text;
    }
    if (thinking.isNotEmpty && (assistant.thinking ?? '').isEmpty) {
      assistant.thinking = thinking;
    }
    assistant.isStreaming = false;
    _settleThinking(thinking, assistant, event.at);
  }

  void _onToolInputDelta(EngineEventView event) {
    final data = event.data;
    final id = data['id'] as String? ?? '';
    final name = data['name'] as String? ?? '';
    final index = (data['index'] as num?)?.toInt();
    var item = _lastTool(
      (t) =>
          _pending(t) &&
          ((id.isNotEmpty && t.id == id) ||
              (index != null && t.streamIndex == index)),
    );
    if (item == null) {
      item = ToolItem(
        id: id.isEmpty ? 'stream-${index ?? 0}' : id,
        name: name.isEmpty ? '…' : name,
        status: ToolStatus.pending,
        streamIndex: index,
      );
      _items.add(item);
    }
    if (name.isNotEmpty && (item.name == '…' || item.name.isEmpty)) {
      item.name = name;
    }
    item.rawInput += data['delta'] as String? ?? '';
    final partial = partialToolSummary(item.name, item.rawInput);
    if (partial.isNotEmpty) item.summary = partial;
  }

  void _onToolCall(EngineEventView event) {
    final data = event.data;
    final id = data['id'] as String? ?? '';
    final name = data['name'] as String? ?? '?';
    final input = _asMap(data['input']);
    final diff = _diffFromPayload(data['diff']);
    final summary = toolSummary(name, input);
    final placeholder = _findToolPlaceholder(id, name);
    if (placeholder != null) {
      placeholder
        ..id = id
        ..name = name
        ..summary = summary
        ..input = input
        ..diff = diff
        ..status = ToolStatus.running;
      return;
    }
    _items.add(
      ToolItem(
        id: id,
        name: name,
        summary: summary,
        input: input,
        status: ToolStatus.running,
        diff: diff,
      ),
    );
  }

  void _onToolProgress(EngineEventView event) {
    final data = event.data;
    final id = data['id'] as String? ?? '';
    final item = _lastTool((t) => t.id == id && t.status == ToolStatus.running);
    if (item == null) return;
    item.progressLine = (data['line'] as num?)?.toInt();
    item.progressTotal = (data['total'] as num?)?.toInt();
  }

  void _onPermissionRequested(EngineEventView event) {
    final id = event.data['id'] as String? ?? '';
    if (id.isNotEmpty) _pendingPermissionIds.add(id);
  }

  void _onPermissionDecided(EngineEventView event) {
    final data = event.data;
    final id = data['id'] as String? ?? '';
    _pendingPermissionIds.remove(id);
    if (data['allow'] == true) return;
    final item = _lastTool((t) => t.id == id && _inFlight(t));
    if (item != null) item.status = ToolStatus.denied;
  }

  void _onToolResult(EngineEventView event) {
    final data = event.data;
    final id = data['id'] as String? ?? '';
    final content = data['content'] as String? ?? '';
    final tool = _lastTool((t) => t.id == id && t.status == ToolStatus.running);
    if (tool != null) {
      final isError = data['isError'] == true;
      tool.output = content;
      tool.durationMs = (data['durationMs'] as num?)?.toInt() ?? 0;
      tool.status = isError ? ToolStatus.error : ToolStatus.success;
      return;
    }
    final denied = _lastTool(
      (t) => t.id == id && t.status == ToolStatus.denied,
    );
    if (denied != null) denied.output = content;
  }

  void _onContextCompacted(EngineEventView event) {
    final removed = event.data['removed'] ?? '?';
    _items.add(InfoItem(text: '上下文已压缩：移除 $removed 条历史消息，保留摘要'));
    compactionCount++;
  }

  void _onModeChanged(EngineEventView event) =>
      mode = PermissionModeOption.parse(event.data['mode'] as String?);

  void _onModelChanged(EngineEventView event) {
    final value = event.data['model'];
    if (value is String) model = value;
  }

  void _onThinkingLevelChanged(EngineEventView event) =>
      thinkingLevel = ThinkingOption.parse(event.data['level'] as String?);

  void _onTodoUpdated(EngineEventView event) {
    _todos.clear();
    final rawTodos = event.data['todos'];
    if (rawTodos is List) {
      for (final raw in rawTodos.whereType<Map>()) {
        _todos.add(TodoView.fromJson(raw.cast<String, dynamic>()));
      }
    }
  }

  void _onError(EngineEventView event) {
    final message = event.data['message'] as String? ?? 'unknown error';
    lastError = message;
    _finalizeStreaming(event.at, assistants: true);
    running = false;
    _pendingPermissionIds.clear();
    final canRetry = _items.any((item) => item is UserItem);
    _items.add(ErrorItem(message: message, canRetry: canRetry));
  }

  void _onCancelled(EngineEventView event) {
    _finalizeStreaming(event.at, assistants: true);
    running = false;
    _pendingPermissionIds.clear();
    _items.add(InfoItem(text: '已取消当前任务', tone: InfoTone.warning));
  }

  void _onTurnCompleted(EngineEventView event) {
    running = false;
    _pendingPermissionIds.clear();
    _closeOpenAssistant();
    _finalizeStreaming(event.at);
    final rawUsage = event.data['usage'];
    if (rawUsage is Map) {
      usage = usage + TokenUsageView.fromJson(rawUsage.cast<String, dynamic>());
    }
    final rawCost = event.data['cost'];
    if (rawCost is num) cost = rawCost.toDouble();
  }

  void _onNoEntry(EngineEventView event) {}

  void _onInfo(EngineEventView event) {
    _items.add(InfoItem(text: event.data['message'] as String? ?? ''));
  }

  void _onTaskEvent(EngineEventView event) {
    final data = event.data;
    final id = data['id'];
    if (event.type == EngineEventTypes.taskStarted) {
      final text = '后台任务 $id 已启动：${data['command']}';
      _items.add(InfoItem(text: text, tone: InfoTone.info));
      return;
    }
    final code = data['exitCode'];
    final suffix = data['killed'] == true ? '，已终止' : '';
    final text = '后台任务 $id 已结束（退出码 $code$suffix）';
    _items.add(
      InfoItem(
        text: text,
        tone: code == 0 ? InfoTone.success : InfoTone.warning,
      ),
    );
  }

  AssistantItem _addAssistant({required bool streaming}) {
    final item = AssistantItem(isStreaming: streaming);
    _items.add(item);
    return item;
  }

  AssistantItem? _findOpenAssistant() {
    for (final item in _items.reversed) {
      if (item is AssistantItem && item.isStreaming) return item;
      if (item is UserItem) break;
    }
    return null;
  }

  void _settleThinking(String thinking, AssistantItem assistant, DateTime at) {
    if (thinking.isNotEmpty) {
      final index = _items.indexOf(assistant);
      final leading = index > 0 ? _items[index - 1] : null;
      if (leading is ThinkingItem) {
        if (leading.text.isEmpty) leading.text = thinking;
      } else {
        final target = index < 0 ? _items.length : index;
        _items.insert(target, ThinkingItem(text: thinking));
      }
    }
    _finalizeStreaming(at);
  }

  void _closeOpenAssistant() {
    for (final item in _items.reversed) {
      if (item is AssistantItem) {
        item.isStreaming = false;
        break;
      }
      if (item is UserItem) break;
    }
  }

  void _finalizeStreaming(DateTime at, {bool assistants = false}) {
    for (final item in _items) {
      if (assistants && item is AssistantItem) item.isStreaming = false;
      if (item is ThinkingItem && item.isStreaming) _finalizeThinking(item, at);
    }
  }

  void _finalizeThinking(ThinkingItem item, DateTime at) {
    item.isStreaming = false;
    final started = _thinkingStartedAt.remove(item);
    if (item.duration == null && started != null) {
      final elapsed = at.difference(started);
      item.duration = elapsed.isNegative ? Duration.zero : elapsed;
    }
  }

  ToolItem? _lastTool(bool Function(ToolItem) test) {
    for (final item in _items.reversed) {
      if (item is ToolItem && test(item)) return item;
    }
    return null;
  }

  bool _pending(ToolItem tool) => tool.status == ToolStatus.pending;

  bool _inFlight(ToolItem tool) =>
      tool.status == ToolStatus.pending || tool.status == ToolStatus.running;

  ToolItem? _findToolPlaceholder(String id, String name) {
    final exact = _lastTool((t) => _pending(t) && t.id == id);
    if (exact != null) return exact;
    return _lastTool((t) => _pending(t) && (t.name == name || t.name == '…'));
  }

  static String _blocksText(Object? blocks, String key) {
    if (blocks is! List) return '';
    return blocks
        .whereType<Map>()
        .where((block) => block['type'] == key)
        .map((block) => block[key]?.toString() ?? '')
        .join('\n');
  }

  static Map<String, dynamic> _asMap(Object? raw) {
    if (raw is Map) return raw.cast<String, dynamic>();
    return const <String, dynamic>{};
  }

  static ToolDiff? _diffFromPayload(Object? raw) {
    if (raw is! Map) return null;
    return ToolDiff(
      oldText: raw['old'] as String? ?? '',
      newText: raw['new'] as String? ?? '',
      isNewFile: raw['new_file'] == true,
    );
  }
}
