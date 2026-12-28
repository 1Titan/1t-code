/// 数字、时间与敏感信息格式化的纯函数集合（无 I/O、无 Flutter 依赖）。
const String _secretMask = '••••••';
const List<String> _monthAbbreviations = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
final RegExp _secretKeyPattern = RegExp(
  r'key|token|secret|password|authorization|cookie',
  caseSensitive: false,
);

String _groupThousands(int value) {
  final digits = value.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return value < 0 ? '-$buffer' : buffer.toString();
}

String _trimDecimal(double value) =>
    value.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');

/// 整数的千分位格式，如 `12,345`。
String formatCount(int count) => _groupThousands(count);

/// token 数量格式：小于 10000 用千分位，之后依次用 k / M / B 缩写（如 `12.3k`）。
String formatTokens(int count) {
  final magnitude = count.abs();
  if (magnitude < 10000) return _groupThousands(count);
  final sign = count < 0 ? '-' : '';
  if (magnitude < 1000000) return '$sign${_trimDecimal(magnitude / 1000)}k';
  if (magnitude < 1000000000) {
    return '$sign${_trimDecimal(magnitude / 1000000)}M';
  }
  return '$sign${_trimDecimal(magnitude / 1000000000)}B';
}

/// 美元费用格式：不足 1 美元保留四位小数，否则保留两位（如 `$0.0123`、`$1.23`）。
String formatCost(double cost) {
  if (cost.isNaN) return '\$0.00';
  final amount = cost.abs();
  final digits = amount >= 1
      ? amount.toStringAsFixed(2)
      : amount.toStringAsFixed(4);
  return cost < 0 ? '-\$$digits' : '\$$digits';
}

/// 毫秒耗时格式：不足 1 分钟为秒（如 `0.8s`），之后为 `1m 05s` / `1h 05m`。
String formatDuration(int milliseconds) {
  final ms = milliseconds < 0 ? 0 : milliseconds;
  if (ms < 60000) {
    final tenths = ms ~/ 100;
    return '${tenths ~/ 10}.${tenths % 10}s';
  }
  final totalSeconds = ms ~/ 1000;
  final seconds = totalSeconds % 60;
  final minutes = totalSeconds ~/ 60;
  if (minutes < 60) return '${minutes}m ${seconds.toString().padLeft(2, '0')}s';
  return '${minutes ~/ 60}h ${(minutes % 60).toString().padLeft(2, '0')}m';
}

/// 比例（0–1）的百分比格式，保留一位小数，如 `0.6234` → `62.3%`。
String formatPercent(double fraction) {
  if (fraction.isNaN) return '0.0%';
  final value = fraction < 0 ? 0.0 : fraction;
  return '${(value * 100).toStringAsFixed(1)}%';
}

/// 绝对时间格式：`zh` 为 `YYYY-MM-DD HH:mm`，`en` 为 `Dec 28, 2026 18:16`（本地时区）。
String formatAbsoluteTime(DateTime time, {String language = 'zh'}) {
  final local = time.toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  if (language == 'en') {
    return '${_monthAbbreviations[local.month - 1]} ${local.day}, ${local.year} $hour:$minute';
  }
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  return '${local.year}-$month-$day $hour:$minute';
}

/// 相对时间格式；达到 7 天回退到 [formatAbsoluteTime]。
String formatRelativeTime(
  DateTime time, {
  DateTime? now,
  String language = 'zh',
}) {
  final current = now ?? DateTime.now();
  final diff = current.difference(time);
  final english = language == 'en';
  if (diff.isNegative || diff.inMinutes < 1) return english ? 'just now' : '刚刚';
  if (diff.inHours < 1) {
    return english ? '${diff.inMinutes} min ago' : '${diff.inMinutes} 分钟前';
  }
  if (diff.inDays < 1) {
    return english ? '${diff.inHours} h ago' : '${diff.inHours} 小时前';
  }
  if (diff.inDays < 7) {
    return english ? '${diff.inDays} d ago' : '${diff.inDays} 天前';
  }
  return formatAbsoluteTime(time, language: language);
}

/// 递归脱敏：键名匹配 `key|token|secret|password|authorization|cookie` 的值替换为 `••••••`。
Object? redactSecrets(Object? value) {
  if (value is Map) {
    final out = <String, Object?>{};
    value.forEach((key, item) {
      final name = key.toString();
      out[name] = _secretKeyPattern.hasMatch(name)
          ? _secretMask
          : redactSecrets(item);
    });
    return out;
  }
  if (value is Iterable) return value.map(redactSecrets).toList();
  return value;
}

/// 密钥掩码：保留首尾各 4 位（如 `abcd…wxyz`），不超过 8 位时全部遮蔽。
String maskSecret(String secret) {
  if (secret.isEmpty) return '';
  if (secret.length <= 8) return '•' * secret.length;
  return '${secret.substring(0, 4)}…${secret.substring(secret.length - 4)}';
}

/// 按字符（rune）截断文本；超长时保留前 `maxLength - 1` 个字符并追加 `…`。
String truncate(String text, int maxLength) {
  if (maxLength <= 0) return '';
  final runes = text.runes;
  if (runes.length <= maxLength) return text;
  if (maxLength == 1) return '…';
  return '${String.fromCharCodes(runes.take(maxLength - 1))}…';
}
