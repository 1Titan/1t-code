import 'engine_contract.dart';

/// 主题模式，映射根包 `Settings.theme` 的 `'auto' | 'light' | 'dark'`。
enum AppThemeMode {
  system('auto'),
  light('light'),
  dark('dark');

  /// 创建主题模式。
  const AppThemeMode(this.jsonValue);

  /// 写入 `settings.json` 的取值。
  final String jsonValue;

  /// 解析持久化值；无法识别时回退到跟随系统。
  static AppThemeMode parse(String? raw) {
    for (final mode in values) {
      if (mode.jsonValue == raw) return mode;
    }
    return AppThemeMode.system;
  }
}

/// 界面语言，映射 `settings.json` 的 `gui.language`（`'auto' | 'zh' | 'en'`）。
enum AppLanguage {
  system('auto'),
  zh('zh'),
  en('en');

  /// 创建界面语言选项。
  const AppLanguage(this.code);

  /// 写入 `gui.language` 的取值。
  final String code;

  /// 解析持久化值；无法识别时回退到跟随系统。
  static AppLanguage parse(String? raw) {
    for (final language in values) {
      if (language.code == raw) return language;
    }
    return AppLanguage.system;
  }
}

/// 根包 `Settings` 的只读视图（语言为 GUI 偏好，其余与根字段一一对应）。
final class GuiSettings {
  /// 创建设置视图。
  const GuiSettings({
    required this.theme,
    required this.language,
    required this.provider,
    required this.model,
    required this.baseUrl,
    required this.apiKeyEnv,
    required this.permissionMode,
    required this.maxTurns,
    required this.autoCompact,
    required this.compactThreshold,
    required this.sandbox,
    required this.allowPrivateFetch,
    required this.allowedDirs,
    required this.updateUrl,
    required this.outputStyle,
    required this.searchUrl,
    required this.loadedFrom,
  });

  /// 主题模式。
  final AppThemeMode theme;

  /// 界面语言。
  final AppLanguage language;

  /// 模型提供方标识。
  final String provider;

  /// 生效模型名。
  final String model;

  /// 自定义端点地址；未配置时为 null。
  final String? baseUrl;

  /// API Key 环境变量名；未配置时为 null。
  final String? apiKeyEnv;

  /// 权限模式。
  final PermissionModeOption permissionMode;

  /// 单轮最大轮数。
  final int maxTurns;

  /// 是否自动压缩上下文。
  final bool autoCompact;

  /// 自动压缩阈值（0.1–0.95）。
  final double compactThreshold;

  /// 是否启用沙箱。
  final bool sandbox;

  /// 是否允许访问私有网络。
  final bool allowPrivateFetch;

  /// 额外允许的目录列表。
  final List<String> allowedDirs;

  /// 更新检查地址；未配置时为 null。
  final String? updateUrl;

  /// 输出风格。
  final String? outputStyle;

  /// 搜索服务地址；未配置时为 null。
  final String? searchUrl;

  /// 配置来源文件路径（只读展示）。
  final List<String> loadedFrom;
}

/// 可写设置字段的可空补丁；字段为 null 表示不修改，`toJson()` 可直接传给 `Settings.saveUserSettings`。
final class GuiSettingsPatch {
  /// 创建设置补丁。
  const GuiSettingsPatch({
    this.theme,
    this.language,
    this.provider,
    this.model,
    this.baseUrl,
    this.apiKeyEnv,
    this.permissionMode,
    this.maxTurns,
    this.autoCompact,
    this.compactThreshold,
    this.sandbox,
    this.allowPrivateFetch,
    this.allowedDirs,
    this.updateUrl,
    this.outputStyle,
    this.searchUrl,
  });

  /// 主题模式。
  final AppThemeMode? theme;

  /// 界面语言（写入 `gui.language`）。
  final AppLanguage? language;

  /// 模型提供方标识。
  final String? provider;

  /// 模型名。
  final String? model;

  /// 自定义端点地址。
  final String? baseUrl;

  /// API Key 环境变量名。
  final String? apiKeyEnv;

  /// 权限模式。
  final PermissionModeOption? permissionMode;

  /// 单轮最大轮数。
  final int? maxTurns;

  /// 是否自动压缩上下文。
  final bool? autoCompact;

  /// 自动压缩阈值。
  final double? compactThreshold;

  /// 是否启用沙箱。
  final bool? sandbox;

  /// 是否允许访问私有网络。
  final bool? allowPrivateFetch;

  /// 额外允许的目录列表。
  final List<String>? allowedDirs;

  /// 更新检查地址。
  final String? updateUrl;

  /// 输出风格。
  final String? outputStyle;

  /// 搜索服务地址。
  final String? searchUrl;

  /// 转为 `Settings.saveUserSettings` 兼容的 JSON；仅包含已修改字段。
  Map<String, dynamic> toJson() {
    final scalars = <String, Object?>{
      'provider': provider,
      'model': model,
      'baseUrl': baseUrl,
      'apiKeyEnv': apiKeyEnv,
      'maxTurns': maxTurns,
      'autoCompact': autoCompact,
      'compactThreshold': compactThreshold,
      'sandbox': sandbox,
      'allowPrivateFetch': allowPrivateFetch,
      'allowedDirs': allowedDirs,
      'updateUrl': updateUrl,
      'outputStyle': outputStyle,
      'searchUrl': searchUrl,
      'theme': theme?.jsonValue,
      'permissionMode': permissionMode?.label,
    };
    final json = <String, dynamic>{};
    for (final entry in scalars.entries) {
      if (entry.value != null) json[entry.key] = entry.value;
    }
    if (language != null) json['gui'] = {'language': language!.code};
    return json;
  }
}

/// 设置页表单的原始输入值（字符串/开关），`toPatch()` 产出可保存补丁。
final class GuiSettingsDraft {
  /// 创建表单草稿；默认值与根包 `Settings` 默认值一致。
  const GuiSettingsDraft({
    this.theme = AppThemeMode.system,
    this.language = AppLanguage.system,
    this.provider = 'anthropic',
    this.model = 'claude-sonnet-4-5',
    this.baseUrl = '',
    this.apiKeyEnv = '',
    this.permissionMode = 'default',
    this.maxTurns = '50',
    this.autoCompact = true,
    this.compactThreshold = '0.8',
    this.sandbox = true,
    this.allowPrivateFetch = false,
    this.allowedDirs = '',
    this.updateUrl = '',
    this.outputStyle = '',
    this.searchUrl = '',
  });

  /// 从只读设置视图构造草稿。
  factory GuiSettingsDraft.fromSettings(GuiSettings settings) =>
      GuiSettingsDraft(
        theme: settings.theme,
        language: settings.language,
        provider: settings.provider,
        model: settings.model,
        baseUrl: settings.baseUrl ?? '',
        apiKeyEnv: settings.apiKeyEnv ?? '',
        permissionMode: settings.permissionMode.label,
        maxTurns: '${settings.maxTurns}',
        autoCompact: settings.autoCompact,
        compactThreshold: '${settings.compactThreshold}',
        sandbox: settings.sandbox,
        allowPrivateFetch: settings.allowPrivateFetch,
        allowedDirs: settings.allowedDirs.join('\n'),
        updateUrl: settings.updateUrl ?? '',
        outputStyle: settings.outputStyle ?? '',
        searchUrl: settings.searchUrl ?? '',
      );

  /// 主题选择。
  final AppThemeMode theme;

  /// 语言选择。
  final AppLanguage language;

  /// 提供方输入。
  final String provider;

  /// 模型名输入。
  final String model;

  /// Base URL 输入。
  final String baseUrl;

  /// API Key 环境变量名输入。
  final String apiKeyEnv;

  /// 权限模式标签输入。
  final String permissionMode;

  /// 最大轮数输入。
  final String maxTurns;

  /// 自动压缩开关。
  final bool autoCompact;

  /// 压缩阈值输入（小数）。
  final String compactThreshold;

  /// 沙箱开关。
  final bool sandbox;

  /// 私有网络请求开关。
  final bool allowPrivateFetch;

  /// 附加目录输入（每行一个）。
  final String allowedDirs;

  /// 更新地址输入。
  final String updateUrl;

  /// 输出风格输入。
  final String outputStyle;

  /// 搜索地址输入。
  final String searchUrl;

  /// 将表单原始值转为可保存补丁（解析失败时回退默认值，校验由 `validateGuiSettings` 负责）。
  GuiSettingsPatch toPatch() => GuiSettingsPatch(
    theme: theme,
    language: language,
    provider: provider.trim(),
    model: model.trim(),
    baseUrl: _optional(baseUrl),
    apiKeyEnv: _optional(apiKeyEnv),
    permissionMode: PermissionModeOption.parse(permissionMode.trim()),
    maxTurns: int.tryParse(maxTurns.trim()) ?? 50,
    autoCompact: autoCompact,
    compactThreshold: double.tryParse(compactThreshold.trim()) ?? 0.8,
    sandbox: sandbox,
    allowPrivateFetch: allowPrivateFetch,
    allowedDirs: _parseDirs(allowedDirs),
    updateUrl: _optional(updateUrl),
    outputStyle: _optional(outputStyle),
    searchUrl: _optional(searchUrl),
  );
}

/// 校验设置草稿，返回字段名 → 错误 i18n key 的映射；空映射表示通过。
Map<String, String> validateGuiSettings(GuiSettingsDraft draft) {
  final errors = <String, String>{};
  _checkRequired(errors, 'provider', draft.provider);
  _checkRequired(errors, 'model', draft.model);
  _checkUrl(errors, 'baseUrl', draft.baseUrl);
  _checkUrl(errors, 'updateUrl', draft.updateUrl);
  _checkUrl(errors, 'searchUrl', draft.searchUrl);
  _checkIntRange(errors, 'maxTurns', draft.maxTurns, (min: 1, max: 1000));
  if (draft.autoCompact) _checkThreshold(errors, draft.compactThreshold);
  return errors;
}

String? _optional(String raw) {
  final trimmed = raw.trim();
  return trimmed.isEmpty ? null : trimmed;
}

List<String> _parseDirs(String raw) => raw
    .split(RegExp(r'\r?\n'))
    .map((line) => line.trim())
    .where((line) => line.isNotEmpty)
    .toList(growable: false);

void _checkRequired(Map<String, String> errors, String field, String value) {
  if (value.trim().isEmpty) errors[field] = 'gui.settings.fieldRequired';
}

void _checkUrl(Map<String, String> errors, String field, String value) {
  final raw = value.trim();
  if (raw.isEmpty) return;
  if (!_isHttpUrl(raw)) errors[field] = 'gui.settings.fieldUrl';
}

void _checkIntRange(
  Map<String, String> errors,
  String field,
  String value,
  ({int min, int max}) range,
) {
  final parsed = int.tryParse(value.trim());
  if (parsed == null || parsed < range.min || parsed > range.max) {
    errors[field] = 'gui.settings.fieldIntRange';
  }
}

void _checkThreshold(Map<String, String> errors, String value) {
  final parsed = double.tryParse(value.trim());
  if (parsed == null || parsed.isNaN || parsed < 0.1 || parsed > 0.95) {
    errors['compactThreshold'] = 'gui.settings.fieldThresholdRange';
  }
}

bool _isHttpUrl(String raw) {
  final uri = Uri.tryParse(raw);
  if (uri == null || !uri.hasAuthority || uri.host.isEmpty) return false;
  return uri.scheme == 'http' || uri.scheme == 'https';
}
