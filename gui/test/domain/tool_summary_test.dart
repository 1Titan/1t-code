import 'package:flutter_test/flutter_test.dart';
import 'package:one_t_code_gui/src/domain/tool_summary.dart';

void main() {
  group('toolSummary (TUI sample parity)', () {
    test('picks the preferred key per tool', () {
      expect(toolSummary('Bash', {'command': 'git status'}), 'git status');
      expect(toolSummary('Shell', {'command': 'ls -la'}), 'ls -la');
      expect(toolSummary('Read', {'file_path': '/tmp/a.txt'}), '/tmp/a.txt');
      expect(
        toolSummary('Write', {'file_path': '/tmp/b.txt', 'content': 'x'}),
        '/tmp/b.txt',
      );
      expect(toolSummary('Edit', {'file_path': '/tmp/c.txt'}), '/tmp/c.txt');
      expect(
        toolSummary('MultiEdit', {'file_path': '/tmp/d.txt'}),
        '/tmp/d.txt',
      );
      expect(
        toolSummary('PreciseEdit', {'file_path': '/tmp/e.txt'}),
        '/tmp/e.txt',
      );
      expect(
        toolSummary('NotebookEdit', {'notebook_path': 'nb.ipynb'}),
        'nb.ipynb',
      );
      expect(toolSummary('Glob', {'pattern': '**/*.dart'}), '**/*.dart');
      expect(toolSummary('Grep', {'pattern': 'TODO'}), 'TODO');
      expect(
        toolSummary('WebFetch', {'url': 'https://example.com'}),
        'https://example.com',
      );
      expect(
        toolSummary('WebSearch', {'query': 'dart patterns'}),
        'dart patterns',
      );
      expect(toolSummary('Task', {'description': '调研', 'prompt': '详细'}), '调研');
      expect(toolSummary('Task', {'prompt': '只有提示词'}), '只有提示词');
      expect(toolSummary('Skill', {'name': 'modern-2026'}), 'modern-2026');
      expect(toolSummary('AskUserQuestion', {'question': '继续吗？'}), '继续吗？');
    });

    test('TodoWrite counts todos and unknown tools fall back to toString', () {
      expect(
        toolSummary('TodoWrite', {
          'todos': [
            {'a': 1},
            {'b': 2},
          ],
        }),
        '2 项',
      );
      expect(toolSummary('TodoWrite', const {}), '0 项');
      expect(toolSummary('Mystery', const {}), '');
      expect(toolSummary('Mystery', {'x': 1}), '{x: 1}');
    });

    test('collapses newlines and clips at 80 characters', () {
      expect(
        toolSummary('Bash', {'command': 'echo a\necho b'}),
        'echo a ⏎ echo b',
      );
      final long = 'x' * 90;
      final summary = toolSummary('Bash', {'command': long});
      expect(summary, '${'x' * 80}…');
      expect(toolSummary('Bash', {'command': 'x' * 80}), 'x' * 80);
    });

    test('coerces non-string values with toString', () {
      expect(toolSummary('Grep', {'pattern': 123}), '123');
      expect(toolSummary('Bash', {'command': null}), '');
    });
  });

  group('extractPartialJsonString(s)', () {
    test('extracts open and closed string values with escapes', () {
      expect(
        extractPartialJsonString('{"command":"git sta', 'command'),
        'git sta',
      );
      expect(
        extractPartialJsonString('{"command":"git status"}', 'command'),
        'git status',
      );
      expect(
        extractPartialJsonString(
          r'{"content":"line1\nline2\t\"q\""}',
          'content',
        ),
        'line1\nline2\t"q"',
      );
      expect(
        extractPartialJsonString(r'{"content":"a\\b"}', 'content'),
        r'a\b',
      );
      expect(extractPartialJsonString(r'{"content":"A中"}', 'content'), 'A中');
      expect(extractPartialJsonString('{"other":"x"}', 'command'), isNull);
      expect(extractPartialJsonString('', 'command'), isNull);
    });

    test('handles truncated escapes and unicode', () {
      expect(extractPartialJsonString(r'{"content":"abc\', 'content'), r'abc\');
      expect(
        extractPartialJsonString(r'{"content":"abc\u00', 'content'),
        'abc',
      );
      expect(
        extractPartialJsonString(r'{"content":"abc\uZZZZ"}', 'content'),
        'abc',
      );
      expect(
        extractPartialJsonString(r'{"content":"abc\x"}', 'content'),
        'abcx',
      );
    });

    test('plural variant returns every closed occurrence', () {
      const raw =
          '{"edits":[{"new_string":"one"},{"new_string":"two"},{"new_string":"thr';
      expect(extractPartialJsonStrings(raw, 'new_string'), [
        'one',
        'two',
        'thr',
      ]);
      expect(extractPartialJsonString(raw, 'new_string'), 'one');
    });

    test('escapes regex characters in keys', () {
      expect(extractPartialJsonString('{"a.b":"v"}', 'a.b'), 'v');
    });
  });

  group('partialToolSummary', () {
    test('empty or unmatched input yields empty summary', () {
      expect(partialToolSummary('Bash', ''), '');
      expect(partialToolSummary('Bash', '{"other":"x"}'), '');
    });

    test('selects the tool-specific key', () {
      expect(partialToolSummary('Bash', '{"command":"git sta'), 'git sta');
      expect(partialToolSummary('Read', '{"file_path":"/tmp/a'), '/tmp/a');
      expect(
        partialToolSummary('Write', '{"file_path":"/tmp/b","content":"hello'),
        '/tmp/b',
      );
      expect(partialToolSummary('Glob', '{"pattern":"**/*.d'), '**/*.d');
      expect(
        partialToolSummary('WebFetch', '{"url":"https://ex'),
        'https://ex',
      );
      expect(
        partialToolSummary('Task', '{"prompt":"only prompt'),
        'only prompt',
      );
      expect(
        partialToolSummary('Task', '{"description":"first","prompt":"second"}'),
        'first',
      );
      expect(partialToolSummary('Skill', '{"name":"modern'), 'modern');
    });

    test('unknown tools use the shared fallback key list', () {
      expect(partialToolSummary('Mystery', '{"file_path":"/a/b'), '/a/b');
      expect(partialToolSummary('Mystery', '{"question":"why'), 'why');
    });

    test('skips empty values and clips long previews like toolSummary', () {
      expect(
        partialToolSummary('Task', '{"description":"","prompt":"p"}'),
        'p',
      );
      final long = 'y' * 100;
      expect(partialToolSummary('Bash', '{"command":"$long"}'), '${'y' * 80}…');
      expect(partialToolSummary('Bash', '{"command":"a\\nb"}'), 'a ⏎ b');
    });
  });
}
