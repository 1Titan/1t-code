part of 'ppt_sidebar.dart';

class _PptPreview extends StatelessWidget {
  const _PptPreview({
    required this.path,
    required this.stamp,
    required this.updating,
  });

  final String? path;
  final String stamp;
  final bool updating;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              _pptLabelPreview,
              style: TextStyle(color: AppColors.textMuted, fontSize: 11),
            ),
            const Spacer(),
            AnimatedOpacity(
              opacity: updating ? 1 : 0,
              duration: const Duration(milliseconds: 200),
              child: Text(
                _pptLabelUpdating,
                style: TextStyle(color: AppColors.accent, fontSize: 10.5),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Container(
          height: 240,
          width: double.infinity,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: AppColors.code,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: AppColors.border),
          ),
          child: _buildImage(),
        ),
      ],
    );
  }

  Widget _buildImage() {
    final p = path;
    if (p == null) return const _PptPreviewPlaceholder();
    return Image.file(
      File(p),
      key: ValueKey('ppt-preview-$stamp'),
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => const _PptPreviewPlaceholder(),
      frameBuilder: (context, child, frame, sync) {
        if (sync) return child;
        return AnimatedOpacity(
          opacity: frame == null ? 0 : 1,
          duration: const Duration(milliseconds: 180),
          child: child,
        );
      },
    );
  }
}

class _PptPreviewPlaceholder extends StatelessWidget {
  const _PptPreviewPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.image_not_supported_outlined,
            size: 22,
            color: AppColors.textFaint,
          ),
          const SizedBox(height: 6),
          Text(
            _pptLabelNoPreview,
            style: TextStyle(color: AppColors.textFaint, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _PptStatusRow extends StatelessWidget {
  const _PptStatusRow({
    required this.error,
    required this.saving,
    required this.onRetry,
  });

  final String? error;
  final bool saving;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final message = error;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 4),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.partBorder)),
      ),
      child: message != null
          ? _errorRow(message)
          : (saving ? _savingRow() : _savedRow()),
    );
  }

  Widget _errorRow(String message) {
    return Row(
      children: [
        Expanded(
          child: Text(
            '$_pptLabelSaveFailed$message',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: themeColors['errorForeground'],
              fontSize: 11,
            ),
          ),
        ),
        _PptIconButton(
          icon: Icons.refresh,
          tooltip: _pptLabelRetry,
          onTap: onRetry,
        ),
      ],
    );
  }

  Widget _savingRow() {
    return Row(
      children: [
        const _PptSpinner(size: 10),
        const SizedBox(width: 6),
        Text(
          _pptLabelSaving,
          style: TextStyle(color: AppColors.textMuted, fontSize: 11),
        ),
      ],
    );
  }

  Widget _savedRow() {
    return Row(
      children: [
        Icon(Icons.check_circle_outline, size: 12, color: AppColors.textMuted),
        const SizedBox(width: 5),
        Text(
          _pptLabelSaved,
          style: TextStyle(color: AppColors.textMuted, fontSize: 11),
        ),
      ],
    );
  }
}

class _PptHintFooter extends StatelessWidget {
  const _PptHintFooter();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 10),
      child: Text(
        _pptLabelHint,
        style: TextStyle(
          color: AppColors.textFaint,
          fontSize: 10.5,
          height: 1.35,
        ),
      ),
    );
  }
}
