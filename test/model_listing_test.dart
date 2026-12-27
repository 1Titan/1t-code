import 'dart:convert';
import 'dart:io';

import 'package:one_t_code/one_t_code.dart';
import 'package:test/test.dart';

class _NoListingProvider implements ModelProvider {
  @override
  String get name => 'nolist';
  @override
  ProviderCapabilities capabilities(String model) => const ProviderCapabilities();
  @override
  Stream<ModelEvent> stream(ModelRequest request) => const Stream.empty();
}

void main() {
  test('OpenAI 兼容端点：/models 获取模型，404 时回退 /v1/models，并带 Bearer Key', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final paths = <String>[];
    String? auth;
    server.listen((req) async {
      paths.add(req.uri.path);
      auth = req.headers.value('authorization');
      req.response.headers.contentType = ContentType.json;
      if (req.uri.path == '/models') {
        req.response.statusCode = 404;
        req.response.write('{"error":{"message":"not found"}}');
      } else if (req.uri.path == '/v1/models') {
        req.response.write(jsonEncode({
          'data': [
            {'id': 'qwen-max', 'owned_by': 'ali'},
            {'id': 'deepseek-chat', 'owned_by': 'deepseek'},
            {'id': 'qwen-max', 'owned_by': 'dup'},
            {'id': ''},
          ]
        }));
      }
      await req.response.close();
    });
    try {
      final provider = OpenAiChatProvider(apiKey: 'sk-test', baseUrl: 'http://127.0.0.1:${server.port}');
      final models = await listModelsForProvider(provider);
      expect(models.map((m) => m.id).toList(), ['deepseek-chat', 'qwen-max']);
      expect(models.first.label, 'deepseek-chat');
      expect(paths, ['/models', '/v1/models']);
      expect(auth, 'Bearer sk-test');
    } finally {
      await server.close(force: true);
    }
  });

  test('Anthropic 端点：分页拉取 /v1/models 并解析 display_name', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final queries = <Map<String, String>>[];
    String? keyHeader;
    String? versionHeader;
    server.listen((req) async {
      queries.add(req.uri.queryParameters);
      keyHeader = req.headers.value('x-api-key');
      versionHeader = req.headers.value('anthropic-version');
      req.response.headers.contentType = ContentType.json;
      if ((req.uri.queryParameters['after_id'] ?? '').isEmpty) {
        req.response.write(jsonEncode({
          'data': [
            {'id': 'claude-sonnet-4-5', 'display_name': 'Claude Sonnet 4.5', 'created_at': '2025-01-01T00:00:00Z'},
          ],
          'has_more': true,
          'last_id': 'claude-sonnet-4-5',
        }));
      } else {
        req.response.write(jsonEncode({
          'data': [
            {'id': 'claude-opus-4-1', 'display_name': 'Claude Opus 4.1'},
          ],
          'has_more': false,
        }));
      }
      await req.response.close();
    });
    try {
      final provider = AnthropicProvider(apiKey: 'ak-test', baseUrl: 'http://127.0.0.1:${server.port}');
      final models = await listModelsForProvider(provider);
      expect(models.map((m) => m.id).toList(), ['claude-opus-4-1', 'claude-sonnet-4-5']);
      expect(models.last.displayName, 'Claude Sonnet 4.5');
      expect(models.last.label, contains('Claude Sonnet 4.5'));
      expect(queries.length, 2);
      expect(queries.first['limit'], '1000');
      expect(queries.last['after_id'], 'claude-sonnet-4-5');
      expect(keyHeader, 'ak-test');
      expect(versionHeader, '2023-06-01');
    } finally {
      await server.close(force: true);
    }
  });

  test('OpenAI Responses 端点：/models 获取模型，鉴权失败映射为 AuthError', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      req.response.headers.contentType = ContentType.json;
      if (req.headers.value('authorization') == 'Bearer good') {
        req.response.write(jsonEncode({
          'data': [
            {'id': 'gpt-5-codex', 'created': 1700000000},
          ]
        }));
      } else {
        req.response.statusCode = 401;
        req.response.write('{"error":{"message":"invalid api key"}}');
      }
      await req.response.close();
    });
    try {
      final ok = OpenAiResponsesProvider(apiKey: 'good', baseUrl: 'http://127.0.0.1:${server.port}/v1');
      final models = await listModelsForProvider(ok);
      expect(models.single.id, 'gpt-5-codex');
      expect(models.single.createdAt, isNotNull);

      final bad = OpenAiResponsesProvider(apiKey: 'bad', baseUrl: 'http://127.0.0.1:${server.port}/v1');
      await expectLater(listModelsForProvider(bad), throwsA(isA<AuthError>()));
    } finally {
      await server.close(force: true);
    }
  });

  test('MockProvider 提供演示模型列表，OverriddenProvider 透传，不支持的 provider 报错', () async {
    final mock = MockProvider(const []);
    final models = await listModelsForProvider(mock);
    expect(models.map((m) => m.id), ['mock-1', 'mock-2', 'mock-3']);

    final wrapped = OverriddenProvider(mock, const {});
    expect((await listModelsForProvider(wrapped)).length, 3);

    await expectLater(listModelsForProvider(_NoListingProvider()), throwsA(isA<ProviderError>()));
  });

  test('模型选择器界面渲染：当前模型标记与选中高亮', () {
    I18n.setOverride('zh');
    addTearDown(() => I18n.setOverride(null));
    final screen = Screen(cols: 80, rows: 20);
    drawModelPicker(
      screen,
      cols: 80,
      rows: 20,
      models: const [
        ModelInfo(id: 'claude-opus-4-1', displayName: 'Claude Opus 4.1'),
        ModelInfo(id: 'claude-sonnet-4-5'),
      ],
      current: 'claude-sonnet-4-5',
      selected: 0,
      top: 0,
      theme: Theme.noColor,
    );
    final text = screen.lines.join('\n');
    expect(text, contains('选择模型'));
    expect(text, contains('claude-opus-4-1'));
    expect(text, contains('Claude Opus 4.1'));
    expect(text, contains('claude-sonnet-4-5'));
    expect(text, contains('（当前）'));
    expect(text, contains('▸ 1.'));
  });
}
