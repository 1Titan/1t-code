/// 工具摘要与流式参数预览的纯函数，行为对照根包 `tui/transcript.dart`。
const List<String> _toolSummaryKeys = [
  'file_path',
  'notebook_path',
  'command',
  'pattern',
  'url',
  'query',
  'description',
  'prompt',
  'name',
  'question',
];

String _shortSummary(String raw) {
  final oneLine = raw.replaceAll('\n', ' ⏎ ');
  return oneLine.length > 80 ? '${oneLine.substring(0, 80)}…' : oneLine;
}

/// 按工具名从入参中提取一行摘要，最长 80 字符。
String toolSummary(String name, Map<String, dynamic> input) {
  String pick(List<String> keys) {
    for (final key in keys) {
      final value = input[key];
      if (value != null) return value.toString();
    }
    return '';
  }

  final raw = switch (name) {
    'Bash' || 'Shell' => pick(const ['command']),
    'Read' ||
    'Write' ||
    'Edit' ||
    'MultiEdit' ||
    'PreciseEdit' => pick(const ['file_path']),
    'NotebookEdit' => pick(const ['notebook_path']),
    'Glob' || 'Grep' => pick(const ['pattern']),
    'WebFetch' => pick(const ['url']),
    'WebSearch' => pick(const ['query']),
    'Task' => pick(const ['description', 'prompt']),
    'Skill' => pick(const ['name']),
    'AskUserQuestion' => pick(const ['question']),
    'TodoWrite' => '${(input['todos'] as List?)?.length ?? 0} 项',
    _ => input.isEmpty ? '' : input.toString(),
  };
  return _shortSummary(raw);
}

/// 从（可能不完整的）JSON 片段中提取某字符串字段的全部已接收片段。
List<String> extractPartialJsonStrings(String raw, String key) {
  final pattern = RegExp('"${RegExp.escape(key)}"\\s*:\\s*"');
  final out = <String>[];
  var from = 0;
  while (true) {
    final match = pattern.firstMatch(raw.substring(from));
    if (match == null) break;
    final start = from + match.end;
    final decoded = _decodePartialJsonString(raw, start);
    out.add(decoded.text);
    if (!decoded.closed) break;
    from = decoded.next;
  }
  return out;
}

/// 从（可能不完整的）JSON 片段中提取某字符串字段的首个已接收片段；未出现时为 null。
String? extractPartialJsonString(String raw, String key) {
  final all = extractPartialJsonStrings(raw, key);
  return all.isEmpty ? null : all.first;
}

({String text, bool closed, int next}) _decodePartialJsonString(
  String raw,
  int start,
) {
  final buffer = StringBuffer();
  var index = start;
  while (index < raw.length) {
    final code = raw.codeUnitAt(index);
    if (code == 0x22) {
      return (text: buffer.toString(), closed: true, next: index + 1);
    }
    if (code == 0x5c && index + 1 < raw.length) {
      final next = raw[index + 1];
      switch (next) {
        case 'n':
          buffer.write('\n');
        case 't':
          buffer.write('\t');
        case 'r':
          buffer.write('\r');
        case 'b':
          buffer.write('\b');
        case 'f':
          buffer.write('\f');
        case '"':
          buffer.write('"');
        case '\\':
          buffer.write('\\');
        case '/':
          buffer.write('/');
        case 'u':
          if (index + 6 > raw.length) {
            return (text: buffer.toString(), closed: false, next: raw.length);
          }
          final unit = int.tryParse(
            raw.substring(index + 2, index + 6),
            radix: 16,
          );
          if (unit == null) {
            return (text: buffer.toString(), closed: false, next: raw.length);
          }
          buffer.writeCharCode(unit);
          index += 6;
          continue;
        default:
          buffer.write(next);
      }
      index += 2;
      continue;
    }
    buffer.writeCharCode(code);
    index++;
  }
  return (text: buffer.toString(), closed: false, next: raw.length);
}

/// 根据已接收的原始 JSON 片段生成部分摘要；尚无可用字段时返回空串。
String partialToolSummary(String name, String rawInput) {
  if (rawInput.isEmpty) return '';
  final keys = switch (name) {
    'Bash' || 'Shell' => const ['command'],
    'Read' ||
    'Write' ||
    'Edit' ||
    'MultiEdit' ||
    'PreciseEdit' => const ['file_path'],
    'NotebookEdit' => const ['notebook_path'],
    'Glob' || 'Grep' => const ['pattern'],
    'WebFetch' => const ['url'],
    'WebSearch' => const ['query'],
    'Task' => const ['description', 'prompt'],
    'Skill' => const ['name'],
    'AskUserQuestion' => const ['question'],
    _ => _toolSummaryKeys,
  };
  for (final key in keys) {
    final value = extractPartialJsonString(rawInput, key);
    if (value != null && value.isNotEmpty) return _shortSummary(value);
  }
  return '';
}
