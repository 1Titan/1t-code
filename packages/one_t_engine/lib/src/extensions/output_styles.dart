import 'dart:io';

import '../context/context.dart' show userDataHome, projectDataHome;

/// 输出风格：`~/.1t-code/output-styles/*.md` 与 `.1t-code/output-styles/*.md`，settings.outputStyle 可引用名称或直接写内联文本。
class OutputStyleRegistry {
  final Map<String, String> styles;
  OutputStyleRegistry(this.styles);

  List<String> get names => styles.keys.toList()..sort();
  String? find(String name) => styles[name];

  /// 解析 settings.outputStyle：命中名称返回对应正文，否则视为内联风格文本。
  String? resolve(String? setting) {
    if (setting == null || setting.trim().isEmpty) return null;
    return styles[setting.trim()] ?? setting;
  }

  static Future<OutputStyleRegistry> discover(String cwd, {String? home}) async {
    final dh = userDataHome(home: home);
    final pj = projectDataHome(cwd);
    final sep = Platform.pathSeparator;
    final styles = <String, String>{};
    // 用户级先加载，项目级覆盖
    for (final dir in ['$dh${sep}output-styles', '$pj${sep}output-styles']) {
      final d = Directory(dir);
      if (!await d.exists()) continue;
      try {
        await for (final e in d.list()) {
          if (e is! File || !e.path.toLowerCase().endsWith('.md')) continue;
          final name = e.uri.pathSegments.last.replaceAll(RegExp(r'\.md$', caseSensitive: false), '');
          try {
            final text = (await e.readAsString()).trim();
            if (text.isNotEmpty) styles[name] = text;
          } on FileSystemException {
            continue;
          }
        }
      } on FileSystemException {
        continue;
      }
    }
    return OutputStyleRegistry(styles);
  }
}
