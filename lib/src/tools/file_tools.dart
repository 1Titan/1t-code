import 'dart:convert';
import 'dart:io';

import '../core/models.dart';
import '../permissions/permissions.dart';
import 'comment_lint.dart';
import 'precise_edit.dart';
import 'tool.dart';

const _skipDirs = {'.git', 'node_modules', '.dart_tool', 'build', '.1t-code', '.idea', '.vscode', '__pycache__', '.venv', 'dist'};

/// 把路径 glob（支持 **、*、?）转成正则；路径统一用 / 分隔。
RegExp pathGlobToRegExp(String pattern, {bool caseSensitive = true}) {
  final p = pattern.replaceAll('\\', '/');
  final sb = StringBuffer('^');
  var i = 0;
  while (i < p.length) {
    final c = p[i];
    if (c == '*') {
      if (i + 1 < p.length && p[i + 1] == '*') {
        if (i + 2 < p.length && p[i + 2] == '/') {
          sb.write('(?:.*/)?');
          i += 3;
        } else {
          sb.write('.*');
          i += 2;
        }
      } else {
        sb.write('[^/]*');
        i++;
      }
    } else if (c == '?') {
      sb.write('[^/]');
      i++;
    } else {
      sb.write(RegExp.escape(c));
      i++;
    }
  }
  sb.write(r'$');
  return RegExp(sb.toString(), caseSensitive: caseSensitive);
}

String _rel(String root, String path) {
  final r = root.replaceAll('\\', '/');
  final p = path.replaceAll('\\', '/');
  if (p.toLowerCase().startsWith('${r.toLowerCase()}/')) return p.substring(r.length + 1);
  return p;
}

List<File> _walkFiles(String root, {int maxFiles = 50000}) {
  final out = <File>[];
  final dir = Directory(root);
  if (!dir.existsSync()) return out;
  final stack = <Directory>[dir];
  while (stack.isNotEmpty && out.length < maxFiles) {
    final d = stack.removeLast();
    List<FileSystemEntity> entries;
    try {
      entries = d.listSync(followLinks: false);
    } on FileSystemException {
      continue;
    }
    for (final e in entries) {
      final name = e.uri.pathSegments.where((s) => s.isNotEmpty).lastOrNull ?? '';
      if (e is Directory) {
        if (!_skipDirs.contains(name)) stack.add(e);
      } else if (e is File) {
        out.add(e);
      }
    }
  }
  return out;
}

bool _looksBinary(List<int> bytes) {
  final n = bytes.length < 4096 ? bytes.length : 4096;
  for (var i = 0; i < n; i++) {
    if (bytes[i] == 0) return true;
  }
  return false;
}

class ReadTool extends BaseTool {
  @override
  final ToolSpec spec = const ToolSpec(
    name: 'Read',
    description:
        '读取文件内容并带行号返回。file_path 可以是绝对路径或相对当前工作目录的路径。大文件用 offset/limit 分页。',
    risk: Risk.readOnly,
    inputSchema: {
      'type': 'object',
      'properties': {
        'file_path': {'type': 'string', 'description': '文件路径'},
        'offset': {'type': 'integer', 'minimum': 1, 'description': '起始行号（从 1 开始）'},
        'limit': {'type': 'integer', 'minimum': 1, 'description': '最多读取的行数，默认 2000'},
        'include_hash': {
          'type': 'boolean',
          'description': '为 true 时在输出末尾附带本次读取行范围的 sha256，可用作 PreciseEdit 的 expected_sha256'
        },
      },
      'required': ['file_path'],
      'additionalProperties': false,
    },
  );

  @override
  Future<ToolResult> run(Map<String, dynamic> input, ToolContext ctx) async {
    final abs = resolvePath(ctx.cwd, input['file_path'] as String);
    final file = File(abs);
    if (!file.existsSync()) {
      if (Directory(abs).existsSync()) {
        return ToolResult.error('$abs 是目录，请使用 Glob 或 Grep');
      }
      return ToolResult.error('文件不存在：$abs');
    }
    final bytes = await file.readAsBytes();
    if (_looksBinary(bytes)) {
      return ToolResult.error('$abs 是二进制文件，Read 不支持直接展示');
    }
    final text = utf8.decode(bytes, allowMalformed: true);
    final lines = const LineSplitter().convert(text);
    final offset = (input['offset'] as int?) ?? 1;
    final limit = (input['limit'] as int?) ?? 2000;
    if (offset > lines.length && lines.isNotEmpty) {
      return ToolResult.error('offset $offset 超出文件行数 ${lines.length}');
    }
    final start = (offset - 1).clamp(0, lines.length);
    final end = (start + limit).clamp(0, lines.length);
    final sb = StringBuffer();
    for (var i = start; i < end; i++) {
      final num = (i + 1).toString().padLeft(6);
      sb.writeln('$num\t${lines[i]}');
    }
    if (end < lines.length) {
      sb.writeln('... 文件共 ${lines.length} 行，已显示到第 $end 行；用 offset=${end + 1} 继续读取');
    }
    if (input['include_hash'] == true && end > start) {
      final idx = LineIndex.build(abs, bytes, DateTime.now());
      final hash = idx.rangeHash(start + 1, end);
      sb.writeln('# 行 ${start + 1}-$end sha256: $hash（可作为 PreciseEdit 的 expected_sha256）');
    }
    return ToolResult(sb.toString().trimRight(), metadata: {'lines': lines.length, 'shown': end - start});
  }
}

class WriteTool extends BaseTool {
  @override
  final ToolSpec spec = const ToolSpec(
    name: 'Write',
    description: '创建或覆盖写入文件。父目录不存在会自动创建。',
    risk: Risk.write,
    inputSchema: {
      'type': 'object',
      'properties': {
        'file_path': {'type': 'string', 'description': '文件路径（绝对或相对）'},
        'content': {'type': 'string', 'description': '完整文件内容'},
        'description': {'type': 'string', 'description': '一句简短中文说明：这次写入是做什么的（展示在审批弹窗）'},
      },
      'required': ['file_path', 'content'],
      'additionalProperties': false,
    },
  );

  @override
  Future<ToolResult> run(Map<String, dynamic> input, ToolContext ctx) async {
    final abs = resolvePath(ctx.cwd, input['file_path'] as String);
    final content = input['content'] as String;
    final file = File(abs);
    if (Directory(abs).existsSync()) return ToolResult.error('$abs 是目录，不能写入');
    final junk = junkCommentRejection(content, abs);
    if (junk != null) return ToolResult.error(junk);
    await ctx.snapshot?.call(abs);
    await file.parent.create(recursive: true);
    // 逐行写入并回调进度：界面可实时看到每一行，写满显示上限后跟随当前行
    final total = content.isEmpty ? 0 : '\n'.allMatches(content).length + (content.endsWith('\n') ? 0 : 1);
    final rawLines = content.isEmpty ? const <String>[] : content.split('\n');
    final sink = file.openWrite();
    var written = 0;
    try {
      if (rawLines.isNotEmpty) {
        final hasTrailingNewline = content.endsWith('\n');
        final lastWriteIdx = hasTrailingNewline ? rawLines.length : rawLines.length - 1;
        for (var i = 0; i < rawLines.length; i++) {
          if (ctx.cancel.isCancelled) {
            await sink.close();
            return ToolResult.error('已取消写入：$abs');
          }
          sink.write(rawLines[i]);
          if (i < lastWriteIdx) sink.write('\n');
          if (i < total) {
            written = i + 1;
            await ctx.onProgress?.call({'phase': 'write', 'line': written, 'total': total});
          }
        }
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    return ToolResult('Wrote ${utf8.encode(content).length} bytes to $abs ($total lines)',
        metadata: {'path': abs});
  }
}

/// 按行回调进度（不人为放慢：内容本身来自模型流式生成，执行阶段只如实上报已写行号）。
Future<void> _emitLineProgress(ToolContext ctx, String text, {required String phase}) async {
  if (ctx.onProgress == null || text.isEmpty) return;
  final total = '\n'.allMatches(text).length + (text.endsWith('\n') ? 0 : 1);
  final lines = text.split('\n');
  final count = text.endsWith('\n') ? lines.length - 1 : lines.length;
  for (var i = 0; i < count; i++) {
    if (ctx.cancel.isCancelled) return;
    final written = i + 1;
    await ctx.onProgress!.call({'phase': phase, 'line': written, 'total': total});
  }
}

class EditTool extends BaseTool {
  @override
  final ToolSpec spec = const ToolSpec(
    name: 'Edit',
    description: '在文件中做精确字符串替换。old_string 必须在文件中唯一出现（除非 replace_all=true）。写前自动保存快照。',
    risk: Risk.write,
    inputSchema: {
      'type': 'object',
      'properties': {
        'file_path': {'type': 'string'},
        'old_string': {'type': 'string', 'minLength': 1},
        'new_string': {'type': 'string'},
        'replace_all': {'type': 'boolean'},
        'description': {'type': 'string', 'description': '一句简短中文说明：这次修改是做什么的（展示在审批弹窗）'},
      },
      'required': ['file_path', 'old_string', 'new_string'],
      'additionalProperties': false,
    },
  );

  @override
  Future<ToolResult> run(Map<String, dynamic> input, ToolContext ctx) async {
    final abs = resolvePath(ctx.cwd, input['file_path'] as String);
    final file = File(abs);
    if (!file.existsSync()) return ToolResult.error('文件不存在：$abs');
    final oldStr = input['old_string'] as String;
    final newStr = input['new_string'] as String;
    if (oldStr == newStr) return ToolResult.error('old_string 与 new_string 相同，无需编辑');
    final text = await file.readAsString();
    final count = oldStr.allMatches(text).length;
    if (count == 0) return ToolResult.error('未找到 old_string。请先用 Read 确认文件当前内容');
    final replaceAll = input['replace_all'] == true;
    if (count > 1 && !replaceAll) {
      return ToolResult.error('old_string 出现 $count 次，不唯一。请提供更多上下文或使用 replace_all=true');
    }
    final junk = junkCommentRejection(newStr, abs);
    if (junk != null) return ToolResult.error(junk);
    await ctx.snapshot?.call(abs);
    final updated = replaceAll ? text.replaceAll(oldStr, newStr) : text.replaceFirst(oldStr, newStr);
    // 实时展示替换内容逐行写入的进度
    await _emitLineProgress(ctx, newStr, phase: 'edit');
    if (ctx.cancel.isCancelled) return ToolResult.error('已取消编辑：$abs');
    await file.writeAsString(updated);
    return ToolResult('Edited $abs: replaced ${replaceAll ? count : 1} occurrence(s)',
        metadata: {'path': abs, 'replaced': replaceAll ? count : 1});
  }
}

class MultiEditTool extends BaseTool {
  @override
  final ToolSpec spec = const ToolSpec(
    name: 'MultiEdit',
    description: '对同一文件按顺序应用多个精确字符串替换；任意一个失败则整个调用不写入。',
    risk: Risk.write,
    inputSchema: {
      'type': 'object',
      'properties': {
        'file_path': {'type': 'string'},
        'description': {'type': 'string', 'description': '一句简短中文说明：这次修改是做什么的（展示在审批弹窗）'},
        'edits': {
          'type': 'array',
          'items': {
            'type': 'object',
            'properties': {
              'old_string': {'type': 'string', 'minLength': 1},
              'new_string': {'type': 'string'},
              'replace_all': {'type': 'boolean'},
            },
            'required': ['old_string', 'new_string'],
            'additionalProperties': false,
          },
        },
      },
      'required': ['file_path', 'edits'],
      'additionalProperties': false,
    },
  );

  @override
  Future<ToolResult> run(Map<String, dynamic> input, ToolContext ctx) async {
    final abs = resolvePath(ctx.cwd, input['file_path'] as String);
    final file = File(abs);
    if (!file.existsSync()) return ToolResult.error('文件不存在：$abs');
    var text = await file.readAsString();
    final edits = (input['edits'] as List).cast<Map>();
    if (edits.isEmpty) return ToolResult.error('edits 不能为空');
    for (var i = 0; i < edits.length; i++) {
      final oldStr = edits[i]['old_string'] as String;
      final newStr = edits[i]['new_string'] as String;
      final replaceAll = edits[i]['replace_all'] == true;
      final count = oldStr.allMatches(text).length;
      if (count == 0) return ToolResult.error('第 ${i + 1} 个编辑未找到 old_string，未写入任何修改');
      if (count > 1 && !replaceAll) {
        return ToolResult.error('第 ${i + 1} 个编辑的 old_string 出现 $count 次，不唯一，未写入任何修改');
      }
      final junk = junkCommentRejection(newStr, abs);
      if (junk != null) return ToolResult.error('第 ${i + 1} 个编辑：$junk');
      text = replaceAll ? text.replaceAll(oldStr, newStr) : text.replaceFirst(oldStr, newStr);
    }
    await ctx.snapshot?.call(abs);
    // 实时展示所有替换内容逐行写入的进度
    final combinedNew = edits.map((e) => e['new_string'] as String).join('\n');
    await _emitLineProgress(ctx, combinedNew, phase: 'edit');
    if (ctx.cancel.isCancelled) return ToolResult.error('已取消编辑：$abs');
    await file.writeAsString(text);
    return ToolResult('Applied ${edits.length} edit(s) to $abs', metadata: {'path': abs});
  }
}

class NotebookEditTool extends BaseTool {
  @override
  final ToolSpec spec = const ToolSpec(
    name: 'NotebookEdit',
    description: '替换或插入 Jupyter notebook (.ipynb) 的某个 cell 源码。',
    risk: Risk.write,
    inputSchema: {
      'type': 'object',
      'properties': {
        'notebook_path': {'type': 'string'},
        'cell_id': {'type': 'string', 'description': '要替换的 cell id；省略则追加新 cell'},
        'new_source': {'type': 'string'},
        'cell_type': {'type': 'string', 'enum': ['code', 'markdown']},
        'description': {'type': 'string', 'description': '一句简短中文说明：这次 notebook 修改是做什么的'},
      },
      'required': ['notebook_path', 'new_source'],
      'additionalProperties': false,
    },
  );

  @override
  Future<ToolResult> run(Map<String, dynamic> input, ToolContext ctx) async {
    final abs = resolvePath(ctx.cwd, input['notebook_path'] as String);
    final file = File(abs);
    if (!file.existsSync()) return ToolResult.error('notebook 不存在：$abs');
    final dynamic nb;
    try {
      nb = jsonDecode(await file.readAsString());
    } on FormatException catch (e) {
      return ToolResult.error('不是合法 JSON：${e.message}');
    }
    if (nb is! Map || nb['cells'] is! List) return ToolResult.error('不是有效的 .ipynb 文件');
    final cells = nb['cells'] as List;
    final newSource = input['new_source'] as String;
    final lines = newSource.split('\n').map((l) => '$l\n').toList();
    final cellId = input['cell_id'] as String?;
    await ctx.snapshot?.call(abs);
    if (cellId == null) {
      cells.add({
        'cell_type': input['cell_type'] as String? ?? 'code',
        'metadata': <String, dynamic>{},
        'source': lines,
        if ((input['cell_type'] as String? ?? 'code') == 'code') 'outputs': <dynamic>[],
        'execution_count': null,
      });
    } else {
      final cell = cells.whereType<Map>().where((c) => c['id'] == cellId).firstOrNull;
      if (cell == null) return ToolResult.error('未找到 id 为 $cellId 的 cell');
      cell['source'] = lines;
    }
    await file.writeAsString(const JsonEncoder.withIndent(' ').convert(nb));
    return ToolResult(cellId == null ? 'Appended new cell to $abs' : 'Updated cell $cellId in $abs');
  }
}

class GlobTool extends BaseTool {
  @override
  final ToolSpec spec = const ToolSpec(
    name: 'Glob',
    description: '按 glob 模式查找文件（支持 **、*、?），按修改时间从新到旧返回，最多 200 条。',
    risk: Risk.readOnly,
    inputSchema: {
      'type': 'object',
      'properties': {
        'pattern': {'type': 'string', 'minLength': 1},
        'path': {'type': 'string', 'description': '搜索根目录，默认当前工作目录'},
      },
      'required': ['pattern'],
      'additionalProperties': false,
    },
  );

  @override
  Future<ToolResult> run(Map<String, dynamic> input, ToolContext ctx) async {
    final root = resolvePath(ctx.cwd, input['path'] as String? ?? '.');
    if (!Directory(root).existsSync()) return ToolResult.error('目录不存在：$root');
    final re = pathGlobToRegExp(input['pattern'] as String);
    final matches = <({String rel, DateTime mtime})>[];
    for (final f in _walkFiles(root)) {
      final rel = _rel(root, f.path);
      if (re.hasMatch(rel)) {
        DateTime m;
        try {
          m = f.lastModifiedSync();
        } on FileSystemException {
          m = DateTime.fromMillisecondsSinceEpoch(0);
        }
        matches.add((rel: rel, mtime: m));
      }
    }
    matches.sort((a, b) => b.mtime.compareTo(a.mtime));
    if (matches.isEmpty) return ToolResult('No files found');
    final shown = matches.take(200).map((m) => m.rel).join('\n');
    final suffix = matches.length > 200 ? '\n... 共 ${matches.length} 个匹配，仅显示前 200 个' : '';
    return ToolResult('$shown$suffix', metadata: {'count': matches.length});
  }
}

class GrepTool extends BaseTool {
  @override
  final ToolSpec spec = const ToolSpec(
    name: 'Grep',
    description: '用正则表达式搜索文件内容，返回 path:line:text。支持 glob 过滤与大小写选项。',
    risk: Risk.readOnly,
    inputSchema: {
      'type': 'object',
      'properties': {
        'pattern': {'type': 'string', 'minLength': 1},
        'path': {'type': 'string'},
        'glob': {'type': 'string', 'description': '文件名/路径 glob，如 *.dart 或 lib/**/*.dart'},
        'case_insensitive': {'type': 'boolean'},
      },
      'required': ['pattern'],
      'additionalProperties': false,
    },
  );

  @override
  Future<ToolResult> run(Map<String, dynamic> input, ToolContext ctx) async {
    final root = resolvePath(ctx.cwd, input['path'] as String? ?? '.');
    final entityType = FileSystemEntity.typeSync(root);
    if (entityType == FileSystemEntityType.notFound) return ToolResult.error('路径不存在：$root');
    final RegExp re;
    try {
      re = RegExp(input['pattern'] as String, caseSensitive: input['case_insensitive'] != true);
    } on FormatException catch (e) {
      return ToolResult.error('非法正则：${e.message}');
    }
    final glob = input['glob'] as String?;
    final globRe = glob == null
        ? null
        : pathGlobToRegExp(glob.contains('/') ? glob : '**/$glob', caseSensitive: false);
    final files = entityType == FileSystemEntityType.file
        ? [File(root)]
        : _walkFiles(root);
    final out = <String>[];
    var count = 0;
    for (final f in files) {
      if (ctx.cancel.isCancelled) break;
      if (globRe != null) {
        final rel = _rel(root, f.path);
        final base = f.uri.pathSegments.last;
        if (!globRe.hasMatch(rel) && !globRe.hasMatch(base)) continue;
      }
      try {
        if (f.lengthSync() > 2 * 1024 * 1024) continue;
        final bytes = f.readAsBytesSync();
        if (_looksBinary(bytes)) continue;
        final lines = const LineSplitter().convert(utf8.decode(bytes, allowMalformed: true));
        for (var i = 0; i < lines.length; i++) {
          if (re.hasMatch(lines[i])) {
            out.add('${_rel(root, f.path)}:${i + 1}:${lines[i]}');
            count++;
            if (count >= 200) break;
          }
        }
      } on FileSystemException {
        continue;
      }
      if (count >= 200) break;
    }
    if (out.isEmpty) return ToolResult('No matches found');
    final suffix = count >= 200 ? '\n... 已达到 200 条上限，请缩小搜索范围' : '';
    return ToolResult('${out.join('\n')}$suffix', metadata: {'count': count});
  }
}
