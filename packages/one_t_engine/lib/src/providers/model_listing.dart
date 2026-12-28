import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../core/errors.dart';
import '../core/models.dart';

/// 从 provider API 获取到的模型信息。
class ModelInfo {
  final String id;
  final String? displayName;
  final String? ownedBy;
  final DateTime? createdAt;

  const ModelInfo({required this.id, this.displayName, this.ownedBy, this.createdAt});

  /// 列表中展示的文本：有独立显示名时附在模型 ID 后面。
  String get label {
    final d = displayName?.trim();
    if (d == null || d.isEmpty || d == id) return id;
    return '$id  —  $d';
  }
}

/// 可选端口：provider 若支持按当前 API Key 列出可用模型则实现它。
abstract class ModelLister {
  Future<List<ModelInfo>> listModels();
}

/// 向 provider 请求模型列表并排序；不支持列表的 provider 抛 ProviderError。
Future<List<ModelInfo>> listModelsForProvider(ModelProvider provider) async {
  if (provider is! ModelLister) {
    throw ProviderError('当前 provider（${provider.name}）不支持获取模型列表');
  }
  final models = await (provider as ModelLister).listModels();
  final seen = <String>{};
  final unique = <ModelInfo>[];
  for (final m in models) {
    if (m.id.trim().isEmpty) continue;
    if (seen.add(m.id)) unique.add(m);
  }
  unique.sort((a, b) => a.id.toLowerCase().compareTo(b.id.toLowerCase()));
  return unique;
}

/// 通用 GET JSON 请求（用于模型列表接口），非 2xx 映射为结构化错误。
Future<Map<String, dynamic>> getJson(
  Uri uri, {
  required Map<String, String> headers,
  required String providerLabel,
}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  try {
    final req = await client.getUrl(uri).timeout(const Duration(seconds: 20));
    req.headers.set('accept', 'application/json');
    headers.forEach(req.headers.set);
    final resp = await req.close().timeout(const Duration(seconds: 30));
    final text = await utf8.decodeStream(resp).timeout(const Duration(seconds: 30));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw _mapError(resp.statusCode, text, providerLabel, resp.headers);
    }
    final decoded = jsonDecode(text);
    if (decoded is Map) return decoded.cast<String, dynamic>();
    throw ProviderError('$providerLabel 模型列表响应格式异常');
  } on HarnessError {
    rethrow;
  } on SocketException catch (e) {
    throw ProviderError('网络错误：${e.message}', retryable: true);
  } on HttpException catch (e) {
    throw ProviderError('HTTP 错误：${e.message}', retryable: true);
  } on TimeoutException {
    throw ProviderError('连接超时', retryable: true);
  } on HandshakeException catch (e) {
    throw ProviderError('TLS 握手失败：${e.message}', retryable: true);
  } on TlsException catch (e) {
    throw ProviderError('TLS 错误：${e.message}', retryable: true);
  } on FormatException catch (e) {
    throw ProviderError('$providerLabel 模型列表解析失败：${e.message}');
  } finally {
    client.close(force: true);
  }
}

HarnessError _mapError(int status, String bodyText, String label, HttpHeaders headers) {
  var message = bodyText.trim();
  try {
    final j = jsonDecode(bodyText);
    if (j is Map) {
      final err = j['error'];
      if (err is Map) {
        message = (err['message'] ?? message).toString();
      } else if (err is String) {
        message = err;
      }
    }
  } on FormatException {
    // 保留原始文本
  }
  if (message.length > 500) message = '${message.substring(0, 500)}...';
  if (status == 401 || status == 403) {
    return AuthError('$label 鉴权失败（$status）：$message');
  }
  if (status == 429) {
    Duration? retryAfter;
    final ra = headers.value('retry-after');
    if (ra != null) {
      final secs = int.tryParse(ra.trim());
      if (secs != null) retryAfter = Duration(seconds: secs);
    }
    return RateLimitedError('$label 限流（429）：$message', retryAfter: retryAfter);
  }
  return ProviderError('$label 获取模型列表失败（$status）：$message', status: status, retryable: status >= 500);
}

/// 解析 OpenAI 风格 `{"data":[{"id":...,"owned_by":...,"created":...}]}` 响应。
List<ModelInfo> parseOpenAiModelList(Map<String, dynamic> json) {
  final raw = json['data'];
  if (raw is! List) return const [];
  final out = <ModelInfo>[];
  for (final item in raw) {
    if (item is! Map) continue;
    final id = item['id']?.toString() ?? item['name']?.toString() ?? '';
    if (id.isEmpty) continue;
    final created = item['created'];
    out.add(ModelInfo(
      id: id,
      displayName: item['display_name']?.toString(),
      ownedBy: item['owned_by']?.toString(),
      createdAt: created is num ? DateTime.fromMillisecondsSinceEpoch(created.toInt() * 1000) : null,
    ));
  }
  return out;
}
