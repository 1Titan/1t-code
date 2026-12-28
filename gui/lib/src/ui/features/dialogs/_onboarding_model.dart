part of 'onboarding_screen.dart';

/// 首次引导中的提供方类型。
enum OnboardingProvider { anthropic, openai, compatible, mock }

String _defaultModelFor(OnboardingProvider provider) => switch (provider) {
  OnboardingProvider.anthropic => 'claude-sonnet-4-5',
  OnboardingProvider.openai => 'gpt-5-codex',
  OnboardingProvider.compatible => '',
  OnboardingProvider.mock => 'mock-1',
};

String _apiKeyEnvFor(OnboardingProvider provider) => switch (provider) {
  OnboardingProvider.anthropic => 'ANTHROPIC_API_KEY',
  OnboardingProvider.openai => 'OPENAI_API_KEY',
  OnboardingProvider.compatible => 'ONE_T_API_KEY',
  OnboardingProvider.mock => '',
};

String _providerKeyFor(OnboardingProvider provider) => switch (provider) {
  OnboardingProvider.anthropic => 'anthropic',
  OnboardingProvider.openai => 'openai',
  OnboardingProvider.compatible => 'openai-compatible',
  OnboardingProvider.mock => 'mock',
};

bool _isValidBaseUrl(String raw) {
  final uri = Uri.tryParse(raw);
  if (uri == null || !uri.hasAuthority || uri.host.isEmpty) return false;
  return uri.scheme == 'http' || uri.scheme == 'https';
}

/// 首次引导提交的配置草稿。
final class OnboardingDraft {
  /// 创建配置草稿。
  const OnboardingDraft({
    required this.provider,
    required this.model,
    this.baseUrl,
    this.apiKey = '',
  });

  /// 选择的提供方。
  final OnboardingProvider provider;

  /// 模型名（已去空白）。
  final String model;

  /// 自定义端点地址；仅兼容提供方非空。
  final String? baseUrl;

  /// 输入的 API Key（已去空白，可为空字符串）。
  final String apiKey;

  /// 对应的 API Key 环境变量名；Mock 为空字符串。
  String get apiKeyEnv => _apiKeyEnvFor(provider);

  /// 是否输入了 API Key。
  bool get hasApiKey => apiKey.isNotEmpty;

  /// 转为 `Settings.saveUserSettings` 兼容的 JSON。
  Map<String, dynamic> toSettingsJson() {
    if (provider == OnboardingProvider.mock) {
      return {'provider': 'mock', 'model': model};
    }
    final key = _providerKeyFor(provider);
    return {
      'provider': key,
      'model': model,
      'apiKeyEnv': apiKeyEnv,
      'providers': {
        key: {
          'type': key,
          if (baseUrl != null && baseUrl!.isNotEmpty) 'baseUrl': baseUrl,
          'apiKeyEnv': apiKeyEnv,
          'defaultModel': model,
        },
      },
    };
  }
}
