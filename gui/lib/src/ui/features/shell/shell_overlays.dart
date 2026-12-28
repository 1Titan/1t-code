import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';

/// 跳到主内容链接：默认滑出可见区域，键盘聚焦时滑入并显示为按钮。
class SkipToMainLink extends StatelessWidget {
  /// 创建跳转链接。
  const SkipToMainLink({
    super.key,
    required this.focusNode,
    required this.onPressed,
  });

  /// 链接自身的焦点节点（用于驱动显示/隐藏）。
  final FocusNode focusNode;

  /// 激活后把焦点移到主内容区。
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final focused = focusNode.hasFocus;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration = reduceMotion ? Duration.zero : t.durationFast;
    final label = tr('gui.shell.skipToMain');
    return Positioned(
      top: t.space2,
      left: t.space2,
      child: AnimatedSlide(
        offset: focused ? Offset.zero : const Offset(0, -3),
        duration: duration,
        child: AnimatedOpacity(
          opacity: focused ? 1 : 0,
          duration: duration,
          child: FocusRing(
            borderRadius: BorderRadius.circular(t.radiusMd),
            child: Material(
              color: t.primary,
              borderRadius: BorderRadius.circular(t.radiusMd),
              child: InkWell(
                key: const Key('skip-to-main'),
                focusNode: focusNode,
                onTap: onPressed,
                excludeFromSemantics: true,
                borderRadius: BorderRadius.circular(t.radiusMd),
                hoverColor: t.primaryHover,
                highlightColor: t.primaryActive,
                focusColor: t.primary.withValues(alpha: 0),
                splashFactory: NoSplash.splashFactory,
                child: Semantics(
                  button: true,
                  label: label,
                  onTap: onPressed,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: t.space3,
                      vertical: t.space2,
                    ),
                    child: ExcludeSemantics(
                      child: Text(
                        label,
                        style: TextStyle(
                          color: t.primaryOn,
                          fontSize: t.textSm,
                          fontWeight: t.weightMedium,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 抽屉覆盖层：遮罩 + 侧边面板 + Esc 关闭 + 焦点移入/循环/归还。
class ShellDrawerOverlay extends StatefulWidget {
  /// 创建抽屉覆盖层。
  const ShellDrawerOverlay({
    super.key,
    required this.alignLeft,
    required this.onClose,
    required this.child,
  });

  /// 为 true 时靠左（会话抽屉），否则靠右（检查器抽屉）。
  final bool alignLeft;

  /// 点击遮罩或按 Esc 时关闭。
  final VoidCallback onClose;

  /// 抽屉内容。
  final Widget child;

  @override
  State<ShellDrawerOverlay> createState() => _ShellDrawerOverlayState();
}

class _ShellDrawerOverlayState extends State<ShellDrawerOverlay> {
  final FocusScopeNode _scope = FocusScopeNode(
    debugLabel: 'shell-drawer',
    traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
  );
  FocusNode? _previousFocus;

  @override
  void initState() {
    super.initState();
    _previousFocus = FocusManager.instance.primaryFocus;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focusFirst();
    });
  }

  void _focusFirst() {
    for (final node in _scope.traversalDescendants) {
      if (node.canRequestFocus && !node.skipTraversal && node.context != null) {
        node.requestFocus();
        return;
      }
    }
    _scope.requestFocus();
  }

  @override
  void dispose() {
    final previous = _previousFocus;
    _previousFocus = null;
    _scope.dispose();
    if (previous != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (previous.context != null && previous.canRequestFocus) {
          previous.requestFocus();
        }
      });
    }
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      widget.onClose();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Stack(
      children: [
        Positioned.fill(
          child: ModalBarrier(
            dismissible: true,
            onDismiss: widget.onClose,
            color: t.overlay,
          ),
        ),
        Align(
          alignment: widget.alignLeft
              ? Alignment.centerLeft
              : Alignment.centerRight,
          child: FocusScope(
            node: _scope,
            onKeyEvent: _onKey,
            child: FocusTraversalGroup(
              policy: OrderedTraversalPolicy(),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: t.sidebar,
                  border: Border(
                    left: widget.alignLeft
                        ? BorderSide.none
                        : BorderSide(color: t.borderHairline),
                    right: widget.alignLeft
                        ? BorderSide(color: t.borderHairline)
                        : BorderSide.none,
                  ),
                ),
                child: Material(
                  color: t.transparent,
                  elevation: 0,
                  child: widget.child,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 模态弹层覆盖层：不可点穿的遮罩 + 居中弹窗内容。
class ShellModalOverlay extends StatelessWidget {
  /// 创建模态覆盖层。
  const ShellModalOverlay({super.key, required this.child});

  /// 弹窗内容。
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: ModalBarrier(
            dismissible: false,
            color: context.tokens.overlay,
          ),
        ),
        Positioned.fill(child: child),
      ],
    );
  }
}

/// 把任意错误转为界面可读文本：端口异常读取 `message`，其余回退通用文案。
String describeShellError(Object error) {
  try {
    final dynamic dynamicError = error;
    final Object? message = dynamicError.message;
    if (message is String && message.isNotEmpty) return message;
  } on Object {
    // 非端口异常没有 message 字段时回退到通用文案。
  }
  return 'gui.shared.error.unknown';
}
