import 'dart:async';

import 'package:one_t_code_gui/src/application/application.dart';

/// `ChatHost` 的测试替身：记录跨会话动作并可按需抛错。
final class FakeChatHost implements ChatHost {
  /// 按顺序记录的调用名。
  final List<String> calls = [];

  /// 新建会话调用次数。
  int newSessionCount = 0;

  /// 切换会话收到的 id 列表。
  final List<String> switchedSessions = [];

  /// 启动 Orchestrator 收到的愿望列表。
  final List<String> startedWishes = [];

  /// 会话选择器收到的查询词列表（null 表示无关键词）。
  final List<String?> pickerQueries = [];

  /// 退出请求次数。
  int quitRequests = 0;

  /// `newSession` 抛出的异常。
  Object? newSessionError;

  /// `switchSession` 抛出的异常。
  Object? switchError;

  /// `startOrchestrator` 抛出的异常。
  Object? startOrchestratorError;

  @override
  Future<void> newSession() async {
    calls.add('newSession');
    newSessionCount++;
    final error = newSessionError;
    if (error != null) throw error;
  }

  @override
  Future<void> switchSession(String sessionId, {String? modelOverride}) async {
    calls.add('switchSession:$sessionId');
    switchedSessions.add(sessionId);
    final error = switchError;
    if (error != null) throw error;
  }

  @override
  Future<void> startOrchestrator(String wish) async {
    calls.add('startOrchestrator:$wish');
    startedWishes.add(wish);
    final error = startOrchestratorError;
    if (error != null) throw error;
  }

  @override
  void requestQuit() {
    calls.add('requestQuit');
    quitRequests++;
  }

  @override
  void openSessionPicker(String? query) {
    calls.add('openSessionPicker:${query ?? ''}');
    pickerQueries.add(query);
  }
}

/// `SessionHost` 的测试替身：记录打开/新建会话并支持门闸与失败注入。
final class FakeSessionHost implements SessionHost {
  /// 按顺序记录的调用名。
  final List<String> calls = [];

  /// 打开的会话 id 列表。
  final List<String> openedSessions = [];

  /// 新建会话调用次数。
  int newSessionCount = 0;

  /// 打开会话前等待的门闸，用于观察 `isSwitching` 状态。
  Completer<void>? openGate;

  /// `openSession` 抛出的异常。
  Object? openError;

  /// `newSession` 抛出的异常。
  Object? newSessionError;

  @override
  Future<void> openSession(String sessionId) async {
    calls.add('openSession:$sessionId');
    openedSessions.add(sessionId);
    final gate = openGate;
    if (gate != null) await gate.future;
    final error = openError;
    if (error != null) throw error;
  }

  @override
  Future<void> newSession() async {
    calls.add('newSession');
    newSessionCount++;
    final error = newSessionError;
    if (error != null) throw error;
  }
}
