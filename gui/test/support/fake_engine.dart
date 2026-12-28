import 'dart:async';

import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/infrastructure/engine_gateway.dart';

import 'event_fixtures.dart';
import 'fake_orchestrator.dart';

/// 可脚本化的会话绑定替身：手动注入事件、记录调用并可配置失败。
final class FakeEngineBinding implements EngineBinding {
  /// 创建替身；可指定 [sessionId]、初始 [snapshot]、[history] 与共享 [timeline]。
  FakeEngineBinding({
    this.sessionId = 'session-1',
    EngineSessionSnapshot? snapshot,
    List<EngineEventView>? history,
    List<String>? timeline,
    this.orchestratorBinding,
  }) : timeline = timeline ?? <String>[],
       history = history ?? const [] {
    this.snapshot = snapshot ?? const EngineSessionSnapshot();
  }

  @override
  String sessionId;

  /// 当前快照；测试可直接改写。
  @override
  late EngineSessionSnapshot snapshot;

  @override
  List<EngineEventView> history;

  /// 共享事件时间线，释放时追加记录。
  final List<String> timeline;

  /// `startOrchestrator` 返回的绑定；释放时会一并释放。
  FakeOrchestratorBinding? orchestratorBinding;

  final StreamController<EngineEventView> _events =
      StreamController<EngineEventView>.broadcast(sync: true);
  final Map<String, Object> _failures = {};

  /// 按顺序记录的方法调用（`submit:<text>`、`setMode:<label>` 等）。
  final List<String> calls = [];

  /// 已提交的消息文本。
  final List<String> submitted = [];

  /// `submit` 调用次数（含失败调用）。
  int submitCount = 0;

  /// 已提交的权限回答。
  final List<PermissionAnswer> permissionAnswers = [];

  /// 已设置的权限模式。
  final List<PermissionModeOption> modes = [];

  /// 已设置的模型名。
  final List<String> modelSelections = [];

  /// 已设置的思考强度。
  final List<ThinkingOption> thinkingSelections = [];

  /// `expandCommand` 收到的参数。
  final List<({String name, String args})> expandedCommands = [];

  /// 通过 `startOrchestrator` 启动过的愿望列表。
  final List<String> orchestratorWishes = [];

  /// 请求过的信息报告类型。
  final List<InfoKind> infoRequests = [];

  /// `customCommands` 返回的列表；测试可追加。
  final List<CustomCommandInfo> customCommandsResult = [];

  /// 命令名 → 展开文本；值为 null 表示命中但展开为空。
  final Map<String, String?> expansions = {};

  /// `listModels` 返回的模型列表。
  final List<ModelOption> modelsResult = [];

  /// `buildInfoReport` 的自定义生成器；为 null 时返回最小报告。
  InfoReport Function(InfoKind kind)? infoReportBuilder;

  /// `fork` 返回的新会话 id。
  String forkResult = 'forked-session';

  /// `compact` 等待的门闸，用于观察 `isCompacting` 状态。
  Completer<void>? compactGate;

  /// `cancel` 调用次数。
  int cancelCount = 0;

  /// `compact` 调用次数。
  int compactCount = 0;

  /// `fork` 调用次数。
  int forkCount = 0;

  /// `startOrchestrator` 调用次数。
  int startOrchestratorCount = 0;

  /// 最近一次 `rewindTo` 的序号。
  int? lastRewindSeq;

  /// `dispose` 调用次数。
  int disposeCount = 0;

  /// 是否已释放。
  bool disposed = false;

  /// 释放时是否仍有事件订阅者，用于断言先 detach 再 dispose。
  bool? disposedWithListeners;

  @override
  Stream<EngineEventView> get events => _events.stream;

  /// 是否仍有事件订阅者。
  bool get hasEventListeners => _events.hasListener;

  /// 注入一条事件。
  void emit(EngineEventView event) {
    if (!_events.isClosed) _events.add(event);
  }

  /// 依次注入多条事件。
  void emitAll(Iterable<EngineEventView> events) {
    for (final event in events) {
      emit(event);
    }
  }

  /// 让名为 [method] 的方法抛出 [error]。
  void fail(String method, Object error) {
    _failures[method] = error;
  }

  /// 清除指定方法的失败配置。
  void clearFailure(String method) {
    _failures.remove(method);
  }

  @override
  Future<void> submit(String text) async {
    submitCount++;
    calls.add('submit:$text');
    _maybeFail('submit');
    submitted.add(text);
  }

  @override
  void cancel() {
    cancelCount++;
    calls.add('cancel');
    _maybeFail('cancel');
  }

  @override
  void answerPermission(PermissionAnswer answer) {
    calls.add('answerPermission:${answer.id}:${answer.allow}:${answer.always}');
    _maybeFail('answerPermission');
    permissionAnswers.add(answer);
  }

  @override
  Future<void> setMode(PermissionModeOption mode) async {
    calls.add('setMode:${mode.label}');
    _maybeFail('setMode');
    modes.add(mode);
  }

  @override
  Future<void> setModel(String model) async {
    calls.add('setModel:$model');
    _maybeFail('setModel');
    modelSelections.add(model);
  }

  @override
  Future<void> setThinkingLevel(ThinkingOption level) async {
    calls.add('setThinkingLevel:${level.name}');
    _maybeFail('setThinkingLevel');
    thinkingSelections.add(level);
  }

  @override
  Future<void> compact() async {
    compactCount++;
    calls.add('compact');
    final gate = compactGate;
    if (gate != null) await gate.future;
    _maybeFail('compact');
  }

  @override
  Future<String> fork({int? upToSeq}) async {
    forkCount++;
    calls.add('fork');
    _maybeFail('fork');
    return forkResult;
  }

  @override
  Future<void> rewindTo(int seq) async {
    lastRewindSeq = seq;
    calls.add('rewindTo:$seq');
    _maybeFail('rewindTo');
  }

  @override
  Future<List<ModelOption>> listModels() async {
    calls.add('listModels');
    _maybeFail('listModels');
    return List<ModelOption>.of(modelsResult);
  }

  @override
  Future<List<CustomCommandInfo>> customCommands() async {
    calls.add('customCommands');
    _maybeFail('customCommands');
    return List<CustomCommandInfo>.of(customCommandsResult);
  }

  @override
  Future<String?> expandCommand(String name, String args) async {
    calls.add('expandCommand:$name:$args');
    _maybeFail('expandCommand');
    expandedCommands.add((name: name, args: args));
    return expansions[name];
  }

  @override
  Future<InfoReport> buildInfoReport(InfoKind kind) async {
    calls.add('buildInfoReport:${kind.name}');
    _maybeFail('buildInfoReport');
    infoRequests.add(kind);
    final builder = infoReportBuilder;
    if (builder != null) return builder(kind);
    return InfoReport(
      kind: kind,
      titleKey: 'gui.dialog.info.title.${kind.name}',
      sections: [
        InfoSection(lines: [kind.name]),
      ],
    );
  }

  @override
  Future<OrchestratorBinding?> startOrchestrator(String wish) async {
    startOrchestratorCount++;
    calls.add('startOrchestrator:$wish');
    _maybeFail('startOrchestrator');
    orchestratorWishes.add(wish);
    return orchestratorBinding;
  }

  @override
  Future<void> dispose() async {
    if (disposed) return;
    disposed = true;
    disposeCount++;
    disposedWithListeners = _events.hasListener;
    calls.add('dispose');
    timeline.add('binding.dispose');
    if (orchestratorBinding != null) {
      await orchestratorBinding!.dispose();
    }
    if (!_events.isClosed) await _events.close();
  }

  void _maybeFail(String method) {
    final error = _failures[method];
    if (error != null) throw error;
  }
}

/// 可脚本化的网关替身：记录调用顺序、保存的设置并可配置失败。
final class FakeEngineGateway implements EngineGateway {
  /// 创建替身；可指定初始 [settings] 与共享 [timeline]。
  FakeEngineGateway({GuiSettings? settings, List<String>? timeline})
    : timeline = timeline ?? <String>[] {
    this.settings = settings ?? EventFixtures.defaultSettings();
  }

  /// 共享事件时间线，释放时追加 `gateway.dispose`。
  final List<String> timeline;

  /// 按顺序记录的方法调用（`saveTheme:dark`、`openSession:s2` 等）。
  final List<String> calls = [];

  /// 当前设置视图；`save*` 方法会同步更新它。
  late GuiSettings settings;

  /// 最近一次 `setLanguage` 应用的翻译覆盖。
  AppLanguage appliedLanguage = AppLanguage.system;

  /// `needsOnboarding` 的返回值。
  bool onboardingNeeded = false;

  /// `listSessions` 的数据源；按查询词做大小写不敏感过滤。
  List<SessionSummary> sessions = [];

  /// `listModels` 的返回值。
  List<ModelOption> models = const [];

  /// 打开会话的请求记录。
  final List<OpenSessionRequest> openRequests = [];

  /// 创建过的会话绑定。
  final List<FakeEngineBinding> bindings = [];

  /// 自定义会话绑定工厂；返回 `FakeEngineBinding`。
  FakeEngineBinding Function(OpenSessionRequest request)? bindingFactory;

  /// 赋给新建绑定的 Orchestrator 替身。
  FakeOrchestratorBinding? orchestratorBinding;

  /// 翻译表；未命中的 key 原样返回。
  final Map<String, String> translations = {};

  /// `dispose` 调用次数。
  int disposeCount = 0;

  /// 是否已释放。
  bool disposed = false;

  final Map<String, Object> _failures = {};
  int _sessionSeq = 0;

  /// 最近一次创建的会话绑定。
  FakeEngineBinding? get lastBinding => bindings.isEmpty ? null : bindings.last;

  /// 让名为 [method] 的方法抛出 [error]。
  void fail(String method, Object error) {
    _failures[method] = error;
  }

  /// 清除指定方法的失败配置。
  void clearFailure(String method) {
    _failures.remove(method);
  }

  @override
  Future<GuiSettings> loadSettings(String cwd) async {
    calls.add('loadSettings');
    _maybeFail('loadSettings');
    return settings;
  }

  @override
  Future<void> saveSettings(GuiSettingsPatch patch) async {
    calls.add('saveSettings');
    _maybeFail('saveSettings');
    settings = _applyPatch(settings, patch);
  }

  @override
  Future<void> saveTheme(AppThemeMode theme) async {
    calls.add('saveTheme:${theme.jsonValue}');
    _maybeFail('saveTheme');
    settings = _copySettings(settings, theme: theme);
  }

  @override
  Future<AppLanguage> loadLanguage() async {
    calls.add('loadLanguage');
    _maybeFail('loadLanguage');
    return settings.language;
  }

  @override
  Future<void> saveLanguage(AppLanguage language) async {
    calls.add('saveLanguage:${language.code}');
    _maybeFail('saveLanguage');
    settings = _copySettings(settings, language: language);
  }

  @override
  Future<bool> needsOnboarding(String cwd) async {
    calls.add('needsOnboarding');
    _maybeFail('needsOnboarding');
    return onboardingNeeded;
  }

  @override
  Future<CredentialStatus> credentialStatus(String envName) async {
    calls.add('credentialStatus:$envName');
    _maybeFail('credentialStatus');
    return CredentialStatus(
      envName: envName,
      fromEnvironment: false,
      fromLocalStore: false,
    );
  }

  @override
  Future<void> saveCredential(String envName, String value) async {
    calls.add('saveCredential:$envName');
    _maybeFail('saveCredential');
  }

  @override
  Future<List<SessionSummary>> listSessions({
    required String cwd,
    String? query,
  }) async {
    calls.add('listSessions:${query ?? ''}');
    _maybeFail('listSessions');
    final needle = query?.trim().toLowerCase() ?? '';
    if (needle.isEmpty) return List<SessionSummary>.of(sessions);
    return sessions
        .where(
          (item) =>
              item.title.toLowerCase().contains(needle) ||
              item.sessionId.toLowerCase().contains(needle) ||
              item.model.toLowerCase().contains(needle),
        )
        .toList(growable: false);
  }

  @override
  Future<List<ModelOption>> listModels() async {
    calls.add('listModels');
    _maybeFail('listModels');
    return List<ModelOption>.of(models);
  }

  @override
  Future<EngineBinding> openSession(OpenSessionRequest request) async {
    calls.add('openSession:${request.resumeSessionId ?? 'new'}');
    _maybeFail('openSession');
    openRequests.add(request);
    final seq = ++_sessionSeq;
    final binding =
        bindingFactory?.call(request) ??
        FakeEngineBinding(
          sessionId: request.resumeSessionId ?? 'session-$seq',
          timeline: timeline,
          orchestratorBinding: orchestratorBinding,
        );
    bindings.add(binding);
    return binding;
  }

  @override
  void setLanguage(AppLanguage language) {
    calls.add('setLanguage:${language.code}');
    appliedLanguage = language;
  }

  @override
  String translate(String key, {Map<String, String>? vars}) {
    var text = translations[key] ?? key;
    if (vars != null) {
      for (final entry in vars.entries) {
        text = text.replaceAll('{${entry.key}}', entry.value);
      }
    }
    return text;
  }

  @override
  Future<void> dispose() async {
    if (disposed) return;
    disposed = true;
    disposeCount++;
    calls.add('dispose');
    timeline.add('gateway.dispose');
  }

  void _maybeFail(String method) {
    final error = _failures[method];
    if (error != null) throw error;
  }

  GuiSettings _copySettings(
    GuiSettings base, {
    AppThemeMode? theme,
    AppLanguage? language,
  }) => _applyPatch(base, GuiSettingsPatch(theme: theme, language: language));

  GuiSettings _applyPatch(GuiSettings s, GuiSettingsPatch patch) => GuiSettings(
    theme: patch.theme ?? s.theme,
    language: patch.language ?? s.language,
    provider: patch.provider ?? s.provider,
    model: patch.model ?? s.model,
    baseUrl: patch.baseUrl ?? s.baseUrl,
    apiKeyEnv: patch.apiKeyEnv ?? s.apiKeyEnv,
    permissionMode: patch.permissionMode ?? s.permissionMode,
    maxTurns: patch.maxTurns ?? s.maxTurns,
    autoCompact: patch.autoCompact ?? s.autoCompact,
    compactThreshold: patch.compactThreshold ?? s.compactThreshold,
    sandbox: patch.sandbox ?? s.sandbox,
    allowPrivateFetch: patch.allowPrivateFetch ?? s.allowPrivateFetch,
    allowedDirs: patch.allowedDirs ?? s.allowedDirs,
    updateUrl: patch.updateUrl ?? s.updateUrl,
    outputStyle: patch.outputStyle ?? s.outputStyle,
    searchUrl: patch.searchUrl ?? s.searchUrl,
    loadedFrom: s.loadedFrom,
  );
}
