part of 'chat_controller.dart';

extension _ChatEventHandling on ChatController {
  Future<void> _runAction(
    Future<void> Function() action,
    String fallbackKey,
  ) async {
    final binding = _binding;
    if (binding == null) {
      _lastCommandError = fallbackKey;
      _notifyNow();
      return;
    }
    try {
      await action();
      _lastCommandError = null;
    } on Object catch (error) {
      _lastCommandError = _readableError(error, fallbackKey);
    }
    _notifyNow();
  }

  Future<void> _startOrchestrator(String wish) async {
    _lastCommandError = null;
    try {
      await _host.startOrchestrator(wish);
    } on Object catch (error) {
      _lastCommandError = _readableError(error, 'gui.shared.error.unknown');
    }
    _notifyNow();
  }

  void _attachWishIfNeeded(String text) {
    final orch = _orchestrator;
    if (orch == null) return;
    if (!orch.view.active || orch.view.wish.trim().isNotEmpty) return;
    orch.setWish(text);
  }

  String _readableError(Object error, String fallbackKey) {
    if (error is GatewayException && error.message.isNotEmpty) {
      return error.message;
    }
    return fallbackKey;
  }

  void _onEvent(EngineEventView event) {
    _transcript.apply(event);
    _applyEventFlags(event);
    final binding = _binding;
    if (binding != null) _baseSnapshot = binding.snapshot;
    _handleEventSideEffects(event);
    _scheduleNotify();
  }

  void _handleEventSideEffects(EngineEventView event) {
    switch (event.type) {
      case EngineEventTypes.permissionRequested:
        _enqueuePermission(event);
        break;
      case EngineEventTypes.permissionDecided:
        _removePermission(event.data['id'] as String? ?? '');
        break;
      case EngineEventTypes.cancelled:
      case EngineEventTypes.error:
      case EngineEventTypes.turnCompleted:
        _permissionQueue.clear();
        _settleQuestions();
        break;
    }
  }

  void _enqueuePermission(EngineEventView event) {
    final data = event.data;
    final id = data['id'] as String? ?? '';
    if (id.isEmpty) return;
    if (_permissionQueue.any((item) => item.id == id)) return;
    _permissionQueue.add(
      PermissionRequestView(
        id: id,
        tool: data['tool'] as String? ?? '',
        target: data['target'] as String? ?? '',
        reason: data['reason'] as String? ?? '',
        risk: _parseRisk(data['risk']),
        input: _asMap(data['input']),
        modelNote: data['modelNote'] as String?,
      ),
    );
  }

  void _removePermission(String id) {
    if (id.isEmpty) return;
    _permissionQueue.removeWhere((item) => item.id == id);
  }

  void _settleQuestions() {
    for (final completer in _questionCompleters.values) {
      if (!completer.isCompleted) completer.complete(null);
    }
    _questionCompleters.clear();
    _questionQueue.clear();
  }

  void _resetEventFlags() {
    _hasMode = false;
    _hasThinking = false;
    _hasModel = false;
    _hasTodos = false;
    _hasTurnCompleted = false;
  }

  void _applyEventFlags(EngineEventView event) {
    switch (event.type) {
      case EngineEventTypes.modeChanged:
        _hasMode = true;
        break;
      case EngineEventTypes.thinkingLevelChanged:
        _hasThinking = true;
        break;
      case EngineEventTypes.modelChanged:
        _hasModel = true;
        break;
      case EngineEventTypes.todoUpdated:
        _hasTodos = true;
        break;
      case EngineEventTypes.turnCompleted:
        _hasTurnCompleted = true;
        break;
    }
  }

  void _scanHistoryFlags(Iterable<EngineEventView> events) {
    for (final event in events) {
      _applyEventFlags(event);
    }
  }

  void _cancelSubscription() {
    _subscription?.cancel();
    _subscription = null;
  }

  RiskLevel _parseRisk(Object? raw) {
    for (final level in RiskLevel.values) {
      if (level.name == raw) return level;
    }
    return RiskLevel.medium;
  }

  Map<String, dynamic> _asMap(Object? raw) {
    if (raw is Map) return raw.cast<String, dynamic>();
    return const <String, dynamic>{};
  }
}
