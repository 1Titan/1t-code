part of 'onboarding_screen.dart';

/// 引导页各步骤的内容构建（与状态同库，读写同一私有状态）。
extension _OnboardingStepBuilders on _OnboardingScreenState {
  List<Widget> _providerCards() {
    final cards = <Widget>[];
    for (var i = 0; i < OnboardingProvider.values.length; i++) {
      final provider = OnboardingProvider.values[i];
      cards.add(
        _ProviderCard(
          key: ValueKey('onboarding-provider-${provider.name}'),
          name: tr('gui.onboarding.provider.${provider.name}'),
          description: tr('gui.onboarding.provider.${provider.name}.desc'),
          icon: _providerIcon(provider),
          selected: _provider == provider,
          autofocus: i == 0,
          focusNode: _providerFocus[i],
          onTap: () => _selectProvider(provider),
          onKeyEvent: (node, event) => _onProviderKey(i, event),
        ),
      );
    }
    return cards;
  }

  Widget _providerGrid(AppTokens t, List<Widget> cards) {
    final gap = t.space3;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 420) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) SizedBox(height: gap),
                cards[i],
              ],
            ],
          );
        }
        final cardWidth = (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final card in cards) SizedBox(width: cardWidth, child: card),
          ],
        );
      },
    );
  }

  Widget _providerStep(AppTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            tr('gui.onboarding.step.provider'),
            style: TextStyle(
              color: t.text,
              fontSize: t.textTitle,
              fontWeight: t.weightSemibold,
              height: t.lineHeightXl / t.textTitle,
            ),
          ),
        ),
        SizedBox(height: t.space4),
        _providerGrid(t, _providerCards()),
      ],
    );
  }

  IconData _providerIcon(OnboardingProvider provider) => switch (provider) {
    OnboardingProvider.anthropic => Icons.auto_awesome,
    OnboardingProvider.openai => Icons.memory,
    OnboardingProvider.compatible => Icons.hub_outlined,
    OnboardingProvider.mock => Icons.science_outlined,
  };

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
          style: TextStyle(color: t.text, fontSize: t.textMd),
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
          style: TextStyle(color: t.text, fontSize: t.textMd),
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
        Semantics(
          header: true,
          child: Text(
            tr('gui.onboarding.step.model'),
            style: TextStyle(
              color: t.text,
              fontSize: t.textTitle,
              fontWeight: t.weightSemibold,
              height: t.lineHeightXl / t.textTitle,
            ),
          ),
        ),
        SizedBox(height: t.space4),
        _modelField(t),
        if (_provider == OnboardingProvider.compatible) ...[
          SizedBox(height: t.space4),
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
              fontFamily: AppTokens.fontMono.join(','),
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
        style: TextStyle(color: t.text, fontSize: t.textMd),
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
        Semantics(
          header: true,
          child: Text(
            tr('gui.onboarding.step.key'),
            style: TextStyle(
              color: t.text,
              fontSize: t.textTitle,
              fontWeight: t.weightSemibold,
              height: t.lineHeightXl / t.textTitle,
            ),
          ),
        ),
        if (env.isNotEmpty) ...[
          SizedBox(height: t.space2),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: t.space2, vertical: 4),
              decoration: BoxDecoration(
                color: t.codeBackground,
                borderRadius: BorderRadius.circular(t.radiusSm),
                border: Border.all(color: t.codeBorder),
              ),
              child: Text(
                env,
                style: TextStyle(
                  color: t.text,
                  fontSize: t.textCode,
                  fontFamily: AppTokens.fontMono.join(','),
                ),
              ),
            ),
          ),
        ],
        SizedBox(height: t.space4),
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
