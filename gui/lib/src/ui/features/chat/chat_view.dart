import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../application/application.dart';
import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';
import 'message_tile.dart';
import 'thinking_panel.dart';

const double _followThreshold = 48;
const double _maxContentWidth = 720;
const double _maxEmptyWidth = 560;
const double _emptyUpShift = 0.45;
const double _markerSize = 28;

const List<({String key, IconData icon})> _suggestions = [
  (key: 'gui.chat.empty.chip1', icon: Icons.account_tree_outlined),
  (key: 'gui.chat.empty.chip2', icon: Icons.bug_report_outlined),
  (key: 'gui.chat.empty.chip3', icon: Icons.history_edu_outlined),
  (key: 'gui.chat.empty.chip4', icon: Icons.science_outlined),
];

/// 对话区：滚动列表、自动贴底、跳到最新、键盘滚动与行式空状态建议。
class ChatView extends StatefulWidget {
  /// 创建对话区。
  const ChatView({
    super.key,
    required this.controller,
    this.onSuggestion,
    this.onRetry,
  });

  /// 对话控制器，提供条目、运行状态与默认重试。
  final ChatController controller;

  /// 点击空状态示例提示词时回填 composer 的回调。
  final ValueChanged<String>? onSuggestion;

  /// 自定义重试回调；为空时调用 [ChatController.retry]。
  final VoidCallback? onRetry;

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  final ScrollController _scroll = ScrollController();
  final FocusNode _focusNode = FocusNode(debugLabel: 'ChatView');
  bool _atBottom = true;
  bool _autoScrolling = false;
  bool _wasRunning = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    widget.controller.addListener(_onControllerChanged);
    _wasRunning = widget.controller.isRunning;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _atBottom && _scroll.hasClients) {
        _scrollToBottom(animate: false);
      }
    });
  }

  @override
  void didUpdateWidget(covariant ChatView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _wasRunning = widget.controller.isRunning;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _syncAtBottom() {
    if (!mounted || !_scroll.hasClients) return;
    final position = _scroll.position;
    final atBottom =
        position.maxScrollExtent - position.pixels <= _followThreshold;
    if (atBottom != _atBottom) setState(() => _atBottom = atBottom);
  }

  void _onScroll() {
    if (_autoScrolling) return;
    _syncAtBottom();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    final running = widget.controller.isRunning;
    if (_wasRunning && !running) _announce(tr('gui.chat.assistantDone'));
    _wasRunning = running;
    if (!_atBottom) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _atBottom) _scrollToBottom();
    });
  }

  void _announce(String message) {
    SemanticsService.sendAnnouncement(
      View.of(context),
      message,
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  void _scrollToBottom({bool animate = true}) {
    if (!mounted || !_scroll.hasClients) return;
    final position = _scroll.position, target = position.maxScrollExtent;
    final t = context.tokens;
    final still = MediaQuery.disableAnimationsOf(context);
    if (!animate || still || (target - position.pixels).abs() < 0.5) {
      position.jumpTo(target);
      _syncAtBottom();
      return;
    }
    _autoScrolling = true;
    _scroll
        .animateTo(target, duration: t.durationBase, curve: t.easeStandard)
        .whenComplete(() {
          _autoScrolling = false;
          _syncAtBottom();
        });
  }

  void _jumpToLatest() => _scrollToBottom(animate: true);

  void _scrollPage(double direction) {
    if (!_scroll.hasClients) return;
    final p = _scroll.position;
    final target = (p.pixels + p.viewportDimension * 0.9 * direction).clamp(
      0.0,
      p.maxScrollExtent,
    );
    if (MediaQuery.disableAnimationsOf(context)) {
      p.jumpTo(target);
      _syncAtBottom();
      return;
    }
    final t = context.tokens;
    p.animateTo(target, duration: t.durationBase, curve: t.easeStandard);
  }

  void _scrollToTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _syncAtBottom();
  }

  Map<ShortcutActivator, VoidCallback> _shortcuts() => {
    const SingleActivator(LogicalKeyboardKey.pageDown): () => _scrollPage(1),
    const SingleActivator(LogicalKeyboardKey.pageUp): () => _scrollPage(-1),
    const SingleActivator(LogicalKeyboardKey.home): _scrollToTop,
    const SingleActivator(LogicalKeyboardKey.end): () =>
        _scrollToBottom(animate: false),
    const SingleActivator(LogicalKeyboardKey.home, control: true): _scrollToTop,
    const SingleActivator(LogicalKeyboardKey.end, control: true): () =>
        _scrollToBottom(animate: false),
  };

  double _gapFor(TranscriptItem item) => switch (item) {
    UserItem() || AssistantItem() => 28,
    ToolItem() || ThinkingItem() => 8,
    InfoItem() => 12,
    ErrorItem() => 16,
  };

  Widget _buildItem(BuildContext context, TranscriptItem item) {
    if (item is ThinkingItem) return ThinkingPanel(item: item);
    if (item is ToolItem) return ToolCard(item: item);
    return MessageTile(
      item: item,
      isRunning: widget.controller.isRunning,
      onRetry: widget.onRetry ?? widget.controller.retry,
    );
  }

  Widget _buildList(BuildContext context, List<TranscriptItem> items) {
    return ListView.builder(
      key: const Key('chat-list'),
      controller: _scroll,
      padding: EdgeInsets.all(context.tokens.space6),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return Center(
          key: ValueKey(item.key),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxContentWidth),
            child: Padding(
              padding: EdgeInsets.only(bottom: _gapFor(item)),
              child: _buildItem(context, item),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final items = widget.controller.items;
        if (items.isEmpty) {
          return _EmptyState(onSuggestion: widget.onSuggestion);
        }
        return Stack(
          children: [
            Positioned.fill(
              child: SelectionArea(child: _buildList(context, items)),
            ),
            if (!_atBottom)
              Positioned(
                left: context.tokens.space4,
                right: context.tokens.space4,
                bottom: context.tokens.space4,
                child: Center(
                  child: AppButton(
                    key: const Key('chat-jump-to-latest'),
                    label: tr('gui.chat.jumpToLatest'),
                    icon: Icons.arrow_downward,
                    variant: AppButtonVariant.secondary,
                    size: AppButtonSize.small,
                    onPressed: _jumpToLatest,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: tr('gui.chat.transcriptLabel'),
      child: CallbackShortcuts(
        bindings: _shortcuts(),
        child: Focus(
          key: const Key('chat-view-focus'),
          focusNode: _focusNode,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: _focusNode.requestFocus,
            child: _buildBody(context),
          ),
        ),
      ),
    );
  }
}

class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({
    required this.label,
    required this.icon,
    required this.onTap,
    super.key,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return FocusableAction(
      onTap: onTap,
      semanticLabel: label,
      borderRadius: BorderRadius.circular(t.radiusSm),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: t.space10),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: t.space3),
          child: Row(
            children: [
              Icon(icon, size: t.iconSm, color: t.textMuted),
              SizedBox(width: t.space3),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: t.text,
                    fontSize: t.textBody,
                    fontWeight: t.weightRegular,
                    height: t.lineHeightBody / t.textBody,
                  ),
                ),
              ),
              SizedBox(width: t.space2),
              Text(
                '↵',
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: t.textMeta,
                  height: t.leadingTight,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({this.onSuggestion});

  final ValueChanged<String>? onSuggestion;

  Widget _marker(AppTokens t) {
    return Container(
      width: _markerSize,
      height: _markerSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: t.primarySubtle,
        borderRadius: BorderRadius.circular(t.radiusSm),
      ),
      child: Text(
        '1t',
        style: TextStyle(
          // 字标用更深主色（primaryActive）：浅色主题在 primarySubtle 底上
          // 对比度由 4.20 提升到 6.4:1，满足 12px 文本 4.5:1 要求。
          color: t.primaryActive,
          fontSize: t.textMeta,
          fontWeight: t.weightSemibold,
          fontFamily: AppTokens.fontMono.first,
          fontFamilyFallback: AppTokens.fallbackMono,
          height: 1,
        ),
      ),
    );
  }

  Widget _hero(AppTokens t) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _marker(t),
        SizedBox(height: t.space4),
        Text(
          tr('gui.chat.empty.title'),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: t.text,
            fontSize: 24,
            fontWeight: t.weightSemibold,
            height: 32 / 24,
            letterSpacing: -0.2,
          ),
        ),
        SizedBox(height: t.space2),
        Text(
          tr('gui.chat.empty.body'),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: t.textMuted,
            fontSize: t.textSm,
            height: t.leadingNormal,
          ),
        ),
      ],
    );
  }

  Widget _suggestionList(AppTokens t) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < _suggestions.length; i++) ...[
          if (i > 0)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: t.space3),
              child: Container(height: 1, color: t.divider),
            ),
          _SuggestionRow(
            label: tr(_suggestions[i].key),
            icon: _suggestions[i].icon,
            onTap: () => onSuggestion?.call(tr(_suggestions[i].key)),
            key: Key('chat-suggestion-${i + 1}'),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final title = tr('gui.chat.empty.title');
    return Semantics(
      container: true,
      label: title,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final availW = math.max(0.0, constraints.maxWidth - t.space12);
          final availH = math.max(0.0, constraints.maxHeight - t.space12);
          final width = math.min(availW, _maxEmptyWidth);
          return SingleChildScrollView(
            padding: EdgeInsets.all(t.space6),
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: availW, minHeight: availH),
              child: Align(
                alignment: const Alignment(0, -_emptyUpShift),
                child: SizedBox(
                  width: width,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _hero(t),
                      SizedBox(height: t.space7),
                      _suggestionList(t),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
