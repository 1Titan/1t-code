import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../application/application.dart';
import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';
import '../chat/chat_view.dart';
import '../composer/composer_bar.dart';
import '../dialogs/permission_dialog.dart';
import '../dialogs/question_dialog.dart';
import '../sessions/session_drawer.dart';
import 'command_palette.dart';
import 'inspector_panel.dart';
import 'shell_dialogs.dart';
import 'shell_overlays.dart';
import 'sidebar_common.dart';
import 'sidebar_nav.dart';
import 'top_bar.dart';

part 'app_shell_actions.dart';

enum _ShellSize { compact, medium, expanded }

enum _ShellAction {
  palette,
  toggleSidebar,
  toggleInspector,
  newSession,
  openSettings,
  cycleAgent,
  stopRun,
}

class _ShellIntent extends Intent {
  const _ShellIntent(this.action);

  final _ShellAction action;
}

const Map<ShortcutActivator, Intent> _shellShortcuts = {
  SingleActivator(LogicalKeyboardKey.keyK, control: true): _ShellIntent(
    _ShellAction.palette,
  ),
  SingleActivator(LogicalKeyboardKey.keyB, control: true): _ShellIntent(
    _ShellAction.toggleSidebar,
  ),
  SingleActivator(LogicalKeyboardKey.keyB, control: true, shift: true):
      _ShellIntent(_ShellAction.toggleInspector),
  SingleActivator(LogicalKeyboardKey.keyN, control: true): _ShellIntent(
    _ShellAction.newSession,
  ),
  SingleActivator(LogicalKeyboardKey.comma, control: true): _ShellIntent(
    _ShellAction.openSettings,
  ),
  SingleActivator(LogicalKeyboardKey.keyG, control: true): _ShellIntent(
    _ShellAction.cycleAgent,
  ),
  SingleActivator(LogicalKeyboardKey.period, control: true): _ShellIntent(
    _ShellAction.stopRun,
  ),
};

const double _sidebarWidth = 272;
const double _inspectorWidth = 320;

/// 应用外壳：三档尺寸布局、全局快捷键、弹层挂载与部分失败横幅。
class AppShell extends StatefulWidget {
  /// 创建应用外壳。
  const AppShell({
    super.key,
    required this.controller,
    this.appVersion = '0.3.0',
  });

  /// 应用控制器。
  final AppController controller;

  /// 侧栏品牌行显示的版本号。
  final String appVersion;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final FocusNode _rootFocus = FocusNode(
    debugLabel: 'shell-root',
    skipTraversal: true,
  );
  final FocusNode _mainFocus = FocusNode(
    debugLabel: 'main-content',
    skipTraversal: true,
  );
  final FocusNode _skipFocus = FocusNode(debugLabel: 'skip-to-main');
  final TextEditingController _composerText = TextEditingController();
  ShortcutRegistry? _registry;
  ShortcutRegistryEntry? _entry;
  FocusNode? _focusBeforeOverlay;
  bool _paletteOpen = false;
  bool _sessionsDrawerOpen = false;
  bool _inspectorDrawerOpen = false;
  bool _dialogOpening = false;
  bool _wasRunning = false;
  bool _chatOverlayOpen = false;
  int _lastPermissionCount = 0;

  AppController get _app => widget.controller;

  ChatController get _chat => _app.chat;

  @override
  void initState() {
    super.initState();
    _chat.addListener(_onChatChanged);
    _skipFocus.addListener(_onSkipFocusChanged);
    _wasRunning = _chat.isRunning;
    _lastPermissionCount = _chat.permissionQueue.length;
    _chatOverlayOpen =
        _chat.currentPermission != null || _chat.currentQuestion != null;
    _scheduleDialogCheck();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final focus = FocusManager.instance.primaryFocus;
      if (focus == null || focus.debugLabel == '_ModalScopeState') {
        _rootFocus.requestFocus();
      }
    });
  }

  @override
  void didUpdateWidget(covariant AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.chat.removeListener(_onChatChanged);
      widget.controller.chat.addListener(_onChatChanged);
      _wasRunning = widget.controller.chat.isRunning;
      _lastPermissionCount = widget.controller.chat.permissionQueue.length;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final registry = ShortcutRegistry.maybeOf(context);
    if (!identical(registry, _registry)) {
      _entry?.dispose();
      _registry = registry;
      _entry = registry?.addAll(_shellShortcuts);
    }
  }

  @override
  void dispose() {
    _entry?.dispose();
    _entry = null;
    _chat.removeListener(_onChatChanged);
    _skipFocus.removeListener(_onSkipFocusChanged);
    _skipFocus.dispose();
    _mainFocus.dispose();
    _rootFocus.dispose();
    _composerText.dispose();
    super.dispose();
  }

  void _onSkipFocusChanged() {
    if (mounted) setState(() {});
  }

  void _update(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  _ShellSize _sizeFor(double width, AppTokens t) {
    if (width < t.breakpointSm) return _ShellSize.compact;
    if (width < t.breakpointLg) return _ShellSize.medium;
    return _ShellSize.expanded;
  }

  bool get _backgroundFocusBlocked =>
      _paletteOpen ||
      _sessionsDrawerOpen ||
      _inspectorDrawerOpen ||
      _chat.currentPermission != null ||
      _chat.currentQuestion != null;

  bool get _modalBlocking => _backgroundFocusBlocked;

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

  Widget _layout(AppTokens t, _ShellSize size, double width) {
    if (size == _ShellSize.expanded) {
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
                width: _inspectorWidth,
                child: InspectorPanel(
                  controller: _app,
                  onCollapse: _toggleInspector,
                ),
              ),
            ),
        ],
      );
    }
    if (size == _ShellSize.medium) {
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

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ListenableBuilder(
      listenable: Listenable.merge([
        _app,
        _chat,
        _app.sessions,
        _app.orchestrator,
      ]),
      builder: (context, _) {
        final blocked = _backgroundFocusBlocked;
        return Scaffold(
          backgroundColor: t.canvas,
          body: Shortcuts(
            shortcuts: _shellShortcuts,
            child: Actions(
              actions: <Type, Action<Intent>>{
                _ShellIntent: CallbackAction<_ShellIntent>(
                  onInvoke: (intent) {
                    _dispatch(intent.action);
                    return null;
                  },
                ),
              },
              child: Focus(
                focusNode: _rootFocus,
                autofocus: true,
                debugLabel: 'shell-root',
                skipTraversal: true,
                child: FocusTraversalGroup(
                  policy: OrderedTraversalPolicy(),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final size = _sizeFor(constraints.maxWidth, t);
                      return Stack(
                        children: [
                          Positioned.fill(
                            child: ExcludeFocus(
                              excluding: blocked,
                              child: _layout(t, size, constraints.maxWidth),
                            ),
                          ),
                          ExcludeFocus(
                            excluding: blocked,
                            child: FocusTraversalOrder(
                              order: const NumericFocusOrder(0),
                              child: SkipToMainLink(
                                focusNode: _skipFocus,
                                onPressed: () => _mainFocus.requestFocus(),
                              ),
                            ),
                          ),
                          ..._overlays(constraints.maxWidth),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
