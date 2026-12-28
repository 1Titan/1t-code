import 'dart:convert';
import 'dart:io';

import '../context/context.dart' show userDataHome;
import '../core/errors.dart';

class PluginInfo {
  final String name;
  final String version;
  final String description;
  final String dir;
  final List<String> skills;
  final List<String> commands;
  final List<String> agents;
  final bool hasHooks;
  final bool hasMcp;
  const PluginInfo({
    required this.name,
    required this.version,
    required this.description,
    required this.dir,
    this.skills = const [],
    this.commands = const [],
    this.agents = const [],
    this.hasHooks = false,
    this.hasMcp = false,
  });
}

String _pluginsRoot(String? home) => '${userDataHome(home: home)}${Platform.pathSeparator}plugins';

List<String> _mdNames(String dir) {
  final d = Directory(dir);
  if (!d.existsSync()) return const [];
  try {
    return d
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last.replaceAll(RegExp(r'\.md$', caseSensitive: false), ''))
        .toList()
      ..sort();
  } on FileSystemException {
    return const [];
  }
}

List<String> _dirNames(String dir) {
  final d = Directory(dir);
  if (!d.existsSync()) return const [];
  try {
    return d.listSync().whereType<Directory>().map((e) => e.uri.pathSegments.where((s) => s.isNotEmpty).last).toList()
      ..sort();
  } on FileSystemException {
    return const [];
  }
}

PluginInfo _describe(String dir) {
  final sep = Platform.pathSeparator;
  var name = dir.split(sep).last;
  var version = '0.0.0';
  var description = '';
  final manifest = File('$dir${sep}plugin.json');
  if (manifest.existsSync()) {
    try {
      final j = jsonDecode(manifest.readAsStringSync());
      if (j is Map) {
        name = j['name']?.toString() ?? name;
        version = j['version']?.toString() ?? version;
        description = j['description']?.toString() ?? '';
      }
    } on FormatException {
      // 清单损坏时用目录名
    } on FileSystemException {
      // 忽略
    }
  }
  return PluginInfo(
    name: name,
    version: version,
    description: description,
    dir: dir,
    skills: _dirNames('$dir${sep}skills'),
    commands: _mdNames('$dir${sep}commands'),
    agents: _mdNames('$dir${sep}agents'),
    hasHooks: File('$dir${sep}hooks.json').existsSync(),
    hasMcp: File('$dir${sep}mcp.json').existsSync(),
  );
}

Future<List<PluginInfo>> listPlugins({String? home}) async {
  final root = Directory(_pluginsRoot(home));
  if (!await root.exists()) return const [];
  final out = <PluginInfo>[];
  try {
    await for (final e in root.list()) {
      if (e is Directory) out.add(_describe(e.path));
    }
  } on FileSystemException {
    return const [];
  }
  out.sort((a, b) => a.name.compareTo(b.name));
  return out;
}

Future<void> _copyDir(Directory src, Directory dst) async {
  await dst.create(recursive: true);
  await for (final e in src.list(followLinks: false)) {
    final name = e.uri.pathSegments.where((s) => s.isNotEmpty).last;
    final target = '${dst.path}${Platform.pathSeparator}$name';
    if (e is Directory) {
      await _copyDir(e, Directory(target));
    } else if (e is File) {
      await e.copy(target);
    }
  }
}

/// 安装本地插件目录到 `~/.1t-code/plugins/<name>`（同名覆盖需 force=true）。返回插件名。
Future<String> installPlugin(String sourceDir, {String? home, bool force = false}) async {
  final src = Directory(sourceDir);
  if (!await src.exists()) throw const ConfigError('插件目录不存在');
  final info = _describe(src.path);
  final sep = Platform.pathSeparator;
  final target = Directory('${_pluginsRoot(home)}$sep${info.name}');
  if (await target.exists()) {
    if (!force) throw ConfigError('插件 ${info.name} 已存在（使用 --force 覆盖）');
    await target.delete(recursive: true);
  }
  await _copyDir(src, target);
  return info.name;
}

Future<bool> removePlugin(String name, {String? home}) async {
  final sep = Platform.pathSeparator;
  final dir = Directory('${_pluginsRoot(home)}$sep$name');
  if (!await dir.exists()) return false;
  await dir.delete(recursive: true);
  return true;
}
