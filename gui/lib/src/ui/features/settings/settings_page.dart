import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../../application/application.dart';
import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';

part '_settings_support.dart';
part '_settings_fields.dart';
part '_settings_nav.dart';
part '_settings_widgets.dart';
part '_settings_actions.dart';
part '_settings_cards.dart';

/// 设置页：两栏分组编辑用户级设置，主题/语言即时切换，校验后保存。
class SettingsPage extends StatefulWidget {
  /// 创建设置页；[onBack] 缺省时通过 [AppController.setNav] 返回聊天页。
  const SettingsPage({super.key, required this.controller, this.onBack});

  /// 应用控制器：提供设置、主题、语言与保存入口。
  final AppController controller;

  /// 返回/关闭回调。
  final VoidCallback? onBack;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final Map<String, TextEditingController> _textControllers = {};
  final Map<String, FocusNode> _focusNodes = {};
  final Map<String, GlobalKey> _fieldKeys = {
    for (final field in _kOrderedFields) field: GlobalKey(),
  };
  final Map<String, GlobalKey> _sectionKeys = {
    for (final group in _kGroups) group.id: GlobalKey(),
  };
  final ScrollController _scroll = ScrollController();

  GuiSettings? _syncedSettings;
  bool _applying = false;
  bool _saving = false;
  bool _didInitialScroll = false;
  bool _autoCompact = true;
  bool _sandbox = true;
  bool _allowPrivateFetch = false;
  String _selectedGroup = 'appearance';
  AppThemeMode _theme = AppThemeMode.system;
  AppLanguage _language = AppLanguage.system;
  PermissionModeOption _permissionMode = PermissionModeOption.defaultMode;
  Map<String, String> _errors = {};
  String? _saveError;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    _createInputState();
    _syncFromController();
    _scheduleJumpToTop();
  }

  @override
  void didUpdateWidget(covariant SettingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.controller, widget.controller)) return;
    oldWidget.controller.removeListener(_onControllerChanged);
    widget.controller.addListener(_onControllerChanged);
    _syncedSettings = null;
    _didInitialScroll = false;
    _syncFromController();
    _scheduleJumpToTop();
  }

  void _update(VoidCallback change) => setState(change);

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _scroll.dispose();
    for (final controller in _textControllers.values) {
      controller.dispose();
    }
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  void _createInputState() {
    for (final field in _kTextFieldNames) {
      final controller = TextEditingController();
      controller.addListener(() => _onTextChanged(field));
      _textControllers[field] = controller;
    }
    for (final field in _kOrderedFields) {
      final node = FocusNode(debugLabel: 'settings-$field');
      node.addListener(() => _onBlur(field, node));
      _focusNodes[field] = node;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final t = context.tokens;
        final settings = widget.controller.settings;
        return Scaffold(
          backgroundColor: t.canvas,
          body: SafeArea(
            child: Column(
              children: [
                _buildHeader(t),
                Expanded(
                  child: settings == null
                      ? _buildUnloaded()
                      : _buildForm(t, settings),
                ),
                if (settings != null) _buildFooter(t),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _headerTitles(AppTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(
            tr('gui.settings.title'),
            key: const Key('settings-title'),
            style: TextStyle(
              color: t.text,
              fontSize: t.textTitle,
              fontWeight: t.weightSemibold,
              height: t.leadingTight,
            ),
          ),
        ),
        Text(
          tr('gui.settings.subtitle'),
          style: TextStyle(
            color: t.textMuted,
            fontSize: t.textMeta,
            fontWeight: t.weightMedium,
            height: t.leadingCompact,
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(AppTokens t) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.canvas,
        border: Border(bottom: BorderSide(color: t.borderSubtle)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _kHeaderMinHeight),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: t.space8,
            vertical: t.space2,
          ),
          child: Row(
            children: [
              AppIconButton(
                key: const Key('settings-back'),
                icon: Icons.arrow_back,
                iconSize: 18,
                color: t.text,
                tooltip: tr('gui.settings.back'),
                onPressed: _handleBack,
              ),
              SizedBox(width: t.space3),
              Expanded(child: _headerTitles(t)),
              SizedBox(width: t.space3),
              Text(
                'v$_kAppVersion',
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: t.textMeta,
                  height: t.leadingCompact,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUnloaded() {
    final error =
        widget.controller.settingsError ?? widget.controller.bootError;
    if (error == null) {
      return const Center(child: LoadingState());
    }
    return ErrorState(
      title: tr('gui.settings.title'),
      message: _saveFailedText(error),
      onRetry: widget.controller.settingsError != null
          ? widget.controller.reloadSettings
          : widget.controller.retryBootstrap,
    );
  }

  List<Widget> _footerButtons() {
    final canEdit = !_saving;
    return [
      AppButton(
        key: const Key('settings-discard'),
        label: tr('gui.settings.discard.confirm'),
        variant: AppButtonVariant.secondary,
        onPressed: canEdit && _dirty ? _discard : null,
      ),
      AppButton(
        key: const Key('settings-save'),
        label: tr('gui.settings.save'),
        loading: _saving,
        onPressed: canEdit ? _save : null,
      ),
    ];
  }

  Widget _buildFooter(AppTokens t) {
    final dirty = _dirty;
    final buttons = _footerButtons();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(top: BorderSide(color: t.borderSubtle)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _kFooterMinHeight),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: t.space8,
            vertical: t.space2,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _kContentMaxWidth),
              child: LayoutBuilder(
                builder: (context, constraints) =>
                    constraints.maxWidth >= _kFooterRowBreakpoint
                    ? _footerRow(t, dirty, buttons)
                    : _footerWrap(t, dirty, buttons),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _unsavedBadge(AppTokens t) => StatusBadge(
    label: tr('gui.settings.unsaved'),
    tone: BadgeTone.warning,
    icon: Icons.edit_outlined,
  );

  Widget _footerRow(AppTokens t, bool dirty, List<Widget> buttons) {
    return Row(
      children: [
        if (dirty) _unsavedBadge(t),
        const Spacer(),
        for (var i = 0; i < buttons.length; i++) ...[
          if (i > 0) SizedBox(width: t.space2),
          buttons[i],
        ],
      ],
    );
  }

  Widget _footerWrap(AppTokens t, bool dirty, List<Widget> buttons) {
    return Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: t.space2,
      runSpacing: t.space2,
      children: [if (dirty) _unsavedBadge(t), ...buttons],
    );
  }
}
