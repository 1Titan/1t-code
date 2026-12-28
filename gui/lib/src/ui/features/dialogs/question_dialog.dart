import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../application/application.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';
import '_dialog_common.dart';
import '_dialog_shell.dart';

/// 回答提问回调；[answer] 为 null 表示取消。
typedef QuestionAnswerCallback = void Function(String id, String? answer);

/// askUser 提问弹窗：行式单选选项、可选自定义输入与子代理权限变体。
class QuestionDialog extends StatefulWidget {
  /// 创建提问弹窗。
  const QuestionDialog({
    super.key,
    required this.prompt,
    required this.onAnswer,
  });

  /// 需要用户回答的提示。
  final AskUserPrompt prompt;

  /// 回答回调，仅调用一次。
  final QuestionAnswerCallback onAnswer;

  @override
  State<QuestionDialog> createState() => _QuestionDialogState();
}

class _OptionRow extends StatelessWidget {
  /// 创建单选项行。
  const _OptionRow({
    super.key,
    required this.label,
    required this.selected,
    required this.autofocus,
    required this.onTap,
    required this.onKeyActivate,
  });

  /// 选项文本。
  final String label;

  /// 是否选中。
  final bool selected;

  /// 是否自动聚焦。
  final bool autofocus;

  /// 点击回调。
  final VoidCallback onTap;

  /// 键盘 Enter/Space 激活回调；返回 ignored 时事件继续冒泡。
  final KeyEventResult Function(LogicalKeyboardKey key) onKeyActivate;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final radius = BorderRadius.circular(kDialogRowRadius);
    return Semantics(
      container: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: FocusRing(
        borderRadius: radius,
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: (node, event) {
            if (event is! KeyDownEvent) return KeyEventResult.ignored;
            final key = event.logicalKey;
            final activate =
                key == LogicalKeyboardKey.enter ||
                key == LogicalKeyboardKey.numpadEnter ||
                key == LogicalKeyboardKey.space;
            if (!activate) return KeyEventResult.ignored;
            if (key == LogicalKeyboardKey.space) {
              onTap();
              return KeyEventResult.handled;
            }
            return onKeyActivate(key);
          },
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              autofocus: autofocus,
              excludeFromSemantics: true,
              borderRadius: radius,
              hoverColor: t.rowHover,
              splashFactory: NoSplash.splashFactory,
              focusColor: t.transparent,
              child: _surface(t, radius),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bar(AppTokens t) {
    return Positioned(
      left: 0,
      top: 6,
      bottom: 6,
      width: 2,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: t.primary,
          borderRadius: BorderRadius.circular(1),
        ),
      ),
    );
  }

  Widget _content(AppTokens t) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: kDialogRowHeight),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          t.space3 + t.space1,
          t.space2,
          t.space3,
          t.space2,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: t.text,
                  fontSize: t.textMd,
                  fontWeight: selected ? t.weightSemibold : t.weightRegular,
                  height: t.leadingNormal,
                ),
              ),
            ),
            if (selected) ...[
              SizedBox(width: t.space2),
              Icon(Icons.check, size: t.iconSm, color: t.primary),
            ],
          ],
        ),
      ),
    );
  }

  Widget _surface(AppTokens t, BorderRadius radius) {
    return Ink(
      decoration: BoxDecoration(
        color: selected ? t.rowSelected : t.transparent,
        borderRadius: radius,
      ),
      child: Stack(children: [if (selected) _bar(t), _content(t)]),
    );
  }
}

class _QuestionDialogState extends State<QuestionDialog> {
  static const String _otherValue = '__other__';

  final TextEditingController _customController = TextEditingController();
  final FocusNode _customFocusNode = FocusNode();
  String? _value;
  String? _initialFocusValue;
  bool _finished = false;

  AskUserPrompt get _prompt => widget.prompt;

  List<String> get _options => _prompt.options ?? const [];

  bool get _isPermissionVariant =>
      _prompt.kind == AskUserKind.subagentPermission;

  bool get _canSubmit {
    final value = _value;
    if (value == null) return false;
    if (value == _otherValue) return _customController.text.trim().isNotEmpty;
    return true;
  }

  @override
  void initState() {
    super.initState();
    final options = _options;
    if (options.isEmpty && _prompt.allowCustom) _value = _otherValue;
    _initialFocusValue = _resolveInitialFocus(options);
  }

  String? _resolveInitialFocus(List<String> options) {
    if (_isPermissionVariant) {
      if (options.contains('拒绝')) return '拒绝';
      return options.isEmpty ? null : options.last;
    }
    if (options.isNotEmpty) return options.first;
    return _prompt.allowCustom ? _otherValue : null;
  }

  @override
  void dispose() {
    _customController.dispose();
    _customFocusNode.dispose();
    super.dispose();
  }

  String _optionLabel(String option) {
    if (!_isPermissionVariant) return option;
    return switch (option) {
      '允许' => tr('gui.dialog.permission.allowOnce'),
      '始终允许' => tr('gui.dialog.permission.allowAlways'),
      '拒绝' => tr('gui.dialog.permission.deny'),
      _ => option,
    };
  }

  void _select(String value) {
    setState(() => _value = value);
    if (value == _otherValue) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _customFocusNode.requestFocus();
      });
    }
  }

  void _finish(String? answer) {
    if (_finished) return;
    _finished = true;
    widget.onAnswer(_prompt.id, answer);
  }

  void _cancel() {
    if (_finished) return;
    _finish(null);
    Navigator.of(context).maybePop(false);
  }

  void _submit() {
    if (_finished || !_canSubmit) return;
    final value = _value!;
    final answer = value == _otherValue ? _customController.text.trim() : value;
    _finish(answer);
    Navigator.of(context).maybePop(true);
  }

  /// 选项行的 Enter：未选中任何项时选中并提交；已有选择时交由外层提交。
  KeyEventResult _onOptionEnter(String option) {
    if (_value != null) return KeyEventResult.ignored;
    _select(option);
    if (option != _otherValue) _submit();
    return KeyEventResult.handled;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      _cancel();
      return KeyEventResult.handled;
    }
    final isEnter =
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter;
    if (!isEnter) return KeyEventResult.ignored;
    if (_customFocusNode.hasFocus) {
      if (!_canSubmit) return KeyEventResult.ignored;
      _submit();
      return KeyEventResult.handled;
    }
    if (!_canSubmit) return KeyEventResult.ignored;
    _submit();
    return KeyEventResult.handled;
  }

  Widget _questionText(AppTokens t) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.3,
      ),
      child: SingleChildScrollView(
        child: SelectableText(
          _prompt.question,
          style: TextStyle(
            color: t.text,
            fontSize: t.textMd,
            height: t.leadingNormal,
          ),
        ),
      ),
    );
  }

  Widget _divider(AppTokens t) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: t.space3),
      child: SizedBox(height: 1, child: ColoredBox(color: t.divider)),
    );
  }

  Widget _optionRow(String option, String keyValue) {
    return _OptionRow(
      key: ValueKey(keyValue),
      label: _optionLabel(option),
      selected: _value == option,
      autofocus: _initialFocusValue == option,
      onTap: () => _select(option),
      onKeyActivate: (_) => _onOptionEnter(option),
    );
  }

  Widget _optionsList(AppTokens t) {
    final options = _options;
    final empty = options.isEmpty && !_prompt.allowCustom;
    if (empty) {
      return Text(
        tr('gui.dialog.question.empty'),
        style: TextStyle(
          color: t.textMuted,
          fontSize: t.textMd,
          height: t.leadingNormal,
        ),
      );
    }
    final rows = <Widget>[];
    for (var i = 0; i < options.length; i++) {
      if (i > 0) rows.add(_divider(t));
      rows.add(_optionRow(options[i], 'question-option-${options[i]}'));
    }
    if (_prompt.allowCustom) {
      if (rows.isNotEmpty) rows.add(_divider(t));
      rows.add(_optionRow(_otherValue, 'question-option-other'));
      if (_value == _otherValue) {
        rows.add(SizedBox(height: t.space2));
        rows.add(_customInput(t));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }

  Widget _customInput(AppTokens t) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: t.space3),
      child: TextField(
        key: const Key('question-custom-input'),
        controller: _customController,
        focusNode: _customFocusNode,
        textInputAction: TextInputAction.done,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _submit(),
        style: TextStyle(
          color: t.text,
          fontSize: t.textMd,
          height: t.leadingNormal,
        ),
        decoration: dialogInputDecoration(
          t,
          hintText: tr('gui.dialog.question.customPlaceholder'),
        ),
      ),
    );
  }

  List<Widget> _actions() {
    return [
      AppButton(
        key: const Key('question-cancel'),
        label: tr('gui.dialog.common.cancel'),
        variant: AppButtonVariant.secondary,
        onPressed: _cancel,
      ),
      AppButton(
        key: const Key('question-submit'),
        label: tr('gui.dialog.question.submit'),
        onPressed: _canSubmit ? _submit : null,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final title = _isPermissionVariant
        ? tr('gui.dialog.permission.title')
        : tr('gui.dialog.question.title');
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKey,
      child: DialogShell(
        title: title,
        icon: Icons.help_outline,
        iconTone: BadgeTone.info,
        onEscape: _cancel,
        actions: _actions(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _questionText(t),
            SizedBox(height: t.space4),
            _optionsList(t),
          ],
        ),
      ),
    );
  }
}
