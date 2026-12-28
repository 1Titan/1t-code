import 'dart:async';

import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../domain/domain.dart';
import '../infrastructure/engine_gateway.dart';

/// 启动 Orchestrator 并返回其绑定的回调，由 `AppController` 注入。
typedef OrchestratorStarter = Future<OrchestratorBinding?> Function(
  String wish,
);

/// Orchestrator 控制器的计时与节流参数，测试可注入假时钟与短间隔。
final class OrchestratorTuning {
  /// 创建计时参数。
  const OrchestratorTuning({
    this.tickInterval = const Duration(milliseconds: 250),
    this.throttle = const Duration(milliseconds: 100),
    this.nowMs,
  });

  /// 存在 `working` 卡片时刷新耗时的周期。
  final Duration tickInterval;

  /// 非状态变化更新的合并节流时长。
  final Duration throttle;

  /// 返回当前 epoch 毫秒的时钟；为 null 时使用 `DateTime.now`。
  final int Function()? nowMs;
}

/// Orchestrator 子代理面板控制器：订阅绑定更新、维护选中卡片与计时刷新。
class OrchestratorController extends ChangeNotifier {
  /// 创建控制器；可传入 [starter] 启动多代理模式，或直接 [binding] 附着。
  OrchestratorController({
    OrchestratorStarter? starter,
    OrchestratorBinding? binding,
    OrchestratorTuning tuning = const OrchestratorTuning(),
  }) {
    _starter = starter;
    _tuning = tuning;
    if (binding != null) attach(binding);
  }

  late final OrchestratorStarter? _starter;
  late final OrchestratorTuning _tuning;

  OrchestratorBinding? _binding;
  StreamSubscription<void>? _subscription;
  Timer? _tickTimer;
  Timer? _throttleTimer;
  OrchestratorView _baseView = const OrchestratorView();
  OrchestratorView _view = const OrchestratorView();
  String? _selectedAgentId;
  String? _error;
  bool _disposed = false;

  /// 当前视图（含选中标记与 `working` 卡片的实时耗时）。
  OrchestratorView get view => _view;

  /// 当前选中的子代理 id；null 表示主会话。
  String? get selectedAgentId => _view.selectedAgentId;

  /// 最近一次启动/退出失败的界面可读消息。
  String? get error => _error;

  /// 附着到 Orchestrator 绑定并订阅更新。
  void attach(OrchestratorBinding binding) {
    if (_disposed) return;
    _subscription?.cancel();
    _cancelTimers();
    _binding = binding;
    _baseView = binding.snapshot;
    _selectedAgentId = null;
    _applyView();
    _subscription = binding.updates.listen(_onUpdate);
  }

  /// 取消订阅与计时，并回到未激活视图；不销毁绑定。
  void detach() {
    _subscription?.cancel();
    _subscription = null;
    _cancelTimers();
    _binding = null;
    _baseView = const OrchestratorView();
    _selectedAgentId = null;
    _error = null;
    _view = const OrchestratorView();
    _notify();
  }

  /// 启动多代理模式并附着到返回的绑定。
  Future<void> start(String wish) async {
    if (_disposed) return;
    _error = null;
    final starter = _starter;
    if (starter == null) {
      _error = 'gui.shared.error.unknown';
      _notify();
      return;
    }
    try {
      final binding = await starter(wish);
      if (_disposed) {
        await binding?.dispose();
        return;
      }
      if (binding == null) {
        _error = 'gui.shared.error.unknown';
        _notify();
        return;
      }
      attach(binding);
    } on Object catch (error) {
      _error = _readableError(error);
      _notify();
    }
  }

  /// 更新愿望文本并刷新本地视图。
  void setWish(String wish) {
    final binding = _binding;
    if (binding == null || _disposed) return;
    binding.setWish(wish);
    _baseView = OrchestratorView(
      active: _baseView.active,
      wish: wish,
      permissionMode: _baseView.permissionMode,
      agents: _baseView.agents,
      selectedAgentId: _baseView.selectedAgentId,
      batchSummary: _baseView.batchSummary,
    );
    _applyView();
  }

  /// 选中指定子代理；`null` 选回主会话，未知 id 忽略。
  void selectAgent(String? id) {
    if (_disposed) return;
    if (id != null && !_baseView.agents.any((card) => card.agentId == id)) {
      return;
    }
    if (_selectedAgentId == id) return;
    _selectedAgentId = id;
    _applyView();
  }

  /// 按「主会话 → 各子代理 → 主会话」顺序循环选中。
  void cycleSelection() {
    if (_disposed) return;
    final ids = <String?>[
      null,
      for (final card in _baseView.agents) card.agentId,
    ];
    final current = ids.indexOf(_selectedAgentId);
    final next = ids[(current + 1) % ids.length];
    if (next == _selectedAgentId) return;
    _selectedAgentId = next;
    _applyView();
  }

  /// 退出多代理模式并清理卡片与计时。
  Future<void> exit() async {
    final binding = _binding;
    if (binding == null) {
      _reset();
      return;
    }
    try {
      await binding.exit();
      _error = null;
    } on Object catch (error) {
      _error = _readableError(error);
    }
    _reset();
  }

  /// 释放订阅、计时与附着绑定。
  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _subscription?.cancel();
    _subscription = null;
    _cancelTimers();
    final binding = _binding;
    _binding = null;
    await binding?.dispose();
    super.dispose();
  }

  void _onUpdate(void _) {
    final binding = _binding;
    if (binding == null || _disposed) return;
    final next = binding.snapshot;
    final changed = _hasStateChange(_baseView, next);
    _baseView = next;
    if (changed) {
      _throttleTimer?.cancel();
      _throttleTimer = null;
      _applyView();
      return;
    }
    _throttleTimer ??= Timer(_tuning.throttle, _flushThrottled);
  }

  void _flushThrottled() {
    _throttleTimer = null;
    if (_disposed || _binding == null) return;
    _applyView();
  }

  void _reset() {
    _subscription?.cancel();
    _subscription = null;
    _cancelTimers();
    _binding = null;
    _baseView = const OrchestratorView();
    _selectedAgentId = null;
    _view = const OrchestratorView();
    _notify();
  }

  void _applyView() {
    final now = _nowMs();
    final cards = [
      for (final card in _baseView.agents) _withLiveDuration(card, now),
    ];
    final selected = _validSelection(cards);
    _selectedAgentId = selected;
    _view = OrchestratorView(
      active: _baseView.active,
      wish: _baseView.wish,
      permissionMode: _baseView.permissionMode,
      agents: [
        for (final card in cards)
          card.copyWith(isSelected: card.agentId == selected),
      ],
      selectedAgentId: selected,
      batchSummary: _baseView.batchSummary,
    );
    _syncTickTimer();
    _notify();
  }

  String? _validSelection(List<AgentCardView> cards) {
    final target = _selectedAgentId;
    if (target == null) return null;
    return cards.any((card) => card.agentId == target) ? target : null;
  }

  AgentCardView _withLiveDuration(AgentCardView card, int nowMs) {
    final started = card.startedAtMs;
    if (card.status != AgentStatus.working || started == null) return card;
    final elapsed = nowMs > started ? nowMs - started : 0;
    return card.copyWith(durationMs: elapsed);
  }

  void _syncTickTimer() {
    final hasWorking = _view.agents.any(
      (card) => card.status == AgentStatus.working,
    );
    if (!hasWorking) {
      _tickTimer?.cancel();
      _tickTimer = null;
      return;
    }
    _tickTimer ??= Timer.periodic(_tuning.tickInterval, (_) => _onTick());
  }

  void _onTick() {
    if (_disposed || _binding == null) return;
    _applyView();
  }

  bool _hasStateChange(OrchestratorView previous, OrchestratorView next) {
    if (previous.active != next.active ||
        previous.wish != next.wish ||
        previous.permissionMode != next.permissionMode ||
        previous.batchSummary != next.batchSummary ||
        previous.agents.length != next.agents.length) {
      return true;
    }
    for (var i = 0; i < previous.agents.length; i++) {
      final a = previous.agents[i];
      final b = next.agents[i];
      if (a.agentId != b.agentId || a.status != b.status) return true;
    }
    return false;
  }

  void _cancelTimers() {
    _tickTimer?.cancel();
    _tickTimer = null;
    _throttleTimer?.cancel();
    _throttleTimer = null;
  }

  int _nowMs() =>
      _tuning.nowMs?.call() ?? DateTime.now().millisecondsSinceEpoch;

  String _readableError(Object error) {
    if (error is GatewayException) return error.message;
    return 'gui.shared.error.unknown';
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }
}
