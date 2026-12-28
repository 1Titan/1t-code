part of 'settings_page.dart';

class _FieldError extends StatelessWidget {
  const _FieldError({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Padding(
        padding: EdgeInsets.only(top: t.space1),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline, size: 14, color: t.dangerText),
            SizedBox(width: t.space1),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: t.dangerText,
                  fontSize: t.textMeta,
                  height: t.leadingCompact,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 表单行容器：minHeight 56 + hover `rowHover`（无卡片、无描边）。
class _HoverRow extends StatefulWidget {
  const _HoverRow({required this.child});

  final Widget child;

  @override
  State<_HoverRow> createState() => _HoverRowState();
}

class _HoverRowState extends State<_HoverRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: reduceMotion ? Duration.zero : t.durationFast,
        curve: t.easeStandard,
        constraints: const BoxConstraints(minHeight: _kRowMinHeight),
        padding: EdgeInsets.symmetric(horizontal: t.space2, vertical: t.space3),
        decoration: BoxDecoration(
          color: _hovered ? t.rowHover : t.transparent,
          borderRadius: BorderRadius.circular(t.radiusSm),
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(width: double.infinity, child: widget.child),
        ),
      ),
    );
  }
}

OutlineInputBorder _outline(AppTokens t, Color color, double width) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.circular(t.radiusMd),
      borderSide: BorderSide(color: color, width: width),
    );

/// 行式表单：label（14 w500 + 可选 desc 12 muted）在左、控件在右固定 320 列；
/// 窄宽时改为上下排布。
class _FormRow extends StatelessWidget {
  const _FormRow({
    required this.label,
    required this.control,
    this.topAlign = false,
  });

  final String label;
  final Widget control;
  final bool topAlign;

  Widget _label(AppTokens t) {
    return Text(
      label,
      style: TextStyle(
        color: t.text,
        fontSize: t.textBody,
        fontWeight: t.weightMedium,
        height: t.leadingLabel,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = constraints.maxWidth < _kRowSwitchBreakpoint;
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _label(t),
              SizedBox(height: t.space2),
              control,
            ],
          );
        }
        return Row(
          crossAxisAlignment: topAlign
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.center,
          children: [
            Expanded(child: _label(t)),
            SizedBox(width: t.space6),
            SizedBox(
              width: _kControlWidth,
              child: Padding(
                padding: EdgeInsets.only(top: topAlign ? 2 : 0),
                child: control,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SettingsInput extends StatelessWidget {
  const _SettingsInput({
    required this.controller,
    this.focusNode,
    this.errorText,
    this.minLines,
    this.maxLines = 1,
    this.enabled = true,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String? errorText;
  final int? minLines;
  final int maxLines;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final hasError = errorText != null;
    final borderColor = hasError ? t.danger : t.inputBorder;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _kInputMinHeight),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        minLines: minLines,
        maxLines: maxLines,
        enabled: enabled,
        style: TextStyle(
          color: enabled ? t.text : t.textDisabled,
          fontSize: t.textBody,
          height: t.leadingNormal,
        ),
        cursorColor: t.primary,
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: enabled ? t.inputBg : t.bgDisabled,
          contentPadding: EdgeInsets.symmetric(
            horizontal: t.space3,
            vertical: 10,
          ),
          border: _outline(t, borderColor, 1),
          enabledBorder: _outline(t, borderColor, hasError ? 1.5 : 1),
          focusedBorder: _outline(t, t.inputBorderFocus, 2),
          disabledBorder: _outline(t, t.borderSubtle, 1),
        ),
      ),
    );
  }
}

/// 带静态 label / 错误提示的输入字段（Key `settings-field-<name>`）。
class _SettingsField extends StatelessWidget {
  const _SettingsField({
    super.key,
    required this.label,
    required this.controller,
    required this.errorText,
    required this.errorKey,
    this.focusNode,
    this.minLines,
    this.maxLines = 1,
    this.enabled = true,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String label;
  final String? errorText;
  final Key errorKey;
  final int? minLines;
  final int maxLines;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return _FormRow(
      label: label,
      topAlign: minLines != null && minLines! > 1,
      control: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _SettingsInput(
            controller: controller,
            focusNode: focusNode,
            errorText: errorText,
            minLines: minLines,
            maxLines: maxLines,
            enabled: enabled,
          ),
          if (errorText != null)
            _FieldError(key: errorKey, message: errorText!),
        ],
      ),
    );
  }
}
