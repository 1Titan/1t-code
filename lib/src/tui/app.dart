import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../app/bootstrap.dart';
import '../context/context.dart';
import '../core/errors.dart';
import '../core/events.dart';
import '../core/models.dart';
import '../core/state.dart';
import '../core/thinking.dart';
import '../core/version.dart';
import '../engine/engine.dart';
import '../update/updater.dart';
import '../extensions/commands.dart';
import '../extensions/plugins.dart';
import '../extensions/skill_commands.dart';
import '../i18n/i18n.dart';
import '../orchestrator/orchestrator.dart';
import '../providers/model_listing.dart';
import '../sessions/store.dart';
import 'image_protocol.dart';
import 'input_editor.dart';
import 'keybindings.dart';
import 'keys.dart';
import 'modal.dart';
import 'orchestrator_panel.dart';
import 'stats.dart';
import 'screen.dart';
import 'sidebar.dart';
import 'terminal.dart';
import 'thinking_overlay.dart';
import 'transcript.dart';
import 'width.dart';

class _PermissionModal {
  final PermissionAsk ask;
  int selected = 0;
  _PermissionModal(this.ask);
}

class _AskModal {
  final String question;
  final List<String> options;
  final void Function(String?) respond;
  int selected = 0;
  _AskModal(this.question, this.options, this.respond);
}

class _UpdatePrompt {
  final UpdateInfo info;
  int selected = 0; // 0 = 取消，1 = 更新
  _UpdatePrompt(this.info);
}

class _UpdateProgress {
  final String version;
  int received = 0;
  int? total;
  bool installing = false;
  String? error;
  _UpdateProgress(this.version);
}

/// 用户在会话选择器里选中某会话后，由 TUI 退出并交给入口重新以该会话启动。
class TuiSwitch {
  final String sessionId;
  final String cwd;
  const TuiSwitch({required this.sessionId, required this.cwd});
}

class _SessionPicker {
  final List<SessionMeta> sessions;
  int selected;
  int top = 0;
  _SessionPicker(this.sessions, {this.selected = 0});
}

class _ModelPicker {
  final List<ModelInfo> models;
  final String current;
  int selected;
  int top = 0;
  _ModelPicker(this.models, {required this.current, this.selected = 0});
}

/// 内置命令 → 当前语言的说明（随系统语言自动切换）。
Map<String, String> get builtinCommands => {
      '/help': tr('cmd.help'),
      '/model': tr('cmd.model'),
      '/mode': tr('cmd.mode'),
      '/thinking': tr('cmd.thinking'),
      '/compact': tr('cmd.compact'),
      '/context': tr('cmd.context'),
      '/cost': tr('cmd.cost'),
      '/clear': tr('cmd.clear'),
      '/resume': tr('cmd.resume'),
      '/orchestrator': tr('cmd.orchestrator'),
      '/skills': tr('cmd.skills'),
      '/agents': tr('cmd.agents'),
      '/mcp': tr('cmd.mcp'),
      '/permissions': tr('cmd.permissions'),
      '/doctor': tr('cmd.doctor'),
      '/init': tr('cmd.init'),
      '/image': tr('cmd.image'),
      '/theme': tr('cmd.theme'),
      '/style': tr('cmd.style'),
      '/plugin': tr('cmd.plugin'),
      '/review': tr('cmd.review'),
      '/stats': tr('cmd.stats'),
      '/quit': tr('cmd.quit'),
    };

/// 全屏 TUI 主程序：事件流 → TranscriptModel → Screen → 行级 diff 输出。
class TuiApp {
  final AppBundle bundle;

  /// 可选的共享输入流（`/resume` 重建 TUI 时由入口传入同一份广播流，避免重复订阅 stdin）。
  final Stream<String>? inputStream;

  /// 启动时直接进入 Orchestrator 模式（`1t --orchestrator`），等待输入愿望。
  final bool startOrchestratorMode;
  final Terminal terminal = Terminal();
  Theme theme;
  final TranscriptModel transcript = TranscriptModel();
  final InputEditor editor = InputEditor();
  final FrameRenderer _renderer = FrameRenderer();
  final KeyParser _parser = KeyParser();

  StreamSubscription<AgentEvent>? _evSub;
  StreamSubscription<String>? _inSub;
  StreamSubscription<void>? _resizeSub;
  Timer? _timer;
  final Completer<void> _finished = Completer<void>();

  bool _dirty = true;
  bool _exitRequested = false;
  bool _expandTools = false;
  int _scroll = 0;
  int _tick = 0;
  bool _ctrlCHint = false;
  DateTime _lastCtrlC = DateTime.fromMillisecondsSinceEpoch(0);
  List<TodoItem> _todos = [];
  late String _model;
  late PermissionMode _mode;
  String? _mcpStatus;
  _PermissionModal? _permModal;
  final List<_PermissionModal> _permQueue = [];
  _AskModal? _askModal;
  InfoModalState? _infoModal;
  _UpdatePrompt? _updatePrompt;
  _UpdateProgress? _updateProgress;
  bool _updateChecked = false;
  ThinkingOverlay? _thinkingOverlay;
  KeyBindings _keys = KeyBindings.defaultsOnly();
  final List<ImageAttachment> _pendingImages = [];
  final List<ImageAttachment> _renderImages = [];
  int _imageEmitCursor = 0;
  ImageProtocol _imageProtocol = ImageProtocol.none;
  List<({String label, String insert, String description})> _suggestions = const [];
  int _suggestionIndex = 0;
  _SessionPicker? _picker;
  _ModelPicker? _modelPicker;
  bool _modelPickerLoading = false;
  OrchestratorManager? _orchestrator;
  bool _orchActive = false;
  String? _viewAgentId;
  StreamSubscription<void>? _orchSub;
  final Map<String, TranscriptModel> _agentTranscripts = {};
  final Map<String, int> _agentEventCursor = {};
  final List<({int start, int end, String id})> _agentTabHits = [];
  final List<({int row, int rowEnd, int start, int end, String id})> _agentCardHits = [];
  bool _mouseReporting = false;
  TuiSwitch? _pendingSwitch;
  DateTime? _modeToastUntil;
  String _toastText = '';
  Map<String, SkillCommand> _skillCommands = const {};
  // 空闲时 transcript 渲染缓存（键：宽度/主题/展开状态/内容版本），使滚轮滚动每帧零重排
  String? _transcriptCacheKey;
  List<String> _transcriptCacheLines = const [];
  // 连续滚动按键/滚轮的时间与计数（用于平滑加速）
  DateTime _lastScrollAt = DateTime.fromMillisecondsSinceEpoch(0);
  int _scrollBurst = 0;

  TuiApp(this.bundle, {Theme? theme, this.inputStream, this.startOrchestratorMode = false}) : theme = theme ?? Theme.dark {
    _model = bundle.engine.state.model;
    _mode = bundle.engine.state.mode;
    // 恢复历史会话（--resume / fork / `/resume` 切换）时把已有消息回填到 transcript，避免界面空白
    final history = bundle.engine.state.messages;
    if (history.isNotEmpty) {
      transcript.seedFromMessages(history);
    }
  }

  Engine get engine => bundle.engine;
  bool get _running =>
      _viewAgentId != null && _orchActive ? (_agentTranscripts[_viewAgentId]?.running ?? false) : transcript.running;

  /// 运行 TUI。返回 null 表示正常退出；返回 [TuiSwitch] 表示用户通过 /resume 选择切换到另一个会话。
  Future<TuiSwitch?> run() async {
    final colorOk = terminal.enter();
    if (!colorOk) theme = Theme.noColor;
    _keys = await KeyBindings.load(engine.state.cwd);
    // 启动时扫描 <cwd>/.agent/skills/*/SKILL.md，目录名为命令名
    _skillCommands = await discoverSkillCommands(engine.state.cwd);
    _imageProtocol = detectImageProtocol();
    if (startOrchestratorMode && !_orchActive) {
      _createOrchestrator('');
    }
    _evSub = engine.events.listen(_onEvent);
    _inSub = (inputStream ?? terminal.input()).listen(_onInput);
    try {
      _resizeSub = terminal.resizes().listen((_) {
        _renderer.invalidate();
        _dirty = true;
      });
    } on Object catch (_) {
      // resize 探测不可用不影响运行
    }
    transcript.addInfo(tr(
      transcript.items.isEmpty ? 'session.entered' : 'session.resumed',
      vars: {'id': engine.state.sessionId, 'n': '${transcript.items.length}'},
    ));
    _timer = Timer.periodic(const Duration(milliseconds: 33), (_) => _tickFrame());
    _renderNow(full: true);
    unawaited(_checkForUpdate());
    await _finished.future;
    await _cleanup();
    return _pendingSwitch;
  }

  /// 切换到另一个会话：记录目标后退出当前 TUI，由入口重新启动到该会话。
  void _switchToSession(String sessionId, String cwd) {
    _pendingSwitch = TuiSwitch(sessionId: sessionId, cwd: cwd);
    _quit();
  }

  /// 向当前 provider 的 API 拉取可用模型并打开模型选择器。
  Future<void> _openModelPicker() async {
    if (_modelPickerLoading) return;
    _modelPickerLoading = true;
    _showToast(tr('modelPicker.loading'));
    _renderNow();
    try {
      final models = await listModelsForProvider(engine.options.provider);
      if (_finished.isCompleted) return;
      if (models.isEmpty) {
        transcript.addInfo(tr('modelPicker.empty'), error: true);
        _dirty = true;
        return;
      }
      final idx = models.indexWhere((m) => m.id == _model);
      _modelPicker = _ModelPicker(models, current: _model, selected: idx < 0 ? 0 : idx);
      _suggestions = const [];
      _dirty = true;
      _renderNow();
    } on Object catch (e) {
      if (_finished.isCompleted) return;
      transcript.addInfo(tr('modelPicker.failed', vars: {'msg': asHarnessError(e).userMessage()}), error: true);
      _dirty = true;
    } finally {
      _modelPickerLoading = false;
    }
  }

  void _handleModelPickerKey(KeyEvent k) {
    final p = _modelPicker;
    if (p == null) return;
    final n = p.models.length;
    switch (k.type) {
      case KeyType.up:
      case KeyType.wheelUp:
        p.selected = (p.selected - 1 + n) % n;
      case KeyType.down:
      case KeyType.wheelDown:
        p.selected = (p.selected + 1) % n;
      case KeyType.pageUp:
        p.selected = (p.selected - 5).clamp(0, n - 1);
      case KeyType.pageDown:
        p.selected = (p.selected + 5).clamp(0, n - 1);
      case KeyType.home:
        p.selected = 0;
      case KeyType.end:
        p.selected = n - 1;
      case KeyType.enter:
        final model = p.models[p.selected].id;
        _modelPicker = null;
        _model = model;
        unawaited(engine.setModel(model));
        _showToast(tr('modelPicker.switched', vars: {'model': model}));
      case KeyType.escape:
        _modelPicker = null;
      default:
        break;
    }
    _dirty = true;
  }

  // ---------- Orchestrator 多 agent 模式 ----------

  OrchestratorManager _createOrchestrator(String wish) {
    final manager = OrchestratorManager(mainEngine: engine, wish: wish);
    _orchestrator = manager;
    _orchActive = true;
    _viewAgentId = null;
    _agentTranscripts.clear();
    _agentEventCursor.clear();
    _orchSub = manager.updates.listen((_) => _onOrchestratorUpdate());
    engine.options.tools.register(manager.dispatchTool);
    engine.setExtraSystemPrompt(manager.systemPrompt);
    if (!engine.options.permissions.rules.any((r) => r.tool == 'DispatchTasks')) {
      engine.options.permissions.addSessionAllow('DispatchTasks', '*');
    }
    _setMouseReporting(true);
    _dirty = true;
    return manager;
  }

  /// 模式已开启但尚未提交愿望时，把用户输入的第一条消息绑定为本次愿望。
  void _bindOrchestratorWish(String text) {
    final m = _orchestrator;
    if (!_orchActive || m == null) return;
    if (m.wish.trim().isNotEmpty) return;
    m.setWish(text);
    engine.setExtraSystemPrompt(m.systemPrompt);
  }

  /// 提交 Orchestrator 主代理任务；如果主代理一轮结束后仍未派发任何子代理，
  /// 自动追加提醒让它立即调用 DispatchTasks（最多提醒 2 次）。
  void _submitOrchestrator(String text, OrchestratorManager m,
      {int nudges = 0, List<ImageAttachment> images = const []}) {
    unawaited(() async {
      try {
        await engine.submit(text, images: images);
      } on Object catch (e) {
        transcript.addInfo('提交失败：${asHarnessError(e).userMessage()}', error: true);
        _dirty = true;
        return;
      }
      if (!_orchActive || _orchestrator != m || m.disposed) return;
      if (m.agents.isNotEmpty || nudges >= 2) return;
      final recent = engine.history.reversed.take(8).map((e) => e.type).toList();
      if (recent.contains(EventTypes.cancelled)) return;
      _showToast('主代理尚未派发子代理，正在要求其立即派发…');
      _dirty = true;
      _submitOrchestrator(
        '你还没有调用 DispatchTasks 派发任何子代理。请遵守 Orchestrator 规则：不要自己实现，'
        '立即拆解愿望并调用 DispatchTasks 派发至少 2 个自包含任务的子代理（给出任务目标、文件范围与验收标准）。',
        m,
        nudges: nudges + 1,
      );
    }());
  }

  Future<void> _handleOrchestrator(String args) async {
    final a = args.trim();
    final lower = a.toLowerCase();
    if (a.isEmpty) {
      if (!_orchActive || _orchestrator == null) {
        _showInfo(
          'Orchestrator',
          [
            '多 agent 许愿式编程模式：一句话愿望由主代理拆解并派发给多个子代理并行完成。',
            '',
            '用法：',
            '  /orchestrator on         开启 Orchestrator 模式（下一条消息作为愿望）',
            '  /orchestrator <愿望>     开启 Orchestrator 模式并立即执行愿望',
            '  /orchestrator agents     查看子代理状态列表',
            '  /orchestrator main       返回主会话',
            '  /orchestrator <编号|名称> 进入某个子代理会话查看进度',
            '  /orchestrator off        退出 Orchestrator 模式',
            '',
            '查看子代理：点击右侧的子代理卡片进入其会话，点击「主会话」卡片或按 Esc 返回；Ctrl+G 也可循环切换。',
          ].join('\n'),
        );
      } else {
        _showInfo('Orchestrator', _orchestratorSummary());
      }
      return;
    }
    if (lower == 'on') {
      if (_orchActive) {
        _showToast('Orchestrator 模式已开启');
        return;
      }
      await _stopOrchestrator();
      _createOrchestrator('');
      _showToast('Orchestrator 模式已开启：输入愿望开始');
      _renderNow();
      return;
    }
    if (lower == 'off') {
      if (!_orchActive && _orchestrator == null) {
        transcript.addInfo('当前未开启 Orchestrator 模式');
        _dirty = true;
        return;
      }
      await _stopOrchestrator();
      _showToast('已退出 Orchestrator 模式');
      return;
    }
    if (lower == 'main') {
      _switchAgentView(null);
      return;
    }
    if (lower == 'agents' || lower == 'status') {
      final m = _orchestrator;
      if (m == null || m.agents.isEmpty) {
        _showInfo('Orchestrator 子代理', '尚未派发子代理。\n用 /orchestrator <愿望> 开启模式。');
      } else {
        _showInfo('Orchestrator 子代理', _orchestratorSummary());
      }
      return;
    }
    if (_orchActive && _orchestrator != null) {
      final found = _orchestrator!.findAgent(a);
      if (found != null) {
        _switchAgentView(found.id);
        return;
      }
    }
    if (engine.isRunning) {
      transcript.addInfo('当前有任务运行中，请等待完成或取消后再开启新的 Orchestrator 愿望', error: true);
      _dirty = true;
      return;
    }
    // 已通过 `/orchestrator on` 开启且尚未绑定愿望时，直接复用当前 Orchestrator 模式
    final existing = _orchestrator;
    if (_orchActive && existing != null && existing.wish.trim().isEmpty && existing.agents.isEmpty) {
      existing.setWish(a);
      engine.setExtraSystemPrompt(existing.systemPrompt);
      _showToast('Orchestrator 模式已开启');
      _dirty = true;
      _submitOrchestrator(a, existing);
      return;
    }
    await _stopOrchestrator();
    final created = _createOrchestrator(a);
    _showToast('Orchestrator 模式已开启');
    _renderNow();
    _submitOrchestrator(a, created);
  }

  Future<void> _stopOrchestrator() async {
    await _orchSub?.cancel();
    _orchSub = null;
    final m = _orchestrator;
    _orchestrator = null;
    _orchActive = false;
    _viewAgentId = null;
    engine.options.tools.unregister('DispatchTasks');
    engine.setExtraSystemPrompt(null);
    _setMouseReporting(false);
    _agentTabHits.clear();
    _agentTranscripts.clear();
    _agentEventCursor.clear();
    _dirty = true;
    if (m != null) await m.dispose();
  }

  void _onOrchestratorUpdate() {
    final m = _orchestrator;
    if (m == null || m.disposed) {
      _dirty = true;
      return;
    }
    if (_viewAgentId != null) _syncAgentTranscript(_viewAgentId!);
    _dirty = true;
  }

  void _syncAgentTranscript(String id) {
    final m = _orchestrator;
    if (m == null) return;
    var model = _agentTranscripts[id];
    var cursor = _agentEventCursor[id] ?? 0;
    if (model == null) {
      model = TranscriptModel();
      final a = m.agentById(id);
      if (a != null) {
        model.addInfo('子代理 ${a.name}（${a.role}）· ${a.statusLabel}');
        final preview = a.taskPrompt.replaceAll('\n', ' ');
        model.addInfo('任务：${preview.length > 220 ? '${preview.substring(0, 220)}…' : preview}');
      }
      _agentTranscripts[id] = model;
      cursor = 0;
    }
    final events = m.eventsOf(id);
    var skippedTaskMessage = cursor > 0;
    for (var i = cursor; i < events.length; i++) {
      final e = events[i];
      if (e.type == EventTypes.userMessage && !skippedTaskMessage) {
        // 第一条 user_message 是派发给子代理的任务提示词，界面用上面的摘要代替
        skippedTaskMessage = true;
        continue;
      }
      model.apply(e);
    }
    _agentEventCursor[id] = events.length;
    final agent = m.agentById(id);
    if (agent != null && agent.status != OrchestratorAgentStatus.running && model.running) {
      model.running = false;
    }
  }

  void _switchAgentView(String? id) {
    if (id != null) _syncAgentTranscript(id);
    _viewAgentId = id;
    _scroll = 0;
    _suggestions = const [];
    _suggestionIndex = 0;
    _transcriptCacheKey = null;
    _dirty = true;
    _renderNow();
  }

  void _cycleAgentView() {
    final m = _orchestrator;
    if (m == null || !_orchActive) return;
    final ids = <String?>[null, ...m.agents.map((a) => a.id)];
    final idx = ids.indexOf(_viewAgentId);
    _switchAgentView(ids[(idx + 1) % ids.length]);
  }

  void _handleAgentClick(KeyEvent k) {
    final col = k.col;
    final row = k.row;
    if (col == null || row == null) return;
    final x = col - 1;
    final y = row - 1;
    // 右侧子代理组件面板（宽终端）
    for (final hit in _agentCardHits) {
      if (y >= hit.row && y <= hit.rowEnd && x >= hit.start && x <= hit.end) {
        _switchAgentView(hit.id == 'main' ? null : hit.id);
        return;
      }
    }
    // 窄终端退回顶部标签栏（屏幕第 2 行，1 起始）
    if (row != 2) return;
    for (final hit in _agentTabHits) {
      if (x >= hit.start && x < hit.end) {
        _switchAgentView(hit.id == 'main' ? null : hit.id);
        return;
      }
    }
  }

  void _setMouseReporting(bool on) {
    if (_mouseReporting == on) return;
    _mouseReporting = on;
    if (!terminal.isTty) return;
    stdout.write(on ? '\x1b[?1000h\x1b[?1006h' : '\x1b[?1000l\x1b[?1006l');
  }

  String _orchestratorSummary() {
    final m = _orchestrator!;
    final sb = StringBuffer()
      ..writeln('愿望：${m.wish}')
      ..writeln('状态：${_orchActive ? '已开启' : '已关闭'} · 子代理 ${m.agents.length} 个')
      ..writeln('');
    for (final a in m.agents) {
      final dur = a.durationMs != null ? ' · ${a.durationMs}ms' : '';
      sb.writeln('  ${a.index}. ${a.name}（${a.role}） ${a.statusIcon} ${a.statusLabel}$dur');
      if (a.files.isNotEmpty) sb.writeln('     负责：${a.files.join(', ')}');
      if (a.error != null && a.error!.trim().isNotEmpty) {
        sb.writeln('     原因：${a.error!.split('\n').first}');
      }
    }
    if (m.agents.isNotEmpty) {
      sb
        ..writeln('')
        ..writeln('点击右侧子代理卡片进入会话，点击「主会话」卡片或按 Esc 返回；Ctrl+G 循环切换，/orchestrator <编号|名称> 直接进入。');
    }
    return sb.toString().trimRight();
  }

  void _drawAgentTabs(Screen screen, int cols) {
    _agentTabHits.clear();
    final m = _orchestrator;
    if (m == null || !_orchActive) return;
    final sb = StringBuffer();
    var x = 0;
    void segment(String id, String plain, String styled) {
      final w = displayWidth(plain);
      if (x + w > cols) return;
      _agentTabHits.add((start: x, end: x + w, id: id));
      sb.write(styled);
      x += w;
    }

    final mainSel = _viewAgentId == null;
    const mainPlain = ' 主会话 ';
    segment(
      'main',
      mainPlain,
      mainSel
          ? (theme.color ? '\x1b[48;5;${theme.accent}m\x1b[30m$mainPlain\x1b[0m' : '[$mainPlain]')
          : theme.subtle(mainPlain),
    );
    for (final a in m.agents) {
      final sel = _viewAgentId == a.id;
      final plain = ' ${a.index} ${a.name} ${a.statusIcon} ';
      final color = switch (a.status) {
        OrchestratorAgentStatus.done => theme.success,
        OrchestratorAgentStatus.error => theme.danger,
        OrchestratorAgentStatus.running => theme.warning,
        _ => theme.muted,
      };
      segment(
        a.id,
        plain,
        sel ? (theme.color ? '\x1b[48;5;${theme.accent}m\x1b[30m$plain\x1b[0m' : '[$plain]') : theme.fg(color, plain),
      );
    }
    if (x < cols) sb.write(theme.bgc(theme.surface, ' ' * (cols - x)));
    screen.put(1, 0, truncateToWidth(sb.toString(), cols, preserveAnsi: true));
  }

  Future<void> _openSessionPicker([String? directId]) async {
    try {
      final sessions = await SessionStore.listSessions(cwd: engine.state.cwd);
      if (directId != null && directId.isNotEmpty) {
        final target = sessions.where((s) => s.sessionId == directId).firstOrNull;
        if (target == null) {
          transcript.addInfo('未找到会话：$directId', error: true);
          _dirty = true;
          return;
        }
        _switchToSession(target.sessionId, target.cwd);
        return;
      }
      if (sessions.isEmpty) {
        transcript.addInfo('暂无历史会话');
        _dirty = true;
        return;
      }
      _picker = _SessionPicker(sessions, selected: 0);
      _suggestions = const [];
      _dirty = true;
    } on Object catch (e) {
      transcript.addInfo('读取会话失败：$e', error: true);
      _dirty = true;
    }
  }

  void _handlePickerKey(KeyEvent k) {
    final p = _picker;
    if (p == null) return;
    final n = p.sessions.length;
    switch (k.type) {
      case KeyType.up:
      case KeyType.wheelUp:
        p.selected = (p.selected - 1 + n) % n;
      case KeyType.down:
      case KeyType.wheelDown:
        p.selected = (p.selected + 1) % n;
      case KeyType.pageUp:
        p.selected = (p.selected - 5).clamp(0, n - 1);
      case KeyType.pageDown:
        p.selected = (p.selected + 5).clamp(0, n - 1);
      case KeyType.home:
        p.selected = 0;
      case KeyType.end:
        p.selected = n - 1;
      case KeyType.enter:
        final s = p.sessions[p.selected];
        _picker = null;
        _switchToSession(s.sessionId, s.cwd);
      case KeyType.escape:
        _picker = null;
      default:
        break;
    }
    _dirty = true;
  }

  Future<void> _cleanup() async {
    _timer?.cancel();
    await _evSub?.cancel();
    await _inSub?.cancel();
    await _resizeSub?.cancel();
    await _orchSub?.cancel();
    _orchSub = null;
    final orch = _orchestrator;
    _orchestrator = null;
    _orchActive = false;
    engine.options.tools.unregister('DispatchTasks');
    engine.setExtraSystemPrompt(null);
    _setMouseReporting(false);
    await orch?.dispose();
    terminal.leave();
    await bundle.dispose();
  }

  void _quit() {
    if (_exitRequested) return;
    _exitRequested = true;
    if (!_finished.isCompleted) _finished.complete();
  }

  /// 供 AskUserQuestion 工具调用：弹出选项弹窗并等待回答。
  Future<String?> askUser(String question, List<String>? options) {
    final completer = Completer<String?>();
    final opts = (options == null || options.isEmpty) ? ['继续'] : options;
    _askModal = _AskModal(question, opts, (answer) {
      _askModal = null;
      _dirty = true;
      if (!completer.isCompleted) completer.complete(answer);
    });
    _dirty = true;
    return completer.future;
  }

  void _onEvent(AgentEvent e) {
    transcript.apply(e);
    switch (e.type) {
      case EventTypes.permissionRequested:
        final modal = _PermissionModal(PermissionAsk(
          id: e.data['id'] as String? ?? '',
          tool: e.data['tool'] as String? ?? '',
          target: e.data['target'] as String? ?? '',
          reason: e.data['reason'] as String? ?? '',
          input: (e.data['input'] as Map?)?.cast<String, dynamic>() ?? const {},
          risk: Risk.values.firstWhere((r) => r.name == e.data['risk'], orElse: () => Risk.exec),
          modelNote: e.data['modelNote'] as String?,
        ));
        if (_permModal == null) {
          _permModal = modal;
        } else {
          _permQueue.add(modal);
        }
      case EventTypes.permissionDecided:
        if (_permModal?.ask.id == e.data['id']) {
          _advancePermModal();
        } else {
          _permQueue.removeWhere((m) => m.ask.id == e.data['id']);
        }
      case EventTypes.todoUpdated:
        _todos = ((e.data['todos'] as List?) ?? const [])
            .map((t) => TodoItem.fromJson((t as Map).cast<String, dynamic>()))
            .toList();
      case EventTypes.modelChanged:
        if (e.data['model'] != null) _model = e.data['model'] as String;
      case EventTypes.modeChanged:
        _mode = PermissionMode.parse(e.data['mode'] as String?);
      case EventTypes.turnCompleted:
      case EventTypes.error:
      case EventTypes.cancelled:
        _scroll = 0;
        _permModal = null;
        _permQueue.clear();
      default:
        break;
    }
    _dirty = true;
  }

  void _advancePermModal() {
    _permModal = _permQueue.isEmpty ? null : _permQueue.removeAt(0);
  }

  void _onInput(String chunk) {
    for (final k in _parser.feed(chunk)) {
      _handleKey(k);
      _updateSuggestions();
    }
    _dirty = true;
    // 立即重绘而不是等下一个 33ms 计时器，滚动/输入无额外延迟
    if (!_running) _renderNow();
  }

  /// 平滑滚动：连续的滚轮/方向键滚动会逐步加速（1→2→3→5 行），停止后恢复 1 行。
  void _scrollBy(int direction) {
    final now = DateTime.now();
    if (now.difference(_lastScrollAt) < const Duration(milliseconds: 90)) {
      _scrollBurst = min(_scrollBurst + 1, 20);
    } else {
      _scrollBurst = 0;
    }
    _lastScrollAt = now;
    final step = switch (_scrollBurst) {
      >= 8 => 5,
      >= 4 => 3,
      >= 2 => 2,
      _ => 1,
    };
    if (direction > 0) {
      _scroll = min(_scroll + step, 100000);
    } else {
      _scroll = max(0, _scroll - step);
    }
  }

  void _handleKey(KeyEvent k) {
    if (_picker != null) {
      _handlePickerKey(k);
      return;
    }
    if (_modelPicker != null) {
      _handleModelPickerKey(k);
      return;
    }
    if (_permModal != null) {
      _handlePermissionKey(k);
      return;
    }
    if (_askModal != null) {
      _handleAskKey(k);
      return;
    }
    if (_thinkingOverlay != null) {
      _handleThinkingKey(k);
      return;
    }
    if (_updatePrompt != null) {
      _handleUpdatePromptKey(k);
      return;
    }
    if (_updateProgress != null) {
      final progress = _updateProgress!;
      if (progress.error != null && (k.type == KeyType.escape || k.type == KeyType.enter)) {
        _updateProgress = null;
        _dirty = true;
      }
      return;
    }
    if (_infoModal != null) {
      _handleInfoModalKey(k);
      return;
    }
    if (_orchActive && k.type == KeyType.mouse && k.text == 'click') {
      _handleAgentClick(k);
      return;
    }
    if (_orchActive && k.type == KeyType.ctrlG) {
      _cycleAgentView();
      return;
    }
    if (_viewAgentId != null) {
      switch (k.type) {
        case KeyType.escape:
          _switchAgentView(null);
        case KeyType.wheelUp:
          _scrollBy(3);
        case KeyType.wheelDown:
          _scrollBy(-3);
        case KeyType.pageUp:
          _scroll = min(_scroll + max(1, terminal.rows ~/ 2), 100000);
        case KeyType.pageDown:
          _scroll = max(0, _scroll - max(1, terminal.rows ~/ 2));
        case KeyType.ctrlC:
          _handleCtrlC();
        default:
          break;
      }
      _dirty = true;
      return;
    }
    // 鼠标滚轮：只滚动 transcript（不切换输入历史）
    if (k.type == KeyType.wheelUp) {
      _scrollBy(3);
      return;
    }
    if (k.type == KeyType.wheelDown) {
      _scrollBy(-3);
      return;
    }
    if (k.type == KeyType.mouse) return;
    // 补全浮层打开时：↑/↓ 选择、Tab 采用、Esc 关闭、Enter 执行或采用
    if (_suggestions.isNotEmpty) {
      final n = _suggestions.length;
      if (k.type == KeyType.up) {
        _suggestionIndex = (_suggestionIndex - 1 + n) % n;
        return;
      }
      if (k.type == KeyType.down) {
        _suggestionIndex = (_suggestionIndex + 1) % n;
        return;
      }
      if (k.type == KeyType.tab) {
        _acceptSuggestion();
        return;
      }
      if (k.type == KeyType.escape) {
        _suggestions = const [];
        return;
      }
      if (k.type == KeyType.enter && !_keys.matches(k, 'newline')) {
        final t = editor.text.trim();
        final space = t.indexOf(' ');
        final head = space < 0 ? t : t.substring(0, space);
        final custom = t.startsWith('/') ? bundle.commands.findCommand(t.substring(1)) : null;
        final skill = head.startsWith('/') ? _skillCommands[head.substring(1)] : null;
        if (builtinCommands.containsKey(t) || custom != null || skill != null) {
          _submit();
        } else {
          _acceptSuggestion();
        }
        return;
      }
    }
    // 可配置键位（keybindings.json）优先匹配
    if (_keys.matches(k, 'interrupt')) {
      _handleInterrupt();
      return;
    }
    if (_keys.matches(k, 'cycle_mode')) {
      _cycleMode();
      return;
    }
    if (_keys.matches(k, 'expand_tools')) {
      _expandTools = !_expandTools;
      return;
    }
    if (_keys.matches(k, 'undo')) {
      editor.undo();
      return;
    }
    switch (k.type) {
      case KeyType.char:
        _ctrlCHint = false;
        editor.insert(k.text);
      case KeyType.paste:
        editor.insert(k.text.replaceAll('\r\n', '\n').replaceAll('\r', '\n'));
      case KeyType.enter:
        if (_keys.matches(k, 'newline')) {
          editor.insertNewline();
        } else {
          _submit();
        }
      case KeyType.backspace:
        editor.backspace();
      case KeyType.delete:
        editor.deleteForward();
      case KeyType.left:
        editor.moveLeft();
      case KeyType.right:
        editor.moveRight();
      case KeyType.home:
        editor.moveHome();
      case KeyType.end:
        editor.moveEnd();
      case KeyType.up:
        // 不开启鼠标上报时终端把滚轮转成上/下方向键：单行输入下只用于滚动界面，
        // 不再切换历史消息（历史消息改用 Ctrl+P / Ctrl+N）。
        if (!editor.text.contains('\n')) _scrollBy(1);
      case KeyType.down:
        if (!editor.text.contains('\n')) _scrollBy(-1);
      case KeyType.ctrlP:
        if (!editor.text.contains('\n')) editor.historyPrev();
      case KeyType.ctrlN:
        if (!editor.text.contains('\n')) editor.historyNext();
      case KeyType.pageUp:
        _scroll = min(_scroll + max(1, terminal.rows ~/ 2), 100000);
      case KeyType.pageDown:
        _scroll = max(0, _scroll - max(1, terminal.rows ~/ 2));
      case KeyType.escape:
        _handleInterrupt();
      case KeyType.tab:
        _updateSuggestions();
        if (_suggestions.isNotEmpty) _acceptSuggestion();
      case KeyType.shiftTab:
        _cycleMode();
      case KeyType.ctrlC:
        _handleCtrlC();
      case KeyType.ctrlD:
        if (editor.isEmpty && !_running) _quit();
      case KeyType.ctrlL:
        _renderer.invalidate();
      case KeyType.ctrlO:
        _expandTools = !_expandTools;
      case KeyType.ctrlU:
        editor.clear();
      case KeyType.ctrlR:
        transcript.addInfo('提示：退出后可用 `1t sessions search <关键词>` 搜索历史会话');
      default:
        break;
    }
  }

  void _handleInterrupt() {
    if (_running) {
      engine.cancel();
    } else if (editor.text.isNotEmpty) {
      editor.clear();
    }
  }

  void _handleCtrlC() {
    if (_running) {
      engine.cancel();
      return;
    }
    if (editor.text.isNotEmpty) {
      editor.clear();
      return;
    }
    final now = DateTime.now();
    if (now.difference(_lastCtrlC) < const Duration(milliseconds: 1500)) {
      _quit();
    } else {
      _lastCtrlC = now;
      _ctrlCHint = true;
    }
  }

  void _handlePermissionKey(KeyEvent k) {
    final m = _permModal!;
    bool? allow;
    var always = false;
    switch (k.type) {
      case KeyType.left:
      case KeyType.up:
        m.selected = (m.selected - 1 + 3) % 3;
        return;
      case KeyType.right:
      case KeyType.down:
      case KeyType.tab:
        m.selected = (m.selected + 1) % 3;
        return;
      case KeyType.char:
        final digit = int.tryParse(k.text);
        if (digit != null && digit >= 1 && digit <= 3) {
          m.selected = digit - 1;
          allow = m.selected == 2 ? false : true;
          always = m.selected == 1;
          break;
        }
        final c = k.text.toLowerCase();
        if (c == 'y') {
          allow = true;
        } else if (c == 'a') {
          allow = true;
          always = true;
        } else if (c == 'n' || c == 'q') {
          allow = false;
        } else {
          return;
        }
      case KeyType.enter:
        if (m.selected == 0) {
          allow = true;
        } else if (m.selected == 1) {
          allow = true;
          always = true;
        } else {
          allow = false;
        }
      case KeyType.escape:
        allow = false;
      default:
        return;
    }
    final id = m.ask.id;
    _permModal = null;
    engine.answerPermission(allow, always: always, id: id);
    _advancePermModal();
    _dirty = true;
  }

  void _handleAskKey(KeyEvent k) {
    final m = _askModal!;
    switch (k.type) {
      case KeyType.up:
      case KeyType.left:
        m.selected = (m.selected - 1 + m.options.length) % m.options.length;
      case KeyType.down:
      case KeyType.right:
      case KeyType.tab:
        m.selected = (m.selected + 1) % m.options.length;
      case KeyType.enter:
        m.respond(m.options[m.selected]);
      case KeyType.escape:
        m.respond(null);
      case KeyType.char:
        final n = int.tryParse(k.text);
        if (n != null && n >= 1 && n <= m.options.length) {
          m.respond(m.options[n - 1]);
        }
      default:
        break;
    }
  }

  /// 启动后后台检查更新：发现新版本弹窗提示（取消 / 更新），失败静默忽略。
  Future<void> _checkForUpdate() async {
    if (_updateChecked) return;
    _updateChecked = true;
    final env = Platform.environment;
    if (env['ONE_T_NO_UPDATE_CHECK'] == '1') return;
    if (bundle.settings.provider == 'mock') return;
    final configured = bundle.settings.updateUrl?.trim();
    final envUrl = env['ONE_T_UPDATE_URL']?.trim();
    final url = (configured != null && configured.isNotEmpty)
        ? configured
        : ((envUrl != null && envUrl.isNotEmpty) ? envUrl : defaultUpdateManifestUrl);
    try {
      final info = await checkForUpdate(currentVersion: appVersion, manifestUrl: url);
      if (info == null || _finished.isCompleted) return;
      _updatePrompt = _UpdatePrompt(info);
      _dirty = true;
    } on Object {
      // 离线或网络失败：不打扰用户
    }
  }

  void _handleUpdatePromptKey(KeyEvent k) {
    final p = _updatePrompt;
    if (p == null) return;
    switch (k.type) {
      case KeyType.left:
      case KeyType.up:
      case KeyType.right:
      case KeyType.down:
      case KeyType.tab:
        p.selected = 1 - p.selected;
      case KeyType.enter:
        _updatePrompt = null;
        if (p.selected == 1) {
          unawaited(_startUpdate(p.info));
        }
        _dirty = true;
      case KeyType.escape:
        _updatePrompt = null;
        _dirty = true;
      case KeyType.char:
        final c = k.text.toLowerCase();
        if (c == 'y') {
          _updatePrompt = null;
          unawaited(_startUpdate(p.info));
          _dirty = true;
        } else if (c == 'n' || c == 'q') {
          _updatePrompt = null;
          _dirty = true;
        }
      default:
        break;
    }
  }

  Future<void> _startUpdate(UpdateInfo info) async {
    final progress = _UpdateProgress(info.version);
    _updateProgress = progress;
    _dirty = true;
    try {
      final file = await downloadVerifiedUpdate(
        info,
        onProgress: (received, total) {
          progress.received = received;
          progress.total = total;
          _dirty = true;
        },
      );
      progress.installing = true;
      _dirty = true;
      await launchDownloadedUpdate(
        downloadedExe: file.path,
        currentExe: Platform.resolvedExecutable,
        oldPid: pid,
        originalArgs: ['--cwd', engine.state.cwd, '--resume', engine.state.sessionId],
      );
      _updateProgress = null;
      _dirty = true;
      _quit();
    } on Object catch (e) {
      progress.error = asHarnessError(e).userMessage();
      _dirty = true;
    }
  }

  /// 信息类命令结果统一用可滚动弹窗展示，不写入对话流。
  void _showInfo(String title, String text) {
    _infoModal = InfoModalState(title, text.split('\n'));
    _dirty = true;
  }

  void _handleInfoModalKey(KeyEvent k) {
    final m = _infoModal;
    if (m == null) return;
    final page = max(1, terminal.rows - 6);
    switch (k.type) {
      case KeyType.up:
      case KeyType.wheelUp:
        m.scroll = max(0, m.scroll - 1);
      case KeyType.down:
      case KeyType.wheelDown:
        m.scroll += 1;
      case KeyType.pageUp:
        m.scroll = max(0, m.scroll - page);
      case KeyType.pageDown:
        m.scroll += page;
      case KeyType.home:
        m.scroll = 0;
      case KeyType.end:
        m.scroll = 100000;
      case KeyType.escape:
      case KeyType.enter:
        _infoModal = null;
      case KeyType.char:
        if (k.text.toLowerCase() == 'q') _infoModal = null;
      default:
        break;
    }
    _dirty = true;
  }

  void _cycleMode() {
    if (_orchActive) {
      unawaited(_leaveOrchestratorToMode(PermissionMode.defaultMode));
      return;
    }
    if (_mode == PermissionMode.bypassPermissions) {
      unawaited(_handleOrchestrator('on'));
      return;
    }
    _applyMode(_mode.next);
  }

  String _modeDesc(PermissionMode m) => tr('mode.${m.label}.desc');
  String get _orchDesc => tr('mode.orchestrator.desc');

  String _orchestratorChip() {
    const label = ' orchestrator ';
    final c = theme.hunk;
    return theme.color ? '\x1b[48;5;${c}m\x1b[30m$label\x1b[0m' : '[$label]';
  }

  /// 思考强度覆盖组件：左右/上下、滚轮与数字键都通过磁吸挡位切换；Enter 确认，Esc 取消。
  void _handleThinkingKey(KeyEvent k) {
    final o = _thinkingOverlay;
    if (o == null) return;
    switch (k.type) {
      case KeyType.left:
      case KeyType.up:
      case KeyType.wheelUp:
        o.moveBy(-1);
      case KeyType.right:
      case KeyType.down:
      case KeyType.wheelDown:
        o.moveBy(1);
      case KeyType.home:
        o.snapTo(0);
      case KeyType.end:
        o.snapTo((ThinkingLevel.values.length - 1).toDouble());
      case KeyType.enter:
        final level = o.level;
        _thinkingOverlay = null;
        unawaited(engine.setThinkingLevel(level));
        _showToast(tr('thinking.toast', vars: {
          'name': tr('thinking.level.${level.label}'),
          'label': level.label,
        }));
      case KeyType.escape:
        _thinkingOverlay = null;
      case KeyType.char:
        final digit = int.tryParse(k.text);
        if (digit != null && digit >= 1 && digit <= ThinkingLevel.values.length) {
          o.snapTo((digit - 1).toDouble());
        } else if (k.text.toLowerCase() == 'q') {
          _thinkingOverlay = null;
        }
      default:
        break;
    }
    _dirty = true;
  }

  /// 状态栏短暂提示（约 4 秒），不写入对话流。
  void _showToast(String text) {
    _toastText = text;
    _modeToastUntil = DateTime.now().add(const Duration(seconds: 4));
    _dirty = true;
  }

  void _applyMode(PermissionMode next) {
    if (_orchActive) {
      unawaited(_leaveOrchestratorToMode(next));
      return;
    }
    _mode = next;
    unawaited(engine.setMode(next));
    _showToast(tr('status.modeSwitched', vars: {'name': _mode.displayName}));
  }

  Future<void> _leaveOrchestratorToMode(PermissionMode next) async {
    await _stopOrchestrator();
    _mode = next;
    await engine.setMode(next);
    _showToast(tr('status.modeSwitched', vars: {'name': next.displayName}));
    _dirty = true;
  }

  /// 根据当前输入计算 / 命令或 @ 文件补全候选。
  void _updateSuggestions() {
    if (_thinkingOverlay != null) {
      _suggestions = const [];
      _suggestionIndex = 0;
      return;
    }
    final text = editor.text;
    final atEnd = editor.cursor == text.length;
    if (atEnd && text.startsWith('/') && !text.contains(RegExp(r'\s'))) {
      final entries = <({String label, String insert, String description})>[];
      for (final e in builtinCommands.entries) {
        if (e.key.startsWith(text)) entries.add((label: e.key, insert: '${e.key} ', description: e.value));
      }
      for (final name in bundle.commands.commandNames) {
        final key = '/$name';
        if (key.startsWith(text)) entries.add((label: key, insert: '$key ', description: '自定义命令'));
      }
      for (final s in _skillCommands.values) {
        final key = '/${s.name}';
        if (key.startsWith(text)) {
          entries.add((label: key, insert: '$key ', description: s.description.isEmpty ? 'skill 命令' : 'skill · ${s.description}'));
        }
      }
      entries.sort((a, b) => a.label.compareTo(b.label));
      _suggestions = entries.take(8).toList();
      if (_suggestionIndex >= _suggestions.length) _suggestionIndex = 0;
      return;
    }
    if (atEnd && text.isNotEmpty) {
      final m = RegExp(r'(?:^|\s)@([^\s@]*)$').firstMatch(text);
      if (m != null) {
        final prefix = m.group(1)!.replaceAll('\\', '/').toLowerCase();
        final matches = <({String label, String insert, String description})>[];
        try {
          for (final e in Directory(engine.state.cwd).listSync()) {
            final name = e.uri.pathSegments.where((s) => s.isNotEmpty).last;
            if (name.startsWith('.') && !prefix.startsWith('.')) continue;
            if (name.toLowerCase().startsWith(prefix)) {
              final isDir = e is Directory;
              final label = '@$name${isDir ? '/' : ''}';
              final tokenStart = text[m.start] == '@' ? m.start : m.start + 1;
              matches.add((label: label, insert: '${text.substring(0, tokenStart)}$label', description: isDir ? '目录' : '文件'));
            }
          }
        } on FileSystemException {
          // 目录不可读：无候选
        }
        matches.sort((a, b) => a.label.compareTo(b.label));
        _suggestions = matches.take(8).toList();
        if (_suggestionIndex >= _suggestions.length) _suggestionIndex = 0;
        return;
      }
    }
    _suggestions = const [];
    _suggestionIndex = 0;
  }

  void _acceptSuggestion() {
    if (_suggestions.isEmpty) return;
    final suggestion = _suggestions[_suggestionIndex.clamp(0, _suggestions.length - 1)];
    editor.setText(suggestion.insert);
    _suggestions = const [];
    _suggestionIndex = 0;
    _dirty = true;
  }

  void _submit() {
    final text = editor.text.trim();
    if (text.isEmpty) return;
    editor.commitHistory();
    editor.clear();
    _suggestions = const [];
    _suggestionIndex = 0;
    _scroll = 0;
    if (text.startsWith('/')) {
      final space = text.indexOf(' ');
      final cmd = space < 0 ? text : text.substring(0, space);
      final args = space < 0 ? '' : text.substring(space + 1).trim();
      if (builtinCommands.containsKey(cmd)) {
        _handleBuiltin(cmd, args);
        return;
      }
      final custom = bundle.commands.findCommand(cmd.substring(1));
      if (custom != null) {
        final expanded = custom.expand(args);
        if (expanded.trim().isNotEmpty) {
          editor.setText(expanded);
          _submit();
        }
        return;
      }
      // skill 命令：/xxx → 把 .agent/skills/xxx/SKILL.md 内容与用户消息一并发送给模型
      final skillCmd = _skillCommands[cmd.substring(1)];
      if (skillCmd != null) {
        final message = skillCmd.composeMessage(args);
        _bindOrchestratorWish(message);
        if (_orchActive && _orchestrator != null) {
          _submitOrchestrator(message, _orchestrator!);
        } else {
          unawaited(engine.submit(message).catchError((Object e) {
            transcript.addInfo('提交失败：$e', error: true);
            _dirty = true;
          }));
        }
        return;
      }
      transcript.addInfo('未知命令 $cmd，输入 /help 查看可用命令', error: true);
      return;
    }
    _bindOrchestratorWish(text);
    final images = List<ImageAttachment>.of(_pendingImages);
    _pendingImages.clear();
    if (images.isNotEmpty) _renderImages.addAll(images);
    if (_orchActive && _orchestrator != null) {
      _submitOrchestrator(text, _orchestrator!, images: images);
    } else {
      unawaited(engine.submit(text, images: images).catchError((Object e) {
        transcript.addInfo('提交失败：$e', error: true);
        _dirty = true;
      }));
    }
  }

  void _handleBuiltin(String cmd, String args) {
    switch (cmd) {
      case '/help':
        final custom = bundle.commands.commandNames.map((c) => '/$c${tr('help.custom')}').toList();
        final skillLines = _skillCommands.values
            .map((s) => '/${s.name}${s.description.isEmpty ? '' : ' — ${s.description}'}${tr('help.skill')}')
            .toList();
        _showInfo(tr('cmd.help'), [
          tr('help.commands'),
          for (final e in builtinCommands.entries) '  ${e.key.padRight(12)} ${e.value}',
          if (custom.isNotEmpty) ...custom.map((c) => '  $c'),
          if (skillLines.isNotEmpty) ...skillLines.map((c) => '  $c'),
          '',
          tr('help.modes'),
          for (final m in PermissionMode.values) '  ${m.label.padRight(18)} ${_modeDesc(m)}',
          '  ${'orchestrator'.padRight(18)} $_orchDesc',
          '',
          tr('help.shortcuts'),
        ].join('\n'));
      case '/model':
        if (args.isEmpty) {
          unawaited(_openModelPicker());
        } else {
          _model = args;
          unawaited(engine.setModel(args));
          _showToast(tr('modelPicker.switched', vars: {'model': args}));
        }
      case '/thinking':
        final a = args.trim();
        if (a.isEmpty) {
          // 覆盖输入栏的思考强度组件（磁吸挡位），Enter 确认生效
          _thinkingOverlay = ThinkingOverlay(engine.thinkingLevel);
          _suggestions = const [];
          _suggestionIndex = 0;
          _dirty = true;
        } else {
          final l = ThinkingLevel.tryParse(a);
          if (l == null) {
            final options = ThinkingLevel.values.map((v) => '${v.label}/${v.displayName}').join(' / ');
            transcript.addInfo(tr('thinking.unknown', vars: {'arg': a, 'options': options}), error: true);
          } else {
            unawaited(engine.setThinkingLevel(l));
            _showToast(tr('thinking.toast', vars: {
              'name': tr('thinking.level.${l.label}'),
              'label': l.label,
            }));
          }
        }
      case '/mode':
        if (args.isEmpty) {
          _showInfo(tr('cmd.mode'), [
            '${I18n.isChinese ? '当前模式' : 'Current mode'}: ${_orchActive ? 'orchestrator' : _mode.label}'
                '${_orchActive ? '（权限 ${_mode.label}）' : ' (${_modeDesc(_mode)})'}',
            I18n.isChinese ? '可用模式（Shift+Tab 或 Ctrl+T 循环切换）：' : 'Available modes (Shift+Tab or Ctrl+T cycles):',
            for (final m in PermissionMode.values)
              if (!_orchActive || m == _mode) '  ${!_orchActive && m == _mode ? '▸' : ' '} ${m.label.padRight(18)} ${_modeDesc(m)}',
            if (_orchActive) '  ▸ ${'orchestrator'.padRight(18)} $_orchDesc\n    ${' '.padRight(18)} 权限仍为 ${_mode.label}（/mode <权限模式> 会退出 Orchestrator）',
            '',
            I18n.isChinese
                ? '用法：/mode <名称>，例如 /mode auto 让非高危操作自动通过；/mode orchestrator 进入多 agent 许愿式编程模式'
                : 'Usage: /mode <name>, e.g. /mode auto auto-approves low-risk actions; /mode orchestrator enters multi-agent wish mode',
          ].join('\n'));
        } else {
          if (args.trim().toLowerCase() == 'orchestrator') {
            unawaited(_handleOrchestrator('on'));
            return;
          }
          PermissionMode? target;
          for (final m in PermissionMode.values) {
            if (m.label.toLowerCase() == args.toLowerCase()) target = m;
          }
          if (target == null) {
            transcript.addInfo(
                '未知模式：$args（可选：${PermissionMode.values.map((m) => m.label).join(' / ')} / orchestrator）', error: true);
          } else {
            _applyMode(target);
          }
        }
      case '/compact':
        unawaited(engine.compact().then((_) {
          _showToast('✓ 压缩完成');
        }).catchError((Object e) {
          transcript.addInfo('压缩失败：${asHarnessError(e).userMessage()}', error: true);
          _dirty = true;
        }));
      case '/context':
        _showContext();
      case '/stats':
        _showStats();
      case '/cost':
        final s = engine.state;
        _showInfo('用量',
            '输入 ${s.usage.inputTokens}（缓存读 ${s.usage.cacheReadTokens} / 写 ${s.usage.cacheWriteTokens}）\n输出 ${s.usage.outputTokens}\n合计 ${s.usage.total} tokens\n估算费用 \$${s.cost.toStringAsFixed(4)}');
      case '/clear':
        transcript.clear();
        _scroll = 0;
      case '/resume':
        unawaited(_openSessionPicker(args.trim().isEmpty ? null : args.trim()));
      case '/orchestrator':
        unawaited(_handleOrchestrator(args));
      case '/skills':
        if (bundle.skills.all.isEmpty) {
          _showInfo('Skills', '未发现 skills（可放在 ~/.1t-code/skills、.1t-code/skills、.agent/skills、.claude/skills）');
        } else {
          _showInfo('Skills',
              'Skills（${bundle.skills.all.length}）：\n${bundle.skills.all.map((s) => '  ${s.name} [${s.source}] ${s.description}').join('\n')}');
        }
      case '/agents':
        final names = bundle.commands.agentNames;
        _showInfo(
            '子代理',
            names.isEmpty
                ? '未发现子代理定义（.1t-code/agents/*.md）'
                : '子代理：\n${names.map((n) => '  $n — ${bundle.commands.findAgent(n)?.description ?? ''}').join('\n')}');
      case '/mcp':
        _showMcp();
      case '/permissions':
        final rules = engine.options.permissions.rules;
        _showInfo(
            '权限规则',
            '权限模式：${_mode.label}\n规则（${rules.length}）：\n${rules.isEmpty ? '  （无）' : rules.map((r) => '  ${r.action.name} ${r.tool}${r.targetPattern == null ? '' : '(${r.targetPattern})'} [${r.source}]').join('\n')}');
      case '/doctor':
        _doctor();
      case '/init':
        _initProject();
      case '/image':
        _attachImage(args);
      case '/theme':
        _switchTheme(args);
      case '/style':
        _outputStyle(args);
      case '/plugin':
        _plugins(args);
      case '/review':
        _review(args);
      case '/quit':
      case '/exit':
        _quit();
      default:
        transcript.addInfo('未实现的命令：$cmd', error: true);
    }
  }

  void _attachImage(String path) {
    if (path.isEmpty) {
      transcript.addInfo('用法：/image <图片路径>（png / jpg / gif / webp，≤3MB）', error: true);
      return;
    }
    try {
      // 同步读取，避免在渲染路径做 I/O；限制 3MB
      final abs = path.startsWith('/') || RegExp(r'^[A-Za-z]:[\\/]').hasMatch(path)
          ? path
          : '${engine.state.cwd}${Platform.pathSeparator}$path';
      final mime = mediaTypeForPath(abs);
      if (mime.isEmpty) {
        transcript.addInfo('不支持的图片格式（支持 png / jpg / gif / webp）：$path', error: true);
        return;
      }
      final f = File(abs);
      if (!f.existsSync()) {
        transcript.addInfo('图片不存在：$abs', error: true);
        return;
      }
      final len = f.lengthSync();
      if (len > maxImageBytes) {
        transcript.addInfo('图片过大（${(len / 1024 / 1024).toStringAsFixed(1)}MB，上限 3MB）', error: true);
        return;
      }
      final b64 = base64Encode(f.readAsBytesSync());
      _pendingImages.add(ImageAttachment(mediaType: mime, base64: b64));
      _showToast('✓ 已附加图片 $path（待发送 ${_pendingImages.length} 张）');
    } on FileSystemException catch (e) {
      transcript.addInfo('读取图片失败：${e.message}', error: true);
    }
  }

  void _switchTheme(String args) {
    final a = args.trim().toLowerCase();
    if (a.isEmpty) {
      _showInfo('主题', '当前主题：${theme.color ? 'dark' : 'noColor'}\n用法：/theme dark | noColor');
    } else if (a == 'dark' || a == 'default') {
      theme = Theme.dark;
      _renderer.invalidate();
      _showToast('✓ 主题：dark');
    } else if (a == 'nocolor' || a == 'none' || a == 'plain') {
      theme = Theme.noColor;
      _renderer.invalidate();
      _showToast('✓ 主题：noColor');
    } else {
      transcript.addInfo('未知主题：$a（支持 dark | noColor）', error: true);
    }
  }

  void _outputStyle(String args) {
    final names = bundle.outputStyles.names;
    if (args.isEmpty) {
      final cur = bundle.settings.outputStyle;
      _showInfo('输出风格',
          '输出风格：${cur ?? '（未设置）'}\n可用风格：${names.isEmpty ? '（无，可在 ~/.1t-code/output-styles/*.md 或 .1t-code/output-styles/*.md 添加）' : names.join(', ')}\n用法：/style <name> 或 /style off');
    } else if (args.trim() == 'off' || args.trim() == 'none') {
      unawaited(engine.setOutputStyle(null));
      _showToast('✓ 已清除输出风格');
    } else {
      if (names.isEmpty && !args.contains(' ')) {
        transcript.addInfo('未找到输出风格：${args.trim()}', error: true);
        return;
      }
      unawaited(engine.setOutputStyle(args.trim()));
      _showToast('✓ 输出风格：${args.trim()}');
    }
  }

  void _plugins(String args) {
    final parts = args.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final sub = parts.isEmpty ? 'list' : parts.first;
    if (sub == 'list') {
      unawaited(listPlugins().then((list) {
        if (list.isEmpty) {
          _showInfo('插件', '未安装插件（放在 ~/.1t-code/plugins/<name>/，含 skills/ commands/ agents/）');
        } else {
          _showInfo('插件',
              '已安装插件：\n${list.map((p) => '  ${p.name} ${p.version} — ${p.description}\n    skills: ${p.skills.join(', ')}; commands: ${p.commands.join(', ')}; agents: ${p.agents.join(', ')}').join('\n')}');
        }
        _dirty = true;
      }));
    } else if (sub == 'install' && parts.length > 1) {
      final force = parts.contains('--force');
      final src = parts[1] == '--force' && parts.length > 2 ? parts[2] : parts[1];
      unawaited(installPlugin(src, force: force).then((name) {
        transcript.addInfo('已安装插件 $name（重启 1t 后生效）');
        _dirty = true;
      }).catchError((Object e) {
        transcript.addInfo('安装失败：${asHarnessError(e).userMessage()}', error: true);
        _dirty = true;
      }));
    } else if (sub == 'remove' && parts.length > 1) {
      unawaited(removePlugin(parts[1]).then((ok) {
        transcript.addInfo(ok ? '已移除插件 ${parts[1]}（重启 1t 后生效）' : '未找到插件 ${parts[1]}', error: !ok);
        _dirty = true;
      }));
    } else {
      transcript.addInfo('用法：/plugin list | install <目录> [--force] | remove <名称>', error: true);
    }
  }

  void _review(String focus) {
    unawaited(buildReviewPrompt(engine.state.cwd, focus: focus).then((prompt) {
      editor.setText(prompt);
      _submit();
    }).catchError((Object e) {
      transcript.addInfo('生成评审请求失败：$e', error: true);
      _dirty = true;
    }));
  }

  void _showStats() {
    final s = engine.state;
    final caps = engine.options.provider.capabilities(_model);
    final ctxTokens = estimateContextTokens(
        system: '', messages: s.messages, tools: engine.options.tools.specs());
    _showInfo(
        '会话统计',
        formatSessionStats(
          state: s,
          caps: caps,
          contextTokens: ctxTokens,
          provider: bundle.settings.provider,
          createdAt: bundle.store.meta.createdAt,
          toolCalls: transcript.items.whereType<ToolItem>().where((t) => t.status != 'running').length,
        ));
  }

  void _showContext() {
    final s = engine.state;
    final caps = engine.options.provider.capabilities(s.model);
    final tokens = estimateContextTokens(
      system: '',
      messages: s.messages,
      tools: engine.options.tools.specs(),
    );
    final pct = (tokens * 100 / caps.contextWindow).toStringAsFixed(1);
    _showInfo('上下文',
        '约 $tokens / ${caps.contextWindow} tokens（$pct%）\n消息 ${s.messages.length} 条\n已压缩 ${s.compactionCount} 次\n压缩阈值 ${(bundle.settings.compactThreshold * 100).toStringAsFixed(0)}%');
  }

  void _showMcp() {
    final mcp = bundle.mcp;
    if (mcp == null) {
      _showInfo('MCP', '未配置 MCP 服务器（在项目 .1t-code/mcp.json 的 mcpServers 中配置，或 settings.json 的 mcpServers 中添加）');
      return;
    }
    final clients = mcp.clients;
    final mcpTools = engine.options.tools.names().where((n) => n.startsWith('mcp__')).toList();
    final sb = StringBuffer('MCP 服务器（${clients.length} 个已连接，工具 ${mcpTools.length} 个）：\n');
    for (final c in clients) {
      sb.writeln('  ● ${c.serverName}  ${c.protocolVersion}  ${c.isRunning ? '运行中' : '已停止'}');
    }
    for (final e in mcp.errors) {
      sb.writeln('  ✗ $e');
    }
    if (mcpTools.isNotEmpty) sb.write(mcpTools.join('\n'));
    _showInfo('MCP', sb.toString().trimRight());
  }

  void _doctor() {
    final s = bundle.settings;
    final sb = StringBuffer();
    sb.writeln('  provider：${s.provider}（${s.providerConfig.type}）  model：$_model');
    sb.writeln('  sandbox：${bundle.sandbox?.summary ?? '已禁用'}');
    sb.writeln('  terminal：${terminal.cols}x${terminal.rows}  tty=${terminal.isTty}  platform=${Platform.operatingSystem}');
    sb.writeln('  配置文件：${s.loadedFrom.isEmpty ? '（无）' : s.loadedFrom.join(', ')}');
    sb.writeln('  数据目录：$dataHome');
    sb.writeln('  skills：${bundle.skills.all.length} 个；自定义命令：${bundle.commands.commandNames.length} 个；子代理：${bundle.commands.agentNames.length} 个');
    sb.writeln('  MCP：${bundle.mcp?.clients.length ?? 0} 个服务器已连接');
    sb.writeln('  会话存储：${bundle.store.eventsPath}');
    _showInfo('环境自检', sb.toString().trimRight());
  }

  void _initProject() {
    final cwd = engine.state.cwd;
    final file = File('$cwd${Platform.pathSeparator}AGENTS.md');
    if (file.existsSync()) {
      transcript.addInfo('AGENTS.md 已存在：${file.path}（未覆盖）');
      return;
    }
    final entries = <String>[];
    try {
      for (final e in Directory(cwd).listSync()) {
        final name = e.uri.pathSegments.where((s) => s.isNotEmpty).last;
        if (name == '.git' || name == '.1t-code') continue;
        entries.add(e is Directory ? '$name/' : name);
      }
    } on FileSystemException {
      // 忽略
    }
    entries.sort();
    final content = '''
# 项目说明（由 /init 生成，请补充）

## 目录结构
${entries.take(30).map((e) => '- $e').join('\n')}

## 构建与测试
- 待补充

## 代码约定
- 待补充
''';
    try {
      file.writeAsStringSync(content);
      transcript.addInfo('已生成 ${file.path}，请补充构建、测试与代码约定');
    } on FileSystemException catch (e) {
      transcript.addInfo('写入失败：${e.message}', error: true);
    }
  }

  void _tickFrame() {
    _tick++;
    if (_running) _dirty = true; // spinner 动画
    final toast = _modeToastUntil;
    if (toast != null) {
      if (DateTime.now().isBefore(toast)) {
        _dirty = true;
      } else {
        _modeToastUntil = null;
        _dirty = true;
      }
    }
    if (_dirty) _renderNow();
  }

  String _modeChip(PermissionMode m) {
    final c = switch (m) {
      PermissionMode.defaultMode => theme.accent,
      PermissionMode.acceptEdits => theme.success,
      PermissionMode.auto => theme.hunk,
      PermissionMode.plan => theme.warning,
      PermissionMode.bypassPermissions => theme.danger,
    };
    final label = ' ${m.label} ';
    return theme.color ? '\x1b[48;5;${c}m\x1b[30m$label\x1b[0m' : '[$label]';
  }

  void _renderNow({bool full = false}) {
    _dirty = false;
    final cols = max(20, terminal.cols);
    final rows = max(6, terminal.rows);
    final screen = Screen(cols: cols, rows: rows);

    final inputWidth = max(10, cols - 4);
    final cursorPos = editor.cursorPosition(inputWidth);
    final allInputLines = editor.renderLines(inputWidth);
    const maxInputVisible = 5;
    var winStart = 0;
    if (cursorPos.row >= maxInputVisible) winStart = cursorPos.row - maxInputVisible + 1;
    final visibleInput = allInputLines.sublist(
        winStart.clamp(0, allInputLines.length - 1),
        min(allInputLines.length, winStart + maxInputVisible));
    final popupVisible = _suggestions.isNotEmpty &&
        _permModal == null &&
        _askModal == null &&
        _thinkingOverlay == null &&
        _infoModal == null &&
        _updatePrompt == null &&
        _updateProgress == null;
    final popupRows = popupVisible ? min(_suggestions.length, 6) : 0;
    final inputBoxHeight = 3 + visibleInput.length; // 分隔线 + 输入行 + 底部分隔线 + 提示行
    final statusRow = rows - 1;
    final inputTopRow = statusRow - inputBoxHeight;
    final popupTop = inputTopRow - popupRows;
    final orchActive = _orchActive && _orchestrator != null;
    final orchPanelW = orchActive ? orchestratorSidebarWidth(cols) : 0;
    final sidebarW = orchPanelW > 0 ? orchPanelW : todoSidebarWidth(cols, _todos.length);
    final bodyCols = cols - sidebarW;
    final viewingAgent =
        orchActive && _viewAgentId != null ? _orchestrator!.agentById(_viewAgentId!) : null;
    final viewingKey = viewingAgent != null ? 'agent:${viewingAgent.id}' : 'main';

    final chip = orchActive ? _orchestratorChip() : _modeChip(_mode);
    final chipW = displayWidth(chip);
    final titleBudget = max(10, cols - chipW - 4);
    final where = viewingAgent != null
        ? '子代理 ${viewingAgent.name}（${viewingAgent.role}）'
        : _shorten(engine.state.cwd, max(10, titleBudget - 26));
    final titleText = padToWidth(' 1t-code  ·  $where  ·  $_model', titleBudget, ellipsis: '…');
    final headerUsed = displayWidth(titleText) + 1 + chipW;
    final headerFill = max(0, cols - headerUsed);
    screen.put(0, 0,
        '${theme.bgc(theme.surface, theme.bold(titleText))} $chip${theme.bgc(theme.surface, ' ' * headerFill)}');

    if (_picker != null) {
      _drawPicker(screen, cols, rows);
      final frame = _renderer.render(screen, forceFull: full);
      stdout.write('$frame${Ansi.cursorHide}');
      return;
    }
    if (_modelPicker != null) {
      _drawModelPicker(screen, cols, rows);
      final frame = _renderer.render(screen, forceFull: full);
      stdout.write('$frame${Ansi.cursorHide}');
      return;
    }
    if (orchActive) {
      if (orchPanelW > 0) {
        _agentTabHits.clear();
      } else {
        _drawAgentTabs(screen, cols);
      }
    } else {
      _agentTabHits.clear();
      _agentCardHits.clear();
    }

    // 状态栏（最后一行，只保留运行状态与模式；统计信息用 /stats 查看）
    final spinnerFrames = ['⠋', '⠙', '⠹', '⠸', '⠼', '⠴', '⠦', '⠧', '⠇', '⠏'];
    final spinner = _running ? spinnerFrames[_tick % spinnerFrames.length] : '○';
    final orchHint = viewingAgent != null
        ? '  子代理 ${viewingAgent.name} · ${viewingAgent.statusLabel} · Esc 返回主会话 · 点击右侧卡片切换'
        : (orchActive
            ? (_orchestrator!.agents.isEmpty && _orchestrator!.wish.trim().isEmpty
                ? '  Orchestrator 模式已开启（权限 ${_mode.label}）· 输入愿望开始 · 右侧显示子代理进展 · Shift+Tab 退出'
                : '  Orchestrator · 权限 ${_mode.label} · ${_orchestrator!.agents.length} 个子代理 · 点击右侧卡片查看 · Ctrl+G 切换')
            : '');
    final extras =
        '$orchHint${_scroll > 0 ? '  ${tr('status.scrolledUp', vars: {'n': '$_scroll'})}' : ''}${_ctrlCHint ? '  ${tr('status.ctrlCHint')}' : ''}${_mcpStatus != null ? '  $_mcpStatus' : ''}';
    final statusRendered = StringBuffer(' ');
    statusRendered.write(_running
        ? theme.primary('$spinner ${tr('status.running')}')
        : theme.subtle('○ ${tr('status.ready')}'));
    statusRendered.write(theme.subtle(extras));
    final toast = _modeToastUntil;
    if (toast != null && DateTime.now().isBefore(toast)) {
      statusRendered.write('  ${theme.primary(theme.bold(_toastText))}');
    }
    screen.put(statusRow, 0, padToWidth(truncateToWidth(statusRendered.toString(), cols, ellipsis: ''), cols, ellipsis: ''));

    if (popupVisible) {
      final total = _suggestions.length;
      final startIdx = total <= 6 ? 0 : max(0, min(_suggestionIndex - 2, total - 6));
      for (var i = 0; i < popupRows && startIdx + i < total; i++) {
        final idx = startIdx + i;
        final item = _suggestions[idx];
        final selected = idx == _suggestionIndex;
        final marker = selected ? theme.primary('▸') : ' ';
        final label = selected ? theme.primary(theme.bold(item.label.padRight(14))) : theme.bold(item.label.padRight(14));
        final desc = theme.subtle(item.description);
        screen.put(popupTop + i, 0, truncateToWidth(' $marker $label $desc', bodyCols, preserveAnsi: true));
      }
    }

    final overlay = _thinkingOverlay;
    if (overlay != null) {
      // /thinking 组件完全覆盖输入栏（含上下分隔线与提示行）
      drawThinkingOverlay(
        screen,
        top: inputTopRow,
        height: inputBoxHeight,
        cols: cols,
        overlay: overlay,
        theme: theme,
      );
    } else {
      screen.put(inputTopRow, 0, theme.fg(theme.border, '─' * cols));
      final bottomLineRow = inputTopRow + 1 + visibleInput.length;
      if (viewingAgent != null) {
        for (var i = 0; i < visibleInput.length; i++) {
          screen.clearRow(inputTopRow + 1 + i);
        }
        screen.put(inputTopRow + 1, 0,
            '${theme.primary(theme.bold('❯'))} ${theme.subtle('正在查看子代理 ${viewingAgent.name}（${viewingAgent.role}）· ${viewingAgent.statusLabel} · Esc 返回主会话')}');
        screen.put(bottomLineRow, 0, theme.fg(theme.border, '─' * cols));
        screen.put(bottomLineRow + 1, 0,
            theme.subtle(truncateToWidth(' 子代理会话只读查看中 · 点击右侧子代理卡片 / Ctrl+G 切换 · Esc 返回主会话', cols, preserveAnsi: false)));
      } else {
        final placeholder = allInputLines.length == 1 && allInputLines.first.isEmpty;
        for (var i = 0; i < visibleInput.length; i++) {
          final line = visibleInput[i];
          final row = inputTopRow + 1 + i;
          if (i == 0) {
            if (placeholder) {
              screen.put(row, 0, '${theme.primary(theme.bold('❯'))} ${theme.subtle(tr('input.placeholder'))}');
            } else {
              screen.put(row, 0, '${theme.primary(theme.bold('❯'))} $line');
            }
          } else {
            screen.put(row, 0, '  $line');
          }
        }
        screen.put(bottomLineRow, 0, theme.fg(theme.border, '─' * cols));
        final imgNote =
            _pendingImages.isEmpty ? '' : tr('input.imagesPending', vars: {'n': '${_pendingImages.length}'});
        screen.put(bottomLineRow + 1, 0,
            theme.subtle(truncateToWidth('${tr('input.hint')}$imgNote', cols, preserveAnsi: false)));
      }
    }

    final areaTop = (orchActive && orchPanelW == 0) ? 2 : 1;
    final areaEnd = popupVisible ? popupTop : inputTopRow;
    final areaHeight = areaEnd - areaTop;
    if (areaHeight > 0) {
      final width = max(10, bodyCols - 2);
      TranscriptModel activeTranscript = transcript;
      if (viewingAgent != null) {
        _syncAgentTranscript(viewingAgent.id);
        activeTranscript = _agentTranscripts[viewingAgent.id] ?? TranscriptModel();
      }
      final activeRunning = activeTranscript.running ||
          (viewingAgent != null && viewingAgent.status == OrchestratorAgentStatus.running);
      List<String> lines;
      if (viewingAgent != null && activeTranscript.items.isEmpty) {
        lines = [theme.subtle(' 子代理 ${viewingAgent.name} 尚未产生输出…')];
      } else if (activeTranscript.items.isEmpty) {
        lines = _welcomeLines(width);
      } else if (activeRunning) {
        // 运行中内容持续变化：逐帧渲染（含思考动画与流式写入行）
        lines = activeTranscript.renderLines(width, theme, expandTools: _expandTools, frame: _tick).map((l) => ' $l').toList();
      } else {
        // 空闲时按「宽度/主题/展开/内容版本」缓存渲染结果，滚轮滚动零重排、每帧即时响应
        final key = '$viewingKey|$width|${theme.color}|${theme.accent}|$_expandTools|${activeTranscript.revision}';
        if (_transcriptCacheKey != key) {
          _transcriptCacheKey = key;
          _transcriptCacheLines =
              activeTranscript.renderLines(width, theme, expandTools: _expandTools).map((l) => ' $l').toList();
        }
        lines = _transcriptCacheLines;
      }
      final maxScroll = max(0, lines.length - areaHeight);
      _scroll = _scroll.clamp(0, maxScroll);
      final start = max(0, lines.length - areaHeight - _scroll);
      for (var i = 0; i < areaHeight && start + i < lines.length; i++) {
        screen.put(areaTop + i, 0, truncateToWidth(lines[start + i], bodyCols, preserveAnsi: true));
      }
    }

    _agentCardHits.clear();
    if (sidebarW > 0) {
      if (orchPanelW > 0 && _orchestrator != null) {
        final panel = buildOrchestratorPanel(
          agents: _orchestrator!.agents,
          wish: _orchestrator!.wish,
          viewingId: _viewAgentId,
          permissionLabel: _mode.label,
          width: sidebarW - 2,
          maxRows: areaHeight,
          theme: theme,
          tick: _tick,
        );
        for (final hit in panel.hits) {
          _agentCardHits.add((
            row: areaTop + hit.start,
            rowEnd: areaTop + hit.end,
            start: bodyCols,
            end: cols - 1,
            id: hit.id,
          ));
        }
        for (var i = 0; i < areaHeight; i++) {
          final row = areaTop + i;
          screen.put(row, bodyCols, theme.fg(theme.border, '│'));
          if (i < panel.lines.length) {
            screen.put(row, bodyCols + 2, truncateToWidth(panel.lines[i], sidebarW - 2, preserveAnsi: true));
          }
        }
      } else {
        final sidebarLines = buildTodoSidebarLines(
          todos: _todos,
          width: sidebarW - 2,
          maxRows: areaHeight,
          theme: theme,
        );
        for (var i = 0; i < areaHeight; i++) {
          final row = areaTop + i;
          screen.put(row, bodyCols, theme.fg(theme.border, '│'));
          if (i < sidebarLines.length) {
            screen.put(row, bodyCols + 2, truncateToWidth(sidebarLines[i], sidebarW - 2, preserveAnsi: true));
          }
        }
      }
    }

    var cursorVisible = _permModal == null &&
        _askModal == null &&
        overlay == null &&
        _infoModal == null &&
        _updatePrompt == null &&
        _updateProgress == null &&
        _viewAgentId == null;
    int? cursorRow;
    int? cursorCol;
    if (_updateProgress != null) {
      final p = _updateProgress!;
      drawUpdateProgressModal(
        screen,
        cols: cols,
        rows: rows,
        title: p.error != null ? '更新失败' : '正在更新到 v${p.version}',
        received: p.received,
        total: p.total,
        installing: p.installing,
        error: p.error,
        theme: theme,
      );
    } else if (_updatePrompt != null) {
      final p = _updatePrompt!;
      drawChoiceModal(
        screen,
        cols: cols,
        rows: rows,
        spec: ChoiceModalSpec(
          title: '发现新版本 v${p.info.version}',
          icon: '↑',
          accent: theme.accent,
          details: [
            ('当前版本', 'v$appVersion'),
            if (p.info.notes.trim().isNotEmpty) ('更新说明', p.info.notes.trim()),
          ],
          options: const ['取消', '更新'],
          selected: p.selected,
          help: '←/→ 或 y/n 选择 · Enter 确认 · Esc 取消',
        ),
        theme: theme,
      );
    } else if (_permModal != null) {
      _drawPermissionModal(screen, cols, rows);
    } else if (_askModal != null) {
      _drawAskModal(screen, cols, rows);
    } else if (_infoModal != null) {
      drawInfoModal(screen, cols: cols, rows: rows, modal: _infoModal!, theme: theme);
    } else if (overlay == null) {
      final inputRowInWindow = cursorPos.row - winStart;
      cursorRow = inputTopRow + 1 + inputRowInWindow;
      cursorCol = 2 + cursorPos.col;
    }

    final frame = _renderer.render(screen, forceFull: full);
    final sb = StringBuffer(frame);
    // 终端支持图片协议时，把新提交的图片内联输出（Kitty / iTerm2 / Sixel）
    if (_imageProtocol != ImageProtocol.none && _imageEmitCursor < _renderImages.length) {
      final colsForImg = min(40, max(10, cols - 4));
      for (; _imageEmitCursor < _renderImages.length; _imageEmitCursor++) {
        sb.write(encodeImageForTerminal(_imageProtocol, _renderImages[_imageEmitCursor].base64, columns: colsForImg));
      }
      sb.write('\r\n');
    }
    if (cursorVisible && terminal.isTty && cursorRow != null && cursorCol != null) {
      sb.write('\x1b[${cursorRow + 1};${min(cursorCol + 1, cols)}H${Ansi.cursorShow}');
    } else {
      sb.write(Ansi.cursorHide);
    }
    stdout.write(sb.toString());
  }

  List<String> _welcomeLines(int width) {
    final mode = _mode;
    final provider = bundle.settings.provider;
    final lines = <String>[
      '${theme.ok(theme.bold('●'))} ${theme.bold('1t-code')}  ${theme.subtle('v$appVersion · ${tr('welcome.subtitle')}')}',
      '',
      '  ${theme.subtle(tr('welcome.model'))} $_model ${theme.subtle('($provider)')}',
      '  ${theme.subtle(tr('welcome.cwd'))} ${engine.state.cwd}',
      '  ${theme.subtle(tr('welcome.mode'))} ${_orchActive ? '${_orchestratorChip()}  ${theme.subtle(_orchDesc)}' : '${_modeChip(mode)}  ${theme.subtle(_modeDesc(mode))}'}',
      '',
      '  ${theme.subtle(tr('welcome.inputHint'))}',
      '  ${theme.subtle(tr('welcome.modeHint'))}',
      '  ${theme.subtle(tr('welcome.orchestratorHint'))}',
    ];
    return lines.map((l) => truncateToWidth(l, width, preserveAnsi: true)).toList();
  }


  String _riskLabel(Risk r) => switch (r) {
        Risk.readOnly => '只读',
        Risk.write => '写入文件',
        Risk.exec => '执行命令',
        Risk.network => '网络访问',
        Risk.delegate => '委派子代理',
      };

  void _drawPermissionModal(Screen screen, int cols, int rows) {
    final m = _permModal!;
    final ask = m.ask;
    final dangerous = ask.reason.contains('危险命令');
    final note = ask.modelNote?.trim();
    final details = <(String, String)>[
      if (note != null && note.isNotEmpty) (tr('modal.permission.note'), note),
      (tr('modal.permission.tool'), '${ask.tool}（${_riskLabel(ask.risk)}）'),
      (tr('modal.permission.target'), ask.target.isEmpty ? tr('modal.permission.none') : ask.target),
    ];
    drawChoiceModal(
      screen,
      cols: cols,
      rows: rows,
      spec: ChoiceModalSpec(
        title: dangerous ? tr('modal.permission.dangerTitle') : tr('modal.permission.title'),
        icon: dangerous ? '!' : '?',
        accent: dangerous ? theme.danger : theme.warning,
        details: details,
        options: [
          tr('modal.permission.allowOnce'),
          tr('modal.permission.alwaysAllow'),
          tr('modal.permission.deny'),
        ],
        selected: m.selected,
        help: tr('modal.permission.help'),
      ),
      theme: theme,
    );
  }

  void _drawAskModal(Screen screen, int cols, int rows) {
    final m = _askModal!;
    drawChoiceModal(
      screen,
      cols: cols,
      rows: rows,
      spec: ChoiceModalSpec(
        title: tr('modal.ask.title'),
        icon: '?',
        accent: theme.accent,
        details: [('?', m.question)],
        options: m.options,
        selected: m.selected,
        help: tr('modal.ask.help'),
      ),
      theme: theme,
    );
  }

  /// 模型选择器整页界面。
  void _drawModelPicker(Screen screen, int cols, int rows) {
    final p = _modelPicker!;
    p.top = pickerWindowTop(
      selected: p.selected,
      top: p.top,
      visibleCount: max(1, rows - 1 - 2 - 2),
      total: p.models.length,
    );
    drawModelPicker(screen,
        cols: cols,
        rows: rows,
        models: p.models,
        current: p.current,
        selected: p.selected,
        top: p.top,
        theme: theme);
  }

  /// 会话选择器整页界面：标题 + 会话列表（选中行整行高亮，窗口跟随选择滚动）+ 底部操作提示。
  void _drawPicker(Screen screen, int cols, int rows) {
    final p = _picker!;
    p.top = pickerWindowTop(
      selected: p.selected,
      top: p.top,
      visibleCount: max(1, rows - 1 - 2 - 2),
      total: p.sessions.length,
    );
    drawSessionPicker(screen,
        cols: cols, rows: rows, sessions: p.sessions, selected: p.selected, top: p.top, theme: theme);
    screen.put(rows - 1, 0,
        padToWidth(theme.subtle(tr('picker.current', vars: {'id': engine.state.sessionId})), cols, ellipsis: ''));
  }

  String _shorten(String path, int maxWidth) {
    if (displayWidth(path) <= maxWidth) return path;
    if (maxWidth <= 1) return '…';
    return '…${path.substring(path.length - (maxWidth - 1))}';
  }
}
