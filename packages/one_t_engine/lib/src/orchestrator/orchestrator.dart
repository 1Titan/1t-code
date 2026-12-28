import 'dart:async';
import 'dart:io';
import 'dart:math';

import '../context/context.dart' show stateHome;
import '../core/errors.dart';
import '../core/events.dart';
import '../core/models.dart';
import '../engine/engine.dart';
import '../permissions/permissions.dart';
import '../sessions/store.dart';
import '../tools/tool.dart';
import 'prompts.dart';

enum OrchestratorAgentStatus { pending, running, done, error, cancelled }

/// 一个子代理：独立会话（Engine + SessionStore），主代理通过 DispatchTasks 派发。
class OrchestratorAgent {
  final String id;
  final String name;
  final String role;
  final String taskPrompt;
  final String fullTaskPrompt;
  final List<String> files;
  final int index;
  OrchestratorAgentStatus status = OrchestratorAgentStatus.pending;
  String? output;
  String? error;
  int? startedAtMs;
  int? durationMs;
  final List<AgentEvent> events = [];
  Engine? engine;

  OrchestratorAgent({
    required this.id,
    required this.name,
    required this.role,
    required this.taskPrompt,
    required this.fullTaskPrompt,
    required this.files,
    required this.index,
  });

  String get statusLabel => switch (status) {
        OrchestratorAgentStatus.pending => '等待中',
        OrchestratorAgentStatus.running => '运行中',
        OrchestratorAgentStatus.done => '已完成',
        OrchestratorAgentStatus.error => '出错',
        OrchestratorAgentStatus.cancelled => '已取消',
      };

  String get statusIcon => switch (status) {
        OrchestratorAgentStatus.pending => '○',
        OrchestratorAgentStatus.running => '●',
        OrchestratorAgentStatus.done => '✓',
        OrchestratorAgentStatus.error => '✗',
        OrchestratorAgentStatus.cancelled => '◌',
      };
}

/// 管理 Orchestrator 主代理与子代理：派发任务、并发执行、收集会话事件、向 TUI 暴露进度。
class OrchestratorManager {
  final Engine mainEngine;
  String _wish;
  final int maxConcurrent;
  final ModelProvider Function()? _providerFactory;
  final _updates = StreamController<void>.broadcast(sync: true);
  final List<OrchestratorAgent> _agents = [];
  final Set<Future<void>> _active = {};
  Future<void> _askChain = Future<void>.value();
  int _agentSeq = 0;
  int _batchSeq = 0;
  bool _disposed = false;
  final List<void Function()> _disposers = [];

  OrchestratorManager({
    required this.mainEngine,
    required String wish,
    this.maxConcurrent = 4,
    ModelProvider Function()? providerFactory,
  })  : _wish = wish,
        _providerFactory = providerFactory;

  String get wish => _wish;
  void setWish(String value) => _wish = value;
  String get cwd => mainEngine.options.cwd;
  String get systemPrompt => orchestratorSystemPrompt(wish: wish, cwd: cwd);
  List<OrchestratorAgent> get agents => List.unmodifiable(_agents);
  Stream<void> get updates => _updates.stream;
  bool get disposed => _disposed;

  /// 供主代理注册到 ToolRegistry 的 DispatchTasks 工具。
  Tool get dispatchTool => _DispatchTasksTool(this);

  OrchestratorAgent? agentById(String id) {
    for (final a in _agents) {
      if (a.id == id) return a;
    }
    return null;
  }

  /// 按 id、名称或 1 起始序号查找子代理。
  OrchestratorAgent? findAgent(String key) {
    final k = key.trim().toLowerCase();
    if (k.isEmpty) return null;
    for (final a in _agents) {
      if (a.id.toLowerCase() == k || a.name.toLowerCase() == k) return a;
    }
    final n = int.tryParse(k);
    if (n != null && n >= 1 && n <= _agents.length) return _agents[n - 1];
    return null;
  }

  List<AgentEvent> eventsOf(String id) => agentById(id)?.events ?? const [];

  void _notify() {
    if (!_updates.isClosed) _updates.add(null);
  }

  /// 派发一批子任务并等待全部结束，返回汇总报告给主代理。
  Future<String> dispatch(Map<String, dynamic> input, ToolContext ctx) async {
    if (_disposed) return 'Orchestrator 已关闭，无法派发任务';
    final rawTasks = input['tasks'];
    if (rawTasks is! List || rawTasks.isEmpty) return '错误：tasks 不能为空';
    if (rawTasks.length > 12) return '错误：单次最多派发 12 个子任务（当前 ${rawTasks.length}），请拆分批次';
    final summary = (input['summary'] as String?)?.trim();
    final notes = (input['context'] as String?)?.trim() ?? (input['notes'] as String?)?.trim();
    final specNote = (input['spec'] as String?)?.trim();
    final batchNo = ++_batchSeq;

    final created = <OrchestratorAgent>[];
    for (final raw in rawTasks) {
      if (raw is! Map) continue;
      final t = raw.cast<String, dynamic>();
      final rawName = (t['name'] as String? ?? '').trim().isEmpty ? 'agent' : (t['name'] as String? ?? '').trim();
      final prompt = (t['prompt'] as String? ?? '').trim();
      if (prompt.isEmpty) continue;
      final role = (t['role'] as String? ?? 'implementer').trim().isEmpty ? 'implementer' : (t['role'] as String? ?? '').trim();
      var name = rawName;
      if (_agents.any((a) => a.name == name)) name = '$rawName-${_agentSeq + 1}';
      final files = ((t['files'] as List?) ?? const []).map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
      final id = 'a${++_agentSeq}';
      final fullPrompt = subAgentTaskPrompt(
        wish: wish,
        agentName: name,
        agentRole: role,
        prompt: prompt,
        files: files,
        batchSummary: summary,
        mainNotes: notes,
        specNote: specNote,
      );
      final agent = OrchestratorAgent(
        id: id,
        name: name,
        role: role,
        taskPrompt: prompt,
        fullTaskPrompt: fullPrompt,
        files: files,
        index: _agents.length + 1,
      );
      _agents.add(agent);
      created.add(agent);
    }
    if (created.isEmpty) return '错误：没有合法任务（每个任务需要非空 name 与 prompt）';
    _notify();

    await _runPool(created, ctx.cancel);

    final sb = StringBuffer('Orchestrator 批次 #$batchNo 结果（共 ${created.length} 个子代理）：\n');
    for (final a in created) {
      sb.writeln();
      sb.writeln('=== ${a.index}. ${a.name}（${a.role}）· ${a.statusLabel}${a.durationMs != null ? ' · ${a.durationMs}ms' : ''} ===');
      if (a.files.isNotEmpty) sb.writeln('负责范围：${a.files.join(', ')}');
      final body = a.status == OrchestratorAgentStatus.done
          ? (a.output ?? '（无文本输出）')
          : (a.error ?? a.output ?? a.statusLabel);
      sb.writeln(_clip(body, 8000));
      if (a.status == OrchestratorAgentStatus.error && a.output != null && a.output!.trim().isNotEmpty) {
        sb.writeln('（出错前输出，已截断）');
      }
    }
    return sb.toString().trimRight();
  }

  Future<void> _runPool(List<OrchestratorAgent> batch, CancelToken cancel) async {
    var next = 0;
    Future<void> worker() async {
      while (true) {
        if (next >= batch.length) return;
        final agent = batch[next++];
        await _runAgent(agent, cancel);
      }
    }

    final n = max(1, min(maxConcurrent, batch.length));
    await Future.wait([for (var i = 0; i < n; i++) worker()]);
  }

  Future<void> _runAgent(OrchestratorAgent agent, CancelToken parentCancel) async {
    final future = _runAgentBody(agent, parentCancel);
    _active.add(future);
    try {
      await future;
    } finally {
      _active.remove(future);
    }
  }

  Future<void> _runAgentBody(OrchestratorAgent agent, CancelToken parentCancel) async {
    if (_disposed || parentCancel.isCancelled) {
      agent.status = OrchestratorAgentStatus.cancelled;
      _notify();
      return;
    }
    agent.status = OrchestratorAgentStatus.running;
    agent.startedAtMs = DateTime.now().millisecondsSinceEpoch;
    _notify();

    Engine? worker;
    StreamSubscription<AgentEvent>? sub;
    void Function()? cancelListener;
    try {
      final mainOpts = mainEngine.options;
      final sep = Platform.pathSeparator;
      final workerHome = '$stateHome${sep}orchestrator$sep${mainEngine.state.sessionId}$sep${agent.id}';
      final model = mainEngine.state.model.trim().isEmpty ? mainOpts.settings.effectiveModel : mainEngine.state.model;
      final store = await SessionStore.create(
        cwd: cwd,
        model: model,
        provider: mainOpts.provider.name,
        home: workerHome,
        title: '[${agent.name}] ${agent.role}',
      );
      final tools = ToolRegistry();
      for (final entry in mainOpts.tools.all.entries) {
        if (entry.key == 'DispatchTasks') continue;
        tools.register(entry.value);
      }
      final permissions = _SubagentPermissionEngine(
        cwd: cwd,
        rules: [...mainOpts.permissions.rules],
        allowedDirs: mainOpts.permissions.allowedDirs,
      );
      final provider = _providerFactory?.call() ?? mainOpts.provider;
      final settings = mainOpts.settings.copyWith(model: model);
      worker = Engine(EngineOptions(
        cwd: cwd,
        settings: settings,
        provider: provider,
        store: store,
        tools: tools,
        permissions: permissions,
        sandbox: mainOpts.sandbox,
        hooks: mainOpts.hooks,
        skills: mainOpts.skills,
        commands: mainOpts.commands,
        memoryFiles: mainOpts.memoryFiles,
        askUser: null,
        outputStyles: mainOpts.outputStyles,
        worktreesRoot: mainOpts.worktreesRoot,
        logger: mainOpts.logger,
        initialThinkingLevel: mainEngine.thinkingLevel,
        onTurnComplete: null,
      ));
      final w = worker;
      w.setExtraSystemPrompt(subAgentSystemPrompt(
        agentName: agent.name,
        agentRole: agent.role,
        wish: wish,
        cwd: cwd,
      ));
      agent.engine = w;
      sub = w.events.listen((e) => _onWorkerEvent(agent, w, e));
      cancelListener = w.cancel;
      parentCancel.addListener(cancelListener);

      await w.start();
      await w.submit(agent.fullTaskPrompt);

      final assistant = _lastAssistantText(w.state.messages);
      if (parentCancel.isCancelled) {
        agent.status = OrchestratorAgentStatus.cancelled;
        agent.output = assistant;
        agent.error = '已取消';
      } else if (w.state.lastError != null) {
        agent.status = OrchestratorAgentStatus.error;
        agent.output = assistant;
        agent.error = w.state.lastError;
      } else {
        agent.status = OrchestratorAgentStatus.done;
        agent.output = assistant;
      }
      agent.durationMs = DateTime.now().millisecondsSinceEpoch - (agent.startedAtMs ?? DateTime.now().millisecondsSinceEpoch);
    } on Object catch (e) {
      if (parentCancel.isCancelled || _disposed) {
        agent.status = OrchestratorAgentStatus.cancelled;
        agent.error = '已取消';
      } else {
        agent.status = OrchestratorAgentStatus.error;
        agent.error = asHarnessError(e).userMessage();
      }
      agent.durationMs = DateTime.now().millisecondsSinceEpoch - (agent.startedAtMs ?? DateTime.now().millisecondsSinceEpoch);
    } finally {
      if (worker != null) {
        try {
          await worker.dispose();
        } on Object {
          // 忽略关闭异常
        }
      }
      await sub?.cancel();
      agent.engine = null;
      if (cancelListener != null) parentCancel.removeListener(cancelListener);
      _notify();
    }
  }

  void _onWorkerEvent(OrchestratorAgent agent, Engine worker, AgentEvent e) {
    agent.events.add(e);
    if (e.type == EventTypes.permissionRequested) {
      unawaited(_handleWorkerPermission(agent, worker, e.data));
    }
    _notify();
  }

  /// 子代理权限询问：转发给主 TUI 的提问弹窗并串行等待用户决定。
  Future<void> _handleWorkerPermission(OrchestratorAgent agent, Engine worker, Map<String, dynamic> data) async {
    final id = data['id'] as String? ?? '';
    final ask = mainEngine.options.askUser;
    if (ask == null) {
      worker.answerPermission(false, id: id);
      return;
    }
    final tool = data['tool']?.toString() ?? '';
    final target = data['target']?.toString() ?? '';
    final note = data['modelNote']?.toString().trim() ?? '';
    final risk = data['risk']?.toString() ?? '';
    final question = '子代理「${agent.name}」（${agent.role}）请求使用 $tool\n目标：$target'
        '${note.isEmpty ? '' : '\n说明：$note'}\n风险：$risk';
    final prev = _askChain;
    final gate = Completer<void>();
    _askChain = gate.future;
    await prev;
    String? answer;
    try {
      answer = await ask(question, const ['允许', '始终允许', '拒绝']);
    } on Object {
      answer = null;
    } finally {
      if (!gate.isCompleted) gate.complete();
    }
    final allow = answer == '允许' || answer == '始终允许';
    worker.answerPermission(allow, always: answer == '始终允许', id: id);
  }

  static String _lastAssistantText(List<Message> messages) {
    for (final m in messages.reversed) {
      if (m.role != Role.assistant) continue;
      final text = m.blocks.whereType<TextBlock>().map((b) => b.text).join('\n').trim();
      if (text.isNotEmpty) return text;
    }
    return '';
  }

  static String _clip(String s, int max) => s.length > max ? '${s.substring(0, max)}\n…（已截断，共 ${s.length} 字；完整会话可在 TUI 点击该子代理查看）' : s;

  /// 取消所有子代理（不销毁会话记录，仍可在 TUI 查看已完成内容）。
  void cancelAll() {
    for (final a in _agents) {
      a.engine?.cancel();
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    cancelAll();
    try {
      await Future.wait(_active.toList()).timeout(const Duration(seconds: 5), onTimeout: () => const []);
    } on Object {
      // 忽略收尾异常
    }
    for (final d in _disposers) {
      d();
    }
    _disposers.clear();
    await _updates.close();
  }
}

/// 子代理默认使用 auto 权限模式：除项目规则与越界写外自动允许；
/// 唯一额外限制是检测到 rm / del / rmdir / Remove-Item / git clean 等删除类命令时询问用户。
class _SubagentPermissionEngine extends PermissionEngine {
  static final RegExp _deletion = RegExp(
    r'(?:(?:^|[;&|(]\s*)(?:sudo\s+)?(?:rm|rmdir|unlink|shred|del|erase|rd|deltree)\b|remove-item\b|git\s+clean\s+-[a-z]*[fd])',
    caseSensitive: false,
  );

  _SubagentPermissionEngine({
    required super.cwd,
    super.rules,
    super.allowedDirs,
  }) : super(mode: PermissionMode.auto);

  @override
  PermissionDecision evaluate(ToolSpec spec, Map<String, dynamic> input) {
    final d = super.evaluate(spec, input);
    if (d.kind == DecisionKind.deny) return d;
    if (spec.name == 'Bash' || spec.name == 'Shell') {
      final cmd = input['command']?.toString() ?? '';
      if (_deletion.hasMatch(cmd)) {
        return PermissionDecision(DecisionKind.ask, '子代理检测到删除类命令：$cmd', d.target, modelNote: d.modelNote);
      }
    }
    return d;
  }
}

class _DispatchTasksTool extends BaseTool {
  final OrchestratorManager manager;
  _DispatchTasksTool(this.manager);

  @override
  ToolSpec get spec => const ToolSpec(
        name: 'DispatchTasks',
        description: 'Orchestrator 主代理专用且应优先使用：把可并行的工作包派发给多个子代理（各自独立会话与上下文），'
            '它们完成后返回各自的最终汇报。除单行查询外，任何实现/文档/测试/调研都应先派发子代理，默认首批至少 2 个；'
            'prompt 必须自包含：目标、背景/接口约定、文件范围、验收标准与注意事项。',
        risk: Risk.delegate,
        inputSchema: {
          'type': 'object',
          'properties': {
            'summary': {'type': 'string', 'description': '本批次任务的总体说明（会写进子代理任务提示词）'},
            'context': {'type': 'string', 'description': '可选：给所有子代理的接口约定/主代理补充说明'},
            'spec': {'type': 'string', 'description': '可选：规格文档路径提示，如 docs/wish-spec.md'},
            'tasks': {
              'type': 'array',
              'minItems': 1,
              'items': {
                'type': 'object',
                'properties': {
                  'name': {'type': 'string', 'minLength': 1, 'description': '子代理短名称（短横线命名，如 core-engine）'},
                  'role': {'type': 'string', 'description': '角色，如 architect / implementer / tester / docs / reviewer'},
                  'prompt': {
                    'type': 'string',
                    'minLength': 1,
                    'description': '发送给该子代理的完整任务提示词：目标、要产出的文件/接口、验收标准、注意事项'
                  },
                  'files': {
                    'type': 'array',
                    'items': {'type': 'string'},
                    'description': '该子代理独占负责的文件或目录（同一批次尽量互不重叠）'
                  },
                },
                'required': ['name', 'prompt'],
                'additionalProperties': false,
              },
            },
          },
          'required': ['tasks'],
          'additionalProperties': false,
        },
      );

  @override
  Future<ToolResult> run(Map<String, dynamic> input, ToolContext ctx) async {
    if (ctx.depth >= 2) return ToolResult.error('子代理不能再派发子代理');
    try {
      final result = await manager.dispatch(input, ctx);
      if (result.startsWith('错误：') || result.startsWith('Orchestrator 已关闭')) {
        return ToolResult.error(result);
      }
      return ToolResult(result);
    } on Object catch (e) {
      return ToolResult.error('派发子代理失败：${asHarnessError(e).userMessage()}');
    }
  }
}
