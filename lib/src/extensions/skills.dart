import 'dart:io';

import '../context/context.dart' show userDataHome, projectDataHome;

class Skill {
  final String name;
  final String description;
  final String body;
  final String dir;
  final String source;
  const Skill({
    required this.name,
    required this.description,
    required this.body,
    required this.dir,
    required this.source,
  });

  /// 列出 references/ 下的附带文件，供模型按需读取。
  List<String> get references {
    final d = Directory('$dir${Platform.pathSeparator}references');
    if (!d.existsSync()) return const [];
    try {
      return d
          .listSync()
          .whereType<File>()
          .map((f) => f.uri.pathSegments.last)
          .toList()
        ..sort();
    } on FileSystemException {
      return const [];
    }
  }
}

({Map<String, String> frontmatter, String body}) parseFrontmatter(String content) {
  final text = content.replaceAll('\r\n', '\n');
  if (!text.startsWith('---\n')) return (frontmatter: const {}, body: text.trim());
  final end = text.indexOf('\n---', 4);
  if (end < 0) return (frontmatter: const {}, body: text.trim());
  final fmText = text.substring(4, end);
  var body = text.substring(end + 4);
  if (body.startsWith('\n')) body = body.substring(1);
  final fm = <String, String>{};
  for (final line in fmText.split('\n')) {
    final idx = line.indexOf(':');
    if (idx <= 0) continue;
    final key = line.substring(0, idx).trim();
    var value = line.substring(idx + 1).trim();
    if ((value.startsWith('"') && value.endsWith('"') && value.length >= 2) ||
        (value.startsWith("'") && value.endsWith("'") && value.length >= 2)) {
      value = value.substring(1, value.length - 1);
    }
    fm[key] = value;
  }
  return (frontmatter: fm, body: body.trim());
}

class SkillRegistry {
  final List<Skill> all;
  SkillRegistry(this.all);

  static const int maxIndexDescription = 400;

  Map<String, Skill> get byName => {for (final s in all) s.name: s};

  Skill? find(String name) => byName[name];

  /// 注入系统提示词的索引：每个 skill 只暴露 name + description（渐进披露）。
  List<({String name, String description, String source})> get index => all
      .map((s) => (
            name: s.name,
            description: s.description.length > maxIndexDescription
                ? '${s.description.substring(0, maxIndexDescription)}...'
                : s.description,
            source: s.source,
          ))
      .toList();

  static Future<SkillRegistry> discover(String cwd, {String? home}) async {
    final dh = userDataHome(home: home);
    final pj = projectDataHome(cwd);
    final sep = Platform.pathSeparator;
    final roots = <({String dir, String source})>[
      // 用户级与项目级只读取 `.1t-code`；项目内兼容显式约定的 `.agent/skills` 与 `.claude/skills`
      (dir: '$dh${sep}skills', source: 'user'),
      (dir: '$pj${sep}skills', source: 'project'),
      (dir: '$cwd$sep.agent${sep}skills', source: 'project'),
      (dir: '$cwd$sep.claude${sep}skills', source: 'compat'),
      for (final p in await listPluginDirs(dh)) (dir: '$p${sep}skills', source: 'plugin'),
    ];
    final found = <String, Skill>{};
    for (final root in roots) {
      final d = Directory(root.dir);
      if (!await d.exists()) continue;
      List<FileSystemEntity> entries;
      try {
        entries = await d.list().toList();
      } on FileSystemException {
        continue;
      }
      for (final e in entries) {
        if (e is! Directory) continue;
        final f = File('${e.path}${sep}SKILL.md');
        if (!await f.exists()) continue;
        try {
          final parsed = parseFrontmatter(await f.readAsString());
          final folder = e.uri.pathSegments.where((s) => s.isNotEmpty).last;
          final name = parsed.frontmatter['name']?.trim().isNotEmpty == true
              ? parsed.frontmatter['name']!.trim()
              : folder;
          final desc = parsed.frontmatter['description'] ?? '';
          // 先发现的不覆盖：用户 < 项目 < 兼容 < 插件按优先级，项目应优先于用户，故后写覆盖先前
          found[name] = Skill(
            name: name,
            description: desc,
            body: parsed.body,
            dir: e.path,
            source: root.source,
          );
        } on FileSystemException {
          continue;
        }
      }
    }
    final list = found.values.toList()..sort((a, b) => a.name.compareTo(b.name));
    return SkillRegistry(list);
  }
}

Future<List<String>> listPluginDirs(String dataHomeDir) async {
  final d = Directory('$dataHomeDir${Platform.pathSeparator}plugins');
  if (!await d.exists()) return const [];
  final out = <String>[];
  try {
    await for (final e in d.list()) {
      if (e is Directory) out.add(e.path);
    }
  } on FileSystemException {
    return const [];
  }
  out.sort();
  return out;
}
