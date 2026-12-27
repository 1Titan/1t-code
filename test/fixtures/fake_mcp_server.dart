import 'dart:convert';
import 'dart:io';

/// 测试用的极简 MCP stdio 服务器（newline-delimited JSON-RPC）。
Future<void> main() async {
  final lines = stdin.transform(utf8.decoder).transform(const LineSplitter());
  await for (final line in lines) {
    if (line.trim().isEmpty) continue;
    Map<String, dynamic> msg;
    try {
      msg = (jsonDecode(line) as Map).cast<String, dynamic>();
    } on FormatException {
      continue;
    }
    final method = msg['method'] as String?;
    final id = msg['id'];
    Map<String, dynamic>? reply;
    switch (method) {
      case 'initialize':
        reply = {
          'protocolVersion': '2024-11-05',
          'capabilities': {
            'tools': <String, dynamic>{}
          },
          'serverInfo': {'name': 'fake-mcp', 'version': '1.0'},
        };
      case 'tools/list':
        reply = {
          'tools': [
            {
              'name': 'echo',
              'description': '回显文本',
              'inputSchema': {
                'type': 'object',
                'properties': {
                  'text': {'type': 'string'}
                },
                'required': ['text'],
                'additionalProperties': false,
              },
            },
            {
              'name': 'fail',
              'description': '总是失败',
              'inputSchema': {'type': 'object', 'properties': <String, dynamic>{}},
            },
          ]
        };
      case 'tools/call':
        final params = (msg['params'] as Map?)?.cast<String, dynamic>() ?? {};
        final name = params['name'];
        final args = (params['arguments'] as Map?)?.cast<String, dynamic>() ?? {};
        if (name == 'echo') {
          reply = {
            'content': [
              {'type': 'text', 'text': 'echo:${args['text']}'}
            ],
            'isError': false,
          };
        } else {
          reply = {
            'content': [
              {'type': 'text', 'text': 'boom'}
            ],
            'isError': true,
          };
        }
      case 'exit':
        exit(0);
      default:
        if (id != null) {
          stdout.writeln(jsonEncode({
            'jsonrpc': '2.0',
            'id': id,
            'error': {'code': -32601, 'message': 'not found'}
          }));
          continue;
        }
    }
    if (id != null && reply != null) {
      stdout.writeln(jsonEncode({'jsonrpc': '2.0', 'id': id, 'result': reply}));
    }
  }
}
