import 'dart:convert';
import 'dart:io';

import '../core/models.dart';
import 'sixel.dart';

const int maxImageBytes = 3 * 1024 * 1024;

enum ImageProtocol { none, kitty, iterm2, sixel }

/// 根据环境变量探测终端图片协议（Kitty graphics / iTerm2 inline image）。
ImageProtocol detectImageProtocol([Map<String, String>? env]) {
  final e = env ?? Platform.environment;
  if ((e['TERM'] ?? '').contains('kitty') || (e['KITTY_WINDOW_ID'] ?? '').isNotEmpty) {
    return ImageProtocol.kitty;
  }
  if ((e['TERM_PROGRAM'] ?? '') == 'iTerm.app' || (e['TERM_PROGRAM'] ?? '') == 'WezTerm') {
    return ImageProtocol.iterm2;
  }
  if ((e['TERM'] ?? '').startsWith('xterm-kitty')) return ImageProtocol.kitty;
  final term = e['TERM'] ?? '';
  if (e['SIXEL'] == '1' || term.contains('sixel') || term.startsWith('foot') || term.contains('mlterm') || term.contains('contour')) {
    return ImageProtocol.sixel;
  }
  return ImageProtocol.none;
}

String mediaTypeForPath(String path) {
  final lower = path.toLowerCase();
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
  if (lower.endsWith('.gif')) return 'image/gif';
  if (lower.endsWith('.webp')) return 'image/webp';
  return '';
}

/// 读取图片为 ImageAttachment；校验格式与大小。
Future<ImageAttachment> loadImageAttachment(String cwd, String path) async {
  final abs = path.startsWith('/') || RegExp(r'^[A-Za-z]:[\\/]').hasMatch(path)
      ? path
      : '$cwd${Platform.pathSeparator}$path';
  final mime = mediaTypeForPath(abs);
  if (mime.isEmpty) {
    throw FormatException('不支持的图片格式（支持 png / jpg / gif / webp）：$path');
  }
  final f = File(abs);
  if (!await f.exists()) throw FileSystemException('图片不存在', abs);
  final len = await f.length();
  if (len > maxImageBytes) {
    throw FormatException('图片过大（${(len / 1024 / 1024).toStringAsFixed(1)}MB，上限 3MB）：$path');
  }
  final bytes = await f.readAsBytes();
  return ImageAttachment(mediaType: mime, base64: base64Encode(bytes));
}

/// Kitty graphics 协议：分块传输 base64 并以光标位置放置。
String kittyImageSequence(String base64, {int columns = 40}) {
  final sb = StringBuffer();
  const chunk = 4096;
  for (var i = 0; i < base64.length; i += chunk) {
    final part = base64.substring(i, i + chunk > base64.length ? base64.length : i + chunk);
    final more = i + chunk < base64.length ? 1 : 0;
    sb.write('\x1b_G');
    if (i == 0) {
      sb.write('a=T,f=100,c=$columns,m=$more;');
    } else {
      sb.write('m=$more;');
    }
    sb.write(part);
    sb.write('\x1b\\');
  }
  return sb.toString();
}

/// iTerm2 inline image 协议（WezTerm 兼容）。
String iterm2ImageSequence(String base64, {int columns = 40, int rows = 20}) {
  return '\x1b]1337;File=inline=1;size=${base64.length};width=$columns;height=$rows;preserveAspectRatio=1:$base64\x07';
}

String encodeImageForTerminal(ImageProtocol protocol, String base64, {int columns = 40}) {
  switch (protocol) {
    case ImageProtocol.kitty:
      return kittyImageSequence(base64, columns: columns);
    case ImageProtocol.iterm2:
      return iterm2ImageSequence(base64, columns: columns);
    case ImageProtocol.sixel:
      return sixelFromPngBase64(base64) ?? '';
    case ImageProtocol.none:
      return '';
  }
}
