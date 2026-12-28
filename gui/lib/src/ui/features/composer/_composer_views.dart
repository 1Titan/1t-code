part of 'composer_bar.dart';

/// 输入区最大宽度，与对话消息列（maxWidth 720）对齐。
const double _composerMaxWidth = 720;

/// 卡片内宽度低于该值（按文本缩放折算）时隐藏工具栏快捷键提示。
const double _hintMinWidth = 520;

/// 圆形发送/停止按钮视觉直径（外层再留 4px 命中区）。
const double _sendButtonSize = 36;

/// 卡片内边距：水平 12、垂直 10。
const double _cardPaddingH = 12;
const double _cardPaddingV = 10;

extension _ComposerViews on _ComposerBarState {
  Widget _buildSurface(BuildContext context) {
    final t = context.tokens;
    final items = _visibleItems();
    final error = widget.chat.lastCommandError;
    return Padding(
      padding: EdgeInsets.fromLTRB(t.space4, t.space2, t.space4, t.space3),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _composerMaxWidth),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (items != null)
                Padding(
                  padding: EdgeInsets.only(bottom: t.space2),
                  child: _buildPalette(t, items),
                ),
              _buildCard(context, t, error),
              _buildFooterHints(t),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPalette(AppTokens t, List<SlashPaletteItem> items) {
    final index = items.isEmpty ? 0 : _highlight.clamp(0, items.length - 1);
    return SlashPalette(
      items: items,
      highlightedIndex: index,
      onSelected: _selectItem,
      onHighlightChanged: _setHighlight,
    );
  }

  /// 单层容器：唯一一层边框（聚焦换 2px focusRing），无阴影叠层。
  Widget _buildCard(BuildContext context, AppTokens t, String? error) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final highContrast = MediaQuery.highContrastOf(context);
    final focused = _focusNode.hasFocus;
    final idleColor = highContrast ? t.border : t.borderHairline;
    return AnimatedContainer(
      key: const Key('composer-card'),
      duration: reduceMotion ? Duration.zero : t.durationFast,
      curve: t.easeStandard,
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.symmetric(
        horizontal: _cardPaddingH,
        vertical: _cardPaddingV,
      ),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(t.radiusLg),
        border: Border.all(
          color: focused ? t.inputBorderFocus : idleColor,
          width: focused || highContrast ? t.focusRingWidth : 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (error != null) _buildError(t, error),
          Padding(
            padding: EdgeInsets.only(bottom: t.space2),
            child: _buildField(t),
          ),
          _buildToolbar(context, t),
        ],
      ),
    );
  }

  Widget _buildField(AppTokens t) {
    final orchestratorActive = widget.chat.orchestrator?.view.active ?? false;
    final placeholderKey = orchestratorActive
        ? 'gui.composer.placeholder.orchestrator'
        : 'gui.composer.placeholder';
    final hint = widget.disabled
        ? tr('gui.composer.disabled.hint')
        : tr(placeholderKey);
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _handleKey,
      child: TextField(
        key: const Key('composer-input'),
        controller: _controller,
        focusNode: _focusNode,
        enabled: !widget.disabled,
        minLines: 1,
        maxLines: 8,
        keyboardType: TextInputType.multiline,
        textInputAction: TextInputAction.newline,
        cursorColor: t.primary,
        style: TextStyle(
          color: widget.disabled ? t.textDisabled : t.text,
          fontSize: t.textBody,
          height: t.leadingNormal,
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
            color: t.textMuted,
            fontSize: t.textBody,
            height: t.leadingNormal,
          ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          isDense: true,
          contentPadding: EdgeInsets.zero,
          filled: false,
        ),
      ),
    );
  }

  Widget _buildToolbar(BuildContext context, AppTokens t) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final hint = tr('gui.composer.shortcut.send');
    final hintStyle = TextStyle(
      color: t.textMuted,
      fontSize: t.textMicro,
      height: t.leadingMicro,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final showHint = constraints.maxWidth >= _hintMinWidth * scale;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildCommandTrigger(t),
                  SizedBox(width: t.space1),
                  Flexible(
                    child: ThinkingSelector(
                      value: widget.chat.thinkingLevel,
                      onSelected: _onThinkingSelected,
                      disabled: widget.disabled,
                    ),
                  ),
                ],
              ),
            ),
            if (showHint)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: t.space2),
                child: Text(
                  hint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: hintStyle,
                ),
              ),
            _buildActionButton(t),
          ],
        );
      },
    );
  }

  Widget _buildCommandTrigger(AppTokens t) {
    final label = tr('gui.composer.shortcut.slash');
    final enabled = !widget.disabled;
    final color = enabled ? t.textMuted : t.textDisabled;
    return _ToolbarTrigger(
      label: label,
      onTap: enabled ? _openSlashPalette : null,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.add, size: t.iconSm, color: color),
          SizedBox(width: t.space1),
          Text(
            '/',
            style: TextStyle(
              color: color,
              fontFamily: AppTokens.fontMono.first,
              fontFamilyFallback: AppTokens.fallbackMono,
              fontSize: t.textCode,
              height: t.leadingTight,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton(AppTokens t) {
    final running = widget.chat.isRunning;
    final label = tr(running ? 'gui.composer.stop' : 'gui.composer.send');
    VoidCallback? onPressed;
    if (!widget.disabled) {
      onPressed = running ? _cancel : (_canSend ? _submit : null);
    }
    final enabled = onPressed != null;
    final Color background;
    final Color hover;
    final Color active;
    final Color foreground;
    if (running) {
      background = enabled ? t.danger : t.bgDisabled;
      hover = t.dangerHover;
      active = t.dangerActive;
      foreground = enabled ? t.dangerOn : t.textDisabled;
    } else {
      background = enabled ? t.primary : t.overlayHover;
      hover = t.primaryHover;
      active = t.primaryActive;
      foreground = enabled ? t.primaryOn : t.textDisabled;
    }
    return Tooltip(
      message: label,
      child: _SendButton(
        label: label,
        icon: running ? Icons.stop_rounded : Icons.arrow_upward,
        iconSize: running ? t.iconSm : t.iconMd,
        background: background,
        hover: hover,
        active: active,
        foreground: foreground,
        onPressed: onPressed,
      ),
    );
  }

  /// 内联错误条：左侧 2px danger 竖线 + 文本 + 关闭，不套卡片。
  Widget _buildError(AppTokens t, String raw) {
    final message = _resolveError(raw);
    return Semantics(
      liveRegion: true,
      child: Padding(
        key: const Key('composer-error'),
        padding: EdgeInsets.only(bottom: t.space2),
        child: Row(
          children: [
            Container(width: 2, height: t.iconSm, color: t.danger),
            SizedBox(width: t.space2),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: t.dangerText,
                  fontSize: t.textXs,
                  height: t.leadingTight,
                ),
              ),
            ),
            SizedBox(width: t.space1),
            IconButton(
              key: const Key('composer-error-dismiss'),
              tooltip: tr('gui.shared.close'),
              onPressed: _dismissError,
              icon: Icon(Icons.close, size: t.iconSm),
              color: t.dangerText,
              padding: EdgeInsets.zero,
              constraints: BoxConstraints(
                minWidth: t.controlMd,
                minHeight: t.controlMd,
              ),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ),
    );
  }

  /// 卡片下方单行合并提示（micro 11 muted，居中）。
  Widget _buildFooterHints(AppTokens t) {
    final style = TextStyle(
      color: t.textMuted,
      fontSize: t.textMicro,
      height: t.leadingMicro,
    );
    final text = [
      tr('gui.composer.shortcut.send'),
      tr('gui.composer.shortcut.newline'),
      tr('gui.composer.shortcut.palette'),
      tr('gui.composer.shortcut.slash'),
    ].join(' · ');
    final paletteText = tr('gui.composer.shortcut.palette');
    final hint = Text(
      text,
      key: const Key('composer-palette-hint'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: style,
    );
    return Padding(
      key: const Key('composer-hints'),
      padding: EdgeInsets.only(top: t.space2),
      child: Center(
        child: widget.disabled
            ? hint
            : FocusableAction(
                onTap: _openPaletteShortcut,
                semanticLabel: paletteText,
                child: hint,
              ),
      ),
    );
  }
}
