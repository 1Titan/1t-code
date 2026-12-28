import 'dart:io';

import '../context/context.dart' show userDataHome, projectDataHome;
import 'skills.dart' show parseFrontmatter, listPluginDirs;

class CustomCommand {
  final String name;
  final String description;
  final String template;
  final String source;
  const CustomCommand({
    required this.name,
    required this.description,
    required this.template,
    required this.source,
  });

  /// 替换 $ARGUMENTS 与 $1..$9 占位符。
  String expand(String args) {
    final parts = args.trim().isEmpty ? <String>[] : args.trim().split(RegExp(r'\s+'));
    var out = template.replaceAll(r'$ARGUMENTS', args.trim());
    for (var i = 0; i < 9; i++) {
      out = out.replaceAll('\$${i + 1}', i < parts.length ? parts[i] : '');
    }
    return out;
  }
}

class AgentDef {
  final String name;
  final String description;
  final List<String>? tools;
  final String? model;
  final String systemPrompt;
  final String source;
  const AgentDef({
    required this.name,
    required this.description,
    this.tools,
    this.model,
    required this.systemPrompt,
    required this.source,
  });
}

class CommandRegistry {
  final Map<String, CustomCommand> commands;
  final Map<String, AgentDef> agents;
  CommandRegistry(this.commands, this.agents);

  CustomCommand? findCommand(String name) => commands[name];
  AgentDef? findAgent(String name) => agents[name];
  List<String> get commandNames => commands.keys.toList()..sort();
  List<String> get agentNames => agents.keys.toList()..sort();

  static Future<CommandRegistry> discover(String cwd, {String? home}) async {
    final dh = userDataHome(home: home);
    final pj = projectDataHome(cwd);
    final sep = Platform.pathSeparator;
    final dirs = <({String dir, String source})>[
      (dir: '$dh${sep}commands', source: 'user'),
      (dir: '$pj${sep}commands', source: 'project'),
      (dir: '$dh${sep}agents', source: 'user'),
      (dir: '$pj${sep}agents', source: 'project'),
      for (final p in await listPluginDirs(dh)) ...[
        (dir: '$p${sep}commands', source: 'plugin'),
        (dir: '$p${sep}agents', source: 'plugin'),
      ],
    ];
    final commands = <String, CustomCommand>{};
    final agents = <String, AgentDef>{};
    for (final entry in dirs) {
      final d = Directory(entry.dir);
      if (!await d.exists()) continue;
      final isAgents = entry.dir.endsWith('${sep}agents');
      List<FileSystemEntity> files;
      try {
        files = await d.list().toList();
      } on FileSystemException {
        continue;
      }
      for (final f in files) {
        if (f is! File || !f.path.toLowerCase().endsWith('.md')) continue;
        try {
          final parsed = parseFrontmatter(await f.readAsString());
          final base = f.uri.pathSegments.last.replaceAll(RegExp(r'\.md$', caseSensitive: false), '');
          final name = parsed.frontmatter['name']?.trim().isNotEmpty == true
              ? parsed.frontmatter['name']!.trim()
              : base;
          if (isAgents) {
            final toolsRaw = parsed.frontmatter['tools'];
            agents[name] = AgentDef(
              name: name,
              description: parsed.frontmatter['description'] ?? '',
              tools: toolsRaw == null || toolsRaw.trim().isEmpty
                  ? null
                  : toolsRaw.split(',').map((t) => t.trim()).where((t) => t.isNotEmpty).toList(),
              model: parsed.frontmatter['model'],
              systemPrompt: parsed.body,
              source: entry.source,
            );
          } else {
            commands[name] = CustomCommand(
              name: name,
              description: parsed.frontmatter['description'] ?? '',
              template: parsed.body,
              source: entry.source,
            );
          }
        } on FileSystemException {
          continue;
        }
      }
    }
    return CommandRegistry(commands, agents);
  }
}

/// 生成 `/review` 使用的评审提示词：收集 git diff HEAD（未提交的暂存+未暂存改动），超长截断。
Future<String> buildReviewPrompt(String cwd, {String focus = ''}) async {
  var diff = '';
  var stat = '';
  try {
    final d = await Process.run('git', ['diff', 'HEAD'], workingDirectory: cwd, runInShell: false);
    if (d.exitCode == 0) diff = d.stdout as String;
    final s = await Process.run('git', ['diff', '--stat', 'HEAD'], workingDirectory: cwd, runInShell: false);
    if (s.exitCode == 0) stat = s.stdout as String;
  } on ProcessException {
    // 没有 git：走下方“未检测到 diff”分支
  } on FileSystemException {
    // 无 git 环境
  }
  final focusNote = focus.trim().isEmpty ? '' : '，重点关注：${focus.trim()}';
  if (diff.trim().isEmpty) {
    return '请评审当前仓库的代码变更$focusNote。未检测到相对 HEAD 的 git diff，请先检查工作区状态（git status），如确无变更请直接说明。';
  }
  final truncated = diff.length > 20000 ? '${diff.substring(0, 20000)}\n... [diff 已截断]' : diff;
  return '请对以下 git diff 做代码评审$focusNote。按严重程度列出问题（正确性、安全、边界、可维护性），给出文件与行号，最后给出总体结论。\n\n变更统计：\n$stat\n\ndiff：\n```diff\n$truncated\n```';
}
