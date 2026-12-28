/// 日志与错误信息脱敏：替换常见密钥形态。
abstract final class Redact {
  static final List<({RegExp re, String replacement})> _patterns = [
    // PEM 私钥块
    (
      re: RegExp(r'-----BEGIN [A-Z ]*PRIVATE KEY-----[\s\S]*?-----END [A-Z ]*PRIVATE KEY-----'),
      replacement: '[REDACTED_PRIVATE_KEY]'
    ),
    // Authorization: Bearer / Basic
    (
      re: RegExp(r'\b(bearer|basic)\s+[A-Za-z0-9._~+/=-]{8,}', caseSensitive: false),
      replacement: r'$1 [REDACTED]'
    ),
    // 常见厂商 token 前缀
    (
      re: RegExp(
          r'\b(sk-ant-[A-Za-z0-9_-]{8,}|sk-[A-Za-z0-9_-]{16,}|ghp_[A-Za-z0-9]{20,}|gho_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|xox[baprs]-[A-Za-z0-9-]{10,}|AKIA[0-9A-Z]{16}|AIza[0-9A-Za-z_-]{20,})'),
      replacement: '[REDACTED_TOKEN]'
    ),
    // key=value / "key": "value" 形式
    (
      re: RegExp(
          r'''((?:api[_-]?key|access[_-]?token|auth[_-]?token|secret|password|passwd|token)["']?\s*[:=]\s*["']?)((?!\[REDACTED)[^\s"',;}\]]{6,})''',
          caseSensitive: false),
      replacement: r'$1[REDACTED]'
    ),
    // URL 中的凭据
    (re: RegExp(r'://([^/\s:@]+):([^/\s@]+)@'), replacement: '://[REDACTED]@'),
  ];

  static String apply(String input) {
    var out = input;
    for (final p in _patterns) {
      out = out.replaceAllMapped(p.re, (m) {
        if (p.replacement.contains(r'$1')) {
          return p.replacement.replaceAll(r'$1', m.group(1) ?? '');
        }
        return p.replacement;
      });
    }
    return out;
  }

  static Map<String, dynamic> applyMap(Map<String, dynamic> data) => {
        for (final e in data.entries)
          e.key: e.value is String ? apply(e.value as String) : e.value,
      };
}
