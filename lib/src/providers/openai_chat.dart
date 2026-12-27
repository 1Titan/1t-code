import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../core/errors.dart';
import '../core/models.dart';
import 'http_support.dart';
import 'model_catalog.dart';
import 'model_listing.dart';

/// OpenAI Chat Completions 兼容端点（DeepSeek、Qwen、Ollama、LM Studio 等）。
class OpenAiChatProvider implements ModelProvider, ModelLister {
  final String apiKey;
  final String baseUrl;
  final String providerName;
  final Map<String, ProviderCapabilities> modelCapabilities;
  final ProviderCapabilities defaultCapabilities;

  OpenAiChatProvider({
    required this.apiKey,
    required this.baseUrl,
    this.providerName = 'openai-compatible',
    this.modelCapabilities = const {},
    // 未收录的未知模型按保守值（64k）处理，避免误以为所有模型都是 128k；可在配置里按模型覆盖
    this.defaultCapabilities = const ProviderCapabilities(
      contextWindow: 64000,
      maxOutputTokens: 8192,
      supportsImages: false,
      supportsPromptCaching: false,
    ),
  });

  @override
  String get name => providerName;

  @override
  ProviderCapabilities capabilities(String model) =>
      modelCapabilities[model] ?? capabilitiesWithCatalog(defaultCapabilities, model);

  @override
  Future<List<ModelInfo>> listModels() async {
    final base = baseUrl.replaceAll(RegExp(r'/$'), '');
    final headers = {if (apiKey.isNotEmpty) 'authorization': 'Bearer $apiKey'};
    Uri primary = Uri.parse('$base/models');
    try {
      final json = await getJson(primary, headers: headers, providerLabel: providerName);
      return parseOpenAiModelList(json);
    } on ProviderError catch (e) {
      // 部分兼容端点把接口挂在 /v1 下，而 baseUrl 未带 /v1：404 时再试一次
      if (e.status != 404 || base.endsWith('/v1')) rethrow;
      primary = Uri.parse('$base/v1/models');
      final json = await getJson(primary, headers: headers, providerLabel: providerName);
      return parseOpenAiModelList(json);
    }
  }

  static List<Map<String, dynamic>> toChatMessages(String system, List<Message> messages) {
    final out = <Map<String, dynamic>>[];
    if (system.isNotEmpty) out.add({'role': 'system', 'content': system});
    for (final m in messages) {
      switch (m.role) {
        case Role.system:
          break;
        case Role.user:
          final text = m.blocks.whereType<TextBlock>().map((b) => b.text).join('\n');
          final images = m.blocks.whereType<ImageBlock>().toList();
          if (images.isEmpty) {
            out.add({'role': 'user', 'content': text});
          } else {
            out.add({
              'role': 'user',
              'content': [
                if (text.isNotEmpty) {'type': 'text', 'text': text},
                for (final img in images)
                  {
                    'type': 'image_url',
                    'image_url': {'url': 'data:${img.mediaType};base64,${img.base64}'},
                  },
              ],
            });
          }
        case Role.assistant:
          final text = m.blocks.whereType<TextBlock>().map((b) => b.text).join('\n');
          final calls = m.toolUses;
          out.add({
            'role': 'assistant',
            'content': text.isEmpty && calls.isNotEmpty ? null : text,
            if (calls.isNotEmpty)
              'tool_calls': calls
                  .map((c) => {
                        'id': c.id,
                        'type': 'function',
                        'function': {'name': c.name, 'arguments': jsonEncode(c.input)},
                      })
                  .toList(),
          });
        case Role.tool:
          for (final b in m.blocks.whereType<ToolResultBlock>()) {
            out.add({'role': 'tool', 'tool_call_id': b.toolUseId, 'content': b.content});
          }
      }
    }
    return out;
  }

  Map<String, dynamic> buildBody(ModelRequest request) => {
        'model': request.model,
        'messages': toChatMessages(request.system, request.messages),
        'stream': true,
        'stream_options': {'include_usage': true},
        if (request.maxTokens != null) 'max_tokens': request.maxTokens,
        if (request.thinking != null) 'reasoning_effort': request.thinking!.chatReasoningEffort,
        if (request.tools.isNotEmpty) 'tools': request.tools.map((t) => t.toChatCompletions()).toList(),
      };

  @override
  Stream<ModelEvent> stream(ModelRequest request) async* {
    final base = baseUrl.replaceAll(RegExp(r'/$'), '');
    final uri = Uri.parse('$base/chat/completions');
    final HttpClientResponse response;
    final client;
    try {
      final r = await postJsonForStream(
        uri: uri,
        headers: {
          if (apiKey.isNotEmpty) 'authorization': 'Bearer $apiKey',
        },
        body: buildBody(request),
        cancel: request.cancel,
        providerLabel: providerName,
      );
      response = r.response;
      client = r.client;
    } on HarnessError catch (e) {
      yield ModelErrorEvent(e);
      return;
    }

    final toolBuf = <int, StringBuffer>{};
    final toolIds = <int, String>{};
    final toolNames = <int, String>{};
    var inputTokens = 0;
    var outputTokens = 0;
    var cached = 0;
    var finishReason = 'stop';

    try {
      await for (final ev in sseJson(response, request.cancel)) {
        if (request.cancel?.isCancelled ?? false) {
          yield const ModelErrorEvent(CancelledError());
          return;
        }
        final j = ev.json;
        if (j['error'] != null) {
          final err = j['error'];
          yield ModelErrorEvent(ProviderError(err is Map ? (err['message']?.toString() ?? 'error') : '$err',
              retryable: false));
          return;
        }
        final usage = (j['usage'] as Map?)?.cast<String, dynamic>();
        if (usage != null) {
          inputTokens = (usage['prompt_tokens'] as num?)?.toInt() ?? inputTokens;
          outputTokens = (usage['completion_tokens'] as num?)?.toInt() ?? outputTokens;
          final details = (usage['prompt_tokens_details'] as Map?)?.cast<String, dynamic>();
          cached = (details?['cached_tokens'] as num?)?.toInt() ?? cached;
        }
        final choices = j['choices'];
        if (choices is! List || choices.isEmpty) continue;
        final choice = (choices.first as Map).cast<String, dynamic>();
        final delta = (choice['delta'] as Map?)?.cast<String, dynamic>();
        if (delta != null) {
          final content = delta['content'];
          if (content is String && content.isNotEmpty) yield TextDelta(content);
          final reasoning = delta['reasoning_content'] ?? delta['reasoning'];
          if (reasoning is String && reasoning.isNotEmpty) yield ThinkingDelta(reasoning);
          final calls = delta['tool_calls'];
          if (calls is List) {
            for (final c in calls) {
              final cm = (c as Map).cast<String, dynamic>();
              final idx = (cm['index'] as num?)?.toInt() ?? 0;
              if (cm['id'] is String && (cm['id'] as String).isNotEmpty) toolIds[idx] = cm['id'] as String;
              final fn = (cm['function'] as Map?)?.cast<String, dynamic>();
              if (fn?['name'] is String && (fn!['name'] as String).isNotEmpty) {
                toolNames[idx] = fn['name'] as String;
                toolBuf.putIfAbsent(idx, () => StringBuffer());
              }
              final args = fn?['arguments'];
              if (args is String) {
                toolBuf.putIfAbsent(idx, () => StringBuffer()).write(args);
                if (args.isNotEmpty) {
                  yield ToolCallDelta(
                    id: toolIds[idx] ?? 'stream_$idx',
                    name: toolNames[idx] ?? '',
                    index: idx,
                    argumentsDelta: args,
                  );
                }
              }
            }
          }
        }
        finishReason = choice['finish_reason'] as String? ?? finishReason;
        if (choice['finish_reason'] != null) {
          final indices = toolBuf.keys.toList()..sort();
          for (final i in indices) {
            final raw = toolBuf[i]!.toString();
            Map<String, dynamic> input;
            try {
              final decoded = raw.trim().isEmpty ? <String, dynamic>{} : jsonDecode(raw);
              input = decoded is Map ? decoded.cast<String, dynamic>() : <String, dynamic>{};
            } on FormatException {
              input = {'__raw_invalid_json': raw};
            }
            yield ToolCallEvent(toolIds[i] ?? 'call_$i', toolNames[i] ?? '', input);
          }
          toolBuf.clear();
          toolIds.clear();
          toolNames.clear();
        }
      }
      yield UsageEvent(TokenUsage(
        inputTokens: inputTokens > cached ? inputTokens - cached : 0,
        outputTokens: outputTokens,
        cacheReadTokens: cached,
      ));
      yield DoneEvent(finishReason);
    } catch (e) {
      if (request.cancel?.isCancelled ?? false) {
        yield const ModelErrorEvent(CancelledError());
      } else {
        yield ModelErrorEvent(mapStreamError(e));
      }
    } finally {
      client.close(force: true);
    }
  }
}
