import 'dart:convert';
import 'dart:io';

import 'settings.dart' show McpServerConfig;

/// 项目 MCP 配置文件名与目录：`<cwd>/.1t-code/mcp.json`。
const String projectMcpDirName = '.1t-code';
const String projectMcpFileName = 'mcp.json';

class McpConfigLoadResult {
  final Map<String, McpServerConfig> servers;
  final List<String> warnings;
  final String? path;
  const McpConfigLoadResult({required this.servers, required this.warnings, this.path});
}

/// 标准 MCP 配置中单个服务器的 JSON 解析（支持 stdio / http / sse 别名与 enabled/disabled）。
McpServerConfig? mcpServerConfigFromStandardJson(Map<String, dynamic> raw) {
  final j = raw.cast<String, dynamic>();
  if (j['disabled'] == true) return null;
  var type = (j['type'] as String? ?? '').trim().toLowerCase();
  // 标准配置常见别名：streamable-http / streamable_http → http；sse 端点按 HTTP 传输尽力兼容
  if (type == 'streamable-http' || type == 'streamable_http' || type == 'sse') type = 'http';
  if (type.isEmpty) type = (j['url'] is String && (j['url'] as String).trim().isNotEmpty) ? 'http' : 'stdio';
  if (type != 'stdio' && type != 'http') return null;
  final base = McpServerConfig.fromJson(j);
  return McpServerConfig(
    type: type,
    command: base.command,
    args: base.args,
    env: base.env,
    enabled: base.enabled,
    url: base.url,
    headers: base.headers,
    authTokenEnv: base.authTokenEnv,
    oauth: base.oauth,
  );
}

/// 解析标准 MCP 配置文本：顶层为 `{"mcpServers": {"<name>": {...}}}`。
({Map<String, McpServerConfig> servers, List<String> warnings}) parseStandardMcpConfig(String text) {
  final servers = <String, McpServerConfig>{};
  final warnings = <String>[];
  Object? decoded;
  try {
    decoded = jsonDecode(text);
  } on FormatException catch (e) {
    warnings.add('不是合法 JSON：${e.message}');
    return (servers: servers, warnings: warnings);
  }
  if (decoded is! Map) {
    warnings.add('顶层必须是 JSON 对象');
    return (servers: servers, warnings: warnings);
  }
  final root = decoded.cast<String, dynamic>();
  final rawServers = root['mcpServers'];
  if (rawServers is! Map) {
    if (rawServers != null) {
      warnings.add('"mcpServers" 必须是对象');
    } else if (root.containsKey('command') || root.containsKey('url')) {
      warnings.add('缺少 "mcpServers" 外层对象（标准格式：{"mcpServers": {"名称": {...}}}）');
    }
    return (servers: servers, warnings: warnings);
  }
  rawServers.forEach((key, value) {
    final name = key.toString().trim();
    if (name.isEmpty) {
      warnings.add('忽略名称为空的 MCP 服务器');
      return;
    }
    if (value is! Map) {
      warnings.add('MCP 服务器 "$name" 的配置必须是对象，已忽略');
      return;
    }
    // 显式 disabled 的服务器静默跳过，不算警告
    if (value['disabled'] == true) return;
    final cfg = mcpServerConfigFromStandardJson(value.cast<String, dynamic>());
    if (cfg == null) {
      warnings.add('MCP 服务器 "$name" 的类型或 disabled 配置不受支持，已忽略');
      return;
    }
    if (cfg.type == 'stdio' && cfg.command.trim().isEmpty) {
      warnings.add('MCP 服务器 "$name" 缺少 command，已忽略');
      return;
    }
    if (cfg.type == 'http' && (cfg.url == null || cfg.url!.trim().isEmpty)) {
      warnings.add('MCP 服务器 "$name" 缺少 url，已忽略');
      return;
    }
    servers[name] = cfg;
  });
  return (servers: servers, warnings: warnings);
}

/// 加载项目 `.1t-code/mcp.json`；文件不存在时返回空结果，解析问题以 warnings 返回不抛异常。
Future<McpConfigLoadResult> loadProjectMcpConfig(String cwd) async {
  final path = '$cwd${Platform.pathSeparator}$projectMcpDirName${Platform.pathSeparator}$projectMcpFileName';
  final file = File(path);
  if (!await file.exists()) {
    return const McpConfigLoadResult(servers: {}, warnings: []);
  }
  try {
    final text = await file.readAsString();
    final parsed = parseStandardMcpConfig(text);
    return McpConfigLoadResult(servers: parsed.servers, warnings: parsed.warnings, path: path);
  } on FileSystemException catch (e) {
    return McpConfigLoadResult(
      servers: const {},
      warnings: ['读取失败：${e.message}'],
      path: path,
    );
  }
}
