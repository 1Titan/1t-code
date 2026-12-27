import 'dart:io';

import '../config/mcp_config.dart';
import '../config/settings.dart';
import '../context/context.dart';
import '../context/memory.dart';
import '../core/events.dart';
import '../core/models.dart';
import '../core/thinking.dart';
import '../engine/engine.dart';
import '../extensions/commands.dart';
import '../core/logger.dart';
import '../extensions/hooks.dart';
import '../extensions/output_styles.dart';
import '../extensions/skills.dart';
import '../mcp/client.dart';
import '../permissions/permissions.dart';
import '../providers/mock.dart';
import '../providers/registry.dart';
import '../sandbox/sandbox.dart';
import '../sessions/store.dart';
import '../tools/builtin.dart';

class AppBundle {
  final Engine engine;
  final Settings settings;
  final McpManager? mcp;
  final SandboxInfo? sandbox;
  final SkillRegistry skills;
  final CommandRegistry commands;
  final SessionStore store;
  final OutputStyleRegistry outputStyles;

  AppBundle({
    required this.engine,
    required this.settings,
    required this.mcp,
    required this.sandbox,
    required this.skills,
    required this.commands,
    required this.store,
    required this.outputStyles,
  });

  Future<void> dispose() async {
    await engine.dispose();
    await mcp?.close();
  }
}

/// 组装一次会话运行需要的全部依赖。resumeSessionId 不为空时重放历史事件。
Future<AppBundle> bootstrap({
  required String cwd,
  Settings? settings,
  MockProvider? mock,
  String? resumeSessionId,
  String? sessionId,
  String? modelOverride,
  PermissionMode? modeOverride,
  int? maxTurnsOverride,
  bool loadMcp = true,
  void Function(String message)? onStatus,
  Future<String?> Function(String question, List<String>? options)? askUser,
  String? worktreesRootOverride,
}) async {
  final s = settings ?? await Settings.load(cwd);
  final effective = s.copyWith(
    model: modelOverride ?? s.effectiveModel,
    permissionMode: modeOverride ?? s.permissionMode,
    maxTurns: maxTurnsOverride ?? s.maxTurns,
  );
  final SessionStore store;
  if (resumeSessionId != null) {
    store = await SessionStore.open(resumeSessionId);
  } else {
    store = await SessionStore.create(
      cwd: cwd,
      model: effective.effectiveModel,
      provider: effective.provider,
      sessionId: sessionId,
    );
  }
  final pc = effective.providerConfig;
  // provider 级默认覆盖（contextWindow / maxOutputTokens / 价格）放到 "*"，模型级 models.<name> 优先
  final providerOverrides = <String, ModelOverride>{
    ...pc.models,
  };
  final providerDefault = ModelOverride(
    contextWindow: pc.contextWindow,
    maxOutputTokens: pc.maxOutputTokens,
    inputPrice: pc.inputPrice,
    outputPrice: pc.outputPrice,
  );
  if (!providerDefault.isEmpty) {
    providerOverrides['*'] = providerDefault.merge(providerOverrides['*']);
  }
  final provider = createProvider(
    type: pc.type,
    baseUrl: effective.baseUrl ?? pc.baseUrl,
    apiKeyEnv: pc.apiKeyEnv ?? effective.apiKeyEnv,
    providerName: effective.provider,
    mock: mock,
    modelOverrides: providerOverrides,
  );

  final tools = buildBuiltinRegistry(
    allowPrivateFetch: effective.allowPrivateFetch,
    searchUrl: effective.searchUrl,
  );

  McpManager? mcp;
  // 项目级标准 MCP 配置：<cwd>/.1t-code/mcp.json（同名服务器覆盖 settings.json 中的配置）
  final projectMcp = await loadProjectMcpConfig(cwd);
  for (final w in projectMcp.warnings) {
    onStatus?.call('MCP 配置警告（${projectMcp.path ?? projectMcpFileName}）：$w');
  }
  final mcpConfigs = <String, McpServerConfig>{...effective.mcpServers, ...projectMcp.servers};
  if (loadMcp && mcpConfigs.isNotEmpty) {
    onStatus?.call('正在连接 MCP 服务器…');
    mcp = await McpManager.connectAll(mcpConfigs, cwd: cwd);
    final discovered = await mcp.discoverTools();
    for (final t in discovered.tools) {
      tools.register(t);
    }
    for (final e in discovered.errors) {
      onStatus?.call('MCP 警告：$e');
    }
  }

  final skills = await SkillRegistry.discover(cwd);
  final commands = await CommandRegistry.discover(cwd);
  final outputStyles = await OutputStyleRegistry.discover(cwd);
  final memory = await loadMemoryFiles(cwd);
  final permissions = PermissionEngine(
    cwd: cwd,
    mode: effective.permissionMode,
    rules: [...effective.rules],
    allowedDirs: effective.allowedDirs,
  );
  final sandbox = effective.sandbox ? await Sandbox.detect() : null;
  final hooks = HookRunner(effective, cwd);
  final memoryStore = MemoryStore.forUser();

  // 记忆更新使用辅助请求（关闭思考），与主对话共用当前 provider/model
  Future<String> completeForMemory(ModelProvider p, String model, String prompt) async {
    final sb = StringBuffer();
    await for (final ev in p.stream(ModelRequest(
      model: model,
      system: '你是 1t-code 的记忆维护助手：只输出准确、通顺、无错别字的中文 Markdown 记忆文件内容。',
      messages: [Message.user(prompt)],
      tools: const [],
      thinking: ThinkingLevel.off,
    ))) {
      if (ev is TextDelta) sb.write(ev.text);
      if (ev is ModelErrorEvent) throw ev.error;
    }
    return sb.toString();
  }

  late final Engine engine;
  engine = Engine(EngineOptions(
    cwd: cwd,
    settings: effective,
    provider: provider,
    store: store,
    tools: tools,
    permissions: permissions,
    sandbox: sandbox,
    hooks: hooks,
    skills: skills,
    commands: commands,
    memoryFiles: memory,
    askUser: askUser,
    outputStyles: outputStyles,
    worktreesRoot: worktreesRootOverride,
    logger: HarnessLogger(echoToStderr: false),
    onTurnComplete: (input) async {
      final outcome = await updateMemoryFile(
        store: memoryStore,
        input: input,
        complete: (prompt) => completeForMemory(provider, engine.state.model, prompt),
      );
      return outcome.message;
    },
  ));

  if (resumeSessionId != null) {
    final events = await store.loadEvents();
    await engine.restoreFrom(events);
    await engine.start();
    await engine.setMode(permissions.mode);
  } else {
    await engine.start();
  }

  return AppBundle(
    engine: engine,
    settings: effective,
    mcp: mcp,
    sandbox: sandbox,
    skills: skills,
    commands: commands,
    store: store,
    outputStyles: outputStyles,
  );
}

Future<String> currentGitBranch(String cwd) async {
  try {
    final r = await Process.run('git', ['rev-parse', '--abbrev-ref', 'HEAD'],
        workingDirectory: cwd, runInShell: false);
    if (r.exitCode == 0) return (r.stdout as String).trim();
  } on ProcessException {
    // 没有 git
  } on FileSystemException {
    // 忽略
  }
  return '';
}
