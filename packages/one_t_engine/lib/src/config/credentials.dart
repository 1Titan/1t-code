import 'dart:convert';
import 'dart:io';

import '../context/context.dart' show userDataHome;

/// 本地凭据存储：`~/.1t-code/credentials.json`（POSIX 上尽量设为 600）。
/// 只在用户通过首次配置向导明确选择保存时写入；环境变量始终优先。
class CredentialStore {
  final String path;
  CredentialStore({String? home}) : path = '${userDataHome(home: home)}${Platform.pathSeparator}credentials.json';

  Map<String, String> _load() {
    final f = File(path);
    if (!f.existsSync()) return {};
    try {
      final j = jsonDecode(f.readAsStringSync());
      if (j is! Map) return {};
      return j.map((k, v) => MapEntry(k.toString(), v.toString()));
    } on FormatException {
      return {};
    } on FileSystemException {
      return {};
    }
  }

  /// 按名称读取密钥（如 ANTHROPIC_API_KEY）。
  String? get(String name) {
    final v = _load()[name];
    return (v == null || v.isEmpty) ? null : v;
  }

  bool has(String name) => get(name) != null;

  void save(String name, String value) {
    final map = _load()..[name] = value;
    _write(map);
  }

  void remove(String name) {
    final map = _load()..remove(name);
    _write(map);
  }

  void _write(Map<String, String> map) {
    final f = File(path);
    f.parent.createSync(recursive: true);
    f.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(map));
    if (!Platform.isWindows) {
      try {
        Process.runSync('chmod', ['600', f.path]);
      } on ProcessException {
        // 忽略
      }
    }
  }
}
