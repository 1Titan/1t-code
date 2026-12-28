import 'package:material_ui/material_ui.dart';

import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';

const double _maxBodyHeight = 320;
const double _radiusTool = 12;

/// 思考过程面板：r12 卡片，可折叠，流式时弱化斜体 + 进度指示，完成后显示耗时。
class ThinkingPanel extends StatefulWidget {
  /// 创建思考面板。
  const ThinkingPanel({super.key, required this.item, this.initiallyExpanded});

  /// 思考条目。
  final ThinkingItem item;

  /// 初始展开状态；为空时流式展开、完成折叠。
  final bool? initiallyExpanded;

  @override
  State<ThinkingPanel> createState() => _ThinkingPanelState();
}

class _ThinkingPanelState extends State<ThinkingPanel> {
  late bool _expanded;
  bool _userToggled = false;
  bool _wasStreaming = false;

  @override
  void initState() {
    super.initState();
    _wasStreaming = widget.item.isStreaming;
    _expanded = widget.initiallyExpanded ?? widget.item.isStreaming;
  }

  void _toggle() {
    setState(() {
      _expanded = !_expanded;
      _userToggled = true;
    });
  }

  void _syncExpanded() {
    final streaming = widget.item.isStreaming;
    if (_wasStreaming && !streaming && !_userToggled) _expanded = false;
    _wasStreaming = streaming;
  }

  String _statusText() {
    final item = widget.item;
    if (item.isStreaming) return tr('gui.chat.thinking.active');
    final duration = item.duration;
    if (duration == null) return '';
    return tr(
      'gui.chat.thinking.duration',
      vars: {'duration': formatDuration(duration.inMilliseconds)},
    );
  }

  String _semanticLabel() {
    final title = tr('gui.chat.thinking.title');
    final status = _statusText();
    return status.isEmpty ? title : '$title, $status';
  }

  Widget _spinner(AppTokens t, bool reduceMotion) {
    if (reduceMotion) {
      return Icon(Icons.hourglass_top, size: 12, color: t.primary);
    }
    return SizedBox(
      width: 12,
      height: 12,
      child: CircularProgressIndicator(strokeWidth: 2, color: t.primary),
    );
  }

  Widget _statusWidget(AppTokens t, bool reduceMotion) {
    if (widget.item.isStreaming) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _spinner(t, reduceMotion),
          SizedBox(width: t.space1),
          Text(
            tr('gui.chat.thinking.active'),
            style: TextStyle(
              color: t.primary,
              fontSize: t.textMeta,
              fontWeight: t.weightMedium,
              height: t.leadingTight,
            ),
          ),
        ],
      );
    }
    final status = _statusText();
    if (status.isEmpty) return const SizedBox.shrink();
    return Text(
      status,
      style: TextStyle(
        color: t.textMuted,
        fontSize: t.textMeta,
        fontWeight: t.weightMedium,
        height: t.leadingTight,
      ),
    );
  }

  Widget _header(AppTokens t, bool reduceMotion) {
    final chevron = _expanded ? Icons.expand_more : Icons.chevron_right;
    return FocusableAction(
      onTap: _toggle,
      semanticLabel: _semanticLabel(),
      expanded: _expanded,
      child: ExcludeSemantics(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: t.space3,
              vertical: t.space2,
            ),
            child: Row(
              children: [
                Icon(chevron, size: t.iconSm, color: t.textMuted),
                SizedBox(width: t.space1),
                Icon(
                  Icons.psychology_outlined,
                  size: t.iconSm,
                  color: t.textMuted,
                ),
                SizedBox(width: t.space2),
                Expanded(
                  child: Wrap(
                    spacing: t.space2,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        tr('gui.chat.thinking.title'),
                        style: TextStyle(
                          color: t.text,
                          fontSize: t.textBody,
                          fontWeight: t.weightSemibold,
                          height: t.leadingTight,
                        ),
                      ),
                      _statusWidget(t, reduceMotion),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(AppTokens t) {
    final item = widget.item;
    return Padding(
      padding: EdgeInsets.fromLTRB(t.space3, t.space2, t.space3, t.space3),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: _maxBodyHeight),
        child: SingleChildScrollView(
          child: SelectableText(
            item.text,
            style: TextStyle(
              color: item.isStreaming ? t.textMuted : t.text,
              fontSize: t.textCode,
              fontStyle: item.isStreaming ? FontStyle.italic : FontStyle.normal,
              height: t.leadingCode,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    _syncExpanded();
    final t = context.tokens;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final highContrast = MediaQuery.highContrastOf(context);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: t.surfaceRaised,
        borderRadius: BorderRadius.circular(_radiusTool),
        border: Border.all(color: t.borderSubtle),
        boxShadow: highContrast ? null : [t.shadowSm],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(t, reduceMotion),
          if (_expanded) ...[
            Container(height: 1, color: t.borderSubtle),
            _body(t),
          ],
        ],
      ),
    );
  }
}
