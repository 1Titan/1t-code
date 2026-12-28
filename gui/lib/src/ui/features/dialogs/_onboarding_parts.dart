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
      children: [
        if (step > 0)
          AppButton(
            key: const Key('onboarding-back'),
            label: tr('gui.onboarding.back'),
            variant: AppButtonVariant.secondary,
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
            fontSize: t.textMd,
            fontWeight: t.weightMedium,
            height: t.leadingNormal,
          ),
        ),
        SizedBox(height: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: field,
        ),
        if (error != null) ...[
          SizedBox(height: t.space1),
          _FieldError(message: error!),
        ],
      ],
    );
  }
}

class _ProviderCard extends StatelessWidget {
  const _ProviderCard({
    super.key,
    required this.name,
    required this.description,
    required this.icon,
    required this.selected,
    required this.autofocus,
    required this.focusNode,
    required this.onTap,
    required this.onKeyEvent,
  });

  final String name;
  final String description;
  final IconData icon;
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

  Widget _titleRow(AppTokens t) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: t.primarySubtle,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: t.iconSm, color: t.primary),
        ),
        SizedBox(width: t.space2),
        Expanded(
          child: Text(
            name,
            style: TextStyle(
              color: t.text,
              fontSize: t.textMd,
              fontWeight: t.weightSemibold,
              height: t.leadingNormal,
            ),
          ),
        ),
        if (selected)
          Padding(
            padding: EdgeInsets.only(left: t.space1),
            child: Icon(Icons.check_circle, size: t.iconSm, color: t.primary),
          ),
      ],
    );
  }

  Widget _card(AppTokens t, bool highContrast, BuildContext context) {
    return AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : t.durationFast,
      curve: t.easeStandard,
      constraints: const BoxConstraints(minHeight: 92),
      padding: EdgeInsets.all(t.space3),
      decoration: BoxDecoration(
        color: selected ? t.primarySubtle : t.surface,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(
          color: selected ? t.primary : t.borderSubtle,
          width: selected ? 1.5 : 1,
        ),
        boxShadow: highContrast ? null : [t.shadowSm],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _titleRow(t),
          SizedBox(height: t.space2),
          Text(
            description,
            style: TextStyle(
              color: t.textMuted,
              fontSize: t.textXs,
              height: t.leadingTight,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final highContrast = MediaQuery.highContrastOf(context);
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
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              canRequestFocus: false,
              excludeFromSemantics: true,
              borderRadius: BorderRadius.circular(t.radiusMd),
              hoverColor: t.overlayHover,
              splashFactory: NoSplash.splashFactory,
              focusColor: t.surface.withValues(alpha: 0),
              child: _card(t, highContrast, context),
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
          icon: Icon(
            obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
            size: t.iconMd,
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
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.successSubtle,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: t.success.withValues(alpha: 0.3)),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: t.space3, vertical: t.space2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.check_circle, size: t.iconSm, color: t.successText),
            SizedBox(width: t.space2),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: t.successText,
                  fontSize: t.textCode,
                  height: t.leadingTight,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
