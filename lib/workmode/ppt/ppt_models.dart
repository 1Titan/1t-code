import 'dart:typed_data';

/// Error raised by the PPT service/tools. [message] is shown to the model
/// and the user as-is.
class PptException implements Exception {
  PptException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// One slide's text, parsed from the pptx XML (no PowerPoint needed).
class PptSlide {
  const PptSlide({
    required this.index,
    required this.title,
    this.subtitle = '',
    this.bullets = const [],
    this.notes = '',
    this.shapeTexts = const [],
  });

  /// 1-based slide index in presentation order.
  final int index;

  /// Text of the title placeholder (may be empty).
  final String title;

  /// Text of the subtitle placeholder (may be empty).
  final String subtitle;

  /// Body lines: paragraphs of every non-title placeholder/text shape.
  final List<String> bullets;

  /// Speaker notes (may be empty).
  final String notes;

  /// Every text shape on the slide, joined paragraph runs per shape.
  final List<String> shapeTexts;

  /// All text on the slide as one searchable string.
  String get plainText => [
    if (title.isNotEmpty) title,
    if (subtitle.isNotEmpty) subtitle,
    ...bullets,
    ...shapeTexts,
  ].join('\n');

  /// Human/model readable outline of this slide.
  String toText() {
    final b = StringBuffer();
    final head = title.isNotEmpty ? title : (bullets.isNotEmpty ? bullets.first : '(无标题)');
    b.writeln('第 $index 页: $head');
    if (subtitle.isNotEmpty) b.writeln('  副标题: $subtitle');
    final bodyLines = bullets.isNotEmpty
        ? bullets
        : shapeTexts.where((t) => t != title && t != subtitle);
    for (final line in bodyLines) {
      for (final part in line.split('\n')) {
        if (part.trim().isNotEmpty) b.writeln('  - ${part.trim()}');
      }
    }
    if (notes.trim().isNotEmpty) {
      b.writeln('  备注: ${notes.trim().replaceAll('\n', ' / ')}');
    }
    return b.toString().trimRight();
  }
}

/// Text outline of a whole presentation.
class PptOutline {
  const PptOutline({
    required this.path,
    required this.slides,
    this.slideWidthEmu,
    this.slideHeightEmu,
  });

  final String path;
  final List<PptSlide> slides;
  final int? slideWidthEmu;
  final int? slideHeightEmu;

  int get slideCount => slides.length;

  /// Ratio like `16:9`, when the slide size is known.
  String? get aspectRatio {
    final w = slideWidthEmu;
    final h = slideHeightEmu;
    if (w == null || h == null || w <= 0 || h <= 0) return null;
    final r = w / h;
    if ((r - 16 / 9).abs() < 0.02) return '16:9';
    if ((r - 4 / 3).abs() < 0.02) return '4:3';
    return '${(r * 100).round()}:100';
  }

  /// Outline text for the model, optionally limited to [slides] (1-based).
  String format({List<int>? onlySlides}) {
    final b = StringBuffer();
    final ratio = aspectRatio;
    b.writeln('文件: $path');
    b.writeln('共 $slideCount 页${ratio == null ? '' : '（比例 $ratio）'}');
    final wanted = onlySlides?.toSet();
    for (final s in slides) {
      if (wanted != null && !wanted.contains(s.index)) continue;
      b.writeln(s.toText());
    }
    return b.toString().trimRight();
  }
}

/// A rendered slide PNG.
class PptSlideImage {
  const PptSlideImage({
    required this.slide,
    required this.path,
    required this.width,
    required this.height,
    required this.bytes,
  });

  /// 1-based slide index.
  final int slide;
  final String path;
  final int width;
  final int height;
  final Uint8List bytes;
}

/// Result of a structured edit action, from the edit script.
class PptEditResult {
  const PptEditResult({
    required this.action,
    required this.summary,
    required this.affectedSlides,
    required this.slideCount,
  });

  final String action;
  final String summary;

  /// 1-based slides that changed (or the neighbour after a delete).
  final List<int> affectedSlides;
  final int slideCount;
}

/// Reads width/height from a PNG's IHDR chunk; null when not a PNG.
({int width, int height})? pngDimensions(Uint8List bytes) {
  if (bytes.length < 24) return null;
  const sig = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  for (var i = 0; i < sig.length; i++) {
    if (bytes[i] != sig[i]) return null;
  }
  final data = ByteData.sublistView(bytes);
  return (width: data.getUint32(16), height: data.getUint32(20));
}
