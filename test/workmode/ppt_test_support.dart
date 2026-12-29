import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:baocode/workmode/workmode.dart';
import 'package:path/path.dart' as p;

/// A valid 1x1 transparent PNG (used as fake rendered slide bytes).
final Uint8List kTestPngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

/// In-memory [PptService] for tool tests: keeps outlines by path, applies
/// edit actions to them, and returns [kTestPngBytes] for every rendered page.
class FakePptService extends PptService {
  FakePptService({
    super.tempRoot,
    this.fakePowerPoint = true,
    Map<String, PptOutline>? outlines,
  }) : outlines = outlines ?? {};

  final bool fakePowerPoint;
  final Map<String, PptOutline> outlines;

  final List<List<int>?> renderCalls = [];
  final List<String> createCalls = [];
  final List<Map<String, Object?>> editCalls = [];
  int createSlideCount = 0;

  /// When set, render throws this message as a [PptException].
  String? failRenderWith;
  bool failEdit = false;

  @override
  bool get powerPointAvailable => fakePowerPoint;

  @override
  Future<PptOutline> outline(String pptxPath) async {
    final o = outlines[p.normalize(p.absolute(pptxPath))];
    if (o == null) throw PptException('PPT 文件不存在: $pptxPath');
    return o;
  }

  @override
  Future<List<PptSlideImage>> render(
    String pptxPath, {
    List<int>? slides,
    int width = 1280,
    int? height,
  }) async {
    renderCalls.add(slides);
    if (failRenderWith != null) throw PptException(failRenderWith!);
    final abs = p.normalize(p.absolute(pptxPath));
    final o = outlines[abs];
    final count = o?.slideCount ?? slides?.length ?? 1;
    final wanted = slides ?? [for (var i = 1; i <= count; i++) i];
    final h = height ?? (width * 9 / 16).round();
    return [
      for (final s in wanted)
        PptSlideImage(
          slide: s,
          path: p.join(
            tempRoot?.path ?? Directory.systemTemp.path,
            'slide-${s.toString().padLeft(2, '0')}.png',
          ),
          width: width,
          height: h,
          bytes: kTestPngBytes,
        ),
    ];
  }

  @override
  Future<String> create(String outlineJsonPath, String outPptx) async {
    final abs = p.normalize(p.absolute(outPptx));
    createCalls.add(abs);
    if (!fakePowerPoint) {
      throw PptException('PowerPoint 不可用/未安装：无法创建');
    }
    final raw = jsonDecode(File(outlineJsonPath).readAsStringSync());
    final slides = raw is List
        ? raw
        : (raw as Map)['slides'] as List? ?? const [];
    final parsed = <PptSlide>[];
    var i = 0;
    for (final item in slides) {
      i++;
      final m = (item as Map).cast<String, Object?>();
      parsed.add(
        PptSlide(
          index: i,
          title: '${m['title'] ?? ''}',
          subtitle: '${m['subtitle'] ?? ''}',
          bullets: [for (final b in (m['bullets'] as List? ?? const [])) '$b'],
          notes: '${m['notes'] ?? ''}',
        ),
      );
    }
    createSlideCount = parsed.length;
    outlines[abs] = PptOutline(path: abs, slides: parsed);
    File(abs).writeAsBytesSync([0]);
    return '已创建 $abs（${parsed.length} 页）';
  }

  @override
  Future<PptEditResult> editAction(
    String pptxPath,
    String actionJsonPath,
  ) async {
    if (failEdit) throw PptException('PowerPoint 不可用/未安装：无法编辑');
    final abs = p.normalize(p.absolute(pptxPath));
    final act = (jsonDecode(File(actionJsonPath).readAsStringSync()) as Map)
        .cast<String, Object?>();
    editCalls.add(act);
    final action = '${act['action']}';
    final o = outlines[abs];
    if (o == null) throw PptException('PPT 文件不存在: $pptxPath');
    final slides = List<PptSlide>.of(o.slides);
    var affected = <int>[];
    var summary = '';

    switch (action) {
      case 'update_slide':
      case 'set_title':
        final idx = (act['slide'] as num).toInt();
        if (idx < 1 || idx > slides.length) {
          throw PptException('slide $idx out of range (1..${slides.length})');
        }
        final cur = slides[idx - 1];
        slides[idx - 1] = PptSlide(
          index: idx,
          title: act['title'] != null ? '${act['title']}' : cur.title,
          subtitle: cur.subtitle,
          bullets: act['bullets'] != null
              ? [for (final b in act['bullets'] as List) '$b']
              : cur.bullets,
          notes: act['notes'] != null ? '${act['notes']}' : cur.notes,
        );
        affected = [idx];
        summary = 'updated slide $idx';
      case 'replace_text':
        final find = '${act['find']}';
        final repl = '${act['replace'] ?? ''}';
        for (var i = 0; i < slides.length; i++) {
          final s = slides[i];
          String r(String v) => v.replaceAll(find, repl);
          final has =
              s.title.contains(find) ||
              s.bullets.any((b) => b.contains(find)) ||
              s.notes.contains(find);
          if (has) {
            slides[i] = PptSlide(
              index: s.index,
              title: r(s.title),
              subtitle: r(s.subtitle),
              bullets: s.bullets.map(r).toList(),
              notes: r(s.notes),
            );
            affected.add(i + 1);
          }
        }
        summary = 'replaced occurrences';
      case 'add_slide':
        final after = (act['afterSlide'] as num?)?.toInt() ?? slides.length;
        final pos = after.clamp(1, slides.length) + 1;
        slides.insert(
          pos - 1,
          PptSlide(
            index: pos,
            title: '${act['title'] ?? ''}',
            bullets: [
              for (final b in (act['bullets'] as List? ?? const [])) '$b',
            ],
            notes: '${act['notes'] ?? ''}',
          ),
        );
        for (var i = 0; i < slides.length; i++) {
          final s = slides[i];
          slides[i] = PptSlide(
            index: i + 1,
            title: s.title,
            subtitle: s.subtitle,
            bullets: s.bullets,
            notes: s.notes,
          );
        }
        affected = [pos];
        summary = 'added slide at position $pos';
      case 'delete_slide':
        final idx = (act['slide'] as num).toInt();
        if (slides.length <= 1)
          throw PptException('cannot delete the only slide');
        slides.removeAt(idx - 1);
        for (var i = 0; i < slides.length; i++) {
          final s = slides[i];
          slides[i] = PptSlide(
            index: i + 1,
            title: s.title,
            subtitle: s.subtitle,
            bullets: s.bullets,
            notes: s.notes,
          );
        }
        affected = [idx > slides.length ? slides.length : idx];
        summary = 'deleted slide $idx';
      case 'set_layout':
        final idx = (act['slide'] as num).toInt();
        affected = [idx];
        summary = 'set layout of slide $idx';
      default:
        throw PptException('unsupported action: $action');
    }
    outlines[abs] = PptOutline(
      path: abs,
      slides: slides,
      slideWidthEmu: o.slideWidthEmu,
      slideHeightEmu: o.slideHeightEmu,
    );
    return PptEditResult(
      action: action,
      summary: summary,
      affectedSlides: affected,
      slideCount: slides.length,
    );
  }
}

/// Serializes PowerPoint COM work across test files: `flutter test` runs test
/// files in parallel isolates, and concurrent PowerPoint automation makes COM
/// fail with "The RPC server is unavailable" (0x800706BA). COM tests take
/// this cross-process lock (an exclusively created lock file in the temp dir)
/// for the duration of their COM calls.
class PptComLock {
  PptComLock._(this._file);

  final File _file;

  Future<void> release() async {
    try {
      if (_file.existsSync()) _file.deleteSync();
    } catch (_) {
      // Best effort: a stale lock is broken by age on the next acquire.
    }
  }
}

const _pptComLockPath = '1t-code-ppt-com.test.lock';
const _pptComStaleAfter = Duration(minutes: 6);

Future<PptComLock> acquirePptComLock({
  Duration timeout = const Duration(minutes: 4),
}) async {
  final file = File(p.join(Directory.systemTemp.path, _pptComLockPath));
  final watch = Stopwatch()..start();
  while (true) {
    try {
      file.createSync(exclusive: true);
      file.writeAsStringSync(
        '${pid} ${DateTime.now().toIso8601String()}',
        flush: true,
      );
      return PptComLock._(file);
    } on FileSystemException {
      try {
        final age = DateTime.now().difference(file.lastModifiedSync());
        if (age > _pptComStaleAfter) {
          file.deleteSync();
          continue;
        }
      } catch (_) {
        // The holder released it between the create and the stat: retry.
        continue;
      }
      if (watch.elapsed > timeout) {
        throw StateError('Timed out waiting for the PPT COM test lock');
      }
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
  }
}

Future<T> withPptComLock<T>(
  Future<T> Function() body, {
  Duration timeout = const Duration(minutes: 4),
}) async {
  final lock = await acquirePptComLock(timeout: timeout);
  try {
    return await body();
  } finally {
    await lock.release();
  }
}

/// Builds a simple outline with [count] slides titled `Slide N`.
PptOutline makeOutline(String path, int count) => PptOutline(
  path: path,
  slides: [
    for (var i = 1; i <= count; i++)
      PptSlide(index: i, title: '标题 $i', bullets: ['要点 ${i}a', '要点 ${i}b']),
  ],
  slideWidthEmu: 12192000,
  slideHeightEmu: 6858000,
);
