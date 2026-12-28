part of 'model_picker_dialog.dart';

const double _modelRowHeight = 48;

Widget _currentMicroLabel(AppTokens t) {
  return Text(
    tr('gui.shared.current'),
    style: TextStyle(
      color: t.primary,
      fontSize: t.textMicro,
      fontWeight: t.weightMedium,
      height: t.leadingCompact,
    ),
  );
}

extension _ModelPickerFields on _ModelPickerDialogState {
  Widget _currentLine(AppTokens t) {
    final current = widget.currentModel?.trim() ?? '';
    if (current.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: t.space2,
      runSpacing: t.space1,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          current,
          style: TextStyle(
            color: t.text,
            fontSize: t.textCode,
            fontFamily: AppTokens.fontMono.first,
            fontFamilyFallback: AppTokens.fontMono.skip(1).toList(),
            height: t.leadingTight,
          ),
        ),
        _currentMicroLabel(t),
      ],
    );
  }
}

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
    final radius = BorderRadius.circular(kDialogRowRadius);
    return Semantics(
      container: true,
      selected: highlighted,
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      onTap: enabled ? onTap : null,
      child: FocusRing(
        borderRadius: radius,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: enabled ? onTap : null,
            onFocusChange: (hasFocus) {
              if (hasFocus) onFocus();
            },
            excludeFromSemantics: true,
            borderRadius: radius,
            hoverColor: t.rowHover,
            splashFactory: NoSplash.splashFactory,
            focusColor: t.transparent,
            child: _surface(t, radius),
          ),
        ),
      ),
    );
  }

  Widget _rowContent(AppTokens t, bool active) {
    return Row(
      children: [
        Expanded(
          child: Text(
            option.label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.text,
              fontSize: t.textMd,
              fontWeight: active ? t.weightSemibold : t.weightMedium,
              height: t.leadingNormal,
            ),
          ),
        ),
        if (current) ...[SizedBox(width: t.space2), _currentMicroLabel(t)],
      ],
    );
  }

  Widget _surface(AppTokens t, BorderRadius radius) {
    final active = highlighted || current;
    return Ink(
      decoration: BoxDecoration(
        color: active ? t.rowSelected : t.transparent,
        borderRadius: radius,
      ),
      child: Stack(
        children: [
          if (active)
            Positioned(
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
            ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _modelRowHeight),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: t.space3),
              child: _rowContent(t, active),
            ),
          ),
        ],
      ),
    );
  }
}
