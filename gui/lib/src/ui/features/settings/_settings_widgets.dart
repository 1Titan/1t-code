part of 'settings_page.dart';

/// 扁平分段控件：无外轨、无描边；选中项 `rowSelected` 底 + 文本主色 w600。
class _SegmentedControl<T> extends StatelessWidget {
  const _SegmentedControl({
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.keyOf,
    required this.onSelected,
  });

  final List<T> values;
  final T selected;
  final String Function(T) labelOf;
  final Key Function(T) keyOf;
  final ValueChanged<T> onSelected;

  Widget _segment(AppTokens t, T value, bool reduceMotion, bool fill) {
    final isSelected = value == selected;
    final radius = BorderRadius.circular(t.radiusSm);
    return FocusableAction(
      key: keyOf(value),
      semanticLabel: labelOf(value),
      selected: isSelected,
      borderRadius: radius,
      onTap: () => onSelected(value),
      child: ExcludeSemantics(
        child: AnimatedContainer(
          duration: reduceMotion ? Duration.zero : t.durationFast,
          curve: t.easeStandard,
          height: 32,
          constraints: fill ? const BoxConstraints.expand(height: 32) : null,
          padding: EdgeInsets.symmetric(horizontal: t.space3),
          alignment: fill ? Alignment.center : null,
          decoration: BoxDecoration(
            color: isSelected ? t.rowSelected : t.transparent,
            borderRadius: radius,
          ),
          child: Text(
            labelOf(value),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isSelected ? t.text : t.textMuted,
              fontSize: t.textCode,
              fontWeight: isSelected ? t.weightSemibold : t.weightMedium,
              height: t.leadingCode,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final fill = constraints.maxWidth >= _kControlWidth;
        if (!fill) {
          return Wrap(
            spacing: 2,
            runSpacing: 2,
            children: [
              for (final value in values)
                _segment(t, value, reduceMotion, false),
            ],
          );
        }
        return Row(
          children: [
            for (var i = 0; i < values.length; i++) ...[
              if (i > 0) SizedBox(width: 2),
              Expanded(child: _segment(t, values[i], reduceMotion, true)),
            ],
          ],
        );
      },
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.label,
    required this.value,
    required this.onChanged,
    required this.switchKey,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Key switchKey;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return _FormRow(
      label: label,
      control: Align(
        alignment: Alignment.centerRight,
        // 开关与左侧行标签分离渲染，需显式合并语义标签，供读屏识别。
        child: Semantics(
          label: label,
          child: FocusRing(
            borderRadius: BorderRadius.circular(t.radiusFull),
            child: Switch(key: switchKey, value: value, onChanged: onChanged),
          ),
        ),
      ),
    );
  }
}

/// 行内错误条：左 3px `danger` 竖线 + 图标 + 文本 + 重试，不使用整卡。
class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: t.space2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 3,
              height: 20,
              margin: EdgeInsets.only(top: 2),
              decoration: BoxDecoration(
                color: t.danger,
                borderRadius: BorderRadius.circular(1.5),
              ),
            ),
            SizedBox(width: t.space3),
            Padding(
              padding: EdgeInsets.only(top: 2),
              child: Icon(
                Icons.error_outline,
                size: t.iconSm,
                color: t.dangerText,
              ),
            ),
            SizedBox(width: t.space2),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: t.dangerText,
                  fontSize: t.textCode,
                  height: t.leadingCode,
                ),
              ),
            ),
            if (onRetry != null) ...[
              SizedBox(width: t.space2),
              AppButton(
                label: tr('gui.shared.retry'),
                size: AppButtonSize.small,
                variant: AppButtonVariant.ghost,
                onPressed: onRetry,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 权限模式单选行列表：行高 ≥48、hairline 分隔，选中 `rowSelected` + 左 2px
/// `primary` 竖条，无整行描边。
class _PermissionPicker extends StatelessWidget {
  const _PermissionPicker({required this.selected, required this.onSelected});

  final PermissionModeOption selected;
  final ValueChanged<PermissionModeOption> onSelected;

  Widget _optionBody(
    AppTokens t,
    PermissionModeOption option,
    String label,
    bool isSelected,
  ) {
    return Row(
      children: [
        Icon(
          isSelected
              ? Icons.radio_button_checked
              : Icons.radio_button_unchecked,
          size: 18,
          color: isSelected ? t.primary : t.textMuted,
        ),
        SizedBox(width: t.space2),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: t.text,
                  fontSize: t.textBody,
                  fontWeight: isSelected ? t.weightSemibold : t.weightMedium,
                  height: t.leadingLabel,
                ),
              ),
              Text(
                _permissionDescription(option),
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: t.textMeta,
                  height: t.leadingCompact,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _option(AppTokens t, PermissionModeOption option, bool reduceMotion) {
    final isSelected = option == selected;
    final label = _permissionLabel(option);
    final radius = BorderRadius.circular(t.radiusSm);
    return FocusableAction(
      key: Key('settings-permission-${option.label}'),
      semanticLabel: label,
      selected: isSelected,
      borderRadius: radius,
      onTap: () => onSelected(option),
      child: ExcludeSemantics(
        child: AnimatedContainer(
          duration: reduceMotion ? Duration.zero : t.durationFast,
          curve: t.easeStandard,
          constraints: const BoxConstraints(minHeight: 48),
          padding: EdgeInsets.symmetric(
            horizontal: t.space2,
            vertical: t.space2,
          ),
          decoration: BoxDecoration(
            color: isSelected ? t.rowSelected : t.transparent,
            borderRadius: radius,
          ),
          child: Stack(
            children: [
              if (isSelected) _selectedBar(t),
              _optionBody(t, option, label, isSelected),
            ],
          ),
        ),
      ),
    );
  }

  Widget _selectedBar(AppTokens t) {
    return Positioned(
      left: -8,
      top: 8,
      bottom: 8,
      child: Container(
        width: 2,
        decoration: BoxDecoration(
          color: t.primary,
          borderRadius: BorderRadius.circular(1),
        ),
      ),
    );
  }

  Widget _highRiskBanner(AppTokens t) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: t.space2, vertical: t.space2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 3,
            height: 18,
            margin: EdgeInsets.only(top: 2),
            decoration: BoxDecoration(
              color: t.danger,
              borderRadius: BorderRadius.circular(1.5),
            ),
          ),
          SizedBox(width: t.space2),
          Icon(
            Icons.warning_amber_rounded,
            size: t.iconSm,
            color: t.dangerText,
          ),
          SizedBox(width: t.space2),
          Expanded(
            child: Text(
              tr('gui.dialog.permission.risk.high'),
              style: TextStyle(
                color: t.dangerText,
                fontSize: t.textCode,
                fontWeight: t.weightSemibold,
                height: t.leadingCode,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final options = PermissionModeOption.values;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) Divider(height: 1, thickness: 1, color: t.divider),
          _option(t, options[i], reduceMotion),
        ],
        if (selected == PermissionModeOption.bypassPermissions)
          _highRiskBanner(t),
      ],
    );
  }
}

/// 定义列表行：左侧标签 14 w500，右侧值（关于页版本与配置来源）。
class _DefinitionRow extends StatelessWidget {
  const _DefinitionRow({required this.label, required this.value});

  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) {
    return _FormRow(
      label: label,
      topAlign: true,
      control: Align(alignment: Alignment.centerLeft, child: value),
    );
  }
}

class _ReadOnlyPaths extends StatelessWidget {
  const _ReadOnlyPaths({required this.paths});

  final List<String> paths;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (paths.isEmpty) {
      return Text(
        '—',
        style: TextStyle(color: t.textMuted, fontSize: t.textBody),
      );
    }
    final mono = TextStyle(
      color: t.textMuted,
      fontSize: t.textMeta,
      fontFamily: AppTokens.fontMono.first,
      fontFamilyFallback: AppTokens.fontMono.skip(1).toList(),
      height: t.leadingCompact,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: t.space1,
      children: [for (final path in paths) SelectableText(path, style: mono)],
    );
  }
}
