import 'dart:async';

import '../core/errors.dart';
import '../core/models.dart';
import 'model_listing.dart';

/// 可编排的模型响应（测试与 headless 演示用）。
class MockTurn {
  final String? text;
  final String? thinking;
  final List<({String id, String name, Map<String, dynamic> input})> toolCalls;
  final HarnessError? error;
  final int inputTokens;
  final int outputTokens;
  const MockTurn({
    this.text,
    this.thinking,
    this.toolCalls = const [],
    this.error,
    this.inputTokens = 100,
    this.outputTokens = 50,
  });
}

/// 按队列返回预设响应的 provider；记录每次收到的请求。
class MockProvider implements ModelProvider, ModelLister {
  final List<MockTurn> script;
  final List<ModelRequest> requests = [];
  int _cursor = 0;

  MockProvider(this.script);

  @override
  String get name => 'mock';

  @override
  ProviderCapabilities capabilities(String model) => const ProviderCapabilities(
        contextWindow: 100000,
        maxOutputTokens: 4096,
      );

  @override
  Future<List<ModelInfo>> listModels() async => const [
        ModelInfo(id: 'mock-1', displayName: 'Mock 演示模型 1'),
        ModelInfo(id: 'mock-2', displayName: 'Mock 演示模型 2'),
        ModelInfo(id: 'mock-3', displayName: 'Mock 演示模型 3'),
      ];

  ModelRequest get lastRequest => requests.last;

  @override
  Stream<ModelEvent> stream(ModelRequest request) async* {
    requests.add(request);
    final turn = _cursor < script.length ? script[_cursor++] : const MockTurn(text: '(mock: script exhausted)');
    if (turn.thinking != null) {
      for (final chunk in _chunks(turn.thinking!)) {
        yield ThinkingDelta(chunk);
      }
    }
    if (turn.error != null) {
      yield ModelErrorEvent(turn.error!);
      return;
    }
    if (turn.text != null) {
      for (final chunk in _chunks(turn.text!)) {
        yield TextDelta(chunk);
      }
    }
    for (final c in turn.toolCalls) {
      yield ToolCallEvent(c.id, c.name, c.input);
    }
    yield UsageEvent(TokenUsage(inputTokens: turn.inputTokens, outputTokens: turn.outputTokens));
    yield DoneEvent(turn.toolCalls.isNotEmpty ? 'tool_use' : 'end_turn');
  }

  List<String> _chunks(String s) {
    if (s.isEmpty) return const [];
    final out = <String>[];
    const size = 40;
    for (var i = 0; i < s.length; i += size) {
      out.add(s.substring(i, i + size > s.length ? s.length : i + size));
    }
    return out;
  }
}

/// 演示模式 provider：无脚本，回显用户最后一条消息，便于首次启动时体验 TUI。
class EchoMockProvider implements ModelProvider, ModelLister {
  @override
  String get name => 'mock';
  @override
  ProviderCapabilities capabilities(String model) => const ProviderCapabilities(
        contextWindow: 100000,
        maxOutputTokens: 4096,
      );
  @override
  Future<List<ModelInfo>> listModels() async => const [
        ModelInfo(id: 'mock-1', displayName: 'Mock 演示模型 1'),
        ModelInfo(id: 'mock-2', displayName: 'Mock 演示模型 2'),
        ModelInfo(id: 'mock-3', displayName: 'Mock 演示模型 3'),
      ];
  @override
  Stream<ModelEvent> stream(ModelRequest request) async* {
    final last = request.messages.lastWhere((m) => m.role == Role.user, orElse: () => Message.user(''));
    final text = last.plainText.trim();
    final reply = '（Mock 演示模式，未接入真实模型）收到：$text\n'
        '配置真实 provider 后可正常使用工具与多轮任务；运行 `1t doctor` 查看当前配置，编辑 ~/.1t-code/settings.json 或在无配置时重新启动进入配置向导。';
    for (var i = 0; i < reply.length; i += 30) {
      yield TextDelta(reply.substring(i, i + 30 > reply.length ? reply.length : i + 30));
    }
    yield const UsageEvent(TokenUsage(inputTokens: 20, outputTokens: 40));
    yield const DoneEvent('end_turn');
  }
}
