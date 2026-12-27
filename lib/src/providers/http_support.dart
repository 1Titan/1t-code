import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../core/errors.dart';
import '../core/models.dart';
import 'sse.dart';

class HttpResponseHandle {
  final HttpClient client;
  final HttpClientResponse response;
  HttpResponseHandle(this.client, this.response);
}

/// 发送 POST JSON 并返回 SSE 事件流；非 2xx 映射为结构化 HarnessError。
Future<({HttpClient client, HttpClientResponse response})> postJsonForStream({
  required Uri uri,
  required Map<String, String> headers,
  required Map<String, dynamic> body,
  required CancelToken? cancel,
  required String providerLabel,
}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 60);
  cancel?.addListener(() => client.close(force: true));
  try {
    final req = await client.postUrl(uri);
    headers.forEach(req.headers.set);
    req.headers.set('content-type', 'application/json');
    req.headers.set('accept', 'text/event-stream');
    req.add(utf8.encode(jsonEncode(body)));
    final resp = await req.close();
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final text = await utf8.decodeStream(resp).catchError((_) => '');
      client.close(force: true);
      throw _mapHttpError(resp.statusCode, text, resp.headers, providerLabel);
    }
    return (client: client, response: resp);
  } on HarnessError {
    rethrow;
  } on SocketException catch (e) {
    client.close(force: true);
    throw ProviderError('网络错误：${e.message}', retryable: true);
  } on HttpException catch (e) {
    client.close(force: true);
    throw ProviderError('HTTP 错误：${e.message}', retryable: true);
  } on TimeoutException {
    client.close(force: true);
    throw ProviderError('连接超时', retryable: true);
  } on HandshakeException catch (e) {
    client.close(force: true);
    // TLS 握手中断通常是代理/网络瞬时抖动，标记为可重试由引擎退避重试
    throw ProviderError('TLS 握手失败：${e.message}', retryable: true);
  } on TlsException catch (e) {
    client.close(force: true);
    throw ProviderError('TLS 错误：${e.message}', retryable: true);
  }
}

/// 把流式读取阶段的异常映射为结构化错误；网络/TLS 瞬时故障标记可重试。
HarnessError mapStreamError(Object e) {
  if (e is HarnessError) return e;
  if (e is HandshakeException) return ProviderError('TLS 握手失败：${e.message}', retryable: true);
  if (e is TlsException) return ProviderError('TLS 错误：${e.message}', retryable: true);
  if (e is SocketException) return ProviderError('网络错误：${e.message}', retryable: true);
  if (e is HttpException) return ProviderError('HTTP 错误：${e.message}', retryable: true);
  if (e is TimeoutException) return ProviderError('连接超时', retryable: true);
  if (e is IOException) return ProviderError('网络 I/O 错误：$e', retryable: true);
  return asHarnessError(e);
}

HarnessError _mapHttpError(int status, String bodyText, HttpHeaders headers, String label) {
  String message = bodyText.trim();
  String? code;
  String? requestId;
  try {
    final j = jsonDecode(bodyText);
    if (j is Map) {
      final err = j['error'];
      if (err is Map) {
        message = (err['message'] ?? message).toString();
        code = err['type']?.toString() ?? err['code']?.toString();
      } else if (err is String) {
        message = err;
      }
      requestId = j['request_id']?.toString() ?? (err is Map ? err['request_id']?.toString() : null);
    }
  } on FormatException {
    // 保留原始文本
  }
  if (message.length > 500) message = '${message.substring(0, 500)}...';
  if (status == 401 || status == 403) {
    return AuthError('$label 鉴权失败（$status）：$message', requestId: requestId);
  }
  if (status == 429) {
    Duration? retryAfter;
    final ra = headers.value('retry-after');
    if (ra != null) {
      final secs = int.tryParse(ra.trim());
      if (secs != null) retryAfter = Duration(seconds: secs);
    }
    return RateLimitedError('$label 限流（429）：$message', retryAfter: retryAfter, requestId: requestId);
  }
  if (status == 400 || status == 413 || status == 422) {
    if (RegExp(r'context|too long|maximum context|token', caseSensitive: false).hasMatch(message) &&
        RegExp(r'exceed|too long|overflow|maximum|limit', caseSensitive: false).hasMatch(message)) {
      return ContextOverflowError('$label 上下文超限：$message');
    }
    return ProviderError(message, status: status, code: code, retryable: false, requestId: requestId);
  }
  if (status == 408 || status >= 500) {
    return ProviderError(message, status: status, code: code, retryable: true, requestId: requestId);
  }
  return ProviderError(message, status: status, code: code, retryable: false, requestId: requestId);
}

/// 把 SSE 字节流转成事件；JSON 解析失败不崩溃。
Stream<({String event, Map<String, dynamic> json})> sseJson(
    Stream<List<int>> bytes, CancelToken? cancel) async* {
  await for (final e in parseSse(bytes)) {
    if (cancel?.isCancelled ?? false) break;
    if (e.data.trim().isEmpty) continue;
    if (e.data.trim() == '[DONE]') {
      yield (event: e.event.isEmpty ? 'done' : e.event, json: <String, dynamic>{});
      continue;
    }
    try {
      final j = jsonDecode(e.data);
      if (j is Map) {
        yield (event: e.event, json: j.cast<String, dynamic>());
      }
    } on FormatException {
      continue;
    }
  }
}
