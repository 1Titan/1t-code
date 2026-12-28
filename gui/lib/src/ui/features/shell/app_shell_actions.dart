part of 'app_shell.dart';

extension _ShellActions on _AppShellState {
  void _onChatChanged() {
    if (!mounted) return;
    final overlayOpen =
        _chat.currentPermission != null || _chat.currentQuestion != null;
    if (overlayOpen && !_chatOverlayOpen) {
      _focusBeforeOverlay = FocusManager.instance.primaryFocus;
    } else if (!overlayOpen && _chatOverlayOpen) {
      _restoreFocusAfterOverlay();
    }
    _chatOverlayOpen = overlayOpen;
    if (_chat.dialogRequest != null) _scheduleDialogCheck();
    _announceTransitions();
  }

  FocusNode? _findFocusByLabel(String label) {
    for (final node in FocusManager.instance.rootScope.descendants) {
      if (node.debugLabel == label &&
          node.context != null &&
          node.canRequestFocus) {
        return node;
      }
    }
    return null;
  }

  /// 弹层/抽屉关闭后归还焦点：优先回到触发元素，否则回退到 composer 输入框。
  void _restoreFocusAfterOverlay() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final previous = _focusBeforeOverlay;
      _focusBeforeOverlay = null;
      if (previous != null &&
          previous != _rootFocus &&
          previous != _mainFocus &&
          previous.context != null &&
          previous.canRequestFocus) {
        previous.requestFocus();
        return;
      }
      final composer = _findFocusByLabel('composer-input');
      if (composer != null) {
        composer.requestFocus();
        return;
      }
      if (_rootFocus.context != null) _rootFocus.requestFocus();
    });
  }

  void _announceTransitions() {
    final running = _chat.isRunning;
    final permissions = _chat.permissionQueue.length;
    String? message;
    if (running && !_wasRunning) {
      message = tr('gui.shared.announce.runningStarted');
    } else if (!running && _wasRunning) {
      message = tr('gui.shared.announce.runningFinished');
    } else if (permissions > _lastPermissionCount) {
      message = tr('gui.shared.announce.permissionArrived');
    }
    _wasRunning = running;
    _lastPermissionCount = permissions;
    if (message == null) return;
    SemanticsService.sendAnnouncement(
      View.of(context),
      message,
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  void _scheduleDialogCheck() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_consumeDialogRequest());
    });
  }

  Future<void> _consumeDialogRequest() async {
    if (_dialogOpening || !mounted) return;
    final request = _chat.takeDialogRequest();
    if (request == null) return;
    _dialogOpening = true;
    try {
      await showRequestedDialog(
        context: context,
        controller: _app,
        request: request,
      );
    } finally {
      _dialogOpening = false;
    }
    if (mounted && _chat.dialogRequest != null) _scheduleDialogCheck();
  }

  void _openPalette() {
    if (_modalBlocking || !mounted) return;
    _focusBeforeOverlay = FocusManager.instance.primaryFocus;
    _update(() => _paletteOpen = true);
  }

  void _closePalette() {
    if (!_paletteOpen) return;
    _update(() => _paletteOpen = false);
    _restoreFocusAfterOverlay();
  }

  void _toggleSidebar() {
    final size = _sizeFor(MediaQuery.sizeOf(context).width, context.tokens);
    if (size == _ShellSize.expanded) {
      _app.toggleSidebar();
    } else {
      final open = !_sessionsDrawerOpen;
      if (open) _focusBeforeOverlay = FocusManager.instance.primaryFocus;
      _update(() {
        _sessionsDrawerOpen = open;
        _inspectorDrawerOpen = false;
      });
      if (!open) _restoreFocusAfterOverlay();
    }
  }

  void _toggleInspector() {
    final size = _sizeFor(MediaQuery.sizeOf(context).width, context.tokens);
    if (size == _ShellSize.expanded) {
      _app.toggleInspector();
    } else {
      final open = !_inspectorDrawerOpen;
      if (open) _focusBeforeOverlay = FocusManager.instance.primaryFocus;
      _update(() {
        _inspectorDrawerOpen = open;
        _sessionsDrawerOpen = false;
      });
      if (!open) _restoreFocusAfterOverlay();
    }
  }

  void _openTodos() {
    _app.setInspectorTab(InspectorTab.todos);
    _revealInspector();
  }

  void _openStats() {
    _app.setInspectorTab(InspectorTab.stats);
    _revealInspector();
  }

  void _revealInspector() {
    final size = _sizeFor(MediaQuery.sizeOf(context).width, context.tokens);
    if (size == _ShellSize.expanded) {
      if (_app.inspectorCollapsed) _app.toggleInspector();
    } else {
      _focusBeforeOverlay = FocusManager.instance.primaryFocus;
      _update(() => _inspectorDrawerOpen = true);
    }
  }

  void _openSettings() => _app.setNav(AppNav.settings);

  void _request(ChatDialogKind kind, {InfoKind? infoKind}) {
    _chat.requestDialog(ChatDialogRequest(kind: kind, infoKind: infoKind));
  }

  void _cycleAgent() {
    final view = _app.orchestrator.view;
    if (!view.active || view.agents.isEmpty) return;
    _app.orchestrator.cycleSelection();
  }

  void _toast(String message) {
    if (!mounted) return;
    final text = message.startsWith('gui.') ? tr(message) : message;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 3)),
    );
  }

  Future<void> _requestNewSession() async {
    if (_chat.items.isNotEmpty || _chat.isRunning) {
      final ok = await showShellConfirm(
        context,
        title: tr('gui.confirm.newSession.title'),
        message: tr('gui.confirm.newSession.body'),
        confirmLabel: tr('gui.confirm.newSession.action'),
      );
      if (!ok || !mounted) return;
    }
    if (_chat.isRunning) _chat.cancel();
    _composerText.clear();
    await _app.newSession();
    if (!mounted) return;
    final error = _app.bootError;
    if (error != null) _toast(error);
  }

  Future<void> _openSession(String sessionId) async {
    if (sessionId == _chat.sessionId) return;
    if (_chat.isRunning || _composerText.text.trim().isNotEmpty) {
      final ok = await showShellConfirm(
        context,
        title: tr('gui.confirm.switchSession.title'),
        message: tr('gui.confirm.switchSession.body'),
        confirmLabel: tr('gui.confirm.switchSession.action'),
      );
      if (!ok || !mounted) return;
    }
    if (_chat.isRunning) _chat.cancel();
    _composerText.clear();
    try {
      await _app.switchSession(sessionId);
    } on Object catch (error) {
      if (mounted) _toast(describeShellError(error));
    }
  }

  Future<void> _requestStop() async {
    if (!_chat.isRunning) return;
    final ok = await showShellConfirm(
      context,
      title: tr('gui.confirm.stopRun.title'),
      confirmLabel: tr('gui.confirm.stopRun.action'),
    );
    if (ok) _chat.cancel();
  }

  void _applySuggestion(String suggestion) {
    _composerText.value = TextEditingValue(
      text: suggestion,
      selection: TextSelection.collapsed(offset: suggestion.length),
    );
  }

  void _dismissAllFailures() {
    for (final item in List<String>.of(_chat.partialFailures)) {
      _chat.dismissPartialFailure(item);
    }
  }

  Widget _sidebar(SidebarMode mode) {
    final actions = SidebarActions(
      onNewSession: () => unawaited(_requestNewSession()),
      onOpenSession: (id) => unawaited(_openSession(id)),
      onOpenSessions: () => _request(ChatDialogKind.sessionPicker),
      onOpenTodos: _openTodos,
      onOpenStats: _openStats,
      onOpenSettings: _openSettings,
      onOpenDiagnostics: () =>
          _request(ChatDialogKind.doctor, infoKind: InfoKind.doctor),
      onShowChat: () {
        if (_inspectorDrawerOpen) _update(() => _inspectorDrawerOpen = false);
      },
    );
    return SidebarNav(
      controller: _app,
      mode: mode,
      actions: actions,
      appVersion: widget.appVersion,
    );
  }

  List<Widget> _overlays(double width) {
    final chat = _chat;
    final permission = chat.currentPermission;
    final question = chat.currentQuestion;
    return [
      if (_sessionsDrawerOpen) _sessionsDrawerOverlay(width),
      if (_inspectorDrawerOpen) _inspectorDrawerOverlay(width),
      if (_paletteOpen) _paletteOverlay(),
      if (permission != null) _permissionOverlay(chat, permission),
      if (question != null) _questionOverlay(chat, question),
    ];
  }

  Widget _sessionsDrawerOverlay(double width) {
    final target = width * 0.85 > 320 ? 320.0 : width * 0.85;
    void close() {
      _update(() => _sessionsDrawerOpen = false);
      _restoreFocusAfterOverlay();
    }

    return Positioned.fill(
      child: ShellDrawerOverlay(
        alignLeft: true,
        onClose: close,
        child: SizedBox(
          width: target,
          child: SessionDrawer(
            sessions: _app.sessions,
            onOpen: (id) {
              close();
              unawaited(_openSession(id));
            },
            onNewSession: () {
              close();
              unawaited(_requestNewSession());
            },
            onClose: close,
          ),
        ),
      ),
    );
  }

  Widget _inspectorDrawerOverlay(double width) {
    final target = width * 0.9 > 320 ? 320.0 : width * 0.9;
    void close() {
      _update(() => _inspectorDrawerOpen = false);
      _restoreFocusAfterOverlay();
    }

    return Positioned.fill(
      child: ShellDrawerOverlay(
        alignLeft: false,
        onClose: close,
        child: SizedBox(
          width: target,
          child: InspectorPanel(controller: _app, onClose: close),
        ),
      ),
    );
  }

  Widget _paletteOverlay() {
    return Positioned.fill(
      child: CommandPaletteOverlay(controller: _app, onClose: _closePalette),
    );
  }

  Widget _permissionOverlay(
    ChatController chat,
    PermissionRequestView permission,
  ) {
    return Positioned.fill(
      child: ShellModalOverlay(
        child: PermissionDialog(
          request: permission,
          currentIndex: 1,
          queueLength: chat.permissionQueue.length,
          onAnswer: (id, allow, {bool always = false}) =>
              chat.answerPermission(id, allow, always: always),
        ),
      ),
    );
  }

  Widget _questionOverlay(ChatController chat, AskUserPrompt question) {
    return Positioned.fill(
      child: ShellModalOverlay(
        child: QuestionDialog(prompt: question, onAnswer: chat.answerQuestion),
      ),
    );
  }

  void _dispatch(_ShellAction action) {
    switch (action) {
      case _ShellAction.palette:
        _openPalette();
      case _ShellAction.toggleSidebar:
        _toggleSidebar();
      case _ShellAction.toggleInspector:
        _toggleInspector();
      case _ShellAction.newSession:
        unawaited(_requestNewSession());
      case _ShellAction.openSettings:
        _openSettings();
      case _ShellAction.cycleAgent:
        _cycleAgent();
      case _ShellAction.stopRun:
        unawaited(_requestStop());
    }
  }
}
