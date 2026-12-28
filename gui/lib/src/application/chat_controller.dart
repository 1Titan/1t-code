import 'dart:async';

import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../domain/domain.dart';
import '../infrastructure/engine_gateway.dart';
import 'chat_contracts.dart';
import 'orchestrator_controller.dart';

part 'chat_controller_events.dart';
part 'chat_slash_commands.dart';

/// 聊天控制器执行跨会话动作所需的外壳能力，由 `AppController` 实现。
abstract interface class ChatHost {
  /// 放弃当前会话并新建空白会话。
  Future<void> newSession();

  /// 切换到指定历史会话。
  Future<void> switchSession(String sessionId, {String? modelOverride});

  /// 启动 Orchestrator 多代理模式。
  Future<void> startOrchestrator(String wish);

  /// 请求退出应用（外壳弹出确认弹层）。
  void requestQuit();

  /// 打开会话选择器；[query] 为初始搜索关键字。
  void openSessionPicker(String? query);
}

/// 对话控制器：事件投影、权限/提问队列、斜杠命令分派与运行状态。
class ChatController extends ChangeNotifier {
  /// 创建聊天控制器；[binding] 可在构造时传入或稍后经 [attach] 附着。
  ChatController({
    EngineBinding? binding,
    required ChatHost host,
    OrchestratorController? orchestrator,
    String? sessionCwd,
  }) {
    _host = host;
    _orchestrator = orchestrator;
    _sessionCwd = sessionCwd;
    if (binding != null) attach(binding);
  }

  late final ChatHost _host;
  late final OrchestratorController? _orchestrator;
  late final String? _sessionCwd;
  final TranscriptModel _transcript = TranscriptModel();
  final List<PermissionRequestView> _permissionQueue = [];
  final List<AskUserPrompt> _questionQueue = [];
  final Map<String, Completer<String?>> _questionCompleters = {};
  final List<String> _partialFailures = [];

  EngineBinding? _binding;
  Future<List<CustomCommandInfo>>? _customCommandsFuture;
  StreamSubscription<EngineEventView>? _subscription;
  EngineSessionSnapshot _baseSnapshot = const EngineSessionSnapshot();
  ChatDialogRequest? _dialogRequest;
  String? _connectionStatus;
  String? _lastCommandError;
  String? _permissionError;
  bool _isCompacting = false;
  bool _hasMode = false;
  bool _hasThinking = false;
  bool _hasModel = false;
  bool _hasTodos = false;
  bool _hasTurnCompleted = false;
  bool _notifyPending = false;
  bool _disposed = false;

  /// 对话条目与运行状态的事件投影模型。
  TranscriptModel get transcript => _transcript;

  /// 当前对话条目（只读视图）。
  List<TranscriptItem> get items => _transcript.items;

  /// 是否正在执行回合。
  bool get isRunning => _transcript.running;

  /// 当前待办列表。
  List<TodoView> get todos => snapshot.todos;

  /// 累计 token 用量。
  TokenUsageView get usage => snapshot.usage;

  /// 最近一轮估算费用（美元）。
  double get cost => snapshot.cost;

  /// 当前权限模式。
  PermissionModeOption get mode => snapshot.mode;

  /// 当前模型名。
  String? get model => snapshot.model.isEmpty ? null : snapshot.model;

  /// 当前思考强度。
  ThinkingOption get thinkingLevel => snapshot.thinkingLevel;

  /// 当前会话 id。
  String? get sessionId =>
      snapshot.sessionId.isEmpty ? null : snapshot.sessionId;

  /// 当前上下文压缩次数。
  int get compactionCount => snapshot.compactionCount;

  /// 当前会话快照（绑定快照与事件投影合并后的结果）。
  EngineSessionSnapshot get snapshot {
    final base = _baseSnapshot;
    return EngineSessionSnapshot(
      sessionId: _transcript.sessionId ?? base.sessionId,
      cwd: _transcript.cwd ?? base.cwd,
      model: _hasModel ? (_transcript.model ?? base.model) : base.model,
      provider: _transcript.provider ?? base.provider,
      mode: _hasMode ? _transcript.mode : base.mode,
      thinkingLevel: _hasThinking
          ? _transcript.thinkingLevel
          : base.thinkingLevel,
      todos: _hasTodos ? _transcript.todos : base.todos,
      usage: _hasTurnCompleted ? _transcript.usage : base.usage,
      cost: _hasTurnCompleted ? _transcript.cost : base.cost,
      compactionCount: _transcript.compactionCount > 0
          ? _transcript.compactionCount
          : base.compactionCount,
      running: _transcript.running,
    );
  }

  /// 等待用户处理的权限请求队列；首个为当前展示项。
  List<PermissionRequestView> get permissionQueue =>
      List<PermissionRequestView>.unmodifiable(_permissionQueue);

  /// 当前展示的权限请求。
  PermissionRequestView? get currentPermission =>
      _permissionQueue.isEmpty ? null : _permissionQueue.first;

  /// 最近一次提交权限回答失败的界面可读消息。
  String? get permissionError => _permissionError;

  /// 等待用户回答的提问队列；首个为当前展示项。
  List<AskUserPrompt> get questionQueue =>
      List<AskUserPrompt>.unmodifiable(_questionQueue);

  /// 当前展示的提问。
  AskUserPrompt? get currentQuestion =>
      _questionQueue.isEmpty ? null : _questionQueue.first;

  /// 待外壳消费的弹层请求。
  ChatDialogRequest? get dialogRequest => _dialogRequest;

  /// 启动/连接阶段的状态消息。
  String? get connectionStatus => _connectionStatus;

  /// 可关闭的部分失败提示（MCP 警告等）。
  List<String> get partialFailures =>
      List<String>.unmodifiable(_partialFailures);

  /// 最近一次命令或操作的错误消息/文案 key。
  String? get lastCommandError => _lastCommandError;

  /// 是否正在执行上下文压缩。
  bool get isCompacting => _isCompacting;

  /// 会话工作目录（展示用）。
  String? get sessionCwd => _sessionCwd;

  /// 所属 Orchestrator 控制器；未启用多代理时为 null。
  OrchestratorController? get orchestrator => _orchestrator;

  /// 当前是否已附着会话绑定。
  bool get isAttached => _binding != null;

  /// 附着会话绑定：重放历史事件并订阅后续事件；保留启动阶段收到的状态提示。
  void attach(EngineBinding binding) {
    if (_disposed) return;
    _cancelSubscription();
    _settleQuestions();
    _permissionQueue.clear();
    _permissionError = null;
    _dialogRequest = null;
    _lastCommandError = null;
    _isCompacting = false;
    _customCommandsFuture = null;
    _binding = binding;
    _baseSnapshot = binding.snapshot;
    _resetEventFlags();
    _transcript.replay(binding.history);
    _scanHistoryFlags(binding.history);
    _subscription = binding.events.listen(_onEvent);
    _notifyNow();
  }

  /// 取消订阅并清理队列、未决弹层与状态提示，保留对话内容直到下次附着。
  void detach() {
    _cancelSubscription();
    _settleQuestions();
    _permissionQueue.clear();
    _partialFailures.clear();
    _connectionStatus = null;
    _permissionError = null;
    _dialogRequest = null;
    _lastCommandError = null;
    _isCompacting = false;
    _customCommandsFuture = null;
    _binding = null;
    _notifyNow();
  }

  /// 提交一条用户消息；空白消息直接忽略，失败写入 [lastCommandError]。
  Future<void> submit(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    _lastCommandError = null;
    final binding = _binding;
    if (binding == null) {
      _lastCommandError = 'gui.composer.error.submitFailed';
      _notifyNow();
      return;
    }
    _attachWishIfNeeded(trimmed);
    try {
      await binding.submit(trimmed);
    } on Object catch (error) {
      _lastCommandError = _readableError(
        error,
        'gui.composer.error.submitFailed',
      );
      _notifyNow();
    }
  }

  /// 重发最近一条用户消息；运行中或无用户消息时忽略。
  Future<void> retry() async {
    if (isRunning) return;
    String? lastText;
    for (final item in _transcript.items.reversed) {
      if (item is UserItem) {
        lastText = item.text;
        break;
      }
    }
    if (lastText == null) return;
    await submit(lastText);
  }

  /// 取消正在进行的回合。
  void cancel() {
    _binding?.cancel();
  }

  /// 回答权限请求；从队列出队并交给绑定，失败时回队并写入 [permissionError]。
  Future<void> answerPermission(
    String id,
    bool allow, {
    bool always = false,
  }) async {
    final index = _permissionQueue.indexWhere((item) => item.id == id);
    if (index < 0) return;
    final request = _permissionQueue.removeAt(index);
    _permissionError = null;
    final binding = _binding;
    if (binding == null) {
      _permissionQueue.insert(index, request);
      _permissionError = 'gui.dialog.permission.submitError';
      _notifyNow();
      return;
    }
    try {
      binding.answerPermission(
        PermissionAnswer(id: id, allow: allow, always: always),
      );
    } on Object catch (error) {
      _permissionQueue.insert(index, request);
      _permissionError = _readableError(
        error,
        'gui.dialog.permission.submitError',
      );
    }
    _notifyNow();
  }

  /// 回答引擎的 askUser 提问；完成对应的 Future 并出队。
  void answerQuestion(String id, String? answer) {
    _questionQueue.removeWhere((prompt) => prompt.id == id);
    final completer = _questionCompleters.remove(id);
    if (completer == null) return;
    if (!completer.isCompleted) completer.complete(answer);
    _notifyNow();
  }

  /// 供 `OpenSessionRequest.askUser` 使用：把提问入队并返回等待结果的 Future。
  Future<String?> enqueueAskUser(AskUserPrompt prompt) {
    if (_disposed) return Future<String?>.value(null);
    final completer = Completer<String?>();
    _questionCompleters[prompt.id] = completer;
    _questionQueue.add(prompt);
    _scheduleNotify();
    return completer.future;
  }

  /// 供 `OpenSessionRequest.onStatus` 使用：记录连接状态并加入部分失败列表。
  void onStatus(String message) {
    final text = message.trim();
    if (text.isEmpty) return;
    _connectionStatus = text;
    if (!_partialFailures.contains(text)) _partialFailures.add(text);
    _scheduleNotify();
  }

  /// 关闭一条部分失败提示。
  void dismissPartialFailure(String message) {
    if (!_partialFailures.remove(message)) return;
    _scheduleNotify();
  }

  /// 切换权限模式；失败写入 [lastCommandError]。
  Future<void> setMode(PermissionModeOption mode) => _runAction(
    () => _binding!.setMode(mode),
    'gui.composer.error.submitFailed',
  );

  /// 切换模型；空白模型名忽略，失败写入 [lastCommandError]。
  Future<void> setModel(String model) async {
    final trimmed = model.trim();
    if (trimmed.isEmpty) return;
    await _runAction(
      () => _binding!.setModel(trimmed),
      'gui.composer.error.submitFailed',
    );
  }

  /// 切换思考强度；失败写入 [lastCommandError]。
  Future<void> setThinkingLevel(ThinkingOption level) => _runAction(
    () => _binding!.setThinkingLevel(level),
    'gui.composer.error.thinkingFailed',
  );

  /// 手动压缩上下文；期间 [isCompacting] 为真，失败写入 [lastCommandError]。
  Future<void> compact() async {
    if (_isCompacting) return;
    final binding = _binding;
    if (binding == null) {
      _lastCommandError = 'gui.composer.error.submitFailed';
      _notifyNow();
      return;
    }
    _isCompacting = true;
    _lastCommandError = null;
    _notifyNow();
    try {
      await binding.compact();
    } on Object catch (error) {
      _lastCommandError = _isCompactTooShort(error)
          ? 'gui.composer.error.compactTooShort'
          : _readableError(error, 'gui.composer.error.compactTooShort');
    }
    _isCompacting = false;
    _notifyNow();
  }

  /// 识别上下文过短导致的压缩失败（根包 `ContextOverflowError` 经网关包装后
  /// 只剩 userMessage 文案），映射到 GUI 专用提示 key；其他错误保留原文。
  bool _isCompactTooShort(Object error) {
    final message = error is GatewayException
        ? error.message
        : error.toString();
    final lower = message.toLowerCase();
    return lower.contains('contextoverflowerror') ||
        lower.contains('对话过短') ||
        lower.contains('too short');
  }

  /// 清空对话区条目与未决队列。
  Future<void> clearTranscript() async {
    _transcript.clear();
    _settleQuestions();
    _permissionQueue.clear();
    _notifyNow();
  }

  /// 解析并执行斜杠命令；未知命令先尝试自定义命令/skill 展开。
  Future<SlashCommandResult> executeSlashCommand(String input) =>
      _dispatchSlash(input);

  /// 读取并缓存当前绑定的自定义命令与 skill 命令；未附着或失败时返回空列表。
  Future<List<CustomCommandInfo>> loadCustomCommands() {
    final cached = _customCommandsFuture;
    if (cached != null) return cached;
    final binding = _binding;
    if (binding == null) return Future.value(const []);
    late final Future<List<CustomCommandInfo>> future;
    future = binding.customCommands().then<List<CustomCommandInfo>>(
      (commands) => List<CustomCommandInfo>.unmodifiable(commands),
      onError: (Object _) {
        if (identical(_customCommandsFuture, future)) {
          _customCommandsFuture = null;
        }
        return const <CustomCommandInfo>[];
      },
    );
    _customCommandsFuture = future;
    return future;
  }

  /// 把 `/name args` 解析为自定义命令/skill 并展开提交；未命中返回 false。
  Future<bool> runCustomCommand(String input) => _runCustomCommand(input);

  /// 生成信息弹层报告；失败抛出可读 [GatewayException]。
  Future<InfoReport> loadInfoReport(InfoKind kind) async {
    final binding = _binding;
    if (binding == null) {
      throw const GatewayException(message: 'gui.shared.error.unknown');
    }
    try {
      return await binding.buildInfoReport(kind);
    } on GatewayException {
      rethrow;
    } on Object catch (error) {
      throw GatewayException(
        message: _readableError(error, 'gui.shared.error.unknown'),
      );
    }
  }

  /// 拉取模型列表；失败抛出 [GatewayException] 供模型选择器展示。
  Future<List<ModelOption>> loadModels() async {
    final binding = _binding;
    if (binding == null) {
      throw const GatewayException(message: 'gui.shared.error.unknown');
    }
    try {
      return await binding.listModels();
    } on GatewayException {
      rethrow;
    } on Object catch (error) {
      throw GatewayException(
        message: _readableError(error, 'gui.shared.error.unknown'),
      );
    }
  }

  /// 启动 Orchestrator；愿望为空时写入内联错误。
  Future<void> startOrchestrator(String wish) async {
    final trimmed = wish.trim();
    if (trimmed.isEmpty) {
      _lastCommandError = 'gui.composer.error.orchestratorNeedsWish';
      _notifyNow();
      return;
    }
    await _startOrchestrator(trimmed);
  }

  /// 请求外壳打开弹层。
  void requestDialog(ChatDialogRequest request) {
    _dialogRequest = request;
    _notifyNow();
  }

  /// 取走并清空当前弹层请求。
  ChatDialogRequest? takeDialogRequest() {
    final request = _dialogRequest;
    if (request == null) return null;
    _dialogRequest = null;
    _notifyNow();
    return request;
  }

  /// 清除内联命令错误。
  void clearCommandError() {
    if (_lastCommandError == null) return;
    _lastCommandError = null;
    _notifyNow();
  }

  void _scheduleNotify() {
    if (_disposed || _notifyPending) return;
    _notifyPending = true;
    scheduleMicrotask(_flushNotify);
  }

  void _flushNotify() {
    if (!_notifyPending) return;
    _notifyPending = false;
    if (!_disposed) notifyListeners();
  }

  void _notifyNow() {
    if (_disposed) return;
    _notifyPending = true;
    _flushNotify();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _cancelSubscription();
    _settleQuestions();
    _permissionQueue.clear();
    _questionQueue.clear();
    super.dispose();
  }
}
