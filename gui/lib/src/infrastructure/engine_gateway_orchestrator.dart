part of 'engine_gateway.dart';

/// 把根包子代理映射为 GUI 卡片视图（状态、活动、耗时与错误均按事件推导）。
AgentCardView agentCardFrom(OrchestratorAgent agent, {required int nowMs}) {
  final status = _agentStatus(agent);
  final startedAt = agent.startedAtMs;
  var duration = agent.durationMs;
  if (duration == null && startedAt != null && _isActive(status)) {
    duration = nowMs > startedAt ? nowMs - startedAt : 0;
  }
  final error = _firstLine(agent.error ?? '');
  return AgentCardView(
    agentId: agent.id,
    index: agent.index,
    name: agent.name,
    role: agent.role,
    status: status,
    durationMs: duration,
    startedAtMs: startedAt,
    activity: _agentActivity(agent),
    files: List<String>.unmodifiable(agent.files),
    taskPromptPreview: _prefixRunes(agent.taskPrompt, 220),
    errorMessage: error.isEmpty ? null : error,
  );
}

bool _isActive(AgentStatus status) =>
    status == AgentStatus.working || status == AgentStatus.waitingPermission;

AgentStatus _agentStatus(OrchestratorAgent agent) => switch (agent.status) {
  OrchestratorAgentStatus.pending => AgentStatus.queued,
  OrchestratorAgentStatus.running =>
    _hasPendingPermission(agent.events)
        ? AgentStatus.waitingPermission
        : AgentStatus.working,
  OrchestratorAgentStatus.done => AgentStatus.done,
  OrchestratorAgentStatus.error => AgentStatus.error,
  OrchestratorAgentStatus.cancelled => AgentStatus.cancelled,
};

bool _hasPendingPermission(List<AgentEvent> events) {
  final pending = <String>{};
  for (final event in events) {
    final id = event.data['id']?.toString() ?? '';
    if (event.type == EventTypes.permissionRequested) pending.add(id);
    if (event.type == EventTypes.permissionDecided) pending.remove(id);
  }
  return pending.isNotEmpty;
}

AgentActivity _agentActivity(OrchestratorAgent agent) {
  switch (agent.status) {
    case OrchestratorAgentStatus.pending:
      return AgentActivity(kicker: _t('gui.orch.status.queued'), detail: '');
    case OrchestratorAgentStatus.done:
      return AgentActivity(kicker: _t('gui.orch.status.done'), detail: '');
    case OrchestratorAgentStatus.error:
      return AgentActivity(
        kicker: _t('gui.orch.status.error_prefix'),
        detail: _firstLine(agent.error ?? ''),
      );
    case OrchestratorAgentStatus.cancelled:
      return AgentActivity(kicker: _t('gui.orch.status.cancelled'), detail: '');
    case OrchestratorAgentStatus.running:
      break;
  }
  final decided = <String>{};
  for (final event in agent.events.reversed) {
    final id = event.data['id']?.toString() ?? '';
    if (event.type == EventTypes.permissionDecided) {
      decided.add(id);
      continue;
    }
    if (event.type == EventTypes.permissionRequested) {
      if (!decided.contains(id)) return _permissionActivity(event);
      continue;
    }
    final activity = _eventActivity(event);
    if (activity != null) return activity;
  }
  return AgentActivity(kicker: _t('gui.orch.activity.running'), detail: '');
}

AgentActivity _permissionActivity(AgentEvent event) {
  final tool = event.data['tool']?.toString() ?? '';
  final target = event.data['target']?.toString() ?? '';
  return AgentActivity(
    kicker: _t('gui.orch.status.waiting_permission'),
    detail: target.isEmpty ? tool : '$tool → $target',
    activeTool: tool.isEmpty ? null : tool,
  );
}

AgentActivity? _eventActivity(AgentEvent event) {
  switch (event.type) {
    case EventTypes.toolCall:
      final name = event.data['name']?.toString() ?? '';
      final input =
          (event.data['input'] as Map?)?.cast<String, dynamic>() ??
          const <String, dynamic>{};
      return AgentActivity(
        kicker: _t('gui.orch.activity.running'),
        detail: '$name(${toolSummary(name, input)})',
        activeTool: name.isEmpty ? null : name,
      );
    case EventTypes.toolResult:
      final name = event.data['name']?.toString() ?? '';
      final failed = event.data['isError'] == true;
      return AgentActivity(
        kicker: _t(
          failed
              ? 'gui.orch.activity.tool_failed'
              : 'gui.orch.activity.tool_done',
        ),
        detail: name,
      );
    case EventTypes.thinkingDelta:
      return AgentActivity(
        kicker: _t('gui.orch.activity.thinking'),
        detail: '',
      );
    case EventTypes.assistantDelta:
      return AgentActivity(
        kicker: _t('gui.orch.activity.generating'),
        detail: '',
      );
    case EventTypes.assistantMessage:
      return AgentActivity(
        kicker: _t('gui.orch.activity.organizing'),
        detail: '',
      );
    case EventTypes.userMessage:
      return AgentActivity(
        kicker: _t('gui.orch.activity.reading_task'),
        detail: '',
      );
    default:
      return null;
  }
}

String _prefixRunes(String text, int maxRunes) {
  final runes = text.runes;
  if (runes.length <= maxRunes) return text;
  return String.fromCharCodes(runes.take(maxRunes));
}

final class _OneTOrchestratorBinding implements OrchestratorBinding {
  _OneTOrchestratorBinding(this._engine, this._manager, this._translate) {
    _subscription = _manager.updates.listen((_) {
      if (!_updates.isClosed) _updates.add(null);
    });
  }

  final Engine _engine;
  final OrchestratorManager _manager;
  final String Function(String key, {Map<String, String>? vars}) _translate;
  final StreamController<void> _updates = StreamController<void>.broadcast(
    sync: true,
  );
  StreamSubscription<void>? _subscription;
  bool _exited = false;
  bool _released = false;

  @override
  Stream<void> get updates => _updates.stream;

  @override
  OrchestratorView get snapshot {
    if (_exited) return const OrchestratorView();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final cards = [
      for (final agent in _manager.agents) agentCardFrom(agent, nowMs: nowMs),
    ];
    return OrchestratorView(
      active: true,
      wish: _manager.wish,
      permissionMode: permissionModeOptionFrom(_engine.state.mode),
      agents: cards,
      batchSummary: _batchSummary(cards),
    );
  }

  String? _batchSummary(List<AgentCardView> cards) {
    if (cards.isEmpty) return null;
    const terminal = {
      AgentStatus.done,
      AgentStatus.error,
      AgentStatus.cancelled,
    };
    if (!cards.every((card) => terminal.contains(card.status))) return null;
    int count(AgentStatus status) =>
        cards.where((card) => card.status == status).length;
    return _translate(
      'gui.orch.batch.summary',
      vars: {
        'done': '${count(AgentStatus.done)}',
        'failed': '${count(AgentStatus.error)}',
        'cancelled': '${count(AgentStatus.cancelled)}',
      },
    );
  }

  @override
  void setWish(String wish) {
    _manager.setWish(wish);
    _engine.setExtraSystemPrompt(_manager.systemPrompt);
  }

  @override
  Future<void> exit() async {
    if (_exited) return;
    _exited = true;
    _detachEngine();
    await _release();
  }

  @override
  Future<void> dispose() async {
    _exited = true;
    _detachEngine();
    await _release();
  }

  void _detachEngine() {
    _engine.options.tools.unregister('DispatchTasks');
    _engine.setExtraSystemPrompt(null);
  }

  Future<void> _release() async {
    if (_released) return;
    _released = true;
    await _subscription?.cancel();
    _subscription = null;
    await _manager.dispose();
    if (!_updates.isClosed) await _updates.close();
  }
}
