import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import '../core/version.dart';
import 'terminal.dart';

/// 启动动画：在备用屏中从上到下依次显示
/// 居中图标 → 空两行 → 版本号 → 空两行 → 进度条（填充动画）。
///
/// 只在交互式 TUI 启动时调用；非 TTY 或 `ONE_T_NO_SPLASH=1` 时跳过。
Future<void> playStartupSplash({IOSink? out, Duration? frameDuration, int? frameCount}) async {
  final sink = out ?? stdout;
  final t = Terminal();
  final colorOk = t.enter();
  try {
    final cols = t.cols;
    final rows = t.rows;
    final logoCols = _pickLogoCols(cols, rows);
    final logo = _renderLogo(logoCols);
    final total = frameCount ?? 36;
    final step = frameDuration ?? const Duration(milliseconds: 26);
    for (var i = 0; i < total; i++) {
      final ratio = i / (total - 1);
      // easeOutCubic 让进度条先快后慢
      final progress = 1 - math.pow(1 - ratio, 3).toDouble();
      final fade = i < 6 ? (i + 1) / 6 : 1.0;
      sink.write(_frameString(
        cols: cols,
        rows: rows,
        logoCols: logoCols,
        logo: logo,
        fade: fade,
        progress: progress,
        color: colorOk,
      ));
      await Future<void>.delayed(step);
    }
    await Future<void>.delayed(const Duration(milliseconds: 140));
  } finally {
    t.leave();
  }
}

/// 生成一帧完整的启动画面（纯字符串，供测试与动画复用）。
String buildStartupSplashFrame({
  required int cols,
  required int rows,
  required double progress,
  bool color = true,
  double fade = 1.0,
}) {
  final logoCols = _pickLogoCols(cols, rows);
  return _frameString(
    cols: cols,
    rows: rows,
    logoCols: logoCols,
    logo: _renderLogo(logoCols),
    fade: fade,
    progress: progress,
    color: color,
  );
}

int _pickLogoCols(int cols, int rows) {
  final byWidth = (cols * 0.34).round();
  final byHeight = rows > 12 ? (rows - 10) * 2 : 16;
  return math.max(12, math.min(30, math.min(byWidth, byHeight)));
}

String _frameString({
  required int cols,
  required int rows,
  required int logoCols,
  required List<_Pixel?> logo,
  required double fade,
  required double progress,
  required bool color,
}) {
  final logoRows = logoCols ~/ 2;
  final lines = <String>[];
  for (var y = 0; y < logoRows; y++) {
    final plain = _logoLine(logo, logoCols, y, fade, color);
    final left = math.max(0, (cols - logoCols) ~/ 2);
    lines.add('${' ' * left}$plain');
  }
  // 图标下方空两行
  lines.add('');
  lines.add('');
  final versionPlain = '1t-code  v$appVersion';
  final versionColored = color
      ? '\x1b[38;2;217;119;87m\x1b[1m1t-code\x1b[0m  \x1b[38;2;150;150;160mv$appVersion\x1b[0m'
      : versionPlain;
  lines.add('${' ' * math.max(0, (cols - versionPlain.length) ~/ 2)}$versionColored');
  // 版本号下方空两行
  lines.add('');
  lines.add('');
  final barW = math.max(12, math.min(40, cols - 12));
  final ratio = progress.clamp(0.0, 1.0);
  final filled = (ratio * barW).round();
  final pct = '${(ratio * 100).round().toString().padLeft(3)}%';
  final barPlain = '[${'█' * filled}${'░' * (barW - filled)}] $pct';
  final barColored = color
      ? '\x1b[38;2;217;119;87m[\x1b[38;2;229;138;108m${'█' * filled}\x1b[38;2;58;58;66m${'░' * (barW - filled)}\x1b[38;2;217;119;87m]\x1b[0m \x1b[38;2;150;150;160m$pct\x1b[0m'
      : barPlain;
  lines.add('${' ' * math.max(0, (cols - barPlain.length) ~/ 2)}$barColored');

  final contentRows = lines.length;
  final top = math.max(1, (rows - contentRows) ~/ 2);
  final sb = StringBuffer('\x1b[2J\x1b[H');
  for (var i = 0; i < top; i++) {
    sb.write('\r\n');
  }
  sb.write(lines.join('\r\n'));
  sb.write('\x1b[0m');
  return sb.toString();
}

String _logoLine(List<_Pixel?> grid, int n, int row, double fade, bool color) {
  if (!color) {
    final sb = StringBuffer();
    for (var x = 0; x < n; x++) {
      final top = grid[(row * 2) * n + x];
      final bottom = grid[(row * 2 + 1) * n + x];
      final a = math.max(top?.coverage ?? 0, bottom?.coverage ?? 0);
      final bright = math.max(top?.luma ?? 0, bottom?.luma ?? 0);
      if (a < 0.2 || bright < 90) {
        sb.write(' ');
      } else if (bright > 200) {
        sb.write('█');
      } else if (bright > 140) {
        sb.write('▓');
      } else {
        sb.write('░');
      }
    }
    return sb.toString();
  }
  final sb = StringBuffer();
  String c(_Pixel p) => '${(p.r * fade).round().clamp(0, 255)};${(p.g * fade).round().clamp(0, 255)};${(p.b * fade).round().clamp(0, 255)}';
  for (var x = 0; x < n; x++) {
    final top = grid[(row * 2) * n + x];
    final bottom = grid[(row * 2 + 1) * n + x];
    final t = top != null && top.coverage >= 0.45 ? top : null;
    final b = bottom != null && bottom.coverage >= 0.45 ? bottom : null;
    if (t == null && b == null) {
      sb.write(' ');
    } else if (t != null && b != null) {
      sb.write('\x1b[38;2;${c(t)}m\x1b[48;2;${c(b)}m▀');
    } else if (t != null) {
      sb.write('\x1b[38;2;${c(t)}m\x1b[49m▀');
    } else {
      sb.write('\x1b[38;2;${c(b!)}m▀');
    }
  }
  if (fade < 1.0) {
    // 淡入期间未着色格子会透出终端默认背景，这里用空格保形
  }
  sb.write('\x1b[0m');
  return sb.toString();
}

class _Pixel {
  final int r, g, b;
  final double coverage;
  const _Pixel(this.r, this.g, this.b, this.coverage);

  double get luma => 0.299 * r + 0.587 * g + 0.114 * b;
}

List<_Pixel?> _renderLogo(int n) {
  final grid = List<_Pixel?>.filled(n * n, null);
  const ss = 2;
  final scale = 256.0 / n;
  final aa = scale * ss * 0.9;
  for (var py = 0; py < n; py++) {
    for (var px = 0; px < n; px++) {
      var sr = 0.0, sg = 0.0, sb = 0.0, sa = 0.0;
      var cov = 0.0;
      for (var sy = 0; sy < ss; sy++) {
        for (var sx = 0; sx < ss; sx++) {
          final x = (px + (sx + 0.5) / ss) * scale;
          final y = (py + (sy + 0.5) / ss) * scale;
          final s = _sampleIcon(x, y, aa);
          sr += s.$1 * s.$4;
          sg += s.$2 * s.$4;
          sb += s.$3 * s.$4;
          sa += s.$4;
          cov += s.$4;
        }
      }
      if (sa <= 0.01) continue;
      grid[py * n + px] = _Pixel(
        (sr / sa).round().clamp(0, 255),
        (sg / sa).round().clamp(0, 255),
        (sb / sa).round().clamp(0, 255),
        cov / (ss * ss),
      );
    }
  }
  return grid;
}

final List<List<double>> _petalPolygon = _buildPetalPolygon();
final List<List<double>> _tCurve = _flattenCubic(const [4, 10], const [4, 18], const [9, 22], const [18, 22]);
const List<List<double>> _onePolyline = [
  [-20.0, -14.0],
  [-8.0, -24.0],
  [-8.0, 20.0],
];
final List<List<double>> _tPolyline = [
  const [4.0, -24.0],
  const [4.0, 10.0],
  ..._tCurve,
];
const List<List<double>> _barPolyline = [
  [-6.0, -2.0],
  [18.0, -2.0],
];

List<List<double>> _flattenCubic(List<double> p0, List<double> p1, List<double> p2, List<double> p3) {
  final pts = <List<double>>[];
  const steps = 16;
  for (var i = 1; i <= steps; i++) {
    final t = i / steps;
    final mt = 1 - t;
    final x = mt * mt * mt * p0[0] + 3 * mt * mt * t * p1[0] + 3 * mt * t * t * p2[0] + t * t * t * p3[0];
    final y = mt * mt * mt * p0[1] + 3 * mt * mt * t * p1[1] + 3 * mt * t * t * p2[1] + t * t * t * p3[1];
    pts.add([x, y]);
  }
  return pts;
}

List<List<double>> _buildPetalPolygon() {
  final pts = <List<double>>[];
  var cur = [0.0, -92.0];
  pts.add(cur);
  void cubic(List<double> c1, List<double> c2, List<double> end) {
    pts.addAll(_flattenCubic(cur, c1, c2, end));
    cur = end;
  }

  cubic([28, -92], [48, -72], [48, -46]);
  cubic([48, -28], [36, -12], [20, -6]);
  cubic([12, -3], [6, 2], [4, 10]);
  pts.add([-12.0, 10.0]);
  cur = [-12.0, 10.0];
  cubic([-8, -8], [4, -20], [20, -28]);
  cubic([30, -33], [34, -40], [34, -48]);
  cubic([34, -63], [20, -78], [0, -78]);
  pts.add([0.0, -92.0]);
  return pts;
}

bool _pointInPolygon(double x, double y, List<List<double>> poly) {
  var inside = false;
  for (var i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    final xi = poly[i][0], yi = poly[i][1];
    final xj = poly[j][0], yj = poly[j][1];
    if (((yi > y) != (yj > y)) && (x < (xj - xi) * (y - yi) / (yj - yi) + xi)) {
      inside = !inside;
    }
  }
  return inside;
}

bool _insidePetals(double lx, double ly) {
  final dist2 = lx * lx + ly * ly;
  if (dist2 < 36 * 36 || dist2 > 96 * 96) return false;
  for (var k = 0; k < 6; k++) {
    final angle = k * math.pi / 3;
    final cosA = math.cos(-angle), sinA = math.sin(-angle);
    final rx = lx * cosA - ly * sinA;
    final ry = lx * sinA + ly * cosA;
    if (_pointInPolygon(rx, ry, _petalPolygon)) return true;
  }
  return false;
}

double _distToPolyline(double x, double y, List<List<double>> pts) {
  var best = double.infinity;
  for (var i = 0; i < pts.length - 1; i++) {
    final ax = pts[i][0], ay = pts[i][1];
    final bx = pts[i + 1][0], by = pts[i + 1][1];
    final pax = x - ax, pay = y - ay;
    final bax = bx - ax, bay = by - ay;
    final len2 = bax * bax + bay * bay;
    final h = len2 == 0 ? 0.0 : ((pax * bax + pay * bay) / len2).clamp(0.0, 1.0);
    final dx = pax - bax * h;
    final dy = pay - bay * h;
    final d = dx * dx + dy * dy;
    if (d < best) best = d;
  }
  return math.sqrt(best);
}

/// 采样图标（深色主题调色板）：返回 (r, g, b, alpha)。
(double, double, double, double) _sampleIcon(double x, double y, double aa) {
  const bgA = 0x18181B, bgB = 0x09090B, petal = 0xFFFFFF, hole = 0x0B0B0E, one = 0xFFFFFF, t = 0xD97757;
  const radius = 56.0;
  final dx = (x - 128).abs() - (128 - radius);
  final dy = (y - 128).abs() - (128 - radius);
  final ox = math.max(dx, 0.0), oy = math.max(dy, 0.0);
  final sd = math.sqrt(ox * ox + oy * oy) + math.min(math.max(dx, dy), 0.0) - radius;
  final alpha = (0.5 - sd / aa).clamp(0.0, 1.0);
  if (alpha <= 0) return (0, 0, 0, 0);

  final mixT = ((x + y) / 512.0).clamp(0.0, 1.0);
  var r = ((bgA >> 16) & 0xff) + (((bgB >> 16) & 0xff) - ((bgA >> 16) & 0xff)) * mixT;
  var g = ((bgA >> 8) & 0xff) + (((bgB >> 8) & 0xff) - ((bgA >> 8) & 0xff)) * mixT;
  var b = (bgA & 0xff) + ((bgB & 0xff) - (bgA & 0xff)) * mixT;

  final lx = x - 128, ly = y - 128;
  final inHole = lx * lx + ly * ly < 36 * 36;
  if (inHole) {
    r = ((hole >> 16) & 0xff).toDouble();
    g = ((hole >> 8) & 0xff).toDouble();
    b = (hole & 0xff).toDouble();
  } else if (_insidePetals(lx, ly)) {
    r = ((petal >> 16) & 0xff).toDouble();
    g = ((petal >> 8) & 0xff).toDouble();
    b = (petal & 0xff).toDouble();
  }

  const half = 4.0;
  const edge = 0.5;
  if (_distToPolyline(lx, ly, _onePolyline) <= half + edge) {
    r = ((one >> 16) & 0xff).toDouble();
    g = ((one >> 8) & 0xff).toDouble();
    b = (one & 0xff).toDouble();
  } else if (_distToPolyline(lx, ly, _tPolyline) <= half + edge ||
      _distToPolyline(lx, ly, _barPolyline) <= half + edge) {
    r = ((t >> 16) & 0xff).toDouble();
    g = ((t >> 8) & 0xff).toDouble();
    b = (t & 0xff).toDouble();
  }
  return (r, g, b, alpha);
}
