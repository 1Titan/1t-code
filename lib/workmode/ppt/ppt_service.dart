import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import 'ppt_models.dart';
import 'ppt_zip.dart';

export 'ppt_models.dart';
export 'ppt_zip.dart' show parsePptxOutline;

/// Service behind the PPT tools: pure-Dart outline parsing (zip + XML) and
/// PowerPoint COM operations (render / create / edit) driven through the
/// bundled PowerShell scripts in `assets/workmode/`.
///
/// The outline never needs PowerPoint. Render/create/edit need Windows +
/// Microsoft PowerPoint; when it is missing they throw [PptException] with a
/// clear "PowerPoint 不可用/未安装" message.
class PptService {
  PptService({
    this.scriptsDir,
    this.tempRoot,
    this.powershellPath,
    bool? powerPointAvailable,
    this.timeout = const Duration(seconds: 180),
  }) : _pptOverride = powerPointAvailable;

  /// Overridable script lookup directory (tests / packaging).
  final String? scriptsDir;

  /// Overridable directory for rendered PNGs and temp JSON files.
  final Directory? tempRoot;

  /// Overridable PowerShell executable (default `powershell.exe` on Windows).
  final String? powershellPath;

  final Duration timeout;
  bool? _pptOverride;
  int _tempCounter = 0;

  String get _tempBase => tempRoot?.path ?? Directory.systemTemp.path;

  /// Whether Microsoft PowerPoint looks installed on this machine.
  bool get powerPointAvailable => _pptOverride ??= detectPowerPoint();

  /// Checks common Office install locations (and `POWERPNT.EXE` on PATH).
  static bool detectPowerPoint() {
    if (!Platform.isWindows) return false;
    final roots = <String>{
      Platform.environment['ProgramFiles'] ?? '',
      Platform.environment['ProgramW6432'] ?? '',
      Platform.environment['ProgramFiles(x86)'] ?? '',
    }..removeWhere((e) => e.isEmpty);
    const rels = [
      r'Microsoft Office\root\Office16\POWERPNT.EXE',
      r'Microsoft Office\root\Office15\POWERPNT.EXE',
      r'Microsoft Office\Office16\POWERPNT.EXE',
      r'Microsoft Office\Office15\POWERPNT.EXE',
    ];
    for (final root in roots) {
      for (final rel in rels) {
        if (File(p.join(root, rel)).existsSync()) return true;
      }
    }
    try {
      final r = Process.runSync('where', ['POWERPNT.EXE'], runInShell: true);
      if (r.exitCode == 0 && '${r.stdout}'.trim().isNotEmpty) return true;
    } catch (_) {
      // ignore: no `where` on this system
    }
    return false;
  }

  /// Absolute path of a bundled script (`ppt_render.ps1`, `ppt_build.ps1`,
  /// `ppt_edit.ps1`). Looks next to the executable first (Flutter's
  /// `data/flutter_assets/assets/workmode/`), then the repository checkout.
  String scriptPath(String name) {
    final searched = <String>[];
    void consider(String candidate) {
      final norm = p.normalize(p.absolute(candidate));
      searched.add(norm);
      if (_existsFile(norm)) throw _FoundScript(norm);
    }

    try {
      if (p.isAbsolute(name)) consider(name);
      final envDir = Platform.environment['BAOCODE_WORKMODE_DIR'];
      if (envDir != null && envDir.trim().isNotEmpty) {
        consider(p.join(envDir.trim(), name));
      }
      final override = scriptsDir;
      if (override != null && override.isNotEmpty) {
        consider(p.join(override, name));
      }
      final exeDir = p.dirname(Platform.resolvedExecutable);
      consider(p.join(exeDir, 'data', 'flutter_assets', 'assets', 'workmode', name));
      if (Platform.isMacOS) {
        consider(
          p.join(exeDir, '..', 'Frameworks', 'App.framework', 'Resources',
              'flutter_assets', 'assets', 'workmode', name),
        );
      }
      consider(p.join(Directory.current.path, 'assets', 'workmode', name));
      // Running from a test/build subdirectory: walk up to the package root.
      var dir = Directory.current.absolute;
      for (var i = 0; i < 4; i++) {
        consider(p.join(dir.path, 'assets', 'workmode', name));
        final parent = dir.parent;
        if (parent.path == dir.path) break;
        dir = parent;
      }
    } on _FoundScript catch (found) {
      return found.path;
    }
    throw PptException(
      '找不到 PPT 脚本 "$name"（已查找: ${searched.join(', ')}）。'
      '应用资源可能不完整（assets/workmode/）。',
    );
  }

  bool _existsFile(String path) {
    try {
      return File(path).existsSync();
    } catch (_) {
      return false;
    }
  }

  /// Pure-Dart text outline (zip + XML). Works without PowerPoint.
  Future<PptOutline> outline(String pptxPath) async {
    final abs = _requirePptx(pptxPath);
    return parsePptxOutline(abs);
  }

  /// Renders slides to PNG via PowerPoint COM. Returns the images in slide
  /// order; files live under `<TEMP>/1t-code-ppt/<hash>/slide-NN.png`.
  Future<List<PptSlideImage>> render(
    String pptxPath, {
    List<int>? slides,
    int width = 1280,
    int? height,
  }) async {
    final abs = _requirePptx(pptxPath);
    if (width < 64 || width > 8192) {
      throw PptException('渲染宽度必须在 64–8192 之间: $width');
    }
    final h = height ?? (width * 9 / 16).round();
    final outDir = Directory(p.join(_tempBase, '1t-code-ppt', _hash(abs)));
    final args = <String>[
      '-Path', abs,
      '-OutDir', outDir.path,
      '-Width', '$width',
      '-Height', '$h',
    ];
    if (slides != null && slides.isNotEmpty) {
      args.addAll(['-Slides', slides.join(',')]);
    }
    final result = await _runScript('ppt_render.ps1', args);
    final rawSlides = result['slides'];
    final out = <PptSlideImage>[];
    if (rawSlides is List) {
      for (final item in rawSlides) {
        if (item is! Map) continue;
        final slide = (item['slide'] as num?)?.toInt() ?? 0;
        final path = '${item['path'] ?? ''}';
        if (path.isEmpty) {
          throw PptException('渲染结果缺少图片路径（第 $slide 页）');
        }
        final file = File(path);
        if (!file.existsSync()) {
          throw PptException('渲染结果文件不存在（第 $slide 页）: $path');
        }
        final bytes = await file.readAsBytes();
        if (bytes.isEmpty) {
          throw PptException('渲染结果为空（第 $slide 页）: $path');
        }
        final dims = pngDimensions(bytes);
        out.add(
          PptSlideImage(
            slide: slide,
            path: p.normalize(path),
            width: (item['width'] as num?)?.toInt() ?? dims?.width ?? width,
            height: (item['height'] as num?)?.toInt() ?? dims?.height ?? h,
            bytes: bytes,
          ),
        );
      }
    }
    if (out.isEmpty) {
      throw PptException('PPT 渲染未返回任何幻灯片图片');
    }
    out.sort((a, b) => a.slide.compareTo(b.slide));
    return out;
  }

  /// Builds a new 16:9 presentation from a JSON outline file via PowerPoint.
  /// Returns a short summary.
  Future<String> create(String outlineJsonPath, String outPptx) async {
    final outlineFile = File(outlineJsonPath);
    if (!outlineFile.existsSync()) {
      throw PptException('大纲文件不存在: $outlineJsonPath');
    }
    final outAbs = p.normalize(p.absolute(outPptx));
    final result = await _runScript('ppt_build.ps1', [
      '-OutlineFile', p.normalize(p.absolute(outlineJsonPath)),
      '-OutPath', outAbs,
    ]);
    final slides = (result['slides'] as num?)?.toInt() ?? 0;
    final outPath = '${result['path'] ?? outAbs}';
    return '已创建 $outPath（$slides 页）';
  }

  /// Runs one edit action from a JSON file via PowerPoint. Returns the
  /// structured result (summary + affected slides).
  Future<PptEditResult> editAction(String pptxPath, String actionJsonPath) async {
    final abs = _requirePptx(pptxPath);
    final actionFile = File(actionJsonPath);
    if (!actionFile.existsSync()) {
      throw PptException('编辑动作文件不存在: $actionJsonPath');
    }
    final result = await _runScript('ppt_edit.ps1', [
      '-Path', abs,
      '-ActionFile', p.normalize(p.absolute(actionJsonPath)),
    ]);
    final affected = <int>[];
    final raw = result['affectedSlides'];
    if (raw is List) {
      for (final v in raw) {
        if (v is num) affected.add(v.toInt());
      }
    } else if (raw is num) {
      affected.add(raw.toInt());
    }
    return PptEditResult(
      action: '${result['action'] ?? ''}',
      summary: '${result['summary'] ?? ''}',
      affectedSlides: affected,
      slideCount: (result['slideCount'] as num?)?.toInt() ?? 0,
    );
  }

  /// Runs one edit action from a JSON file and returns its summary string.
  Future<String> edit(String pptxPath, String actionJsonPath) async {
    final r = await editAction(pptxPath, actionJsonPath);
    return r.summary.isNotEmpty ? r.summary : r.action;
  }

  /// Writes [content] as UTF-8 JSON under the temp work directory and
  /// returns its path (used to hand outlines/actions to the scripts).
  Future<String> writeTempJson(Object content, {String prefix = 'action'}) async {
    final dir = Directory(p.join(_tempBase, '1t-code-ppt', 'tmp'));
    await dir.create(recursive: true);
    _tempCounter++;
    final name =
        '${prefix}_${DateTime.now().microsecondsSinceEpoch}_$_tempCounter.json';
    final file = File(p.join(dir.path, name));
    await file.writeAsString(jsonEncode(content), encoding: utf8, flush: true);
    return file.path;
  }

  String _requirePptx(String pptxPath) {
    if (pptxPath.trim().isEmpty) {
      throw PptException('缺少 PPT 文件路径（path）');
    }
    final abs = p.normalize(p.absolute(pptxPath));
    if (Directory(abs).existsSync()) {
      throw PptException('$abs 是目录，不是 .pptx 文件');
    }
    if (p.extension(abs).toLowerCase() != '.pptx') {
      throw PptException('不是 .pptx 文件: $abs');
    }
    if (!File(abs).existsSync()) {
      throw PptException('PPT 文件不存在: $abs');
    }
    return abs;
  }

  String _hash(String value) =>
      sha1.convert(utf8.encode(value)).toString().substring(0, 12);

  Future<Map<String, dynamic>> _runScript(
    String scriptName,
    List<String> args,
  ) async {
    if (!Platform.isWindows && powershellPath == null) {
      throw PptException(
        'PowerPoint 不可用/未安装：当前平台（${Platform.operatingSystem}）不支持 PowerPoint 渲染/编辑，'
        '仅纯文本大纲（outline）可用',
      );
    }
    if (!powerPointAvailable) {
      throw PptException(
        'PowerPoint 不可用/未安装：无法渲染或编辑幻灯片（仅文本大纲 outline 可用）。'
        '请安装 Microsoft PowerPoint 后重试。',
      );
    }
    final script = scriptPath(scriptName);
    final exe = powershellPath ??
        (Platform.isWindows ? 'powershell.exe' : 'powershell');
    final Process proc;
    try {
      proc = await Process.start(exe, [
        '-NoProfile',
        '-NonInteractive',
        '-ExecutionPolicy',
        'Bypass',
        '-File',
        script,
        ...args,
      ]);
    } on ProcessException catch (e) {
      throw PptException('无法启动 PowerShell 执行 $scriptName: ${e.message}');
    }
    final outFuture = proc.stdout.transform(utf8.decoder).join();
    final errFuture = proc.stderr.transform(utf8.decoder).join();
    int exitCode;
    try {
      exitCode = await proc.exitCode.timeout(timeout);
    } on TimeoutException {
      proc.kill();
      throw PptException(
        'PPT 脚本 $scriptName 执行超时（${timeout.inSeconds} 秒）',
      );
    }
    final stdoutText = _stripBom(await outFuture).trim();
    final stderrText = _stripBom(await errFuture).trim();
    if (exitCode == 2) {
      throw PptException(
        'PowerPoint 不可用/未安装：${_short(stderrText, 600) ?? 'COM 无法启动'}',
      );
    }
    if (exitCode != 0) {
      final detail = _short(stderrText, 800) ?? _short(stdoutText, 400) ?? '';
      throw PptException(
        'PPT 操作失败（$scriptName，退出码 $exitCode）${detail.isEmpty ? '' : ': $detail'}',
      );
    }
    final map = _parseJsonObject(stdoutText);
    if (map == null) {
      throw PptException(
        'PPT 脚本 $scriptName 返回了无法解析的输出: ${_short(stdoutText, 300) ?? '(空)'}',
      );
    }
    return map;
  }

  static String _stripBom(String s) =>
      s.startsWith('﻿') ? s.substring(1) : s;

  static String? _short(String s, int max) {
    final t = s.trim();
    if (t.isEmpty) return null;
    return t.length <= max ? t : '${t.substring(0, max)}…';
  }

  static Map<String, dynamic>? _parseJsonObject(String text) {
    if (text.isEmpty) return null;
    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start < 0 || end < start) return null;
    try {
      final decoded = jsonDecode(text.substring(start, end + 1));
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return decoded.cast<String, dynamic>();
    } catch (_) {
      return null;
    }
    return null;
  }
}

class _FoundScript implements Exception {
  _FoundScript(this.path);
  final String path;
}
