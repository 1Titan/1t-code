import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:one_t_engine/one_t_engine.dart' as engine;

import '../../chat/chat_models.dart';
import '../../chat/work_prompt.dart' show workModeEntryNote;
import '../../workmode/workmode.dart' show oneTEngineWorkTools;
import '../agent_kernel.dart';
import '../kernel_event.dart';
import '../kernel_modes.dart';
import '../kernel_types.dart';

/// Adapts 1t-code's own Dart agent engine (`package:one_t_engine`) to
/// [AgentKernel].
///
/// The engine is configured from `~/.1t-code/settings.json` (plus the
/// project's `.1t-code/settings.json` / `settings.local.json` and the
/// `ONE_T_*` environment overrides) with [engine.Settings.load]. Its
/// provider (Anthropic / OpenAI / OpenAI-compatible / mock) and default
/// model come from those settings, and its API key from the environment or
/// `~/.1t-code/credentials.json` (resolved by [engine.createProvider] inside
/// [engine.bootstrap]).
///
/// Supported: streaming text and thinking, tool calls and results, tool
/// permission approvals (engine permission modes), user questions, model and
/// thinking-level choice, image attachments, session persistence/catalog
/// (`~/.1t-code/session`), session resume, message queueing, cancel/restart.
/// Not mapped: MCP management UI, background task list, file-change review
/// and revert, rewind/fork/rename, usage limits.
class OneTEngineKernel
    with KernelEventSource
    implements
        AgentKernel,
        SelectsModel,
        SelectsMode,
        SelectsPermission,
        SelectsEffort,
        ProvidesCommands,
        ReportsContext,
        QueuesMessages,
        AcceptsImages,
        LoadsHistory {
  OneTEngineKernel(this.descriptor, this.context) {
    _sessionId = context.resume?.id;
    _resumeHistoryId = context.resume?.id;
    _chosenModel = context.settings['model'];
    final settingMode = context.settings['mode'];
    _chosenMode = settingMode == kWorkModeId ? kWorkModeId : kAgentModeId;
    _chosenPermission = context.settings['permission'] ??
        (settingMode == kWorkModeId ? null : settingMode);
    _chosenThinking = context.settings['effort'];
    _thinkingLabel = _chosenThinking;
    _model = LocalChoice(
      const [],
      selected: _chosenModel,
      onChanged: _onModelSelected,
    );
    _mode = LocalChoice(
      _modeOptions,
      selected: _chosenMode,
      onChanged: _onModeSelected,
    );
    _permission = LocalChoice(
      _permissionOptions,
      selected: _chosenPermission,
      onChanged: _onPermissionSelected,
    );
  }

  @override
  final KernelDescriptor descriptor;
  final KernelContext context;

  late final LocalChoice _model;
  late final LocalChoice _mode;
  late final LocalChoice _permission;
  late final _EngineEffortSetting _effort = _EngineEffortSetting(this);

  String? _sessionId;
  String? _resumeHistoryId;
  bool _historyEmitted = false;

  String? _chosenModel;
  String? _chosenMode;
  String? _chosenPermission;
  String? _chosenThinking;
  String? _thinkingLabel;

  engine.AppBundle? _bundle;
  StreamSubscription<engine.AgentEvent>? _subscription;
  Future<engine.AppBundle?>? _starting;
  KernelHealth _health = KernelHealth.idle;
  bool _disposed = false;
  final Completer<void> _stopped = Completer<void>();

  final Set<String> _sentTurnIds = {};
  final List<KernelTurn> _queuedTurns = [];
  String? _activeTurnId;
  DateTime? _activeTurnStarted;
  bool _turnInterrupted = false;
  bool _cancelledBeforeStart = false;
  TurnUsage? _turnUsage;
  int _round = 0;

  String? _textItemId;
  int _textOffset = 0;
  StringBuffer _text = StringBuffer();
  String? _thinkingItemId;
  int _thinkingOffset = 0;
  StringBuffer _thinking = StringBuffer();
  DateTime? _thinkingStartedAt;
  int _thinkingTokens = 0;

  final Map<String, _ToolState> _tools = {};
  final Map<String, InteractionRequest> _pendingApprovals = {};
  final Map<String, Completer<String?>> _questions = {};
  final Set<String> _answeredApprovals = {};
  int _questionCounter = 0;

  /// Mode axis: programming (Agent) or Work mode (工作模式, PPT-first).
  /// Permissions stay on their own axis ([_permissionOptions]).
  static const _modeOptions = [kAgentModeOption, kWorkModeOption];

  static const _permissionOptions = [
    KernelOption(
      'default',
      'Default',
      Icons.shield_outlined,
      'Ask before edits, commands and network access',
    ),
    KernelOption(
      'acceptEdits',
      'Accept edits',
      Icons.edit_note_rounded,
      'Auto-accept file edits in the workspace; still ask for commands',
    ),
    KernelOption(
      'auto',
      'Auto',
      Icons.bolt_rounded,
      'Auto-approve safe writes and commands; ask for risky ones',
    ),
    KernelOption(
      'plan',
      'Plan',
      Icons.checklist_rounded,
      'Read-only research and planning; no edits or commands',
    ),
    KernelOption(
      'bypassPermissions',
      'Full access',
      Icons.lock_open_rounded,
      'Skip permission checks; deny rules and out-of-workspace writes '
          'still ask',
      caution: true,
    ),
  ];

  // --- AgentKernel -----------------------------------------------------------

  @override
  KernelHealth get health => _health;

  @override
  String? get sessionId => _sessionId;

  @override
  Future<void> get stopped => _stopped.future;

  String get _cwd => context.cwd ?? Directory.current.path;

  @override
  void prepare() {
    if (_disposed) return;
    unawaited(_ensureStarted());
  }

  @override
  void send(KernelTurn turn) {
    if (_disposed || !_sentTurnIds.add(turn.id)) return;
    if (_activeTurnId != null) {
      if (turn.now) {
        _queuedTurns.insert(0, turn);
      } else {
        _queuedTurns.add(turn);
      }
      emit(ItemUpserted(nextSeq, turn.id, _userItem(turn, queued: true)));
      if (_queuedTurns.length > 1) {
        emit(
          QueueReordered(nextSeq, [for (final t in _queuedTurns) t.id]),
        );
      }
      if (turn.now) _interruptActive();
      return;
    }
    _startTurn(turn);
  }

  @override
  void answer(String requestId, InteractionAnswer answer) {
    if (_disposed) return;
    final question = _questions.remove(requestId);
    if (question != null) {
      emit(InteractionResolved(nextSeq, requestId));
      if (!question.isCompleted) {
        if (answer is QuestionAnswer && !answer.skipped) {
          final text = answer.picks
              .expand((pick) => pick)
              .where((pick) => pick.trim().isNotEmpty)
              .join('\n');
          question.complete(text.isEmpty ? null : text);
        } else {
          question.complete(null);
        }
      }
      return;
    }
    if (!_pendingApprovals.containsKey(requestId)) return;
    if (!_answeredApprovals.add(requestId)) return;
    final decision = switch (answer) {
      ApprovalAnswer(:final decision) => decision,
      _ => ApprovalDecision.deny,
    };
    _bundle?.engine.answerPermission(
      decision != ApprovalDecision.deny,
      always: decision == ApprovalDecision.allowAlways,
      id: requestId,
    );
  }

  @override
  void cancel() {
    if (_disposed) return;
    _interruptActive();
    _dismissQuestions();
  }

  void _interruptActive() {
    _turnInterrupted = true;
    _cancelledBeforeStart = true;
    _bundle?.engine.cancel();
  }

  @override
  void restart() {
    if (_disposed) return;
    unawaited(_restartAsync());
  }

  Future<void> _restartAsync() async {
    final activeTurn = _activeTurnId;
    _interruptActive();
    _dismissQuestions();
    final subscription = _subscription;
    _subscription = null;
    final bundle = _bundle;
    _bundle = null;
    try {
      await subscription?.cancel();
    } on Object {
      // Nothing to clean up.
    }
    if (bundle != null) {
      try {
        await bundle.dispose();
      } on Object {
        // Already shut down.
      }
    }
    if (activeTurn != null) _finishTurn(activeTurn, interrupted: true);
    if (_disposed) return;
    _health = KernelHealth.idle;
    emitInfoChanged();
    await _ensureStarted();
  }

  @override
  void release() {
    if (_disposed || _activeTurnId != null || _starting != null) return;
    if (_queuedTurns.isNotEmpty) return;
    final bundle = _bundle;
    if (bundle == null) return;
    _bundle = null;
    final subscription = _subscription;
    _subscription = null;
    unawaited(() async {
      try {
        await subscription?.cancel();
      } on Object {
        // Nothing to clean up.
      }
      try {
        await bundle.dispose();
      } on Object {
        // Already shut down.
      }
    }());
    _health = KernelHealth.idle;
    emitInfoChanged();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _turnInterrupted = true;
    _dismissQuestions();
    final subscription = _subscription;
    _subscription = null;
    final bundle = _bundle;
    _bundle = null;
    closeEvents();
    unawaited(() async {
      try {
        await subscription?.cancel();
      } on Object {
        // Ignore cleanup errors.
      }
      if (bundle != null) {
        try {
          bundle.engine.cancel();
          await bundle.dispose();
        } on Object {
          // Ignore shutdown errors.
        }
      }
      if (!_stopped.isCompleted) _stopped.complete();
    }());
  }

  // --- Capabilities ----------------------------------------------------------

  @override
  KernelChoiceSource get model => _model;

  @override
  KernelChoiceSource get mode => _mode;

  @override
  KernelChoiceSource get permission => _permission;

  @override
  ModelSetting get effort => _effort;

  @override
  final List<KernelCommand> commands = const [
    KernelCommand(
      'compact',
      'Summarize the conversation to free context',
      Icons.compress_rounded,
    ),
  ];

  @override
  int get contextWindow {
    final bundle = _bundle;
    if (bundle != null) {
      try {
        return bundle.engine.options.provider
            .capabilities(bundle.engine.state.model)
            .contextWindow;
      } on Object {
        // Fall back to the model catalog below.
      }
    }
    final model = _chosenModel ?? '';
    return engine.lookupModelSpec(model)?.contextWindow ?? 200000;
  }

  // --- QueuesMessages --------------------------------------------------------

  @override
  bool get holdsQueuedOnError => false;

  @override
  Future<bool> cancelQueued(String turnId) async {
    final index = _queuedTurns.indexWhere((turn) => turn.id == turnId);
    if (index < 0) return false;
    _queuedTurns.removeAt(index);
    emit(ItemRemoved(nextSeq, turnId));
    return true;
  }

  @override
  void sendQueuedNow(String turnId) {
    if (_disposed) return;
    final index = _queuedTurns.indexWhere((turn) => turn.id == turnId);
    if (index < 0) return;
    final turn = _queuedTurns.removeAt(index);
    _queuedTurns.insert(0, turn);
    emit(QueueReordered(nextSeq, [for (final t in _queuedTurns) t.id]));
    if (_activeTurnId != null) {
      _interruptActive();
    } else {
      _startTurn(_queuedTurns.removeAt(0));
    }
  }

  @override
  void moveQueued(String turnId, int index) {
    final from = _queuedTurns.indexWhere((turn) => turn.id == turnId);
    if (from < 0) return;
    final turn = _queuedTurns.removeAt(from);
    _queuedTurns.insert(index.clamp(0, _queuedTurns.length), turn);
    emit(QueueReordered(nextSeq, [for (final t in _queuedTurns) t.id]));
  }

  // --- LoadsHistory ----------------------------------------------------------

  @override
  bool get loadingHistory => false;

  @override
  bool get hasEarlierHistory => false;

  @override
  bool get loadingEarlier => false;

  @override
  Future<void> loadEarlier() async {}

  @override
  Future<List<({String promptUuid, int occurrences})>> searchEarlier(
    RegExp pattern,
  ) async => const <({String promptUuid, int occurrences})>[];

  @override
  Future<void> loadUntil(String promptUuid) async {}

  // --- Turning ---------------------------------------------------------------

  void _onModelSelected(String id) {
    _chosenModel = id;
    emitInfoChanged();
    final bundle = _bundle;
    if (bundle != null) unawaited(bundle.engine.setModel(id));
  }

  void _onModeSelected(String id) {
    _chosenMode = id == kWorkModeId ? kWorkModeId : kAgentModeId;
    _mode.reported = _chosenMode;
    emitInfoChanged();
    _applyWorkPrompt();
  }

  /// Work mode's guidance goes in the engine's extra system prompt (the
  /// chat layer's per-turn notes are appended to the message too). Agent
  /// mode clears it.
  void _applyWorkPrompt() {
    final bundle = _bundle;
    if (bundle == null) return;
    bundle.engine.setExtraSystemPrompt(
      _chosenMode == kWorkModeId ? workModeEntryNote() : null,
    );
  }

  void _onPermissionSelected(String id) {
    _chosenPermission = id;
    emitInfoChanged();
    final bundle = _bundle;
    if (bundle != null) {
      unawaited(bundle.engine.setMode(engine.PermissionMode.parse(id)));
    }
  }

  void _selectThinking(engine.ThinkingLevel level) {
    _chosenThinking = level.label;
    _thinkingLabel = level.label;
    emitInfoChanged();
    final bundle = _bundle;
    if (bundle != null) {
      unawaited(bundle.engine.setThinkingLevel(level));
    }
  }

  UserMessageItem _userItem(KernelTurn turn, {required bool queued}) =>
      UserMessageItem(
        text: turn.text,
        queued: queued,
        images: turn.images,
        sentAt: DateTime.now(),
      );

  String _composeText(KernelTurn turn) {
    final notes = turn.notes.where((note) => note.trim().isNotEmpty).toList();
    if (notes.isEmpty) return turn.text;
    return '${turn.text}\n\n${notes.join('\n\n')}';
  }

  void _startTurn(KernelTurn turn) {
    _activeTurnId = turn.id;
    _activeTurnStarted = DateTime.now();
    _turnInterrupted = false;
    _cancelledBeforeStart = false;
    _turnUsage = null;
    _round = 0;
    _resetStreaming();
    _tools.clear();
    _pendingApprovals.clear();
    _answeredApprovals.clear();
    emit(ItemUpserted(nextSeq, turn.id, _userItem(turn, queued: false)));
    emit(TurnStarted(nextSeq, turn.id));
    unawaited(_runTurn(turn));
  }

  Future<void> _runTurn(KernelTurn turn) async {
    final bundle = await _ensureStarted();
    if (_disposed) return;
    if (bundle == null || _health.status != KernelHealthStatus.ready) {
      if (_activeTurnId == turn.id) {
        emit(
          ItemUpserted(
            nextSeq,
            '${turn.id}:error',
            NoticeItem(
              NoticeKind.error,
              _health.message ?? '1t-code engine is not available',
            ),
          ),
        );
        _finishTurn(turn.id, interrupted: true);
      }
      return;
    }
    if (_cancelledBeforeStart) {
      if (_activeTurnId == turn.id) _finishTurn(turn.id, interrupted: true);
      return;
    }
    try {
      if (turn.text.trim() == '/compact') {
        try {
          await bundle.engine.compact();
        } on engine.HarnessError catch (error) {
          emit(
            ItemUpserted(
              nextSeq,
              '${turn.id}:error',
              NoticeItem(NoticeKind.error, error.userMessage()),
            ),
          );
        }
      } else {
        final images = [
          for (final image in turn.images)
            engine.ImageAttachment(
              mediaType: image.mediaType,
              base64: base64Encode(image.bytes),
            ),
        ];
        await bundle.engine.submit(_composeText(turn), images: images);
      }
    } on Object catch (error) {
      if (!_disposed && _activeTurnId == turn.id) {
        emit(
          ItemUpserted(
            nextSeq,
            '${turn.id}:error',
            NoticeItem(NoticeKind.error, _errorMessage(error)),
          ),
        );
      }
    } finally {
      if (!_disposed && _activeTurnId == turn.id) {
        _finishTurn(turn.id, interrupted: _turnInterrupted);
      }
    }
  }

  void _finishTurn(String turnId, {required bool interrupted}) {
    if (_activeTurnId != turnId) return;
    _settleStreaming();
    _dismissQuestions();
    _tools.clear();
    _pendingApprovals.clear();
    _answeredApprovals.clear();
    final started = _activeTurnStarted;
    final finishedAt = DateTime.now();
    final worked = started == null ? null : finishedAt.difference(started);
    final usage = _turnUsage;
    _activeTurnId = null;
    _activeTurnStarted = null;
    _turnUsage = null;
    _reportContextUsage();
    emit(
      TurnEnded(
        nextSeq,
        turnId,
        interrupted: interrupted,
        worked: worked,
        usage: usage,
        finishedAt: finishedAt,
      ),
    );
    if (!_disposed && _queuedTurns.isNotEmpty) {
      _startTurn(_queuedTurns.removeAt(0));
    }
  }

  void _reportContextUsage() {
    final bundle = _bundle;
    if (bundle == null) return;
    try {
      final state = bundle.engine.state;
      final used = engine.estimateContextTokens(
        system: '',
        messages: state.messages,
        tools: bundle.engine.options.tools.specs(),
      );
      emit(
        UsageReported(
          nextSeq,
          ContextUsage(window: contextWindow, used: used),
        ),
      );
    } on Object {
      // Usage is a nicety; never fail a turn over it.
    }
  }

  // --- Engine lifecycle ------------------------------------------------------

  Future<engine.AppBundle?> _ensureStarted() {
    final existing = _bundle;
    if (existing != null) return Future.value(existing);
    return _starting ??= _startBundle().whenComplete(() {
      _starting = null;
    });
  }

  Future<engine.AppBundle?> _startBundle() async {
    if (_disposed) return null;
    _health = const KernelHealth(KernelHealthStatus.starting);
    emitInfoChanged();
    final cwd = _cwd;
    try {
      if (!await Directory(cwd).exists()) {
        _health = KernelHealth(
          KernelHealthStatus.failed,
          missingFolder: cwd,
        );
        emitInfoChanged();
        return null;
      }
      final settings = await engine.Settings.load(cwd);
      _applySettings(settings);
      final resumeId = _sessionId;
      final bundle = await engine.bootstrap(
        cwd: cwd,
        settings: settings,
        resumeSessionId: resumeId,
        modelOverride: _chosenModel,
        modeOverride: _chosenPermission == null
            ? null
            : engine.PermissionMode.parse(_chosenPermission),
        askUser: _askUser,
        onStatus: _onStatus,
      );
      if (_disposed) {
        await bundle.dispose();
        return null;
      }
      _bundle = bundle;
      _sessionId = bundle.store.sessionId;
      // Work mode's PPT tools: always registered; the Work mode prompt
      // guides their use (descriptions say so too).
      bundle.engine.options.tools.registerAll(
        oneTEngineWorkTools(cwd: cwd),
      );
      _syncFromBundle(bundle, settings);
      _applyWorkPrompt();
      _subscription = bundle.engine.events.listen(_onEngineEvent);
      if (resumeId != null &&
          resumeId == _resumeHistoryId &&
          !_historyEmitted) {
        _historyEmitted = true;
        final events = await bundle.store.loadEvents();
        final history = await _historyFromEvents(events);
        if (history.isNotEmpty && !_disposed) {
          emit(HistoryPrepended(nextSeq, history));
        }
      }
      final pendingThinking = _chosenThinking;
      if (pendingThinking != null) {
        final level = engine.ThinkingLevel.tryParse(pendingThinking);
        if (level != null && level != bundle.engine.thinkingLevel) {
          unawaited(bundle.engine.setThinkingLevel(level));
        }
      }
      _health = KernelHealth.ready;
      emitInfoChanged();
      return bundle;
    } on Object catch (error) {
      if (_disposed) return null;
      _health = KernelHealth(
        KernelHealthStatus.failed,
        message: _errorMessage(error),
        detail: '$error',
      );
      emitInfoChanged();
      return null;
    }
  }

  void _applySettings(engine.Settings settings) {
    final pc = settings.providerConfig;
    final ids = <String>[];
    void add(String? model) {
      final id = model?.trim() ?? '';
      if (id.isNotEmpty && !ids.contains(id)) ids.add(id);
    }

    add(settings.effectiveModel);
    add(pc.defaultModel);
    for (final key in pc.models.keys) {
      if (key != '*') add(key);
    }
    add(_chosenModel);
    _model.options = [
      for (final id in ids) _modelOption(id, settings.provider, pc),
    ];
    if (_chosenModel == null || !ids.contains(_chosenModel)) {
      _chosenModel = ids.isEmpty ? null : ids.first;
    }
    _model.reported = _chosenModel;

    if (_chosenPermission == null ||
        !_permissionOptions.any((option) => option.id == _chosenPermission)) {
      _chosenPermission = settings.permissionMode.label;
    }
    _permission.reported = _chosenPermission;
  }

  void _syncFromBundle(engine.AppBundle bundle, engine.Settings settings) {
    final actualMode = bundle.engine.options.permissions.mode.label;
    if (actualMode != _chosenPermission) {
      _chosenPermission = actualMode;
      _permission.reported = actualMode;
    }
    final actualModel = bundle.engine.state.model;
    if (actualModel.isNotEmpty) {
      if (!_model.options.any((option) => option.id == actualModel)) {
        _model.options = [
          ..._model.options,
          _modelOption(actualModel, settings.provider, settings.providerConfig),
        ];
      }
      if (actualModel != _chosenModel) {
        _chosenModel = actualModel;
        _model.reported = actualModel;
      }
    }
    _thinkingLabel = bundle.engine.thinkingLevel.label;
    _chosenThinking ??= _thinkingLabel;
  }

  void _onStatus(String message) {
    final text = message.trim();
    if (text.isEmpty) return;
    final kind = text.contains('警告') ? NoticeKind.warning : NoticeKind.info;
    emit(
      ItemUpserted(
        nextSeq,
        'status:${DateTime.now().microsecondsSinceEpoch}',
        NoticeItem(kind, text),
      ),
    );
  }

  static KernelOption _modelOption(
    String id,
    String provider,
    engine.ProviderConfig pc,
  ) {
    final override = pc.models[id] ?? pc.models['*'];
    final window =
        override?.contextWindow ??
        engine.lookupModelSpec(id)?.contextWindow ??
        pc.contextWindow;
    final parts = [
      if (provider.isNotEmpty) provider,
      if (window != null && window > 0) _formatTokens(window),
    ];
    return KernelOption(id, id, Icons.bolt_rounded, parts.join(' · '));
  }

  static String _formatTokens(int tokens) {
    if (tokens >= 1000000) {
      final value = tokens / 1000000;
      return '${value == value.roundToDouble() ? value.toInt() : value.toStringAsFixed(1)}M';
    }
    if (tokens >= 1000) {
      final value = tokens / 1000;
      return '${value == value.roundToDouble() ? value.toInt() : value.toStringAsFixed(1)}K';
    }
    return '$tokens';
  }

  static String _errorMessage(Object error) =>
      error is engine.HarnessError ? error.userMessage() : '$error';

  // --- Engine events ---------------------------------------------------------

  void _onEngineEvent(engine.AgentEvent event) {
    if (_disposed) return;
    final data = event.data;
    switch (event.type) {
      case engine.EventTypes.sessionStarted:
        final id = data['sessionId'];
        if (id is String && id.isNotEmpty && id != _sessionId) {
          _sessionId = id;
          emitInfoChanged();
        }
      case engine.EventTypes.turnStarted:
        _round++;
        _settleStreaming();
      case engine.EventTypes.assistantDelta:
        _onTextDelta('${data['text'] ?? ''}');
      case engine.EventTypes.thinkingDelta:
        _onThinkingDelta('${data['text'] ?? ''}');
      case engine.EventTypes.assistantMessage:
        _onAssistantMessage(data);
      case engine.EventTypes.toolCall:
        _onToolCall(data);
      case engine.EventTypes.toolResult:
        _onToolResult(data);
      case engine.EventTypes.permissionRequested:
        _onPermissionRequested(data);
      case engine.EventTypes.permissionDecided:
        final id = data['id'];
        if (id is String && _pendingApprovals.remove(id) != null) {
          _answeredApprovals.remove(id);
          emit(InteractionResolved(nextSeq, id));
        }
      case engine.EventTypes.contextCompacted:
        emit(
          ItemUpserted(
            nextSeq,
            '${_activeTurnId ?? 'turn'}:compact:${event.seq}',
            const NoticeItem(
              NoticeKind.compaction,
              'Conversation compacted',
              compaction: CompactionNote(auto: true),
            ),
          ),
        );
      case engine.EventTypes.modeChanged:
        final mode = engine.PermissionMode.parse(data['mode'] as String?);
        _chosenPermission = mode.label;
        _permission.reported = mode.label;
        emitInfoChanged();
      case engine.EventTypes.modelChanged:
        final model = data['model'];
        if (model is String && model.isNotEmpty) {
          _chosenModel = model;
          _model.reported = model;
          emitInfoChanged();
        }
      case engine.EventTypes.thinkingLevelChanged:
        final level = engine.ThinkingLevel.parse(data['level'] as String?);
        _chosenThinking = level.label;
        _thinkingLabel = level.label;
        emitInfoChanged();
      case engine.EventTypes.turnCompleted:
        _captureUsage(data);
      case engine.EventTypes.cancelled:
        _turnInterrupted = true;
      case engine.EventTypes.error:
        final message = '${data['message'] ?? ''}'.trim();
        if (message.isNotEmpty) {
          emit(
            ItemUpserted(
              nextSeq,
              'notice:${event.seq}',
              NoticeItem(NoticeKind.error, message),
            ),
          );
        }
      case engine.EventTypes.info:
        final message = '${data['message'] ?? ''}'.trim();
        if (message.isNotEmpty) {
          emit(
            ItemUpserted(
              nextSeq,
              'notice:${event.seq}',
              NoticeItem(NoticeKind.info, message),
            ),
          );
        }
    }
  }

  void _captureUsage(Map<String, dynamic> data) {
    final raw = data['usage'];
    if (raw is! Map) return;
    final usage = engine.TokenUsage.fromJson(raw.cast<String, dynamic>());
    final cost = (data['cost'] as num?)?.toDouble();
    String? model;
    final bundle = _bundle;
    if (bundle != null) {
      try {
        model = bundle.engine.state.model;
      } on Object {
        model = null;
      }
    }
    _turnUsage = TurnUsage(
      inputTokens: usage.inputTokens,
      outputTokens: usage.outputTokens,
      cacheReadTokens: usage.cacheReadTokens,
      cacheCreationTokens: usage.cacheWriteTokens,
      costUsd: cost != null && cost > 0 ? cost : null,
      model: model,
    );
  }

  void _onTextDelta(String text) {
    final turnId = _activeTurnId;
    if (turnId == null || text.isEmpty) return;
    if (_textItemId == null) {
      _textItemId = '$turnId:text:$_round';
      _textOffset = 0;
      _text = StringBuffer();
      emit(
        ItemUpserted(
          nextSeq,
          _textItemId!,
          const AssistantTextItem(''),
          streaming: true,
        ),
      );
    }
    emit(TextDelta(nextSeq, _textItemId!, _textOffset, text));
    _textOffset += text.length;
    _text.write(text);
  }

  void _onThinkingDelta(String text) {
    final turnId = _activeTurnId;
    if (turnId == null || text.isEmpty) return;
    if (_thinkingItemId == null) {
      _thinkingItemId = '$turnId:thinking:$_round';
      _thinkingOffset = 0;
      _thinking = StringBuffer();
      _thinkingStartedAt = DateTime.now();
      _thinkingTokens = 0;
      emit(
        ItemUpserted(
          nextSeq,
          _thinkingItemId!,
          ThinkingItem(text: '', tokens: 0, startedAt: _thinkingStartedAt),
          streaming: true,
        ),
      );
    }
    _thinking.write(text);
    _thinkingOffset += text.length;
    _thinkingTokens = engine.estimateTokens(_thinking.toString());
    emit(
      TextDelta(
        nextSeq,
        _thinkingItemId!,
        _thinkingOffset - text.length,
        text,
        tokens: _thinkingTokens,
      ),
    );
  }

  void _onAssistantMessage(Map<String, dynamic> data) {
    final blocks = data['blocks'];
    final textParts = <String>[];
    final thinkingParts = <String>[];
    if (blocks is List) {
      for (final raw in blocks) {
        if (raw is! Map) continue;
        switch (raw['type']) {
          case 'text':
            textParts.add('${raw['text'] ?? ''}');
          case 'thinking':
            thinkingParts.add('${raw['thinking'] ?? ''}');
        }
      }
    }
    final turnId = _activeTurnId;
    final fullText = textParts.join();
    final textId = _textItemId;
    if (textId != null) {
      _textItemId = null;
      final text = fullText.isEmpty ? _text.toString() : fullText;
      emit(
        ItemCompleted(
          nextSeq,
          textId,
          item: AssistantTextItem(text, at: DateTime.now()),
        ),
      );
    } else if (fullText.trim().isNotEmpty && turnId != null) {
      emit(
        ItemUpserted(
          nextSeq,
          '$turnId:text:$_round',
          AssistantTextItem(fullText, at: DateTime.now()),
        ),
      );
    }
    final fullThinking = thinkingParts.join();
    final thinkingId = _thinkingItemId;
    if (thinkingId != null) {
      _thinkingItemId = null;
      final text = fullThinking.isEmpty ? _thinking.toString() : fullThinking;
      final startedAt = _thinkingStartedAt;
      final seconds = startedAt == null
          ? 0
          : DateTime.now().difference(startedAt).inSeconds;
      emit(
        ItemCompleted(
          nextSeq,
          thinkingId,
          item: ThinkingItem(
            text: text,
            tokens: engine.estimateTokens(text),
            seconds: seconds,
          ),
        ),
      );
    } else if (fullThinking.trim().isNotEmpty && turnId != null) {
      emit(
        ItemUpserted(
          nextSeq,
          '$turnId:thinking:$_round',
          ThinkingItem(
            text: fullThinking,
            tokens: engine.estimateTokens(fullThinking),
            seconds: 0,
          ),
        ),
      );
    }
    _text = StringBuffer();
    _textOffset = 0;
    _thinking = StringBuffer();
    _thinkingOffset = 0;
    _thinkingStartedAt = null;
    _thinkingTokens = 0;
  }

  void _settleStreaming() {
    final textId = _textItemId;
    if (textId != null) {
      _textItemId = null;
      emit(
        ItemCompleted(
          nextSeq,
          textId,
          item: AssistantTextItem(_text.toString(), at: DateTime.now()),
        ),
      );
    }
    final thinkingId = _thinkingItemId;
    if (thinkingId != null) {
      _thinkingItemId = null;
      final startedAt = _thinkingStartedAt;
      final text = _thinking.toString();
      emit(
        ItemCompleted(
          nextSeq,
          thinkingId,
          item: ThinkingItem(
            text: text,
            tokens: engine.estimateTokens(text),
            seconds: startedAt == null
                ? 0
                : DateTime.now().difference(startedAt).inSeconds,
          ),
        ),
      );
    }
  }

  void _resetStreaming() {
    _textItemId = null;
    _textOffset = 0;
    _text = StringBuffer();
    _thinkingItemId = null;
    _thinkingOffset = 0;
    _thinking = StringBuffer();
    _thinkingStartedAt = null;
    _thinkingTokens = 0;
  }

  void _onToolCall(Map<String, dynamic> data) {
    final turnId = _activeTurnId;
    final id = '${data['id'] ?? ''}';
    final name = '${data['name'] ?? ''}';
    if (turnId == null || id.isEmpty || name.isEmpty) return;
    final input = _mapOf(data['input']);
    final itemId = '$turnId:tool:$id';
    final startedAt = DateTime.now();
    _tools[id] = _ToolState(
      itemId: itemId,
      name: name,
      input: input,
      startedAt: startedAt,
    );
    emit(
      ItemUpserted(
        nextSeq,
        itemId,
        _toolItem(
          name,
          input,
          ToolStatus.running,
          callId: id,
          startedAt: startedAt,
        ),
      ),
    );
  }

  void _onToolResult(Map<String, dynamic> data) {
    final turnId = _activeTurnId;
    final callId = '${data['id'] ?? ''}';
    final name = '${data['name'] ?? ''}';
    if (turnId == null || callId.isEmpty) return;
    final content = '${data['content'] ?? ''}';
    final isError = data['isError'] == true;
    final status = !isError
        ? ToolStatus.succeeded
        : (_isDenied(content) ? ToolStatus.denied : ToolStatus.failed);
    final state = _tools.remove(callId);
    if (state != null) {
      emit(
        ItemUpserted(
          nextSeq,
          state.itemId,
          _toolItem(
            state.name,
            state.input,
            status,
            output: content,
            callId: callId,
            startedAt: state.startedAt,
          ),
        ),
      );
    } else if (name.isNotEmpty) {
      emit(
        ItemUpserted(
          nextSeq,
          '$turnId:tool:$callId',
          _toolItem(
            name,
            const {},
            status,
            output: content,
            callId: callId,
            startedAt: DateTime.now(),
          ),
        ),
      );
    }
  }

  void _onPermissionRequested(Map<String, dynamic> data) {
    final id = '${data['id'] ?? ''}';
    final tool = '${data['tool'] ?? ''}';
    if (id.isEmpty || tool.isEmpty) return;
    final input = _mapOf(data['input']);
    final target = '${data['target'] ?? ''}';
    final reason = '${data['reason'] ?? ''}'.trim();
    final note = '${data['modelNote'] ?? ''}'.trim();
    final prompt = note.isNotEmpty
        ? (reason.isEmpty ? note : '$note — $reason')
        : reason;
    final request = ApprovalRequest(
      id: id,
      title: _approvalTitle(tool, target),
      toolName: tool,
      reason: prompt.isEmpty ? null : prompt,
      preview: _approvalPreview(tool, input),
      alwaysAllowLabel: _alwaysAllowLabel(tool, target),
    );
    _pendingApprovals[id] = request;
    emit(InteractionRequested(nextSeq, request));
  }

  Future<String?> _askUser(String question, List<String>? options) {
    if (_disposed) return Future.value(null);
    final id = 'ask-${++_questionCounter}';
    final completer = Completer<String?>();
    _questions[id] = completer;
    emit(
      InteractionRequested(
        nextSeq,
        QuestionRequest(
          id: id,
          title: 'The agent has a question',
          questions: [
            Question(
              prompt: question,
              options: [
                for (final option in options ?? const <String>[])
                  QuestionOption(option),
              ],
            ),
          ],
        ),
      ),
    );
    return completer.future;
  }

  void _dismissQuestions() {
    if (_questions.isEmpty) return;
    final ids = _questions.keys.toList();
    for (final id in ids) {
      final completer = _questions.remove(id);
      if (completer != null && !completer.isCompleted) completer.complete(null);
      if (!_disposed) emit(InteractionResolved(nextSeq, id));
    }
  }

  // --- Tool call presentation ------------------------------------------------

  ChatItem _toolItem(
    String name,
    Map<String, dynamic> input,
    ToolStatus status, {
    String? output,
    String? callId,
    DateTime? startedAt,
  }) {
    final target = _toolTarget(name, input);
    if (name == 'Bash' || name == 'Shell') {
      return TerminalItem(
        command: '${input['command'] ?? ''}',
        description: _stringOrNull(input['description']),
        output: output ?? '',
        status: switch (status) {
          ToolStatus.running => CommandStatus.running,
          ToolStatus.succeeded => CommandStatus.succeeded,
          ToolStatus.failed || ToolStatus.denied => CommandStatus.failed,
        },
        background: input['run_in_background'] == true,
        startedAt: startedAt,
      );
    }
    final kind = _toolKind(name);
    final path = _inputPath(name, input);
    final headerPath = kind == ToolKind.read ||
            kind == ToolKind.edit ||
            kind == ToolKind.listDir
        ? _baseName(target)
        : target;
    return ToolCallItem(
      kind: kind,
      target: headerPath,
      path: path,
      detail: switch ((name, input['offset'], input['limit'])) {
        ('Read', final int offset, final int limit) =>
          'L$offset-${offset + limit}',
        _ => null,
      },
      label: switch (_mcpLabel(name)) {
        final label? => label,
        null => kind == ToolKind.other && name.isNotEmpty ? name : null,
      },
      status: status,
      output: output,
      tool: name,
      callId: callId,
      input: input,
    );
  }

  static ToolKind _toolKind(String name) {
    if (name.startsWith('mcp__')) return ToolKind.mcp;
    return switch (name) {
      'Read' => ToolKind.read,
      'Write' ||
      'Edit' ||
      'MultiEdit' ||
      'PreciseEdit' ||
      'NotebookEdit' => ToolKind.edit,
      'Glob' => ToolKind.search,
      'Grep' => ToolKind.grep,
      'Bash' || 'BashOutput' || 'KillShell' => ToolKind.command,
      'WebFetch' || 'WebSearch' => ToolKind.web,
      'Task' => ToolKind.agent,
      'TodoWrite' => ToolKind.todo,
      'AskUserQuestion' => ToolKind.question,
      _ => ToolKind.other,
    };
  }

  static String? _mcpLabel(String name) {
    if (!name.startsWith('mcp__')) return null;
    final parts = name.split('__');
    if (parts.length < 3) return name;
    return '${parts[1]} · ${parts.sublist(2).join('__')}';
  }

  static String _toolTarget(String name, Map<String, dynamic> input) {
    String value(String key) => '${input[key] ?? ''}'.trim();
    if (name.startsWith('mcp__')) return _summaryOfInput(input);
    return switch (name) {
      'Bash' || 'Shell' => value('command'),
      'Read' ||
      'Write' ||
      'Edit' ||
      'MultiEdit' ||
      'PreciseEdit' ||
      'NotebookEdit' =>
        value('file_path').isNotEmpty
            ? value('file_path')
            : value('notebook_path'),
      'Glob' || 'Grep' => value('pattern'),
      'WebFetch' => value('url'),
      'WebSearch' => value('query'),
      'Task' =>
        value('description').isNotEmpty ? value('description') : value('prompt'),
      'Skill' => value('name'),
      'AskUserQuestion' => value('question'),
      'TodoWrite' => 'todos',
      'BashOutput' || 'KillShell' => value('task_id'),
      _ => value('description').isNotEmpty
          ? value('description')
          : _summaryOfInput(input),
    };
  }

  static String? _inputPath(String name, Map<String, dynamic> input) {
    return switch (name) {
      'Read' ||
      'Write' ||
      'Edit' ||
      'MultiEdit' ||
      'PreciseEdit' => _stringOrNull(input['file_path']),
      'NotebookEdit' => _stringOrNull(input['notebook_path']),
      _ => null,
    };
  }

  static String _summaryOfInput(Map<String, dynamic> input) {
    if (input.isEmpty) return '';
    final parts = <String>[];
    for (final entry in input.entries) {
      final value = entry.value;
      if (value == null) continue;
      final text = '$value'.trim();
      if (text.isEmpty) continue;
      parts.add(
        '${entry.key}: ${text.length > 60 ? '${text.substring(0, 60)}…' : text}',
      );
      if (parts.length >= 2) break;
    }
    return parts.join(', ');
  }

  static String _baseName(String path) {
    final parts = path.split(RegExp(r'[/\\]')).where((p) => p.isNotEmpty).toList();
    return parts.isEmpty ? path : parts.last;
  }

  static String? _stringOrNull(Object? value) {
    if (value is! String) return null;
    final text = value.trim();
    return text.isEmpty ? null : text;
  }

  static Map<String, dynamic> _mapOf(Object? raw) {
    if (raw is Map) return raw.cast<String, dynamic>();
    return const <String, dynamic>{};
  }

  static bool _isDenied(String content) =>
      content.contains('权限被拒绝') ||
      content.contains('用户拒绝了该操作') ||
      content.contains('用户拒绝') ||
      content.contains('权限被拒绝');

  static String _approvalTitle(String tool, String target) {
    final name = _baseName(target);
    return switch (tool) {
      'Bash' || 'Shell' => 'Run this command?',
      'Edit' || 'MultiEdit' || 'PreciseEdit' => 'Edit ${name.isEmpty ? 'this file' : name}?',
      'Write' => 'Write ${name.isEmpty ? 'this file' : name}?',
      'WebFetch' => 'Fetch ${target.isEmpty ? 'this page' : target}?',
      _ => 'Use $tool?',
    };
  }

  static String? _alwaysAllowLabel(String tool, String target) {
    if (tool.isEmpty) return null;
    if (tool == 'Bash' || tool == 'Shell') {
      final first = target
          .trim()
          .split(RegExp(r'\s+'))
          .firstWhere((word) => word.isNotEmpty, orElse: () => '');
      if (first.isNotEmpty) return 'Always allow $tool($first *)';
    }
    return 'Always allow $tool';
  }

  static ApprovalPreview? _approvalPreview(
    String tool,
    Map<String, dynamic> input,
  ) {
    switch (tool) {
      case 'Bash' || 'Shell':
        return CommandPreview(
          '${input['command'] ?? ''}',
          description: _stringOrNull(input['description']),
        );
      case 'Edit':
        return DiffPreview(
          '${input['file_path'] ?? ''}',
          _diffLines(
            '${input['old_string'] ?? ''}',
            '${input['new_string'] ?? ''}',
          ),
        );
      case 'MultiEdit':
        final edits = input['edits'];
        return DiffPreview('${input['file_path'] ?? ''}', [
          if (edits is List)
            for (final edit in edits)
              if (edit is Map)
                ..._diffLines(
                  '${edit['old_string'] ?? ''}',
                  '${edit['new_string'] ?? ''}',
                ),
        ]);
      case 'Write':
        final content = '${input['content'] ?? ''}'.split('\n');
        return DiffPreview('${input['file_path'] ?? ''}', [
          for (final (i, line) in content.take(200).indexed)
            DiffLine(DiffLineType.added, i + 1, line),
        ]);
      default:
        if (input.isEmpty) return null;
        return TextPreview(const JsonEncoder.withIndent('  ').convert(input));
    }
  }

  static List<DiffLine> _diffLines(String before, String after) => [
    if (before.isNotEmpty)
      for (final (i, line) in before.split('\n').indexed)
        DiffLine(DiffLineType.removed, i + 1, line),
    if (after.isNotEmpty)
      for (final (i, line) in after.split('\n').indexed)
        DiffLine(DiffLineType.added, i + 1, line),
  ];

  // --- Resume history --------------------------------------------------------

  Future<List<(String, ChatItem)>> _historyFromEvents(
    List<engine.AgentEvent> events,
  ) async {
    final items = <(String, ChatItem)>[];
    final toolIndex = <String, int>{};
    final toolStates = <String, _ToolState>{};
    for (final event in events) {
      final data = event.data;
      switch (event.type) {
        case engine.EventTypes.userMessage:
          final images = <ImageAttachment>[];
          final rawImages = data['images'];
          if (rawImages is List) {
            for (final raw in rawImages) {
              if (raw is! Map) continue;
              final encoded = raw['data'];
              if (encoded is! String || encoded.isEmpty) continue;
              final media = raw['media_type'];
              try {
                images.add(
                  ImageAttachment(
                    bytes: base64Decode(encoded),
                    mediaType: media is String && media.isNotEmpty
                        ? media
                        : 'image/png',
                  ),
                );
              } on FormatException {
                // Skip an image that was stored truncated.
              }
            }
          }
          items.add((
            'h-${event.seq}',
            UserMessageItem(
              text: '${data['text'] ?? ''}',
              images: images,
              sentAt: event.at,
            ),
          ));
        case engine.EventTypes.assistantMessage:
          final blocks = data['blocks'];
          if (blocks is! List) continue;
          var blockIndex = 0;
          for (final raw in blocks) {
            if (raw is! Map) continue;
            blockIndex++;
            switch (raw['type']) {
              case 'thinking':
                final text = '${raw['thinking'] ?? ''}';
                if (text.trim().isNotEmpty) {
                  items.add((
                    'h-${event.seq}-thinking-$blockIndex',
                    ThinkingItem(
                      text: text,
                      tokens: engine.estimateTokens(text),
                      seconds: 0,
                    ),
                  ));
                }
              case 'text':
                final text = '${raw['text'] ?? ''}';
                if (text.trim().isNotEmpty) {
                  items.add((
                    'h-${event.seq}-text-$blockIndex',
                    AssistantTextItem(text, at: event.at),
                  ));
                }
            }
          }
        case engine.EventTypes.toolCall:
          final callId = '${data['id'] ?? ''}';
          final name = '${data['name'] ?? ''}';
          if (callId.isEmpty || name.isEmpty) continue;
          final input = _mapOf(data['input']);
          final state = _ToolState(
            itemId: 'h-tool-${event.seq}',
            name: name,
            input: input,
            startedAt: event.at,
          );
          toolStates[callId] = state;
          toolIndex[callId] = items.length;
          items.add((
            state.itemId,
            _toolItem(
              name,
              input,
              ToolStatus.running,
              callId: callId,
              startedAt: event.at,
            ),
          ));
        case engine.EventTypes.toolResult:
          final callId = '${data['id'] ?? ''}';
          final index = toolIndex[callId];
          final state = toolStates[callId];
          if (index == null || state == null) continue;
          final content = '${data['content'] ?? ''}';
          final isError = data['isError'] == true;
          final status = !isError
              ? ToolStatus.succeeded
              : (_isDenied(content) ? ToolStatus.denied : ToolStatus.failed);
          items[index] = (
            state.itemId,
            _toolItem(
              state.name,
              state.input,
              status,
              output: content,
              callId: callId,
              startedAt: state.startedAt,
            ),
          );
        case engine.EventTypes.contextCompacted:
          items.add((
            'h-${event.seq}',
            const NoticeItem(
              NoticeKind.compaction,
              'Conversation compacted',
              compaction: CompactionNote(auto: true),
            ),
          ));
        case engine.EventTypes.error:
          final message = '${data['message'] ?? ''}'.trim();
          if (message.isNotEmpty) {
            items.add((
              'h-${event.seq}',
              NoticeItem(NoticeKind.error, message),
            ));
          }
      }
    }
    return items;
  }
}

class _ToolState {
  const _ToolState({
    required this.itemId,
    required this.name,
    required this.input,
    required this.startedAt,
  });

  final String itemId;
  final String name;
  final Map<String, dynamic> input;
  final DateTime startedAt;
}

/// A [ModelSetting] over the engine's thinking levels.
class _EngineEffortSetting implements ModelSetting {
  _EngineEffortSetting(this._kernel);

  final OneTEngineKernel _kernel;

  static const _options = [
    KernelOption('off', 'Off', Icons.psychology_outlined, 'No extended thinking'),
    KernelOption('low', 'Low', Icons.psychology_outlined, 'Light thinking for simple queries'),
    KernelOption('medium', 'Medium', Icons.psychology_outlined, 'Moderate thinking (default)'),
    KernelOption('high', 'High', Icons.psychology_outlined, 'Deep thinking for complex work'),
    KernelOption('max', 'Max', Icons.psychology_outlined, 'Largest thinking budget'),
  ];

  @override
  List<KernelOption> optionsFor(String model) => _options;

  @override
  String? get selected => _kernel._thinkingLabel;

  @override
  String? selectedFor(String model) => _kernel._thinkingLabel;

  @override
  void select(String model, String id) {
    final level = engine.ThinkingLevel.tryParse(id);
    if (level == null) return;
    _kernel._selectThinking(level);
  }

  @override
  bool get toggle => false;
}
