import 'screen.dart';
import 'width.dart';

/// 终端 Markdown 渲染：
/// 支持围栏代码块（带左侧色条与语言标签）、标题、无序/有序/任务列表、引用、分隔线、
/// 管道表格，以及行内 `代码`、**粗体**、*斜体*、~~删除线~~、[链接](url)、<自动链接>。
/// 未闭合的代码围栏按代码处理（适配流式输出）。返回的每一行显示宽度都不超过 width。
List<String> renderMarkdown(String text, int width, Theme theme) {
  if (width <= 0) return [text];
  final lines = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
  final out = <String>[];
  var i = 0;
  while (i < lines.length) {
    final line = lines[i];
    final trimmed = line.trimLeft();

    final fence = RegExp(r'^(`{3,}|~{3,})\s*([\w#+.-]*)\s*$').firstMatch(trimmed);
    if (fence != null) {
      final marker = fence.group(1)!;
      final lang = fence.group(2) ?? '';
      final fenceChar = marker[0];
      i++;
      final code = <String>[];
      while (i < lines.length) {
        final t = lines[i].trimLeft();
        if (t.startsWith(fenceChar * 3) && RegExp('^${RegExp.escape(fenceChar)}{3,}\\s*\$').hasMatch(t)) {
          i++;
          break;
        }
        code.add(lines[i]);
        i++;
      }
      final bar = theme.fg(theme.border, '▎');
      final label = lang.isEmpty ? '' : ' ${theme.subtle(lang)}';
      if (label.isNotEmpty) out.add('$bar$label');
      for (final c in code) {
        final cleaned = c.replaceAll('\t', '  ');
        if (cleaned.trim().isEmpty) {
          out.add(bar);
          continue;
        }
        final wrapped = wrapToWidth(theme.fg(theme.code, cleaned), width - 2);
        for (final w in wrapped) {
          out.add('$bar $w');
        }
      }
      continue;
    }

    final heading = RegExp(r'^(#{1,6})\s+(.*)$').firstMatch(trimmed);
    if (heading != null) {
      final level = heading.group(1)!.length;
      final content = renderInline(heading.group(2)!.replaceAll(RegExp(r'\s+#+\s*$'), ''), theme);
      final styled = level <= 2 ? theme.primary(theme.bold(theme.underline(stripAnsi(content)))) : theme.bold(content);
      out.addAll(wrapToWidth(styled, width));
      i++;
      continue;
    }

    if (RegExp(r'^([-*_])(\s*\1){2,}\s*$').hasMatch(trimmed)) {
      out.add(theme.fg(theme.border, '─' * (width < 40 ? width : 40)));
      i++;
      continue;
    }

    // 4. 表格：当前行与下一行构成表头 + 分隔行
    if (trimmed.startsWith('|') && i + 1 < lines.length && RegExp(r'^\s*\|?\s*:?-{2,}:?\s*(\|\s*:?-{2,}:?\s*)*\|?\s*$').hasMatch(lines[i + 1])) {
      final rows = <List<String>>[_splitTableRow(lines[i])];
      i += 2;
      while (i < lines.length && lines[i].trim().startsWith('|')) {
        rows.add(_splitTableRow(lines[i]));
        i++;
      }
      out.addAll(_renderTable(rows, width, theme));
      continue;
    }

    // 5. 引用
    if (trimmed.startsWith('>')) {
      final bar = theme.fg(theme.border, '▏');
      while (i < lines.length && lines[i].trimLeft().startsWith('>')) {
        var content = lines[i].trimLeft().substring(1);
        if (content.startsWith(' ')) content = content.substring(1);
        if (content.trim().isEmpty) {
          out.add(bar);
        } else {
          final styled = renderInline(content, theme);
          for (final w in wrapToWidth(styled, width - 2)) {
            out.add('$bar $w');
          }
        }
        i++;
      }
      continue;
    }

    // 6. 列表（无序 / 有序 / 任务）
    final list = RegExp(r'^(\s*)([-*+]|\d+[.)])\s+(.*)$').firstMatch(line);
    if (list != null) {
      final indent = list.group(1)!.replaceAll('\t', '  ').length;
      final level = indent ~/ 2;
      final markerRaw = list.group(2)!;
      var content = list.group(3)!;
      String marker;
      if (RegExp(r'^\d').hasMatch(markerRaw)) {
        marker = theme.primary('$markerRaw');
      } else {
        final task = RegExp(r'^\[([ xX])\]\s+(.*)$').firstMatch(content);
        if (task != null) {
          marker = task.group(1)!.toLowerCase() == 'x' ? theme.ok('☑') : theme.subtle('☐');
          content = task.group(2)!;
        } else {
          marker = theme.primary('•');
        }
      }
      final prefixPlain = '${'  ' * level}$marker ';
      final prefixWidth = displayWidth(prefixPlain);
      final avail = width - prefixWidth > 8 ? width - prefixWidth : 8;
      final styled = renderInline(content, theme);
      final wrapped = wrapToWidth(styled, avail);
      for (var k = 0; k < wrapped.length; k++) {
        out.add(k == 0 ? '$prefixPlain${wrapped[k]}' : '${' ' * prefixWidth}${wrapped[k]}');
      }
      i++;
      continue;
    }

    // 7. 普通段落
    if (trimmed.isEmpty) {
      out.add('');
    } else {
      final styled = renderInline(line.replaceAll('\t', '  '), theme);
      out.addAll(wrapToWidth(styled, width));
    }
    i++;
  }
  return out;
}

List<String> _splitTableRow(String line) {
  var t = line.trim();
  if (t.startsWith('|')) t = t.substring(1);
  if (t.endsWith('|')) t = t.substring(0, t.length - 1);
  return t.split('|').map((c) => c.trim()).toList();
}

List<String> _renderTable(List<List<String>> rows, int width, Theme theme) {
  final cols = rows.fold<int>(0, (a, r) => r.length > a ? r.length : a);
  if (cols == 0) return const [];
  final widths = List<int>.filled(cols, 3);
  for (final r in rows) {
    for (var c = 0; c < cols; c++) {
      final cell = c < r.length ? stripAnsi(renderInline(r[c], theme)) : '';
      final w = displayWidth(cell);
      if (w > widths[c] && w <= 40) widths[c] = w;
    }
  }
  // 总宽度超限时按比例收缩
  int total() => widths.fold<int>(0, (a, b) => a + b) + (cols - 1) * 3;
  while (total() > width && widths.any((w) => w > 4)) {
    var maxIdx = 0;
    for (var c = 1; c < cols; c++) {
      if (widths[c] > widths[maxIdx]) maxIdx = c;
    }
    widths[maxIdx]--;
  }
  final sep = theme.fg(theme.border, ' │ ');
  final out = <String>[];
  String formatRow(List<String> cells, {required bool header}) {
    final parts = <String>[];
    for (var c = 0; c < cols; c++) {
      final raw = c < cells.length ? cells[c] : '';
      final styled = renderInline(raw, theme);
      final plainW = displayWidth(stripAnsi(styled));
      final cell = plainW > widths[c] ? truncateToWidth(styled, widths[c]) : '$styled${' ' * (widths[c] - plainW)}';
      parts.add(header ? theme.bold(cell) : cell);
    }
    return parts.join(sep);
  }

  out.add(formatRow(rows.first, header: true));
  out.add(theme.fg(theme.border, widths.map((w) => '─' * w).join('─┼─')));
  for (final r in rows.skip(1)) {
    out.add(formatRow(r, header: false));
  }
  return out;
}

/// 行内 Markdown 渲染。保持文字内容不变（链接只显示文字，不追加 URL），确保宽度可控。
String renderInline(String text, Theme theme) {
  if (text.isEmpty) return text;
  final sb = StringBuffer();
  // 按反引号切分：奇数段是行内代码
  final segments = text.split('`');
  for (var s = 0; s < segments.length; s++) {
    final seg = segments[s];
    if (s.isOdd) {
      if (seg.isEmpty) {
        sb.write('`');
      } else {
        sb.write(theme.chip(seg));
      }
      continue;
    }
    sb.write(_inlineNormal(seg, theme));
  }
  return sb.toString();
}

String _inlineNormal(String text, Theme theme) {
  var out = text;
  // 链接 [text](url) → 只显示 text（强调色 + 下划线）
  out = out.replaceAllMapped(RegExp(r'\[([^\]]+)\]\(([^)\s]+)\)'), (m) {
    final label = m.group(1)!;
    final url = m.group(2)!;
    final shown = label == url ? url : label;
    return theme.fg(theme.accent, theme.underline(shown));
  });
  // 自动链接
  out = out.replaceAllMapped(RegExp(r'<((?:https?|mailto):[^>\s]+)>'), (m) => theme.fg(theme.accent, theme.underline(m.group(1)!)));
  out = out.replaceAllMapped(RegExp(r'\*\*([^*]+)\*\*'), (m) => theme.bold(m.group(1)!));
  out = out.replaceAllMapped(RegExp(r'__([^_]+)__'), (m) => theme.bold(m.group(1)!));
  out = out.replaceAllMapped(RegExp(r'~~([^~]+)~~'), (m) => theme.strike(m.group(1)!));
  out = out.replaceAllMapped(RegExp(r'(?<![\w*])\*([^*\n]+)\*(?!\*)'), (m) => theme.italic(m.group(1)!));
  out = out.replaceAllMapped(RegExp(r'(?<![\w_])_([^_\n]+)_(?![\w_])'), (m) => theme.italic(m.group(1)!));
  return out;
}
