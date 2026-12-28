part of 'chat_controller.dart';

extension _ChatSlashDispatch on ChatController {
  Future<SlashCommandResult> _dispatchSlash(String input) async {
    _lastCommandError = null;
    final raw = input.trim();
    if (!raw.startsWith('/')) {
      return _slashError(null, 'gui.composer.error.unknownCommand');
    }
    final body = raw.substring(1).trim();
    if (body.isEmpty) {
      return _slashError(null, 'gui.composer.error.unknownCommand');
    }
    final separator = body.indexOf(RegExp(r'\s'));
    final name = (separator < 0 ? body : body.substring(0, separator))
        .toLowerCase();
    final args = separator < 0 ? '' : body.substring(separator + 1).trim();
    final builtin = findSlashCommand(name);
    if (builtin == null) return _dispatchCustom(name, args);
    if (isRunning && !builtin.runsWhileBusy) {
      return _slashError(builtin.id, 'gui.composer.error.busy');
    }
    return _dispatchBuiltin(builtin.id, args);
  }

  Future<SlashCommandResult> _dispatchBuiltin(String id, String args) async {
    final info = _infoKindFor(id);
    if (info != null) {
      requestDialog(
        ChatDialogRequest(
          kind: ChatDialogKind.values.byName(info.name),
          infoKind: info,
        ),
      );
      return _slashResult(id, openedDialog: true);
    }
    return _dispatchAction(id, args);
  }

  Future<SlashCommandResult> _dispatchAction(String id, String args) async {
    switch (id) {
      case 'clear':
        return _slashClear();
      case 'new':
        return _slashNew();
      case 'mode':
        return _slashMode(args);
      case 'model':
        return _slashModel(args);
      case 'thinking':
        return _slashThinking(args);
      case 'resume':
        return _slashResume(args);
      case 'compact':
        return _slashCompact();
      case 'orchestrator':
        return _slashOrchestrator(args);
      case 'exit':
        requestDialog(
          const ChatDialogRequest(kind: ChatDialogKind.quitConfirm),
        );
        return _slashResult(id, openedDialog: true);
      default:
        return _slashError(id, 'gui.composer.error.unknownCommand');
    }
  }

  Future<SlashCommandResult> _slashClear() async {
    final count = _transcript.items.length;
    if (count == 0) {
      await clearTranscript();
      return _slashResult('clear');
    }
    requestDialog(
      ChatDialogRequest(kind: ChatDialogKind.clearConfirm, count: count),
    );
    return _slashResult('clear', openedDialog: true);
  }

  Future<SlashCommandResult> _slashNew() async {
    try {
      await _host.newSession();
    } on Object catch (error) {
      return _slashError(
        'new',
        _readableError(error, 'gui.shared.error.unknown'),
      );
    }
    return _slashResult('new');
  }

  Future<SlashCommandResult> _slashMode(String args) async {
    if (args.isEmpty) {
      requestDialog(const ChatDialogRequest(kind: ChatDialogKind.modeMenu));
      return _slashResult('mode', openedDialog: true);
    }
    if (args.toLowerCase() == 'orchestrator') {
      await _startOrchestratorStandby();
      return _slashResult('mode');
    }
    final target = _findMode(args);
    if (target == null) {
      return _slashError('mode', 'gui.composer.error.unknownCommand');
    }
    await setMode(target);
    return _slashResult('mode');
  }

  Future<SlashCommandResult> _slashModel(String args) async {
    if (args.isEmpty) {
      requestDialog(const ChatDialogRequest(kind: ChatDialogKind.modelPicker));
      return _slashResult('model', openedDialog: true);
    }
    await setModel(args);
    return _slashResult('model');
  }

  Future<SlashCommandResult> _slashThinking(String args) async {
    if (args.isEmpty) {
      requestDialog(
        const ChatDialogRequest(kind: ChatDialogKind.thinkingSelector),
      );
      return _slashResult('thinking', openedDialog: true);
    }
    final target = _findThinking(args);
    if (target == null) {
      return _slashError('thinking', 'gui.composer.error.unknownCommand');
    }
    await setThinkingLevel(target);
    return _slashResult('thinking');
  }

  Future<SlashCommandResult> _slashResume(String args) async {
    _host.openSessionPicker(args.isEmpty ? null : args);
    return _slashResult('resume', openedDialog: true);
  }

  Future<SlashCommandResult> _slashCompact() async {
    await compact();
    return _slashResult('compact');
  }

  Future<SlashCommandResult> _slashOrchestrator(String args) async {
    if (args.isEmpty) {
      return _slashError(
        'orchestrator',
        'gui.composer.error.orchestratorNeedsWish',
      );
    }
    final lower = args.toLowerCase();
    if (lower == 'off') {
      final orch = _orchestrator;
      if (orch != null) await orch.exit();
      return _slashResult('orchestrator');
    }
    if (lower == 'on') {
      await _startOrchestratorStandby();
      return _slashResult('orchestrator');
    }
    await _startOrchestrator(args);
    return _slashResult('orchestrator');
  }

  Future<void> _startOrchestratorStandby() async {
    _lastCommandError = null;
    try {
      await _host.startOrchestrator('');
    } on Object catch (error) {
      _lastCommandError = _readableError(error, 'gui.shared.error.unknown');
    }
    _notifyNow();
  }

  Future<bool> _runCustomCommand(String input) async {
    final raw = input.trim();
    if (!raw.startsWith('/')) return false;
    final body = raw.substring(1).trim();
    if (body.isEmpty) return false;
    final separator = body.indexOf(RegExp(r'\s'));
    final name = (separator < 0 ? body : body.substring(0, separator))
        .toLowerCase();
    final args = separator < 0 ? '' : body.substring(separator + 1).trim();
    final resolved = _resolveSkillAlias(name, args);
    final binding = _binding;
    if (binding == null) return false;
    try {
      final expanded = await binding.expandCommand(
        resolved.name,
        resolved.args,
      );
      if (expanded == null) return false;
      if (expanded.trim().isNotEmpty) await submit(expanded);
      return true;
    } on Object {
      return false;
    }
  }

  Future<SlashCommandResult> _dispatchCustom(String name, String args) async {
    final binding = _binding;
    if (binding == null) {
      return _slashError(name, 'gui.composer.error.unknownCommand');
    }
    final resolved = _resolveSkillAlias(name, args);
    try {
      final commands = await binding.customCommands();
      CustomCommandInfo? match;
      for (final command in commands) {
        if (command.name.toLowerCase() == resolved.name) {
          match = command;
          break;
        }
      }
      if (match == null) {
        return _slashError(name, 'gui.composer.error.unknownCommand');
      }
      final expanded = await binding.expandCommand(match.name, resolved.args);
      if (expanded == null || expanded.trim().isEmpty) {
        return _slashResult(name);
      }
      await submit(expanded);
      return _slashResult(name, submitted: true);
    } on Object catch (error) {
      return _slashError(
        name,
        _readableError(error, 'gui.shared.error.unknown'),
      );
    }
  }

  ({String name, String args}) _resolveSkillAlias(String name, String args) {
    if (name != 'skill' || args.isEmpty) return (name: name, args: args);
    final separator = args.indexOf(RegExp(r'\s'));
    final skillName = separator < 0 ? args : args.substring(0, separator);
    final rest = separator < 0 ? '' : args.substring(separator + 1).trim();
    return (name: skillName.toLowerCase(), args: rest);
  }

  InfoKind? _infoKindFor(String id) {
    for (final kind in InfoKind.values) {
      if (kind.name == id) return kind;
    }
    return null;
  }

  PermissionModeOption? _findMode(String raw) {
    final needle = raw.trim().toLowerCase();
    for (final option in PermissionModeOption.values) {
      if (option.label.toLowerCase() == needle ||
          option.name.toLowerCase() == needle) {
        return option;
      }
    }
    return null;
  }

  ThinkingOption? _findThinking(String raw) {
    final needle = raw.trim().toLowerCase();
    for (final option in ThinkingOption.values) {
      if (option.name == needle || option.effort == needle) return option;
    }
    return null;
  }

  SlashCommandResult _slashResult(
    String id, {
    bool openedDialog = false,
    bool submitted = false,
  }) {
    final error = _lastCommandError;
    _notifyNow();
    return SlashCommandResult(
      commandId: id,
      ok: error == null,
      errorKey: error,
      openedDialog: openedDialog,
      submitted: submitted,
    );
  }

  SlashCommandResult _slashError(String? id, String key) {
    _lastCommandError = key;
    _notifyNow();
    return SlashCommandResult(commandId: id, ok: false, errorKey: key);
  }
}
