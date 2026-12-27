import 'screen.dart';
import 'width.dart';

enum DiffKind { same, add, del }

class DiffLine {
  final DiffKind kind;
  final String text;
  final int? oldNo;
  final int? newNo;
  const DiffLine(this.kind, this.text, {this.oldNo, this.newNo});
}

/// 行级 LCS diff。先去掉公共前后缀，再对中间部分做 LCS；规模过大时退化为整体替换。
List<DiffLine> lineDiff(String oldText, String newText, {int maxCells = 2000000}) {
  final a = oldText.isEmpty ? <String>[] : oldText.replaceAll('\r\n', '\n').split('\n');
  final b = newText.isEmpty ? <String>[] : newText.replaceAll('\r\n', '\n').split('\n');
  var start = 0;
  while (start < a.length && start < b.length && a[start] == b[start]) {
    start++;
  }
  var endA = a.length, endB = b.length;
  while (endA > start && endB > start && a[endA - 1] == b[endB - 1]) {
    endA--;
    endB--;
  }
  final out = <DiffLine>[];
  for (var i = 0; i < start; i++) {
    out.add(DiffLine(DiffKind.same, a[i], oldNo: i + 1, newNo: i + 1));
  }
  final midA = a.sublist(start, endA);
  final midB = b.sublist(start, endB);
  final n = midA.length, m = midB.length;
  if (n * m > maxCells) {
    for (var i = 0; i < n; i++) {
      out.add(DiffLine(DiffKind.del, midA[i], oldNo: start + i + 1));
    }
    for (var j = 0; j < m; j++) {
      out.add(DiffLine(DiffKind.add, midB[j], newNo: start + j + 1));
    }
  } else {
    // dp[i][j] = LCS(midA[i:], midB[j:])
    final dp = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
    for (var i = n - 1; i >= 0; i--) {
      for (var j = m - 1; j >= 0; j--) {
        dp[i][j] = midA[i] == midB[j] ? dp[i + 1][j + 1] + 1 : (dp[i + 1][j] >= dp[i][j + 1] ? dp[i + 1][j] : dp[i][j + 1]);
      }
    }
    var i = 0, j = 0;
    final mid = <DiffLine>[];
    while (i < n && j < m) {
      if (midA[i] == midB[j]) {
        mid.add(DiffLine(DiffKind.same, midA[i], oldNo: start + i + 1, newNo: start + j + 1));
        i++;
        j++;
      } else if (dp[i + 1][j] >= dp[i][j + 1]) {
        mid.add(DiffLine(DiffKind.del, midA[i], oldNo: start + i + 1));
        i++;
      } else {
        mid.add(DiffLine(DiffKind.add, midB[j], newNo: start + j + 1));
        j++;
      }
    }
    while (i < n) {
      mid.add(DiffLine(DiffKind.del, midA[i], oldNo: start + i + 1));
      i++;
    }
    while (j < m) {
      mid.add(DiffLine(DiffKind.add, midB[j], newNo: start + j + 1));
      j++;
    }
    // 删除行排在新增行之前，阅读更顺
    out.addAll(_orderDeletionsFirst(mid));
  }
  for (var i = 0; i < a.length - endA; i++) {
    out.add(DiffLine(DiffKind.same, a[endA + i], oldNo: endA + i + 1, newNo: endB + i + 1));
  }
  return out;
}

/// 把相邻的「新增…删除」重排为「删除…新增」。
List<DiffLine> _orderDeletionsFirst(List<DiffLine> lines) {
  final out = <DiffLine>[];
  var i = 0;
  while (i < lines.length) {
    if (lines[i].kind == DiffKind.same) {
      out.add(lines[i]);
      i++;
      continue;
    }
    final dels = <DiffLine>[];
    final adds = <DiffLine>[];
    while (i < lines.length && lines[i].kind != DiffKind.same) {
      if (lines[i].kind == DiffKind.del) {
        dels.add(lines[i]);
      } else {
        adds.add(lines[i]);
      }
      i++;
    }
    out
      ..addAll(dels)
      ..addAll(adds);
  }
  return out;
}

/// 渲染 diff 为终端行（带 +/- 与颜色），超过 maxChanges 行时折叠并提示。
/// 返回每行都不超过 width。
List<String> renderDiffLines(
  String oldText,
  String newText, {
  required int width,
  required Theme theme,
  int maxChanges = 10,
  bool expand = false,
  bool newFile = false,
}) {
  final lines = newFile ? _allAdded(newText) : lineDiff(oldText, newText);
  final totalChanges = lines.where((l) => l.kind != DiffKind.same).length;
  // 折叠模式：只保留有变化的行及紧邻的一行上下文
  List<DiffLine> shown;
  if (expand || totalChanges <= maxChanges) {
    shown = lines;
  } else {
    final keep = <int>{};
    var used = 0;
    for (var i = 0; i < lines.length && used < maxChanges; i++) {
      if (lines[i].kind != DiffKind.same) {
        keep.add(i);
        if (i > 0 && lines[i - 1].kind == DiffKind.same && keep.contains(i - 2)) keep.add(i - 1);
        used++;
      }
    }
    shown = [
      for (var i = 0; i < lines.length; i++)
        if (keep.contains(i)) lines[i]
    ];
  }
  final out = <String>[];
  final avail = width - 2 > 8 ? width - 2 : 8;
  var lastIdx = -1;
  for (final l in shown) {
    final idx = lines.indexOf(l);
    if (lastIdx >= 0 && idx - lastIdx > 1 && !expand) {
      out.add(theme.subtle('  ⋮'));
    }
    lastIdx = idx;
    final wrapped = l.text.isEmpty ? <String>[''] : wrapToWidth(l.text.replaceAll('\t', '  '), avail);
    for (var k = 0; k < wrapped.length; k++) {
      switch (l.kind) {
        case DiffKind.add:
          out.add(k == 0 ? '${theme.ok('+')} ${theme.ok(wrapped[k])}' : '  ${theme.ok(wrapped[k])}');
        case DiffKind.del:
          out.add(k == 0 ? '${theme.err('-')} ${theme.err(wrapped[k])}' : '  ${theme.err(wrapped[k])}');
        case DiffKind.same:
          out.add(k == 0 ? '  ${theme.subtle(wrapped[k])}' : '  ${theme.subtle(wrapped[k])}');
      }
    }
  }
  if (shown.length < lines.length) {
    out.add(theme.subtle('  … +${lines.length - shown.length} 行（Ctrl+O 展开完整 diff）'));
  }
  return out;
}

List<DiffLine> _allAdded(String text) {
  if (text.isEmpty) return const [];
  final lines = text.replaceAll('\r\n', '\n').split('\n');
  // 末尾换行产生的空行不计入
  final count = lines.isNotEmpty && lines.last.isEmpty ? lines.length - 1 : lines.length;
  return [for (var i = 0; i < count; i++) DiffLine(DiffKind.add, lines[i], newNo: i + 1)];
}
