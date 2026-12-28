part of 'model_picker_dialog.dart';

class _ModelRow extends StatelessWidget {
  const _ModelRow({
    super.key,
    required this.option,
    required this.highlighted,
    required this.current,
    required this.enabled,
    required this.onTap,
    required this.onFocus,
  });

  final ModelOption option;
  final bool highlighted;
  final bool current;
  final bool enabled;
  final VoidCallback onTap;
  final VoidCallback onFocus;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final currentLabel = tr('gui.shared.current');
    final label = current ? '${option.label} · $currentLabel' : option.label;
    return Semantics(
      container: true,
      selected: highlighted,
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      onTap: enabled ? onTap : null,
      child: FocusRing(
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: enabled ? onTap : null,
            onFocusChange: (hasFocus) {
              if (hasFocus) onFocus();
            },
            excludeFromSemantics: true,
            borderRadius: BorderRadius.circular(10),
            hoverColor: t.overlayHover,
            splashFactory: NoSplash.splashFactory,
            focusColor: t.surface.withValues(alpha: 0),
            child: _decorated(t, context, currentLabel),
          ),
        ),
      ),
    );
  }

  Widget _row(AppTokens t, String currentLabel) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 20,
          decoration: BoxDecoration(
            color: highlighted ? t.primary : t.primary.withValues(alpha: 0),
            borderRadius: BorderRadius.circular(t.radiusFull),
          ),
        ),
        SizedBox(width: t.space2),
        Expanded(
          child: Text(
            option.label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.text,
              fontSize: t.textMd,
              fontWeight: highlighted ? t.weightSemibold : t.weightMedium,
              height: t.leadingNormal,
            ),
          ),
        ),
        if (current) ...[
          SizedBox(width: t.space2),
          StatusBadge(
            label: currentLabel,
            tone: BadgeTone.info,
            icon: Icons.check,
          ),
        ],
      ],
    );
  }

  Widget _decorated(AppTokens t, BuildContext context, String currentLabel) {
    final bg = highlighted || current
        ? t.primarySubtle
        : t.surface.withValues(alpha: 0);
    return AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : t.durationFast,
      curve: t.easeStandard,
      constraints: const BoxConstraints(minHeight: 44),
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: EdgeInsets.only(left: t.space2, right: t.space3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: _row(t, currentLabel),
    );
  }
}
