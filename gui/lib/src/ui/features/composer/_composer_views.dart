part of 'composer_bar.dart';

/// 输入卡片最大宽度，与 ChatView 主列保持一致。
const double _composerMaxWidth = 820;

/// 卡片内宽度低于该值（按文本缩放折算）时隐藏工具栏快捷键提示。
const double _hintMinWidth = 520;

/// 圆形发送/停止按钮视觉直径（外层再留 4px 命中区）。
const double _sendButtonSize = 36;

extension _ComposerViews on _ComposerBarState {
  Widget _buildSurface(BuildContext context) {
    final t = context.tokens;
    final items = _visibleItems();
    final error = widget.chat.lastCommandError;
    return Padding(
      padding: EdgeInsets.fromLTRB(t.space6, t.space2, t.space6, t.space3),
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

  Widget _buildCard(BuildContext context, AppTokens t, String? error) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final highContrast = MediaQuery.highContrastOf(context);
    final focused = _focusNode.hasFocus;
    return AnimatedContainer(
      key: const Key('composer-card'),
      duration: reduceMotion ? Duration.zero : t.durationFast,
      curve: t.easeStandard,
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.all(t.space3),
      decoration: BoxDecoration(
        color: t.surfaceRaised,
        borderRadius: BorderRadius.circular(t.radiusLg),
        border: Border.all(
          color: focused ? t.focusRing : t.borderHairline,
          width: focused ? t.focusRingWidth : 1,
        ),
        boxShadow: [
          if (!highContrast) t.shadowMd,
          if (focused)
            BoxShadow(
              color: t.focusRing.withValues(alpha: 0.22),
              spreadRadius: 3,
            ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (error != null) _buildError(t, error),
          _buildField(t),
          SizedBox(height: t.space2),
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
          isDense: true,
          contentPadding: EdgeInsets.zero,
          filled: false,
        ),
      ),
    );
  }

  Widget _buildToolbar(BuildContext context, AppTokens t) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final hintStyle = TextStyle(
      color: t.textMuted,
      fontSize: t.textXs,
      height: t.leadingTight,
    );
    final hint =
        '${tr('gui.composer.shortcut.send')} · '
        '${tr('gui.composer.shortcut.newline')}';
    return LayoutBuilder(
      builder: (context, constraints) {
        final showHint = constraints.maxWidth >= _hintMinWidth * scale;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: ThinkingSelector(
                  value: widget.chat.thinkingLevel,
                  onSelected: _onThinkingSelected,
                  disabled: widget.disabled,
                ),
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

  Widget _buildError(AppTokens t, String raw) {
    final message = _resolveError(raw);
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('composer-error'),
        margin: EdgeInsets.only(bottom: t.space2),
        padding: EdgeInsets.only(left: t.space2),
        decoration: BoxDecoration(
          color: t.dangerSubtle,
          borderRadius: BorderRadius.circular(t.radiusSm),
          border: Border.all(color: t.danger),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline, size: t.iconSm, color: t.dangerText),
            SizedBox(width: t.space2),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: t.space1),
                child: Text(
                  message,
                  style: TextStyle(
                    color: t.dangerText,
                    fontSize: t.textXs,
                    height: t.leadingTight,
                  ),
                ),
              ),
            ),
            IconButton(
              key: const Key('composer-error-dismiss'),
              tooltip: tr('gui.shared.close'),
              onPressed: _dismissError,
              icon: Icon(Icons.close, size: t.iconSm),
              color: t.dangerText,
              padding: EdgeInsets.zero,
              constraints: BoxConstraints(
                minWidth: t.controlSm,
                minHeight: t.controlSm,
              ),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFooterHints(AppTokens t) {
    final style = TextStyle(
      color: t.textMuted,
      fontSize: t.textXs,
      height: t.leadingTight,
    );
    final paletteText = tr('gui.composer.shortcut.palette');
    final paletteHint = Text(
      paletteText,
      key: const Key('composer-palette-hint'),
      style: style,
    );
    return Padding(
      padding: EdgeInsets.only(top: t.space2),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: t.space3,
        runSpacing: t.space1,
        children: [
          if (widget.disabled)
            paletteHint
          else
            FocusableAction(
              onTap: _openPaletteShortcut,
              semanticLabel: paletteText,
              child: paletteHint,
            ),
          Text(
            tr('gui.composer.shortcut.slash'),
            key: const Key('composer-slash-hint'),
            style: style,
          ),
        ],
      ),
    );
  }
}

/// 圆形发送/停止按钮：36px 视觉 + 4px 命中区，带焦点环与完整语义。
class _SendButton extends StatefulWidget {
  const _SendButton({
    required this.label,
    required this.icon,
    required this.iconSize,
    required this.background,
    required this.hover,
    required this.active,
    required this.foreground,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final double iconSize;
  final Color background;
  final Color hover;
  final Color active;
  final Color foreground;
  final VoidCallback? onPressed;

  @override
  State<_SendButton> createState() => _SendButtonState();
}

class _SendButtonState extends State<_SendButton> {
  bool _hovered = false;
  bool _pressed = false;

  Color _fill() {
    if (widget.onPressed == null) return widget.background;
    if (_pressed) return widget.active;
    if (_hovered) return widget.hover;
    return widget.background;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final enabled = widget.onPressed != null;
    final transparent = t.surface.withValues(alpha: 0);
    return Semantics(
      key: const Key('composer-send'),
      button: true,
      enabled: enabled,
      label: widget.label,
      onTap: widget.onPressed,
      excludeSemantics: true,
      child: FocusRing(
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: widget.onPressed,
            onHover: (value) => setState(() => _hovered = value),
            onHighlightChanged: (value) => setState(() => _pressed = value),
            customBorder: const CircleBorder(),
            excludeFromSemantics: true,
            hoverColor: transparent,
            highlightColor: transparent,
            focusColor: transparent,
            splashFactory: NoSplash.splashFactory,
            child: Padding(
              padding: EdgeInsets.all(t.space1),
              child: AnimatedContainer(
                duration: reduceMotion ? Duration.zero : t.durationFast,
                curve: t.easeStandard,
                width: _sendButtonSize,
                height: _sendButtonSize,
                decoration: BoxDecoration(
                  color: _fill(),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(
                  widget.icon,
                  size: widget.iconSize,
                  color: widget.foreground,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
