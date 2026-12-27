/// 终端显示宽度计算（Wcwidth 风格）与 ANSI 感知的截断/补齐。

final RegExp _ansiRe = RegExp(r'\x1b\[[0-9;?]*[ -/]*[@-~]');

String stripAnsi(String s) => s.replaceAll(_ansiRe, '');

bool _isZeroWidth(int r) {
  if (r == 0x200B || r == 0x200C || r == 0x200D || r == 0xFEFF) return true;
  if (r >= 0x0300 && r <= 0x036F) return true; // combining diacritics
  if (r >= 0x1AB0 && r <= 0x1AFF) return true;
  if (r >= 0x1DC0 && r <= 0x1DFF) return true;
  if (r >= 0x20D0 && r <= 0x20FF) return true;
  if (r >= 0xFE00 && r <= 0xFE0F) return true; // variation selectors
  if (r >= 0xFE20 && r <= 0xFE2F) return true;
  if (r >= 0x1F3FB && r <= 0x1F3FF) return true; // skin tone modifiers
  if (r >= 0xE0100 && r <= 0xE01EF) return true;
  return false;
}

bool _isWide(int r) {
  return (r >= 0x1100 && r <= 0x115F) ||
      (r >= 0x2E80 && r <= 0x303E) ||
      (r >= 0x3041 && r <= 0x33FF) ||
      (r >= 0x3400 && r <= 0x4DBF) ||
      (r >= 0x4E00 && r <= 0x9FFF) ||
      (r >= 0xA000 && r <= 0xA4CF) ||
      (r >= 0xA960 && r <= 0xA97F) ||
      (r >= 0xAC00 && r <= 0xD7A3) ||
      (r >= 0xF900 && r <= 0xFAFF) ||
      (r >= 0xFE10 && r <= 0xFE19) ||
      (r >= 0xFE30 && r <= 0xFE6F) ||
      (r >= 0xFF00 && r <= 0xFF60) ||
      (r >= 0xFFE0 && r <= 0xFFE6) ||
      (r >= 0x1F300 && r <= 0x1FAFF) ||
      (r >= 0x20000 && r <= 0x3FFFD);
}

/// 单个码点的显示宽度：0 / 1 / 2。
int runeWidth(int r) {
  if (r < 32 || (r >= 0x7f && r < 0xa0)) return 0;
  if (_isZeroWidth(r)) return 0;
  if (_isWide(r)) return 2;
  return 1;
}

/// 字符串的终端显示宽度（忽略 ANSI 转义序列）。
int displayWidth(String s) {
  final plain = stripAnsi(s);
  var w = 0;
  for (final r in plain.runes) {
    w += runeWidth(r);
  }
  return w;
}

/// 把字符串切成 token：ANSI 序列（宽度 0）或单个码点。
Iterable<({bool ansi, String text, int width})> _tokens(String s) sync* {
  var i = 0;
  final n = s.length;
  while (i < n) {
    if (s.codeUnitAt(i) == 0x1b) {
      final m = _ansiRe.matchAsPrefix(s, i);
      if (m != null) {
        yield (ansi: true, text: m.group(0)!, width: 0);
        i = m.end;
        continue;
      }
    }
    int cp = s.codeUnitAt(i);
    var len = 1;
    if ((cp & 0xFC00) == 0xD800 && i + 1 < n) {
      final low = s.codeUnitAt(i + 1);
      if ((low & 0xFC00) == 0xDC00) {
        cp = 0x10000 + ((cp - 0xD800) << 10) + (low - 0xDC00);
        len = 2;
      }
    }
    yield (ansi: false, text: s.substring(i, i + len), width: len == 2 && cp >= 0x20000 ? 2 : runeWidth(cp));
    i += len;
  }
}

/// 截断到指定显示宽度；保留 ANSI 序列。超长时用省略号（宽度足够时）。
String truncateToWidth(String s, int maxWidth, {String ellipsis = '…', bool preserveAnsi = true}) {
  if (maxWidth <= 0) return '';
  if (displayWidth(s) <= maxWidth) return s;
  final ellW = displayWidth(ellipsis);
  final limit = maxWidth > ellW ? maxWidth - ellW : maxWidth;
  final sb = StringBuffer();
  var used = 0;
  var truncated = false;
  for (final t in _tokens(s)) {
    if (t.ansi) {
      if (preserveAnsi) sb.write(t.text);
      continue;
    }
    if (used + t.width > limit) {
      truncated = true;
      break;
    }
    sb.write(t.text);
    used += t.width;
  }
  if (truncated && maxWidth > ellW) sb.write(ellipsis);
  if (preserveAnsi && s.contains('\x1b[')) sb.write('\x1b[0m');
  return sb.toString();
}

/// 右侧补齐空格到指定显示宽度（超过则截断）。
String padToWidth(String s, int width, {String ellipsis = '…'}) {
  final w = displayWidth(s);
  if (w > width) return truncateToWidth(s, width, ellipsis: ellipsis);
  return s + ' ' * (width - w);
}

/// 按显示宽度换行（保留 ANSI 序列不拆开，宽字符不拆半）。
List<String> wrapToWidth(String s, int width) {
  if (width <= 0) return [s];
  final out = <String>[];
  for (final rawLine in s.split('\n')) {
    if (displayWidth(rawLine) <= width) {
      out.add(rawLine);
      continue;
    }
    final hasAnsi = rawLine.contains('\x1b[');
    final sb = StringBuffer();
    var used = 0;
    for (final t in _tokens(rawLine)) {
      if (t.ansi) {
        sb.write(t.text);
        continue;
      }
      if (used + t.width > width && used > 0) {
        out.add(hasAnsi ? '$sb\x1b[0m' : sb.toString());
        sb.clear();
        used = 0;
      }
      sb.write(t.text);
      used += t.width;
    }
    if (sb.isNotEmpty) out.add(sb.toString());
  }
  return out;
}
