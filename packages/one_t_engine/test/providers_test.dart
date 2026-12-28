import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:one_t_engine/one_t_engine.dart';
import 'package:test/test.dart';

class FakeServer {
  final HttpServer server;
  final List<({String path, Map<String, dynamic> body})> requests = [];
  int status = 200;
  Map<String, String> responseHeaders = {};
  String sseBody = '';
  String errorBody = '';
  int hits = 0;

  FakeServer(this.server);

  String get baseUrl => 'http://127.0.0.1:${server.port}';

  static Future<FakeServer> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final fake = FakeServer(server);
    server.listen((req) async {
      fake.hits++;
      final text = await utf8.decoder.bind(req).join();
      Map<String, dynamic> body = {};
      try {
        body = (jsonDecode(text) as Map).cast<String, dynamic>();
      } on FormatException {
        // 忽略
      }
      fake.requests.add((path: req.uri.path, body: body));
      req.response.statusCode = fake.status;
      fake.responseHeaders.forEach(req.response.headers.set);
      if (fake.status >= 200 && fake.status < 300) {
        req.response.headers.contentType = ContentType('text', 'event-stream', charset: 'utf-8');
        // 故意分成小块发送，验证跨 chunk 的 SSE 解析
        final bytes = utf8.encode(fake.sseBody);
        const chunkSize = 17;
        for (var i = 0; i < bytes.length; i += chunkSize) {
          req.response.add(bytes.sublist(i, i + chunkSize > bytes.length ? bytes.length : i + chunkSize));
          await req.response.flush();
        }
      } else {
        req.response.write(fake.errorBody);
      }
      await req.response.close();
    });
    return fake;
  }

  Future<void> close() => server.close(force: true);
}

Future<({List<ModelEvent> events, String text, List<ToolCallEvent> calls, TokenUsage? usage, HarnessError? error})>
    runProvider(ModelProvider p, {List<Message>? messages, List<ToolSpec>? tools}) async {
  final events = await p
      .stream(ModelRequest(
        model: 'test-model',
        system: 'sys',
        messages: messages ?? [Message.user('hi')],
        tools: tools ?? const [],
        maxTokens: 100,
      ))
      .toList();
  final text = events.whereType<TextDelta>().map((e) => e.text).join();
  final calls = events.whereType<ToolCallEvent>().toList();
  final usage = events.whereType<UsageEvent>().map((e) => e.usage).lastOrNull;
  final error = events.whereType<ModelErrorEvent>().map((e) => e.error).lastOrNull;
  return (events: events, text: text, calls: calls, usage: usage, error: error);
}

void main() {
  group('Anthropic Messages provider', () {
    late FakeServer srv;
    setUp(() async => srv = await FakeServer.start());
    tearDown(() async => srv.close());

    test('流式文本、thinking 与 tool_use 解析', () async {
      srv.sseBody = [
        'event: message_start',
        'data: {"type":"message_start","message":{"usage":{"input_tokens":25,"cache_read_input_tokens":10,"cache_creation_input_tokens":5}}}',
        '',
        'event: content_block_start',
        'data: {"type":"content_block_start","index":0,"content_block":{"type":"thinking"}}',
        '',
        'event: content_block_delta',
        'data: {"type":"content_block_delta","index":0,"delta":{"type":"thinking_delta","thinking":"想一想"}}',
        '',
        'event: content_block_start',
        'data: {"type":"content_block_start","index":1,"content_block":{"type":"text","text":""}}',
        '',
        'event: content_block_delta',
        'data: {"type":"content_block_delta","index":1,"delta":{"type":"text_delta","text":"你好，"}}',
        '',
        'event: content_block_delta',
        'data: {"type":"content_block_delta","index":1,"delta":{"type":"text_delta","text":"世界"}}',
        '',
        'event: content_block_start',
        'data: {"type":"content_block_start","index":2,"content_block":{"type":"tool_use","id":"toolu_1","name":"Read"}}',
        '',
        'event: content_block_delta',
        'data: {"type":"content_block_delta","index":2,"delta":{"type":"input_json_delta","partial_json":"{\\"file_"}}',
        '',
        'event: content_block_delta',
        'data: {"type":"content_block_delta","index":2,"delta":{"type":"input_json_delta","partial_json":"path\\":\\"a.txt\\"}"}}',
        '',
        'event: content_block_stop',
        'data: {"type":"content_block_stop","index":2}',
        '',
        'event: message_delta',
        'data: {"type":"message_delta","delta":{"stop_reason":"tool_use"},"usage":{"output_tokens":42}}',
        '',
        'event: message_stop',
        'data: {"type":"message_stop"}',
        '',
      ].join('\n');
      final p = AnthropicProvider(apiKey: 'k', baseUrl: srv.baseUrl);
      final r = await runProvider(p, tools: [
        const ToolSpec(name: 'Read', description: 'read', inputSchema: {'type': 'object'}, risk: Risk.readOnly)
      ]);
      expect(r.error, isNull);
      expect(r.text, '你好，世界');
      expect(r.events.whereType<ThinkingDelta>().map((e) => e.thinking).join(), '想一想');
      expect(r.calls.single.id, 'toolu_1');
      expect(r.calls.single.name, 'Read');
      expect(r.calls.single.input, {'file_path': 'a.txt'});
      final toolDeltas = r.events.whereType<ToolCallDelta>().toList();
      expect(toolDeltas.length, 2);
      expect(toolDeltas.every((d) => d.id == 'toolu_1' && d.name == 'Read' && d.index == 2), isTrue);
      expect(toolDeltas.map((d) => d.argumentsDelta).join(), '{"file_path":"a.txt"}');
      expect(r.usage!.inputTokens, 25);
      expect(r.usage!.cacheReadTokens, 10);
      expect(r.usage!.cacheWriteTokens, 5);
      expect(r.usage!.outputTokens, 42);

      final req = srv.requests.single;
      expect(req.path, '/v1/messages');
      expect(req.body['stream'], true);
      expect(req.body['system'], isA<List>());
      expect((req.body['system'] as List).first['cache_control'], {'type': 'ephemeral'});
      expect((req.body['tools'] as List).first['input_schema'], isNotNull);
    });

    test('401 → AuthError 且不重试', () async {
      srv.status = 401;
      srv.errorBody = '{"error":{"type":"authentication_error","message":"invalid x-api-key"}}';
      final p = AnthropicProvider(apiKey: 'bad', baseUrl: srv.baseUrl);
      final r = await runProvider(p);
      expect(r.error, isA<AuthError>());
      expect(r.error!.userMessage(), contains('API Key'));
      expect(srv.hits, 1);
    });

    test('429 → RateLimitedError 带 retryAfter', () async {
      srv.status = 429;
      srv.responseHeaders['retry-after'] = '7';
      srv.errorBody = '{"error":{"type":"rate_limit_error","message":"slow down"}}';
      final p = AnthropicProvider(apiKey: 'k', baseUrl: srv.baseUrl);
      final r = await runProvider(p);
      expect(r.error, isA<RateLimitedError>());
      expect((r.error as RateLimitedError).retryAfter, const Duration(seconds: 7));
    });

    test('400 上下文超限 → ContextOverflowError；500 → 可重试 ProviderError', () async {
      srv.status = 400;
      srv.errorBody = '{"error":{"type":"invalid_request_error","message":"prompt is too long: 250000 tokens > 200000 maximum"}}';
      var r = await runProvider(AnthropicProvider(apiKey: 'k', baseUrl: srv.baseUrl));
      expect(r.error, isA<ContextOverflowError>());

      srv.status = 503;
      srv.errorBody = '{"error":{"type":"overloaded_error","message":"overloaded"}}';
      r = await runProvider(AnthropicProvider(apiKey: 'k', baseUrl: srv.baseUrl));
      expect(r.error, isA<ProviderError>());
      expect((r.error as ProviderError).retryable, isTrue);
    });

    test('消息转换：tool 结果并入 user、连续同角色合并、跳过 system 与 thinking', () {
      final msgs = [
        Message(Role.system, [TextBlock('s')]),
        Message.user('q'),
        Message(Role.assistant, [
          ThinkingBlock('t'),
          TextBlock('a'),
          ToolUseBlock(id: 'x', name: 'Read', input: {'file_path': 'f'}),
        ]),
        Message(Role.tool, [ToolResultBlock(toolUseId: 'x', content: 'data', isError: true)]),
        Message.user('next'),
      ];
      final out = AnthropicProvider.toAnthropicMessages(msgs);
      expect(out.length, 3);
      expect(out.map((m) => m['role']).toList(), ['user', 'assistant', 'user']);
      expect((out[1]['content'] as List).length, 2); // thinking 被跳过：只剩 text + tool_use
      expect((out[1]['content'] as List).first['type'], 'text');
      final lastBlocks = out[2]['content'] as List;
      expect(lastBlocks.map((b) => b['type']).toList(), ['tool_result', 'text']);
      expect(lastBlocks[0]['is_error'], true);
    });

    test('流中 error 事件映射', () async {
      srv.sseBody = 'event: error\ndata: {"type":"error","error":{"type":"overloaded_error","message":"busy"}}\n\n';
      final r = await runProvider(AnthropicProvider(apiKey: 'k', baseUrl: srv.baseUrl));
      expect(r.error, isA<RateLimitedError>());
    });
  });

  group('OpenAI Responses provider', () {
    late FakeServer srv;
    setUp(() async => srv = await FakeServer.start());
    tearDown(() async => srv.close());

    test('文本、推理摘要、function_call 与 usage', () async {
      srv.sseBody = [
        'event: response.reasoning_summary_text.delta',
        'data: {"type":"response.reasoning_summary_text.delta","delta":"思考"}',
        '',
        'event: response.output_text.delta',
        'data: {"type":"response.output_text.delta","delta":"结果"}',
        '',
        'event: response.output_item.added',
        'data: {"type":"response.output_item.added","item":{"type":"function_call","id":"fc_1","call_id":"call_9","name":"Bash"}}',
        '',
        'event: response.function_call_arguments.delta',
        'data: {"type":"response.function_call_arguments.delta","item_id":"fc_1","delta":"{\\"command\\":\\"echo"}',
        '',
        'event: response.function_call_arguments.delta',
        'data: {"type":"response.function_call_arguments.delta","item_id":"fc_1","delta":" hi\\"}"}',
        '',
        'event: response.output_item.done',
        'data: {"type":"response.output_item.done","item":{"type":"function_call","id":"fc_1","call_id":"call_9","name":"Bash","arguments":"{\\"command\\":\\"echo hi\\"}"}}',
        '',
        'event: response.completed',
        'data: {"type":"response.completed","response":{"usage":{"input_tokens":30,"output_tokens":12,"input_tokens_details":{"cached_tokens":10}}}}',
        '',
      ].join('\n');
      final p = OpenAiResponsesProvider(apiKey: 'k', baseUrl: srv.baseUrl);
      final r = await runProvider(p, messages: [
        Message.user('q'),
        Message(Role.assistant, [
          TextBlock('a'),
          ToolUseBlock(id: 'c1', name: 'Read', input: {'file_path': 'f'})
        ]),
        Message(Role.tool, [ToolResultBlock(toolUseId: 'c1', content: 'ok')]),
      ], tools: const [ToolSpec(name: 'Bash', description: 'd', inputSchema: {'type': 'object'}, risk: Risk.exec)]);
      expect(r.error, isNull);
      expect(r.text, '结果');
      expect(r.events.whereType<ThinkingDelta>().single.thinking, '思考');
      expect(r.calls.single.id, 'call_9');
      expect(r.calls.single.input, {'command': 'echo hi'});
      final respDeltas = r.events.whereType<ToolCallDelta>().toList();
      expect(respDeltas.length, 2);
      expect(respDeltas.every((d) => d.id == 'call_9' && d.name == 'Bash'), isTrue);
      expect(respDeltas.map((d) => d.argumentsDelta).join(), '{"command":"echo hi"}');
      expect(r.usage!.inputTokens, 20);
      expect(r.usage!.cacheReadTokens, 10);
      expect(r.usage!.outputTokens, 12);
      final req = srv.requests.single;
      expect(req.path, '/responses');
      expect(req.body['instructions'], 'sys');
      final input = req.body['input'] as List;
      expect(input.map((e) => e['type'] ?? e['role']).toList(), ['user', 'assistant', 'function_call', 'function_call_output']);
      expect(req.body['tools'], [
        {'type': 'function', 'name': 'Bash', 'description': 'd', 'parameters': {'type': 'object'}}
      ]);
    });

    test('response.failed → 错误映射', () async {
      srv.sseBody = 'event: response.failed\ndata: {"type":"response.failed","response":{"error":{"code":"context_length_exceeded","message":"too long"}}}\n\n';
      final r = await runProvider(OpenAiResponsesProvider(apiKey: 'k', baseUrl: srv.baseUrl));
      expect(r.error, isA<ContextOverflowError>());
    });
  });

  group('OpenAI Chat Completions provider', () {
    late FakeServer srv;
    setUp(() async => srv = await FakeServer.start());
    tearDown(() async => srv.close());

    test('分片 tool_calls 累加、内容与 usage', () async {
      srv.sseBody = [
        'data: {"choices":[{"delta":{"content":"先看"}}]}',
        '',
        'data: {"choices":[{"delta":{"reasoning_content":"嗯","tool_calls":[{"index":0,"id":"call_a","type":"function","function":{"name":"Read","arguments":"{\\"file_"}}]}}]}',
        '',
        'data: {"choices":[{"delta":{"tool_calls":[{"index":0,"function":{"arguments":"path\\":\\"x.dart\\"}"}}]}}]}',
        '',
        'data: {"choices":[{"delta":{},"finish_reason":"tool_calls"}]}',
        '',
        'data: {"choices":[],"usage":{"prompt_tokens":40,"completion_tokens":9,"prompt_tokens_details":{"cached_tokens":15}}}',
        '',
        'data: [DONE]',
        '',
      ].join('\n');
      final p = OpenAiChatProvider(apiKey: 'k', baseUrl: srv.baseUrl);
      final r = await runProvider(p, tools: const [
        ToolSpec(name: 'Read', description: 'd', inputSchema: {'type': 'object'}, risk: Risk.readOnly)
      ]);
      expect(r.error, isNull);
      expect(r.text, '先看');
      expect(r.events.whereType<ThinkingDelta>().single.thinking, '嗯');
      expect(r.calls.single.id, 'call_a');
      expect(r.calls.single.input, {'file_path': 'x.dart'});
      // 工具参数增量实时流出（与文本一样流式）
      final deltas = r.events.whereType<ToolCallDelta>().toList();
      expect(deltas.length, 2);
      expect(deltas.every((d) => d.id == 'call_a' && d.name == 'Read' && d.index == 0), isTrue);
      expect(deltas.map((d) => d.argumentsDelta).join(), '{"file_path":"x.dart"}');
      expect(r.usage!.inputTokens, 25);
      expect(r.usage!.cacheReadTokens, 15);
      expect(r.usage!.outputTokens, 9);
      final req = srv.requests.single;
      expect(req.path, '/chat/completions');
      expect(req.body['stream_options'], {'include_usage': true});
      expect((req.body['messages'] as List).first['role'], 'system');
    });

    test('消息转换带 tool_calls 与 tool 结果', () {
      final out = OpenAiChatProvider.toChatMessages('sys', [
        Message.user('q'),
        Message(Role.assistant, [ToolUseBlock(id: 'c1', name: 'Read', input: {'file_path': 'f'})]),
        Message(Role.tool, [ToolResultBlock(toolUseId: 'c1', content: 'data')]),
      ]);
      expect(out[0], {'role': 'system', 'content': 'sys'});
      expect(out[2]['tool_calls'][0]['function']['name'], 'Read');
      expect(out[3], {'role': 'tool', 'tool_call_id': 'c1', 'content': 'data'});
    });

    test('HTTP 500 可重试', () async {
      srv.status = 500;
      srv.errorBody = '{"error":{"message":"internal"}}';
      final r = await runProvider(OpenAiChatProvider(apiKey: 'k', baseUrl: srv.baseUrl));
      expect(r.error, isA<ProviderError>());
      expect((r.error as ProviderError).retryable, isTrue);
    });
  });

  group('SSE 解析器', () {
    test('跨 chunk、多行 data、注释与 CRLF', () async {
      final chunks = [
        ': comment\r\n',
        'event: foo\r',
        '\n',
        'data: line1\n',
        'data: line2\n\n',
        'data: tail',
      ];
      final events = await parseSse(Stream.fromIterable(chunks.map(utf8.encode))).toList();
      expect(events.length, 2);
      expect(events[0].event, 'foo');
      expect(events[0].data, 'line1\nline2');
      expect(events[1].data, 'tail');
    });
  });

  group('createProvider 与密钥解析', () {
    test('mock 与缺少配置时的错误', () {
      expect(createProvider(type: 'mock').name, 'mock');
      expect(() => createProvider(type: 'openai-compatible'), throwsA(isA<ConfigError>()));
      setEnvLookup((n) => n == 'ANTHROPIC_API_KEY' ? 'secret' : null);
      expect(resolveApiKey('anthropic'), 'secret');
      setEnvLookup(null);
      expect(createProvider(type: 'anthropic', apiKey: 'k').name, 'anthropic');
      expect(() => createProvider(type: 'unknown'), throwsA(isA<ConfigError>()));
    });
  });

  group('cost 计算', () {
    test('按价目表计算费用', () {
      const caps = ProviderCapabilities(inputPricePerMTok: 3, outputPricePerMTok: 15, cacheReadPricePerMTok: 0.3);
      final cost = caps.costOf(const TokenUsage(inputTokens: 1000000, outputTokens: 1000000, cacheReadTokens: 1000000));
      expect(cost, closeTo(18.3, 1e-9));
    });
  });
}
