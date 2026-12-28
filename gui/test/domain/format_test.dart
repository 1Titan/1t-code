import 'package:flutter_test/flutter_test.dart';
import 'package:one_t_code_gui/src/domain/format.dart';

void main() {
  group('formatCount / formatTokens', () {
    test('formatCount uses thousands separators', () {
      expect(formatCount(0), '0');
      expect(formatCount(999), '999');
      expect(formatCount(1000), '1,000');
      expect(formatCount(1234567), '1,234,567');
      expect(formatCount(-12345), '-12,345');
    });

    test('formatTokens switches to abbreviations at 10000', () {
      expect(formatTokens(0), '0');
      expect(formatTokens(9999), '9,999');
      expect(formatTokens(10000), '10k');
      expect(formatTokens(12300), '12.3k');
      expect(formatTokens(999999), '1000k');
      expect(formatTokens(1000000), '1M');
      expect(formatTokens(1234567), '1.2M');
      expect(formatTokens(2000000000), '2B');
      expect(formatTokens(-12300), '-12.3k');
    });
  });

  group('formatCost', () {
    test('under one dollar keeps four decimals', () {
      expect(formatCost(0), '\$0.0000');
      expect(formatCost(0.0123), '\$0.0123');
      expect(formatCost(0.5), '\$0.5000');
    });

    test('one dollar or more keeps two decimals', () {
      expect(formatCost(1), '\$1.00');
      expect(formatCost(1.236), '\$1.24');
      expect(formatCost(42.5), '\$42.50');
    });

    test('handles negative and NaN', () {
      expect(formatCost(-0.0123), '-\$0.0123');
      expect(formatCost(-2.5), '-\$2.50');
      expect(formatCost(double.nan), '\$0.00');
    });
  });

  group('formatDuration', () {
    test('sub-minute durations show seconds with one decimal', () {
      expect(formatDuration(-5), '0.0s');
      expect(formatDuration(0), '0.0s');
      expect(formatDuration(800), '0.8s');
      expect(formatDuration(2300), '2.3s');
      expect(formatDuration(59999), '59.9s');
    });

    test('minutes and hours are padded', () {
      expect(formatDuration(60000), '1m 00s');
      expect(formatDuration(65000), '1m 05s');
      expect(formatDuration(3599000), '59m 59s');
      expect(formatDuration(3600000), '1h 00m');
      expect(formatDuration(3665000), '1h 01m');
    });
  });

  group('formatPercent', () {
    test('formats 0-1 fractions with one decimal', () {
      expect(formatPercent(0), '0.0%');
      expect(formatPercent(0.6234), '62.3%');
      expect(formatPercent(1), '100.0%');
      expect(formatPercent(1.5), '150.0%');
      expect(formatPercent(-0.2), '0.0%');
      expect(formatPercent(double.nan), '0.0%');
    });
  });

  group('formatAbsoluteTime / formatRelativeTime', () {
    final base = DateTime(2026, 12, 28, 18, 16, 5);

    test('absolute time zh and en', () {
      expect(formatAbsoluteTime(base), '2026-12-28 18:16');
      expect(formatAbsoluteTime(base, language: 'en'), 'Dec 28, 2026 18:16');
      expect(
        formatAbsoluteTime(DateTime(2026, 1, 2, 3, 4), language: 'en'),
        'Jan 2, 2026 03:04',
      );
    });

    test('relative time zh thresholds', () {
      expect(
        formatRelativeTime(base, now: base.add(const Duration(seconds: 59))),
        '刚刚',
      );
      expect(
        formatRelativeTime(
          base,
          now: base.subtract(const Duration(seconds: 5)),
        ),
        '刚刚',
      );
      expect(
        formatRelativeTime(base, now: base.add(const Duration(minutes: 1))),
        '1 分钟前',
      );
      expect(
        formatRelativeTime(base, now: base.add(const Duration(minutes: 59))),
        '59 分钟前',
      );
      expect(
        formatRelativeTime(base, now: base.add(const Duration(hours: 1))),
        '1 小时前',
      );
      expect(
        formatRelativeTime(base, now: base.add(const Duration(hours: 23))),
        '23 小时前',
      );
      expect(
        formatRelativeTime(base, now: base.add(const Duration(days: 1))),
        '1 天前',
      );
      expect(
        formatRelativeTime(base, now: base.add(const Duration(days: 6))),
        '6 天前',
      );
      expect(
        formatRelativeTime(base, now: base.add(const Duration(days: 7))),
        '2026-12-28 18:16',
      );
    });

    test('relative time en thresholds', () {
      expect(formatRelativeTime(base, now: base, language: 'en'), 'just now');
      expect(
        formatRelativeTime(
          base,
          now: base.add(const Duration(minutes: 3)),
          language: 'en',
        ),
        '3 min ago',
      );
      expect(
        formatRelativeTime(
          base,
          now: base.add(const Duration(hours: 2)),
          language: 'en',
        ),
        '2 h ago',
      );
      expect(
        formatRelativeTime(
          base,
          now: base.add(const Duration(days: 5)),
          language: 'en',
        ),
        '5 d ago',
      );
      expect(
        formatRelativeTime(
          base,
          now: base.add(const Duration(days: 8)),
          language: 'en',
        ),
        'Dec 28, 2026 18:16',
      );
    });

    test('missing now defaults to DateTime.now', () {
      expect(
        formatRelativeTime(DateTime.now().subtract(const Duration(hours: 2))),
        '2 小时前',
      );
    });
  });

  group('redactSecrets', () {
    test('replaces values whose keys match the pattern case-insensitively', () {
      final input = {
        'api_key': 'sk-123',
        'API_TOKEN': 'tok',
        'clientSecret': 's',
        'password': 'p',
        'Authorization': 'Bearer x',
        'Cookie': 'a=b',
        'file_path': '/tmp/a.txt',
      };
      final redacted = redactSecrets(input) as Map<String, dynamic>;
      expect(redacted['api_key'], '••••••');
      expect(redacted['API_TOKEN'], '••••••');
      expect(redacted['clientSecret'], '••••••');
      expect(redacted['password'], '••••••');
      expect(redacted['Authorization'], '••••••');
      expect(redacted['Cookie'], '••••••');
      expect(redacted['file_path'], '/tmp/a.txt');
    });

    test('recurses through nested maps and lists', () {
      final input = {
        'headers': [
          {'name': 'X-Test', 'value': 'ok'},
          {'name': 'Authorization', 'secret_value': 'raw'},
        ],
        'nested': {'token': 'abc', 'keep': 42},
      };
      expect(redactSecrets(input), {
        'headers': [
          {'name': 'X-Test', 'value': 'ok'},
          {'name': 'Authorization', 'secret_value': '••••••'},
        ],
        'nested': {'token': '••••••', 'keep': 42},
      });
    });

    test('leaves scalars and null untouched', () {
      expect(redactSecrets('plain'), 'plain');
      expect(redactSecrets(12), 12);
      expect(redactSecrets(null), isNull);
      expect(redactSecrets(const []), <Object?>[]);
    });
  });

  group('maskSecret', () {
    test('keeps first and last four characters', () {
      expect(maskSecret(''), '');
      expect(maskSecret('abcd'), '••••');
      expect(maskSecret('12345678'), '••••••••');
      expect(maskSecret('123456789'), '1234…6789');
      expect(maskSecret('sk-abcdefwxyz'), 'sk-a…wxyz');
    });
  });

  group('truncate', () {
    test('boundary values', () {
      expect(truncate('hello', 5), 'hello');
      expect(truncate('hello', 6), 'hello');
      expect(truncate('hello', 5), 'hello');
      expect(truncate('hello!', 5), 'hell…');
      expect(truncate('hello', 1), '…');
      expect(truncate('hello', 0), '');
      expect(truncate('hello', -3), '');
      expect(truncate('', 3), '');
    });

    test('counts runes instead of code units', () {
      expect(truncate('😀😀😀', 3), '😀😀😀');
      expect(truncate('😀😀😀', 2), '😀…');
    });
  });
}
