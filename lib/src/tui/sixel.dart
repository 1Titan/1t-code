import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// 解码后的 RGBA 图像（每像素 4 字节 R,G,B,A）。
class RgbaImage {
  final int width;
  final int height;
  final Uint8List rgba;
  const RgbaImage(this.width, this.height, this.rgba);

  int pixelAt(int x, int y) {
    final i = (y * width + x) * 4;
    final r = rgba[i], g = rgba[i + 1], b = rgba[i + 2], a = rgba[i + 3];
    return (a << 24) | (r << 16) | (g << 8) | b;
  }
}

int _paeth(int a, int b, int c) {
  final p = a + b - c;
  final pa = (p - a).abs();
  final pb = (p - b).abs();
  final pc = (p - c).abs();
  if (pa <= pb && pa <= pc) return a;
  if (pb <= pc) return b;
  return c;
}

/// 纯 Dart PNG 解码：支持 8 位深、非隔行的灰度(0)/RGB(2)/索引色(3)/灰度+Alpha(4)/RGBA(6)。
/// 不支持的格式返回 null。
RgbaImage? decodePng(Uint8List bytes) {
  if (bytes.length < 33) return null;
  const sig = [137, 80, 78, 71, 13, 10, 26, 10];
  for (var i = 0; i < 8; i++) {
    if (bytes[i] != sig[i]) return null;
  }
  final data = ByteData.sublistView(bytes);
  var pos = 8;
  int? width, height, colorType, bitDepth;
  final idat = BytesBuilder(copy: false);
  List<int>? palette;
  List<int>? trns;
  var interlace = 0;
  while (pos + 8 <= bytes.length) {
    final len = data.getUint32(pos);
    final type = String.fromCharCodes(bytes.sublist(pos + 4, pos + 8));
    final bodyStart = pos + 8;
    if (bodyStart + len > bytes.length) return null;
    switch (type) {
      case 'IHDR':
        width = data.getUint32(bodyStart);
        height = data.getUint32(bodyStart + 4);
        bitDepth = bytes[bodyStart + 8];
        colorType = bytes[bodyStart + 9];
        interlace = bytes[bodyStart + 12];
      case 'PLTE':
        palette = bytes.sublist(bodyStart, bodyStart + len);
      case 'tRNS':
        trns = bytes.sublist(bodyStart, bodyStart + len);
      case 'IDAT':
        idat.add(bytes.sublist(bodyStart, bodyStart + len));
      case 'IEND':
        pos = bytes.length;
        continue;
      default:
        break;
    }
    pos = bodyStart + len + 4; // 跳过 CRC
  }
  if (width == null || height == null || colorType == null || bitDepth != 8 || interlace != 0) return null;
  if (width <= 0 || height <= 0 || width * height > 16 * 1024 * 1024) return null;
  final channels = switch (colorType) {
    0 => 1,
    2 => 3,
    3 => 1,
    4 => 2,
    6 => 4,
    _ => 0,
  };
  if (channels == 0) return null;
  if (colorType == 3 && palette == null) return null;

  List<int> raw;
  try {
    raw = ZLibCodec().decoder.convert(idat.takeBytes());
  } on Object {
    return null;
  }
  final stride = width * channels;
  if (raw.length < height * (stride + 1)) return null;
  final pixels = Uint8List(height * stride);
  var rp = 0;
  for (var y = 0; y < height; y++) {
    final filter = raw[rp++];
    final rowStart = y * stride;
    for (var x = 0; x < stride; x++) {
      final cur = raw[rp++];
      final a = x >= channels ? pixels[rowStart + x - channels] : 0;
      final b = y > 0 ? pixels[rowStart - stride + x] : 0;
      final c = (x >= channels && y > 0) ? pixels[rowStart - stride + x - channels] : 0;
      final v = switch (filter) {
        0 => cur,
        1 => cur + a,
        2 => cur + b,
        3 => cur + ((a + b) >> 1),
        4 => cur + _paeth(a, b, c),
        _ => cur,
      };
      pixels[rowStart + x] = v & 0xff;
    }
  }
  final out = Uint8List(width * height * 4);
  for (var i = 0; i < width * height; i++) {
    int r, g, b, a = 255;
    switch (colorType) {
      case 0:
        r = g = b = pixels[i];
      case 2:
        r = pixels[i * 3];
        g = pixels[i * 3 + 1];
        b = pixels[i * 3 + 2];
      case 3:
        final idx = pixels[i];
        if (idx * 3 + 2 >= palette!.length) return null;
        r = palette[idx * 3];
        g = palette[idx * 3 + 1];
        b = palette[idx * 3 + 2];
        if (trns != null && idx < trns.length) a = trns[idx];
      case 4:
        r = g = b = pixels[i * 2];
        a = pixels[i * 2 + 1];
      default: // 6
        r = pixels[i * 4];
        g = pixels[i * 4 + 1];
        b = pixels[i * 4 + 2];
        a = pixels[i * 4 + 3];
    }
    out[i * 4] = r;
    out[i * 4 + 1] = g;
    out[i * 4 + 2] = b;
    out[i * 4 + 3] = a;
  }
  return RgbaImage(width, height, out);
}

/// 把 RGBA 图像编码为 Sixel：每通道量化到 6 级（最多 216 色），RLE 压缩，透明像素不绘制。
String encodeSixel(RgbaImage img, {int maxColors = 216}) {
  final w = img.width, h = img.height;
  final keys = quantizedKeys(img.rgba, w * h);
  // key → 调色板下标 → 代表色
  final paletteIndex = <int, int>{};
  final colors = <int>[];
  for (var i = 0; i < w * h; i++) {
    final k = keys[i];
    if (k < 0) continue;
    if (!paletteIndex.containsKey(k)) {
      paletteIndex[k] = colors.length;
      // 由 key 还原代表色：r=g=b 的 6 级量化值
      final r = (k ~/ 36) * 51, g = ((k ~/ 6) % 6) * 51, b = (k % 6) * 51;
      colors.add((r << 16) | (g << 8) | b);
    }
  }
  final sb = StringBuffer();
  sb.write('\x1bPq"1;1;$w;$h');
  for (var c = 0; c < colors.length; c++) {
    final rgb = colors[c];
    final r = (((rgb >> 16) & 0xff) * 100 / 255).round();
    final g = (((rgb >> 8) & 0xff) * 100 / 255).round();
    final b = ((rgb & 0xff) * 100 / 255).round();
    sb.write('#$c;2;$r;$g;$b');
  }
  for (var y0 = 0; y0 < h; y0 += 6) {
    final bands = (h - y0) < 6 ? h - y0 : 6;
    final used = <int>{};
    for (var y = y0; y < y0 + bands; y++) {
      for (var x = 0; x < w; x++) {
        final k = keys[y * w + x];
        if (k >= 0) used.add(paletteIndex[k]!);
      }
    }
    final sorted = used.toList()..sort();
    for (var k = 0; k < sorted.length; k++) {
      final color = sorted[k];
      sb.write('#$color');
      var runChar = -1;
      var runLen = 0;
      void flush() {
        if (runLen <= 0) return;
        if (runLen > 3) {
          sb.write('!$runLen${String.fromCharCode(63 + runChar)}');
        } else {
          sb.write(String.fromCharCode(63 + runChar) * runLen);
        }
        runLen = 0;
      }

      for (var x = 0; x < w; x++) {
        var bits = 0;
        for (var dy = 0; dy < bands; dy++) {
          final k = keys[(y0 + dy) * w + x];
          if (k >= 0 && paletteIndex[k] == color) bits |= 1 << dy;
        }
        if (bits == runChar) {
          runLen++;
        } else {
          flush();
          runChar = bits;
          runLen = 1;
        }
      }
      flush();
      sb.write(r'$');
    }
    sb.write('-');
  }
  sb.write('\x1b\\');
  return sb.toString();
}

/// 每个像素的量化 key（0..215），透明像素为 -1。
Int32List quantizedKeys(Uint8List rgba, int pixelCount) {
  final out = Int32List(pixelCount);
  for (var i = 0; i < pixelCount; i++) {
    if (rgba[i * 4 + 3] < 128) {
      out[i] = -1;
      continue;
    }
    final r = _level(rgba[i * 4]);
    final g = _level(rgba[i * 4 + 1]);
    final b = _level(rgba[i * 4 + 2]);
    out[i] = r * 36 + g * 6 + b;
  }
  return out;
}

int _level(int v) {
  const levels = [0, 51, 102, 153, 204, 255];
  var best = 0, bestD = 999;
  for (var i = 0; i < levels.length; i++) {
    final d = (levels[i] - v).abs();
    if (d < bestD) {
      bestD = d;
      best = i;
    }
  }
  return best;
}

/// 从 base64 PNG 生成 Sixel 序列；无法解码返回 null。
String? sixelFromPngBase64(String base64) {
  try {
    final bytes = base64Decode(base64);
    final img = decodePng(bytes);
    if (img == null) return null;
    return encodeSixel(img);
  } on FormatException {
    return null;
  }
}
