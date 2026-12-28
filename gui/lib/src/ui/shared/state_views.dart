import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../l10n.dart';
import '../theme/theme.dart';
import 'app_button.dart';
import 'focus_ring.dart';

const _skeletonFractions = [0.9, 0.7, 0.55, 0.8, 0.6];
const _heroDiameter = 56.0;
const _heroIconSize = 26.0;
const _emptyMaxWidth = 340.0;
const _bannerRadius = 10.0;

TextStyle _titleStyle(AppTokens t) => TextStyle(
  color: t.text,
  fontSize: t.textTitle,
  fontWeight: t.weightSemibold,
  height: t.leadingTight,
);

TextStyle _bodyStyle(AppTokens t, Color color) =>
    TextStyle(color: color, fontSize: t.textBody, height: t.leadingNormal);

TextStyle _bannerTextStyle(AppTokens t, {FontWeight? weight}) => TextStyle(
  color: t.warningText,
  fontSize: t.textCode,
  fontWeight: weight ?? t.weightSemibold,
  height: t.leadingCompact,
);

Widget _heroIcon(IconData icon, Color background, Color foreground) {
  return Container(
    width: _heroDiameter,
    height: _heroDiameter,
    decoration: BoxDecoration(color: background, shape: BoxShape.circle),
    alignment: Alignment.center,
    child: Icon(icon, size: _heroIconSize, color: foreground),
  );
}

/// 加载态：延迟 [delay] 后才显示，骨架条在减少动画时保持静态。
class LoadingState extends StatefulWidget {
  /// 创建加载态。
  const LoadingState({
    super.key,
    this.label,
    this.delay = const Duration(milliseconds: 300),
    this.skeleton = true,
    this.lines = 3,
  });

  /// 屏幕阅读器与可见标签；默认 `gui.shared.loading`。
  final String? label;

  /// 延迟显示时长，避免短暂加载闪烁。
  final Duration delay;

  /// 是否显示骨架条；为 false 时显示 spinner + 文案。
  final bool skeleton;

  /// 骨架条行数。
  final int lines;

  @override
  State<LoadingState> createState() => _LoadingStateState();
}

class _LoadingStateState extends State<LoadingState>
    with SingleTickerProviderStateMixin {
  Timer? _timer;
  bool _visible = false;
  AnimationController? _pulse;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.delay, () {
      if (!mounted) return;
      setState(() => _visible = true);
      _syncPulse();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();
  }

  void _syncPulse() {
    final animate =
        _visible && widget.skeleton && !MediaQuery.disableAnimationsOf(context);
    if (animate && _pulse == null) {
      _pulse = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1200),
      )..repeat(reverse: true);
      setState(() {});
    } else if (!animate && _pulse != null) {
      _pulse!.dispose();
      _pulse = null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulse?.dispose();
    super.dispose();
  }

  Widget _skeletonBars(AppTokens t) {
    final bars = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < widget.lines; i++) ...[
          if (i > 0) SizedBox(height: t.space3),
          Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: _skeletonFractions[i % _skeletonFractions.length],
              child: Container(
                height: t.space3,
                decoration: BoxDecoration(
                  color: t.overlayHover,
                  borderRadius: BorderRadius.circular(t.radiusSm),
                ),
              ),
            ),
          ),
        ],
      ],
    );
    final pulse = _pulse;
    if (pulse == null) return bars;
    return FadeTransition(
      key: const Key('skeleton-shimmer'),
      opacity: Tween<double>(
        begin: 0.45,
        end: 1,
      ).animate(CurvedAnimation(parent: pulse, curve: t.easeStandard)),
      child: bars,
    );
  }

  Widget _spinner(AppTokens t, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: t.iconMd,
          height: t.iconMd,
          child: CircularProgressIndicator(strokeWidth: 2, color: t.primary),
        ),
        SizedBox(width: t.space2),
        Text(text, style: _bodyStyle(t, t.textMuted)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    final t = context.tokens;
    final text = widget.label ?? tr('gui.shared.loading');
    return Semantics(
      container: true,
      liveRegion: true,
      label: text,
      child: Padding(
        padding: EdgeInsets.all(t.space2),
        child: widget.skeleton ? _skeletonBars(t) : _spinner(t, text),
      ),
    );
  }
}

/// 空状态：56px 圆形图标衬底 + 标题 + 说明 + 主/次操作。
class EmptyState extends StatelessWidget {
  /// 创建空状态视图。
  const EmptyState({
    super.key,
    this.icon,
    required this.title,
    this.body,
    this.primaryAction,
    this.secondaryAction,
  });

  /// 顶部图标。
  final IconData? icon;

  /// 标题。
  final String title;

  /// 说明文字。
  final String? body;

  /// 主操作按钮。
  final Widget? primaryAction;

  /// 次操作按钮。
  final Widget? secondaryAction;

  Widget _header(AppTokens t) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          _heroIcon(icon!, t.primarySubtle, t.primary),
          SizedBox(height: t.space3),
        ],
        Text(title, textAlign: TextAlign.center, style: _titleStyle(t)),
        if (body != null) ...[
          SizedBox(height: 6),
          Text(
            body!,
            textAlign: TextAlign.center,
            style: _bodyStyle(t, t.textMuted),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final actions = <Widget>[?primaryAction, ?secondaryAction];
    return Semantics(
      container: true,
      label: title,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _emptyMaxWidth),
          child: Padding(
            padding: EdgeInsets.all(t.space6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _header(t),
                if (actions.isNotEmpty) ...[
                  SizedBox(height: t.space4),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: t.space2,
                    runSpacing: t.space2,
                    children: actions,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 错误状态：圆形危险图标 + 标题 + 三要素说明 + 可选详情与重试/次操作。
class ErrorState extends StatelessWidget {
  /// 创建错误状态视图。
  const ErrorState({
    super.key,
    required this.title,
    required this.message,
    this.detail,
    this.onRetry,
    this.secondaryAction,
  });

  /// 错误标题。
  final String title;

  /// 面向用户的说明（发生了什么 + 原因 + 下一步）。
  final String message;

  /// 可选脱敏详情。
  final String? detail;

  /// 重试回调。
  final VoidCallback? onRetry;

  /// 次要操作。
  final Widget? secondaryAction;

  Widget _detailBox(AppTokens t) {
    return Container(
      padding: EdgeInsets.all(t.space3),
      decoration: BoxDecoration(
        color: t.codeBackground,
        borderRadius: BorderRadius.circular(t.radiusSm),
        border: Border.all(color: t.codeBorder),
      ),
      child: SelectableText(
        detail!,
        style: TextStyle(
          color: t.textMuted,
          fontSize: t.textCode,
          fontFamily: AppTokens.fontMono.first,
          fontFamilyFallback: AppTokens.fontMono.skip(1).toList(),
          height: t.leadingCode,
        ),
      ),
    );
  }

  Widget _actions(AppTokens t) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: t.space2,
      runSpacing: t.space2,
      children: [
        if (onRetry != null)
          AppButton(
            label: tr('gui.shared.retry'),
            icon: Icons.refresh,
            variant: AppButtonVariant.secondary,
            onPressed: onRetry,
          ),
        ?secondaryAction,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final hasActions = onRetry != null || secondaryAction != null;
    return Semantics(
      container: true,
      liveRegion: true,
      label: title,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _emptyMaxWidth),
          child: Padding(
            padding: EdgeInsets.all(t.space6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _heroIcon(Icons.error_outline, t.dangerSubtle, t.dangerText),
                SizedBox(height: t.space3),
                Text(title, textAlign: TextAlign.center, style: _titleStyle(t)),
                SizedBox(height: 6),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: _bodyStyle(t, t.textMuted),
                ),
                if (detail != null) ...[
                  SizedBox(height: t.space3),
                  _detailBox(t),
                ],
                if (hasActions) ...[SizedBox(height: t.space4), _actions(t)],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 部分失败横幅：汇总未阻断主流程的问题，支持重试与关闭。
class PartialFailureBanner extends StatelessWidget {
  /// 创建部分失败横幅。
  const PartialFailureBanner({
    super.key,
    required this.items,
    this.onRetry,
    this.onDismiss,
  });

  /// 失败项描述列表。
  final List<String> items;

  /// 重试回调。
  final VoidCallback? onRetry;

  /// 关闭回调。
  final VoidCallback? onDismiss;

  Widget _actions(AppTokens t) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onRetry != null)
          FocusableAction(
            onTap: onRetry,
            semanticLabel: tr('gui.shared.retry'),
            child: ExcludeSemantics(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: t.space2,
                  vertical: t.space1,
                ),
                child: Text(tr('gui.shared.retry'), style: _bannerTextStyle(t)),
              ),
            ),
          ),
        if (onDismiss != null)
          AppIconButton(
            icon: Icons.close,
            tooltip: tr('gui.shared.close'),
            color: t.warningText,
            iconSize: t.iconSm,
            onPressed: onDismiss,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: t.space3, vertical: t.space2),
        decoration: BoxDecoration(
          color: t.warningSubtle,
          borderRadius: BorderRadius.circular(_bannerRadius),
          border: Border.all(color: t.warning.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            Icon(
              Icons.warning_amber_rounded,
              size: t.iconSm,
              color: t.warningText,
            ),
            SizedBox(width: t.space2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final item in items)
                    Text(
                      item,
                      style: _bannerTextStyle(t, weight: t.weightMedium),
                    ),
                ],
              ),
            ),
            _actions(t),
          ],
        ),
      ),
    );
  }
}
