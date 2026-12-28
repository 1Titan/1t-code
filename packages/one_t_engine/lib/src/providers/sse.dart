import 'dart:async';
import 'dart:convert';

class SseEvent {
  final String event;
  final String data;
  const SseEvent(this.event, this.data);
}

/// 解析 Server-Sent Events 字节流。处理跨 chunk 的行、CRLF、多行 data 与注释。
Stream<SseEvent> parseSse(Stream<List<int>> bytes) async* {
  var buffer = '';
  String eventName = '';
  final dataLines = <String>[];

  final pending = <SseEvent>[];

  SseEvent? flush() {
    if (dataLines.isEmpty) {
      eventName = '';
      return null;
    }
    final e = SseEvent(eventName, dataLines.join('\n'));
    dataLines.clear();
    eventName = '';
    return e;
  }

  void handleLine(String line) {
    if (line.endsWith('\r')) line = line.substring(0, line.length - 1);
    if (line.isEmpty) {
      final e = flush();
      if (e != null) pending.add(e);
    } else if (line.startsWith(':')) {
      // 注释行
    } else if (line.startsWith('event:')) {
      eventName = line.substring(6).trim();
    } else if (line.startsWith('data:')) {
      var d = line.substring(5);
      if (d.startsWith(' ')) d = d.substring(1);
      dataLines.add(d);
    }
    // id:/retry: 忽略
  }

  await for (final chunk in bytes.transform(utf8.decoder)) {
    buffer += chunk;
    while (true) {
      final idx = buffer.indexOf('\n');
      if (idx < 0) break;
      final line = buffer.substring(0, idx);
      buffer = buffer.substring(idx + 1);
      handleLine(line);
      while (pending.isNotEmpty) {
        yield pending.removeAt(0);
      }
    }
  }
  // 处理流结束时没有换行结尾的最后一行
  if (buffer.isNotEmpty) {
    handleLine(buffer);
    while (pending.isNotEmpty) {
      yield pending.removeAt(0);
    }
  }
  final e = flush();
  if (e != null) yield e;
}
