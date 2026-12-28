import 'dart:async';
import 'dart:io';
import 'dart:math';

import '../config/settings.dart';
import '../context/context.dart';
import '../context/memory.dart';
import '../core/errors.dart';
import '../core/events.dart';
import '../core/models.dart';
import '../core/state.dart';
import '../core/thinking.dart';
import '../extensions/commands.dart';
import '../core/logger.dart';
import '../core/redact.dart';
import '../extensions/hooks.dart';
import '../extensions/output_styles.dart';
import '../extensions/skills.dart';
import '../permissions/permissions.dart';
import '../sandbox/sandbox.dart';
import '../sessions/store.dart';
import '../sessions/worktree.dart';
import '../tools/background.dart';
import '../tools/tool.dart';

class PermissionAsk {
  final String id;
  final String tool;
  final String target;
  final String reason;
  final Map<String, dynamic> input;
  final Risk risk;

  /// 模型在工具参数 description 中给出的简短说明（可为空）。
  final String? modelNote;
  const PermissionAsk({
    required this.id,
    required this.tool,
    required this.target,
    required this.reason,
    required this.input,
    required this.risk,
    this.modelNote,
  });
}

class EngineOptions {
  final String cwd;
  final Settings settings;
  final ModelProvider provider;
  final SessionStore store;
  final ToolRegistry tools;
  final PermissionEngine permissions;
  final SandboxInfo? sandbox;
  final HookRunner? hooks;
  final SkillRegistry? skills;
  final CommandRegistry? commands;
  final List<MemoryFile> memoryFiles;
  final Future<String?> Function(String question, List<String>? options)? askUser;
  final Future<void> Function(Duration) sleep;
  final int maxRetries;
  final int maxSubagentTurns;
  final OutputStyleRegistry? outputStyles;
  final String? worktreesRoot;
  final HarnessLogger? logger;

  /// 初始思考强度挡位（会话中可通过 `/thinking` 修改，并随事件日志持久化）。
  final ThinkingLevel initialThinkingLevel;

  /// 每完成一轮用户任务后的回调（用于更新 `~/.1t-code/1t.md` 记忆文件）。
  /// 返回非空字符串时作为 info 事件展示；抛异常不会影响本轮任务结果。
  final Future<String?> Function(TurnMemoryInput input)? onTurnComplete;
  final List<PermissionRule> _initialRules;

  EngineOptions({
    required this.cwd,
    required this.settings,
    required this.provider,
    required this.store,
    required this.tools,
    required this.permissions,
    this.sandbox,
    this.hooks,
    this.skills,
    this.commands,
    this.memoryFiles = const [],
    this.askUser,
    this.outputStyles,
    this.worktreesRoot,
    this.logger,
    this.initialThinkingLevel = ThinkingLevel.medium,
    this.onTurnComplete,
    Future<void> Function(Duration)? sleep,
    this.maxRetries = 3,
    this.maxSubagentTurns = 20,
  })  : sleep = sleep ?? Future<void>.delayed,
        _initialRules = permissions.rules;

  List<PermissionRule> get initialRules => _initialRules;
}

class Engine {
  final EngineOptions options;
  final _controller = StreamController<AgentEvent>.broadcast(sync: true);
  final List<AgentEvent> _history = [];

  /// 本次进程内已发出的全部事件（供头部输出补发启动事件等）。
  List<AgentEvent> get history => List.unmodifiable(_history);
  late SessionState _state;
  CancelToken? _currentCancel;
  final Map<String, Completer<bool>> _pendingPermissions = {};
  final Map<String, bool> _permissionAlwaysById = {};
  Future<void> _queue = Future.value();
  bool _started = false;
  String? _outputStyle;
  String? _extraSystemPrompt;
  late final BackgroundManager background;
  List<MemoryFile> _projectInstructions = const [];
  final Set<String> _skillsUsedThisTurn = {};
  final List<String> _toolsUsedThisTurn = [];
  late ThinkingLevel _thinkingLevel;

  Engine(this.options) {
    _thinkingLevel = options.initialThinkingLevel;
    _state = SessionState(
      sessionId: options.store.sessionId,
      cwd: options.cwd,
      model: options.settings.effectiveModel,
      providerName: options.provider.name,
      mode: options.permissions.mode,
      thinkingLevel: options.initialThinkingLevel,
    );
    _outputStyle = options.outputStyles?.resolve(options.settings.outputStyle) ?? options.settings.outputStyle;
    background = BackgroundManager(
      sandbox: () => options.sandbox,
      onEvent: (type, data) {
        unawaited(_emit(type, data));
      },
    );
  }

  /// 当前生效的输出风格正文。
  String? get outputStyle => _outputStyle;

  /// 追加到系统提示词末尾的额外指令（如 Orchestrator 模式的主代理提示词）；传 null 清除。
  void setExtraSystemPrompt(String? prompt) {
    _extraSystemPrompt = prompt;
  }

  Stream<AgentEvent> get events => _controller.stream;
  SessionState get state => _state;
  bool get isRunning => _currentCancel != null && !(_currentCancel?.isCancelled ?? true);
  Settings get settings => options.settings;

  /// 当前思考强度挡位（同步生效，下一轮请求立即使用，不等事件落盘）。
  ThinkingLevel get thinkingLevel => _thinkingLevel;

  /// 从已有事件日志恢复（供 resume / fork 使用）。
  Future<void> restoreFrom(List<AgentEvent> events) async {
    var s = _state;
    for (final e in events) {
      if (e.type == EventTypes.sessionStarted) {
        s = s.copyWithSession(
          sessionId: e.data['sessionId'] as String? ?? s.sessionId,
          cwd: e.data['cwd'] as String? ?? s.cwd,
          model: e.data['model'] as String? ?? s.model,
          providerName: e.data['provider'] as String? ?? s.providerName,
        );
        if (e.data['mode'] != null) {
          s = s.copyWith(mode: PermissionMode.parse(e.data['mode'] as String));
        }
      }
      s = reduceEvent(s, e);
    }
    // 恢复后不应处于 running 状态
    _state = s.copyWith(running: false, clearPendingPermission: true);
    _thinkingLevel = _state.thinkingLevel;
    options.permissions.mode = _state.mode;
    _state = _state.copyWith(model: _state.model.isEmpty ? options.settings.effectiveModel : _state.model);
  }

  Future<void> start() async {
    if (_started) return;
    _started = true;
    await _emit(EventTypes.sessionStarted, {
      'sessionId': options.store.sessionId,
      'cwd': options.cwd,
      'model': _state.model,
      'provider': options.provider.name,
      'mode': options.permissions.mode.label,
    });
    await _runHook(HookEvents.sessionStart, {'session_id': _state.sessionId});
  }

  Future<void> _emit(String type, Map<String, dynamic> data) async {
    if (_controller.isClosed) return;
    // 错误与提示信息先脱敏再落盘/展示；工具结果保留原文
    if ((type == EventTypes.error || type == EventTypes.info) && data['message'] is String) {
      data = {...data, 'message': Redact.apply(data['message'] as String)};
    }
    if (type == EventTypes.error) {
      options.logger?.error(data['message'] as String? ?? '', fields: {'kind': data['kind'], 'session': _state.sessionId});
    }
    try {
      final e = await options.store.append(AgentEvent.draft(type, data));
      // dispose() 可能在上面的 await 期间关闭了 controller：直接丢弃，不向已关闭的流添加事件
      if (_controller.isClosed) return;
      _state = reduceEvent(_state, e);
      _history.add(e);
      _safeAdd(e);
    } on SessionStorageError catch (err) {
      // 写盘失败：不静默丢弃，通知前端
      final e = AgentEvent(_state.lastSeq, EventTypes.error, {'message': err.userMessage(), 'kind': 'storage'});
      _state = _state.copyWith(lastError: e.data['message'] as String, running: false);
      _history.add(e);
      _safeAdd(e);
    }
  }

  void _safeAdd(AgentEvent e) {
    if (_controller.isClosed) return;
    try {
      _controller.add(e);
    } on StateError {
      // controller 刚好被关闭（例如切换会话/退出时）：忽略
    }
  }

  Future<HookOutcome> _runHook(String event, Map<String, dynamic> payload) async {
    final runner = options.hooks;
    if (runner == null) return HookOutcome.pass;
    try {
      return await runner.run(event, payload);
    } on Object catch (e) {
      return HookOutcome(blocked: false, context: 'hook 执行异常（$event）：$e');
    }
  }

  /// 每次模型请求前重新读取项目目录下的 CLAUDE.md / AGENTS.md / 1t.md，
  /// 文件新增、修改或删除都会在下次请求生效。
  Future<void> _refreshProjectInstructions() async {
    try {
      _projectInstructions = await loadProjectInstructionFiles(options.cwd);
    } on Object {
      // 读取失败时保留上一次成功读取的内容（或启动时加载的结果）
    }
  }

  String _normPath(String p) {
    final n = p.replaceAll('\\', '/');
    return Platform.isWindows ? n.toLowerCase() : n;
  }

  List<MemoryFile> _memoryFilesForRequest() {
    final sep = Platform.pathSeparator;
    final candidates = {
      for (final name in projectInstructionFileNames) _normPath('${options.cwd}$sep$name'),
    };
    final live = {for (final f in _projectInstructions) _normPath(f.path)};
    return [
      for (final f in options.memoryFiles)
        if (!candidates.contains(_normPath(f.path)) && !live.contains(_normPath(f.path))) f,
      ..._projectInstructions,
    ];
  }

  String _buildSystem({String? extra}) {
    return buildSystemPrompt(PromptInput(
      cwd: options.cwd,
      mode: options.permissions.mode,
      memoryFiles: _memoryFilesForRequest(),
      skills: options.skills?.index ?? const [],
      outputStyle: _outputStyle,
    )) +
        (extra == null ? '' : '\n\n$extra') +
        (_extraSystemPrompt == null || _extraSystemPrompt!.trim().isEmpty ? '' : '\n\n$_extraSystemPrompt');
  }

  /// 提交用户消息并驱动若干轮模型-工具循环。串行排队，不并发运行两个 turn。
  /// [images] 为随消息附带的图片（base64）。
  Future<void> submit(String text, {List<ImageAttachment> images = const []}) {
    final next = _queue.then((_) => _runTurn(text, images));
    _queue = next.catchError((_) {});
    return next;
  }

  void cancel() {
    _currentCancel?.cancel();
    for (final p in _pendingPermissions.values) {
      if (!p.isCompleted) p.complete(false);
    }
  }

  /// 回答权限询问。[id] 为空时回答当前唯一（或最近一个）挂起的询问。
  void answerPermission(bool allow, {bool always = false, String? id}) {
    String? key = id;
    if (key == null) {
      if (_pendingPermissions.isEmpty) return;
      key = _pendingPermissions.keys.last;
    }
    _permissionAlwaysById[key] = always;
    final p = _pendingPermissions[key];
    if (p != null && !p.isCompleted) p.complete(allow);
  }

  /// 切换输出风格（名称或内联文本；null 表示清除），下一轮请求生效，不写入对话流。
  Future<void> setOutputStyle(String? nameOrInline) async {
    _outputStyle = options.outputStyles?.resolve(nameOrInline) ?? nameOrInline;
  }

  Future<void> setMode(PermissionMode mode) async {
    options.permissions.mode = mode;
    await _emit(EventTypes.modeChanged, {'mode': mode.label});
  }

  Future<void> setModel(String model) async {
    await _emit(EventTypes.modelChanged, {'model': model});
  }

  /// 切换思考强度挡位（同步生效，下一轮模型请求使用；事件写入日志供恢复）。
  Future<void> setThinkingLevel(ThinkingLevel level) async {
    _thinkingLevel = level;
    await _emit(EventTypes.thinkingLevelChanged, {'level': level.label});
  }

  /// 手动触发压缩（/compact）。对话过短时抛出 ContextOverflowError 由调用方提示。
  Future<void> compact() async {
    await _maybeCompact(options.tools.specs(), CancelToken(), force: true);
  }

  Future<void> _runTurn(String userText, List<ImageAttachment> images) async {
    final token = CancelToken();
    _currentCancel = token;
    var turnUsage = const TokenUsage();
    _skillsUsedThisTurn.clear();
    _toolsUsedThisTurn.clear();
    await _refreshProjectInstructions();
    try {
      await _emit(EventTypes.userMessage, {
        'text': userText,
        if (images.isNotEmpty) 'images': images.map((i) => i.toJson()).toList(),
      });
      final hook = await _runHook(HookEvents.userPromptSubmit, {
        'session_id': _state.sessionId,
        'prompt': userText,
      });
      if (hook.blocked) {
        await _emit(EventTypes.error, {'message': '提交被 hook 阻止：${hook.reason ?? ''}', 'kind': 'hook'});
        return;
      }
      if (hook.context != null) {
        await _emit(EventTypes.info, {'message': 'hook: ${hook.context}'});
      }
      final toolSpecs = options.tools.specs();
      final maxTurns = options.settings.maxTurns;
      for (var turn = 1; turn <= maxTurns; turn++) {
        if (token.isCancelled) break;
        await _emit(EventTypes.turnStarted, {'turn': turn});
        // 每次请求前重新检测项目根目录的 CLAUDE.md / AGENTS.md / 1t.md
        await _refreshProjectInstructions();

        // 自动压缩（先微压缩出站副本；不够再摘要压缩并落事件）
        await _maybeCompact(toolSpecs, token);
        if (token.isCancelled) break;

        final system = _buildSystem();
        final outbound = microCompactMessages(_state.messages);
        final req = ModelRequest(
          model: _state.model,
          system: system,
          messages: outbound,
          tools: toolSpecs,
          thinking: thinkingLevel,
          cancel: token,
        );
        final result = await _callModelWithRetry(req, token, () => _maybeCompact(toolSpecs, token, force: true));
        turnUsage = turnUsage + result.usage;
        if (result.cancelled || token.isCancelled) {
          await _emit(EventTypes.cancelled, {});
          await _emit(EventTypes.turnCompleted, {'usage': const TokenUsage().toJson(), 'cost': 0});
          return;
        }
        if (result.error != null) {
          await _emit(EventTypes.error, {'message': result.error!.userMessage(), 'kind': result.error!.runtimeType.toString()});
          return;
        }

        final blocks = <ContentBlock>[];
        if (result.thinking.isNotEmpty) blocks.add(ThinkingBlock(result.thinking));
        if (result.text.isNotEmpty) blocks.add(TextBlock(result.text));
        for (final c in result.toolCalls) {
          blocks.add(ToolUseBlock(id: c.id, name: c.name, input: c.input));
        }
        if (blocks.isEmpty) {
          await _emit(EventTypes.error, {'message': '模型返回了空响应', 'kind': 'empty_response'});
          return;
        }
        await _emit(EventTypes.assistantMessage, {'blocks': blocksToJson(blocks)});

        if (result.toolCalls.isEmpty) {
          final cost = options.settings.costOf(turnUsage, _state.model, options.provider.capabilities(_state.model));
          await _emit(EventTypes.turnCompleted, {'usage': turnUsage.toJson(), 'cost': cost});
          await _runHook(HookEvents.stop, {'session_id': _state.sessionId, 'stop_hook_active': false});
          if (!token.isCancelled) {
            // 记忆维护完全在后台静默执行：不阻塞当前回合结束，不向对话流或界面输出任何思考/提示
            unawaited(_maybeUpdateMemory(userText: userText, assistantText: result.text));
          }
          return;
        }

        await _executeToolCalls(result.toolCalls, token);
        if (token.isCancelled) {
          // 取消时仍为本轮工具调用补上结果，保证消息序列完整
          for (final c in result.toolCalls) {
            if (!_hasResult(c.id)) {
              await _emit(EventTypes.toolResult, {
                'id': c.id,
                'name': c.name,
                'content': '已取消',
                'isError': true,
                'durationMs': 0,
              });
            }
          }
          await _emit(EventTypes.cancelled, {});
          await _emit(EventTypes.turnCompleted, {'usage': turnUsage.toJson(), 'cost': 0});
          return;
        }
      }
      if (token.isCancelled) {
        await _emit(EventTypes.cancelled, {});
        await _emit(EventTypes.turnCompleted, {'usage': turnUsage.toJson(), 'cost': 0});
      } else {
        await _emit(EventTypes.error, {'message': '已达到最大轮次（$maxTurns），任务未完成', 'kind': 'max_turns'});
      }
    } on Object catch (e) {
      await _emit(EventTypes.error, {'message': asHarnessError(e).userMessage(), 'kind': 'internal'});
    } finally {
      _currentCancel = null;
      _pendingPermissions.clear();
    }
  }

  bool _hasResult(String toolCallId) =>
      _state.messages.any((m) => m.blocks.any((b) => b is ToolResultBlock && b.toolUseId == toolCallId));

  /// 一轮用户任务完成后静默更新记忆文件（结合用户消息、助手回复、实际使用的 skills 与工具）。
  /// 不向对话流输出任何提示；失败只写日志，不影响任务结果也不覆盖已有记忆文件。
  Future<void> _maybeUpdateMemory({required String userText, required String assistantText}) async {
    final cb = options.onTurnComplete;
    if (cb == null) return;
    if (userText.trim().isEmpty || assistantText.trim().isEmpty) return;
    final skills = <({String name, String description})>[
      for (final name in _skillsUsedThisTurn)
        (name: name, description: options.skills?.find(name)?.description ?? ''),
    ];
    try {
      await cb(TurnMemoryInput(
        cwd: options.cwd,
        sessionId: _state.sessionId,
        userMessage: userText,
        assistantReply: assistantText,
        usedSkills: skills,
        usedTools: List.unmodifiable(_toolsUsedThisTurn),
      ));
    } on Object catch (e) {
      // 静默失败：只记录到日志文件
      options.logger?.error('记忆更新失败（已保留原记忆）：${asHarnessError(e).userMessage()}',
          fields: {'kind': 'memory', 'session': _state.sessionId});
    }
  }

  Future<void> _maybeCompact(List<ToolSpec> toolSpecs, CancelToken token, {bool force = false}) async {
    if (!options.settings.autoCompact && !force) return;
    final caps = options.provider.capabilities(_state.model);
    final system = _buildSystem();
    final compactedOut = microCompactMessages(_state.messages);
    var est = estimateContextTokens(system: system, messages: compactedOut, tools: toolSpecs);
    final threshold = caps.contextWindow * options.settings.compactThreshold;
    if (!force && est <= threshold) return;
    // 微压缩已经足够时，仅记录信息，不丢信息
    final rawEst = estimateContextTokens(system: system, messages: _state.messages, tools: toolSpecs);
    if (!force && est <= threshold && rawEst > threshold) {
      await _emit(EventTypes.info, {'message': '已对旧工具输出做微压缩（$rawEst → $est tokens）'});
      return;
    }
    if (_state.messages.length <= 4) {
      if (force) {
        throw ContextOverflowError('对话过短，无法继续压缩');
      }
      return;
    }
    await _runHook(HookEvents.preCompact, {'session_id': _state.sessionId, 'tokens': est});
    await _emit(EventTypes.info, {'message': '上下文接近上限（约 $est tokens），正在生成摘要压缩…'});
    try {
      final res = await summarizeMessages(
        messages: _state.messages,
        summarize: (prompt) => _summarize(prompt, token),
      );
      if (res.summary.trim().isEmpty || res.keepFrom == 0 && _state.messages.length <= 4) return;
      await _emit(EventTypes.contextCompacted, {
        'summary': res.summary,
        'keepFrom': res.keepFrom,
        'removed': res.keepFrom,
      });
    } on HarnessError catch (e) {
      if (force) rethrow;
      await _emit(EventTypes.info, {'message': '自动压缩失败（${e.userMessage()}），将在下次请求前重试微压缩'});
    }
  }

  Future<String> _summarize(String prompt, CancelToken token) async {
    final sb = StringBuffer();
    await for (final ev in options.provider.stream(ModelRequest(
      model: _state.model,
      system: '你是对话压缩助手，只输出结构化摘要要点。',
      messages: [Message.user(prompt)],
      tools: const [],
      thinking: ThinkingLevel.off,
      cancel: token,
    ))) {
      if (ev is TextDelta) sb.write(ev.text);
      if (ev is ModelErrorEvent) throw ev.error;
    }
    return sb.toString().trim();
  }

  Future<_ModelResult> _callModelWithRetry(
      ModelRequest req, CancelToken token, Future<void> Function() onContextOverflow) async {
    var attempt = 0;
    var overflowRetried = false;
    while (true) {
      if (token.isCancelled) return _ModelResult(cancelled: true);
      final text = StringBuffer();
      final thinking = StringBuffer();
      final calls = <({String id, String name, Map<String, dynamic> input})>[];
      var usage = const TokenUsage();
      HarnessError? error;
      var emittedAny = false;
      try {
        await for (final ev in options.provider.stream(req)) {
          if (token.isCancelled) return _ModelResult(cancelled: true, text: text.toString(), thinking: thinking.toString(), toolCalls: calls, usage: usage);
          switch (ev) {
            case TextDelta():
              emittedAny = true;
              text.write(ev.text);
              await _emit(EventTypes.assistantDelta, {'text': ev.text});
            case ThinkingDelta():
              emittedAny = true;
              thinking.write(ev.thinking);
              await _emit(EventTypes.thinkingDelta, {'text': ev.thinking});
            case ToolCallEvent():
              emittedAny = true;
              calls.add((id: ev.id, name: ev.name, input: ev.input));
            case ToolCallDelta():
              emittedAny = true;
              await _emit(EventTypes.toolInputDelta, {
                'id': ev.id,
                'name': ev.name,
                'index': ev.index,
                'delta': ev.argumentsDelta,
              });
            case UsageEvent():
              usage = ev.usage;
            case DoneEvent():
              break;
            case ModelErrorEvent():
              error = ev.error;
          }
        }
      } on Object catch (e) {
        error = asHarnessError(e);
      }
      if (error == null) {
        return _ModelResult(text: text.toString(), thinking: thinking.toString(), toolCalls: calls, usage: usage);
      }
      if (error is CancelledError || token.isCancelled) return _ModelResult(cancelled: true);
      if (error is ContextOverflowError && !overflowRetried) {
        overflowRetried = true;
        try {
          await onContextOverflow();
          // 重新构建压缩后的请求
          req = ModelRequest(
            model: req.model,
            system: _buildSystem(),
            messages: microCompactMessages(_state.messages),
            tools: req.tools,
            thinking: req.thinking,
            cancel: token,
          );
          continue;
        } on HarnessError {
          return _ModelResult(error: error);
        }
      }
      final retryable = error is RateLimitedError || (error is ProviderError && error.retryable);
      if (retryable && !emittedAny && attempt < options.maxRetries) {
        attempt++;
        Duration delay;
        if (error is RateLimitedError && error.retryAfter != null) {
          delay = error.retryAfter!;
        } else {
          delay = Duration(milliseconds: 500 * pow(2, attempt - 1).toInt() + Random().nextInt(200));
        }
        if (delay > const Duration(seconds: 60)) delay = const Duration(seconds: 60);
        await _emit(EventTypes.info, {
          'message': '模型服务暂时不可用（${error.userMessage()}），${delay.inMilliseconds}ms 后重试（第 $attempt/${options.maxRetries} 次）',
        });
        if (token.isCancelled) return _ModelResult(cancelled: true);
        await options.sleep(delay);
        continue;
      }
      return _ModelResult(error: error);
    }
  }

  Future<void> _executeToolCalls(
      List<({String id, String name, Map<String, dynamic> input})> calls, CancelToken token) async {
    // 按只读/非只读分批：连续只读工具并行，其余串行
    var i = 0;
    while (i < calls.length) {
      if (token.isCancelled) return;
      bool parallelSafe(Tool? t) => t != null && (t.spec.isReadOnly || t.spec.name == 'Task');
      if (parallelSafe(options.tools[calls[i].name])) {
        final batch = <({String id, String name, Map<String, dynamic> input})>[];
        while (i < calls.length && batch.length < 4) {
          final t = options.tools[calls[i].name];
          if (!parallelSafe(t)) break;
          batch.add(calls[i]);
          i++;
        }
        // 并行批次中的写快照/事件仍通过 _emit 串行落盘
        await Future.wait(batch.map((c) => _runSingleTool(c, token)));
      } else {
        await _runSingleTool(calls[i], token);
        i++;
      }
    }
  }

  Future<void> _runSingleTool(({String id, String name, Map<String, dynamic> input}) call, CancelToken token) async {
    final id = call.id;
    if (token.isCancelled) return;
    final tool = options.tools[call.name];
    if (tool == null) {
      await _emit(EventTypes.toolResult, {
        'id': id,
        'name': call.name,
        'content': '未知工具：${call.name}。可用工具：${options.tools.names().join(', ')}',
        'isError': true,
        'durationMs': 0,
      });
      return;
    }
    final spec = tool.spec;
    if (!_toolsUsedThisTurn.contains(call.name)) _toolsUsedThisTurn.add(call.name);
    final diffPayload = _diffPayloadFor(call.name, call.input);
    await _emit(EventTypes.toolCall, {
      'id': id,
      'name': call.name,
      'input': call.input,
      'risk': spec.risk.name,
      if (diffPayload != null) 'diff': diffPayload,
    });

    // 权限评估
    final decision = options.permissions.evaluate(spec, call.input);
    var allowed = false;
    switch (decision.kind) {
      case DecisionKind.allow:
        allowed = true;
      case DecisionKind.deny:
        await _emit(EventTypes.permissionDecided, {'id': id, 'allow': false, 'by': 'rule', 'reason': decision.reason});
        await _emitToolResult(id, call.name, '权限被拒绝：${decision.reason}', true, 0);
        return;
      case DecisionKind.ask:
        if (token.isCancelled) return;
        final ask = PermissionAsk(
          id: id,
          tool: call.name,
          target: decision.target,
          reason: decision.reason,
          input: call.input,
          risk: spec.risk,
          modelNote: decision.modelNote,
        );
        allowed = await _askPermission(ask, token);
        if (!allowed) {
          await _emit(EventTypes.permissionDecided, {'id': id, 'allow': false, 'by': 'user', 'reason': decision.reason});
          await _emitToolResult(id, call.name, '用户拒绝了该操作（${decision.reason}）', true, 0);
          return;
        }
        await _emit(EventTypes.permissionDecided, {'id': id, 'allow': true, 'by': 'user', 'reason': decision.reason});
    }

    final pre = await _runHook(HookEvents.preToolUse, {
      'session_id': _state.sessionId,
      'tool_name': call.name,
      'tool_input': call.input,
      'tool_use_id': id,
    });
    if (pre.blocked) {
      await _emitToolResult(id, call.name, '被 PreToolUse hook 阻止：${pre.reason ?? ''}', true, 0);
      return;
    }

    final sw = Stopwatch()..start();
    final ctx = ToolContext(
      cwd: options.cwd,
      cancel: token,
      depth: 0,
      sandbox: options.sandbox,
      snapshot: (absPath) async {
        try {
          final data = await options.store.snapshot(absPath);
          await _emit(EventTypes.checkpoint, data);
        } on Object catch (_) {
          // 快照失败不阻塞执行，但记录
          await _emit(EventTypes.info, {'message': '快照失败，无法回退该文件：$absPath'});
        }
      },
      setTodos: (todos) async {
        await _emit(EventTypes.todoUpdated, {'todos': todos.map((t) => t.toJson()).toList()});
      },
      runSubagent: (prompt, {agent, isolation}) =>
          _runSubagent(prompt, agent: agent, isolation: isolation, depth: 0, parentCancel: token),
      askUser: options.askUser,
      background: background,
      onProgress: (data) => _emit(EventTypes.toolProgress, {'id': id, 'name': call.name, ...data}),
      loadSkill: (name) {
        final s = options.skills?.find(name);
        if (s == null) return null;
        _skillsUsedThisTurn.add(s.name);
        final refs = s.references;
        final body = s.body;
        final extra = refs.isEmpty ? '' : '\n\n可参考的附带文件（位于 ${s.dir}）：${refs.join(', ')}';
        return '$body$extra';
      },
    );
    ToolResult result;
    try {
      result = await tool.execute(call.input, ctx);
    } on HarnessError catch (e) {
      result = ToolResult.error(e.userMessage());
    } on Object catch (e) {
      result = ToolResult.error('工具执行异常：$e');
    }
    sw.stop();
    await _emitToolResult(
      id,
      call.name,
      result.content,
      result.isError,
      sw.elapsedMilliseconds,
      images: result.images,
    );

    await _runHook(HookEvents.postToolUse, {
      'session_id': _state.sessionId,
      'tool_name': call.name,
      'tool_input': call.input,
      'tool_use_id': id,
      'tool_response': result.content.length > 2000 ? result.content.substring(0, 2000) : result.content,
      'is_error': result.isError,
    });
  }

  /// 为 Write / Edit / MultiEdit 生成给 TUI 展示 diff 用的数据（限制大小，避免事件过大）。
  Map<String, dynamic>? _diffPayloadFor(String name, Map<String, dynamic> input) {
    const maxLen = 30000;
    String clip(String s) => s.length > maxLen ? s.substring(0, maxLen) : s;
    try {
      switch (name) {
        case 'Write':
          final p = input['file_path'];
          final c = input['content'];
          if (p is! String || c is! String) return null;
          final f = File(resolvePath(options.cwd, p));
          String? old;
          try {
            if (f.existsSync() && f.lengthSync() <= 200 * 1024) old = f.readAsStringSync();
          } on FileSystemException {
            old = null;
          } on FormatException {
            old = null;
          }
          return {'new': clip(c), if (old != null) 'old': clip(old), 'new_file': old == null};
        case 'Edit':
          final o = input['old_string'];
          final n = input['new_string'];
          if (o is String && n is String) return {'old': clip(o), 'new': clip(n), 'new_file': false};
          return null;
        case 'MultiEdit':
          final edits = input['edits'];
          if (edits is List) {
            final olds = <String>[];
            final news = <String>[];
            for (final e in edits) {
              if (e is Map) {
                olds.add('${e['old_string'] ?? ''}');
                news.add('${e['new_string'] ?? ''}');
              }
            }
            return {'old': clip(olds.join('\n')), 'new': clip(news.join('\n')), 'new_file': false};
          }
          return null;
      }
    } on Object {
      return null;
    }
    return null;
  }

  Future<void> _emitToolResult(
    String id,
    String name,
    String content,
    bool isError,
    int durationMs, {
    List<ImageAttachment> images = const [],
  }) async {
    await _emit(EventTypes.toolResult, {
      'id': id,
      'name': name,
      'content': content,
      'isError': isError,
      'durationMs': durationMs,
      if (images.isNotEmpty) 'images': images.map((i) => i.toJson()).toList(),
    });
  }

  Future<bool> _askPermission(PermissionAsk ask, CancelToken token) async {
    _permissionAlwaysById.remove(ask.id);
    final completer = Completer<bool>();
    _pendingPermissions[ask.id] = completer;
    token.addListener(() {
      if (!completer.isCompleted) completer.complete(false);
    });
    await _emit(EventTypes.permissionRequested, {
      'id': ask.id,
      'tool': ask.tool,
      'target': ask.target,
      'reason': ask.reason,
      'risk': ask.risk.name,
      'input': ask.input,
      if (ask.modelNote != null) 'modelNote': ask.modelNote,
    });
    final allowed = await completer.future;
    _pendingPermissions.remove(ask.id);
    final always = _permissionAlwaysById.remove(ask.id) ?? false;
    if (allowed && always) {
      final rule = options.permissions.addSessionAllow(ask.tool, ask.target);
      try {
        await Settings.persistRuleToProject(options.cwd, ask.tool, rule.targetPattern);
      } on Object catch (_) {
        // 持久化失败不影响本次放行
      }
    }
    return allowed;
  }

  /// 子代理：独立上下文、受限工具与深度，只回传最终文本。
  Future<String> _runSubagent(String prompt,
      {String? agent, String? isolation, required int depth, required CancelToken parentCancel}) async {
    if (depth >= TaskToolDepth.max) {
      return '子代理嵌套深度已达上限';
    }
    final def = agent == null ? null : options.commands?.findAgent(agent);
    if (agent != null && def == null) {
      return '未找到子代理定义：$agent';
    }
    var allowedTools = options.tools;
    if (def?.tools != null) {
      final filtered = ToolRegistry();
      for (final name in def!.tools!) {
        final t = options.tools[name];
        if (t != null) filtered.register(t);
      }
      // 子代理默认不能再用 Task 递归（深度也会阻止）
      allowedTools = filtered;
    }
    final model = def?.model ?? _state.model;
    // worktree 隔离：在独立目录与分支中工作，权限边界跟随 worktree 目录
    WorktreeInfo? worktree;
    var subCwd = options.cwd;
    var subPermissions = options.permissions;
    if (isolation == 'worktree') {
      worktree = await createWorktree(options.cwd, worktreesRoot: options.worktreesRoot);
      if (worktree == null) {
        return '无法创建 git worktree（当前目录不是 git 仓库，或 git 不可用）';
      }
      subCwd = worktree.path;
      subPermissions = PermissionEngine(
        cwd: worktree.path,
        mode: options.permissions.mode,
        rules: [...options.permissions.rules],
        allowedDirs: options.permissions.allowedDirs,
      );
      await _emit(EventTypes.info, {'message': '子代理运行在隔离 worktree：${worktree.path}（分支 ${worktree.branch}）'});
    }
    final system = _buildSystem(extra: def?.systemPrompt);
    final messages = <Message>[Message.user(prompt)];
    final counter = {'n': 0};
    final own = CancelToken();
    parentCancel.addListener(own.cancel);
    await _emit(EventTypes.info, {'message': '启动子代理${def == null ? '' : '（${def.name}）'}：${prompt.length > 60 ? '${prompt.substring(0, 60)}...' : prompt}'});
    try {
      for (var turn = 0; turn < options.maxSubagentTurns; turn++) {
        if (own.isCancelled) return '子代理已取消';
        final req = ModelRequest(
          model: model,
          system: system,
          messages: messages,
          tools: allowedTools.specs(),
          thinking: thinkingLevel,
          cancel: own,
        );
        final text = StringBuffer();
        final calls = <({String id, String name, Map<String, dynamic> input})>[];
        HarnessError? error;
        await for (final ev in options.provider.stream(req)) {
          switch (ev) {
            case TextDelta():
              text.write(ev.text);
            case ToolCallEvent():
              calls.add((id: '${ev.id}', name: ev.name, input: ev.input));
            case ModelErrorEvent():
              error = ev.error;
            default:
              break;
          }
        }
        if (error != null) return '子代理失败：${error.userMessage()}';
        messages.add(Message(Role.assistant, [
          if (text.isNotEmpty) TextBlock(text.toString()),
          for (final c in calls) ToolUseBlock(id: c.id, name: c.name, input: c.input),
        ]));
        if (calls.isEmpty) return await _withWorktreeNote(text.toString(), worktree);
        for (final c in calls) {
          final tool = allowedTools[c.name];
          ToolResult res;
          if (tool == null) {
            res = ToolResult.error('未知工具：${c.name}');
          } else {
            final decision = subPermissions.evaluate(tool.spec, c.input);
            var allowed = decision.kind == DecisionKind.allow;
            if (decision.kind == DecisionKind.ask) {
              allowed = await _askPermission(
                PermissionAsk(
                  id: 'sub-${counter['n']! + 1}-${c.id}',
                  tool: c.name,
                  target: decision.target,
                  reason: decision.reason,
                  input: c.input,
                  risk: tool.spec.risk,
                  modelNote: decision.modelNote,
                ),
                own,
              );
            }
            if (!allowed) {
              res = ToolResult.error('权限被拒绝：${decision.reason}');
            } else {
              final ctx = ToolContext(
                cwd: subCwd,
                cancel: own,
                depth: depth + 1,
                sandbox: options.sandbox,
                snapshot: (absPath) async {
                  try {
                    final data = await options.store.snapshot(absPath);
                    await _emit(EventTypes.checkpoint, data);
                  } on Object catch (_) {}
                },
                setTodos: null,
                runSubagent: null,
                askUser: null,
                loadSkill: null,
                background: background,
              );
              try {
                res = await tool.execute(c.input, ctx);
              } on Object catch (e) {
                res = ToolResult.error('工具执行异常：$e');
              }
            }
          }
          messages.add(Message(Role.tool, [
            ToolResultBlock(toolUseId: c.id, content: res.content, isError: res.isError)
          ]));
        }
      }
      return await _withWorktreeNote('子代理达到最大轮次（${options.maxSubagentTurns}），未能完成', worktree);
    } finally {
      parentCancel.removeListener(own.cancel);
      await _runHook(HookEvents.subagentStop, {'session_id': _state.sessionId});
    }
  }

  /// worktree 隔离结束时：无改动则自动清理，有改动则保留并附带说明。
  Future<String> _withWorktreeNote(String result, WorktreeInfo? worktree) async {
    if (worktree == null) return result;
    final changed = await worktreeHasChanges(worktree);
    if (!changed) {
      final cleaned = await cleanupWorktree(worktree, hasChanges: false);
      return '$result\n[worktree 无改动，${cleaned ? '已清理' : '清理失败，路径：${worktree.path}'}]';
    }
    return '$result\n[${worktree.summary}，有改动未清理；可运行 git -C "${worktree.path}" diff 查看]';
  }

  Future<void> dispose() async {
    cancel();
    await background.killAll();
    // 等待正在进行的回合响应取消并收尾（最多 5 秒），避免回合继续向已关闭的事件流写入
    try {
      await _queue.timeout(const Duration(seconds: 5), onTimeout: () {});
    } on Object {
      // 回合自身抛出的异常已在 submit 内部处理
    }
    // 落盘尚未写入的流式增量事件，避免退出时丢失最后一段输出
    try {
      await options.store.flush();
    } on Object {
      // 退出阶段写盘失败不阻塞关闭
    }
    await _controller.close();
  }
}

/// 避免循环导入 misc_tools 的深度常量。
abstract final class TaskToolDepth {
  static const int max = 2;
}

class _ModelResult {
  final String text;
  final String thinking;
  final List<({String id, String name, Map<String, dynamic> input})> toolCalls;
  final TokenUsage usage;
  final HarnessError? error;
  final bool cancelled;
  _ModelResult({
    this.text = '',
    this.thinking = '',
    this.toolCalls = const [],
    this.usage = const TokenUsage(),
    this.error,
    this.cancelled = false,
  });
}
