import 'package:one_t_engine/one_t_engine.dart';
import 'package:test/test.dart';

import 'helpers.dart';

/// 1x1 透明 PNG。
const pngBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

class _ImageTool extends BaseTool {
  final ImageAttachment image;
  _ImageTool(this.image);

  @override
  ToolSpec get spec => const ToolSpec(
        name: 'ppt',
        description: '渲染幻灯片为图片',
        inputSchema: {
          'type': 'object',
          'properties': {},
        },
        risk: Risk.readOnly,
      );

  @override
  Future<ToolResult> run(Map<String, dynamic> input, ToolContext ctx) async =>
      ToolResult('slide 1: 标题', images: [image]);
}

void main() {
  final image = const ImageAttachment(mediaType: 'image/png', base64: pngBase64);

  test('工具结果图片进入下一次模型请求（核心 message 层）', () async {
    final h = await EngineHarness.create([
      MockTurn(toolCalls: [
        (id: 'c1', name: 'ppt', input: {'file': 'a.pptx'})
      ]),
      const MockTurn(text: '看到幻灯片了'),
    ]);
    h.tools.register(_ImageTool(image));

    await h.engine.submit('渲染并查看');

    // 事件里带 images
    final tr = h.events.firstWhere((e) => e.type == EventTypes.toolResult);
    final eventImages = (tr.data['images'] as List?)?.cast<Map>() ?? const [];
    expect(eventImages.length, 1);
    expect(eventImages.single['media_type'], 'image/png');
    expect(eventImages.single['data'], pngBase64);

    // 第二次请求：tool 结果消息之后紧跟 user 图片消息
    expect(h.provider.requests.length, 2);
    final messages = h.provider.requests[1].messages;
    final lastToolIndex = messages.lastIndexWhere((m) => m.role == Role.tool);
    expect(lastToolIndex, greaterThanOrEqualTo(0));
    expect(messages[lastToolIndex].blocks.single, isA<ToolResultBlock>());
    final imgMsg = messages[lastToolIndex + 1];
    expect(imgMsg.role, Role.user);
    final block = imgMsg.blocks.single;
    expect(block, isA<ImageBlock>());
    expect((block as ImageBlock).mediaType, 'image/png');
    expect(block.base64, pngBase64);

    // 会话状态里同样保留图片消息
    final stateImg = h.engine.state.messages.where(
      (m) => m.role == Role.user && m.blocks.any((b) => b is ImageBlock),
    );
    expect(stateImg, hasLength(1));

    // 事件重放得到一致的图片消息
    final replayed = replayEvents(SessionState(sessionId: 's', cwd: h.dir.path, model: 'mock-1', providerName: 'mock'), h.events);
    expect(
      replayed.messages.any((m) => m.blocks.any((b) => b is ImageBlock && b.base64 == pngBase64)),
      isTrue,
    );

    await h.dispose();
  });

  test('Anthropic：tool_result 后紧跟 image 块', () async {
    final h = await EngineHarness.create([
      MockTurn(toolCalls: [
        (id: 'c1', name: 'ppt', input: {'file': 'a.pptx'})
      ]),
      const MockTurn(text: '好的'),
    ]);
    h.tools.register(_ImageTool(image));
    await h.engine.submit('渲染');
    final converted = AnthropicProvider.toAnthropicMessages(h.provider.requests[1].messages);
    final lastUser = converted.last;
    expect(lastUser['role'], 'user');
    final content = (lastUser['content'] as List).cast<Map<String, dynamic>>();
    final toolIdx = content.indexWhere((b) => b['type'] == 'tool_result');
    expect(toolIdx, greaterThanOrEqualTo(0));
    final after = content.sublist(toolIdx + 1);
    final img = after.firstWhere((b) => b['type'] == 'image');
    expect(img['source'], {'type': 'base64', 'media_type': 'image/png', 'data': pngBase64});
    await h.dispose();
  });

  test('OpenAI Chat：role:tool 后紧跟 role:user 的 image_url', () async {
    final h = await EngineHarness.create([
      MockTurn(toolCalls: [
        (id: 'c1', name: 'ppt', input: {'file': 'a.pptx'})
      ]),
      const MockTurn(text: '好的'),
    ]);
    h.tools.register(_ImageTool(image));
    await h.engine.submit('渲染');
    final converted = OpenAiChatProvider.toChatMessages('', h.provider.requests[1].messages);
    final toolIdx = converted.lastIndexWhere((m) => m['role'] == 'tool');
    expect(toolIdx, greaterThanOrEqualTo(0));
    expect(converted[toolIdx]['tool_call_id'], 'c1');
    final userMsg = converted[toolIdx + 1];
    expect(userMsg['role'], 'user');
    final parts = (userMsg['content'] as List).cast<Map<String, dynamic>>();
    expect(parts.single['type'], 'image_url');
    expect((parts.single['image_url'] as Map)['url'], 'data:image/png;base64,$pngBase64');
    await h.dispose();
  });

  test('OpenAI Responses：function_call_output 后出现 input_image', () async {
    final h = await EngineHarness.create([
      MockTurn(toolCalls: [
        (id: 'c1', name: 'ppt', input: {'file': 'a.pptx'})
      ]),
      const MockTurn(text: '好的'),
    ]);
    h.tools.register(_ImageTool(image));
    await h.engine.submit('渲染');
    final items = OpenAiResponsesProvider.toInputItems(h.provider.requests[1].messages);
    final outIdx = items.indexWhere((i) => i['type'] == 'function_call_output');
    expect(outIdx, greaterThanOrEqualTo(0));
    expect(
      items.sublist(outIdx + 1).any((i) =>
          i['role'] == 'user' &&
          (i['content'] as List).any((c) => c['type'] == 'input_image' && c['image_url'] == 'data:image/png;base64,$pngBase64')),
      isTrue,
    );
    await h.dispose();
  });

  test('普通 ToolResult 不产生 images 字段与图片消息', () async {
    final h = await EngineHarness.create([
      MockTurn(toolCalls: [
        (id: 'c1', name: 'ppt', input: {})
      ]),
      const MockTurn(text: '完成'),
    ]);
    h.tools.register(_NoImageTool());
    await h.engine.submit('无图');
    final tr = h.events.firstWhere((e) => e.type == EventTypes.toolResult);
    expect(tr.data.containsKey('images'), isFalse);
    expect(h.provider.requests[1].messages.where((m) => m.blocks.any((b) => b is ImageBlock)), isEmpty);
    await h.dispose();
  });
}

class _NoImageTool extends BaseTool {
  @override
  ToolSpec get spec => const ToolSpec(
        name: 'ppt',
        description: '仅文本',
        inputSchema: {'type': 'object', 'properties': {}},
        risk: Risk.readOnly,
      );

  @override
  Future<ToolResult> run(Map<String, dynamic> input, ToolContext ctx) async => const ToolResult('只有文本');
}
