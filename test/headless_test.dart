import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:one_t_code/one_t_code.dart';
import 'package:test/test.dart';

class Captured {
  final IOSink sink;
  final Future<String> text;
  Captured(this.sink, this.text);
}

Captured capture() {
  final c = StreamController<List<int>>();
  final io = IOSink(c.sink);
  final text = c.stream.transform(utf8.decoder).join();
  return Captured(io, text);
}

Future<String> finish(Captured cap, StreamController<List<int>> c) async {
  await cap.sink.flush();
  await cap.sink.close();
  await c.close();
  return await cap.text;
}

void main() {
  late Directory tmp;
  late Directory dataHome;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('1t_headless_');
    dataHome = await Directory.systemTemp.createTemp('1t_headless_home_');
    // 隔离数据目录，避免会话写进用户真实的 ~/.1t
    setDataHomeOverride(dataHome.path);
  });
  tearDown(() async {
    setDataHomeOverride(null);
    for (final d in [tmp, dataHome]) {
      try {
        await d.delete(recursive: true);
      } on FileSystemException {
        // ignore
      }
    }
  });

  Future<({HeadlessResult result, String out, String err})> exec({
    required String prompt,
    List<MockTurn>? script,
    String format = 'text',
    PermissionMode? mode,
  }) async {
    final outC = StreamController<List<int>>();
    final errC = StreamController<List<int>>();
    final outSink = IOSink(outC.sink);
    final errSink = IOSink(errC.sink);
    final outF = outC.stream.transform(utf8.decoder).join();
    final errF = errC.stream.transform(utf8.decoder).join();
    final settings = Settings(provider: 'mock', model: 'mock-1', maxTurns: 10);
    final result = await runHeadless(
      cwd: tmp.path,
      prompt: prompt,
      outputFormat: format,
      mode: mode,
      settings: settings,
      mock: MockProvider(script ?? [MockTurn(text: '收到：$prompt')]),
      out: outSink,
      err: errSink,
      loadMcp: false,
    );
    await outSink.flush();
    await outSink.close();
    await errSink.flush();
    await errSink.close();
    await outC.close();
    await errC.close();
    return (result: result, out: await outF, err: await errF);
  }

  test('text 输出：结果写到 stdout，摘要写到 stderr', () async {
    final r = await exec(prompt: '你好');
    expect(r.result.exitCode, 0);
    expect(r.out.trim(), '收到：你好');
    expect(r.err, contains('会话'));
    expect(r.result.sessionId, isNotEmpty);
  });

  test('json 输出包含 result、usage 与事件列表', () async {
    final r = await exec(prompt: '统计', format: 'json', script: [
      const MockTurn(text: '统计结果 42', inputTokens: 11, outputTokens: 7),
    ]);
    final j = jsonDecode(r.out.trim()) as Map<String, dynamic>;
    expect(j['result'], '统计结果 42');
    expect(j['is_error'], false);
    expect(j['session_id'], r.result.sessionId);
    expect(j['usage']['input_tokens'], 11);
    expect(j['usage']['output_tokens'], 7);
    expect((j['events'] as List).map((e) => e['type']), contains('turn_completed'));
  });

  test('stream-json 每行一个事件', () async {
    final r = await exec(prompt: 'hi', format: 'stream-json');
    final lines = r.out.trim().split('\n');
    expect(lines.length, greaterThan(3));
    final types = <String>[];
    for (final l in lines) {
      final j = jsonDecode(l) as Map<String, dynamic>;
      types.add(j['type'] as String);
      expect(j['seq'], isA<int>());
    }
    expect(types, containsAllInOrder(['session_started', 'user_message', 'assistant_delta', 'assistant_message', 'turn_completed']));
  });

  test('非交互模式下需要审批的工具被拒绝，错误回传模型', () async {
    final r = await exec(prompt: '写文件', script: [
      MockTurn(toolCalls: [
        (id: 'c1', name: 'Write', input: {'file_path': 'x.txt', 'content': 'data'})
      ]),
      const MockTurn(text: '没有权限写入'),
    ]);
    expect(File('${tmp.path}/x.txt').existsSync(), isFalse);
    expect(r.result.text, contains('没有权限写入'));
    expect(r.err, contains('Write'));
    final jsonRun = await exec(prompt: '写文件2', format: 'json', script: [
      MockTurn(toolCalls: [
        (id: 'c1', name: 'Write', input: {'file_path': 'y.txt', 'content': 'data'})
      ]),
      const MockTurn(text: '被拒绝'),
    ]);
    final j = jsonDecode(jsonRun.out.trim()) as Map<String, dynamic>;
    expect(j['permission_denied'], true);
  });

  test('acceptEdits 模式下工作区写入自动放行', () async {
    final r = await exec(prompt: '写文件', mode: PermissionMode.acceptEdits, script: [
      MockTurn(toolCalls: [
        (id: 'c1', name: 'Write', input: {'file_path': 'ok.txt', 'content': 'written'})
      ]),
      const MockTurn(text: '已写入'),
    ]);
    expect(File('${tmp.path}/ok.txt').readAsStringSync(), 'written');
    expect(r.result.text, contains('已写入'));
  });

  test('模型错误时退出码为 1', () async {
    final r = await exec(prompt: 'hi', script: [const MockTurn(error: AuthError('bad key'))]);
    expect(r.result.exitCode, 1);
    expect(r.err, contains('API Key'));
    expect(r.result.error, contains('API Key'));
  });

  test('resume 继续历史会话并保留上下文', () async {
    final first = await exec(prompt: '第一句话');
    final outC = StreamController<List<int>>();
    final errC = StreamController<List<int>>();
    final outSink = IOSink(outC.sink);
    final errSink = IOSink(errC.sink);
    final outF = outC.stream.transform(utf8.decoder).join();
    final errF = errC.stream.transform(utf8.decoder).join();
    final mock = MockProvider([
      const MockTurn(text: '第二轮回复'),
      // 每轮任务结束后的记忆更新（草稿 + 校对）
      const MockTurn(text: '# 项目记忆\n- 第二轮对话'),
      const MockTurn(text: '# 项目记忆\n- 第二轮对话'),
    ]);
    final second = await runHeadless(
      cwd: tmp.path,
      prompt: '第二句话',
      outputFormat: 'json',
      settings: Settings(provider: 'mock', model: 'mock-1'),
      mock: mock,
      resume: first.result.sessionId,
      out: outSink,
      err: errSink,
      loadMcp: false,
    );
    await outSink.flush();
    await outSink.close();
    await errSink.flush();
    await errSink.close();
    await outC.close();
    await errC.close();
    final out = await outF;
    await errF;
    expect(second.sessionId, first.result.sessionId);
    // 第二轮主请求应包含第一轮的对话历史（后续还可能有记忆更新请求）
    final mainReq = mock.requests.firstWhere((r) => r.messages.last.plainText == '第二句话');
    expect(mainReq.messages.any((m) => m.plainText.contains('第一句话')), isTrue);
    expect((jsonDecode(out.trim()) as Map)['result'], '第二轮回复');
  });
}
