import 'dart:async';
import 'dart:math' as math;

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
part 'app_shell_layout.dart';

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

const double _sidebarWidth = 264;
const double _inspectorMaxWidth = 320;
const double _inspectorWidthRatio = 0.30;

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
