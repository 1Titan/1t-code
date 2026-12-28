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
part '_settings_sections.dart';

/// 设置页：0 卡片两栏分组编辑用户级设置；主题/语言即时切换，其余字段草稿
/// 校验后保存，保存栏仅在存在未保存更改时出现。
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
        final showFooter = settings != null && (_dirty || _saving);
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
                if (showFooter) _buildFooter(t),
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
              height: t.leadingCompact,
            ),
          ),
        ),
        Text(
          tr('gui.settings.subtitle'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: t.textMuted,
            fontSize: t.textMeta,
            height: t.leadingCompact,
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(AppTokens t) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.toolbarBg,
        border: Border(bottom: BorderSide(color: t.borderHairline)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _kHeaderMinHeight),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: t.space3,
            vertical: t.space1,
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
              SizedBox(width: t.space2),
              Expanded(child: _headerTitles(t)),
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

  Widget _unsavedHint(AppTokens t) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: t.warningText,
            shape: BoxShape.circle,
          ),
        ),
        SizedBox(width: t.space2),
        Flexible(
          child: Text(
            tr('gui.settings.unsaved'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.warningText,
              fontSize: t.textMeta,
              height: t.leadingCompact,
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _footerButtons(bool canEdit, bool dirty) => [
    AppButton(
      key: const Key('settings-discard'),
      label: tr('gui.settings.discard.confirm'),
      variant: AppButtonVariant.ghost,
      size: AppButtonSize.medium,
      onPressed: canEdit && dirty ? _discard : null,
    ),
    SizedBox(width: 8),
    AppButton(
      key: const Key('settings-save'),
      label: tr('gui.settings.save'),
      size: AppButtonSize.medium,
      loading: _saving,
      onPressed: canEdit ? _save : null,
    ),
  ];

  Widget _footerContent(AppTokens t, bool canEdit, bool dirty, double width) {
    final buttons = _footerButtons(canEdit, dirty);
    if (width >= t.breakpointSm) {
      return Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: dirty ? _unsavedHint(t) : const SizedBox.shrink(),
            ),
          ),
          SizedBox(width: t.space2),
          ...buttons,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dirty) _unsavedHint(t),
        if (dirty) SizedBox(height: t.space2),
        Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: t.space2,
          children: buttons,
        ),
      ],
    );
  }

  Widget _buildFooter(AppTokens t) {
    final canEdit = !_saving;
    final dirty = _dirty;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(top: BorderSide(color: t.borderHairline)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _kFooterMinHeight),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: t.space4,
            vertical: t.space2,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) =>
                _footerContent(t, canEdit, dirty, constraints.maxWidth),
          ),
        ),
      ),
    );
  }
}
