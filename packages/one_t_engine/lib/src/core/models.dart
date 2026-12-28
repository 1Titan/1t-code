import 'dart:async';

import 'errors.dart';
import 'thinking.dart';

enum Role { system, user, assistant, tool }

sealed class ContentBlock {
  Map<String, dynamic> toJson();
  static ContentBlock fromJson(Map<String, dynamic> j) {
    switch (j['type']) {
      case 'text':
        return TextBlock(j['text'] as String? ?? '');
      case 'thinking':
        return ThinkingBlock(j['thinking'] as String? ?? '');
      case 'tool_use':
        return ToolUseBlock(
          id: j['id'] as String,
          name: j['name'] as String,
          input: (j['input'] as Map?)?.cast<String, dynamic>() ?? const {},
        );
      case 'tool_result':
        return ToolResultBlock(
          toolUseId: j['tool_use_id'] as String,
          content: j['content'] as String? ?? '',
          isError: j['is_error'] as bool? ?? false,
        );
      case 'image':
        return ImageBlock(
          mediaType: j['media_type'] as String,
          base64: j['data'] as String,
        );
      default:
        return TextBlock(j['text']?.toString() ?? '');
    }
  }
}

class TextBlock extends ContentBlock {
  final String text;
  TextBlock(this.text);
  @override
  Map<String, dynamic> toJson() => {'type': 'text', 'text': text};
}

class ThinkingBlock extends ContentBlock {
  final String thinking;
  ThinkingBlock(this.thinking);
  @override
  Map<String, dynamic> toJson() => {'type': 'thinking', 'thinking': thinking};
}

class ToolUseBlock extends ContentBlock {
  final String id;
  final String name;
  final Map<String, dynamic> input;
  ToolUseBlock({required this.id, required this.name, required this.input});
  @override
  Map<String, dynamic> toJson() =>
      {'type': 'tool_use', 'id': id, 'name': name, 'input': input};
}

class ToolResultBlock extends ContentBlock {
  final String toolUseId;
  final String content;
  final bool isError;
  ToolResultBlock({required this.toolUseId, required this.content, this.isError = false});
  @override
  Map<String, dynamic> toJson() => {
        'type': 'tool_result',
        'tool_use_id': toolUseId,
        'content': content,
        'is_error': isError,
      };
}

class ImageBlock extends ContentBlock {
  final String mediaType;
  final String base64;
  ImageBlock({required this.mediaType, required this.base64});
  @override
  Map<String, dynamic> toJson() =>
      {'type': 'image', 'media_type': mediaType, 'data': base64};
}

/// 随用户消息附带的图片（base64 编码）。
class ImageAttachment {
  final String mediaType;
  final String base64;
  const ImageAttachment({required this.mediaType, required this.base64});
  Map<String, dynamic> toJson() => {'media_type': mediaType, 'data': base64};
  factory ImageAttachment.fromJson(Map<String, dynamic> j) =>
      ImageAttachment(mediaType: j['media_type'] as String? ?? 'image/png', base64: j['data'] as String? ?? '');
}

class Message {
  final Role role;
  final List<ContentBlock> blocks;
  const Message(this.role, this.blocks);

  factory Message.user(String text) => Message(Role.user, [TextBlock(text)]);
  factory Message.assistant(String text) =>
      Message(Role.assistant, [TextBlock(text)]);

  String get plainText => blocks
      .whereType<TextBlock>()
      .map((b) => b.text)
      .join('\n');

  List<ToolUseBlock> get toolUses => blocks.whereType<ToolUseBlock>().toList();

  Message copyWith({List<ContentBlock>? blocks}) =>
      Message(role, blocks ?? this.blocks);

  Map<String, dynamic> toJson() => {
        'role': role.name,
        'blocks': blocks.map((b) => b.toJson()).toList(),
      };

  static Message fromJson(Map<String, dynamic> j) => Message(
        Role.values.firstWhere((r) => r.name == j['role'], orElse: () => Role.user),
        (j['blocks'] as List? ?? const [])
            .map((b) => ContentBlock.fromJson((b as Map).cast<String, dynamic>()))
            .toList(),
      );
}

enum Risk { readOnly, write, exec, network, delegate }

/// 工具对外声明的契约。
class ToolSpec {
  final String name;
  final String description;
  final Map<String, dynamic> inputSchema;
  final Risk risk;
  const ToolSpec({
    required this.name,
    required this.description,
    required this.inputSchema,
    required this.risk,
  });

  bool get isReadOnly => risk == Risk.readOnly;

  Map<String, dynamic> toAnthropic() =>
      {'name': name, 'description': description, 'input_schema': inputSchema};
  Map<String, dynamic> toOpenAi() => {
        'type': 'function',
        'name': name,
        'description': description,
        'parameters': inputSchema,
      };
  Map<String, dynamic> toChatCompletions() => {
        'type': 'function',
        'function': {
          'name': name,
          'description': description,
          'parameters': inputSchema,
        },
      };
}

class ToolResult {
  final String content;
  final bool isError;
  final Map<String, dynamic> metadata;

  /// 工具随结果返回的图片（base64）。引擎会在 tool_result 事件里带上它们，
  /// 并在下一轮模型请求中作为 user 消息的 ImageBlock 发给模型（见 core/state.dart）。
  final List<ImageAttachment> images;

  const ToolResult(
    this.content, {
    this.isError = false,
    this.metadata = const {},
    this.images = const [],
  });
  factory ToolResult.error(String message) => ToolResult(message, isError: true);
}

/// 共享的取消令牌。
class CancelToken {
  final _cancelled = Completer<void>();
  bool _isCancelled = false;
  final List<void Function()> _listeners = [];

  bool get isCancelled => _isCancelled;
  Future<void> get whenCancelled => _cancelled.future;

  void cancel() {
    if (_isCancelled) return;
    _isCancelled = true;
    _cancelled.complete();
    for (final l in List.of(_listeners)) {
      l();
    }
    _listeners.clear();
  }

  void addListener(void Function() l) {
    if (_isCancelled) {
      l();
      return;
    }
    _listeners.add(l);
  }

  void removeListener(void Function() l) => _listeners.remove(l);
}

class TokenUsage {
  final int inputTokens;
  final int outputTokens;
  final int cacheReadTokens;
  final int cacheWriteTokens;
  const TokenUsage({
    this.inputTokens = 0,
    this.outputTokens = 0,
    this.cacheReadTokens = 0,
    this.cacheWriteTokens = 0,
  });

  TokenUsage operator +(TokenUsage o) => TokenUsage(
        inputTokens: inputTokens + o.inputTokens,
        outputTokens: outputTokens + o.outputTokens,
        cacheReadTokens: cacheReadTokens + o.cacheReadTokens,
        cacheWriteTokens: cacheWriteTokens + o.cacheWriteTokens,
      );

  int get totalInput => inputTokens + cacheReadTokens + cacheWriteTokens;
  int get total => totalInput + outputTokens;

  Map<String, dynamic> toJson() => {
        'input_tokens': inputTokens,
        'output_tokens': outputTokens,
        'cache_read_tokens': cacheReadTokens,
        'cache_write_tokens': cacheWriteTokens,
      };
  factory TokenUsage.fromJson(Map<String, dynamic> j) => TokenUsage(
        inputTokens: (j['input_tokens'] as num?)?.toInt() ?? 0,
        outputTokens: (j['output_tokens'] as num?)?.toInt() ?? 0,
        cacheReadTokens: (j['cache_read_tokens'] as num?)?.toInt() ?? 0,
        cacheWriteTokens: (j['cache_write_tokens'] as num?)?.toInt() ?? 0,
      );
}

/// 模型能力描述符，驱动 provider 差异处理与上下文预算。
class ProviderCapabilities {
  final int contextWindow;
  final int maxOutputTokens;
  final bool supportsImages;
  final bool supportsPromptCaching;
  final bool supportsThinking;
  final double inputPricePerMTok;
  final double outputPricePerMTok;
  final double cacheReadPricePerMTok;
  const ProviderCapabilities({
    this.contextWindow = 200000,
    this.maxOutputTokens = 8192,
    this.supportsImages = false,
    this.supportsPromptCaching = false,
    this.supportsThinking = false,
    this.inputPricePerMTok = 0,
    this.outputPricePerMTok = 0,
    this.cacheReadPricePerMTok = 0,
  });

  double costOf(TokenUsage u) =>
      (u.inputTokens * inputPricePerMTok +
          u.outputTokens * outputPricePerMTok +
          (u.cacheReadTokens + u.cacheWriteTokens) * cacheReadPricePerMTok) /
      1000000;
}

class ModelRequest {
  final String model;
  final String system;
  final List<Message> messages;
  final List<ToolSpec> tools;

  /// 可选的输出 token 上限。为 null 时不人为设限：由 provider 使用模型自身的默认/最大值。
  final int? maxTokens;

  /// 思考强度挡位。为 null 时不在请求体中额外指定（沿用 provider/模型默认）。
  final ThinkingLevel? thinking;
  final CancelToken? cancel;
  const ModelRequest({
    required this.model,
    required this.system,
    required this.messages,
    required this.tools,
    this.maxTokens,
    this.thinking,
    this.cancel,
  });
}

sealed class ModelEvent {
  const ModelEvent();
}

class TextDelta extends ModelEvent {
  final String text;
  const TextDelta(this.text);
}

class ThinkingDelta extends ModelEvent {
  final String thinking;
  const ThinkingDelta(this.thinking);
}

class ToolCallEvent extends ModelEvent {
  final String id;
  final String name;
  final Map<String, dynamic> input;
  const ToolCallEvent(this.id, this.name, this.input);
}

/// 模型流式生成工具调用参数时的增量片段（与文本 TextDelta 一样实时到达）。
class ToolCallDelta extends ModelEvent {
  final String id;
  final String name;
  final int index;
  final String argumentsDelta;
  const ToolCallDelta({required this.id, required this.name, this.index = 0, required this.argumentsDelta});
}

class UsageEvent extends ModelEvent {
  final TokenUsage usage;
  const UsageEvent(this.usage);
}

class DoneEvent extends ModelEvent {
  final String stopReason;
  const DoneEvent(this.stopReason);
}

class ModelErrorEvent extends ModelEvent {
  final HarnessError error;
  const ModelErrorEvent(this.error);
}

/// 模型提供方端口。
abstract class ModelProvider {
  String get name;
  ProviderCapabilities capabilities(String model);
  Stream<ModelEvent> stream(ModelRequest request);
}
