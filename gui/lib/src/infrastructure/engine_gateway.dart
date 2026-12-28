/// 基础设施层唯一公开入口：声明引擎端口、端口 DTO 与根包的真实适配实现。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:one_t_code/one_t_code.dart'
    hide ToolItem, TranscriptModel, toolSummary;

import '../domain/domain.dart';

part 'engine_gateway_events.dart';
part 'engine_gateway_impl.dart';
part 'engine_gateway_info.dart';
part 'engine_gateway_orchestrator.dart';
part 'engine_gateway_ports.dart';

/// 应用层依赖的引擎端口；只使用 domain 类型与端口自身 DTO。
abstract interface class EngineGateway {
  /// 读取指定工作目录下合并后的设置视图。
  Future<GuiSettings> loadSettings(String cwd);

  /// 把设置补丁写入用户级 `settings.json`。
  Future<void> saveSettings(GuiSettingsPatch patch);

  /// 保存主题模式到用户级 `settings.json` 的 `theme` 字段。
  Future<void> saveTheme(AppThemeMode theme);

  /// 读取 `settings.json` 的 `gui.language`，缺省为跟随系统。
  Future<AppLanguage> loadLanguage();

  /// 把界面语言写入用户级 `settings.json` 的 `gui.language`。
  Future<void> saveLanguage(AppLanguage language);

  /// 判断是否需要展示首次运行引导。
  Future<bool> needsOnboarding(String cwd);

  /// 查询指定环境变量名对应的凭据来源。
  Future<CredentialStatus> credentialStatus(String envName);

  /// 把凭据保存到本地凭据存储。
  Future<void> saveCredential(String envName, String value);

  /// 列出指定目录的历史会话，可按标题/模型等关键字过滤。
  Future<List<SessionSummary>> listSessions({
    required String cwd,
    String? query,
  });

  /// 拉取当前提供方的可用模型列表；失败时抛出 [GatewayException]。
  Future<List<ModelOption>> listModels();

  /// 打开新会话或恢复历史会话，返回其绑定。
  Future<EngineBinding> openSession(OpenSessionRequest request);

  /// 切换根包国际化语言覆盖。
  void setLanguage(AppLanguage language);

  /// 按 key 翻译文案，并替换 `{name}` 占位符。
  String translate(String key, {Map<String, String>? vars});

  /// 释放当前会话与全部订阅。
  Future<void> dispose();
}

/// 单个会话绑定的端口：事件流、快照、提交与上下文操作。
abstract interface class EngineBinding {
  /// 当前会话 id。
  String get sessionId;

  /// 会话事件广播流。
  Stream<EngineEventView> get events;

  /// 当前会话状态快照。
  EngineSessionSnapshot get snapshot;

  /// 打开会话时已落盘的历史事件。
  List<EngineEventView> get history;

  /// 提交一条用户消息。
  Future<void> submit(String text);

  /// 取消正在进行的回合。
  void cancel();

  /// 回答权限请求。
  void answerPermission(PermissionAnswer answer);

  /// 切换权限模式。
  Future<void> setMode(PermissionModeOption mode);

  /// 切换模型。
  Future<void> setModel(String model);

  /// 切换思考强度。
  Future<void> setThinkingLevel(ThinkingOption level);

  /// 手动压缩上下文。
  Future<void> compact();

  /// 从当前会话分叉出新会话并返回其 id。
  Future<String> fork({int? upToSeq});

  /// 把会话回退到指定事件序号。
  Future<void> rewindTo(int seq);

  /// 列出当前提供方的可用模型。
  Future<List<ModelOption>> listModels();

  /// 列出自定义命令与 skill 命令。
  Future<List<CustomCommandInfo>> customCommands();

  /// 展开命令为待提交文本；未命中返回 null。
  Future<String?> expandCommand(String name, String args);

  /// 按类型生成信息弹窗报告。
  Future<InfoReport> buildInfoReport(InfoKind kind);

  /// 启动 Orchestrator 多代理模式并返回其绑定。
  Future<OrchestratorBinding?> startOrchestrator(String wish);

  /// 释放底层会话资源与订阅。
  Future<void> dispose();
}

/// Orchestrator 多代理模式绑定端口。
abstract interface class OrchestratorBinding {
  /// 子代理增删、状态或事件变化时触发的广播流。
  Stream<void> get updates;

  /// 当前多代理视图快照。
  OrchestratorView get snapshot;

  /// 更新主代理愿望并刷新附加系统提示词。
  void setWish(String wish);

  /// 退出多代理模式并清理工具、系统提示词与管理器。
  Future<void> exit();

  /// 释放多代理模式占用的资源。
  Future<void> dispose();
}

/// 基于根包 `one_t_code` 的 [EngineGateway] 真实实现；只由组合根构造。
final class OneTEngineGateway implements EngineGateway {
  /// 创建网关；[cwd] 默认当前目录，[mock] 用于离线测试注入。
  OneTEngineGateway({String? cwd, MockProvider? mock})
    : _cwd = cwd ?? Directory.current.path {
    _mock = mock;
  }

  static const _apiKeyEnvNames = [
    'ANTHROPIC_API_KEY',
    'OPENAI_API_KEY',
    'ONE_T_API_KEY',
  ];

  final String _cwd;
  MockProvider? _mock;
  _OneTEngineBinding? _binding;
  int _askSeq = 0;
  bool _disposed = false;

  @override
  Future<GuiSettings> loadSettings(String cwd) => _guardGateway(() async {
    final settings = await Settings.load(cwd);
    return _settingsView(settings, await _readLanguage());
  });

  @override
  Future<void> saveSettings(GuiSettingsPatch patch) =>
      _guardGateway(() => Settings.saveUserSettings(patch.toJson()));

  @override
  Future<void> saveTheme(AppThemeMode theme) => _guardGateway(
    () => Settings.saveUserSettings({'theme': theme.jsonValue}),
  );

  @override
  Future<AppLanguage> loadLanguage() => _guardGateway(_readLanguage);

  @override
  Future<void> saveLanguage(AppLanguage language) => _guardGateway(
    () => Settings.saveUserSettings({
      'gui': {'language': language.code},
    }),
  );

  @override
  Future<bool> needsOnboarding(String cwd) => _guardGateway(() async {
    final settings = await Settings.load(cwd);
    if (settings.loadedFrom.isNotEmpty) return false;
    final store = CredentialStore();
    final env = Platform.environment;
    for (final name in _apiKeyEnvNames) {
      if (store.has(name)) return false;
      if ((env[name] ?? '').trim().isNotEmpty) return false;
    }
    return true;
  });

  @override
  Future<CredentialStatus> credentialStatus(String envName) =>
      _guardGateway(() async {
        final envValue = Platform.environment[envName]?.trim() ?? '';
        return CredentialStatus(
          envName: envName,
          fromEnvironment: envValue.isNotEmpty,
          fromLocalStore: CredentialStore().has(envName),
        );
      });

  @override
  Future<void> saveCredential(String envName, String value) =>
      _guardGateway(() async => CredentialStore().save(envName, value.trim()));

  @override
  Future<List<SessionSummary>> listSessions({
    required String cwd,
    String? query,
  }) => _guardGateway(() async {
    final metas = await SessionStore.listSessions(cwd: cwd);
    final needle = query?.trim().toLowerCase() ?? '';
    final filtered = needle.isEmpty
        ? metas
        : metas
              .where((meta) => _sessionMatches(meta, needle))
              .toList(growable: false);
    return [for (final meta in filtered) sessionSummaryFromMeta(meta)];
  });

  @override
  Future<List<ModelOption>> listModels() => _guardGateway(() async {
    final binding = _binding;
    if (binding != null) return binding.listModels();
    final settings = await Settings.load(_cwd);
    final provider = _createProviderFor(settings);
    return _modelOptions(await listModelsForProvider(provider));
  });

  @override
  Future<EngineBinding> openSession(OpenSessionRequest request) =>
      _guardGateway(() async {
        final settings = await Settings.load(request.cwd);
        final askUser = request.askUser;
        final bundle = await bootstrap(
          cwd: request.cwd,
          settings: settings,
          mock: _mock,
          resumeSessionId: request.resumeSessionId,
          modelOverride: request.modelOverride,
          modeOverride: request.modeOverride == null
              ? null
              : permissionModeFromOption(request.modeOverride!),
          loadMcp: request.loadMcp,
          onStatus: request.onStatus,
          askUser: (question, options) =>
              _forwardAskUser(askUser, question, options),
        );
        final binding = _OneTEngineBinding(
          bundle,
          request.cwd,
          await discoverSkillCommands(request.cwd),
          translate,
        );
        await binding.initialize();
        final previous = _binding;
        _binding = binding;
        if (previous != null && !previous.isDisposed) await previous.dispose();
        return binding;
      });

  @override
  void setLanguage(AppLanguage language) {
    I18n.setOverride(switch (language) {
      AppLanguage.system => null,
      AppLanguage.zh => 'zh',
      AppLanguage.en => 'en',
    });
  }

  @override
  String translate(String key, {Map<String, String>? vars}) =>
      I18n.t(key, vars: vars);

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    final binding = _binding;
    _binding = null;
    await binding?.dispose();
  }

  Future<String?> _forwardAskUser(
    Future<String?> Function(AskUserPrompt prompt)? handler,
    String question,
    List<String>? options,
  ) async {
    if (handler == null) return null;
    final subagentPermission = _isSubagentPermissionPrompt(question, options);
    final prompt = AskUserPrompt(
      id: 'ask-${++_askSeq}',
      question: question,
      options: options == null ? null : List<String>.of(options),
      allowCustom: !subagentPermission,
      kind: subagentPermission
          ? AskUserKind.subagentPermission
          : AskUserKind.question,
    );
    try {
      return await handler(prompt);
    } on Object {
      // 控制器回调异常按用户取消处理，避免根包提问永久挂起。
      return null;
    }
  }

  Future<AppLanguage> _readLanguage() async {
    final file = File(
      '${userDataHome()}${Platform.pathSeparator}settings.json',
    );
    try {
      if (!await file.exists()) return AppLanguage.system;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return AppLanguage.system;
      final gui = decoded['gui'];
      if (gui is! Map) return AppLanguage.system;
      return AppLanguage.parse(gui['language']?.toString());
    } on FormatException {
      return AppLanguage.system;
    } on FileSystemException {
      return AppLanguage.system;
    }
  }

  ModelProvider _createProviderFor(Settings settings) {
    final config = settings.providerConfig;
    return createProvider(
      type: config.type,
      baseUrl: settings.baseUrl ?? config.baseUrl,
      apiKeyEnv: config.apiKeyEnv ?? settings.apiKeyEnv,
      providerName: settings.provider,
      mock: _mock,
    );
  }
}
