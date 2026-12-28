import 'dart:async';

import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../domain/domain.dart';
import '../infrastructure/engine_gateway.dart';
import 'chat_contracts.dart';
import 'chat_controller.dart';
import 'orchestrator_controller.dart';
import 'session_controller.dart';

part 'app_controller_session_ops.dart';

/// 顶层导航目标。
enum AppNav { chat, onboarding, settings }

/// 从对话条目派生会话标题：取首条用户消息，压缩空白并截断 40 个字符。
String? sessionTitleFromItems(Iterable<TranscriptItem> items) {
  for (final item in items) {
    if (item is! UserItem) continue;
    final compact = item.text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (compact.isEmpty) continue;
    final runes = compact.runes;
    if (runes.length <= 40) return compact;
    return String.fromCharCodes(runes.take(40));
  }
  return null;
}

/// 右侧检查器的页签。
enum InspectorTab { agents, todos, stats }

/// 应用控制器：组合根下游，管理主题/语言、导航、外壳状态与会话生命周期。
class AppController extends ChangeNotifier implements ChatHost, SessionHost {
  /// 创建应用控制器；[cwd] 为工作目录，[orchestratorTuning] 供测试注入计时参数。
  AppController({
    required EngineGateway gateway,
    required String cwd,
    OrchestratorTuning orchestratorTuning = const OrchestratorTuning(),
  }) : _gateway = gateway,
       _cwd = cwd {
    orchestrator = OrchestratorController(
      starter: _startOrchestratorBinding,
      tuning: orchestratorTuning,
    );
    chat = ChatController(host: this, orchestrator: orchestrator);
    sessions = SessionController(gateway: gateway, cwd: cwd, host: this);
    chat.addListener(_onChatChangedForTitle);
  }

  final EngineGateway _gateway;
  final String _cwd;

  /// 聊天控制器。
  late final ChatController chat;

  /// 会话列表控制器。
  late final SessionController sessions;

  /// Orchestrator 多代理控制器。
  late final OrchestratorController orchestrator;

  AppThemeMode _themeMode = AppThemeMode.system;
  AppLanguage _language = AppLanguage.system;
  AppNav _nav = AppNav.chat;
  bool _isBooting = false;
  String? _bootError;
  bool _needsOnboarding = false;
  bool _sidebarCollapsed = false;
  bool _inspectorCollapsed = false;
  InspectorTab _inspectorTab = InspectorTab.agents;
  GuiSettings? _settings;
  String? _settingsError;
  EngineBinding? _binding;
  bool _isDisposed = false;
  Future<void> _serial = Future<void>.value();
  String? _titleSessionId;
  String? _lastDerivedTitle;
  bool _wasChatRunning = false;

  /// 首条用户消息到达或回合结束时同步会话标题并刷新列表。
  void _onChatChangedForTitle() {
    if (_isDisposed) return;
    final running = chat.isRunning;
    final stopped = _wasChatRunning && !running;
    _wasChatRunning = running;
    final currentSession = sessions.activeSessionId ?? chat.sessionId;
    if (currentSession != _titleSessionId) {
      _titleSessionId = currentSession;
      _lastDerivedTitle = null;
    }
    final title = sessionTitleFromItems(chat.items);
    if (title == null) {
      _lastDerivedTitle = null;
      return;
    }
    final changed = title != _lastDerivedTitle;
    _lastDerivedTitle = title;
    if (!changed && !stopped) return;
    final targetId = currentSession ?? chat.sessionId;
    if (targetId != null) sessions.updateTitle(targetId, title);
    unawaited(
      sessions.refresh().then((_) {
        if (_isDisposed) return;
        final latest = sessionTitleFromItems(chat.items);
        final id = targetId ?? sessions.activeSessionId;
        if (latest == null || id == null) return;
        final exists = sessions.items.any((item) => item.sessionId == id);
        if (!exists) return;
        final hasTitle = sessions.items
            .firstWhere((item) => item.sessionId == id)
            .title
            .trim()
            .isNotEmpty;
        if (!hasTitle) sessions.updateTitle(id, latest);
      }),
    );
  }

  /// 工作目录。
  String get cwd => _cwd;

  /// 当前主题模式。
  AppThemeMode get themeMode => _themeMode;

  /// 当前界面语言。
  AppLanguage get language => _language;

  /// 当前顶层导航目标。
  AppNav get nav => _nav;

  /// 是否正在启动。
  bool get isBooting => _isBooting;

  /// 启动失败的界面可读消息。
  String? get bootError => _bootError;

  /// 是否需要展示首次运行引导。
  bool get needsOnboarding => _needsOnboarding;

  /// 左侧栏是否折叠。
  bool get sidebarCollapsed => _sidebarCollapsed;

  /// 右侧检查器是否折叠。
  bool get inspectorCollapsed => _inspectorCollapsed;

  /// 右侧检查器当前页签。
  InspectorTab get inspectorTab => _inspectorTab;

  /// 最近加载的设置视图。
  GuiSettings? get settings => _settings;

  /// 设置类操作失败的界面可读消息。
  String? get settingsError => _settingsError;

  /// 当前会话绑定。
  EngineBinding? get binding => _binding;

  /// 控制器是否已释放。
  bool get isDisposed => _isDisposed;

  /// 启动应用：加载设置、判定引导并打开会话；可重入串行队列。
  Future<void> initialize() {
    if (_isDisposed) return Future<void>.value();
    return _enqueue(_bootstrap);
  }

  /// 重试启动流程。
  Future<void> retryBootstrap() => initialize();

  /// 切换主题并持久化；失败写入 [settingsError] 且保持原状态。
  Future<void> setThemeMode(AppThemeMode mode) async {
    if (_isDisposed) return;
    try {
      await _gateway.saveTheme(mode);
      _themeMode = mode;
      _settingsError = null;
    } on Object catch (error) {
      _settingsError = _errorText(error);
    }
    _notify();
  }

  /// 切换语言：先写盘再应用翻译覆盖；失败写入 [settingsError]。
  Future<void> setLanguage(AppLanguage language) async {
    if (_isDisposed) return;
    try {
      await _gateway.saveLanguage(language);
      _gateway.setLanguage(language);
      _language = language;
      _settingsError = null;
    } on Object catch (error) {
      _settingsError = _errorText(error);
    }
    _notify();
  }

  /// 切换顶层导航目标。
  void setNav(AppNav nav) {
    if (_isDisposed || _nav == nav) return;
    _nav = nav;
    _notify();
  }

  /// 折叠/展开左侧栏。
  void toggleSidebar() {
    if (_isDisposed) return;
    _sidebarCollapsed = !_sidebarCollapsed;
    _notify();
  }

  /// 折叠/展开右侧检查器。
  void toggleInspector() {
    if (_isDisposed) return;
    _inspectorCollapsed = !_inspectorCollapsed;
    _notify();
  }

  /// 切换右侧检查器页签。
  void setInspectorTab(InspectorTab tab) {
    if (_isDisposed) return;
    _inspectorTab = tab;
    _notify();
  }

  /// 查询指定 API Key 环境变量名对应的凭据来源（供首次引导探测）。
  Future<CredentialStatus> credentialStatus(String envName) {
    if (_isDisposed) {
      return Future<CredentialStatus>.value(
        CredentialStatus(
          envName: envName,
          fromEnvironment: false,
          fromLocalStore: false,
        ),
      );
    }
    return _gateway.credentialStatus(envName);
  }

  /// 把 API Key 写入本地凭据存储（首次引导使用）。
  Future<void> saveCredential(String envName, String value) async {
    if (_isDisposed) return;
    await _gateway.saveCredential(envName, value);
  }

  /// 重新加载设置视图并应用主题与语言。
  Future<void> reloadSettings() {
    if (_isDisposed) return Future<void>.value();
    return _enqueue(_doReloadSettings);
  }

  /// 保存设置补丁并刷新本地设置视图；失败写入 [settingsError]。
  Future<void> saveSettings(GuiSettingsPatch patch) {
    if (_isDisposed) return Future<void>.value();
    return _doSaveSettings(patch);
  }

  /// 切换到指定会话；`null` 表示新建，失败时向上抛出由调用方展示。
  @override
  Future<void> switchSession(String? sessionId, {String? modelOverride}) {
    if (_isDisposed) return Future<void>.value();
    return _enqueue(() => _doSwitch(sessionId, modelOverride));
  }

  /// 新建并打开空白会话。
  @override
  Future<void> newSession() async {
    try {
      await switchSession(null);
    } on Object {
      // 失败已记录到 bootError。
    }
  }

  /// 分叉当前会话并打开新会话。
  Future<void> forkCurrent() {
    if (_isDisposed) return Future<void>.value();
    return _enqueue(_doFork);
  }

  /// 回退当前会话到指定事件序号并重新打开。
  Future<void> rewindTo(int seq) {
    if (_isDisposed) return Future<void>.value();
    return _enqueue(() => _doRewind(seq));
  }

  /// 完成首次引导：刷新设置并打开会话。
  Future<void> completeOnboarding() {
    if (_isDisposed) return Future<void>.value();
    return _enqueue(_doCompleteOnboarding);
  }

  @override
  Future<void> openSession(String sessionId) => switchSession(sessionId);

  @override
  Future<void> startOrchestrator(String wish) => orchestrator.start(wish);

  @override
  void requestQuit() {
    chat.requestDialog(
      const ChatDialogRequest(kind: ChatDialogKind.quitConfirm),
    );
  }

  @override
  void openSessionPicker(String? query) {
    chat.requestDialog(
      ChatDialogRequest(kind: ChatDialogKind.sessionPicker, query: query),
    );
  }

  Future<OrchestratorBinding?> _startOrchestratorBinding(String wish) {
    final binding = _binding;
    if (binding == null) return Future<OrchestratorBinding?>.value(null);
    return binding.startOrchestrator(wish);
  }

  String _errorText(Object error) {
    if (error is GatewayException && error.message.isNotEmpty) {
      return error.message;
    }
    return 'gui.shared.error.unknown';
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  /// 释放全部资源：先解绑子控制器，再释放绑定与网关。
  @override
  Future<void> dispose() async {
    if (_isDisposed) return;
    _isDisposed = true;
    chat.removeListener(_onChatChangedForTitle);
    orchestrator.detach();
    chat.detach();
    final binding = _binding;
    _binding = null;
    await binding?.dispose();
    await _gateway.dispose();
    await orchestrator.dispose();
    chat.dispose();
    sessions.dispose();
    super.dispose();
  }
}
