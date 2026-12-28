import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'code_block.dart';

const double _blockGap = 12;
const double _listIndent = 20;

enum _BlockKind { heading, paragraph, code, list, quote, hr, table }

class _Block {
  const _Block(
    this.kind, {
    this.level = 0,
    this.text = '',
    this.lang,
    this.items = const [],
    this.children = const [],
  });

  final _BlockKind kind;
  final int level;
  final String text;
  final String? lang;
  final List<_ListItem> items;
  final List<_Block> children;
}

class _ListItem {
  const _ListItem(this.indent, this.marker, this.text);

  final int indent;
  final String marker;
  final String text;
}

bool _isFence(String line) => line.startsWith('```') || line.startsWith('~~~');

final RegExp _headingRe = RegExp(r'^(#{1,6})\s+(.*)$');
final RegExp _hrRe = RegExp(r'^(-{3,}|\*{3,}|_{3,})$');
final RegExp _listRe = RegExp(r'^(\s*)([-*+]|\d+\.)\s+(.*)$');

bool _isBlockStart(String line) {
  if (line.isEmpty) return true;
  return _isFence(line) ||
      _headingRe.hasMatch(line) ||
      _hrRe.hasMatch(line) ||
      line.startsWith('>') ||
      line.startsWith('|') ||
      _listRe.hasMatch(line);
}

int _collectFence(List<String> lines, int start, List<_Block> out) {
  final trimmed = lines[start].trim();
  final char = trimmed[0];
  final lang = trimmed.replaceFirst(RegExp(r'^[`~]+'), '').trim();
  final code = <String>[];
  var i = start + 1;
  while (i < lines.length) {
    final t = lines[i].trim();
    if (t.length >= 3 &&
        t.startsWith(char * 3) &&
        t.replaceAll(char, '').isEmpty) {
      out.add(_Block(_BlockKind.code, text: code.join('\n'), lang: lang));
      return i + 1;
    }
    code.add(lines[i]);
    i++;
  }
  out.add(_Block(_BlockKind.code, text: code.join('\n'), lang: lang));
  return i;
}

int _collectList(List<String> lines, int start, List<_Block> out) {
  final items = <_ListItem>[];
  var i = start;
  while (i < lines.length) {
    final m = _listRe.firstMatch(lines[i]);
    if (m == null) break;
    final raw = m.group(2)!;
    final ordered = raw.endsWith('.');
    final indent = m.group(1)!.length >= 2 ? 1 : 0;
    final bullet = ordered ? raw : (indent == 0 ? '•' : '◦');
    items.add(_ListItem(indent, bullet, m.group(3)!));
    i++;
  }
  out.add(_Block(_BlockKind.list, items: items));
  return i;
}

int _collectQuote(List<String> lines, int start, List<_Block> out) {
  final inner = <String>[];
  var i = start;
  while (i < lines.length && lines[i].trimLeft().startsWith('>')) {
    final s = lines[i].trimLeft().substring(1);
    inner.add(s.startsWith(' ') ? s.substring(1) : s);
    i++;
  }
  out.add(_Block(_BlockKind.quote, children: _parseLines(inner)));
  return i;
}

int _collectTable(List<String> lines, int start, List<_Block> out) {
  final rows = <String>[];
  var i = start;
  while (i < lines.length && lines[i].trimLeft().startsWith('|')) {
    rows.add(lines[i].trim());
    i++;
  }
  out.add(_Block(_BlockKind.table, text: rows.join('\n')));
  return i;
}

int _collectParagraph(List<String> lines, int start, List<_Block> out) {
  final buffer = <String>[];
  var i = start;
  while (i < lines.length && (i == start || !_isBlockStart(lines[i].trim()))) {
    buffer.add(lines[i].trim());
    i++;
  }
  out.add(_Block(_BlockKind.paragraph, text: buffer.join('\n')));
  return i;
}

List<_Block> _parseLines(List<String> lines) {
  final out = <_Block>[];
  var i = 0;
  while (i < lines.length) {
    final line = lines[i];
    final trimmed = line.trim();
    if (trimmed.isEmpty) {
      i++;
    } else if (_isFence(trimmed)) {
      i = _collectFence(lines, i, out);
    } else if (_headingRe.hasMatch(trimmed)) {
      final m = _headingRe.firstMatch(trimmed)!;
      out.add(
        _Block(
          _BlockKind.heading,
          level: m.group(1)!.length,
          text: m.group(2)!,
        ),
      );
      i++;
    } else if (_hrRe.hasMatch(trimmed)) {
      out.add(const _Block(_BlockKind.hr));
      i++;
    } else if (trimmed.startsWith('>')) {
      i = _collectQuote(lines, i, out);
    } else if (trimmed.startsWith('|')) {
      i = _collectTable(lines, i, out);
    } else if (_listRe.hasMatch(line)) {
      i = _collectList(lines, i, out);
    } else {
      i = _collectParagraph(lines, i, out);
    }
  }
  return out;
}

typedef _Token = ({int next, InlineSpan span});

({int next, InlineSpan span})? _parseBold(
  String text,
  int i,
  TextStyle base,
  AppTokens t,
) {
  if (i + 1 >= text.length || text[i + 1] != text[i]) return null;
  final marker = text.substring(i, i + 2);
  final end = text.indexOf(marker, i + 2);
  if (end <= i + 2) return null;
  final style = base.copyWith(fontWeight: t.weightSemibold);
  return (
    next: end + 2,
    span: TextSpan(
      style: style,
      children: _inline(text.substring(i + 2, end), style, t),
    ),
  );
}

bool _isWordChar(int c) =>
    (c >= 48 && c <= 57) || (c >= 65 && c <= 90) || (c >= 97 && c <= 122);

int _findItalicClose(String text, int start, String marker) {
  for (var j = start + 1; j < text.length; j++) {
    if (text[j] != marker || text[j - 1] == ' ') continue;
    if (marker == '_' &&
        j + 1 < text.length &&
        _isWordChar(text.codeUnitAt(j + 1))) {
      continue;
    }
    if (j + 1 < text.length && text[j + 1] == marker) {
      j++;
      continue;
    }
    return j;
  }
  return -1;
}

_Token? _parseItalic(String text, int i, TextStyle base, AppTokens t) {
  final marker = text[i];
  if (marker == '_' && i > 0 && _isWordChar(text.codeUnitAt(i - 1))) {
    return null;
  }
  if (i + 1 >= text.length || text[i + 1] == ' ' || text[i + 1] == marker) {
    return null;
  }
  final end = _findItalicClose(text, i, marker);
  if (end < 0) return null;
  final style = base.copyWith(fontStyle: FontStyle.italic);
  return (
    next: end + 1,
    span: TextSpan(
      style: style,
      children: _inline(text.substring(i + 1, end), style, t),
    ),
  );
}

_Token? _parseInlineCode(String text, int i, TextStyle base, AppTokens t) {
  final end = text.indexOf('`', i + 1);
  if (end <= i + 1) return null;
  final style = base.copyWith(
    fontFamily: AppTokens.fontMono.first,
    fontFamilyFallback: AppTokens.fallbackMono,
    backgroundColor: t.codeInlineBg,
    color: t.text,
    fontSize: t.textCode,
    height: t.leadingCode,
  );
  return (
    next: end + 1,
    span: TextSpan(text: text.substring(i + 1, end), style: style),
  );
}

_Token? _parseLink(String text, int i, TextStyle base, AppTokens t) {
  final closeText = text.indexOf('](', i + 1);
  if (closeText <= i + 1) return null;
  final closeUrl = text.indexOf(')', closeText + 2);
  if (closeUrl < 0) return null;
  final label = text.substring(i + 1, closeText);
  final url = text.substring(closeText + 2, closeUrl);
  final linkStyle = base.copyWith(
    color: t.primary,
    decoration: TextDecoration.underline,
  );
  final spans = <InlineSpan>[TextSpan(text: label, style: linkStyle)];
  if (url.isNotEmpty && url != label) {
    spans.add(
      TextSpan(
        text: ' ($url)',
        style: base.copyWith(color: t.textMuted, fontSize: t.textXs),
      ),
    );
  }
  return (next: closeUrl + 1, span: TextSpan(style: base, children: spans));
}

_Token? _parseToken(String text, int i, TextStyle base, AppTokens t) {
  final c = text[i];
  if (c == '\\' && i + 1 < text.length && '*_`[]'.contains(text[i + 1])) {
    return (next: i + 2, span: TextSpan(text: text[i + 1], style: base));
  }
  if (c == '`') return _parseInlineCode(text, i, base, t);
  if (c == '*' || c == '_') {
    return _parseBold(text, i, base, t) ?? _parseItalic(text, i, base, t);
  }
  if (c == '[') return _parseLink(text, i, base, t);
  return null;
}

List<InlineSpan> _inline(String text, TextStyle base, AppTokens t) {
  final spans = <InlineSpan>[];
  final buffer = StringBuffer();
  void flush() {
    if (buffer.isEmpty) return;
    spans.add(TextSpan(text: buffer.toString(), style: base));
    buffer.clear();
  }

  var i = 0;
  while (i < text.length) {
    final token = _parseToken(text, i, base, t);
    if (token != null) {
      flush();
      spans.add(token.span);
      i = token.next;
      continue;
    }
    buffer.write(text[i]);
    i++;
  }
  flush();
  return spans;
}

TextStyle _bodyStyle(AppTokens t, {Color? color}) => TextStyle(
  color: color ?? t.text,
  fontSize: t.textBody,
  height: t.leadingNormal,
  fontWeight: t.weightRegular,
);

const List<({double size, double height})> _headingScale = [
  (size: 18, height: 26),
  (size: 16, height: 24),
  (size: 15, height: 22),
  (size: 14, height: 22),
  (size: 14, height: 22),
];

TextStyle _headingStyle(AppTokens t, int level, {Color? color}) {
  final index = level < 1 ? 0 : (level > 5 ? 4 : level - 1);
  final spec = _headingScale[index];
  return TextStyle(
    color: color ?? t.text,
    fontSize: spec.size,
    fontWeight: t.weightSemibold,
    height: spec.height / spec.size,
    letterSpacing: index < 2 ? -0.2 : 0,
  );
}

Widget _rich(String text, TextStyle base, AppTokens t) => SelectableText.rich(
  TextSpan(style: base, children: _inline(text, base, t)),
);

Widget _buildList(_Block block, AppTokens t, {Color? color}) {
  final base = _bodyStyle(t, color: color);
  final bulletStyle = base.copyWith(color: t.textMuted);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final item in block.items)
        Padding(
          padding: EdgeInsets.only(
            left: item.indent > 0 ? _listIndent : 0,
            bottom: t.space1,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: _listIndent,
                child: Text(item.marker, style: bulletStyle),
              ),
              Expanded(child: _rich(item.text, base, t)),
            ],
          ),
        ),
    ],
  );
}

Widget _buildQuote(_Block block, AppTokens t) {
  return Container(
    padding: EdgeInsets.only(left: t.space3),
    decoration: BoxDecoration(
      border: Border(left: BorderSide(color: t.divider, width: 2)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final child in block.children)
          Padding(
            padding: EdgeInsets.only(bottom: t.space2),
            child: _buildBlock(child, t, color: t.textMuted),
          ),
      ],
    ),
  );
}

Widget _buildBlock(_Block block, AppTokens t, {Color? color}) {
  switch (block.kind) {
    case _BlockKind.heading:
      return _rich(block.text, _headingStyle(t, block.level, color: color), t);
    case _BlockKind.paragraph:
      return _rich(block.text, _bodyStyle(t, color: color), t);
    case _BlockKind.code:
      return CodeBlock(code: block.text, language: block.lang);
    case _BlockKind.table:
      return CodeBlock(code: block.text);
    case _BlockKind.hr:
      return Divider(color: t.divider, height: t.space4);
    case _BlockKind.list:
      return _buildList(block, t, color: color);
    case _BlockKind.quote:
      return _buildQuote(block, t);
  }
}

/// 自研 Markdown 视图：支持标题、粗斜体、行内代码、围栏代码、列表、引用、链接与表格降级。
class MarkdownView extends StatelessWidget {
  /// 创建 Markdown 视图。
  const MarkdownView({
    super.key,
    required this.markdown,
    this.isStreaming = false,
  });

  /// Markdown 原文。
  final String markdown;

  /// 是否处于流式生成（未闭合围栏仍渲染，末尾显示光标）。
  final bool isStreaming;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final empty = markdown.trim().isEmpty;
    if (empty && !isStreaming) return const SizedBox.shrink();
    final blocks = _parseLines(markdown.split('\n'));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final block in blocks)
          Padding(
            padding: const EdgeInsets.only(bottom: _blockGap),
            child: _buildBlock(block, t),
          ),
        if (isStreaming)
          Container(
            key: const Key('markdown-streaming-cursor'),
            width: 2,
            height: 16,
            color: t.primary,
          ),
      ],
    );
  }
}
