import 'dart:io';

import 'package:one_t_engine/one_t_engine.dart';

class EngineHarness {
  final Directory dir;
  final MockProvider provider;
  final Engine engine;
  final SessionStore store;
  final ToolRegistry tools;
  final PermissionEngine permissions;
  final List<AgentEvent> events = [];
  final List<PermissionAsk> asked = [];
  bool autoAnswer = true;
  bool autoAllow = true;
  bool autoAlways = false;
  HookRunner? hooks;
  SkillRegistry? skills;
  CommandRegistry? commands;
  SandboxInfo? sandbox;
  int maxTurns;
  int maxRetries;

  EngineHarness._(
    this.dir,
    this.provider,
    this.engine,
    this.store,
    this.tools,
    this.permissions,
    this.maxTurns,
    this.maxRetries,
  );

  static Future<EngineHarness> create(
    List<MockTurn> script, {
    PermissionMode mode = PermissionMode.defaultMode,
    List<PermissionRule> rules = const [],
    List<String>? allowedDirs,
    Settings? settings,
    String? home,
    int maxTurns = 20,
    int maxRetries = 3,
    Duration Function(int attempt)? backoff,
    HookRunner Function(String cwd, Settings settings)? hooksBuilder,
    Map<String, McpServerConfig> mcpServers = const {},
    OutputStyleRegistry? outputStyles,
    String? worktreesRoot,
    SkillRegistry? skills,
    Future<String?> Function(TurnMemoryInput input)? onTurnComplete,
  }) async {
    final dir = await Directory.systemTemp.createTemp('1t_test_');
    final provider = MockProvider(script);
    final store = await SessionStore.create(cwd: dir.path, model: 'mock-1', provider: 'mock', home: home ?? '${dir.path}/home');
    final tools = buildBuiltinRegistry();
    final permissions = PermissionEngine(cwd: dir.path, mode: mode, rules: [...rules], allowedDirs: allowedDirs);
    final s = (settings ?? Settings(provider: 'mock', model: 'mock-1')).copyWith(maxTurns: maxTurns);
    final discoveredSkills = skills ?? await SkillRegistry.discover(dir.path, home: '${dir.path}/home');
    final commands = await CommandRegistry.discover(dir.path, home: '${dir.path}/home');
    final engine = Engine(EngineOptions(
      cwd: dir.path,
      settings: s,
      provider: provider,
      store: store,
      tools: tools,
      permissions: permissions,
      hooks: hooksBuilder?.call(dir.path, s),
      skills: discoveredSkills,
      commands: commands,
      sleep: (d) async {},
      maxRetries: maxRetries,
      outputStyles: outputStyles,
      worktreesRoot: worktreesRoot ?? '${dir.path}/worktrees',
      onTurnComplete: onTurnComplete,
    ));
    final h = EngineHarness._(dir, provider, engine, store, tools, permissions, maxTurns, maxRetries);
    h.skills = discoveredSkills;
    h.commands = commands;
    engine.events.listen((e) {
      h.events.add(e);
      if (e.type == EventTypes.permissionRequested) {
        final ask = PermissionAsk(
          id: e.data['id'] as String,
          tool: e.data['tool'] as String,
          target: e.data['target'] as String,
          reason: e.data['reason'] as String,
          input: (e.data['input'] as Map).cast<String, dynamic>(),
          risk: Risk.values.firstWhere((r) => r.name == e.data['risk']),
          modelNote: e.data['modelNote'] as String?,
        );
        h.asked.add(ask);
        if (h.autoAnswer) {
          engine.answerPermission(h.autoAllow, always: h.autoAlways);
        }
      }
    });
    await engine.start();
    return h;
  }

  Future<void> dispose() async {
    await engine.dispose();
    try {
      await dir.delete(recursive: true);
    } on FileSystemException {
      // Windows 上偶发文件占用，忽略清理失败
    }
  }
}
