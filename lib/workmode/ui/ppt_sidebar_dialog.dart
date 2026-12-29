part of 'ppt_sidebar.dart';

const String _pptDialogTitle = '打开 PPT';
const String _pptDialogHint = '输入 .pptx 文件路径';
const String _pptDialogExample = r'C:\Users\you\Documents\slides.pptx';
const String _pptDialogRecent = '最近打开';
const String _pptDialogCancel = '取消';
const String _pptDialogOpen = '打开';

/// A small dialog asking for a `.pptx` path, with the recent list below.
class _PptOpenDialog extends StatefulWidget {
  const _PptOpenDialog({required this.recent});

  final List<String> recent;

  @override
  State<_PptOpenDialog> createState() => _PptOpenDialogState();
}

class _PptOpenDialogState extends State<_PptOpenDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final path = _controller.text.trim();
    if (path.isEmpty) return;
    Navigator.of(context).pop(path);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surfaceRaised,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: AppColors.border),
      ),
      title: Text(
        _pptDialogTitle,
        style: TextStyle(
          color: AppColors.textPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _pptDialogHint,
              style: TextStyle(color: AppColors.textMuted, fontSize: 11),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _controller,
              autofocus: true,
              onSubmitted: (_) => _submit(),
              style: TextStyle(color: AppColors.text, fontSize: 12.5),
              cursorColor: AppColors.accent,
              decoration: InputDecoration(
                isDense: true,
                hintText: _pptDialogExample,
                hintStyle: TextStyle(
                  color: AppColors.textFaint,
                  fontSize: 12.5,
                ),
                filled: true,
                fillColor: AppColors.code,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 8,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(5),
                  borderSide: BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(5),
                  borderSide: BorderSide(color: AppColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(5),
                  borderSide: BorderSide(color: AppColors.accent),
                ),
              ),
            ),
            if (widget.recent.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                _pptDialogRecent,
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              for (final path in widget.recent) _recentRow(path),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            _pptDialogCancel,
            style: TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
        ),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.accent,
            foregroundColor:
                ThemeData.estimateBrightnessForColor(AppColors.accent) ==
                    Brightness.dark
                ? Colors.white
                : Colors.black,
            textStyle: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          child: const Text(_pptDialogOpen),
        ),
      ],
    );
  }

  Widget _recentRow(String path) {
    return InkWell(
      onTap: () => Navigator.of(context).pop(path),
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
        child: Row(
          children: [
            Icon(
              Icons.history,
              size: 13,
              color: AppColors.textFaint,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Tooltip(
                message: path,
                child: Text(
                  path,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.text, fontSize: 11.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
