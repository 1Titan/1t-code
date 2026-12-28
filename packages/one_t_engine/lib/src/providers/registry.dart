import 'dart:io';

import '../config/credentials.dart';
import '../config/settings.dart' show ModelOverride;
import '../core/errors.dart';
import '../core/models.dart';
import 'anthropic.dart';
import 'mock.dart';
import 'model_listing.dart';
import 'openai_chat.dart';
import 'openai_responses.dart';

/// 解析 API Key：优先 settings 指定环境变量，其次按 provider 的默认环境变量。
String resolveApiKey(String providerType, {String? apiKeyEnv}) {
  final env = const {
    'anthropic': ['ANTHROPIC_API_KEY', 'ONE_T_API_KEY'],
    'openai': ['OPENAI_API_KEY', 'ONE_T_API_KEY'],
    'openai-compatible': ['ONE_T_API_KEY', 'OPENAI_API_KEY'],
  };
  final names = <String>[
    if (apiKeyEnv != null && apiKeyEnv.isNotEmpty) apiKeyEnv,
    ...?env[providerType],
  ];
  for (final n in names) {
    final v = _env(n);
    if (v != null && v.isNotEmpty) return v;
  }
  return '';
}

String? _env(String name) {
  // 延迟读取，便于测试通过设置环境变量覆盖
  final lookup = _envLookup;
  if (lookup != null) return lookup(name);
  final v = Platform.environment[name];
  if (v != null && v.isNotEmpty) return v;
  // 环境变量没有时回退到本地凭据存储（由首次配置向导或用户手动保存）
  try {
    return CredentialStore().get(name);
  } on Object {
    return null;
  }
}

String? Function(String name)? _envLookup;

/// 测试注入环境变量读取器。
void setEnvLookup(String? Function(String name)? lookup) => _envLookup = lookup;

/// 用配置里的 `models` 覆盖底层 provider 的能力（上下文窗口、最大输出、价格）。
/// 精确匹配模型名优先，其次 `"*"` 兜底；没有覆盖项时原样返回底层能力。
class OverriddenProvider implements ModelProvider, ModelLister {
  final ModelProvider inner;
  final Map<String, ModelOverride> overrides;
  const OverriddenProvider(this.inner, this.overrides);

  @override
  Future<List<ModelInfo>> listModels() {
    final i = inner;
    if (i is ModelLister) return (i as ModelLister).listModels();
    return Future.error(ProviderError('当前 provider（${inner.name}）不支持获取模型列表'));
  }

  @override
  String get name => inner.name;

  @override
  ProviderCapabilities capabilities(String model) {
    final base = inner.capabilities(model);
    final o = overrides[model] ?? overrides['*'];
    if (o == null || o.isEmpty) return base;
    return ProviderCapabilities(
      contextWindow: o.contextWindow ?? base.contextWindow,
      maxOutputTokens: o.maxOutputTokens ?? base.maxOutputTokens,
      supportsImages: base.supportsImages,
      supportsPromptCaching: base.supportsPromptCaching,
      supportsThinking: base.supportsThinking,
      inputPricePerMTok: o.inputPrice ?? base.inputPricePerMTok,
      outputPricePerMTok: o.outputPrice ?? base.outputPricePerMTok,
      cacheReadPricePerMTok: o.cacheReadPrice ?? base.cacheReadPricePerMTok,
    );
  }

  @override
  Stream<ModelEvent> stream(ModelRequest request) => inner.stream(request);
}

ModelProvider createProvider({
  required String type,
  String? baseUrl,
  String? apiKey,
  String? apiKeyEnv,
  String providerName = 'openai-compatible',
  MockProvider? mock,
  Map<String, ModelOverride> modelOverrides = const {},
}) {
  ModelProvider built;
  switch (type) {
    case 'mock':
      built = mock ?? EchoMockProvider();
    case 'anthropic':
      final key = apiKey ?? resolveApiKey('anthropic', apiKeyEnv: apiKeyEnv);
      if (key.isEmpty) {
        throw const AuthError('未找到 ANTHROPIC_API_KEY（或 ONE_T_API_KEY）');
      }
      built = AnthropicProvider(apiKey: key, baseUrl: baseUrl ?? 'https://api.anthropic.com');
    case 'openai':
      final key = apiKey ?? resolveApiKey('openai', apiKeyEnv: apiKeyEnv);
      if (key.isEmpty) throw const AuthError('未找到 OPENAI_API_KEY（或 ONE_T_API_KEY）');
      built = OpenAiResponsesProvider(apiKey: key, baseUrl: baseUrl ?? 'https://api.openai.com/v1');
    case 'openai-compatible':
    case 'chat':
      final key = apiKey ?? resolveApiKey('openai-compatible', apiKeyEnv: apiKeyEnv);
      if (baseUrl == null || baseUrl.isEmpty) {
        throw const ConfigError('openai-compatible provider 需要配置 baseUrl');
      }
      built = OpenAiChatProvider(apiKey: key, baseUrl: baseUrl, providerName: providerName);
    default:
      throw ConfigError('未知 provider 类型：$type（支持 anthropic / openai / openai-compatible / mock）');
  }
  return modelOverrides.isEmpty ? built : OverriddenProvider(built, modelOverrides);
}
