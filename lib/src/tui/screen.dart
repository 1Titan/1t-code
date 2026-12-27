import 'width.dart';

abstract final class Ansi {
  static const reset = '\x1b[0m';
  static const bold = '\x1b[1m';
  static const dim = '\x1b[2m';
  static const italic = '\x1b[3m';
  static const underline = '\x1b[4m';
  static const inverse = '\x1b[7m';

  static String fg(int c) => '\x1b[38;5;${c}m';
  static String bg(int c) => '\x1b[48;5;${c}m';
  static const altScreenOn = '\x1b[?1049h';
  static const altScreenOff = '\x1b[?1049l';
  static const cursorHide = '\x1b[?25l';
  static const cursorShow = '\x1b[?25h';
  static const bracketPasteOn = '\x1b[?2004h';
  static const bracketPasteOff = '\x1b[?2004l';
  static const syncOn = '\x1b[?2026h';
  static const syncOff = '\x1b[?2026l';
  static const clearScreen = '\x1b[2J\x1b[H';
}

/// 语义色令牌（对应前端规范的 bg/surface/text/muted/primary/success/warning/danger/border/focus）。
class Theme {
  final bool color;
  final int accent;
  final int muted;
  final int success;
  final int warning;
  final int danger;
  final int border;
  final int user;
  final int code;
  final int surface;
  final int hunk;

  const Theme({
    required this.color,
    this.accent = 75,
    this.muted = 244,
    this.success = 71,
    this.warning = 179,
    this.danger = 167,
    this.border = 239,
    this.user = 117,
    this.code = 223,
    this.surface = 236,
    this.hunk = 81,
  });

  static const dark = Theme(color: true);
  static const noColor = Theme(color: false);

  String fg(int c, String s) => color ? '${Ansi.fg(c)}$s${Ansi.reset}' : s;
  String bgc(int c, String s) => color ? '${Ansi.bg(c)}$s${Ansi.reset}' : s;
  String bold(String s) => color ? '${Ansi.bold}$s${Ansi.reset}' : s;
  String dim(String s) => color ? '${Ansi.dim}$s${Ansi.reset}' : s;

  String primary(String s) => fg(accent, s);
  String ok(String s) => fg(success, s);
  String warn(String s) => fg(warning, s);
  String err(String s) => fg(danger, s);
  String subtle(String s) => fg(muted, s);
  String italic(String s) => color ? '${Ansi.italic}$s${Ansi.reset}' : s;
  String strike(String s) => color ? '${Ansi.dim}$s${Ansi.reset}' : s;
  String underline(String s) => color ? '${Ansi.underline}$s${Ansi.reset}' : s;

  /// 行内代码：带底色的小块。
  String chip(String s) => color ? '${Ansi.bg(surface)}${Ansi.fg(code)} $s ${Ansi.reset}' : ' $s ';
}

/// 行级屏幕缓冲：所有写入都按显示宽度裁切与补齐。
class Screen {
  final int cols;
  final int rows;
  final List<String> _lines;

  Screen({required this.cols, required this.rows}) : _lines = List.filled(rows, '');

  List<String> get lines => _lines;

  /// 在 (row, col) 处写入文本；不换行、不越界。
  void put(int row, int col, String text, {String? style}) {
    if (row < 0 || row >= rows || col < 0 || col >= cols) return;
    final existing = _lines[row];
    final left = padToWidth(truncateToWidth(existing, col, ellipsis: ''), col);
    final remaining = cols - col;
    final right = truncateToWidth(text, remaining, preserveAnsi: true);
    _lines[row] = '$left$right';
  }

  void clearRow(int row) {
    if (row >= 0 && row < rows) _lines[row] = '';
  }

  /// 全屏重绘指令（含清屏），用于 resize 或首次绘制。
  String renderFull() {
    final sb = StringBuffer(Ansi.syncOn);
    for (var r = 0; r < rows; r++) {
      sb.write('\x1b[${r + 1};1H\x1b[2K');
      sb.write(padToWidth(_lines[r], cols, ellipsis: ''));
    }
    sb.write(Ansi.syncOff);
    return sb.toString();
  }
}

/// 帧差异渲染器：只重写发生变化的行。
class FrameRenderer {
  List<String> _prev = const [];

  String render(Screen screen, {bool forceFull = false}) {
    final sb = StringBuffer();
    final full = forceFull || _prev.length != screen.lines.length;
    if (full) sb.write('\x1b[2J');
    sb.write(Ansi.syncOn);
    final padded = <String>[];
    for (var r = 0; r < screen.rows; r++) {
      final line = padToWidth(screen.lines[r], screen.cols, ellipsis: '');
      padded.add(line);
      if (!full && r < _prev.length && _prev[r] == line) continue;
      sb.write('\x1b[${r + 1};1H\x1b[2K$line');
    }
    sb.write(Ansi.syncOff);
    _prev = padded;
    return sb.toString();
  }

  void invalidate() => _prev = const [];
}
