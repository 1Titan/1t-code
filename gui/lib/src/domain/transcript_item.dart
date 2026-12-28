/// 对话区条目基类；每个条目拥有稳定 [key] 供列表复用。
sealed class TranscriptItem {
  /// 条目在本次会话内的稳定唯一标识。
  String get key;
}

/// 用户消息条目。
final class UserItem extends TranscriptItem {
  /// 创建用户消息条目。
  UserItem({required this.text, this.images = const [], required this.at});

  /// 消息文本。
  String text;

  /// 随消息附带的图片。
  List<ChatImage> images;

  /// 提交时间。
  DateTime at;

  @override
  String get key => 'user-${identityHashCode(this)}';
}

/// 助手正文条目。
final class AssistantItem extends TranscriptItem {
  /// 创建助手正文条目。
  AssistantItem({this.text = '', this.isStreaming = false, this.thinking});

  /// 正文文本。
  String text;

  /// 是否仍在流式生成。
  bool isStreaming;

  /// 关联思考文本的快照，供复制与导出使用。
  String? thinking;

  @override
  String get key => 'assistant-${identityHashCode(this)}';
}

/// 助手思考过程条目。
final class ThinkingItem extends TranscriptItem {
  /// 创建思考过程条目。
  ThinkingItem({this.text = '', this.isStreaming = false, this.duration});

  /// 思考文本。
  String text;

  /// 是否仍在流式生成。
  bool isStreaming;

  /// 从首个增量到定稿的耗时；未知时为 null。
  Duration? duration;

  @override
  String get key => 'thinking-${identityHashCode(this)}';
}

/// 工具卡片状态。
enum ToolStatus { pending, running, success, error, denied }

/// 工具文件变更摘要（Write / Edit 等）。
final class ToolDiff {
  /// 创建 diff 摘要。
  const ToolDiff({
    required this.oldText,
    required this.newText,
    this.isNewFile = false,
  });

  /// 变更前文本。
  final String oldText;

  /// 变更后文本。
  final String newText;

  /// 是否新建文件。
  final bool isNewFile;
}

/// 工具调用条目。
final class ToolItem extends TranscriptItem {
  /// 创建工具条目。
  ToolItem({
    required this.id,
    required this.name,
    this.summary = '',
    this.input = const {},
    this.status = ToolStatus.running,
    this.output = '',
    this.durationMs = 0,
    this.diff,
    this.progressLine,
    this.progressTotal,
    this.rawInput = '',
    this.streamIndex,
  });

  /// 工具调用 id；流式占位阶段为 `stream-<index>`。
  String id;

  /// 工具名；流式占位阶段为 `…`。
  String name;

  /// 单行工具摘要。
  String summary;

  /// 解析后的工具入参。
  Map<String, dynamic> input;

  /// 执行状态。
  ToolStatus status;

  /// 工具输出文本。
  String output;

  /// 执行耗时（毫秒）。
  int durationMs;

  /// 文件变更摘要；无 diff 时为 null。
  ToolDiff? diff;

  /// Write/Edit 已写入的当前行号。
  int? progressLine;

  /// Write/Edit 待写入的总行数。
  int? progressTotal;

  /// 参数流式阶段已接收的原始 JSON 片段。
  String rawInput;

  /// 参数流式阶段的调用下标。
  int? streamIndex;

  /// 是否带有文件变更摘要。
  bool get hasDiff => diff != null;

  @override
  String get key => 'tool-${identityHashCode(this)}';
}

/// 提示条目的语气。
enum InfoTone { neutral, info, success, warning }

/// 提示信息条目。
final class InfoItem extends TranscriptItem {
  /// 创建提示条目。
  InfoItem({required this.text, this.tone = InfoTone.neutral});

  /// 提示文本。
  String text;

  /// 展示语气。
  InfoTone tone;

  @override
  String get key => 'info-${identityHashCode(this)}';
}

/// 错误条目。
final class ErrorItem extends TranscriptItem {
  /// 创建错误条目。
  ErrorItem({required this.message, this.canRetry = false});

  /// 面向用户的错误文本。
  String message;

  /// 是否可重试最近一条用户消息。
  bool canRetry;

  @override
  String get key => 'error-${identityHashCode(this)}';
}

/// 用户消息附带的图片。
final class ChatImage {
  /// 创建图片视图。
  const ChatImage({
    required this.mediaType,
    required this.dataBase64,
    this.name,
  });

  /// 从 `user_message` 事件中的图片 JSON 解析。
  factory ChatImage.fromJson(Map<String, dynamic> json) => ChatImage(
    mediaType: json['media_type'] as String? ?? 'image/png',
    dataBase64: json['data'] as String? ?? '',
    name: json['name'] as String?,
  );

  /// MIME 类型。
  final String mediaType;

  /// base64 编码的图片数据。
  final String dataBase64;

  /// 可选文件名。
  final String? name;
}
