part of 'onboarding_screen.dart';

class _OnboardingFooter extends StatelessWidget {
  const _OnboardingFooter({
    required this.step,
    required this.submitting,
    required this.onBack,
    required this.onNext,
    required this.onFinish,
  });

  final int step;
  final bool submitting;
  final VoidCallback onBack;
  final VoidCallback onNext;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Wrap(
      alignment: WrapAlignment.end,
      spacing: t.space2,
      runSpacing: t.space2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (step > 0)
          AppButton(
            key: const Key('onboarding-back'),
            label: tr('gui.onboarding.back'),
            variant: AppButtonVariant.ghost,
            onPressed: onBack,
          ),
        if (step < 2)
          AppButton(
            key: const Key('onboarding-next'),
            label: tr('gui.onboarding.next'),
            onPressed: onNext,
          )
        else
          AppButton(
            key: const Key('onboarding-finish'),
            label: tr('gui.onboarding.finish'),
            loading: submitting,
            onPressed: onFinish,
          ),
      ],
    );
  }
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({required this.label, required this.field, this.error});

  final String label;
  final Widget field;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: TextStyle(
            color: t.text,
            fontSize: t.textCode,
            fontWeight: t.weightMedium,
            height: t.leadingNormal,
          ),
        ),
        SizedBox(height: 6),
        field,
        if (error != null) ...[
          SizedBox(height: t.space2),
          _FieldError(message: error!),
        ],
      ],
    );
  }
}

/// 提供方单选行：r8 行底、选中 `rowSelected` + 左 2px primary 竖条、无卡片。
class _ProviderRow extends StatelessWidget {
  const _ProviderRow({
    super.key,
    required this.name,
    required this.description,
    required this.selected,
    required this.autofocus,
    required this.focusNode,
    required this.onTap,
    required this.onKeyEvent,
  });

  final String name;
  final String description;
  final bool selected;
  final bool autofocus;
  final FocusNode focusNode;
  final VoidCallback onTap;
  final KeyEventResult Function(FocusNode node, KeyEvent event) onKeyEvent;

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent) {
      final key = event.logicalKey;
      if (key == LogicalKeyboardKey.enter ||
          key == LogicalKeyboardKey.numpadEnter ||
          key == LogicalKeyboardKey.space) {
        onTap();
        return KeyEventResult.handled;
      }
    }
    return onKeyEvent(node, event);
  }

  Widget _bar(AppTokens t) {
    return Positioned(
      left: 0,
      top: 8,
      bottom: 8,
      width: 2,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: t.primary,
          borderRadius: BorderRadius.circular(1),
        ),
      ),
    );
  }

  Widget _rowContent(AppTokens t) {
    return Row(
      children: [
        Icon(
          selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
          size: t.iconSm,
          color: selected ? t.primary : t.textMuted,
        ),
        SizedBox(width: t.space3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                name,
                style: TextStyle(
                  color: t.text,
                  fontSize: t.textMd,
                  fontWeight: t.weightSemibold,
                  height: t.leadingTight,
                ),
              ),
              SizedBox(height: 2),
              Text(
                description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: t.textMeta,
                  height: t.lineHeightMeta / t.textMeta,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _surface(AppTokens t, BorderRadius radius) {
    return Ink(
      decoration: BoxDecoration(
        color: selected ? t.rowSelected : t.transparent,
        borderRadius: radius,
      ),
      child: Stack(
        children: [
          if (selected) _bar(t),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: t.space3, vertical: 6),
              child: _rowContent(t),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final radius = BorderRadius.circular(kDialogRowRadius);
    return Semantics(
      container: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: '$name — $description',
      excludeSemantics: true,
      onTap: onTap,
      child: Focus(
        focusNode: focusNode,
        autofocus: autofocus,
        onKeyEvent: _handleKey,
        child: FocusRing(
          borderRadius: radius,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              canRequestFocus: false,
              excludeFromSemantics: true,
              borderRadius: radius,
              hoverColor: t.rowHover,
              splashFactory: NoSplash.splashFactory,
              focusColor: t.transparent,
              child: _surface(t, radius),
            ),
          ),
        ),
      ),
    );
  }
}

class _FieldError extends StatelessWidget {
  const _FieldError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, size: t.iconSm, color: t.dangerText),
          SizedBox(width: t.space1),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: t.dangerText,
                fontSize: t.textXs,
                height: t.leadingNormal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KeyVisibilityToggle extends StatelessWidget {
  const _KeyVisibilityToggle({
    required this.label,
    required this.obscure,
    required this.onPressed,
  });

  final String label;
  final bool obscure;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onPressed,
      child: Tooltip(
        message: label,
        child: IconButton(
          key: const Key('onboarding-key-toggle'),
          onPressed: onPressed,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 40, height: 40),
          iconSize: 18,
          color: t.textMuted,
          icon: Icon(
            obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
            size: 18,
          ),
        ),
      ),
    );
  }
}

class _DetectedRow extends StatelessWidget {
  const _DetectedRow({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: 2, child: ColoredBox(color: t.success)),
          SizedBox(width: t.space3),
          Padding(
            padding: EdgeInsets.symmetric(vertical: t.space1),
            child: Icon(
              Icons.check_circle_outline,
              size: t.iconSm,
              color: t.successText,
            ),
          ),
          SizedBox(width: t.space2),
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: t.space1),
              child: Text(
                message,
                style: TextStyle(
                  color: t.successText,
                  fontSize: t.textCode,
                  height: t.leadingNormal,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
