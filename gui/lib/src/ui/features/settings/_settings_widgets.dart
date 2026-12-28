part of 'settings_page.dart';

class _SegmentedControl<T> extends StatelessWidget {
  const _SegmentedControl({
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.keyOf,
    required this.onSelected,
  });

  final List<T> values;
  final T selected;
  final String Function(T) labelOf;
  final Key Function(T) keyOf;
  final ValueChanged<T> onSelected;

  Widget _segment(AppTokens t, T value, bool reduceMotion) {
    final isSelected = value == selected;
    final radius = BorderRadius.circular(t.radiusFull);
    final transparent = t.surface.withValues(alpha: 0);
    return FocusableAction(
      key: keyOf(value),
      semanticLabel: labelOf(value),
      selected: isSelected,
      borderRadius: radius,
      onTap: () => onSelected(value),
      child: ExcludeSemantics(
        child: AnimatedContainer(
          duration: reduceMotion ? Duration.zero : t.durationFast,
          curve: t.easeStandard,
          padding: EdgeInsets.symmetric(horizontal: t.space3, vertical: 3),
          decoration: BoxDecoration(
            color: isSelected ? t.surface : transparent,
            borderRadius: radius,
            border: Border.all(color: isSelected ? t.border : transparent),
          ),
          child: Text(
            labelOf(value),
            style: TextStyle(
              color: isSelected ? t.primary : t.textMuted,
              fontSize: t.textCode,
              fontWeight: isSelected ? t.weightSemibold : t.weightMedium,
              height: t.leadingCode,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: t.stepInactive,
          borderRadius: BorderRadius.circular(t.radiusFull),
        ),
        child: Wrap(
          spacing: 2,
          runSpacing: 2,
          children: [
            for (final value in values) _segment(t, value, reduceMotion),
          ],
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.label,
    required this.value,
    required this.onChanged,
    required this.switchKey,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Key switchKey;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: t.text,
              fontSize: t.textBody,
              fontWeight: t.weightMedium,
              height: t.leadingNormal,
            ),
          ),
        ),
        SizedBox(width: t.space3),
        FocusRing(
          borderRadius: BorderRadius.circular(t.radiusFull),
          child: Switch(key: switchKey, value: value, onChanged: onChanged),
        ),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      container: true,
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: t.dangerSubtle,
          borderRadius: BorderRadius.circular(_kControlRadius),
          border: Border.all(color: t.danger.withValues(alpha: 0.3)),
        ),
        child: Padding(
          padding: EdgeInsets.all(t.space3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.error_outline, size: t.iconMd, color: t.dangerText),
              SizedBox(width: t.space2),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    color: t.dangerText,
                    fontSize: t.textCode,
                    height: t.leadingCompact,
                  ),
                ),
              ),
              if (onRetry != null) ...[
                SizedBox(width: t.space2),
                AppButton(
                  label: tr('gui.shared.retry'),
                  size: AppButtonSize.small,
                  variant: AppButtonVariant.secondary,
                  onPressed: onRetry,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RadioDot extends StatelessWidget {
  const _RadioDot({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? t.primary : t.surface.withValues(alpha: 0),
        border: Border.all(color: selected ? t.primary : t.border, width: 1.5),
      ),
      alignment: Alignment.center,
      child: selected
          ? Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: t.primaryOn,
                shape: BoxShape.circle,
              ),
            )
          : null,
    );
  }
}

class _PermissionPicker extends StatelessWidget {
  const _PermissionPicker({required this.selected, required this.onSelected});

  final PermissionModeOption selected;
  final ValueChanged<PermissionModeOption> onSelected;

  Widget _optionBody(
    AppTokens t,
    PermissionModeOption option,
    String label,
    bool isSelected,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: t.space1),
          child: _RadioDot(selected: isSelected),
        ),
        SizedBox(width: t.space2),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: t.text,
                  fontSize: t.textBody,
                  fontWeight: isSelected ? t.weightSemibold : t.weightMedium,
                  height: t.leadingNormal,
                ),
              ),
              Text(
                _permissionDescription(option),
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: t.textMeta,
                  height: t.leadingCompact,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _option(AppTokens t, PermissionModeOption option, bool reduceMotion) {
    final isSelected = option == selected;
    final label = _permissionLabel(option);
    final radius = BorderRadius.circular(_kControlRadius);
    return FocusableAction(
      key: Key('settings-permission-${option.label}'),
      semanticLabel: label,
      selected: isSelected,
      borderRadius: radius,
      onTap: () => onSelected(option),
      child: ExcludeSemantics(
        child: AnimatedContainer(
          duration: reduceMotion ? Duration.zero : t.durationFast,
          curve: t.easeStandard,
          constraints: const BoxConstraints(minHeight: 44),
          padding: EdgeInsets.symmetric(
            horizontal: t.space3,
            vertical: t.space2,
          ),
          decoration: BoxDecoration(
            color: isSelected ? t.primarySubtle : t.surfaceRaised,
            borderRadius: radius,
            border: Border.all(
              color: isSelected ? t.primary : t.borderSubtle,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: _optionBody(t, option, label, isSelected),
        ),
      ),
    );
  }

  Widget _highRiskBanner(AppTokens t) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: t.space3, vertical: t.space2),
      decoration: BoxDecoration(
        color: t.dangerSubtle,
        borderRadius: BorderRadius.circular(_kControlRadius),
        border: Border.all(color: t.danger.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.warning_amber_rounded,
            size: t.iconSm,
            color: t.dangerText,
          ),
          SizedBox(width: t.space2),
          Expanded(
            child: Text(
              tr('gui.dialog.permission.risk.high'),
              style: TextStyle(
                color: t.dangerText,
                fontSize: t.textCode,
                fontWeight: t.weightSemibold,
                height: t.leadingCompact,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: t.space2,
      children: [
        for (final option in PermissionModeOption.values)
          _option(t, option, reduceMotion),
        if (selected == PermissionModeOption.bypassPermissions)
          _highRiskBanner(t),
      ],
    );
  }
}

class _ReadOnlyPaths extends StatelessWidget {
  const _ReadOnlyPaths({required this.paths});

  final List<String> paths;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (paths.isEmpty) {
      return Text(
        '—',
        style: TextStyle(color: t.textMuted, fontSize: t.textBody),
      );
    }
    final mono = TextStyle(
      color: t.text,
      fontSize: t.textMeta,
      fontFamily: AppTokens.fontMono.first,
      fontFamilyFallback: AppTokens.fontMono.skip(1).toList(),
      height: t.leadingCompact,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: t.space1,
      children: [for (final path in paths) SelectableText(path, style: mono)],
    );
  }
}
