import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// 读取子进程输出的 JSON-RPC 消息队列。
class JsonRpcQueue {
  final List<Map<String, dynamic>> _all = [];
  final _controller = StreamController<Map<String, dynamic>>.broadcast();
  late final StreamSubscription<String> _sub;

  JsonRpcQueue(Stream<List<int>> stdout, StringBuffer stderrBuf) {
    _sub = stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen((l) {
      if (l.trim().isEmpty) return;
      try {
        final m = (jsonDecode(l) as Map).cast<String, dynamic>();
        _all.add(m);
        _controller.add(m);
      } on FormatException {
        // 忽略非 JSON 行
      }
    });
  }

  Future<Map<String, dynamic>> waitFor(bool Function(Map<String, dynamic>) test,
      {Duration timeout = const Duration(seconds: 60)}) async {
    for (final m in _all) {
      if (test(m)) return m;
    }
    return _controller.stream.firstWhere(test).timeout(timeout);
  }

  List<Map<String, dynamic>> get all => _all;

  Future<void> dispose() async {
    await _sub.cancel();
    await _controller.close();
  }
}

void main() {
  test('ACP 服务端：initialize → session/new → session/prompt → session/update', () async {
    final dir = await Directory.systemTemp.createTemp('1t_acp_');
    final proc = await Process.start(
      Platform.resolvedExecutable,
      ['run', 'bin/1t.dart', 'acp', '--cwd', dir.path],
      workingDirectory: Directory.current.path,
      environment: {
        ...Platform.environment,
        'ONE_T_HOME': '${dir.path}/home',
        'ONE_T_PROVIDER': 'mock',
        'ONE_T_MODEL': 'mock-1',
      },
    );
    final stderrBuf = StringBuffer();
    proc.stderr.transform(const Utf8Decoder(allowMalformed: true)).listen(stderrBuf.write);
    final q = JsonRpcQueue(proc.stdout, stderrBuf);

    proc.stdin.writeln(jsonEncode({
      'jsonrpc': '2.0',
      'id': 1,
      'method': 'initialize',
      'params': {
        'protocolVersion': 1,
        'clientCapabilities': <String, dynamic>{}
      }
    }));
    final init = await q.waitFor((m) => m['id'] == 1);
    expect(init['result']['protocolVersion'], 1);
    expect(init['result']['agentInfo']['name'], '1t-code');
    expect(init['result']['agentCapabilities'], isA<Map>());

    proc.stdin.writeln(jsonEncode({
      'jsonrpc': '2.0',
      'id': 2,
      'method': 'session/new',
      'params': {'cwd': dir.path, 'mcpServers': <dynamic>[]}
    }));
    final newSession = await q.waitFor((m) => m['id'] == 2);
    final sid = newSession['result']['sessionId'] as String;
    expect(sid, isNotEmpty);

    proc.stdin.writeln(jsonEncode({
      'jsonrpc': '2.0',
      'id': 3,
      'method': 'session/prompt',
      'params': {
        'sessionId': sid,
        'prompt': [
          {'type': 'text', 'text': '你好 ACP'}
        ]
      }
    }));
    final promptResp = await q.waitFor((m) => m['id'] == 3, timeout: const Duration(seconds: 30));
    expect(promptResp['result']['stopReason'], 'end_turn');
    final updates = q.all
        .where((m) => m['method'] == 'session/update')
        .map((m) => (m['params'] as Map).cast<String, dynamic>())
        .toList();
    final chunks = updates
        .where((u) => (u['update'] as Map)['sessionUpdate'] == 'agent_message_chunk')
        .map((u) => (u['update'] as Map)['content']['text'] as String? ?? '')
        .join();
    expect(chunks, contains('Mock 演示模式'));
    expect(chunks, contains('你好 ACP'));
    expect(updates.every((u) => u['sessionId'] == sid), isTrue);

    // 未知方法返回 -32601
    proc.stdin.writeln(jsonEncode({'jsonrpc': '2.0', 'id': 9, 'method': 'nope', 'params': <String, dynamic>{}}));
    final unknown = await q.waitFor((m) => m['id'] == 9, timeout: const Duration(seconds: 10));
    expect(unknown['error']['code'], -32601);

    // 未知会话返回错误
    proc.stdin.writeln(jsonEncode({
      'jsonrpc': '2.0',
      'id': 10,
      'method': 'session/prompt',
      'params': {'sessionId': 'nope', 'prompt': <dynamic>[]}
    }));
    final badSession = await q.waitFor((m) => m['id'] == 10);
    expect(badSession['error']['code'], -32002);

    await q.dispose();
    proc.kill();
    await proc.exitCode.timeout(const Duration(seconds: 10), onTimeout: () => -1);
    try {
      await dir.delete(recursive: true);
    } on FileSystemException {
      // ignore
    }
  }, timeout: const Timeout(Duration(seconds: 120)));
}
