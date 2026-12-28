part of 'app_shell.dart';

extension _ShellLayout on _AppShellState {
  String _sessionTitle() {
    final fromItems = sessionTitleFromItems(_chat.items);
    if (fromItems != null) return fromItems;
    final activeId = _app.sessions.activeSessionId ?? _chat.sessionId;
    if (activeId != null) {
      for (final session in _app.sessions.items) {
        if (session.sessionId == activeId && session.title.trim().isNotEmpty) {
          return session.title.trim();
        }
      }
    }
    return tr('gui.shell.untitledChat');
  }

  String _subtitle() {
    final cwd = sidebarShortPath(_app.cwd);
    final provider = _chat.snapshot.provider.trim();
    final model = _chat.model?.trim() ?? '';
    final tail = provider.isNotEmpty ? provider : model;
    return tail.isEmpty ? cwd : '$cwd · $tail';
  }

  RunState _runState() {
    if (!_chat.isRunning) return RunState.idle;
    final items = _chat.items;
    if (items.isNotEmpty) {
      final last = items.last;
      if (last is ToolItem && last.status == ToolStatus.running) {
        return RunState.tool;
      }
      if (last is ThinkingItem && last.isStreaming) return RunState.thinking;
    }
    return RunState.running;
  }

  List<AgentChip> _agentChips() {
    final view = _app.orchestrator.view;
    if (!view.active) return const [];
    return [
      for (var i = 0; i < view.agents.length; i++)
        AgentChip(
          id: view.agents[i].agentId,
          number: i + 1,
          status: view.agents[i].status,
          selected: view.agents[i].isSelected,
          name: view.agents[i].name,
        ),
    ];
  }

  Widget _mainColumn(AppTokens t, {required bool showSidebarToggle}) {
    final chat = _chat;
    return Focus(
      key: const Key('main-content'),
      focusNode: _mainFocus,
      skipTraversal: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FocusTraversalOrder(
            order: const NumericFocusOrder(2),
            child: _topBar(showSidebarToggle: showSidebarToggle),
          ),
          if (chat.partialFailures.isNotEmpty) _failureBanner(t),
          _connectionLine(t, chat.connectionStatus),
          Expanded(
            child: FocusTraversalOrder(
              order: const NumericFocusOrder(3),
              child: ChatView(controller: chat, onSuggestion: _applySuggestion),
            ),
          ),
          if (chat.isCompacting) _compactingStatus(t),
          FocusTraversalOrder(
            order: const NumericFocusOrder(4),
            child: _composer(),
          ),
        ],
      ),
    );
  }

  Widget _topBar({required bool showSidebarToggle}) {
    final chat = _chat;
    return TopBar(
      title: _sessionTitle(),
      subtitle: _subtitle(),
      modelLabel: chat.model ?? tr('gui.stats.model'),
      permissionMode: chat.mode,
      thinkingLevel: chat.thinkingLevel,
      runState: _runState(),
      showSidebarToggle: showSidebarToggle,
      inspectorCollapsed: _app.inspectorCollapsed,
      agents: _agentChips(),
      selectedAgentId: _app.orchestrator.selectedAgentId,
      onSelectAgent: _app.orchestrator.selectAgent,
      onToggleSidebar: _toggleSidebar,
      onToggleInspector: _toggleInspector,
      onStop: () => unawaited(_requestStop()),
      onSelectModel: () => _request(ChatDialogKind.modelPicker),
      onSelectMode: () => _request(ChatDialogKind.modeMenu),
      onSelectThinking: () => _request(ChatDialogKind.thinkingSelector),
    );
  }

  Widget _failureBanner(AppTokens t) {
    return Padding(
      padding: EdgeInsets.fromLTRB(t.space6, t.space2, t.space6, 0),
      child: PartialFailureBanner(
        items: _chat.partialFailures,
        onRetry: _app.retryBootstrap,
        onDismiss: _dismissAllFailures,
      ),
    );
  }

  Widget _connectionLine(AppTokens t, String? connection) {
    if (connection == null || connection.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(t.space6, t.space2, t.space6, 0),
      child: Text(
        connection,
        key: const Key('connection-status-line'),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: t.textMuted,
          fontSize: t.textMeta,
          height: t.lineHeightXs / t.textMeta,
        ),
      ),
    );
  }

  Widget _compactingStatus(AppTokens t) {
    return Padding(
      padding: EdgeInsets.fromLTRB(t.space6, 0, t.space6, t.space1),
      child: Text(
        tr('gui.chat.compacted'),
        key: const Key('compacting-status'),
        style: TextStyle(color: t.textMuted, fontSize: t.textMeta),
      ),
    );
  }

  Widget _composer() {
    final chat = _chat;
    return ComposerBar(
      chat: chat,
      textController: _composerText,
      disabled: !chat.isAttached,
      onOpenPalette: _openPalette,
    );
  }

  Widget _expandedLayout(AppTokens t, double width) {
    final inspectorWidth = math.min(
      width * _inspectorWidthRatio,
      _inspectorMaxWidth,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!_app.sidebarCollapsed)
          FocusTraversalOrder(
            order: const NumericFocusOrder(1),
            child: SizedBox(
              width: _sidebarWidth,
              child: _sidebar(SidebarMode.expanded),
            ),
          ),
        Expanded(child: _mainColumn(t, showSidebarToggle: false)),
        if (!_app.inspectorCollapsed)
          FocusTraversalOrder(
            order: const NumericFocusOrder(5),
            child: SizedBox(
              width: inspectorWidth,
              child: InspectorPanel(
                controller: _app,
                onCollapse: _toggleInspector,
              ),
            ),
          ),
      ],
    );
  }

  Widget _mediumLayout(AppTokens t) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FocusTraversalOrder(
          order: const NumericFocusOrder(1),
          child: SizedBox(
            width: t.space12 + t.space6,
            child: _sidebar(SidebarMode.rail),
          ),
        ),
        Expanded(child: _mainColumn(t, showSidebarToggle: true)),
      ],
    );
  }

  Widget _compactLayout(AppTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: _mainColumn(t, showSidebarToggle: true)),
        FocusTraversalOrder(
          order: const NumericFocusOrder(1),
          child: _sidebar(SidebarMode.bar),
        ),
      ],
    );
  }

  Widget _layout(AppTokens t, _ShellSize size, double width) {
    if (size == _ShellSize.expanded) return _expandedLayout(t, width);
    if (size == _ShellSize.medium) return _mediumLayout(t);
    return _compactLayout(t);
  }
}
