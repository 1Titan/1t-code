import 'dart:async';

import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/infrastructure/engine_gateway.dart';

import 'event_fixtures.dart';

/// 可脚本化的 Orchestrator 绑定替身：记录调用并手动推送更新。
final class FakeOrchestratorBinding implements OrchestratorBinding {
  /// 创建替身；[snapshot] 为初始视图，[timeline] 用于跨替身记录释放顺序。
  FakeOrchestratorBinding({OrchestratorView? snapshot, List<String>? timeline})
    : timeline = timeline ?? <String>[] {
    this.snapshot = snapshot ?? EventFixtures.orchestratorView();
  }

  /// 最近一次视图快照；测试可直接改写后调用 [emitUpdate]。
  @override
  late OrchestratorView snapshot;

  /// 共享事件时间线，退出/释放时追加记录。
  final List<String> timeline;

  final StreamController<void> _updates = StreamController<void>.broadcast(
    sync: true,
  );

  /// 按顺序记录的方法调用。
  final List<String> calls = [];

  /// 通过 `setWish` 写入的愿望列表。
  final List<String> wishes = [];

  /// `exit` 调用次数。
  int exitCount = 0;

  /// `dispose` 调用次数。
  int disposeCount = 0;

  /// 是否已释放。
  bool disposed = false;

  /// `exit` 抛出的异常；非空时退出失败。
  Object? exitError;

  @override
  Stream<void> get updates => _updates.stream;

  /// 是否仍有更新订阅者。
  bool get hasUpdateListeners => _updates.hasListener;

  /// 推送一次更新通知。
  void emitUpdate() {
    if (!_updates.isClosed) _updates.add(null);
  }

  /// 替换快照并推送一次更新通知。
  void push(OrchestratorView next) {
    snapshot = next;
    emitUpdate();
  }

  @override
  void setWish(String wish) {
    wishes.add(wish);
    calls.add('setWish:$wish');
    snapshot = OrchestratorView(
      active: snapshot.active,
      wish: wish,
      permissionMode: snapshot.permissionMode,
      agents: snapshot.agents,
      selectedAgentId: snapshot.selectedAgentId,
      batchSummary: snapshot.batchSummary,
    );
  }

  @override
  Future<void> exit() async {
    exitCount++;
    calls.add('exit');
    timeline.add('orchestrator.exit');
    snapshot = const OrchestratorView();
    final error = exitError;
    if (error != null) throw error;
  }

  @override
  Future<void> dispose() async {
    if (disposed) return;
    disposed = true;
    disposeCount++;
    calls.add('dispose');
    timeline.add('orchestrator.dispose');
    if (!_updates.isClosed) await _updates.close();
  }
}
