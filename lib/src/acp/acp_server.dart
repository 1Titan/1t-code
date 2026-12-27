import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../app/bootstrap.dart';
import '../core/events.dart';
import '../core/version.dart';

/// Agent Client Protocol (ACP) 服务端：JSON-RPC 2.0 over stdio（按行分隔）。
/// 支持 initialize / session/new / session/prompt / session/cancel，并向客户端推送 session/update。
class AcpServer {
  final String defaultCwd;
  final Map<String, AppBundle> _sessions = {};
  final StreamController<Map<String, dynamic>> _out = StreamController.broadcast();

  AcpServer({required this.defaultCwd});

  IOSink get _sink => stdout;

  void _send(Map<String, dynamic> msg) => _out.add(msg);

  Future<void> sendError(dynamic id, int code, String message) =>
      Future.sync(() => _send({'jsonrpc': '2.0', 'id': id, 'error': {'code': code, 'message': message}}));

  Future<({int code, String? error})> run() async {
    final outSub = _out.stream.listen((m) => _sink.writeln(jsonEncode(m)));
    final exit = Completer<void>();
    late StreamSubscription<String> lineSub;
    lineSub = stdin.transform(utf8.decoder).transform(const LineSplitter()).listen((line) async {
      if (line.trim().isEmpty) return;
      Map<String, dynamic> msg;
      try {
        msg = (jsonDecode(line) as Map).cast<String, dynamic>();
      } on FormatException {
        return;
      }
      await _handle(msg, notify: _send);
    }, onDone: () {
      if (!exit.isCompleted) exit.complete();
    });
    await exit.future;
    await lineSub.cancel();
    for (final s in _sessions.values) {
      await s.dispose();
    }
    await outSub.cancel();
    await _out.close();
    return (code: 0, error: null);
  }

  Future<void> _handle(Map<String, dynamic> msg, {required void Function(Map<String, dynamic>) notify}) async {
    final id = msg['id'];
    final method = msg['method'] as String?;
    final params = (msg['params'] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};
    if (id == null) {
      if (method == 'session/cancel') {
        final sid = params['sessionId'] as String?;
        _sessions[sid]?.engine.cancel();
      }
      return;
    }
    try {
      switch (method) {
        case 'initialize':
          _send({
            'jsonrpc': '2.0',
            'id': id,
            'result': {
              'protocolVersion': 1,
              'agentCapabilities': {
                'loadSession': false,
                'promptCapabilities': {'image': false, 'audio': false, 'embeddedContext': false},
              },
              'agentInfo': {'name': '1t-code', 'version': appVersion},
              'authMethods': [],
            },
          });
        case 'session/new':
          final cwd = params['cwd'] as String? ?? defaultCwd;
          final bundle = await bootstrap(
            cwd: cwd,
            loadMcp: false,
            onStatus: (m) => stderr.writeln('[1t acp] $m'),
          );
          final sid = bundle.store.sessionId;
          _sessions[sid] = bundle;
          _send({'jsonrpc': '2.0', 'id': id, 'result': {'sessionId': sid}});
        case 'session/prompt':
          final sid = params['sessionId'] as String?;
          final bundle = _sessions[sid];
          if (bundle == null) {
            _send({
              'jsonrpc': '2.0',
              'id': id,
              'error': {'code': -32002, 'message': '未知会话：$sid'}
            });
            return;
          }
          final promptBlocks = (params['prompt'] as List?) ?? const [];
          final text = promptBlocks
              .whereType<Map>()
              .where((b) => b['type'] == 'text')
              .map((b) => b['text']?.toString() ?? '')
              .join('\n');
          final sub = bundle.engine.events.listen((e) {
            if (e.type == EventTypes.assistantDelta) {
              final chunk = e.data['text'] as String? ?? '';
              if (chunk.isNotEmpty) {
                _send({
                  'jsonrpc': '2.0',
                  'method': 'session/update',
                  'params': {
                    'sessionId': sid,
                    'update': {
                      'sessionUpdate': 'agent_message_chunk',
                      'content': {'type': 'text', 'text': chunk},
                    },
                  },
                });
              }
            } else if (e.type == EventTypes.permissionRequested) {
              // ACP 客户端未声明权限请求能力时自动拒绝
              bundle.engine.answerPermission(false);
            } else if (e.type == EventTypes.toolCall) {
              _send({
                'jsonrpc': '2.0',
                'method': 'session/update',
                'params': {
                  'sessionId': sid,
                  'update': {
                    'sessionUpdate': 'tool_call',
                    'toolCallId': e.data['id'],
                    'title': e.data['name'],
                    'status': 'in_progress',
                  },
                },
              });
            } else if (e.type == EventTypes.toolResult) {
              _send({
                'jsonrpc': '2.0',
                'method': 'session/update',
                'params': {
                  'sessionId': sid,
                  'update': {
                    'sessionUpdate': 'tool_call_update',
                    'toolCallId': e.data['id'],
                    'status': e.data['isError'] == true ? 'failed' : 'completed',
                  },
                },
              });
            }
          });
          await bundle.engine.submit(text);
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await sub.cancel();
          _send({'jsonrpc': '2.0', 'id': id, 'result': {'stopReason': 'end_turn'}});
        default:
          _send({
            'jsonrpc': '2.0',
            'id': id,
            'error': {'code': -32601, 'message': 'Method not found: $method'}
          });
      }
    } on Object catch (e) {
      _send({
        'jsonrpc': '2.0',
        'id': id,
        'error': {'code': -32603, 'message': '$e'}
      });
    }
  }
}
