part of 'settings_page.dart';

/// 设置分区（v3 0 卡片）：标题 15 w600 + 说明 12 muted，行直接铺在 canvas 上，
/// 行间 1px `divider` 分隔，不使用任何圆角描边卡片。
class _SettingsSection extends StatelessWidget {
  const _SettingsSection({
    required this.title,
    required this.desc,
    required this.rows,
  });

  final String title;
  final String? desc;
  final List<Widget> rows;

  Widget _header(AppTokens t) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: t.space2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: TextStyle(
              color: t.text,
              fontSize: t.textSection,
              fontWeight: t.weightSemibold,
              height: t.leadingSnug,
            ),
          ),
          if (desc != null) ...[
            SizedBox(height: 2),
            Text(
              desc!,
              style: TextStyle(
                color: t.textMuted,
                fontSize: t.textMeta,
                height: t.leadingCompact,
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _rowList(AppTokens t) {
    final children = <Widget>[];
    for (var i = 0; i < rows.length; i++) {
      if (i > 0) {
        children.add(
          Padding(
            padding: EdgeInsets.symmetric(horizontal: t.space2),
            child: Divider(height: 1, thickness: 1, color: t.divider),
          ),
        );
      }
      children.add(_HoverRow(child: rows[i]));
    }
    return children;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _header(t),
        SizedBox(height: t.space1),
        ..._rowList(t),
      ],
    );
  }
}

extension _SettingsPageSections on _SettingsPageState {
  Widget _buildForm(AppTokens t, GuiSettings settings) {
    if (!_didInitialScroll) {
      _didInitialScroll = true;
      _scheduleJumpToTop();
    }
    final banner = _saveError ?? widget.controller.settingsError;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= t.breakpointMd;
        final scroll = _buildScroll(t, settings, banner);
        if (wide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: _kNavWidth, child: _buildSideNav(t)),
              Expanded(child: scroll),
            ],
          );
        }
        return Column(
          children: [
            _buildChipBar(t),
            Expanded(child: scroll),
          ],
        );
      },
    );
  }

  Widget _buildSideNav(AppTokens t) {
    return SingleChildScrollView(
      primary: false,
      padding: EdgeInsets.fromLTRB(t.space4, t.space6, t.space2, t.space6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final group in _kGroups)
            _NavItem(
              group: group,
              selected: group.id == _selectedGroup,
              onTap: () => _selectGroup(group.id),
            ),
        ],
      ),
    );
  }

  Widget _buildChipBar(AppTokens t) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.canvas,
        border: Border(bottom: BorderSide(color: t.borderHairline)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: t.space3, vertical: t.space2),
        child: Row(
          children: [
            for (final group in _kGroups)
              _NavChip(
                group: group,
                selected: group.id == _selectedGroup,
                onTap: () => _selectGroup(group.id),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildScroll(AppTokens t, GuiSettings settings, String? banner) {
    return FocusTraversalGroup(
      child: SingleChildScrollView(
        key: const Key('settings-scroll'),
        controller: _scroll,
        primary: false,
        padding: EdgeInsets.fromLTRB(t.space6, t.space6, t.space6, t.space12),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _kContentMaxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (banner != null) ...[
                  _ErrorBanner(
                    key: const Key('settings-save-error'),
                    message: _saveFailedText(banner),
                    onRetry: _retry,
                  ),
                  SizedBox(height: t.space4),
                ],
                _section(t, 'appearance', rows: _appearanceRows(t)),
                SizedBox(height: _kSectionGap),
                _section(t, 'model', rows: _modelRows()),
                SizedBox(height: _kSectionGap),
                _section(t, 'behavior', rows: _behaviorRows(t)),
                SizedBox(height: _kSectionGap),
                _section(t, 'update', rows: _updateRows()),
                SizedBox(height: _kSectionGap),
                _section(t, 'advanced', rows: _advancedRows()),
                SizedBox(height: _kSectionGap),
                _section(t, 'about', rows: _aboutRows(t, settings)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _section(AppTokens t, String id, {required List<Widget> rows}) {
    final group = _kGroups.firstWhere((item) => item.id == id);
    return KeyedSubtree(
      key: _sectionKeys[id],
      child: _SettingsSection(
        title: tr(group.labelKey),
        desc: _maybeTr(group.descKey),
        rows: rows,
      ),
    );
  }

  List<Widget> _appearanceRows(AppTokens t) => [
    _FormRow(
      label: tr('gui.settings.theme'),
      control: _SegmentedControl<AppThemeMode>(
        values: AppThemeMode.values,
        selected: _theme,
        labelOf: _themeLabel,
        keyOf: (mode) => Key('settings-theme-${mode.jsonValue}'),
        onSelected: _selectTheme,
      ),
    ),
    _FormRow(
      label: tr('gui.settings.language'),
      control: _SegmentedControl<AppLanguage>(
        values: AppLanguage.values,
        selected: _language,
        labelOf: _languageLabel,
        keyOf: (language) => Key('settings-language-${language.code}'),
        onSelected: _selectLanguage,
      ),
    ),
  ];

  List<Widget> _modelRows() => [
    _field('provider', tr('gui.settings.provider')),
    _field('model', tr('gui.settings.model')),
    _field('baseUrl', tr('gui.settings.baseUrl')),
    _field('apiKeyEnv', tr('gui.settings.apiKeyEnv')),
  ];

  List<Widget> _behaviorRows(AppTokens t) => [
    _FormRow(
      label: tr('gui.settings.permissionMode'),
      topAlign: true,
      control: _PermissionPicker(
        selected: _permissionMode,
        onSelected: (option) => _update(() => _permissionMode = option),
      ),
    ),
    _field('maxTurns', tr('gui.settings.maxTurns')),
    _SwitchRow(
      label: tr('gui.settings.autoCompact'),
      value: _autoCompact,
      switchKey: const Key('settings-switch-autoCompact'),
      onChanged: _selectAutoCompact,
    ),
    _field(
      'compactThreshold',
      tr('gui.settings.compactThreshold'),
      enabled: _autoCompact,
    ),
    _SwitchRow(
      label: tr('gui.settings.sandbox'),
      value: _sandbox,
      switchKey: const Key('settings-switch-sandbox'),
      onChanged: (value) => _update(() => _sandbox = value),
    ),
    _SwitchRow(
      label: tr('gui.settings.allowPrivateFetch'),
      value: _allowPrivateFetch,
      switchKey: const Key('settings-switch-allowPrivateFetch'),
      onChanged: (value) => _update(() => _allowPrivateFetch = value),
    ),
    _field(
      'allowedDirs',
      tr('gui.settings.allowedDirs'),
      minLines: 2,
      maxLines: 4,
    ),
  ];

  List<Widget> _updateRows() => [
    _field('updateUrl', tr('gui.settings.updateUrl')),
  ];

  List<Widget> _advancedRows() => [
    _field('outputStyle', tr('gui.settings.outputStyle')),
    _field('searchUrl', tr('gui.settings.searchUrl')),
  ];

  List<Widget> _aboutRows(AppTokens t, GuiSettings settings) => [
    _DefinitionRow(
      label: '1t-code',
      value: Text(
        'v$_kAppVersion',
        style: TextStyle(
          color: t.textMuted,
          fontSize: t.textMeta,
          fontFamily: AppTokens.fontMono.first,
          fontFamilyFallback: AppTokens.fontMono.skip(1).toList(),
          fontFeatures: AppTokens.tabularFeatures,
          height: t.leadingCompact,
        ),
      ),
    ),
    _DefinitionRow(
      label: tr('gui.settings.loadedFrom'),
      value: _ReadOnlyPaths(paths: settings.loadedFrom),
    ),
  ];

  Widget _field(
    String field,
    String label, {
    int? minLines,
    int maxLines = 1,
    bool enabled = true,
  }) {
    final errorKey = _errors[field];
    final input = _SettingsField(
      key: Key('settings-field-$field'),
      controller: _textControllers[field]!,
      focusNode: _focusNodes[field],
      label: label,
      errorText: errorKey == null ? null : _errorText(errorKey),
      errorKey: Key('settings-error-$field'),
      minLines: minLines,
      maxLines: maxLines,
      enabled: enabled,
    );
    final anchor = _fieldKeys[field];
    return anchor == null ? input : KeyedSubtree(key: anchor, child: input);
  }
}
