import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../config/settings.dart';
import '../core/errors.dart';
import '../core/models.dart';
import '../core/version.dart';
import '../providers/sse.dart';
import '../tools/tool.dart';
import 'oauth.dart';

class McpToolInfo {
  final String name;
  final String description;
  final Map<String, dynamic> inputSchema;
  const McpToolInfo({required this.name, required this.description, required this.inputSchema});
}

/// MCP 连接抽象：stdio 与 Streamable HTTP 两种传输。
abstract class McpConnection {
  String get serverName;
  String get protocolVersion;
  bool get isRunning;
  Future<void> start({Duration timeout = const Duration(seconds: 20)});
  Future<List<McpToolInfo>> listTools();
  Future<({String text, bool isError})> callTool(String name, Map<String, dynamic> arguments);
  Future<void> stop();
}

List<McpToolInfo> _toolsFromResult(Map<String, dynamic> result) {
  final tools = (result['tools'] as List?) ?? const [];
  return tools.whereType<Map>().map((t) {
    final schema = (t['inputSchema'] as Map?)?.cast<String, dynamic>();
    return McpToolInfo(
      name: t['name']?.toString() ?? '',
      description: t['description']?.toString() ?? '',
      inputSchema: schema ?? {'type': 'object', 'properties': <String, dynamic>{}},
    );
  }).where((t) => t.name.isNotEmpty).toList();
}

({String text, bool isError}) _toolResultText(Map<String, dynamic> result) {
  final isError = result['isError'] == true;
  final content = (result['content'] as List?) ?? const [];
  final sb = StringBuffer();
  for (final item in content) {
    if (item is Map) {
      if (item['type'] == 'text') {
        sb.writeln(item['text']?.toString() ?? '');
      } else {
        sb.writeln('[${item['type']} 内容已省略]');
      }
    } else {
      sb.writeln('$item');
    }
  }
  final text = sb.toString().trimRight();
  return (text: text.isEmpty ? '(empty result)' : text, isError: isError);
}

/// MCP stdio 客户端：newline-delimited JSON-RPC 2.0。
class McpStdioClient implements McpConnection {
  @override
  final String serverName;
  final McpServerConfig config;
  final String cwd;
  Process? _process;
  int _nextId = 1;
  final Map<int, Completer<Map<String, dynamic>>> _pending = {};
  final StringBuffer _stderr = StringBuffer();
  bool _stopped = false;
  @override
  String protocolVersion = '';

  McpStdioClient({required this.serverName, required this.config, required this.cwd});

  @override
  bool get isRunning => _process != null && !_stopped;

  @override
  Future<void> start({Duration timeout = const Duration(seconds: 20)}) async {
    if (config.command.trim().isEmpty) {
      throw PlatformError('MCP 服务器 $serverName 未配置 command');
    }
    try {
      _process = await Process.start(
        config.command,
        config.args,
        workingDirectory: cwd,
        environment: {...Platform.environment, ...config.env},
        runInShell: false,
      );
    } on ProcessException catch (e) {
      throw PlatformError('MCP 服务器 $serverName 启动失败：${e.message}');
    }
    _process!.stderr.transform(const Utf8Decoder(allowMalformed: true)).listen((d) {
      if (_stderr.length < 4000) _stderr.write(d);
    });
    _process!.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen((line) {
      if (line.trim().isEmpty) return;
      try {
        final j = (jsonDecode(line) as Map).cast<String, dynamic>();
        final id = j['id'];
        if (id is num) {
          final c = _pending.remove(id.toInt());
          if (c != null && !c.isCompleted) {
            if (j['error'] != null) {
              final err = j['error'];
              c.completeError(PlatformError(err is Map ? (err['message']?.toString() ?? 'MCP error') : '$err'));
            } else {
              final result = j['result'];
              c.complete(result is Map ? result.cast<String, dynamic>() : <String, dynamic>{});
            }
          }
        }
      } on FormatException {
        // 非 JSON 行忽略
      }
    });
    _process!.exitCode.then((code) {
      _stopped = true;
      for (final c in _pending.values) {
        if (!c.isCompleted) {
          c.completeError(PlatformError('MCP 服务器 $serverName 已退出（code=$code）'));
        }
      }
      _pending.clear();
    });
    final init = await request('initialize', {
      'protocolVersion': '2024-11-05',
      'capabilities': <String, dynamic>{},
      'clientInfo': {'name': '1t-code', 'version': appVersion},
    }, timeout: timeout);
    protocolVersion = init['protocolVersion']?.toString() ?? '';
    _notify('notifications/initialized', {});
  }

  void _notify(String method, Map<String, dynamic> params) {
    _process?.stdin.writeln(jsonEncode({'jsonrpc': '2.0', 'method': method, 'params': params}));
  }

  Future<Map<String, dynamic>> request(String method, Map<String, dynamic> params,
      {Duration timeout = const Duration(seconds: 30)}) async {
    final proc = _process;
    if (proc == null || _stopped) {
      throw PlatformError('MCP 服务器 $serverName 未运行${_stderr.isEmpty ? '' : '：${_stderr.toString().trim()}'}');
    }
    final id = _nextId++;
    final completer = Completer<Map<String, dynamic>>();
    _pending[id] = completer;
    proc.stdin.writeln(jsonEncode({'jsonrpc': '2.0', 'id': id, 'method': method, 'params': params}));
    try {
      return await completer.future.timeout(timeout);
    } on TimeoutException {
      _pending.remove(id);
      throw PlatformError('MCP 服务器 $serverName 调用 $method 超时');
    }
  }

  @override
  Future<List<McpToolInfo>> listTools() async => _toolsFromResult(await request('tools/list', {}));

  @override
  Future<({String text, bool isError})> callTool(String name, Map<String, dynamic> arguments) async =>
      _toolResultText(await request('tools/call', {'name': name, 'arguments': arguments}));

  @override
  Future<void> stop() async {
    _stopped = true;
    final p = _process;
    _process = null;
    if (p == null) return;
    try {
      p.stdin.writeln(jsonEncode({'jsonrpc': '2.0', 'method': 'exit'}));
    } catch (_) {
      // 忽略写入失败
    }
    try {
      await p.stdin.close();
    } catch (_) {
      // 忽略
    }
    p.kill();
    await p.exitCode.timeout(const Duration(seconds: 3), onTimeout: () => -1);
  }
}

/// MCP Streamable HTTP 客户端：向单一 endpoint POST JSON-RPC，响应可以是 JSON 或 SSE；
/// 维护服务端返回的 Mcp-Session-Id。鉴权通过 `headers` 或 `authTokenEnv`（Bearer）。
class McpHttpClient implements McpConnection {
  @override
  final String serverName;
  final McpServerConfig config;
  int _nextId = 1;
  String? _sessionId;
  bool _started = false;
  bool _stopped = false;
  OAuthManager? _oauth;
  @override
  String protocolVersion = '';

  McpHttpClient({
    required this.serverName,
    required this.config,
    OAuthTokenStore? oauthStore,
    Future<void> Function(String url)? launchBrowser,
    bool interactive = true,
  }) {
    final oc = config.oauth;
    if (oc != null && oc.isNotEmpty) {
      _oauth = OAuthManager(
        serverName: serverName,
        config: OAuthConfig.fromJson(oc, interactive: interactive),
        store: oauthStore,
        launchBrowser: launchBrowser,
      );
    }
  }

  @override
  bool get isRunning => _started && !_stopped;

  Uri get _uri {
    final u = Uri.tryParse(config.url ?? '');
    if (u == null || (u.scheme != 'http' && u.scheme != 'https') || u.host.isEmpty) {
      throw PlatformError('MCP HTTP 服务器 $serverName 的 url 非法：${config.url}');
    }
    return u;
  }

  Future<Map<String, String>> _headers() async {
    final h = <String, String>{
      'content-type': 'application/json',
      'accept': 'application/json, text/event-stream',
      ...config.headers,
      if (_sessionId != null) 'mcp-session-id': _sessionId!,
    };
    if (_oauth != null) {
      h['authorization'] = 'Bearer ${await _oauth!.accessToken()}';
    } else if (config.authTokenEnv != null && config.authTokenEnv!.isNotEmpty) {
      final token = Platform.environment[config.authTokenEnv!];
      if (token != null && token.isNotEmpty) h['authorization'] = 'Bearer $token';
    }
    return h;
  }

  Future<({int status, Map<String, dynamic>? json, String? sessionId})> _post(
      Map<String, dynamic> body, Duration timeout, {bool retryAuth = true}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.postUrl(_uri);
      (await _headers()).forEach(req.headers.set);
      req.add(utf8.encode(jsonEncode(body)));
      final resp = await req.close().timeout(timeout);
      final sid = resp.headers.value('mcp-session-id');
      final text = await utf8.decodeStream(resp).timeout(timeout).catchError((_) => '');
      Map<String, dynamic>? json;
      if (resp.statusCode >= 200 && resp.statusCode < 300 && text.trim().isNotEmpty) {
        final expectedId = body['id'];
        final ct = resp.headers.contentType?.mimeType ?? '';
        if (ct.contains('event-stream') || text.trimLeft().startsWith('event:') || text.trimLeft().startsWith('data:')) {
          for (final e in await parseSse(Stream.value(utf8.encode(text))).toList()) {
            if (e.data.trim().isEmpty || e.data.trim() == '[DONE]') continue;
            try {
              final j = (jsonDecode(e.data) as Map).cast<String, dynamic>();
              if (expectedId == null || j['id'] == expectedId) {
                json = j;
                break;
              }
            } on FormatException {
              continue;
            }
          }
        } else {
          try {
            final decoded = jsonDecode(text);
            if (decoded is Map) json = decoded.cast<String, dynamic>();
          } on FormatException {
            json = null;
          }
        }
      }
      // OAuth：401/403 时强制刷新 token 并重试一次（仅对带 id 的请求；通知只刷新不重试）
      if ((resp.statusCode == 401 || resp.statusCode == 403) && _oauth != null && retryAuth) {
        try {
          await _oauth!.forceRefresh();
          if (body['id'] != null) {
            return await _post(body, timeout, retryAuth: false);
          }
        } on AuthError {
          // 刷新失败：交给上层映射为鉴权错误
        }
      }
      return (status: resp.statusCode, json: json, sessionId: sid);
    } finally {
      client.close(force: true);
    }
  }

  HarnessError _mapStatus(int status, String label) {
    if (status == 401 || status == 403) return AuthError('MCP HTTP 服务器 $serverName 鉴权失败（$status）');
    if (status == 404 && _sessionId != null) {
      _sessionId = null;
      return PlatformError('MCP HTTP 会话已失效（404）');
    }
    return PlatformError('MCP HTTP 服务器 $serverName 返回 HTTP $status（$label）');
  }

  Future<Map<String, dynamic>> request(String method, Map<String, dynamic> params,
      {Duration timeout = const Duration(seconds: 30)}) async {
    if (_stopped) throw PlatformError('MCP HTTP 服务器 $serverName 已停止');
    final id = _nextId++;
    try {
      final r = await _post({'jsonrpc': '2.0', 'id': id, 'method': method, 'params': params}, timeout);
      if (r.sessionId != null && r.sessionId!.isNotEmpty) _sessionId = r.sessionId;
      if (r.status < 200 || r.status >= 300) throw _mapStatus(r.status, method);
      final j = r.json;
      if (j == null) throw PlatformError('MCP HTTP 服务器 $serverName 对 $method 返回了空响应');
      if (j['error'] != null) {
        final err = j['error'];
        throw PlatformError(err is Map ? (err['message']?.toString() ?? 'MCP error') : '$err');
      }
      final result = j['result'];
      return result is Map ? result.cast<String, dynamic>() : <String, dynamic>{};
    } on TimeoutException {
      throw PlatformError('MCP HTTP 服务器 $serverName 调用 $method 超时');
    } on SocketException catch (e) {
      throw PlatformError('MCP HTTP 连接失败：${e.message}');
    } on HttpException catch (e) {
      throw PlatformError('MCP HTTP 错误：${e.message}');
    }
  }

  Future<void> _notify(String method, Map<String, dynamic> params) async {
    try {
      final r = await _post({'jsonrpc': '2.0', 'method': method, 'params': params}, const Duration(seconds: 10));
      if (r.status >= 400) {
        throw _mapStatus(r.status, method);
      }
      if (r.sessionId != null && r.sessionId!.isNotEmpty) _sessionId = r.sessionId;
    } on Object {
      // 通知失败不阻断初始化
    }
  }

  @override
  Future<void> start({Duration timeout = const Duration(seconds: 20)}) async {
    if (config.url == null || config.url!.trim().isEmpty) {
      throw PlatformError('MCP HTTP 服务器 $serverName 未配置 url');
    }
    _uri; // 校验 URL
    final init = await request('initialize', {
      'protocolVersion': '2024-11-05',
      'capabilities': <String, dynamic>{},
      'clientInfo': {'name': '1t-code', 'version': appVersion},
    }, timeout: timeout);
    protocolVersion = init['protocolVersion']?.toString() ?? '';
    await _notify('notifications/initialized', {});
    _started = true;
    _stopped = false;
  }

  @override
  Future<List<McpToolInfo>> listTools() async => _toolsFromResult(await request('tools/list', {}));

  @override
  Future<({String text, bool isError})> callTool(String name, Map<String, dynamic> arguments) async =>
      _toolResultText(await request('tools/call', {'name': name, 'arguments': arguments}));

  @override
  Future<void> stop() async {
    _stopped = true;
    _started = false;
  }
}

/// 把 MCP 工具包装成内部 Tool。工具名格式：mcp__<server>__<tool>。
class McpToolAdapter extends BaseTool {
  final McpConnection client;
  final String serverName;
  final McpToolInfo info;

  McpToolAdapter({required this.client, required this.serverName, required this.info});

  static String toolName(String server, String tool) =>
      'mcp__${server.replaceAll(RegExp(r'[^A-Za-z0-9_]'), '_')}__${tool.replaceAll(RegExp(r'[^A-Za-z0-9_]'), '_')}';

  @override
  ToolSpec get spec => ToolSpec(
        name: toolName(serverName, info.name),
        description: '[MCP: $serverName] ${info.description}',
        inputSchema: info.inputSchema,
        risk: Risk.exec,
      );

  @override
  Future<ToolResult> run(Map<String, dynamic> input, ToolContext ctx) async {
    try {
      final r = await client.callTool(info.name, input);
      return ToolResult('<untrusted_mcp_output server="$serverName">\n${r.text}\n</untrusted_mcp_output>',
          isError: r.isError);
    } on HarnessError catch (e) {
      return ToolResult.error(e.userMessage());
    }
  }
}

class McpManager {
  final List<McpConnection> clients;
  final List<String> errors;
  McpManager(this.clients, this.errors);

  /// 创建对应传输的客户端（供测试注入自定义实现）。
  static McpConnection Function(String name, McpServerConfig config, String cwd)? clientFactory;

  /// 并行连接所有启用的 MCP 服务器；单个失败不影响其他服务器。
  static Future<McpManager> connectAll(Map<String, McpServerConfig> configs, {required String cwd}) async {
    final clients = <McpConnection>[];
    final errors = <String>[];
    final entries = configs.entries.where((e) => e.value.enabled).toList();
    final results = await Future.wait(entries.map((e) async {
      final McpConnection c;
      try {
        c = clientFactory?.call(e.key, e.value, cwd) ??
            (e.value.type == 'http'
                ? McpHttpClient(serverName: e.key, config: e.value)
                : McpStdioClient(serverName: e.key, config: e.value, cwd: cwd));
      } on HarnessError catch (err) {
        return (client: null, error: '${e.key}: ${err.userMessage()}');
      }
      try {
        await c.start();
        return (client: c, error: null);
      } on HarnessError catch (err) {
        await c.stop();
        return (client: null, error: '${e.key}: ${err.userMessage()}');
      }
    }));
    for (final r in results) {
      final c = r.client;
      if (c != null) clients.add(c);
      if (r.error != null) errors.add(r.error!);
    }
    return McpManager(clients, errors);
  }

  /// 动态发现工具；单个服务器失败只记录错误。
  Future<({List<Tool> tools, List<String> errors})> discoverTools() async {
    final tools = <Tool>[];
    final errs = <String>[];
    for (final c in clients) {
      try {
        final infos = await c.listTools();
        for (final info in infos) {
          tools.add(McpToolAdapter(client: c, serverName: c.serverName, info: info));
        }
      } on HarnessError catch (e) {
        errs.add('${c.serverName}: ${e.userMessage()}');
      }
    }
    return (tools: tools, errors: errs);
  }

  Future<void> close() async {
    for (final c in clients) {
      await c.stop();
    }
  }
}
