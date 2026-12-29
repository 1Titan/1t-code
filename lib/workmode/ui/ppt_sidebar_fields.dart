part of 'ppt_sidebar.dart';

const String _pptLabelTitleBar = 'PPT 工作台';
const String _pptLabelNewShort = '新建演示文稿';
const String _pptLabelOpenShort = '打开 PPT…';
const String _pptLabelClose = '关闭';
const String _pptLabelRefresh = '刷新';
const String _pptLabelEmpty = '在对话中让模型创建或修改 PPT，或点击新建/打开';
const String _pptLabelNew = '新建演示文稿';
const String _pptLabelOpen = '打开 PPT…';
const String _pptLabelTitle = '标题';
const String _pptLabelBullets = '要点（每行一条）';
const String _pptLabelNotes = '备注';
const String _pptLabelAddSlide = '添加页';
const String _pptLabelDeleteSlide = '删除当前页';
const String _pptLabelPreview = '渲染预览';
const String _pptLabelUpdating = '更新中…';
const String _pptLabelNoPreview = '暂无预览';
const String _pptLabelSaving = '保存中…';
const String _pptLabelSaved = '已保存并刷新预览';
const String _pptLabelSaveFailed = '保存失败：';
const String _pptLabelRetry = '重试';
const String _pptLabelHint = '模型直接修改当前 PPT；每次修改会自动保存并刷新预览';
const String _pptLabelLivePreview = '预览中的新内容';

String _pptPageLabel(int n) => '第 $n 页';
String _pptEditingLabel(int n) => '模型正在编辑第 $n 页…';

String? _pptInputText(PptToolActivity? a, List<String> keys) {
  if (a == null) return null;
  for (final k in keys) {
    final v = a.input[k];
    if (v is String) return v;
  }
  return null;
}

String? _pptInputBullets(PptToolActivity? a) {
  if (a == null) return null;
  final v = a.input['bullets'];
  if (v is List) return v.map((e) => e.toString()).join('\n');
  if (v is String) return v;
  final t = a.input['bulletsText'] ?? a.input['bullets_text'];
  return t is String ? t : null;
}

class _PptTextField extends StatelessWidget {
  const _PptTextField({
    required this.label,
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.onChanged,
    this.multiline = false,
  });

  final String label;
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final VoidCallback onChanged;
  final bool multiline;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(5),
      borderSide: BorderSide(color: AppColors.border),
    );
    final focusedBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(5),
      borderSide: BorderSide(color: AppColors.accent),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: TextStyle(
            color: AppColors.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          focusNode: focusNode,
          onChanged: (_) => onChanged(),
          minLines: multiline ? 3 : 1,
          maxLines: multiline ? null : 2,
          keyboardType: multiline
              ? TextInputType.multiline
              : TextInputType.text,
          style: TextStyle(
            color: AppColors.text,
            fontSize: 12.5,
            height: 1.35,
          ),
          cursorColor: AppColors.accent,
          cursorWidth: 1.4,
          decoration: InputDecoration(
            isDense: true,
            hintText: hint,
            hintStyle: TextStyle(color: AppColors.textFaint, fontSize: 12.5),
            filled: true,
            fillColor: AppColors.code,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 7,
            ),
            border: border,
            enabledBorder: border,
            focusedBorder: focusedBorder,
          ),
        ),
      ],
    );
  }
}

/// Read-only preview of what the model is currently writing into a field:
/// reveals text progressively with a blinking cursor, like typing.
class _PptTypingField extends StatefulWidget {
  const _PptTypingField({
    super.key,
    required this.label,
    required this.text,
  });

  final String label;
  final String text;

  @override
  State<_PptTypingField> createState() => _PptTypingFieldState();
}

class _PptTypingFieldState extends State<_PptTypingField>
    with SingleTickerProviderStateMixin {
  late final AnimationController _reveal;
  Timer? _cursorTimer;
  bool _cursorOn = true;

  @override
  void initState() {
    super.initState();
    _reveal = AnimationController(vsync: this, duration: _durationFor(widget.text))
      ..forward();
    _cursorTimer = Timer.periodic(const Duration(milliseconds: 450), (_) {
      if (mounted) setState(() => _cursorOn = !_cursorOn);
    });
  }

  @override
  void didUpdateWidget(_PptTypingField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text == widget.text) return;
    _reveal.duration = _durationFor(widget.text);
    if (widget.text.startsWith(oldWidget.text)) {
      if (_reveal.value < 1) _reveal.forward();
    } else {
      _reveal.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _cursorTimer?.cancel();
    _reveal.dispose();
    super.dispose();
  }

  Duration _durationFor(String text) =>
      Duration(milliseconds: (text.length * 22).clamp(300, 1400).toInt());

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.auto_awesome, size: 11, color: AppColors.accent),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                '${widget.label} · $_pptLabelLivePreview',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.accent,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Container(
          constraints: const BoxConstraints(minHeight: 32),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: BoxDecoration(
            color: AppColors.accent.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(5),
            border: Border.all(
              color: AppColors.accent.withValues(alpha: 0.35),
            ),
          ),
          child: AnimatedBuilder(
            animation: _reveal,
            builder: (context, _) {
              final len = widget.text.length;
              final count = (len * _reveal.value).round().clamp(0, len);
              final shown = widget.text.substring(0, count);
              final cursor = _cursorOn ? '▍' : ' ';
              return Text(
                '$shown$cursor',
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: 12.5,
                  height: 1.35,
                  fontStyle: FontStyle.italic,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _PptLiveBar extends StatelessWidget {
  const _PptLiveBar({required this.activity, required this.page});

  final PptToolActivity? activity;
  final int page;

  @override
  Widget build(BuildContext context) {
    final started =
        activity != null && activity!.phase == PptActivityPhase.started;
    final slide = activity?.slide ?? page;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: started
          ? Container(
              key: ValueKey('ppt-live-$slide'),
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
              color: AppColors.accent.withValues(alpha: 0.10),
              child: Row(
                children: [
                  SizedBox(
                    width: 11,
                    height: 11,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.5,
                      color: AppColors.accent,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _pptEditingLabel(slide),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.accent,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            )
          : const SizedBox.shrink(key: ValueKey('ppt-live-idle')),
    );
  }
}
