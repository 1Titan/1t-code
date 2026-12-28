import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/shared.dart';
import '../../theme/theme.dart';
import '_dialog_common.dart';

/// 统一弹窗外壳：raised 浮层、r20、shadowLg（高对比 2px 边）、简洁头部、右对齐按钮。
class DialogShell extends StatefulWidget {
  /// 创建弹窗外壳。
  const DialogShell({
    super.key,
    required this.title,
    this.message,
    this.icon,
    this.iconTone = BadgeTone.neutral,
    this.trailing,
    this.headerAction,
    this.child,
    this.actions = const [],
    this.footerLeading,
    this.maxWidth = 560,
    this.scrollable = true,
    this.onEscape,
  });

  /// 弹窗标题（同时作为路由语义标签）。
  final String title;

  /// 可选说明文案（一行 meta 12 muted）。
  final String? message;

  /// 可选头部内联图标（20px 线性图标，无圆形衬底）。
  final IconData? icon;

  /// 图标语气。
  final BadgeTone iconTone;

  /// 标题行右侧槽位（如队列序号）。
  final Widget? trailing;

  /// 标题行最右操作（如复制按钮）。
  final Widget? headerAction;

  /// 主体内容；[scrollable] 为 true 时包在滚动区内。
  final Widget? child;

  /// 底部操作按钮（从左到右，整体右对齐）。
  final List<Widget> actions;

  /// 底部左侧提示（如 Esc 拒绝）。
  final Widget? footerLeading;

  /// 浮层最大宽度。
  final double maxWidth;

  /// 主体是否自动套滚动区。
  final bool scrollable;

  /// Esc 自定义处理（如拒绝/取消并回调）；为空时默认关闭弹窗。
  final VoidCallback? onEscape;

  @override
  State<DialogShell> createState() => _DialogShellState();
}

class _DialogShellState extends State<DialogShell> {
  final FocusScopeNode _scope = FocusScopeNode(
    debugLabel: 'DialogShell',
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

  Widget _icon(AppTokens t) {
    final colors = dialogToneColors(t, widget.iconTone);
    return ExcludeSemantics(
      child: Padding(
        padding: EdgeInsets.only(top: t.space1),
        child: Icon(widget.icon, size: t.iconMd, color: colors.fg),
      ),
    );
  }

  TextStyle _titleStyle(AppTokens t) => TextStyle(
    color: t.text,
    fontFamily: AppTokens.fontText.first,
    fontFamilyFallback: AppTokens.fontText.sublist(1),
    fontSize: t.textTitle,
    fontWeight: t.weightSemibold,
    height: t.lineHeightTitle / t.textTitle,
    fontFeatures: AppTokens.tabularFeatures,
  );

  TextStyle _messageStyle(AppTokens t) => TextStyle(
    color: t.textMuted,
    fontFamily: AppTokens.fontText.first,
    fontFamilyFallback: AppTokens.fontText.sublist(1),
    fontSize: t.textMeta,
    height: t.lineHeightMeta / t.textMeta,
  );

  Widget _header(AppTokens t) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.icon != null) ...[_icon(t), SizedBox(width: t.space2)],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(widget.title, style: _titleStyle(t)),
              ),
              if (widget.message != null) ...[
                SizedBox(height: t.space1),
                Text(
                  widget.message!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: _messageStyle(t),
                ),
              ],
            ],
          ),
        ),
        if (widget.trailing != null) ...[
          SizedBox(width: t.space2),
          widget.trailing!,
        ],
        if (widget.headerAction != null) ...[
          SizedBox(width: t.space2),
          widget.headerAction!,
        ],
      ],
    );
  }

  Widget _footer(AppTokens t) {
    final buttons = Wrap(
      alignment: WrapAlignment.end,
      spacing: t.space2,
      runSpacing: t.space2,
      children: widget.actions,
    );
    final leading = widget.footerLeading;
    if (leading == null) return buttons;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: leading),
        SizedBox(width: t.space2),
        Flexible(child: buttons),
      ],
    );
  }

  Widget _card(AppTokens t) {
    final highContrast = MediaQuery.highContrastOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.surfaceRaised,
        borderRadius: BorderRadius.circular(t.radiusXl),
        border: highContrast
            ? Border.all(color: t.borderOverlay, width: 2)
            : null,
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
              Flexible(
                child: widget.scrollable
                    ? SingleChildScrollView(child: widget.child)
                    : widget.child!,
              ),
            ],
            if (widget.actions.isNotEmpty || widget.footerLeading != null) ...[
              SizedBox(height: t.space5),
              _footer(t),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape):
            widget.onEscape ?? _close,
      },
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
              backgroundColor: t.transparent,
              surfaceTintColor: t.transparent,
              shadowColor: t.transparent,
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
