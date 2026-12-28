import 'dart:async';

import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../infrastructure/engine_gateway.dart';

/// 会话控制器执行会话切换所需的外壳能力，由 `AppController` 实现。
abstract interface class SessionHost {
  /// 打开指定会话。
  Future<void> openSession(String sessionId);

  /// 新建并打开一个空白会话。
  Future<void> newSession();
}

/// 会话列表、搜索防抖与切换状态控制器。
class SessionController extends ChangeNotifier {
  /// 创建会话控制器；[debounce] 为搜索输入防抖时长。
  SessionController({
    required EngineGateway gateway,
    required String cwd,
    required SessionHost host,
    Duration debounce = const Duration(milliseconds: 200),
  }) {
    _gateway = gateway;
    _cwd = cwd;
    _host = host;
    _debounce = debounce;
  }

  late final EngineGateway _gateway;
  late final String _cwd;
  late final SessionHost _host;
  late final Duration _debounce;

  List<SessionSummary> _items = const [];
  String? _activeSessionId;
  String _query = '';
  bool _isLoading = false;
  String? _error;
  bool _isSwitching = false;
  String? _switchingTo;
  Timer? _debounceTimer;
  int _loadToken = 0;
  bool _disposed = false;

  /// 当前目录的会话摘要列表。
  List<SessionSummary> get items => _items;

  /// 当前活动会话 id。
  String? get activeSessionId => _activeSessionId;

  /// 搜索框当前输入。
  String get query => _query;

  /// 是否正在加载会话列表。
  bool get isLoading => _isLoading;

  /// 最近一次列表加载或切换失败的界面可读消息。
  String? get error => _error;

  /// 是否正在切换或新建会话。
  bool get isSwitching => _isSwitching;

  /// 正在切换到的会话 id；新建会话时为 null。
  String? get switchingTo => _switchingTo;

  /// 按当前 [query] 重新加载会话列表；[query] 非空时同时更新搜索词。
  Future<void> refresh({String? query}) async {
    if (_disposed) return;
    if (query != null) _query = query;
    final token = ++_loadToken;
    _isLoading = true;
    _error = null;
    _notify();
    try {
      final needle = _query.trim();
      final result = await _gateway.listSessions(
        cwd: _cwd,
        query: needle.isEmpty ? null : needle,
      );
      if (token != _loadToken || _disposed) return;
      _items = List<SessionSummary>.unmodifiable(result);
    } on Object catch (error) {
      if (token != _loadToken || _disposed) return;
      _error = _readableError(error);
    } finally {
      if (token == _loadToken && !_disposed) {
        _isLoading = false;
        _notify();
      }
    }
  }

  /// 更新搜索词并在防抖结束后刷新列表。
  void setQuery(String value) {
    if (_disposed) return;
    _query = value;
    _debounceTimer?.cancel();
    _notify();
    _debounceTimer = Timer(_debounce, () {
      _debounceTimer = null;
      unawaited(refresh());
    });
  }

  /// 打开一条历史会话；切换中维护 [isSwitching] 并把失败写入 [error]。
  Future<void> open(SessionSummary session) =>
      _switchSession(session.sessionId);

  /// 按会话 id 打开历史会话。
  Future<void> openById(String sessionId) => _switchSession(sessionId);

  /// 新建会话；失败写入 [error]。
  Future<void> createNew() async {
    if (_disposed || _isSwitching) return;
    _isSwitching = true;
    _switchingTo = null;
    _error = null;
    _notify();
    try {
      await _host.newSession();
      _activeSessionId = null;
    } on Object catch (error) {
      _error = _readableError(error);
    } finally {
      _isSwitching = false;
      _switchingTo = null;
      _notify();
    }
  }

  /// 本地更新指定会话的标题（首条用户消息到达时立即反馈，随后由 [refresh] 与存储对齐）。
  void updateTitle(String sessionId, String title) {
    if (_disposed) return;
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    final index = _items.indexWhere((item) => item.sessionId == sessionId);
    if (index < 0) return;
    final old = _items[index];
    if (old.title == trimmed) return;
    final updated = SessionSummary(
      sessionId: old.sessionId,
      title: trimmed,
      cwd: old.cwd,
      model: old.model,
      provider: old.provider,
      createdAt: old.createdAt,
      updatedAt: old.updatedAt,
      eventCount: old.eventCount,
    );
    final next = List<SessionSummary>.of(_items);
    next[index] = updated;
    _items = List<SessionSummary>.unmodifiable(next);
    _notify();
  }

  /// 由外壳在会话打开成功后同步当前活动会话 id。
  void setActiveSession(String? sessionId) {
    if (_disposed) return;
    _activeSessionId = sessionId;
    _notify();
  }

  Future<void> _switchSession(String sessionId) async {
    if (_disposed || _isSwitching) return;
    _isSwitching = true;
    _switchingTo = sessionId;
    _error = null;
    _notify();
    try {
      await _host.openSession(sessionId);
      _activeSessionId = sessionId;
    } on Object catch (error) {
      _error = _readableError(error);
    } finally {
      _isSwitching = false;
      _switchingTo = null;
      _notify();
    }
  }

  String _readableError(Object error) {
    if (error is GatewayException) return error.message;
    return 'gui.shared.error.unknown';
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    super.dispose();
  }
}
