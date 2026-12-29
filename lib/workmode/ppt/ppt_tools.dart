import 'dart:convert';
import 'dart:io';

import 'package:one_t_engine/one_t_engine.dart';
import 'package:path/path.dart' as p;

import '../../chat/chat_models.dart' show ToolKind;
import '../../kernel/claude_code/claude_sdk_tools.dart';
import '../live/ppt_work_bus.dart';
import 'ppt_service.dart';

/// Error shown when a tool call omits `path` and no PPT is open in the sidebar.
const String kPptNoActivePathMessage =
    '未打开 PPT：请先在侧边栏打开或新建演示文稿，或传入 path';

/// Maximum slides rendered (and returned as images) by one tool call.
const int kPptMaxRenderSlides = 8;

/// Default render width in pixels (16:9 → 1280×720).
const int kPptDefaultRenderWidth = 1280;

/// One image returned by the PPT tools (base64 PNG).
class PptToolImage {
  const PptToolImage({
    required this.path,
    required this.base64,
    this.mimeType = 'image/png',
  });

  final String path;
  final String base64;
  final String mimeType;
}

/// Result of a PPT tool call, independent of the kernel's tool protocol.
class PptToolOutput {
  const PptToolOutput({
    required this.text,
    this.isError = false,
    this.images = const [],
  });

  final String text;
  final bool isError;
  final List<PptToolImage> images;
}

const String _workflowRule =
    '强制流程：对已有 PPT 修改前必须先调用 ppt（先 outline，再 render/full 看图）；'
    '编辑后必须查看工具返回的新渲染图，确认文字溢出/重叠/截断/对齐/字号/对比度无误后才算完成；'
    '单次最多渲染 $kPptMaxRenderSlides 页，页面更多时用 slides 分批查看。';

const String kPptToolDescription =
    '查看 PPT 演示文稿（.pptx）：解析文本大纲，并用 PowerPoint 把指定页渲染为 PNG，'
    'PNG 会作为图片内容块直接附在工具结果里（你因此能“看到”幻灯片版式）。\n'
    'action：outline=仅文本大纲（每页标题/要点/备注，无需 PowerPoint）；'
    'render=渲染指定页 PNG 并附图片；full=大纲 + 渲染图；'
    'page=渲染单页（slides 指定单个页码，默认第 1 页）。'
    'slides 为页码数组（从 1 开始），省略时渲染前 $kPptMaxRenderSlides 页；'
    '单次最多渲染 $kPptMaxRenderSlides 页，超出请分批用 slides 指定。'
    'width 为 PNG 宽度（默认 $kPptDefaultRenderWidth，高度按 16:9 计算）。\n'
    'path 省略时使用侧边栏当前打开的 PPT。\n'
    '$_workflowRule 本工具为只读，不修改文件。';

const String kPptEditToolDescription =
    '创建或编辑 PPT 演示文稿（.pptx），通过 PowerPoint 写入并在成功后自动重新渲染受影响的页，'
    '把新 PNG 图片与变更摘要一起返回（你因此能立即核对修改后的版式）。\n'
    'action：create=按 outline 新建 16:9 演示文稿（path 为新文件路径；'
    'outline 为幻灯片数组 [{title, subtitle?, bullets?, notes?, layout?}] '
    '或 {slides:[...], theme:{background, titleColor, textColor, accentColor, font}}）；'
    'update_slide=修改某页的 title/bullets/notes（需 slide）；'
    'replace_text=全稿查找替换（需 find，可选 replace）；'
    'add_slide=新增页（可选 afterSlide、title、bullets、notes、layout）；'
    'delete_slide=删除页（需 slide，至少保留 1 页）；'
    'set_title=只改某页标题（slide + title）；'
    'set_layout=调整某页版式（slide + layout：title|section|title_only|title_content|blank|two_content）。\n'
    'path 省略时使用侧边栏当前打开的 PPT（create 除外，create 需指定新文件 path）。\n'
    '$_workflowRule '
    '编辑已有 PPT 时保留原模板/母版/字体/配色，做最小必要修改，禁止盲改或整页重排（除非用户明确要求）。'
    '本工具为写操作。';

const Map<String, dynamic> kPptToolSchema = {
  'type': 'object',
  'properties': {
    'path': {
      'type': 'string',
      'description':
          'PPTX 文件路径（相对工作目录或绝对路径）；省略时使用侧边栏当前打开的 PPT',
    },
    'action': {
      'type': 'string',
      'enum': ['outline', 'render', 'full', 'page'],
      'description':
          'outline=文本大纲；render=渲染指定页为 PNG（作为图片返回）；full=大纲+渲染；page=渲染单页',
    },
    'slides': {
      'type': 'array',
      'items': {'type': 'integer', 'minimum': 1},
      'description': '要渲染的页码（从 1 开始），最多 $kPptMaxRenderSlides 页；省略时渲染前 $kPptMaxRenderSlides 页',
    },
    'width': {
      'type': 'integer',
      'minimum': 256,
      'maximum': 2560,
      'description': 'PNG 宽度像素，默认 $kPptDefaultRenderWidth，高度按 16:9 计算',
    },
  },
  'required': ['action'],
  'additionalProperties': false,
};

const Map<String, dynamic> kPptEditToolSchema = {
  'type': 'object',
  'properties': {
    'path': {
      'type': 'string',
      'description':
          'PPTX 文件路径（create 时为要生成的新文件路径；其余为已有文件）；'
          '省略时使用侧边栏当前打开的 PPT',
    },
    'action': {
      'type': 'string',
      'enum': [
        'create',
        'update_slide',
        'replace_text',
        'add_slide',
        'delete_slide',
        'set_title',
        'set_layout',
      ],
      'description':
          'create/update_slide/replace_text/add_slide/delete_slide/set_title/set_layout',
    },
    'outline': {
      'description':
          'create 时必需：幻灯片数组 [{title, subtitle?, bullets?, notes?, layout?}]，'
              '或 {slides:[...], theme:{background, titleColor, textColor, accentColor, font}}',
    },
    'slide': {
      'type': 'integer',
      'minimum': 1,
      'description': '目标页码（从 1 开始）',
    },
    'title': {'type': 'string', 'description': '幻灯片标题'},
    'subtitle': {'type': 'string', 'description': '封面副标题（create/add_slide 可选）'},
    'bullets': {
      'type': 'array',
      'items': {'type': 'string'},
      'description': '正文要点列表（每项一段）',
    },
    'notes': {'type': 'string', 'description': '演讲者备注'},
    'find': {'type': 'string', 'description': 'replace_text 要查找的文本'},
    'replace': {'type': 'string', 'description': 'replace_text 替换成的文本（默认空串）'},
    'afterSlide': {
      'type': 'integer',
      'minimum': 1,
      'description': 'add_slide 插入位置：插在该页之后；省略则追加到末尾',
    },
    'layout': {
      'type': 'string',
      'description': '版式：title|section|title_only|title_content|blank|two_content',
    },
    'width': {
      'type': 'integer',
      'minimum': 256,
      'maximum': 2560,
      'description': '编辑后重新渲染 PNG 的宽度，默认 $kPptDefaultRenderWidth',
    },
  },
  'required': ['action'],
  'additionalProperties': false,
};

/// Resolves a user/model supplied path against [cwd].
String resolvePptPath(String cwd, String path) {
  final raw = path.trim();
  if (raw.isEmpty) return raw;
  if (p.isAbsolute(raw)) return p.normalize(raw);
  return p.normalize(p.join(cwd, raw));
}

/// Effective `path` input: explicit `input['path']`, else the sidebar's
/// currently open PPT from [PptWorkBus.activePath]. Null when neither exists.
String? _resolveToolPath(Map<String, Object?> input, String cwd) {
  final explicit = '${input['path'] ?? ''}'.trim();
  if (explicit.isNotEmpty) return explicit;
  final active = PptWorkBus.instance.activePath?.trim();
  if (active != null && active.isNotEmpty) return active;
  return null;
}

int? _parseSlideOrNull(Object? raw) {
  if (raw == null) return null;
  if (raw is num) return raw.toInt();
  return int.tryParse('$raw'.trim());
}

List<int>? _parseSlides(Object? raw) {
  if (raw == null) return null;
  final out = <int>[];
  if (raw is num) {
    out.add(raw.toInt());
  } else if (raw is String) {
    for (final part in raw.split(',')) {
      final token = part.trim();
      if (token.isEmpty) continue;
      final range = RegExp(r'^(\d+)\s*-\s*(\d+)$').firstMatch(token);
      if (range != null) {
        var a = int.parse(range.group(1)!);
        var b = int.parse(range.group(2)!);
        if (a > b) {
          final t = a;
          a = b;
          b = t;
        }
        if (b - a > 200) {
          throw PptException('slides 范围过大: $token');
        }
        for (var i = a; i <= b; i++) {
          out.add(i);
        }
      } else {
        final n = int.tryParse(token);
        if (n == null) throw PptException('slides 参数无效: "$token"');
        out.add(n);
      }
    }
  } else if (raw is List) {
    for (final item in raw) {
      if (item is num) {
        out.add(item.toInt());
      } else if (item is String && int.tryParse(item.trim()) != null) {
        out.add(int.parse(item.trim()));
      } else {
        throw PptException('slides 参数包含无效页码: $item');
      }
    }
  } else {
    throw PptException('slides 参数必须是页码数组（如 [1, 2]）');
  }
  // Dedupe, keep order.
  final seen = <int>{};
  final unique = <int>[];
  for (final n in out) {
    if (seen.add(n)) unique.add(n);
  }
  return unique;
}

int _parseWidth(Object? raw) {
  if (raw == null) return kPptDefaultRenderWidth;
  final w = raw is num ? raw.toInt() : int.tryParse('$raw');
  if (w == null) throw PptException('width 参数无效: $raw');
  if (w < 256 || w > 2560) {
    throw PptException('width 必须在 256–2560 之间: $w');
  }
  return w;
}

/// Validates [requested] against [total] and applies the 8-slide cap.
List<int> _capSlides(List<int>? requested, int total) {
  if (total < 1) throw PptException('演示文稿没有幻灯片');
  if (requested == null || requested.isEmpty) {
    final n = total < kPptMaxRenderSlides ? total : kPptMaxRenderSlides;
    return [for (var i = 1; i <= n; i++) i];
  }
  for (final n in requested) {
    if (n < 1 || n > total) {
      throw PptException('页码 $n 超出范围（共 $total 页，页码从 1 开始）');
    }
  }
  if (requested.length > kPptMaxRenderSlides) {
    throw PptException(
      '单次最多渲染 $kPptMaxRenderSlides 页（请求了 ${requested.length} 页），请用 slides 分批查看',
    );
  }
  return requested;
}

Future<PptToolOutput> _renderAndDescribe({
  required PptService service,
  required String absPath,
  required PptOutline outline,
  required List<int> slides,
  required int width,
  required String header,
  String? footer,
}) async {
  final List<PptSlideImage> images;
  try {
    images = await service.render(absPath, slides: slides, width: width);
  } on PptException catch (e) {
    return PptToolOutput(
      text: '${_head(header, outline.format())}\n\n'
          '无法渲染幻灯片：${e.message}\n'
          '（文本模式：以上大纲仍可用于了解文字内容，但无法完成视觉核对。）',
      isError: true,
    );
  }
  final b = StringBuffer();
  b.writeln(_head(header, outline.format()));
  b.writeln();
  b.writeln(
    '已渲染 ${images.length} 页 PNG（可同时在工具结果的图片内容中直接查看，请仔细检查版式）：',
  );
  for (final img in images) {
    b.writeln('  - 第 ${img.slide} 页: ${img.path} (${img.width}x${img.height})');
  }
  if (outline.slideCount > slides.length &&
      slides.length <= kPptMaxRenderSlides &&
      slides.last < outline.slideCount) {
    b.writeln(
      '（共 ${outline.slideCount} 页，本次仅渲染所选的 ${slides.length} 页；'
      '其余页可用 slides 参数分批查看，单次最多 $kPptMaxRenderSlides 页）',
    );
  }
  if (footer != null && footer.isNotEmpty) {
    b.writeln();
    b.writeln(footer);
  }
  final outImages = <PptToolImage>[
    for (final img in images)
      PptToolImage(
        path: img.path,
        base64: base64Encode(img.bytes),
        mimeType: 'image/png',
      ),
  ];
  return PptToolOutput(
    text: b.toString().trimRight(),
    images: outImages,
  );
}

String _head(String header, String outlineText) =>
    header.isEmpty ? outlineText : '$header\n\n$outlineText';

/// `ppt` tool core: outline / render / full / page.
Future<PptToolOutput> runPptView({
  required String cwd,
  required Map<String, Object?> input,
  required PptService service,
}) async {
  try {
    final rawPath = _resolveToolPath(input, cwd);
    if (rawPath == null) {
      return const PptToolOutput(text: kPptNoActivePathMessage, isError: true);
    }
    final absPath = resolvePptPath(cwd, rawPath);
    final action = '${input['action'] ?? 'outline'}'.trim();
    if (!const {'outline', 'render', 'full', 'page'}.contains(action)) {
      return PptToolOutput(
        text: '不支持的 action: "$action"（可用: outline, render, full, page）',
        isError: true,
      );
    }
    final width = _parseWidth(input['width']);
    final outline = await service.outline(absPath);
    final outlineText = outline.format();

    if (action == 'outline') {
      var text = outlineText;
      if (!service.powerPointAvailable) {
        text =
            '$text\n\n注意：本机未检测到 PowerPoint，无法渲染幻灯片图片（仅文本大纲可用）。';
      }
      return PptToolOutput(text: text);
    }

    final requested = _parseSlides(input['slides']);
    List<int> slides;
    if (action == 'page') {
      if (requested != null && requested.length > 1) {
        return const PptToolOutput(
          text: 'page 操作一次只渲染 1 页，请用 slides 指定单个页码（如 [2]），或改用 render',
          isError: true,
        );
      }
      slides = _capSlides(requested ?? [1], outline.slideCount);
    } else {
      slides = _capSlides(requested, outline.slideCount);
    }
    final notShown = outline.slideCount > slides.length;
    final footer = notShown
        ? '本结果返回的图片仅供查看当前 $slides 页；请查看渲染图核对版式（溢出/重叠/截断/对齐/字号/对比度）。'
        : '请查看渲染图核对版式（溢出/重叠/截断/对齐/字号/对比度）。';
    return await _renderAndDescribe(
      service: service,
      absPath: absPath,
      outline: outline,
      slides: slides,
      width: width,
      header: '',
      footer: footer,
    );
  } on PptException catch (e) {
    return PptToolOutput(text: e.message, isError: true);
  }
}

Map<String, Object?>? _asStringMap(Object? v) {
  if (v is Map) {
    return {for (final e in v.entries) '${e.key}': e.value};
  }
  return null;
}

List<String>? _asStringList(Object? v) {
  if (v == null) return null;
  if (v is String) {
    return v
        .split(RegExp(r'\r?\n'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }
  if (v is List) {
    return [for (final item in v) '$item'];
  }
  return ['$v'];
}

/// `ppt_edit` tool core: create / update_slide / replace_text / add_slide /
/// delete_slide / set_title / set_layout.
Future<PptToolOutput> runPptEdit({
  required String cwd,
  required Map<String, Object?> input,
  required PptService service,
}) async {
  final rawPath = _resolveToolPath(input, cwd);
  if (rawPath == null) {
    return const PptToolOutput(text: kPptNoActivePathMessage, isError: true);
  }
  final action = '${input['action'] ?? ''}'.trim();
  final resolved = resolvePptPath(cwd, rawPath);
  final bus = PptWorkBus.instance;
  final reportedPath = action == 'create'
      ? _createTargetPath(resolved)
      : p.normalize(p.absolute(resolved));
  final slideArg = _parseSlideOrNull(input['slide']);
  final activityInput = <String, dynamic>{
    for (final e in input.entries) e.key: e.value,
  };
  bus.reportActivity(
    PptToolActivity(
      phase: PptActivityPhase.started,
      tool: 'ppt_edit',
      path: reportedPath,
      action: action,
      slide: slideArg,
      input: activityInput,
    ),
  );
  PptToolOutput fail(String message) {
    bus.reportActivity(
      PptToolActivity(
        phase: PptActivityPhase.completed,
        tool: 'ppt_edit',
        path: reportedPath,
        action: action,
        slide: slideArg,
        input: activityInput,
        ok: false,
        message: message,
      ),
    );
    return PptToolOutput(text: message, isError: true);
  }

  PptToolOutput succeed(
    PptToolOutput out, {
    int? page,
    String? path,
    String? message,
  }) {
    final edited = path ?? reportedPath;
    bus.reportActivity(
      PptToolActivity(
        phase: PptActivityPhase.completed,
        tool: 'ppt_edit',
        path: edited,
        action: action,
        slide: slideArg,
        input: activityInput,
        ok: true,
        message: message,
        page: page,
      ),
    );
    bus.reportFilesChanged(edited);
    return out;
  }

  try {
    final width = _parseWidth(input['width']);

    if (action == 'create') {
      final out = await _runCreate(
        service: service,
        resolvedPath: resolved,
        input: input,
        width: width,
      );
      if (out.isError) return fail(out.text);
      return succeed(
        out,
        page: 1,
        path: _createTargetPath(resolved),
        message: '已创建演示文稿',
      );
    }

    if (!const {
      'update_slide',
      'replace_text',
      'add_slide',
      'delete_slide',
      'set_title',
      'set_layout',
    }.contains(action)) {
      return fail(
        '不支持的 action: "$action"（可用: create, update_slide, replace_text, '
        'add_slide, delete_slide, set_title, set_layout）',
      );
    }

    // Validate the target file up front (clear error before touching PowerPoint).
    final absPath = p.normalize(p.absolute(resolved));
    if (p.extension(absPath).toLowerCase() != '.pptx') {
      return fail('不是 .pptx 文件: $absPath');
    }
    if (!File(absPath).existsSync()) {
      return fail('PPT 文件不存在: $absPath（新建请用 action: create）');
    }

    int? readSlide() {
      final raw = input['slide'];
      if (raw == null) return null;
      final n = raw is num ? raw.toInt() : int.tryParse('$raw');
      if (n == null || n < 1) {
        throw PptException('slide 参数无效: $raw（从 1 开始的页码）');
      }
      return n;
    }

    final actionMap = <String, Object?>{'action': action};
    switch (action) {
      case 'update_slide':
        final slide = readSlide();
        if (slide == null) {
          return fail('update_slide 需要 slide 参数（页码，从 1 开始）');
        }
        actionMap['slide'] = slide;
        var any = false;
        if (input['title'] != null) {
          actionMap['title'] = '${input['title']}';
          any = true;
        }
        if (input['bullets'] != null) {
          actionMap['bullets'] = _asStringList(input['bullets']);
          any = true;
        }
        if (input['notes'] != null) {
          actionMap['notes'] = '${input['notes']}';
          any = true;
        }
        if (!any) {
          return fail('update_slide 至少需要 title / bullets / notes 之一');
        }
        break;
      case 'set_title':
        final slide = readSlide();
        if (slide == null || input['title'] == null) {
          return fail('set_title 需要 slide 与 title 参数');
        }
        actionMap['slide'] = slide;
        actionMap['title'] = '${input['title']}';
        break;
      case 'replace_text':
        final find = '${input['find'] ?? ''}';
        if (find.isEmpty) {
          return fail('replace_text 需要非空的 find 参数');
        }
        actionMap['find'] = find;
        actionMap['replace'] = '${input['replace'] ?? ''}';
        break;
      case 'add_slide':
        final nested = _asStringMap(input['outline']);
        String? pick(String key) {
          if (input[key] != null) return '${input[key]}';
          return nested?[key] != null ? '${nested![key]}' : null;
        }

        final title = pick('title');
        if (title != null) actionMap['title'] = title;
        final subtitle = pick('subtitle');
        if (subtitle != null) actionMap['subtitle'] = subtitle;
        final notes = pick('notes');
        if (notes != null) actionMap['notes'] = notes;
        final bullets = input['bullets'] != null
            ? _asStringList(input['bullets'])
            : _asStringList(nested?['bullets']);
        if (bullets != null) actionMap['bullets'] = bullets;
        final layout = pick('layout');
        if (layout != null) actionMap['layout'] = layout;
        final afterRaw = input['afterSlide'];
        if (afterRaw != null) {
          final n = afterRaw is num ? afterRaw.toInt() : int.tryParse('$afterRaw');
          if (n == null || n < 1) {
            return fail('afterSlide 参数无效: $afterRaw');
          }
          actionMap['afterSlide'] = n;
        }
        break;
      case 'delete_slide':
        final slide = readSlide();
        if (slide == null) {
          return fail('delete_slide 需要 slide 参数（页码，从 1 开始）');
        }
        actionMap['slide'] = slide;
        break;
      case 'set_layout':
        final slide = readSlide();
        final layout = input['layout'];
        if (slide == null || layout == null) {
          return fail('set_layout 需要 slide 与 layout 参数');
        }
        actionMap['slide'] = slide;
        actionMap['layout'] = layout is num ? layout.toInt() : '$layout';
        break;
    }

    final actionJson = await service.writeTempJson(actionMap, prefix: 'edit');
    final result = await service.editAction(absPath, actionJson);
    final outline = await service.outline(absPath);

    // Re-render the affected slides (capped at 8).
    final total = outline.slideCount;
    final affected = <int>[];
    final seen = <int>{};
    for (final s in result.affectedSlides) {
      if (s >= 1 && s <= total && seen.add(s)) affected.add(s);
    }
    affected.sort();
    final renderSlides = affected.length > kPptMaxRenderSlides
        ? affected.sublist(0, kPptMaxRenderSlides)
        : affected;

    final summary = _describeEdit(action, actionMap, result, total);
    final noop = action == 'replace_text' && result.affectedSlides.isEmpty;
    final page = affected.isEmpty ? null : affected.first;

    if (renderSlides.isEmpty) {
      final b = StringBuffer();
      b.writeln(noop
          ? '未找到要替换的文本 "${actionMap['find']}"，文件未修改。请先用 ppt 的 outline 查看准确文字后再试。'
          : summary);
      b.writeln();
      b.writeln(outline.format());
      if (!noop) {
        b.writeln();
        b.writeln('（没有可重新渲染的受影响页；如需确认版式请调用 ppt render。）');
      }
      if (noop) return fail(b.toString().trimRight());
      return succeed(
        PptToolOutput(text: b.toString().trimRight()),
        page: page,
        path: absPath,
        message: summary,
      );
    }

    final header = buildEditHeader(summary, affected, renderSlides.length);
    final out = await _renderAndDescribe(
      service: service,
      absPath: absPath,
      outline: outline,
      slides: renderSlides,
      width: width,
      header: header,
      footer:
          '请仔细检查以上渲染图：文字是否溢出/重叠/截断、对齐与边距、字号层级与对比度是否正确；'
          '如有问题请继续用 ppt_edit 修改并再次查看，确认视觉无误后再结束。',
    );
    if (out.isError) return fail(out.text);
    return succeed(
      PptToolOutput(text: out.text, isError: out.isError, images: out.images),
      page: page,
      path: absPath,
      message: summary,
    );
  } on PptException catch (e) {
    return fail(e.message);
  }
}

String _createTargetPath(String resolvedPath) {
  var outAbs = p.normalize(p.absolute(resolvedPath));
  if (p.extension(outAbs).toLowerCase() != '.pptx') outAbs = '$outAbs.pptx';
  return outAbs;
}

String buildEditHeader(String summary, List<int> affected, int renderedCount) {
  final pages = affected.isEmpty
      ? ''
      : '（受影响页：${affected.map((s) => '第 $s 页').join('、')}）';
  final extra = affected.length > renderedCount
      ? '\n（共 ${affected.length} 页受影响，本次仅重新渲染前 $renderedCount 页，其余请再用 ppt 的 slides 查看）'
      : '';
  return 'PPT 编辑完成：$summary$pages$extra';
}

String _describeEdit(
  String action,
  Map<String, Object?> actionMap,
  PptEditResult result,
  int slideCount,
) {
  final raw = result.summary.trim();
  switch (action) {
    case 'update_slide':
      return '已更新第 ${actionMap['slide']} 页'
          '${raw.contains('(') ? ' ${raw.substring(raw.indexOf('('))}' : ''}';
    case 'set_title':
      return '已修改第 ${actionMap['slide']} 页标题';
    case 'replace_text':
      return '已将 "${actionMap['find']}" 替换为 "${actionMap['replace']}"';
    case 'add_slide':
      return '已新增页：${raw.isEmpty ? '' : raw}';
    case 'delete_slide':
      return '已删除第 ${actionMap['slide']} 页（现共 $slideCount 页）';
    case 'set_layout':
      return '已调整第 ${actionMap['slide']} 页版式：$raw';
  }
  return raw.isEmpty ? '已完成 $action' : raw;
}

Future<PptToolOutput> _runCreate({
  required PptService service,
  required String resolvedPath,
  required Map<String, Object?> input,
  required int width,
}) async {
  final rawOutline = input['outline'];
  Object? outlinePayload;
  if (rawOutline is List) {
    outlinePayload = rawOutline;
  } else if (rawOutline is Map) {
    final map = _asStringMap(rawOutline)!;
    if (map['slides'] is List) {
      outlinePayload = map;
    } else if (map.containsKey('title') || map.containsKey('bullets')) {
      outlinePayload = [map];
    }
  }
  if (outlinePayload == null) {
    return const PptToolOutput(
      text: 'create 需要 outline 参数：幻灯片数组 [{title, bullets, ...}] '
          '或 {slides:[...], theme:{...}}',
      isError: true,
    );
  }
  final slideItems = outlinePayload is List
      ? outlinePayload
      : (outlinePayload as Map)['slides'] as List;
  if (slideItems.isEmpty) {
    return const PptToolOutput(text: 'create 的 outline 不能为空', isError: true);
  }

  final outAbs = _createTargetPath(resolvedPath);
  if (Directory(outAbs).existsSync()) {
    return PptToolOutput(text: '输出路径是目录: $outAbs', isError: true);
  }
  await Directory(p.dirname(outAbs)).create(recursive: true);

  final outlineJson = await service.writeTempJson(outlinePayload, prefix: 'outline');
  final summary = await service.create(outlineJson, outAbs);
  final outline = await service.outline(outAbs);
  final slides = _capSlides(null, outline.slideCount);
  return _renderAndDescribe(
    service: service,
    absPath: outAbs,
    outline: outline,
    slides: slides,
    width: width,
    header: 'PPT 创建完成：$summary',
    footer:
        '请仔细检查以上渲染图：文字是否溢出/重叠/截断、对齐与边距、字号层级、对比度与中英文排版是否正确；'
        '如有问题请继续用 ppt_edit 修改并再次查看，确认视觉无误后再结束。',
  );
}

/// one_t_engine `ppt` tool (read-only).
class PptViewTool extends BaseTool {
  PptViewTool({required this.cwd, required this.service});

  final String cwd;
  final PptService service;

  @override
  final ToolSpec spec = const ToolSpec(
    name: 'ppt',
    description: kPptToolDescription,
    risk: Risk.readOnly,
    inputSchema: kPptToolSchema,
  );

  @override
  Future<ToolResult> run(Map<String, dynamic> input, ToolContext ctx) async {
    final out = await runPptView(
      cwd: ctx.cwd.isNotEmpty ? ctx.cwd : cwd,
      input: input.cast<String, Object?>(),
      service: service,
    );
    return ToolResult(
      out.text,
      isError: out.isError,
      images: [
        for (final im in out.images)
          ImageAttachment(mediaType: im.mimeType, base64: im.base64),
      ],
    );
  }
}

/// one_t_engine `ppt_edit` tool (write).
class PptEditTool extends BaseTool {
  PptEditTool({required this.cwd, required this.service});

  final String cwd;
  final PptService service;

  @override
  final ToolSpec spec = const ToolSpec(
    name: 'ppt_edit',
    description: kPptEditToolDescription,
    risk: Risk.write,
    inputSchema: kPptEditToolSchema,
  );

  @override
  Future<ToolResult> run(Map<String, dynamic> input, ToolContext ctx) async {
    final out = await runPptEdit(
      cwd: ctx.cwd.isNotEmpty ? ctx.cwd : cwd,
      input: input.cast<String, Object?>(),
      service: service,
    );
    return ToolResult(
      out.text,
      isError: out.isError,
      images: [
        for (final im in out.images)
          ImageAttachment(mediaType: im.mimeType, base64: im.base64),
      ],
    );
  }
}

/// PPT tools for the app's own engine (one_t_engine). Register them into the
/// engine's `ToolRegistry` (e.g. `options.tools.registerAll(...)`).
///
/// `cwd` is the fallback working directory; when the engine passes a
/// [ToolContext.cwd] it takes precedence.
List<BaseTool> oneTEngineWorkTools({
  required String cwd,
  PptService? service,
}) {
  final svc = service ?? PptService();
  return [
    PptViewTool(cwd: cwd, service: svc),
    PptEditTool(cwd: cwd, service: svc),
  ];
}

/// PPT tools for the Claude Code kernel (SDK MCP tools). Register each with
/// `ClaudeSdkTools.register(tool)` (see `lib/workbench.dart`).
///
/// `cwd` is the fallback working directory; [ClaudeSdkCall.cwd] wins when
/// present.
List<ClaudeSdkTool> claudeSdkWorkTools({
  required String cwd,
  PptService? service,
}) {
  final svc = service ?? PptService();
  return [
    ClaudeSdkTool(
      name: 'ppt',
      description: kPptToolDescription,
      inputSchema: kPptToolSchema,
      kind: ToolKind.read,
      alwaysLoad: true,
      summary: (input, output) =>
          '${input['action'] ?? 'outline'} ${input['path'] ?? ''}'.trim(),
      run: (input, call) async {
        final out = await runPptView(
          cwd: call.cwd.isNotEmpty ? call.cwd : cwd,
          input: input,
          service: svc,
        );
        if (out.isError) throw PptException(out.text);
        return <Object?>[
          claudeSdkText(out.text),
          for (final im in out.images)
            claudeSdkImage(im.base64, im.mimeType),
        ];
      },
    ),
    ClaudeSdkTool(
      name: 'ppt_edit',
      description: kPptEditToolDescription,
      inputSchema: kPptEditToolSchema,
      kind: ToolKind.edit,
      alwaysLoad: true,
      summary: (input, output) =>
          '${input['action'] ?? ''} ${input['path'] ?? ''}'.trim(),
      run: (input, call) async {
        final out = await runPptEdit(
          cwd: call.cwd.isNotEmpty ? call.cwd : cwd,
          input: input,
          service: svc,
        );
        if (out.isError) throw PptException(out.text);
        return <Object?>[
          claudeSdkText(out.text),
          for (final im in out.images)
            claudeSdkImage(im.base64, im.mimeType),
        ];
      },
    ),
  ];
}
