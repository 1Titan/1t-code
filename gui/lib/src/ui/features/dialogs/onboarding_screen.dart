import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/domain.dart';
import '../../../application/application.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';
import '_dialog_common.dart';

part '_onboarding_model.dart';
part '_onboarding_hero.dart';
part '_onboarding_parts.dart';
part '_onboarding_steps.dart';

/// 首次运行引导页：三步选择提供方、模型端点与 API Key，可跳过。
class OnboardingScreen extends StatefulWidget {
  /// 创建首次引导页。
  const OnboardingScreen({
    super.key,
    required this.onSubmit,
    required this.onSkip,
    this.checkCredential,
  });

  /// 保存配置并进入主界面的回调；抛出异常时保留输入并内联报错。
  final Future<void> Function(OnboardingDraft draft) onSubmit;

  /// 跳过的回调。
  final VoidCallback onSkip;

  /// 探测环境变量/本地凭据的可选回调。
  final Future<CredentialStatus> Function(String envName)? checkCredential;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final TextEditingController _modelController = TextEditingController(
    text: _defaultModelFor(OnboardingProvider.anthropic),
  );
  final TextEditingController _baseUrlController = TextEditingController();
  final TextEditingController _keyController = TextEditingController();
  final List<FocusNode> _providerFocus = List.generate(
    OnboardingProvider.values.length,
    (i) => FocusNode(debugLabel: 'onboarding-provider-$i'),
  );

  int _step = 0;
  OnboardingProvider _provider = OnboardingProvider.anthropic;
  bool _obscure = true;
  String? _modelError;
  String? _baseUrlError;
  String? _submitError;
  bool _submitting = false;
  bool _credLoading = false;
  CredentialStatus? _credential;
  int _credToken = 0;

  @override
  void dispose() {
    _modelController.dispose();
    _baseUrlController.dispose();
    _keyController.dispose();
    for (final node in _providerFocus) {
      node.dispose();
    }
    super.dispose();
  }

  void _rebuild(VoidCallback change) {
    if (mounted) setState(change);
  }

  void _selectProvider(OnboardingProvider provider) {
    if (_provider == provider) return;
    setState(() {
      _provider = provider;
      _modelController.text = _defaultModelFor(provider);
      _modelError = null;
      _baseUrlError = null;
      _submitError = null;
      _credential = null;
      _credLoading = false;
      _credToken++;
    });
  }

  KeyEventResult _onProviderKey(int index, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final delta = switch (key) {
      LogicalKeyboardKey.arrowRight || LogicalKeyboardKey.arrowDown => 1,
      LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowUp => -1,
      _ => 0,
    };
    if (delta == 0) return KeyEventResult.ignored;
    final count = OnboardingProvider.values.length;
    final target = (index + delta + count) % count;
    _providerFocus[target].requestFocus();
    _selectProvider(OnboardingProvider.values[target]);
    return KeyEventResult.handled;
  }

  bool _validateModelStep() {
    final model = _modelController.text.trim();
    final modelError = model.isEmpty
        ? tr('gui.onboarding.modelRequired')
        : null;
    String? baseUrlError;
    if (_provider == OnboardingProvider.compatible) {
      final raw = _baseUrlController.text.trim();
      baseUrlError = _isValidBaseUrl(raw)
          ? null
          : tr('gui.onboarding.baseUrlInvalid');
    }
    setState(() {
      _modelError = modelError;
      _baseUrlError = baseUrlError;
    });
    return modelError == null && baseUrlError == null;
  }

  void _blurModel() {
    final empty = _modelController.text.trim().isEmpty;
    final error = empty ? tr('gui.onboarding.modelRequired') : null;
    if (error != _modelError) setState(() => _modelError = error);
  }

  void _blurBaseUrl() {
    if (_provider != OnboardingProvider.compatible) return;
    final ok = _isValidBaseUrl(_baseUrlController.text.trim());
    final error = ok ? null : tr('gui.onboarding.baseUrlInvalid');
    if (error != _baseUrlError) setState(() => _baseUrlError = error);
  }

  void _next() {
    if (_step == 0) {
      setState(() => _step = 1);
      return;
    }
    if (_step == 1) {
      if (!_validateModelStep()) return;
      setState(() => _step = 2);
      _startCredentialCheck();
    }
  }

  void _back() {
    if (_step == 0) return;
    setState(() {
      _step -= 1;
      _submitError = null;
    });
  }

  void _startCredentialCheck() {
    final provider = _provider;
    final check = widget.checkCredential;
    if (provider == OnboardingProvider.mock || check == null) return;
    final token = ++_credToken;
    setState(() {
      _credLoading = true;
      _credential = null;
    });
    unawaited(_runCredentialCheck(provider, token, check));
  }

  Future<void> _runCredentialCheck(
    OnboardingProvider provider,
    int token,
    Future<CredentialStatus> Function(String envName) check,
  ) async {
    try {
      final status = await check(_apiKeyEnvFor(provider));
      if (!mounted || token != _credToken) return;
      setState(() {
        _credLoading = false;
        _credential = status;
      });
    } on Object {
      if (!mounted || token != _credToken) return;
      setState(() => _credLoading = false);
    }
  }

  OnboardingDraft _draft() {
    final isMock = _provider == OnboardingProvider.mock;
    final model = _modelController.text.trim();
    return OnboardingDraft(
      provider: _provider,
      model: isMock && model.isEmpty ? 'mock-1' : model,
      baseUrl: _provider == OnboardingProvider.compatible
          ? _baseUrlController.text.trim()
          : null,
      apiKey: isMock ? '' : _keyController.text.trim(),
    );
  }

  Future<void> _finish() async {
    if (_submitting) return;
    if (!_validateModelStep()) {
      setState(() => _step = 1);
      return;
    }
    final draft = _draft();
    setState(() {
      _submitting = true;
      _submitError = null;
    });
    try {
      await widget.onSubmit(draft);
      if (!mounted) return;
      setState(() => _submitting = false);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = tr(
          'gui.onboarding.saveFailed',
          vars: {'error': describeDialogError(error)},
        );
      });
    }
  }

  Widget _stepContent(AppTokens t) => switch (_step) {
    0 => _providerStep(t),
    1 => _modelStep(t),
    _ => _keyStep(t),
  };

  Widget _heading(AppTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            tr('gui.onboarding.title'),
            style: TextStyle(
              color: t.text,
              fontFamily: AppTokens.fontDisplay.first,
              fontFamilyFallback: AppTokens.fallbackDisplay,
              fontSize: _onboardingTitleSize,
              fontWeight: t.weightSemibold,
              height: _onboardingTitleHeight / _onboardingTitleSize,
            ),
          ),
        ),
        SizedBox(height: t.space1),
        Text(
          tr('gui.onboarding.tagline'),
          style: TextStyle(
            color: t.textMuted,
            fontFamily: AppTokens.fontText.first,
            fontFamilyFallback: AppTokens.fallbackText,
            fontSize: t.textCode,
            height: t.leadingNormal,
          ),
        ),
      ],
    );
  }

  Widget _form(AppTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _OnboardingStepper(step: _step),
        SizedBox(height: t.space6),
        _heading(t),
        SizedBox(height: t.space6),
        _stepContent(t),
        if (_submitError != null) ...[
          SizedBox(height: t.space4),
          DialogErrorBanner(message: _submitError!),
        ],
        SizedBox(height: t.space6),
        _OnboardingFooter(
          step: _step,
          submitting: _submitting,
          onBack: _back,
          onNext: _next,
          onFinish: _finish,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      backgroundColor: t.canvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _OnboardingTopBar(onSkip: widget.onSkip),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final topPad = (constraints.maxHeight * 0.10).clamp(
                    t.space4,
                    96.0,
                  );
                  return SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      t.space6,
                      topPad,
                      t.space6,
                      t.space8,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: _form(t),
                      ),
                    ),
                  );
                },
              ),
            ),
            _OnboardingVersion(t: t, label: _appVersionLabel),
          ],
        ),
      ),
    );
  }
}
