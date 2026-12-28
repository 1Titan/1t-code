import 'package:material_ui/material_ui.dart';

import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';

const double _maxBodyHeight = 320;
const double _rowMinHeight = 32;
const double _barWidth = 2;

/// 思考过程：单行 meta「已思考 4.2s」可展开；展开为 2px 竖线 + muted 文本，无卡片。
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

  TextStyle _metaStyle(AppTokens t, {bool emphasize = false}) => TextStyle(
    color: emphasize ? t.text : t.textMuted,
    fontSize: t.textMeta,
    fontWeight: emphasize ? t.weightMedium : t.weightRegular,
    height: t.leadingTight,
    fontFeatures: AppTokens.tabularFeatures,
  );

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
            style: _metaStyle(t).copyWith(color: t.primary),
          ),
        ],
      );
    }
    final status = _statusText();
    if (status.isEmpty) return const SizedBox.shrink();
    return Text(status, style: _metaStyle(t));
  }

  Widget _header(AppTokens t, bool reduceMotion) {
    final chevron = _expanded ? Icons.expand_more : Icons.chevron_right;
    return FocusableAction(
      onTap: _toggle,
      semanticLabel: _semanticLabel(),
      expanded: _expanded,
      borderRadius: BorderRadius.circular(t.radiusSm),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _rowMinHeight),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: t.space1),
          child: Row(
            children: [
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
                      style: _metaStyle(t, emphasize: true),
                    ),
                    _statusWidget(t, reduceMotion),
                  ],
                ),
              ),
              Icon(chevron, size: t.iconSm, color: t.textMuted),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(AppTokens t) {
    final item = widget.item;
    final barColor = item.isStreaming ? t.primary : t.borderHairline;
    return Padding(
      padding: EdgeInsets.only(left: t.space1, top: t.space1, bottom: t.space2),
      child: Container(
        padding: EdgeInsets.only(left: t.space3),
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: barColor, width: _barWidth),
          ),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: _maxBodyHeight),
          child: SingleChildScrollView(
            child: SelectableText(
              item.text,
              style: TextStyle(
                color: t.textMuted,
                fontSize: t.textCode,
                fontStyle: item.isStreaming
                    ? FontStyle.italic
                    : FontStyle.normal,
                height: t.leadingCode,
              ),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [_header(t, reduceMotion), if (_expanded) _body(t)],
    );
  }
}
