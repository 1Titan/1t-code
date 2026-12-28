import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n.dart';
import '../theme/theme.dart';
import 'app_button.dart';
import 'status_badge.dart';

const _dialogMaxWidth = 560.0;
const _confirmMaxWidth = 440.0;
const _iconSlotSize = 40.0;

/// 以模态方式显示弹窗；关闭后焦点回到触发元素（元素已销毁时忽略）。
Future<T?> showAppDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) async {
  final trigger = FocusManager.instance.primaryFocus;
  final result = await showDialog<T>(
    context: context,
    barrierColor: context.tokens.overlay,
    barrierDismissible: false,
    builder: builder,
  );
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (trigger != null && trigger.context != null && trigger.canRequestFocus) {
      trigger.requestFocus();
    }
  });
  return result;
}

/// 通用弹窗外壳：遮罩卡片、图标槽位、标题与说明、Tab 焦点循环、Esc 关闭。
class AppDialog extends StatefulWidget {
  /// 创建弹窗外壳。
  const AppDialog({
    super.key,
    required this.title,
    this.message,
    this.child,
    this.actions = const [],
    this.icon,
    this.iconTone = BadgeTone.neutral,
    this.trailing,
    this.maxWidth = _dialogMaxWidth,
    this.onClose,
  });

  /// 弹窗标题（同时作为路由语义标签）。
  final String title;

  /// 可选说明文案。
  final String? message;

  /// 主体内容，超出高度时内部滚动。
  final Widget? child;

  /// 底部操作按钮行（按顺序从左到右）。
  final List<Widget> actions;

  /// 可选头部图标（40px 圆形语气衬底）。
  final IconData? icon;

  /// 头部图标语气。
  final BadgeTone iconTone;

  /// 标题行右侧插槽（队列徽章、复制按钮等）。
  final Widget? trailing;

  /// 卡片最大宽度；默认 560，确认类可传 440。
  final double maxWidth;

  /// 提供时在标题行右侧显示关闭按钮并回调。
  final VoidCallback? onClose;

  @override
  State<AppDialog> createState() => _AppDialogState();
}

class _AppDialogState extends State<AppDialog> {
  final FocusScopeNode _scope = FocusScopeNode(
    debugLabel: 'AppDialog',
    traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_scope.hasFocus) _scope.requestFocus();
    });
  }

  @override
  void dispose() {
    _scope.dispose();
    super.dispose();
  }

  void _close() {
    Navigator.of(context).maybePop();
  }

  Widget _iconSlot(AppTokens t) {
    final tone = widget.iconTone;
    return Container(
      width: _iconSlotSize,
      height: _iconSlotSize,
      decoration: BoxDecoration(
        color: StatusBadge.backgroundFor(t, tone),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Icon(
        widget.icon,
        size: 20,
        color: StatusBadge.foregroundFor(t, tone),
      ),
    );
  }

  Widget _titles(AppTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.title,
          style: TextStyle(
            color: t.text,
            fontSize: t.textTitle,
            fontWeight: t.weightSemibold,
            height: t.leadingTight,
          ),
        ),
        if (widget.message != null) ...[
          SizedBox(height: t.space1),
          Text(
            widget.message!,
            style: TextStyle(
              color: t.textMuted,
              fontSize: t.textBody,
              height: t.leadingNormal,
            ),
          ),
        ],
      ],
    );
  }

  Widget _header(AppTokens t) {
    final trailing = widget.trailing;
    final close = widget.onClose == null
        ? null
        : AppIconButton(
            icon: Icons.close,
            tooltip: tr('gui.shared.close'),
            onPressed: widget.onClose,
          );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.icon != null) ...[_iconSlot(t), SizedBox(width: t.space3)],
        Expanded(child: _titles(t)),
        if (trailing != null) ...[SizedBox(width: t.space2), trailing],
        if (close != null) ...[SizedBox(width: t.space1), close],
      ],
    );
  }

  Widget _card(AppTokens t) {
    final highContrast = MediaQuery.highContrastOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.surfaceRaised,
        borderRadius: BorderRadius.circular(t.radiusLg),
        border: Border.all(
          color: t.borderHairline,
          width: highContrast ? 2 : 1,
        ),
        boxShadow: highContrast ? null : [t.shadowLg],
      ),
      child: Padding(
        padding: EdgeInsets.all(t.space6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(t),
            if (widget.child != null) ...[
              SizedBox(height: t.space5),
              Flexible(child: SingleChildScrollView(child: widget.child)),
            ],
            if (widget.actions.isNotEmpty) ...[
              SizedBox(height: t.space5),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: t.space2,
                runSpacing: t.space2,
                children: widget.actions,
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.8;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): _close},
      child: FocusTraversalGroup(
        policy: ReadingOrderTraversalPolicy(),
        child: FocusScope(
          node: _scope,
          child: Semantics(
            scopesRoute: true,
            namesRoute: true,
            explicitChildNodes: true,
            label: widget.title,
            child: Dialog(
              backgroundColor: t.surface.withValues(alpha: 0),
              surfaceTintColor: t.surface.withValues(alpha: 0),
              shadowColor: t.surface.withValues(alpha: 0),
              elevation: 0,
              insetPadding: EdgeInsets.all(t.space6),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: widget.maxWidth,
                  maxHeight: maxHeight,
                ),
                child: _card(t),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 确认弹窗语气：破坏性操作用 [danger]，普通确认用 [primary]。
enum ConfirmTone { primary, danger }

/// 确认弹窗：标题/说明/动词确认按钮/取消按钮，默认聚焦取消，Esc 取消。
class ConfirmDialog extends StatelessWidget {
  /// 创建确认弹窗。
  const ConfirmDialog({
    super.key,
    required this.title,
    this.message,
    required this.confirmLabel,
    this.cancelLabel,
    this.tone = ConfirmTone.danger,
    required this.onConfirm,
  });

  /// 问句标题。
  final String title;

  /// 后果说明。
  final String? message;

  /// 确认按钮的动词短语文案。
  final String confirmLabel;

  /// 取消按钮文案；默认 `gui.shared.cancel`。
  final String? cancelLabel;

  /// 语气。
  final ConfirmTone tone;

  /// 确认后的回调。
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final danger = tone == ConfirmTone.danger;
    return AppDialog(
      title: title,
      message: message,
      icon: danger ? Icons.warning_amber_rounded : Icons.help_outline,
      iconTone: danger ? BadgeTone.danger : BadgeTone.info,
      maxWidth: _confirmMaxWidth,
      actions: [
        AppButton(
          label: cancelLabel ?? tr('gui.shared.cancel'),
          variant: AppButtonVariant.secondary,
          autofocus: true,
          onPressed: () => Navigator.of(context).maybePop(false),
        ),
        AppButton(
          label: confirmLabel,
          variant: danger ? AppButtonVariant.danger : AppButtonVariant.primary,
          onPressed: () {
            Navigator.of(context).maybePop(true);
            onConfirm();
          },
        ),
      ],
    );
  }
}
