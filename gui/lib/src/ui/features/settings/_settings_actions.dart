part of 'settings_page.dart';

extension _SettingsPageActions on _SettingsPageState {
  GuiSettingsDraft _draft() => GuiSettingsDraft(
    theme: _theme,
    language: _language,
    provider: _textControllers['provider']!.text,
    model: _textControllers['model']!.text,
    baseUrl: _textControllers['baseUrl']!.text,
    apiKeyEnv: _textControllers['apiKeyEnv']!.text,
    permissionMode: _permissionMode.label,
    maxTurns: _textControllers['maxTurns']!.text,
    autoCompact: _autoCompact,
    compactThreshold: _textControllers['compactThreshold']!.text,
    sandbox: _sandbox,
    allowPrivateFetch: _allowPrivateFetch,
    allowedDirs: _textControllers['allowedDirs']!.text,
    updateUrl: _textControllers['updateUrl']!.text,
    outputStyle: _textControllers['outputStyle']!.text,
    searchUrl: _textControllers['searchUrl']!.text,
  );

  bool get _dirty {
    final settings = widget.controller.settings;
    if (settings == null) return false;
    final baseline = _draftFromSettings(
      settings,
      theme: widget.controller.themeMode,
      language: widget.controller.language,
    );
    return !_sameDraft(_draft(), baseline);
  }

  void _scheduleJumpToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.jumpTo(0);
    });
  }

  void _scrollToSection(String id) {
    if (id == _kGroups.first.id) {
      if (!_scroll.hasClients) return;
      final reduce = MediaQuery.disableAnimationsOf(context);
      final duration = reduce
          ? Duration.zero
          : const Duration(milliseconds: 200);
      _scroll.animateTo(0, duration: duration, curve: Curves.easeOut);
      return;
    }
    final anchor = _sectionKeys[id]?.currentContext;
    if (anchor == null) return;
    final reduce = MediaQuery.disableAnimationsOf(anchor);
    Scrollable.ensureVisible(
      anchor,
      alignment: 0,
      duration: reduce ? Duration.zero : const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  void _selectGroup(String id) {
    if (_selectedGroup != id) _update(() => _selectedGroup = id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scrollToSection(id);
    });
  }

  void _syncFromController() {
    final settings = widget.controller.settings;
    if (settings == null || identical(settings, _syncedSettings)) return;
    _syncedSettings = settings;
    _applySettings(settings);
  }

  void _applySettings(GuiSettings settings) {
    _applying = true;
    try {
      _textControllers['provider']!.text = settings.provider;
      _textControllers['model']!.text = settings.model;
      _textControllers['baseUrl']!.text = settings.baseUrl ?? '';
      _textControllers['apiKeyEnv']!.text = settings.apiKeyEnv ?? '';
      _textControllers['maxTurns']!.text = '${settings.maxTurns}';
      _textControllers['compactThreshold']!.text =
          '${settings.compactThreshold}';
      _textControllers['allowedDirs']!.text = settings.allowedDirs.join('\n');
      _textControllers['updateUrl']!.text = settings.updateUrl ?? '';
      _textControllers['outputStyle']!.text = settings.outputStyle ?? '';
      _textControllers['searchUrl']!.text = settings.searchUrl ?? '';
    } finally {
      _applying = false;
    }
    _theme = widget.controller.themeMode;
    _language = widget.controller.language;
    _permissionMode = settings.permissionMode;
    _autoCompact = settings.autoCompact;
    _sandbox = settings.sandbox;
    _allowPrivateFetch = settings.allowPrivateFetch;
    _errors = {};
    _saveError = null;
  }

  void _onControllerChanged() {
    if (!mounted) return;
    final settings = widget.controller.settings;
    if (settings == null || identical(settings, _syncedSettings)) return;
    _update(_syncFromController);
  }

  void _onTextChanged(String field) {
    if (_applying || !mounted) return;
    _update(() {
      if (_errors.containsKey(field)) {
        _errors = Map<String, String>.of(_errors)..remove(field);
      }
      if (_saveError != null) _saveError = null;
    });
  }

  void _onBlur(String field, FocusNode node) {
    if (!node.hasFocus) _validateField(field);
  }

  void _validateField(String field) {
    if (!mounted) return;
    final key = validateGuiSettings(_draft())[field];
    if (key == null) {
      if (!_errors.containsKey(field)) return;
      _update(() => _errors = Map<String, String>.of(_errors)..remove(field));
      return;
    }
    if (_errors[field] == key) return;
    _update(() => _errors = {..._errors, field: key});
  }

  void _selectAutoCompact(bool value) {
    _update(() {
      _autoCompact = value;
      if (!value && _errors.containsKey('compactThreshold')) {
        _errors = Map<String, String>.of(_errors)..remove('compactThreshold');
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final draft = _draft();
    final errors = validateGuiSettings(draft);
    if (errors.isNotEmpty) {
      _update(() {
        _errors = errors;
        _saveError = null;
      });
      _revealField(errors.keys.first);
      return;
    }
    final patch = draft.toPatch();
    _update(() {
      _saving = true;
      _errors = {};
      _saveError = null;
    });
    await widget.controller.saveSettings(patch);
    if (!mounted) return;
    final error = widget.controller.settingsError;
    _update(() {
      _saving = false;
      _saveError = error;
    });
    if (error == null) {
      _showSaved();
    } else {
      _announce(_saveFailedText(error));
    }
  }

  void _showSaved() {
    final message = tr('gui.settings.saved');
    _announce(message);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 3)),
    );
  }

  Future<void> _selectTheme(AppThemeMode mode) async {
    if (_theme == mode) return;
    _update(() => _theme = mode);
    await widget.controller.setThemeMode(mode);
    if (!mounted) return;
    final error = widget.controller.settingsError;
    _update(() {
      if (error != null) _theme = widget.controller.themeMode;
    });
    if (error != null) _announce(_saveFailedText(error));
  }

  Future<void> _selectLanguage(AppLanguage language) async {
    if (_language == language) return;
    _update(() => _language = language);
    await widget.controller.setLanguage(language);
    if (!mounted) return;
    final error = widget.controller.settingsError;
    _update(() {
      if (error != null) _language = widget.controller.language;
    });
    if (error != null) _announce(_saveFailedText(error));
  }

  Future<void> _discard() async {
    if (!_dirty) return;
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (_) => ConfirmDialog(
        title: tr('gui.settings.discard.title'),
        confirmLabel: tr('gui.settings.discard.confirm'),
        cancelLabel: tr('gui.settings.discard.keepEditing'),
        tone: ConfirmTone.primary,
        onConfirm: () {},
      ),
    );
    if (confirmed == true && mounted) _revert();
  }

  void _revert() {
    final settings = widget.controller.settings;
    if (settings == null) return;
    _update(() => _applySettings(settings));
  }

  Future<void> _handleBack() async {
    if (_dirty) {
      await _discard();
      if (!mounted || _dirty) return;
    }
    final onBack = widget.onBack;
    if (onBack != null) {
      onBack();
    } else {
      widget.controller.setNav(AppNav.chat);
    }
  }

  void _retry() {
    if (_saveError != null) {
      _save();
      return;
    }
    widget.controller.reloadSettings();
  }

  void _revealField(String field) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final anchor = _fieldKeys[field]?.currentContext;
      if (anchor != null) {
        final reduce = MediaQuery.disableAnimationsOf(anchor);
        Scrollable.ensureVisible(
          anchor,
          duration: reduce ? Duration.zero : const Duration(milliseconds: 200),
          alignment: 0.2,
        );
      }
      _focusNodes[field]?.requestFocus();
    });
  }

  void _announce(String message) {
    SemanticsService.sendAnnouncement(
      View.of(context),
      message,
      Directionality.of(context),
    );
  }
}
