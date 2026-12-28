part of 'engine_gateway.dart';

final class _OneTEngineBinding implements EngineBinding {
  _OneTEngineBinding(
    this._bundle,
    this._cwd,
    this._skillCommands,
    this._translate,
  );

  final AppBundle _bundle;
  final String _cwd;
  final String Function(String key, {Map<String, String>? vars}) _translate;
  final StreamController<EngineEventView> _events =
      StreamController<EngineEventView>.broadcast(sync: true);
  final TranscriptModel _transcript = TranscriptModel();
  Map<String, SkillCommand> _skillCommands;
  StreamSubscription<AgentEvent>? _subscription;
  List<EngineEventView> _history = const [];
  _OneTOrchestratorBinding? _orchestrator;
  bool _disposed = false;

  Engine get _engine => _bundle.engine;

  bool get isDisposed => _disposed;

  int get _toolCalls => _transcript.items
      .whereType<ToolItem>()
      .where((item) => item.status != ToolStatus.running)
      .length;

  Future<void> initialize() async {
    final raw = await _bundle.store.loadEvents();
    _history = List<EngineEventView>.unmodifiable([
      for (final event in raw) eventViewFromAgentEvent(event),
    ]);
    _transcript.replay(_history);
    if (_disposed) return;
    _subscription = _engine.events.listen(_onEngineEvent);
  }

  void _onEngineEvent(AgentEvent event) {
    final view = eventViewFromAgentEvent(event);
    _transcript.apply(view);
    if (!_events.isClosed) _events.add(view);
  }

  @override
  String get sessionId => _bundle.store.sessionId;

  @override
  Stream<EngineEventView> get events => _events.stream;

  @override
  EngineSessionSnapshot get snapshot => snapshotFromState(
    _engine.state,
    fallbackModel: _bundle.settings.effectiveModel,
    fallbackProvider: _engine.options.provider.name,
  );

  @override
  List<EngineEventView> get history => _history;

  @override
  Future<void> submit(String text) => _guardGateway(() => _engine.submit(text));

  @override
  void cancel() => _engine.cancel();

  @override
  void answerPermission(PermissionAnswer answer) => _engine.answerPermission(
    answer.allow,
    always: answer.always,
    id: answer.id,
  );

  @override
  Future<void> setMode(PermissionModeOption mode) =>
      _guardGateway(() => _engine.setMode(permissionModeFromOption(mode)));

  @override
  Future<void> setModel(String model) =>
      _guardGateway(() => _engine.setModel(model));

  @override
  Future<void> setThinkingLevel(ThinkingOption level) => _guardGateway(
    () => _engine.setThinkingLevel(thinkingLevelFromOption(level)),
  );

  @override
  Future<void> compact() => _guardGateway(() => _engine.compact());

  @override
  Future<String> fork({int? upToSeq}) => _guardGateway(() async {
    final forked = await _bundle.store.fork(upToSeq: upToSeq);
    return forked.sessionId;
  });

  @override
  Future<void> rewindTo(int seq) => _guardGateway(() async {
    await _bundle.store.rewindTo(seq);
  });

  @override
  Future<List<ModelOption>> listModels() => _guardGateway(
    () async =>
        _modelOptions(await listModelsForProvider(_engine.options.provider)),
  );

  @override
  Future<List<CustomCommandInfo>> customCommands() => _guardGateway(() async {
    final commands = <CustomCommandInfo>[];
    for (final name in _bundle.commands.commandNames) {
      final command = _bundle.commands.findCommand(name);
      if (command == null) continue;
      commands.add(
        CustomCommandInfo(
          name: command.name,
          description: command.description,
          isSkill: false,
        ),
      );
    }
    final skills = await discoverSkillCommands(_cwd);
    _skillCommands = skills;
    final skillNames = skills.keys.toList()..sort();
    for (final name in skillNames) {
      if (_bundle.commands.findCommand(name) != null) continue;
      final skill = skills[name]!;
      commands.add(
        CustomCommandInfo(
          name: skill.name,
          description: skill.description,
          isSkill: true,
        ),
      );
    }
    return commands;
  });

  @override
  Future<String?> expandCommand(String name, String args) =>
      _guardGateway(() async {
        final key = name.trim().replaceFirst(RegExp(r'^/+'), '');
        if (key.isEmpty) return null;
        final custom = _bundle.commands.findCommand(key);
        if (custom != null) return custom.expand(args);
        final skills = _skillCommands.containsKey(key)
            ? _skillCommands
            : await _refreshSkillCommands();
        return skills[key]?.composeMessage(args);
      });

  Future<Map<String, SkillCommand>> _refreshSkillCommands() async {
    final skills = await discoverSkillCommands(_cwd);
    _skillCommands = skills;
    return skills;
  }

  @override
  Future<InfoReport> buildInfoReport(InfoKind kind) =>
      _guardGateway(() async => _buildInfoReport(this, kind));

  @override
  Future<OrchestratorBinding?> startOrchestrator(String wish) =>
      _guardGateway(() async {
        if (_disposed) return null;
        await _orchestrator?.exit();
        final manager = OrchestratorManager(mainEngine: _engine, wish: wish);
        _engine.options.tools.register(manager.dispatchTool);
        _engine.setExtraSystemPrompt(manager.systemPrompt);
        if (!_engine.options.permissions.rules.any(
          (rule) => rule.tool == 'DispatchTasks',
        )) {
          _engine.options.permissions.addSessionAllow('DispatchTasks', '*');
        }
        final binding = _OneTOrchestratorBinding(_engine, manager, _translate);
        _orchestrator = binding;
        return binding;
      });

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    final orchestrator = _orchestrator;
    _orchestrator = null;
    await orchestrator?.dispose();
    await _subscription?.cancel();
    _subscription = null;
    await _events.close();
    await _bundle.dispose();
  }
}
