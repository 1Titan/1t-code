import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';
import 'thinking_panel.dart';

const double _avatarSize = 24;
const double _assistantGap = 12;
const double _assistantMaxWidth = 660;
const double _maxBubbleWidth = 520;
const double _bubbleRadius = 14;
const double _bubbleCorner = 4;
const double _barWidth = 3;

/// 单条对话条目：用户右对齐气泡、助手无卡片正文、提示与错误行（思考/工具委托共享组件）。
class MessageTile extends StatelessWidget {
  /// 创建消息条目。
  const MessageTile({
    super.key,
    required this.item,
    this.isRunning = false,
    this.onRetry,
  });

  /// 条目数据。
  final TranscriptItem item;

  /// 当前回合是否运行中（用于禁用重试并显示 loading）。
  final bool isRunning;

  /// 错误条目的重试回调。
  final VoidCallback? onRetry;

  String _roleLabel(TranscriptItem it) {
    return switch (it) {
      UserItem() => tr('gui.chat.role.user'),
      AssistantItem() => tr('gui.chat.role.assistant'),
      InfoItem() => tr('gui.chat.role.info'),
      ErrorItem() => tr('gui.chat.role.error'),
      ThinkingItem() || ToolItem() => tr('gui.chat.transcriptLabel'),
    };
  }

  Future<void> _copy(BuildContext context, String text) async {
    final tokens = context.tokens;
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    final message = tr('gui.chat.copied');
    SemanticsService.sendAnnouncement(
      View.of(context),
      message,
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(message), duration: tokens.durationSlow * 5),
    );
  }

  Widget _copyButton(BuildContext context, String tooltip, String text) {
    final t = context.tokens;
    return IconButton(
      onPressed: () => _copy(context, text),
      tooltip: tooltip,
      iconSize: 14,
      color: t.textMuted,
      padding: EdgeInsets.zero,
      constraints: BoxConstraints(
        minWidth: t.controlSm,
        minHeight: t.controlSm,
      ),
      icon: const Icon(Icons.copy_outlined),
    );
  }

  String _timeLabel(BuildContext context, DateTime at) {
    final language = Localizations.maybeLocaleOf(context)?.languageCode ?? 'zh';
    return formatAbsoluteTime(at, language: language);
  }

  TextStyle _metaStyle(AppTokens t, {FontWeight? weight}) => TextStyle(
    color: t.textMuted,
    fontSize: t.textMeta,
    fontWeight: weight ?? t.weightRegular,
    height: t.leadingTight,
    fontFeatures: AppTokens.tabularFeatures,
  );

  Widget _attachmentBadge(AppTokens t, int count) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.attach_file, size: t.textMeta, color: t.textMuted),
        SizedBox(width: 2),
        Text(
          tr('gui.chat.attachmentCount', vars: {'count': '$count'}),
          style: _metaStyle(t),
        ),
      ],
    );
  }

  Widget _userMeta(BuildContext context, AppTokens t, UserItem item) {
    return Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: t.space2,
      runSpacing: 0,
      children: [
        if (item.images.isNotEmpty) _attachmentBadge(t, item.images.length),
        Text(_timeLabel(context, item.at), style: _metaStyle(t)),
        Text(
          tr('gui.chat.role.user'),
          style: _metaStyle(t, weight: t.weightMedium),
        ),
        _copyButton(context, tr('gui.chat.copyMessage'), item.text),
      ],
    );
  }

  Widget _userBubble(AppTokens t, UserItem item) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: t.chatUserBubble,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(_bubbleRadius),
          topRight: Radius.circular(_bubbleRadius),
          bottomLeft: Radius.circular(_bubbleRadius),
          bottomRight: Radius.circular(_bubbleCorner),
        ),
      ),
      child: Text(
        item.text,
        style: TextStyle(
          color: t.chatUserText,
          fontSize: t.textBody,
          height: t.leadingNormal,
        ),
      ),
    );
  }

  Widget _buildUser(BuildContext context, AppTokens t, UserItem item) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxBubble = math.min(
          constraints.maxWidth * 0.72,
          _maxBubbleWidth,
        );
        return Align(
          alignment: Alignment.topRight,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxBubble),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                _userMeta(context, t, item),
                const SizedBox(height: 6),
                _userBubble(t, item),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _assistantAvatar(AppTokens t) {
    return Container(
      width: _avatarSize,
      height: _avatarSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: t.primarySubtle,
        borderRadius: BorderRadius.circular(t.radiusSm),
      ),
      child: Text(
        '1t',
        style: TextStyle(
          color: t.primary,
          fontSize: 11,
          fontWeight: t.weightSemibold,
          fontFamily: AppTokens.fontMono.first,
          fontFamilyFallback: AppTokens.fallbackMono,
          height: 1,
        ),
      ),
    );
  }

  Widget _assistantHeader(
    BuildContext context,
    AppTokens t,
    AssistantItem item,
  ) {
    return Row(
      children: [
        Text('1t-code', style: _metaStyle(t, weight: t.weightSemibold)),
        if (item.isStreaming) ...[
          SizedBox(width: t.space2),
          Text(
            tr('gui.chat.streaming'),
            style: _metaStyle(
              t,
              weight: t.weightMedium,
            ).copyWith(color: t.primary),
          ),
        ],
        const Spacer(),
        _copyButton(context, tr('gui.chat.copyMessage'), item.text),
      ],
    );
  }

  Widget _buildAssistant(
    BuildContext context,
    AppTokens t,
    AssistantItem item,
  ) {
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _assistantMaxWidth),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _assistantAvatar(t),
            const SizedBox(width: _assistantGap),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _assistantHeader(context, t, item),
                  SizedBox(height: t.space2),
                  MarkdownView(
                    markdown: item.text,
                    isStreaming: item.isStreaming,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfo(AppTokens t, InfoItem item) {
    final tone = switch (item.tone) {
      InfoTone.neutral => (icon: Icons.info_outline, color: t.textMuted),
      InfoTone.info => (icon: Icons.info_outline, color: t.infoText),
      InfoTone.success => (
        icon: Icons.check_circle_outline,
        color: t.successText,
      ),
      InfoTone.warning => (
        icon: Icons.warning_amber_rounded,
        color: t.warningText,
      ),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(tone.icon, size: 14, color: tone.color),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                item.text,
                style: _metaStyle(
                  t,
                  weight: t.weightMedium,
                ).copyWith(color: tone.color),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _retryButton(AppTokens t, ErrorItem item) {
    if (!item.canRetry || onRetry == null) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: t.space2),
      child: AppButton(
        key: const Key('chat-error-retry'),
        label: isRunning
            ? tr('gui.chat.error.retrying')
            : tr('gui.chat.error.retry'),
        icon: Icons.refresh,
        variant: AppButtonVariant.secondary,
        size: AppButtonSize.small,
        loading: isRunning,
        onPressed: isRunning ? null : onRetry,
      ),
    );
  }

  Widget _errorText(AppTokens t, ErrorItem item) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          tr('gui.chat.error.title'),
          style: TextStyle(
            color: t.dangerText,
            fontSize: t.textBody,
            fontWeight: t.weightSemibold,
            height: t.leadingTight,
          ),
        ),
        if (item.message.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              item.message,
              style: TextStyle(
                color: t.dangerText,
                fontSize: t.textSm,
                height: t.leadingNormal,
              ),
            ),
          ),
      ],
    );
  }

  Widget _errorIcon(AppTokens t) => Padding(
    padding: const EdgeInsets.only(top: 1),
    child: Icon(Icons.error_outline, size: t.iconSm, color: t.dangerText),
  );

  Widget _buildError(AppTokens t, ErrorItem item) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: EdgeInsets.only(left: t.space3),
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: t.danger, width: _barWidth),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _errorIcon(t),
                SizedBox(width: t.space2),
                Expanded(child: _errorText(t, item)),
              ],
            ),
            _retryButton(t, item),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context, AppTokens t) {
    final it = item;
    if (it is UserItem) return _buildUser(context, t, it);
    if (it is AssistantItem) return _buildAssistant(context, t, it);
    if (it is InfoItem) return _buildInfo(t, it);
    if (it is ErrorItem) return _buildError(t, it);
    if (it is ThinkingItem) return ThinkingPanel(item: it);
    if (it is ToolItem) return ToolCard(item: it);
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      container: true,
      label: _roleLabel(item),
      child: _content(context, t),
    );
  }
}
