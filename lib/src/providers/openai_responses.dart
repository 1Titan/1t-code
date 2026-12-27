import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../core/errors.dart';
import '../core/models.dart';
import 'http_support.dart';
import 'model_catalog.dart';
import 'model_listing.dart';

class OpenAiResponsesProvider implements ModelProvider, ModelLister {
  final String apiKey;
  final String baseUrl;
  final Map<String, ProviderCapabilities> modelCapabilities;
  final ProviderCapabilities defaultCapabilities;

  OpenAiResponsesProvider({
    required this.apiKey,
    this.baseUrl = 'https://api.openai.com/v1',
    this.modelCapabilities = const {},
    this.defaultCapabilities = const ProviderCapabilities(
      contextWindow: 200000,
      maxOutputTokens: 128000,
      supportsImages: true,
      supportsPromptCaching: true,
      inputPricePerMTok: 2,
      outputPricePerMTok: 8,
    ),
  });

  @override
  String get name => 'openai';

  @override
  ProviderCapabilities capabilities(String model) =>
      modelCapabilities[model] ?? capabilitiesWithCatalog(defaultCapabilities, model);

  @override
  Future<List<ModelInfo>> listModels() async {
    final base = baseUrl.replaceAll(RegExp(r'/$'), '');
    final json = await getJson(
      Uri.parse('$base/models'),
      headers: {if (apiKey.isNotEmpty) 'authorization': 'Bearer $apiKey'},
      providerLabel: 'OpenAI',
    );
    return parseOpenAiModelList(json);
  }

  static List<Map<String, dynamic>> toInputItems(List<Message> messages) {
    final items = <Map<String, dynamic>>[];
    for (final m in messages) {
      if (m.role == Role.system) continue;
      for (final b in m.blocks) {
        switch (b) {
          case TextBlock():
            if (b.text.isEmpty) continue;
            if (m.role == Role.assistant) {
              items.add({
                'role': 'assistant',
                'content': [
                  {'type': 'output_text', 'text': b.text}
                ],
              });
            } else if (m.role == Role.user) {
              items.add({
                'role': 'user',
                'content': [
                  {'type': 'input_text', 'text': b.text}
                ],
              });
            }
          case ImageBlock():
            items.add({
              'role': 'user',
              'content': [
                {'type': 'input_image', 'image_url': 'data:${b.mediaType};base64,${b.base64}'}
              ],
            });
          case ToolUseBlock():
            items.add({
              'type': 'function_call',
              'call_id': b.id,
              'name': b.name,
              'arguments': jsonEncode(b.input),
            });
          case ToolResultBlock():
            items.add({
              'type': 'function_call_output',
              'call_id': b.toolUseId,
              'output': b.content,
            });
          case ThinkingBlock():
            break;
        }
      }
    }
    return items;
  }

  @override
  Stream<ModelEvent> stream(ModelRequest request) async* {
    final uri = Uri.parse('${baseUrl.replaceAll(RegExp(r'/$'), '')}/responses');
    final body = <String, dynamic>{
      'model': request.model,
      'input': toInputItems(request.messages),
      'stream': true,
      if (request.maxTokens != null) 'max_output_tokens': request.maxTokens,
      if (request.system.isNotEmpty) 'instructions': request.system,
      if (request.tools.isNotEmpty) 'tools': request.tools.map((t) => t.toOpenAi()).toList(),
      if (request.thinking != null) 'reasoning': request.thinking!.openAiReasoningJson,
    };
    final HttpClientResponse response;
    final client;
    try {
      final r = await postJsonForStream(
        uri: uri,
        headers: {'authorization': 'Bearer $apiKey'},
        body: body,
        cancel: request.cancel,
        providerLabel: 'OpenAI',
      );
      response = r.response;
      client = r.client;
    } on HarnessError catch (e) {
      yield ModelErrorEvent(e);
      return;
    }

    var inputTokens = 0;
    var outputTokens = 0;
    var cached = 0;
    final emittedToolIds = <String>{};
    final streamToolMeta = <String, ({String id, String name, int index})>{};
    var streamToolCount = 0;
    var done = false;

    try {
      await for (final ev in sseJson(response, request.cancel)) {
        if (request.cancel?.isCancelled ?? false) {
          yield const ModelErrorEvent(CancelledError());
          return;
        }
        final j = ev.json;
        final type = j['type'] as String? ?? ev.event;
        switch (type) {
          case 'response.output_text.delta':
            yield TextDelta(j['delta'] as String? ?? '');
          case 'response.reasoning_summary_text.delta':
          case 'response.reasoning_text.delta':
            yield ThinkingDelta(j['delta'] as String? ?? '');
          case 'response.output_item.added':
            final item = (j['item'] as Map?)?.cast<String, dynamic>();
            if (item?['type'] == 'function_call') {
              final itemId = item!['id']?.toString() ?? '';
              final callId = (item['call_id'] ?? item['id'] ?? '').toString();
              final idx = streamToolCount++;
              if (itemId.isNotEmpty) {
                streamToolMeta[itemId] = (id: callId, name: item['name']?.toString() ?? '', index: idx);
              }
            }
          case 'response.function_call_arguments.delta':
            final itemId = j['item_id']?.toString() ?? '';
            final delta = j['delta']?.toString() ?? '';
            if (delta.isNotEmpty) {
              final meta = streamToolMeta[itemId];
              yield ToolCallDelta(
                id: meta?.id ?? (itemId.isNotEmpty ? itemId : 'stream_0'),
                name: meta?.name ?? '',
                index: meta?.index ?? 0,
                argumentsDelta: delta,
              );
            }
          case 'response.output_item.done':
            final item = (j['item'] as Map?)?.cast<String, dynamic>();
            if (item?['type'] == 'function_call') {
              final callId = (item!['call_id'] ?? item['id'] ?? '').toString();
              if (callId.isNotEmpty && emittedToolIds.add(callId)) {
                Map<String, dynamic> input;
                try {
                  final raw = item['arguments']?.toString() ?? '';
                  final decoded = raw.trim().isEmpty ? <String, dynamic>{} : jsonDecode(raw);
                  input = decoded is Map ? decoded.cast<String, dynamic>() : <String, dynamic>{};
                } on FormatException {
                  input = {'__raw_invalid_json': item['arguments']?.toString() ?? ''};
                }
                yield ToolCallEvent(callId, item['name']?.toString() ?? '', input);
              }
            }
          case 'response.completed':
            final resp = (j['response'] as Map?)?.cast<String, dynamic>();
            final usage = (resp?['usage'] as Map?)?.cast<String, dynamic>();
            if (usage != null) {
              inputTokens = (usage['input_tokens'] as num?)?.toInt() ?? 0;
              outputTokens = (usage['output_tokens'] as num?)?.toInt() ?? 0;
              final details = (usage['input_tokens_details'] as Map?)?.cast<String, dynamic>();
              cached = (details?['cached_tokens'] as num?)?.toInt() ?? 0;
            }
            done = true;
          case 'response.failed':
            final resp = (j['response'] as Map?)?.cast<String, dynamic>();
            final err = (resp?['error'] as Map?)?.cast<String, dynamic>();
            final msg = err?['message']?.toString() ?? 'response failed';
            final code = err?['code']?.toString();
            if (code == 'rate_limit_exceeded') {
              yield ModelErrorEvent(RateLimitedError(msg));
            } else if (code == 'context_length_exceeded') {
              yield ModelErrorEvent(ContextOverflowError(msg));
            } else {
              yield ModelErrorEvent(ProviderError(msg, code: code, retryable: false));
            }
            return;
          case 'error':
            final err = (j['error'] as Map?)?.cast<String, dynamic>();
            yield ModelErrorEvent(
                ProviderError(err?['message']?.toString() ?? j['message']?.toString() ?? 'stream error',
                    code: err?['code']?.toString(), retryable: false));
            return;
          default:
            break;
        }
      }
      yield UsageEvent(TokenUsage(
        inputTokens: inputTokens > cached ? inputTokens - cached : 0,
        outputTokens: outputTokens,
        cacheReadTokens: cached,
      ));
      yield DoneEvent(done ? 'completed' : 'incomplete');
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
