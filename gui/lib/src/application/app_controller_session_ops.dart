part of 'app_controller.dart';

extension _AppSessionOps on AppController {
  Future<void> _enqueue(Future<void> Function() action) {
    final next = _serial.then((_) => action());
    _serial = next.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return next;
  }

  Future<void> _bootstrap() async {
    if (_isDisposed) return;
    _isBooting = true;
    _bootError = null;
    _notify();
    try {
      final loaded = await _gateway.loadSettings(_cwd);
      _settings = loaded;
      _themeMode = loaded.theme;
      _language = loaded.language;
      _gateway.setLanguage(_language);
      _needsOnboarding = await _gateway.needsOnboarding(_cwd);
      if (_needsOnboarding) {
        _nav = AppNav.onboarding;
        return;
      }
      await _openSession(resumeSessionId: null);
      _nav = AppNav.chat;
      await sessions.refresh();
    } on Object catch (error) {
      _bootError = _errorText(error);
    } finally {
      _isBooting = false;
      _notify();
    }
  }

  Future<void> _openSession({
    String? resumeSessionId,
    String? modelOverride,
  }) async {
    orchestrator.detach();
    chat.detach();
    final previous = _binding;
    _binding = null;
    if (previous != null) await previous.dispose();
    final request = OpenSessionRequest(
      cwd: _cwd,
      resumeSessionId: resumeSessionId,
      modelOverride: modelOverride,
      askUser: chat.enqueueAskUser,
      onStatus: chat.onStatus,
    );
    final opened = await _gateway.openSession(request);
    if (_isDisposed) {
      await opened.dispose();
      return;
    }
    _binding = opened;
    chat.attach(opened);
    sessions.setActiveSession(opened.sessionId);
    _notify();
  }

  Future<void> _doSwitch(String? sessionId, String? modelOverride) async {
    if (_isDisposed) return;
    try {
      await _openSession(
        resumeSessionId: sessionId,
        modelOverride: modelOverride,
      );
    } on Object catch (error) {
      _bootError = _errorText(error);
      _notify();
      rethrow;
    }
    _nav = AppNav.chat;
    _bootError = null;
    await sessions.refresh();
    _notify();
  }

  Future<void> _doFork() async {
    if (_isDisposed) return;
    final binding = _binding;
    if (binding == null) return;
    try {
      final forkedId = await binding.fork();
      await _openSession(resumeSessionId: forkedId);
      _nav = AppNav.chat;
      _bootError = null;
      await sessions.refresh();
    } on Object catch (error) {
      _bootError = _errorText(error);
    }
    _notify();
  }

  Future<void> _doRewind(int seq) async {
    if (_isDisposed) return;
    final binding = _binding;
    if (binding == null) return;
    final currentId = binding.sessionId;
    try {
      await binding.rewindTo(seq);
      await _openSession(resumeSessionId: currentId);
      _nav = AppNav.chat;
      _bootError = null;
      await sessions.refresh();
    } on Object catch (error) {
      _bootError = _errorText(error);
    }
    _notify();
  }

  Future<void> _doCompleteOnboarding() async {
    if (_isDisposed) return;
    _needsOnboarding = false;
    _nav = AppNav.chat;
    _bootError = null;
    _notify();
    try {
      final loaded = await _gateway.loadSettings(_cwd);
      _settings = loaded;
      _themeMode = loaded.theme;
      _language = loaded.language;
      _gateway.setLanguage(_language);
      await _openSession(resumeSessionId: null);
      await sessions.refresh();
    } on Object catch (error) {
      _bootError = _errorText(error);
    }
    _notify();
  }

  Future<void> _doReloadSettings() async {
    try {
      final loaded = await _gateway.loadSettings(_cwd);
      _settings = loaded;
      _themeMode = loaded.theme;
      _language = loaded.language;
      _gateway.setLanguage(_language);
      _settingsError = null;
    } on Object catch (error) {
      _settingsError = _errorText(error);
    }
    _notify();
  }

  Future<void> _doSaveSettings(GuiSettingsPatch patch) async {
    try {
      await _gateway.saveSettings(patch);
      final loaded = await _gateway.loadSettings(_cwd);
      _settings = loaded;
      _themeMode = loaded.theme;
      _language = loaded.language;
      _gateway.setLanguage(_language);
      _settingsError = null;
    } on Object catch (error) {
      _settingsError = _errorText(error);
    }
    _notify();
  }
}
