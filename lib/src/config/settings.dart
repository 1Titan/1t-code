import 'dart:convert';
import 'dart:io';

import '../context/context.dart' show userDataHome, projectDataHome;
import '../core/errors.dart';
import '../core/events.dart';
import '../core/models.dart';
import '../permissions/permissions.dart';

/// 单个模型的能力覆盖（配置项 `providers.<名称>.models.<模型名>`，`"*"` 表示该 provider 下所有模型的兜底）。
class ModelOverride {
  final int? contextWindow;
  final int? maxOutputTokens;
  final double? inputPrice;
  final double? outputPrice;
  final double? cacheReadPrice;
  const ModelOverride({
    this.contextWindow,
    this.maxOutputTokens,
    this.inputPrice,
    this.outputPrice,
    this.cacheReadPrice,
  });

  bool get isEmpty =>
      contextWindow == null && maxOutputTokens == null && inputPrice == null && outputPrice == null && cacheReadPrice == null;

  ModelOverride merge(ModelOverride? other) {
    if (other == null) return this;
    return ModelOverride(
      contextWindow: other.contextWindow ?? contextWindow,
      maxOutputTokens: other.maxOutputTokens ?? maxOutputTokens,
      inputPrice: other.inputPrice ?? inputPrice,
      outputPrice: other.outputPrice ?? outputPrice,
      cacheReadPrice: other.cacheReadPrice ?? cacheReadPrice,
    );
  }

  factory ModelOverride.fromJson(Map<String, dynamic> j) => ModelOverride(
        contextWindow: (j['contextWindow'] as num?)?.toInt(),
        maxOutputTokens: (j['maxOutputTokens'] as num?)?.toInt(),
        inputPrice: (j['inputPrice'] as num?)?.toDouble(),
        outputPrice: (j['outputPrice'] as num?)?.toDouble(),
        cacheReadPrice: (j['cacheReadPrice'] as num?)?.toDouble(),
      );
}

class ProviderConfig {
  final String type;
  final String? baseUrl;
  final String? apiKeyEnv;
  final String? defaultModel;
  final int? contextWindow;
  final int? maxOutputTokens;
  final double? inputPrice;
  final double? outputPrice;
  final Map<String, ModelOverride> models;

  const ProviderConfig({
    required this.type,
    this.baseUrl,
    this.apiKeyEnv,
    this.defaultModel,
    this.contextWindow,
    this.maxOutputTokens,
    this.inputPrice,
    this.outputPrice,
    this.models = const {},
  });

  ProviderConfig merge(ProviderConfig? other) {
    if (other == null) return this;
    final mergedModels = <String, ModelOverride>{...models};
    other.models.forEach((k, v) => mergedModels[k] = v.merge(mergedModels[k]));
    return ProviderConfig(
      type: other.type,
      baseUrl: other.baseUrl ?? baseUrl,
      apiKeyEnv: other.apiKeyEnv ?? apiKeyEnv,
      defaultModel: other.defaultModel ?? defaultModel,
      contextWindow: other.contextWindow ?? contextWindow,
      maxOutputTokens: other.maxOutputTokens ?? maxOutputTokens,
      inputPrice: other.inputPrice ?? inputPrice,
      outputPrice: other.outputPrice ?? outputPrice,
      models: mergedModels,
    );
  }

  factory ProviderConfig.fromJson(Map<String, dynamic> j) {
    final models = <String, ModelOverride>{};
    final rawModels = (j['models'] as Map?)?.cast<String, dynamic>();
    if (rawModels != null) {
      rawModels.forEach((k, v) {
        if (v is Map) models[k] = ModelOverride.fromJson(v.cast<String, dynamic>());
      });
    }
    return ProviderConfig(
      type: j['type'] as String? ?? 'openai-compatible',
      baseUrl: j['baseUrl'] as String?,
      apiKeyEnv: j['apiKeyEnv'] as String?,
      defaultModel: j['defaultModel'] as String?,
      contextWindow: (j['contextWindow'] as num?)?.toInt(),
      maxOutputTokens: (j['maxOutputTokens'] as num?)?.toInt(),
      inputPrice: (j['inputPrice'] as num?)?.toDouble(),
      outputPrice: (j['outputPrice'] as num?)?.toDouble(),
      models: models,
    );
  }
}

class HookConfig {
  final String command;
  final int timeoutMs;
  final bool blockOnError;
  const HookConfig({required this.command, this.timeoutMs = 10000, this.blockOnError = false});
  factory HookConfig.fromJson(Map<String, dynamic> j) => HookConfig(
        command: j['command'] as String? ?? '',
        timeoutMs: (j['timeoutMs'] as num?)?.toInt() ?? 10000,
        blockOnError: j['blockOnError'] as bool? ?? false,
      );
}

class McpServerConfig {
  final String type; // stdio（默认）| http
  final String command;
  final List<String> args;
  final Map<String, String> env;
  final bool enabled;
  final String? url; // http 传输端点
  final Map<String, String> headers;
  final String? authTokenEnv; // 从该环境变量读取 Bearer token
  final Map<String, dynamic>? oauth; // OAuth 配置：clientId / clientSecret / tokenUrl / authorizationUrl / scopes / redirectUri

  const McpServerConfig({
    this.type = 'stdio',
    this.command = '',
    this.args = const [],
    this.env = const {},
    this.enabled = true,
    this.url,
    this.headers = const {},
    this.authTokenEnv,
    this.oauth,
  });

  factory McpServerConfig.fromJson(Map<String, dynamic> j) => McpServerConfig(
        type: (j['type'] as String? ?? (j['url'] != null ? 'http' : 'stdio')).toLowerCase(),
        command: j['command'] as String? ?? '',
        args: (j['args'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        env: (j['env'] as Map?)?.map((k, v) => MapEntry(k.toString(), v.toString())) ?? const {},
        enabled: j['enabled'] as bool? ?? true,
        url: j['url'] as String?,
        headers: (j['headers'] as Map?)?.map((k, v) => MapEntry(k.toString(), v.toString())) ?? const {},
        authTokenEnv: j['authTokenEnv'] as String?,
        oauth: (j['oauth'] as Map?)?.cast<String, dynamic>(),
      );

  Map<String, dynamic> toJson() => {
        'type': type,
        'command': command,
        'args': args,
        'env': env,
        'enabled': enabled,
        if (url != null) 'url': url,
        if (headers.isNotEmpty) 'headers': headers,
        if (authTokenEnv != null) 'authTokenEnv': authTokenEnv,
        if (oauth != null) 'oauth': oauth,
      };
}

/// 模型价目（美元 / 百万 token）。
class PricingConfig {
  final double input;
  final double output;
  final double cacheRead;
  const PricingConfig({required this.input, required this.output, this.cacheRead = 0});
  factory PricingConfig.fromJson(Map<String, dynamic> j) => PricingConfig(
        input: (j['input'] as num?)?.toDouble() ?? 0,
        output: (j['output'] as num?)?.toDouble() ?? 0,
        cacheRead: (j['cacheRead'] as num?)?.toDouble() ?? 0,
      );
}

class Settings {
  final String provider;
  final String model;
  final String? baseUrl;
  final String? apiKeyEnv;
  final int maxTurns;
  final PermissionMode permissionMode;
  final List<String> allowedDirs;
  final bool allowPrivateFetch;
  final String? searchUrl;
  final bool sandbox;
  final bool autoCompact;
  final double compactThreshold;
  final List<PermissionRule> rules;
  final Map<String, List<HookConfig>> _hooks;
  final Map<String, McpServerConfig> mcpServers;
  final Map<String, ProviderConfig> providers;
  final String? outputStyle;
  final String theme;
  final List<String> loadedFrom;
  final Map<String, PricingConfig> pricing;
  final String? updateUrl;

  Settings({
    this.provider = 'anthropic',
    this.model = 'claude-sonnet-4-5',
    this.baseUrl,
    this.apiKeyEnv,
    this.maxTurns = 50,
    this.permissionMode = PermissionMode.defaultMode,
    this.allowedDirs = const [],
    this.allowPrivateFetch = false,
    this.searchUrl,
    this.sandbox = true,
    this.autoCompact = true,
    this.compactThreshold = 0.8,
    this.rules = const [],
    Map<String, List<HookConfig>>? hooks,
    this.mcpServers = const {},
    this.providers = const {},
    this.outputStyle,
    this.theme = 'auto',
    this.loadedFrom = const [],
    this.pricing = const {},
    this.updateUrl,
  }) : _hooks = hooks ?? const {};

  /// 计算费用：优先使用 settings 中的价目表，否则回退 provider 内置价目。
  double costOf(TokenUsage usage, String model, ProviderCapabilities caps) {
    final p = pricing[model] ?? pricing['*'];
    if (p == null) return caps.costOf(usage);
    return (usage.inputTokens * p.input +
            usage.outputTokens * p.output +
            (usage.cacheReadTokens + usage.cacheWriteTokens) * p.cacheRead) /
        1000000;
  }

  List<HookConfig> hooksFor(String event) => _hooks[event] ?? const [];

  ProviderConfig get providerConfig {
    final p = providers[provider];
    if (p != null) return p;
    if (provider == 'anthropic') return const ProviderConfig(type: 'anthropic', defaultModel: 'claude-sonnet-4-5');
    if (provider == 'openai') return const ProviderConfig(type: 'openai', defaultModel: 'gpt-5-codex');
    if (provider == 'mock') return const ProviderConfig(type: 'mock', defaultModel: 'mock-1');
    return const ProviderConfig(type: 'openai-compatible');
  }

  String get effectiveModel => model.isNotEmpty ? model : (providerConfig.defaultModel ?? '');

  Settings copyWith({
    String? provider,
    String? model,
    String? baseUrl,
    String? apiKeyEnv,
    int? maxTurns,
    PermissionMode? permissionMode,
    bool? sandbox,
  }) =>
      Settings(
        provider: provider ?? this.provider,
        model: model ?? this.model,
        baseUrl: baseUrl ?? this.baseUrl,
        apiKeyEnv: apiKeyEnv ?? this.apiKeyEnv,
        maxTurns: maxTurns ?? this.maxTurns,
        permissionMode: permissionMode ?? this.permissionMode,
        allowedDirs: allowedDirs,
        allowPrivateFetch: allowPrivateFetch,
        searchUrl: searchUrl,
        sandbox: sandbox ?? this.sandbox,
        autoCompact: autoCompact,
        compactThreshold: compactThreshold,
        rules: rules,
        hooks: _hooks,
        mcpServers: mcpServers,
        providers: providers,
        outputStyle: outputStyle,
        theme: theme,
        loadedFrom: loadedFrom,
        pricing: pricing,
        updateUrl: updateUrl,
      );

  /// 分层加载：用户（`~/.1t-code`）→ 项目（`<cwd>/.1t-code`）→ 项目本地 → 环境变量；不读取其他目录。
  static Future<Settings> load(String cwd, {String? home, String? dataHomeOverride}) async {
    final dh = dataHomeOverride ?? userDataHome(home: home);
    final pj = projectDataHome(cwd);
    final sep = Platform.pathSeparator;
    final files = <({String path, String source})>[
      (path: '$dh${sep}settings.json', source: 'user'),
      (path: '$pj${sep}settings.json', source: 'project'),
      (path: '$pj${sep}settings.local.json', source: 'local'),
    ];
    var provider = 'anthropic';
    var model = '';
    String? baseUrl;
    String? apiKeyEnv;
    var maxTurns = 50;
    var mode = PermissionMode.defaultMode;
    var allowedDirs = <String>[];
    var allowPrivateFetch = false;
    String? searchUrl;
    var sandbox = true;
    var autoCompact = true;
    var compactThreshold = 0.8;
    final rules = <PermissionRule>[];
    final hooks = <String, List<HookConfig>>{};
    final mcp = <String, McpServerConfig>{};
    final providers = <String, ProviderConfig>{};
    String? outputStyle;
    var theme = 'auto';
    final loadedFrom = <String>[];
    final pricing = <String, PricingConfig>{};
    String? updateUrl;

    for (final f in files) {
      final file = File(f.path);
      if (!await file.exists()) continue;
      Map<String, dynamic> j;
      try {
        j = (jsonDecode(await file.readAsString()) as Map).cast<String, dynamic>();
      } on FormatException catch (e) {
        throw ConfigError('${f.path} 不是合法 JSON：${e.message}');
      } on TypeError {
        throw ConfigError('${f.path} 顶层必须是 JSON 对象');
      }
      loadedFrom.add(f.path);
      final known = {
        'provider', 'model', 'baseUrl', 'apiKeyEnv', 'maxTurns', 'permissionMode',
        'allowedDirs', 'allowPrivateFetch', 'searchUrl', 'sandbox', 'autoCompact', 'compactThreshold',
        'permissions', 'hooks', 'mcpServers', 'providers', 'outputStyle', 'theme', 'pricing', 'updateUrl',
      };
      for (final k in j.keys) {
        if (!known.contains(k)) {
          stderr.writeln('[1t] 配置警告：${f.path} 含未知字段 "$k"（已忽略）');
        }
      }
      if (j['provider'] is String) provider = j['provider'] as String;
      if (j['model'] is String && (j['model'] as String).isNotEmpty) model = j['model'] as String;
      // 旧配置里的 maxTokens 已废弃（不再限制输出 token），静默忽略
      if (j['maxTurns'] is num) maxTurns = (j['maxTurns'] as num).toInt();
      if (j['permissionMode'] is String) mode = PermissionMode.parse(j['permissionMode'] as String);
      if (j['baseUrl'] is String) baseUrl = j['baseUrl'] as String;
      if (j['apiKeyEnv'] is String) apiKeyEnv = j['apiKeyEnv'] as String;
      if (j['allowPrivateFetch'] is bool) allowPrivateFetch = j['allowPrivateFetch'] as bool;
      if (j['searchUrl'] is String) searchUrl = j['searchUrl'] as String;
      if (j['sandbox'] is bool) sandbox = j['sandbox'] as bool;
      if (j['autoCompact'] is bool) autoCompact = j['autoCompact'] as bool;
      if (j['compactThreshold'] is num) compactThreshold = (j['compactThreshold'] as num).toDouble();
      if (j['outputStyle'] is String) outputStyle = j['outputStyle'] as String;
      if (j['theme'] is String) theme = j['theme'] as String;
      if (j['updateUrl'] is String) updateUrl = j['updateUrl'] as String;
      final priceMap = (j['pricing'] as Map?)?.cast<String, dynamic>();
      if (priceMap != null) {
        priceMap.forEach((model, v) {
          if (v is Map) pricing[model] = PricingConfig.fromJson(v.cast<String, dynamic>());
        });
      }
      if (j['allowedDirs'] is List) {
        allowedDirs = [...allowedDirs, ...(j['allowedDirs'] as List).map((e) => e.toString())];
      }
      final perms = (j['permissions'] as Map?)?.cast<String, dynamic>();
      if (perms != null) {
        for (final action in ['allow', 'ask', 'deny']) {
          final list = perms[action];
          if (list is List) {
            for (final raw in list) {
              rules.add(PermissionRule.parse(raw.toString(), action, source: f.source));
            }
          }
        }
      }
      final hj = (j['hooks'] as Map?)?.cast<String, dynamic>();
      if (hj != null) {
        for (final entry in hj.entries) {
          final list = entry.value;
          if (list is List) {
            hooks.putIfAbsent(entry.key, () => []).addAll(
                list.whereType<Map>().map((h) => HookConfig.fromJson(h.cast<String, dynamic>())));
          }
        }
      }
      final mj = (j['mcpServers'] as Map?)?.cast<String, dynamic>();
      if (mj != null) {
        for (final entry in mj.entries) {
          if (entry.value is Map) {
            mcp[entry.key] = McpServerConfig.fromJson((entry.value as Map).cast<String, dynamic>());
          }
        }
      }
      final pj = (j['providers'] as Map?)?.cast<String, dynamic>();
      if (pj != null) {
        for (final entry in pj.entries) {
          if (entry.value is Map) {
            final cfg = ProviderConfig.fromJson((entry.value as Map).cast<String, dynamic>());
            providers[entry.key] = providers[entry.key]?.merge(cfg) ?? cfg;
          }
        }
      }
    }

    // 环境变量覆盖
    final env = Platform.environment;
    if (env['ONE_T_PROVIDER'] case final p? when p.isNotEmpty) provider = p;
    if (env['ONE_T_MODEL'] case final m? when m.isNotEmpty) model = m;
    if (env['ONE_T_BASE_URL'] case final b? when b.isNotEmpty) baseUrl = b;
    if (env['ONE_T_MAX_TURNS'] case final t?) {
      final v = int.tryParse(t);
      if (v != null && v > 0) maxTurns = v;
    }

    final s = Settings(
      provider: provider,
      model: model,
      baseUrl: baseUrl,
      apiKeyEnv: apiKeyEnv,
      maxTurns: maxTurns,
      permissionMode: mode,
      allowedDirs: allowedDirs,
      allowPrivateFetch: allowPrivateFetch,
      searchUrl: searchUrl,
      sandbox: sandbox,
      autoCompact: autoCompact,
      compactThreshold: compactThreshold,
      rules: rules,
      hooks: hooks,
      mcpServers: mcp,
      providers: providers,
      outputStyle: outputStyle,
      theme: theme,
      loadedFrom: loadedFrom,
      pricing: pricing,
      updateUrl: updateUrl,
    );
    final effective = s.copyWith(model: s.effectiveModel);
    return effective;
  }

  /// 合并写入用户级配置 `~/.1t-code/settings.json`（对象字段递归合并，其余字段覆盖）。
  static Future<void> saveUserSettings(Map<String, dynamic> patch, {String? userHome}) async {
    final sep = Platform.pathSeparator;
    final dh = userDataHome(home: userHome);
    final file = File('$dh${sep}settings.json');
    Map<String, dynamic> root = {};
    if (await file.exists()) {
      try {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is Map) root = decoded.cast<String, dynamic>();
      } on FormatException {
        root = {};
      }
    }
    void merge(Map<String, dynamic> into, Map<String, dynamic> from) {
      from.forEach((k, v) {
        if (v is Map && into[k] is Map) {
          merge((into[k] as Map).cast<String, dynamic>(), v.cast<String, dynamic>());
        } else {
          into[k] = v;
        }
      });
    }
    merge(root, patch);
    await file.parent.create(recursive: true);
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(root));
  }

  /// 把「始终允许」规则持久化到项目 `.1t-code/settings.local.json`。
  static Future<void> persistRuleToProject(String cwd, String tool, String? targetPattern) async {
    final path = '$cwd${Platform.pathSeparator}.1t-code${Platform.pathSeparator}settings.local.json';
    final file = File(path);
    Map<String, dynamic> root = {};
    if (await file.exists()) {
      try {
        root = (jsonDecode(await file.readAsString()) as Map).cast<String, dynamic>();
      } on FormatException {
        throw ConfigError('$path 不是合法 JSON，未写入权限规则');
      }
    }
    final perms = (root['permissions'] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{};
    final allow = (perms['allow'] as List?)?.map((e) => e.toString()).toList() ?? <String>[];
    final rule = targetPattern == null ? tool : '$tool($targetPattern)';
    if (!allow.contains(rule)) allow.add(rule);
    perms['allow'] = allow;
    root['permissions'] = perms;
    await file.parent.create(recursive: true);
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(root));
  }
}
