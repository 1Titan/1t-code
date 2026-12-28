part of 'onboarding_screen.dart';

/// 引导页各步骤的内容构建（与状态同库，读写同一私有状态）。
extension _OnboardingStepBuilders on _OnboardingScreenState {
  TextStyle _stepHeadingStyle(AppTokens t) => TextStyle(
    color: t.text,
    fontFamily: AppTokens.fontText.first,
    fontFamilyFallback: AppTokens.fallbackText,
    fontSize: t.textSection,
    fontWeight: t.weightSemibold,
    height: t.lineHeightSection / t.textSection,
  );

  Widget _stepHeading(AppTokens t, String key) {
    return Semantics(
      header: true,
      child: Text(tr(key), style: _stepHeadingStyle(t)),
    );
  }

  Widget _providerDivider(AppTokens t) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: t.space3),
      child: SizedBox(height: 1, child: ColoredBox(color: t.divider)),
    );
  }

  List<Widget> _providerRows(AppTokens t) {
    final rows = <Widget>[];
    for (var i = 0; i < OnboardingProvider.values.length; i++) {
      final provider = OnboardingProvider.values[i];
      if (i > 0) rows.add(_providerDivider(t));
      rows.add(
        _ProviderRow(
          key: ValueKey('onboarding-provider-${provider.name}'),
          name: tr('gui.onboarding.provider.${provider.name}'),
          description: tr('gui.onboarding.provider.${provider.name}.desc'),
          selected: _provider == provider,
          autofocus: i == 0,
          focusNode: _providerFocus[i],
          onTap: () => _selectProvider(provider),
          onKeyEvent: (node, event) => _onProviderKey(i, event),
        ),
      );
    }
    return rows;
  }

  Widget _providerStep(AppTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _stepHeading(t, 'gui.onboarding.step.provider'),
        SizedBox(height: t.space3),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _providerRows(t),
        ),
      ],
    );
  }

  Widget _modelField(AppTokens t) {
    return _LabeledField(
      label: tr('gui.settings.model'),
      field: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (hasFocus) {
          if (!hasFocus) _blurModel();
        },
        child: TextField(
          key: const Key('onboarding-model'),
          controller: _modelController,
          onChanged: (_) => _rebuild(() {
            _modelError = null;
            _submitError = null;
          }),
          style: TextStyle(
            color: t.text,
            fontSize: t.textMd,
            fontFamily: AppTokens.fontMono.first,
            fontFamilyFallback: AppTokens.fontMono.skip(1).toList(),
          ),
          decoration: dialogInputDecoration(
            t,
            hintText: tr('gui.dialog.model.manualPlaceholder'),
          ),
        ),
      ),
      error: _modelError,
    );
  }

  Widget _baseUrlField(AppTokens t) {
    return _LabeledField(
      label: tr('gui.onboarding.baseUrl'),
      field: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (hasFocus) {
          if (!hasFocus) _blurBaseUrl();
        },
        child: TextField(
          key: const Key('onboarding-base-url'),
          controller: _baseUrlController,
          keyboardType: TextInputType.url,
          onChanged: (_) => _rebuild(() {
            _baseUrlError = null;
            _submitError = null;
          }),
          style: TextStyle(
            color: t.text,
            fontSize: t.textMd,
            fontFamily: AppTokens.fontMono.first,
            fontFamilyFallback: AppTokens.fontMono.skip(1).toList(),
          ),
          decoration: dialogInputDecoration(t, hintText: 'https://'),
        ),
      ),
      error: _baseUrlError,
    );
  }

  Widget _modelStep(AppTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _stepHeading(t, 'gui.onboarding.step.model'),
        SizedBox(height: t.space5),
        _modelField(t),
        if (_provider == OnboardingProvider.compatible) ...[
          SizedBox(height: t.space5),
          _baseUrlField(t),
        ],
      ],
    );
  }

  Widget _keyInput(AppTokens t) {
    final key = _keyController.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _keyField(t),
        SizedBox(height: t.space2),
        Text(
          tr('gui.onboarding.keySkipHint'),
          style: TextStyle(
            color: t.textMuted,
            fontSize: t.textXs,
            height: t.leadingNormal,
          ),
        ),
        if (key.isNotEmpty) ...[
          SizedBox(height: t.space1),
          Text(
            maskSecret(key),
            style: TextStyle(
              color: t.textMuted,
              fontSize: t.textXs,
              fontFamily: AppTokens.fontMono.first,
              fontFamilyFallback: AppTokens.fontMono.skip(1).toList(),
              fontFeatures: AppTokens.tabularFeatures,
            ),
          ),
        ],
      ],
    );
  }

  Widget _keyField(AppTokens t) {
    final toggleLabel = tr(
      _obscure ? 'gui.onboarding.keyShow' : 'gui.onboarding.keyHide',
    );
    void toggle() => _rebuild(() => _obscure = !_obscure);
    return _LabeledField(
      label: tr('gui.onboarding.step.key'),
      field: TextField(
        key: const Key('onboarding-api-key'),
        controller: _keyController,
        obscureText: _obscure,
        onChanged: (_) => _rebuild(() => _submitError = null),
        style: TextStyle(
          color: t.text,
          fontSize: t.textMd,
          fontFamily: AppTokens.fontMono.first,
          fontFamilyFallback: AppTokens.fontMono.skip(1).toList(),
        ),
        decoration: dialogInputDecoration(
          t,
          hintText: tr('gui.onboarding.keyPlaceholder'),
          suffixIcon: _KeyVisibilityToggle(
            label: toggleLabel,
            obscure: _obscure,
            onPressed: toggle,
          ),
        ),
      ),
      error: null,
    );
  }

  Widget _keyStep(AppTokens t) {
    final env = _apiKeyEnvFor(_provider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _stepHeading(t, 'gui.onboarding.step.key'),
        if (env.isNotEmpty) ...[
          SizedBox(height: t.space2),
          Text(
            env,
            style: TextStyle(
              color: t.textMuted,
              fontSize: t.textCode,
              fontFamily: AppTokens.fontMono.first,
              fontFamilyFallback: AppTokens.fontMono.skip(1).toList(),
              height: t.leadingTight,
            ),
          ),
        ],
        SizedBox(height: t.space5),
        _keyBody(t),
      ],
    );
  }

  Widget _keyBody(AppTokens t) {
    if (_provider == OnboardingProvider.mock) {
      return Text(
        tr('gui.onboarding.keySkipHint'),
        style: TextStyle(
          color: t.textMuted,
          fontSize: t.textMd,
          height: t.leadingNormal,
        ),
      );
    }
    if (_credLoading) {
      return Row(
        children: [
          SizedBox(
            width: t.iconSm,
            height: t.iconSm,
            child: CircularProgressIndicator(strokeWidth: 2, color: t.primary),
          ),
          SizedBox(width: t.space2),
          Text(
            tr('gui.dialog.common.loading'),
            style: TextStyle(color: t.textMuted, fontSize: t.textMd),
          ),
        ],
      );
    }
    final credential = _credential;
    if (credential != null && credential.fromEnvironment) {
      return _DetectedRow(
        message: tr(
          'gui.onboarding.keyDetectedEnv',
          vars: {'name': credential.envName},
        ),
      );
    }
    if (credential != null && credential.fromLocalStore) {
      return _DetectedRow(message: tr('gui.onboarding.keyDetectedLocal'));
    }
    return _keyInput(t);
  }
}
