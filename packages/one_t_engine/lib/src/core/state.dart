import 'dart:convert';

import 'events.dart';
import 'models.dart';
import 'thinking.dart';

class TodoItem {
  final String content;
  final String status; // pending | in_progress | completed
  final String? activeForm;
  const TodoItem({required this.content, required this.status, this.activeForm});

  Map<String, dynamic> toJson() =>
      {'content': content, 'status': status, if (activeForm != null) 'activeForm': activeForm};
  factory TodoItem.fromJson(Map<String, dynamic> j) => TodoItem(
        content: j['content'] as String? ?? '',
        status: j['status'] as String? ?? 'pending',
        activeForm: j['activeForm'] as String?,
      );
}

/// 由事件投影出的会话状态（纯数据）。
class SessionState {
  final String sessionId;
  final String cwd;
  final String model;
  final String providerName;
  final PermissionMode mode;
  final ThinkingLevel thinkingLevel;
  final List<Message> messages;
  final List<TodoItem> todos;
  final TokenUsage usage;
  final double cost;
  final int compactionCount;
  final bool running;
  final String? lastError;
  final int lastSeq;
  final List<String> loadedSkills;
  final String? pendingPermissionId;

  const SessionState({
    required this.sessionId,
    required this.cwd,
    required this.model,
    required this.providerName,
    this.mode = PermissionMode.defaultMode,
    this.thinkingLevel = ThinkingLevel.medium,
    this.messages = const [],
    this.todos = const [],
    this.usage = const TokenUsage(),
    this.cost = 0,
    this.compactionCount = 0,
    this.running = false,
    this.lastError,
    this.lastSeq = 0,
    this.loadedSkills = const [],
    this.pendingPermissionId,
  });

  SessionState copyWith({
    String? model,
    PermissionMode? mode,
    ThinkingLevel? thinkingLevel,
    List<Message>? messages,
    List<TodoItem>? todos,
    TokenUsage? usage,
    double? cost,
    int? compactionCount,
    bool? running,
    String? lastError,
    bool clearError = false,
    int? lastSeq,
    List<String>? loadedSkills,
    String? pendingPermissionId,
    bool clearPendingPermission = false,
  }) =>
      SessionState(
        sessionId: sessionId,
        cwd: cwd,
        model: model ?? this.model,
        providerName: providerName,
        mode: mode ?? this.mode,
        thinkingLevel: thinkingLevel ?? this.thinkingLevel,
        messages: messages ?? this.messages,
        todos: todos ?? this.todos,
        usage: usage ?? this.usage,
        cost: cost ?? this.cost,
        compactionCount: compactionCount ?? this.compactionCount,
        running: running ?? this.running,
        lastError: clearError ? null : (lastError ?? this.lastError),
        lastSeq: lastSeq ?? this.lastSeq,
        loadedSkills: loadedSkills ?? this.loadedSkills,
        pendingPermissionId: clearPendingPermission
            ? null
            : (pendingPermissionId ?? this.pendingPermissionId),
      );

  SessionState copyWithSession({String? sessionId, String? cwd, String? model, String? providerName}) =>
      SessionState(
        sessionId: sessionId ?? this.sessionId,
        cwd: cwd ?? this.cwd,
        model: model ?? this.model,
        providerName: providerName ?? this.providerName,
        mode: mode,
        thinkingLevel: thinkingLevel,
        messages: messages,
        todos: todos,
        usage: usage,
        cost: cost,
        compactionCount: compactionCount,
        running: running,
        lastError: lastError,
        lastSeq: lastSeq,
        loadedSkills: loadedSkills,
        pendingPermissionId: pendingPermissionId,
      );
}

/// 纯函数 reducer：TUI、headless 与测试共用。
SessionState reduceEvent(SessionState state, AgentEvent e) {
  final d = e.data;
  switch (e.type) {
    case EventTypes.userMessage:
      final images = (d['images'] as List?) ?? const [];
      return state.copyWith(
        messages: [
          ...state.messages,
          Message(Role.user, [
            TextBlock(d['text'] as String? ?? ''),
            for (final img in images.whereType<Map>())
              ImageBlock(
                mediaType: img['media_type'] as String? ?? 'image/png',
                base64: img['data'] as String? ?? '',
              ),
          ]),
        ],
        running: true,
        clearError: true,
        lastSeq: e.seq,
      );
    case EventTypes.assistantMessage:
      final blocks = (d['blocks'] as List? ?? const [])
          .map((b) => ContentBlock.fromJson((b as Map).cast<String, dynamic>()))
          .toList();
      return state.copyWith(
        messages: [...state.messages, Message(Role.assistant, blocks)],
        lastSeq: e.seq,
      );
    case EventTypes.toolResult:
      final images = (d['images'] as List?) ?? const [];
      final imageBlocks = [
        for (final img in images.whereType<Map>())
          ImageBlock(
            mediaType: img['media_type'] as String? ?? 'image/png',
            base64: img['data'] as String? ?? '',
          ),
      ];
      return state.copyWith(
        messages: [
          ...state.messages,
          Message(Role.tool, [
            ToolResultBlock(
              toolUseId: d['id'] as String,
              content: d['content'] as String? ?? '',
              isError: d['isError'] as bool? ?? false,
            )
          ]),
          // 工具结果图片作为后续 user 消息的 image 内容块，供下一轮模型请求使用
          if (imageBlocks.isNotEmpty) Message(Role.user, imageBlocks),
        ],
        lastSeq: e.seq,
      );
    case EventTypes.permissionRequested:
      return state.copyWith(pendingPermissionId: d['id'] as String?, lastSeq: e.seq);
    case EventTypes.permissionDecided:
      return state.pendingPermissionId == d['id']
          ? state.copyWith(clearPendingPermission: true, lastSeq: e.seq)
          : state.copyWith(lastSeq: e.seq);
    case EventTypes.contextCompacted:
      final summary = d['summary'] as String? ?? '';
      final keep = d['keepFrom'] as int? ?? state.messages.length;
      final kept = keep >= 0 && keep <= state.messages.length
          ? state.messages.sublist(keep)
          : state.messages;
      final summaryMsg = Message(Role.user, [
        TextBlock('[此前对话已压缩，摘要如下]\n$summary')
      ]);
      return state.copyWith(
        messages: [summaryMsg, ...kept],
        compactionCount: state.compactionCount + 1,
        lastSeq: e.seq,
      );
    case EventTypes.modeChanged:
      return state.copyWith(mode: PermissionMode.parse(d['mode'] as String?), lastSeq: e.seq);
    case EventTypes.modelChanged:
      return state.copyWith(model: d['model'] as String?, lastSeq: e.seq);
    case EventTypes.thinkingLevelChanged:
      return state.copyWith(
        thinkingLevel: ThinkingLevel.parse(d['level'] as String?),
        lastSeq: e.seq,
      );
    case EventTypes.todoUpdated:
      return state.copyWith(
        todos: (d['todos'] as List? ?? const [])
            .map((t) => TodoItem.fromJson((t as Map).cast<String, dynamic>()))
            .toList(),
        lastSeq: e.seq,
      );
    case EventTypes.turnCompleted:
      final u = d['usage'] != null
          ? TokenUsage.fromJson((d['usage'] as Map).cast<String, dynamic>())
          : const TokenUsage();
      final newUsage = state.usage + u;
      final cost = (d['cost'] as num?)?.toDouble() ?? state.cost;
      return state.copyWith(
        running: false,
        usage: newUsage,
        cost: cost,
        lastSeq: e.seq,
      );
    case EventTypes.error:
      return state.copyWith(
        running: false,
        lastError: d['message'] as String? ?? 'unknown error',
        lastSeq: e.seq,
      );
    case EventTypes.cancelled:
      return state.copyWith(running: false, lastSeq: e.seq);
    default:
      return state.copyWith(lastSeq: e.seq);
  }
}

/// 把事件日志重放成状态。
SessionState replayEvents(SessionState seed, Iterable<AgentEvent> events) {
  var s = seed;
  for (final e in events) {
    s = reduceEvent(s, e);
  }
  return s;
}

/// 嵌套在 assistant_message 事件里的 blocks 序列化辅助。
List<Map<String, dynamic>> blocksToJson(List<ContentBlock> blocks) =>
    blocks.map((b) => b.toJson()).toList();

String prettyJson(Object? v) => const JsonEncoder.withIndent('  ').convert(v);
