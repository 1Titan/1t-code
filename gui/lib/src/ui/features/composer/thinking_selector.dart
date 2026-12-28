import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';

/// 思考强度选择器：紧凑药丸（`思考：中`）+ 菜单，宽窄统一。
///
/// 键盘聚焦药丸后左右键仍可循环切换挡位；点击打开菜单选择任意挡位。
class ThinkingSelector extends StatelessWidget {
  /// 创建选择器。
  const ThinkingSelector({
    super.key,
    required this.value,
    required this.onSelected,
    this.disabled = false,
    this.loading = false,
  });

  /// 当前选中的思考强度挡位。
  final ThinkingOption value;

  /// 选择新挡位时回调；重复点击当前挡位不回调。
  final ValueChanged<ThinkingOption> onSelected;

  /// 禁用态（未配置）：灰化、不可聚焦、不回调。
  final bool disabled;

  /// 切换请求进行中：禁止连点并显示加载指示。
  final bool loading;

  bool get _locked => disabled || loading;

  String _levelLabel(ThinkingOption option) =>
      tr('gui.thinking.${option.name}');

  String? _description(ThinkingOption option) {
    final key = 'thinking.desc.${option.name}';
    final text = tr(key);
    return text == key ? null : text;
  }

  String _pillText() {
    final label = tr('gui.thinking.shortLabel');
    final sep = label.codeUnits.any((unit) => unit > 0x7f) ? '：' : ': ';
    return '$label$sep${_levelLabel(value)}';
  }

  void _select(ThinkingOption option) {
    if (_locked || option == value) return;
    onSelected(option);
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (_locked) return KeyEventResult.ignored;
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key != LogicalKeyboardKey.arrowRight &&
        key != LogicalKeyboardKey.arrowLeft) {
      return KeyEventResult.ignored;
    }
    final values = ThinkingOption.values;
    final delta = key == LogicalKeyboardKey.arrowRight ? 1 : -1;
    _select(values[(value.index + delta + values.length) % values.length]);
    return KeyEventResult.handled;
  }

  List<Widget> _menuChildren() {
    return [
      for (final option in ThinkingOption.values)
        _ThinkingMenuItem(
          key: ValueKey('thinking-option-${option.name}'),
          label: _levelLabel(option),
          description: _description(option),
          selected: option == value,
          enabled: !_locked,
          onPressed: () => _select(option),
        ),
    ];
  }

  KeyEventResult _handlePillKey(
    FocusNode node,
    KeyEvent event,
    MenuController controller,
  ) {
    if (_locked) return KeyEventResult.ignored;
    if (event is KeyDownEvent) {
      final key = event.logicalKey;
      if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) {
        controller.isOpen ? controller.close() : controller.open();
        return KeyEventResult.handled;
      }
    }
    return _handleKey(node, event);
  }

  Widget _pill(BuildContext context, AppTokens t, MenuController controller) {
    final text = _pillText();
    final tooltip = _description(value) ?? text;
    return _ThinkingPill(
      text: text,
      tooltip: tooltip,
      enabled: !_locked,
      onPressed: _locked
          ? null
          : () => controller.isOpen ? controller.close() : controller.open(),
      onKeyEvent: (node, event) => _handlePillKey(node, event, controller),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final highContrast = MediaQuery.highContrastOf(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: tr('gui.thinking.label'),
      child: MenuAnchor(
        key: const Key('thinking-menu'),
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(t.surfaceRaised),
          surfaceTintColor: WidgetStatePropertyAll(t.surfaceRaised),
          shadowColor: WidgetStatePropertyAll(t.shadowMd.color),
          elevation: WidgetStatePropertyAll(highContrast ? 0.0 : 4.0),
          padding: WidgetStatePropertyAll(EdgeInsets.all(t.space1)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(t.radiusMd),
              side: BorderSide(color: t.borderSubtle),
            ),
          ),
        ),
        menuChildren: _menuChildren(),
        builder: (context, controller, child) =>
            _wrapLoading(t, _pill(context, t, controller)),
      ),
    );
  }

  Widget _wrapLoading(AppTokens t, Widget control) {
    if (!loading) return control;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: control),
        SizedBox(width: t.space2),
        Semantics(
          label: tr('gui.shared.loading'),
          child: SizedBox(
            width: t.iconSm,
            height: t.iconSm,
            child: CircularProgressIndicator(strokeWidth: 2, color: t.primary),
          ),
        ),
      ],
    );
  }
}

class _ThinkingPill extends StatelessWidget {
  const _ThinkingPill({
    required this.text,
    required this.tooltip,
    required this.enabled,
    required this.onPressed,
    required this.onKeyEvent,
  });

  final String text;
  final String tooltip;
  final bool enabled;
  final VoidCallback? onPressed;
  final FocusOnKeyEventCallback onKeyEvent;

  Widget _content(AppTokens t) {
    final fg = enabled ? t.text : t.textDisabled;
    final iconColor = enabled ? t.textMuted : t.textDisabled;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.psychology_outlined, size: t.iconSm, color: iconColor),
        SizedBox(width: t.space1),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: fg,
              fontSize: t.textXs,
              fontWeight: t.weightMedium,
              height: t.leadingTight,
            ),
          ),
        ),
        SizedBox(width: t.space1),
        Icon(Icons.expand_more, size: t.iconSm, color: iconColor),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      key: const Key('thinking-dropdown'),
      container: true,
      button: true,
      enabled: enabled,
      label: text,
      onTap: onPressed,
      excludeSemantics: true,
      child: Tooltip(
        message: tooltip,
        child: FocusRing(
          child: Focus(
            canRequestFocus: enabled,
            debugLabel: 'thinking-dropdown',
            onKeyEvent: onKeyEvent,
            child: Material(
              color: enabled ? t.overlayHover : t.bgDisabled,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onPressed,
                canRequestFocus: false,
                borderRadius: BorderRadius.circular(t.radiusFull),
                hoverColor: t.overlayActive,
                highlightColor: t.overlayActive,
                focusColor: t.focusRing.withValues(alpha: 0),
                splashFactory: NoSplash.splashFactory,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: t.space7),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: t.space3,
                      vertical: t.space1,
                    ),
                    child: _content(t),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ThinkingMenuItem extends StatelessWidget {
  const _ThinkingMenuItem({
    super.key,
    required this.label,
    required this.description,
    required this.selected,
    required this.enabled,
    required this.onPressed,
  });

  final String label;
  final String? description;
  final bool selected;
  final bool enabled;
  final VoidCallback onPressed;

  ButtonStyle _style(AppTokens t) {
    final transparent = t.surface.withValues(alpha: 0);
    return ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(t.space13 * 2, t.space9)),
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: t.space3),
      ),
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (selected) return t.primarySubtle;
        if (states.contains(WidgetState.hovered)) return t.overlayHover;
        return transparent;
      }),
      foregroundColor: WidgetStatePropertyAll(t.text),
      overlayColor: WidgetStatePropertyAll(transparent),
      iconSize: WidgetStatePropertyAll(t.iconSm),
    );
  }

  Widget? _trailing(AppTokens t) {
    if (description == null) return null;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: t.space9 * 4),
      child: Text(
        description!,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: t.textMuted,
          fontSize: t.textXs,
          height: t.leadingTight,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        child: MenuItemButton(
          onPressed: enabled ? onPressed : null,
          style: _style(t),
          leadingIcon: Icon(
            selected ? Icons.check : Icons.circle_outlined,
            size: t.iconSm,
            color: selected ? t.primary : t.textMuted,
          ),
          trailingIcon: _trailing(t),
          child: Text(
            label,
            style: TextStyle(
              color: enabled ? t.text : t.textDisabled,
              fontSize: t.textXs,
              fontWeight: selected ? t.weightSemibold : t.weightMedium,
              height: t.leadingTight,
            ),
          ),
        ),
      ),
    );
  }
}
