part of 'ppt_sidebar.dart';

class _PptHeader extends StatelessWidget {
  const _PptHeader({
    required this.fileName,
    required this.isOpen,
    required this.busy,
    required this.onNew,
    required this.onOpen,
    required this.onRefresh,
    required this.onClose,
  });

  final String? fileName;
  final bool isOpen;
  final bool busy;
  final VoidCallback onNew;
  final VoidCallback onOpen;
  final VoidCallback onRefresh;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.partBorder)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.slideshow_outlined, size: 15, color: AppColors.accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _pptLabelTitleBar,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              ..._actions(),
            ],
          ),
          if (fileName != null) ...[
            const SizedBox(height: 4),
            Tooltip(
              message: fileName!,
              child: Text(
                fileName!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AppColors.textMuted, fontSize: 11),
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _actions() => [
    _PptIconButton(
      icon: Icons.add_box_outlined,
      tooltip: _pptLabelNewShort,
      onTap: busy ? null : onNew,
    ),
    _PptIconButton(
      icon: Icons.folder_open_outlined,
      tooltip: _pptLabelOpenShort,
      onTap: busy ? null : onOpen,
    ),
    if (isOpen)
      _PptIconButton(
        icon: Icons.refresh,
        tooltip: _pptLabelRefresh,
        onTap: busy ? null : onRefresh,
      ),
    if (isOpen)
      _PptIconButton(
        icon: Icons.close,
        tooltip: _pptLabelClose,
        onTap: busy ? null : onClose,
      ),
  ];
}

class _PptIconButton extends StatelessWidget {
  const _PptIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            width: 26,
            height: 26,
            child: Icon(
              icon,
              size: 15,
              color: enabled ? AppColors.textMuted : AppColors.textFaint,
            ),
          ),
        ),
      ),
    );
  }
}

class _PptEmptyState extends StatelessWidget {
  const _PptEmptyState({
    required this.busy,
    required this.error,
    required this.onNew,
    required this.onOpen,
  });

  final bool busy;
  final String? error;
  final VoidCallback onNew;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 24),
          Icon(Icons.slideshow_outlined, size: 34, color: AppColors.textFaint),
          const SizedBox(height: 12),
          Text(
            _pptLabelEmpty,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
              height: 1.45,
            ),
          ),
          if (error != null) _errorText(error!),
          const SizedBox(height: 16),
          ..._actions(),
          if (busy)
            const Padding(
              padding: EdgeInsets.only(top: 14),
              child: Center(child: _PptSpinner(size: 16)),
            ),
        ],
      ),
    );
  }

  Widget _errorText(String message) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Text(
      message,
      textAlign: TextAlign.center,
      style: TextStyle(color: themeColors['errorForeground'], fontSize: 11),
    ),
  );

  List<Widget> _actions() => [
    FilledButton.icon(
      onPressed: busy ? null : onNew,
      icon: const Icon(Icons.add, size: 15),
      label: const Text(_pptLabelNew),
      style: _pptPrimaryStyle(),
    ),
    const SizedBox(height: 8),
    OutlinedButton.icon(
      onPressed: busy ? null : onOpen,
      icon: const Icon(Icons.folder_open_outlined, size: 15),
      label: const Text(_pptLabelOpen),
      style: _pptSecondaryStyle(),
    ),
  ];
}

ButtonStyle _pptPrimaryStyle() => FilledButton.styleFrom(
  backgroundColor: AppColors.accent,
  foregroundColor:
      ThemeData.estimateBrightnessForColor(AppColors.accent) == Brightness.dark
      ? Colors.white
      : Colors.black,
  minimumSize: const Size.fromHeight(34),
  padding: const EdgeInsets.symmetric(horizontal: 12),
  textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
);

ButtonStyle _pptSecondaryStyle() => OutlinedButton.styleFrom(
  foregroundColor: AppColors.text,
  side: BorderSide(color: AppColors.borderStrong),
  minimumSize: const Size.fromHeight(34),
  padding: const EdgeInsets.symmetric(horizontal: 12),
  textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
);

class _PptSpinner extends StatelessWidget {
  const _PptSpinner({this.size = 12});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CircularProgressIndicator(
        strokeWidth: 1.5,
        color: AppColors.accent,
      ),
    );
  }
}

class _PptPageStrip extends StatelessWidget {
  const _PptPageStrip({
    required this.count,
    required this.selected,
    required this.busy,
    required this.onSelect,
    required this.onAdd,
    required this.onDelete,
  });

  final int count;
  final int selected;
  final bool busy;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 4),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 1; i <= count; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: _PptPageChip(
                        index: i,
                        selected: i == selected,
                        onTap: busy ? null : () => onSelect(i),
                      ),
                    ),
                ],
              ),
            ),
          ),
          _PptIconButton(
            icon: Icons.add,
            tooltip: _pptLabelAddSlide,
            onTap: busy ? null : onAdd,
          ),
          _PptIconButton(
            icon: Icons.delete_outline,
            tooltip: _pptLabelDeleteSlide,
            onTap: (busy || count <= 1) ? null : onDelete,
          ),
        ],
      ),
    );
  }
}

class _PptPageChip extends StatelessWidget {
  const _PptPageChip({
    required this.index,
    required this.selected,
    required this.onTap,
  });

  final int index;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: _pptPageLabel(index),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(5),
        child: Container(
          constraints: const BoxConstraints(minWidth: 24),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.accent.withValues(alpha: 0.18)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(
              color: selected
                  ? AppColors.accent.withValues(alpha: 0.65)
                  : AppColors.border,
            ),
          ),
          child: Text(
            '$index',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? AppColors.textPrimary : AppColors.textMuted,
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}
