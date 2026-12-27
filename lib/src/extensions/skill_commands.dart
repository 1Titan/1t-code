import 'dart:io';

import 'skills.dart' show parseFrontmatter;

/// 工作区 `.agent/skills/<目录名>/SKILL.md` 对应的斜杠命令。
class SkillCommand {
  final String name;
  final String description;

  /// SKILL.md 的绝对路径（附在消息里便于模型读取 references/）。
  final String path;

  /// SKILL.md 正文（已去掉 YAML frontmatter）。
  final String body;

  const SkillCommand({
    required this.name,
    required this.description,
    required this.path,
    required this.body,
  });

  /// 把 SKILL.md 内容与用户消息拼接为发送给模型的用户消息。
  String composeMessage(String userArgs) {
    final args = userArgs.trim();
    final userMessage = args.isEmpty ? '请按该 skill 的说明执行。' : args;
    return '<skill name="$name" path="$path">\n$body\n</skill>\n\n用户消息：$userMessage';
  }
}

/// 扫描 `<cwd>/.agent/skills/*/SKILL.md`：以 SKILL.md 所在目录名作为命令名。
Future<Map<String, SkillCommand>> discoverSkillCommands(String cwd) async {
  final sep = Platform.pathSeparator;
  final root = Directory('$cwd$sep.agent${sep}skills');
  if (!await root.exists()) return const {};
  final out = <String, SkillCommand>{};
  List<FileSystemEntity> entries;
  try {
    entries = await root.list().toList();
  } on FileSystemException {
    return const {};
  }
  for (final e in entries) {
    if (e is! Directory) continue;
    final file = File('${e.path}${sep}SKILL.md');
    if (!await file.exists()) continue;
    try {
      final raw = await file.readAsString();
      final parsed = parseFrontmatter(raw);
      final folder = e.uri.pathSegments.where((s) => s.isNotEmpty).last;
      final name = folder.trim();
      if (name.isEmpty) continue;
      final body = parsed.body.trim();
      if (body.isEmpty) continue;
      out[name] = SkillCommand(
        name: name,
        description: parsed.frontmatter['description']?.trim() ?? '',
        path: file.absolute.path,
        body: body,
      );
    } on FileSystemException {
      continue;
    }
  }
  return out;
}
