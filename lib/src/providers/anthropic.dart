import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../core/errors.dart';
import '../core/models.dart';
import 'http_support.dart';
import 'model_catalog.dart';
import 'model_listing.dart';

class AnthropicProvider implements ModelProvider, ModelLister {
  final String apiKey;
  final String baseUrl;
  final Map<String, ProviderCapabilities> modelCapabilities;
  final ProviderCapabilities defaultCapabilities;

  AnthropicProvider({
    required this.apiKey,
    this.baseUrl = 'https://api.anthropic.com',
    this.modelCapabilities = const {},
    this.defaultCapabilities = const ProviderCapabilities(
      contextWindow: 200000,
      maxOutputTokens: 64000,
      supportsImages: true,
      supportsPromptCaching: true,
      supportsThinking: true,
      inputPricePerMTok: 3,
      outputPricePerMTok: 15,
      cacheReadPricePerMTok: 0.3,
    ),
  });

  @override
  String get name => 'anthropic';

  @override
  ProviderCapabilities capabilities(String model) =>
      modelCapabilities[model] ?? capabilitiesWithCatalog(defaultCapabilities, model);

  @override
  Future<List<ModelInfo>> listModels() async {
    final base = baseUrl.replaceAll(RegExp(r'/$'), '');
    final out = <ModelInfo>[];
    String? afterId;
    for (var page = 0; page < 5; page++) {
      final query = <String, String>{'limit': '1000', if (afterId != null) 'after_id': afterId};
      final uri = Uri.parse('$base/v1/models').replace(queryParameters: query);
      final json = await getJson(
        uri,
        headers: {'x-api-key': apiKey, 'anthropic-version': '2023-06-01'},
        providerLabel: 'Anthropic',
      );
      final raw = json['data'];
      if (raw is List) {
        for (final item in raw) {
          if (item is! Map) continue;
          final id = item['id']?.toString() ?? '';
          if (id.isEmpty) continue;
          out.add(ModelInfo(
            id: id,
            displayName: item['display_name']?.toString(),
            createdAt: DateTime.tryParse(item['created_at']?.toString() ?? ''),
          ));
        }
      }
      if (json['has_more'] != true) break;
      final last = json['last_id']?.toString();
      if (last == null || last.isEmpty || last == afterId) break;
      afterId = last;
    }
    return out;
  }

  /// 把内部消息转换为 Anthropic messages：合并连续同角色消息，tool 结果放进 user 消息。
  static List<Map<String, dynamic>> toAnthropicMessages(List<Message> messages) {
    final out = <Map<String, dynamic>>[];
    for (final m in messages) {
      if (m.role == Role.system) continue;
      final role = m.role == Role.assistant ? 'assistant' : 'user';
      final content = <Map<String, dynamic>>[];
      for (final b in m.blocks) {
        switch (b) {
          case TextBlock():
            if (b.text.isNotEmpty) content.add({'type': 'text', 'text': b.text});
          case ImageBlock():
            content.add({
              'type': 'image',
              'source': {'type': 'base64', 'media_type': b.mediaType, 'data': b.base64},
            });
          case ToolUseBlock():
            content.add({'type': 'tool_use', 'id': b.id, 'name': b.name, 'input': b.input});
          case ToolResultBlock():
            content.add({
              'type': 'tool_result',
              'tool_use_id': b.toolUseId,
              'content': b.content,
              if (b.isError) 'is_error': true,
            });
          case ThinkingBlock():
            // 历史里的 thinking 没有签名，不回传
            break;
        }
      }
      if (content.isEmpty) continue;
      if (out.isNotEmpty && out.last['role'] == role) {
        // 连续同角色：合并。若前一个是纯字符串则转成块列表。
        final prev = out.last['content'];
        if (prev is String) {
          out.last['content'] = [
            {'type': 'text', 'text': prev},
            ...content
          ];
        } else {
          (prev as List).addAll(content);
        }
      } else {
        // Anthropic 允许 content 为块列表
        out.add({'role': role, 'content': content});
      }
    }
    return out;
  }

  Map<String, dynamic> buildBody(ModelRequest req) {
    final caps = capabilities(req.model);
    final maxTokens = req.maxTokens ?? caps.maxOutputTokens;
    final body = <String, dynamic>{
      'model': req.model,
      // Anthropic API 必填 max_tokens：未显式指定时使用该模型能力表里的最大输出 token 数
      'max_tokens': maxTokens,
      'stream': true,
      'messages': toAnthropicMessages(req.messages),
    };
    final level = req.thinking;
    if (level != null && caps.supportsThinking) {
      if (level.isOff) {
        body['thinking'] = const {'type': 'disabled'};
      } else {
        final budget = level.anthropicBudgetFor(maxTokens);
        if (budget > 0) {
          body['thinking'] = {'type': 'enabled', 'budget_tokens': budget};
        } else {
          // max_tokens 过小时无法满足 budget_tokens < max_tokens 且 ≥1024，退回关闭
          body['thinking'] = const {'type': 'disabled'};
        }
      }
    }
    if (req.system.isNotEmpty) {
      body['system'] = [
        {
          'type': 'text',
          'text': req.system,
          if (caps.supportsPromptCaching) 'cache_control': {'type': 'ephemeral'},
        }
      ];
    }
    if (req.tools.isNotEmpty) {
      body['tools'] = req.tools.map((t) {
        final j = t.toAnthropic();
        if (caps.supportsPromptCaching) {
          // cache_control 不能加在 input_schema 上，这里只依赖 system 缓存断点
        }
        return j;
      }).toList();
    }
    return body;
  }

  @override
  Stream<ModelEvent> stream(ModelRequest request) async* {
    final uri = Uri.parse('${baseUrl.replaceAll(RegExp(r'/$'), '')}/v1/messages');
    final HttpClientResponse response;
    final client;
    try {
      final r = await postJsonForStream(
        uri: uri,
        headers: {
          'x-api-key': apiKey,
          'anthropic-version': '2023-06-01',
        },
        body: buildBody(request),
        cancel: request.cancel,
        providerLabel: 'Anthropic',
      );
      response = r.response;
      client = r.client;
    } on HarnessError catch (e) {
      yield ModelErrorEvent(e);
      return;
    }

    final toolJson = <int, StringBuffer>{};
    final toolMeta = <int, ({String id, String name})>{};
    var inputTokens = 0;
    var outputTokens = 0;
    var cacheRead = 0;
    var cacheWrite = 0;
    var stopReason = 'end_turn';

    try {
      await for (final ev in sseJson(response, request.cancel)) {
        if (request.cancel?.isCancelled ?? false) {
          yield const ModelErrorEvent(CancelledError());
          return;
        }
        final j = ev.json;
        final type = j['type'] as String? ?? ev.event;
        switch (type) {
          case 'message_start':
            final usage = ((j['message'] as Map?)?['usage'] as Map?)?.cast<String, dynamic>();
            if (usage != null) {
              inputTokens = (usage['input_tokens'] as num?)?.toInt() ?? 0;
              cacheRead = (usage['cache_read_input_tokens'] as num?)?.toInt() ?? 0;
              cacheWrite = (usage['cache_creation_input_tokens'] as num?)?.toInt() ?? 0;
            }
          case 'content_block_start':
            final idx = (j['index'] as num?)?.toInt() ?? 0;
            final block = (j['content_block'] as Map?)?.cast<String, dynamic>();
            if (block?['type'] == 'tool_use') {
              toolMeta[idx] = (id: block!['id'] as String, name: block['name'] as String);
              toolJson[idx] = StringBuffer();
            }
          case 'content_block_delta':
            final idx = (j['index'] as num?)?.toInt() ?? 0;
            final delta = (j['delta'] as Map?)?.cast<String, dynamic>();
            switch (delta?['type']) {
              case 'text_delta':
                yield TextDelta(delta!['text'] as String? ?? '');
              case 'thinking_delta':
                yield ThinkingDelta(delta!['thinking'] as String? ?? '');
              case 'input_json_delta':
                final partial = delta!['partial_json'] as String? ?? '';
                toolJson[idx]?.write(partial);
                if (partial.isNotEmpty) {
                  final meta = toolMeta[idx];
                  yield ToolCallDelta(
                    id: meta?.id ?? 'stream_$idx',
                    name: meta?.name ?? '',
                    index: idx,
                    argumentsDelta: partial,
                  );
                }
            }
          case 'content_block_stop':
            final idx = (j['index'] as num?)?.toInt() ?? 0;
            final meta = toolMeta[idx];
            if (meta != null) {
              final raw = toolJson[idx]?.toString() ?? '';
              Map<String, dynamic> input;
              try {
                final decoded = raw.trim().isEmpty ? <String, dynamic>{} : jsonDecode(raw);
                input = decoded is Map ? decoded.cast<String, dynamic>() : <String, dynamic>{};
              } on FormatException {
                input = {'__raw_invalid_json': raw};
              }
              yield ToolCallEvent(meta.id, meta.name, input);
            }
          case 'message_delta':
            final delta = (j['delta'] as Map?)?.cast<String, dynamic>();
            stopReason = delta?['stop_reason'] as String? ?? stopReason;
            final usage = (j['usage'] as Map?)?.cast<String, dynamic>();
            if (usage != null) {
              outputTokens = (usage['output_tokens'] as num?)?.toInt() ?? outputTokens;
            }
          case 'message_stop':
            yield UsageEvent(TokenUsage(
              inputTokens: inputTokens,
              outputTokens: outputTokens,
              cacheReadTokens: cacheRead,
              cacheWriteTokens: cacheWrite,
            ));
            yield DoneEvent(stopReason);
            return;
          case 'error':
            final err = (j['error'] as Map?)?.cast<String, dynamic>();
            final msg = err?['message']?.toString() ?? 'unknown error';
            final code = err?['type']?.toString();
            if (code == 'overloaded_error' || code == 'rate_limit_error') {
              yield ModelErrorEvent(RateLimitedError(msg));
            } else {
              yield ModelErrorEvent(ProviderError(msg, code: code, retryable: false));
            }
            return;
          default:
            break;
        }
      }
      yield UsageEvent(TokenUsage(
        inputTokens: inputTokens,
        outputTokens: outputTokens,
        cacheReadTokens: cacheRead,
        cacheWriteTokens: cacheWrite,
      ));
      yield DoneEvent(stopReason);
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
