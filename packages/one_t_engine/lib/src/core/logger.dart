import 'dart:io';

import '../context/context.dart' show dataHome;
import 'redact.dart';

/// 结构化日志：默认写入 `<dataHome>/logs/1t.log`，所有内容先脱敏。
class HarnessLogger {
  final String? filePath;
  final bool echoToStderr;
  HarnessLogger({String? filePath, this.echoToStderr = false})
      : filePath = filePath ?? '$dataHome${Platform.pathSeparator}logs${Platform.pathSeparator}1t.log';

  void log(String level, String message, {String? requestId, Map<String, Object?>? fields}) {
    final ts = DateTime.now().toUtc().toIso8601String();
    final safeMsg = Redact.apply(message);
    final safeFields = fields == null
        ? ''
        : ' ${fields.entries.map((e) => '${e.key}=${Redact.apply(e.value?.toString() ?? '')}').join(' ')}';
    final line = Redact.apply('[$ts] [$level]${requestId == null ? '' : ' [req=$requestId]'} $safeMsg$safeFields');
    if (echoToStderr) stderr.writeln(line);
    final path = filePath;
    if (path == null) return;
    try {
      final f = File(path);
      f.parent.createSync(recursive: true);
      f.writeAsStringSync('$line\n', mode: FileMode.append, flush: false);
    } on FileSystemException {
      // 日志写失败不影响主流程
    }
  }

  void info(String message, {String? requestId, Map<String, Object?>? fields}) =>
      log('INFO', message, requestId: requestId, fields: fields);
  void warn(String message, {String? requestId, Map<String, Object?>? fields}) =>
      log('WARN', message, requestId: requestId, fields: fields);
  void error(String message, {String? requestId, Map<String, Object?>? fields}) =>
      log('ERROR', message, requestId: requestId, fields: fields);
}
