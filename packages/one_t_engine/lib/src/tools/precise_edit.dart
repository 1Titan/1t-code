import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../core/models.dart';
import '../core/sha256.dart';
import '../permissions/permissions.dart';
import 'comment_lint.dart';
import 'tool.dart';

/// 行号 → 字节偏移索引：构建一次后缓存，后续按行定位直接 O(1) 取字节区间，
/// 不再逐行扫描或比对整段旧文本。
class LineIndex {
  final String path;
  final int size;
  final DateTime modified;
  final Uint8List bytes;

  /// 每行起始字节偏移（下标 0 对应第 1 行）。
  final List<int> lineStarts;

  LineIndex._(this.path, this.size, this.modified, this.bytes, this.lineStarts);

  int get lineCount => lineStarts.length;

  static LineIndex build(String path, Uint8List bytes, DateTime modified) {
    final starts = <int>[];
    if (bytes.isEmpty) {
      starts.add(0);
    } else {
      starts.add(0);
      for (var i = 0; i < bytes.length; i++) {
        if (bytes[i] == 0x0a && i + 1 < bytes.length) starts.add(i + 1);
      }
    }
    return LineIndex._(path, bytes.length, modified, bytes, starts);
  }

  bool matches(FileStat stat) => stat.size == size && stat.modified == modified;

  int _startByte(int startLine) => lineStarts[startLine - 1];

  int _endByte(int endLine) => endLine < lineCount ? lineStarts[endLine] : bytes.length;

  /// 目标行范围的精确字节切片（包含末尾换行符）。
  Uint8List slice(int startLine, int endLine) =>
      Uint8List.sublistView(bytes, _startByte(startLine), _endByte(endLine));

  /// 目标行范围的 SHA-256（与 [ReadTool] 的 include_hash 输出一致）。
  String rangeHash(int startLine, int endLine) => sha256Hex(slice(startLine, endLine));

  String rangeText(int startLine, int endLine) => utf8.decode(slice(startLine, endLine), allowMalformed: true);

  /// 用 [newText] 替换第 [startLine]..[endLine] 行（1-based，含两端），返回新文件字节。
  Uint8List splice(int startLine, int endLine, String newText) {
    final start = _startByte(startLine);
    final end = _endByte(endLine);
    var replacement = utf8.encode(newText);
    final hasFollowing = end < bytes.length;
    final oldEndedWithNewline = end > start && bytes[end - 1] == 0x0a;
    final newEndsWithNewline = replacement.isNotEmpty && replacement[replacement.length - 1] == 0x0a;
    // 后面还有行、或原来以换行结尾时，保持行边界完整
    if (replacement.isNotEmpty && !newEndsWithNewline && (hasFollowing || oldEndedWithNewline)) {
      replacement = Uint8List.fromList([...replacement, 0x0a]);
    }
    final out = BytesBuilder(copy: false)
      ..add(Uint8List.sublistView(bytes, 0, start))
      ..add(replacement)
      ..add(Uint8List.sublistView(bytes, end));
    return out.takeBytes();
  }
}

class PreciseEditResult {
  final bool ok;
  final String content;
  final Map<String, dynamic> metadata;
  final bool isError;
  const PreciseEditResult({
    required this.ok,
    required this.content,
    this.metadata = const {},
    this.isError = false,
  });
}

/// 精准编辑子系统：按行号 + 内容哈希直接定位并替换，避免模型把整段旧文本放进 old_string 逐行比对。
class PreciseEditEngine {
  final Map<String, LineIndex> _cache = {};

  /// 缓存的索引数量（测试/诊断用）。
  int get cachedIndexes => _cache.length;

  /// 读取文件的行索引（mtime 与大小未变时直接复用缓存，不重复扫描行）。
  Future<LineIndex> indexOf(String absPath) async {
    final f = File(absPath);
    final stat = await f.stat();
    if (stat.type == FileSystemEntityType.notFound) {
      throw FileSystemException('文件不存在', absPath);
    }
    final cached = _cache[absPath];
    if (cached != null && cached.matches(stat)) return cached;
    final bytes = await f.readAsBytes();
    final idx = LineIndex.build(absPath, bytes, stat.modified);
    _cache[absPath] = idx;
    return idx;
  }

  void invalidate(String absPath) => _cache.remove(absPath);

  /// 把第 [startLine]..[endLine] 行替换为 [newText]；可选 [expectedSha256] 防止基于过期内容误改。
  Future<PreciseEditResult> editRange({
    required String absPath,
    required int startLine,
    required int endLine,
    required String newText,
    String? expectedSha256,
  }) async {
    final LineIndex index;
    try {
      index = await indexOf(absPath);
    } on FileSystemException catch (e) {
      return PreciseEditResult(ok: false, isError: true, content: '无法读取文件：${e.message}（$absPath）');
    }
    if (startLine < 1 || endLine < startLine) {
      return PreciseEditResult(
          ok: false, isError: true, content: '无效行范围：$startLine-$endLine（start_line 从 1 开始且不能大于 end_line）');
    }
    if (endLine > index.lineCount) {
      return PreciseEditResult(
          ok: false,
          isError: true,
          content: '行范围超出文件：$startLine-$endLine，当前文件共 ${index.lineCount} 行');
    }
    final actualHash = index.rangeHash(startLine, endLine);
    final expected = expectedSha256?.trim().toLowerCase() ?? '';
    if (expected.isNotEmpty && expected != actualHash) {
      final preview = index.rangeText(startLine, endLine);
      final clipped = preview.length > 300 ? '${preview.substring(0, 300)}...' : preview;
      return PreciseEditResult(
        ok: false,
        isError: true,
        content: '目标行已变化，未修改文件：第 $startLine-$endLine 行当前 sha256=$actualHash，'
            '与 expected_sha256=$expected 不一致。当前内容：\n$clipped',
      );
    }
    final newBytes = index.splice(startLine, endLine, newText);
    final tmp = File('$absPath.tmp');
    try {
      await tmp.writeAsBytes(newBytes, flush: true);
      try {
        await tmp.rename(absPath);
      } on FileSystemException {
        await File(absPath).writeAsBytes(newBytes, flush: true);
        try {
          await tmp.delete();
        } on FileSystemException {
          // 忽略临时文件清理失败
        }
      }
    } on FileSystemException catch (e) {
      return PreciseEditResult(ok: false, isError: true, content: '写入失败：${e.message}');
    }
    // 立即用新内容刷新缓存，下一次编辑无需重新读盘/扫描
    final stat = await File(absPath).stat();
    final updated = LineIndex.build(absPath, newBytes, stat.modified);
    _cache[absPath] = updated;
    final newLineCount = '\n'.allMatches(newText).length + (newText.isEmpty || newText.endsWith('\n') ? 0 : 1);
    final newEnd = startLine + newLineCount - 1;
    final newHash = newLineCount > 0 ? updated.rangeHash(startLine, newEnd) : '';
    return PreciseEditResult(
      ok: true,
      content: 'Replaced $absPath lines $startLine-$endLine with $newLineCount line(s)'
          '${newLineCount > 0 ? ' (new range $startLine-$newEnd sha256=$newHash)' : ''}; '
          'file now has ${updated.lineCount} lines',
      metadata: {
        'path': absPath,
        'start_line': startLine,
        'end_line': newEnd,
        'line_count': updated.lineCount,
        'lines_written': newLineCount,
        'sha256': newHash,
      },
    );
  }
}

/// 精准编辑工具：用行号直接定位替换，不需要在 old_string 中重复旧内容。
class PreciseEditTool extends BaseTool {
  final PreciseEditEngine engine;

  PreciseEditTool({PreciseEditEngine? engine}) : engine = engine ?? PreciseEditEngine();

  @override
  final ToolSpec spec = const ToolSpec(
    name: 'PreciseEdit',
    description:
        '按行号精准替换文件内容：直接修改第 start_line..end_line 行，无需在输入中重复旧内容，节省 token。'
        '可先 Read(include_hash=true) 取得目标行的 sha256 作为 expected_sha256，防止文件已被改动时误写。',
    risk: Risk.write,
    inputSchema: {
      'type': 'object',
      'properties': {
        'file_path': {'type': 'string', 'description': '文件路径（绝对或相对）'},
        'start_line': {'type': 'integer', 'minimum': 1, 'description': '起始行号（从 1 开始，含）'},
        'end_line': {'type': 'integer', 'minimum': 1, 'description': '结束行号（从 1 开始，含）；省略时只替换 start_line 这一行'},
        'new_text': {'type': 'string', 'description': '替换后的新内容（可多行）；空字符串表示删除这些行'},
        'expected_sha256': {'type': 'string', 'description': '可选：目标行范围的 sha256 校验值，不匹配则拒绝修改'},
        'description': {'type': 'string', 'description': '一句简短中文说明：这次修改是做什么的（展示在审批弹窗）'},
      },
      'required': ['file_path', 'start_line', 'new_text'],
      'additionalProperties': false,
    },
  );

  @override
  Future<ToolResult> run(Map<String, dynamic> input, ToolContext ctx) async {
    final abs = resolvePath(ctx.cwd, input['file_path'] as String);
    final start = (input['start_line'] as num).toInt();
    final end = input['end_line'] == null ? start : (input['end_line'] as num).toInt();
    final newText = input['new_text'] as String;
    final junk = junkCommentRejection(newText, abs);
    if (junk != null) return ToolResult.error(junk);
    await ctx.snapshot?.call(abs);
    if (ctx.cancel.isCancelled) return ToolResult.error('已取消编辑：$abs');
    final res = await engine.editRange(
      absPath: abs,
      startLine: start,
      endLine: end,
      newText: newText,
      expectedSha256: input['expected_sha256'] as String?,
    );
    return res.ok
        ? ToolResult(res.content, metadata: res.metadata)
        : ToolResult.error(res.content);
  }
}
