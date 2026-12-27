import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

/// 从 D:\下载\1t.svg（六瓣拓扑 + 中心 1t 标志）生成深色/浅色两套图标：
/// assets/icon/1t-icon.{png,ico}（深色）与 1t-icon-light.{png,ico}（浅色）。
/// 纯 Dart 栅格化（贝塞尔展平 + 超采样），不依赖外部工具。
/// 用法：dart run tool/package/make_icon.dart [输出目录]
void main(List<String> argv) {
  final outDir = Directory(argv.isNotEmpty ? argv.first : 'assets/icon')..createSync(recursive: true);
  _buildSet(outDir, const _Palette(
    bgA: 0x18181B,
    bgB: 0x09090B,
    petal: 0xFFFFFF,
    hole: 0x0B0B0E,
    one: 0xFFFFFF,
    t: 0xD97757,
  ), '1t-icon');
  _buildSet(outDir, const _Palette(
    bgA: 0xFAFAFA,
    bgB: 0xE4E4E7,
    petal: 0x18181B,
    hole: 0xF4F4F5,
    one: 0x18181B,
    t: 0xC2410C,
  ), '1t-icon-light');
  stdout.writeln('已生成深色/浅色图标的 PNG 与 ICO 到 ${outDir.path}');
}

class _Palette {
  final int bgA, bgB, petal, hole, one, t;
  const _Palette({
    required this.bgA,
    required this.bgB,
    required this.petal,
    required this.hole,
    required this.one,
    required this.t,
  });
}

void _buildSet(Directory outDir, _Palette palette, String baseName) {
  final png256 = encodeIconPng(256, palette);
  File('${outDir.path}/$baseName.png').writeAsBytesSync(png256);
  const sizes = [16, 32, 48, 64, 128, 256];
  final pngs = [for (final s in sizes) s == 256 ? png256 : encodeIconPng(s, palette)];
  final ico = BytesBuilder();
  void u16(int v) => ico.add([v & 0xff, (v >> 8) & 0xff]);
  void u32(int v) => ico.add([v & 0xff, (v >> 8) & 0xff, (v >> 16) & 0xff, (v >> 24) & 0xff]);
  u16(0);
  u16(1);
  u16(sizes.length);
  var offset = 6 + 16 * sizes.length;
  for (var i = 0; i < sizes.length; i++) {
    final s = sizes[i];
    ico.add([s >= 256 ? 0 : s, s >= 256 ? 0 : s, 0, 0]);
    u16(1);
    u16(32);
    u32(pngs[i].length);
    u32(offset);
    offset += pngs[i].length;
  }
  for (final p in pngs) {
    ico.add(p);
  }
  File('${outDir.path}/$baseName.ico').writeAsBytesSync(ico.takeBytes());
}

final List<List<double>> _petalPolygon = _buildPetalPolygon();
final List<List<double>> _tCurve = _flattenCubic(
  const [4, 10],
  const [4, 18],
  const [9, 22],
  const [18, 22],
);
final List<List<double>> _onePolyline = const [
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

List<int> _sample(double x, double y, _Palette p, double aa) {
  // 圆角底 rx=56
  final dx = (x - 128).abs() - (128 - 56);
  final dy = (y - 128).abs() - (128 - 56);
  final ox = math.max(dx, 0.0), oy = math.max(dy, 0.0);
  final sd = math.sqrt(ox * ox + oy * oy) + math.min(math.max(dx, dy), 0.0) - 56;
  final alpha = (0.5 - sd / aa).clamp(0.0, 1.0);
  if (alpha <= 0) return const [0, 0, 0, 0];

  final t = ((x + y) / 512.0).clamp(0.0, 1.0);
  double r = _mix((p.bgA >> 16) & 0xff, (p.bgB >> 16) & 0xff, t);
  double g = _mix((p.bgA >> 8) & 0xff, (p.bgB >> 8) & 0xff, t);
  double b = _mix(p.bgA & 0xff, p.bgB & 0xff, t);

  final lx = x - 128, ly = y - 128;
  final inHole = lx * lx + ly * ly < 36 * 36;
  if (inHole) {
    r = ((p.hole >> 16) & 0xff).toDouble();
    g = ((p.hole >> 8) & 0xff).toDouble();
    b = (p.hole & 0xff).toDouble();
  } else if (_insidePetals(lx, ly)) {
    r = ((p.petal >> 16) & 0xff).toDouble();
    g = ((p.petal >> 8) & 0xff).toDouble();
    b = (p.petal & 0xff).toDouble();
  }

  // 中心 1t 标志：线宽 8，圆头圆角
  const half = 4.0;
  final edge = 0.5;
  if (_distToPolyline(lx, ly, _onePolyline) <= half + edge) {
    r = ((p.one >> 16) & 0xff).toDouble();
    g = ((p.one >> 8) & 0xff).toDouble();
    b = (p.one & 0xff).toDouble();
  } else if (_distToPolyline(lx, ly, _tPolyline) <= half + edge ||
      _distToPolyline(lx, ly, _barPolyline) <= half + edge) {
    r = ((p.t >> 16) & 0xff).toDouble();
    g = ((p.t >> 8) & 0xff).toDouble();
    b = (p.t & 0xff).toDouble();
  }
  return [r.round().clamp(0, 255), g.round().clamp(0, 255), b.round().clamp(0, 255), (alpha * 255).round()];
}

double _mix(int a, int b, double t) => (a + (b - a) * t).roundToDouble();

Uint8List encodeIconPng(int size, _Palette palette) {
  final rgba = Uint8List(size * size * 4);
  const ss = 3; // 3x3 超采样
  final scale = 256.0 / size;
  final aa = scale * ss * 0.9;
  for (var py = 0; py < size; py++) {
    for (var px = 0; px < size; px++) {
      var sr = 0, sg = 0, sb = 0, sa = 0;
      for (var sy = 0; sy < ss; sy++) {
        for (var sx = 0; sx < ss; sx++) {
          final x = (px + (sx + 0.5) / ss) * scale;
          final y = (py + (sy + 0.5) / ss) * scale;
          final c = _sample(x, y, palette, aa);
          final a = c[3];
          sr += c[0] * a;
          sg += c[1] * a;
          sb += c[2] * a;
          sa += a;
        }
      }
      final o = (py * size + px) * 4;
      if (sa == 0) continue;
      rgba[o] = (sr / sa).round().clamp(0, 255);
      rgba[o + 1] = (sg / sa).round().clamp(0, 255);
      rgba[o + 2] = (sb / sa).round().clamp(0, 255);
      rgba[o + 3] = (sa / (ss * ss)).round().clamp(0, 255);
    }
  }
  return _encodePng(size, size, rgba);
}

Uint8List _encodePng(int width, int height, Uint8List rgba) {
  final raw = BytesBuilder();
  for (var y = 0; y < height; y++) {
    raw.addByte(0);
    raw.add(Uint8List.sublistView(rgba, y * width * 4, (y + 1) * width * 4));
  }
  final idat = ZLibCodec(level: 9).encode(raw.takeBytes());
  final out = BytesBuilder();
  out.add([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  void chunk(String type, List<int> data) {
    final len = ByteData(4)..setUint32(0, data.length);
    out.add(len.buffer.asUint8List());
    final typeBytes = type.codeUnits;
    out.add(typeBytes);
    out.add(data);
    final crcInput = Uint8List.fromList([...typeBytes, ...data]);
    final crc = ByteData(4)..setUint32(0, _crc32(crcInput));
    out.add(crc.buffer.asUint8List());
  }

  final ihdr = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint8(8, 8)
    ..setUint8(9, 6)
    ..setUint8(10, 0)
    ..setUint8(11, 0)
    ..setUint8(12, 0);
  chunk('IHDR', ihdr.buffer.asUint8List());
  chunk('IDAT', idat);
  chunk('IEND', const []);
  return out.takeBytes();
}

int _crc32(List<int> data) {
  var crc = 0xFFFFFFFF;
  for (final b in data) {
    crc ^= b;
    for (var i = 0; i < 8; i++) {
      crc = (crc & 1) != 0 ? (crc >>> 1) ^ 0xEDB88320 : crc >>> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}
