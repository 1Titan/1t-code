import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../context/context.dart' show stateHome;
import '../core/errors.dart';
import '../core/events.dart';
import 'search_index.dart';

class SessionMeta {
  final String sessionId;
  final String cwd;
  final String model;
  final String provider;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int eventCount;
  final String title;

  const SessionMeta({
    required this.sessionId,
    required this.cwd,
    required this.model,
    required this.provider,
    required this.createdAt,
    required this.updatedAt,
    this.eventCount = 0,
    this.title = '',
  });

  SessionMeta copyWith({DateTime? updatedAt, int? eventCount, String? title, String? model}) => SessionMeta(
        sessionId: sessionId,
        cwd: cwd,
        model: model ?? this.model,
        provider: provider,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        eventCount: eventCount ?? this.eventCount,
        title: title ?? this.title,
      );

  Map<String, dynamic> toJson() => {
        'sessionId': sessionId,
        'cwd': cwd,
        'model': model,
        'provider': provider,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'eventCount': eventCount,
        'title': title,
      };

  factory SessionMeta.fromJson(Map<String, dynamic> j) => SessionMeta(
        sessionId: j['sessionId'] as String? ?? '',
        cwd: j['cwd'] as String? ?? '',
        model: j['model'] as String? ?? '',
        provider: j['provider'] as String? ?? '',
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
        updatedAt: DateTime.tryParse(j['updatedAt'] as String? ?? '') ?? DateTime.now(),
        eventCount: (j['eventCount'] as num?)?.toInt() ?? 0,
        title: j['title'] as String? ?? '',
      );
}

/// 会话存储：每个会话一个 JSON 文件。
///
/// 路径规范：`<stateHome>/session/<project>/<timestamp>/<sessionId>.json`
/// - `<stateHome>`：默认 `~/.1t-code`（测试覆盖或 `ONE_T_HOME` 时为其目录）
/// - `<project>`：项目目录名 slug + `cwd` 路径哈希前 8 位，如 `1t-code-a1b2c3d4`
/// - `<timestamp>`：会话创建时间，ISO8601（冒号替换为 `-` 以兼容 Windows 文件名），
///   如 `2025-05-19T14-30-15.123456`
/// - `<sessionId>`：`YYYYMMDD-HHmmss-xxxx`
///
/// JSON 内含 `meta`、`events` 与 `snapshots`（写前快照，base64）。
class SessionStore {
  /// 项目目录：`<root>/session/<project>`。
  final String rootDir;

  /// 会话根（`home` 参数或默认 stateHome），供 fork 复用。
  final String? _homeRoot;
  final String sessionId;
  final String cwd;

  /// 创建时间戳目录名（ISO8601 安全格式）。
  final String timestamp;

  SessionMeta _meta;
  int _lastSeq = 0;
  final List<AgentEvent> _events;
  final Map<String, String> _snapshots;
  SearchIndex? _index;
  bool _dirty = false;

  /// 高频流式增量事件：只常驻内存，等到下一个结构性事件（或显式 flush）时一次性落盘，
  /// 避免每个 token 都重写整个会话 JSON 导致流式输出变慢。
  static bool _isStreamingDelta(String type) =>
      type == EventTypes.assistantDelta ||
      type == EventTypes.thinkingDelta ||
      type == EventTypes.toolInputDelta ||
      type == EventTypes.toolProgress;

  SessionStore._(
    this.rootDir,
    this._homeRoot,
    this.sessionId,
    this.cwd,
    this.timestamp,
    this._meta,
    this._lastSeq,
    this._events,
    this._snapshots,
  );

  String get sessionDir => '$rootDir${Platform.pathSeparator}$timestamp';
  String get filePath => '$sessionDir${Platform.pathSeparator}$sessionId.json';

  /// 兼容旧名称：会话数据文件即单文件 JSON。
  String get eventsPath => filePath;
  String get snapshotsDir => '$sessionDir${Platform.pathSeparator}snapshots';
  SessionMeta get meta => _meta;
  int get lastSeq => _lastSeq;

  /// 本会话项目目录对应的倒排索引（懒加载）。
  String get indexPath => '$rootDir${Platform.pathSeparator}_index.json';

  Future<SearchIndex> _openIndex() async => _index ??= await SearchIndex.open(indexPath);

  /// 会话根目录：`<stateHome>/session`。
  static String sessionRoot([String? home]) => '${home ?? stateHome}${Platform.pathSeparator}session';

  /// 旧的会话根目录（`<stateHome>/projects`），仅用于提示迁移。
  static String legacyProjectsRoot([String? home]) => '${home ?? stateHome}${Platform.pathSeparator}projects';

  static String _hashCwd(String cwd) {
    // FNV-1a 32 位，避免引入 crypto 依赖
    var hash = 0x811c9dc5;
    for (final unit in cwd.replaceAll('\\', '/').toLowerCase().codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  /// `<project>`：项目目录名 slug + 路径哈希前 8 位（解决重名与非法字符问题）。
  static String projectDirName(String cwd) {
    final abs = Directory(cwd).absolute.path.replaceAll('\\', '/');
    final parts = abs.split('/').where((p) => p.isNotEmpty).toList();
    var base = parts.isEmpty ? 'project' : parts.last.toLowerCase();
    base = base.replaceAll(RegExp(r'[^a-z0-9._一-鿿-]+'), '-');
    base = base.replaceAll(RegExp(r'-+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
    if (base.isEmpty) base = 'project';
    if (base.length > 40) base = base.substring(0, 40);
    return '$base-${_hashCwd(abs)}';
  }

  /// `<timestamp>`：ISO8601 时间戳（冒号替换为 `-`，Windows 文件名合法）。
  static String formatTimestamp(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    final micros = t.millisecond * 1000 + t.microsecond;
    return '${t.year.toString().padLeft(4, '0')}-${two(t.month)}-${two(t.day)}'
        'T${two(t.hour)}-${two(t.minute)}-${two(t.second)}'
        '.${micros.toString().padLeft(6, '0')}';
  }

  static String generateSessionId() {
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final rand = Random().nextInt(0xffff).toRadixString(16).padLeft(4, '0');
    return '${now.year}${two(now.month)}${two(now.day)}-${two(now.hour)}${two(now.minute)}${two(now.second)}-$rand';
  }

  static Future<SessionStore> create({
    required String cwd,
    required String model,
    required String provider,
    String? sessionId,
    String? home,
    String? title,
  }) async {
    final id = sessionId ?? generateSessionId();
    final sep = Platform.pathSeparator;
    final root = '${sessionRoot(home)}$sep${projectDirName(cwd)}';
    final now = DateTime.now();
    var ts = formatTimestamp(now);
    // 极端情况下同一微秒创建两个同名会话：顺延微秒直到不冲突
    var bump = 0;
    while (await File('$root$sep$ts$sep$id.json').exists()) {
      bump++;
      ts = formatTimestamp(now.add(Duration(microseconds: bump)));
    }
    final meta = SessionMeta(
      sessionId: id,
      cwd: cwd,
      model: model,
      provider: provider,
      createdAt: now,
      updatedAt: now,
      title: title ?? '',
    );
    final store = SessionStore._(root, home, id, cwd, ts, meta, 0, [], {});
    try {
      await store._persist();
    } on FileSystemException catch (err) {
      throw SessionStorageError('创建会话失败：${err.message}');
    }
    return store;
  }

  static Future<SessionStore> open(String sessionId, {String? home}) async {
    final sep = Platform.pathSeparator;
    final root = Directory(sessionRoot(home));
    if (!await root.exists()) {
      throw SessionStorageError('会话不存在：$sessionId');
    }
    await for (final proj in root.list()) {
      if (proj is! Directory) continue;
      await for (final ts in proj.list()) {
        if (ts is! Directory) continue;
        final file = File('${ts.path}$sep$sessionId.json');
        if (!await file.exists()) continue;
        try {
          final decoded = (jsonDecode(await file.readAsString()) as Map).cast<String, dynamic>();
          final meta = SessionMeta.fromJson((decoded['meta'] as Map).cast<String, dynamic>());
          final events = <AgentEvent>[];
          for (final raw in (decoded['events'] as List? ?? const [])) {
            if (raw is Map) events.add(AgentEvent.fromJson(raw.cast<String, dynamic>()));
          }
          final snapshots = <String, String>{};
          final rawSnaps = (decoded['snapshots'] as Map?)?.cast<String, dynamic>();
          if (rawSnaps != null) {
            rawSnaps.forEach((k, v) {
              if (v is String) snapshots[k] = v;
            });
          }
          final store = SessionStore._(
            proj.path,
            home,
            sessionId,
            meta.cwd,
            ts.uri.pathSegments.where((s) => s.isNotEmpty).last,
            meta,
            events.isEmpty ? 0 : events.last.seq,
            events,
            snapshots,
          );
          return store;
        } on FormatException catch (e) {
          throw SessionStorageError('会话文件损坏（${file.path}）：${e.message}');
        } on TypeError {
          throw SessionStorageError('会话文件格式错误（${file.path}）');
        }
      }
    }
    throw SessionStorageError('会话不存在：$sessionId');
  }

  Future<void> _persist() async {
    final f = File(filePath);
    await f.parent.create(recursive: true);
    final data = jsonEncode({
      'version': 1,
      'meta': _meta.toJson(),
      'events': _events.map((e) => e.toJson()).toList(),
      'snapshots': _snapshots,
    });
    // 原子写入：先写临时文件再替换，避免崩溃留下半截 JSON
    final tmp = File('$filePath.tmp');
    await tmp.writeAsString(data, flush: true);
    try {
      await tmp.rename(filePath);
    } on FileSystemException {
      await f.writeAsString(data, flush: true);
      try {
        await tmp.delete();
      } on FileSystemException {
        // 忽略临时文件清理失败
      }
    }
  }

  /// 追加事件并分配递增 seq。写盘失败抛 SessionStorageError，不静默丢弃。
  Future<AgentEvent> append(AgentEvent draft) async {
    final seq = ++_lastSeq;
    final e = draft.withSeq(seq);
    var title = _meta.title;
    if (title.isEmpty && draft.type == EventTypes.userMessage) {
      final text = (draft.data['text'] as String? ?? '').trim().replaceAll('\n', ' ');
      title = text.length > 60 ? text.substring(0, 60) : text;
    }
    final oldMeta = _meta;
    _meta = _meta.copyWith(
      updatedAt: DateTime.now(),
      eventCount: _meta.eventCount + 1,
      title: title,
    );
    _events.add(e);
    if (_isStreamingDelta(draft.type)) {
      _dirty = true;
      return e;
    }
    try {
      await _persist();
      _dirty = false;
    } on FileSystemException catch (err) {
      _lastSeq--;
      _events.removeLast();
      _meta = oldMeta;
      throw SessionStorageError('写入事件失败：${err.message}');
    }
    await _indexEvent(e);
    return e;
  }

  /// 把尚未落盘的流式增量事件写入会话文件（退出、结构性事件或需要时调用）。
  Future<void> flush() async {
    if (!_dirty) return;
    try {
      await _persist();
      _dirty = false;
    } on FileSystemException catch (err) {
      throw SessionStorageError('写入事件失败：${err.message}');
    }
  }

  /// 更新倒排索引（尽力而为，失败不影响主流程）。
  Future<void> _indexEvent(AgentEvent e) async {
    final text = searchableEventText(e);
    if (text.isEmpty) return;
    try {
      final idx = await _openIndex();
      idx.addDocument(sessionId, text);
      await idx.save();
    } on Object {
      // 索引失败时搜索回退到扫描
    }
  }

  Future<List<AgentEvent>> loadEvents() async => List.of(_events);

  /// 写前快照：把文件当前内容存入会话 JSON 的 snapshots 字段，返回快照事件数据。
  Future<Map<String, dynamic>> snapshot(String absPath) async {
    final f = File(absPath);
    final existed = await f.exists();
    final name = '${DateTime.now().microsecondsSinceEpoch}_${absPath.hashCode.abs()}';
    String? backupRel;
    if (existed) {
      final bytes = await f.readAsBytes();
      _snapshots[name] = base64Encode(bytes);
      backupRel = 'snapshots/$name';
    }
    return {'path': absPath, 'backup': backupRel, 'existed': existed};
  }

  /// 从检查点事件恢复文件。
  Future<void> restoreCheckpoint(Map<String, dynamic> data) async {
    final path = data['path'] as String;
    final existed = data['existed'] as bool? ?? false;
    final backupRel = data['backup'] as String?;
    final target = File(path);
    if (!existed) {
      if (await target.exists()) await target.delete();
      return;
    }
    if (backupRel == null) return;
    final name = backupRel.startsWith('snapshots/') ? backupRel.substring('snapshots/'.length) : backupRel;
    final b64 = _snapshots[name];
    if (b64 == null) return;
    await target.parent.create(recursive: true);
    await target.writeAsBytes(base64Decode(b64), flush: true);
  }

  /// 回退到指定 seq（含）：恢复之后所有检查点的文件，截断事件日志。
  Future<List<AgentEvent>> rewindTo(int targetSeq) async {
    final kept = _events.where((e) => e.seq <= targetSeq).toList();
    final toUndo = _events.where((e) => e.seq > targetSeq && e.type == EventTypes.checkpoint).toList().reversed;
    for (final e in toUndo) {
      await restoreCheckpoint(e.data);
    }
    _events
      ..clear()
      ..addAll(kept);
    _dirty = true;
    _lastSeq = kept.isEmpty ? 0 : kept.last.seq;
    _meta = _meta.copyWith(updatedAt: DateTime.now(), eventCount: kept.length, title: _meta.title);
    // 清理不再被引用的快照
    final referenced = <String>{};
    for (final e in kept) {
      if (e.type != EventTypes.checkpoint) continue;
      final b = e.data['backup'];
      if (b is String && b.startsWith('snapshots/')) referenced.add(b.substring('snapshots/'.length));
    }
    _snapshots.removeWhere((k, _) => !referenced.contains(k));
    try {
      await _persist();
    } on FileSystemException catch (err) {
      throw SessionStorageError('回退会话失败：${err.message}');
    }
    // 重建索引中该会话的部分
    try {
      final idx = await _openIndex();
      idx.removeSession(sessionId);
      for (final e in kept) {
        final text = searchableEventText(e);
        if (text.isNotEmpty) idx.addDocument(sessionId, text);
      }
      await idx.save();
    } on Object {
      // 忽略索引重建失败
    }
    return kept;
  }

  /// 从当前会话分叉出新会话，返回新 store。
  Future<SessionStore> fork({int? upToSeq, String? newSessionId}) async {
    final keep = upToSeq == null ? _events : _events.where((e) => e.seq <= upToSeq).toList();
    final srcId = sessionId;
    final id = newSessionId ?? generateSessionId();
    final newStore = await SessionStore.create(
      cwd: cwd,
      model: _meta.model,
      provider: _meta.provider,
      sessionId: id,
      home: _homeRoot,
      title: _meta.title,
    );
    for (final e in keep) {
      await newStore.append(AgentEvent.draft(e.type, Map<String, dynamic>.of(e.data)));
    }
    await newStore.append(AgentEvent.draft(EventTypes.sessionForked, {'from': srcId, 'seq': newStore.lastSeq}));
    return newStore;
  }

  /// 路径归一化用于比较会话归属目录：统一斜杠、去尾部斜杠，Windows 下忽略大小写。
  static String _normCwd(String cwd) {
    var p = cwd.trim().replaceAll('\\', '/');
    while (p.length > 1 && p.endsWith('/')) {
      p = p.substring(0, p.length - 1);
    }
    return Platform.isWindows ? p.toLowerCase() : p;
  }

  /// 列出会话（按更新时间倒序）。传入 [cwd] 时只返回该目录下创建的会话。
  static Future<List<SessionMeta>> listSessions({String? home, String? cwd}) async {
    final root = Directory(sessionRoot(home));
    if (!await root.exists()) return [];
    final wantCwd = cwd == null ? null : _normCwd(cwd);
    final out = <SessionMeta>[];
    await for (final proj in root.list()) {
      if (proj is! Directory) continue;
      await for (final ts in proj.list()) {
        if (ts is! Directory) continue;
        await for (final f in ts.list()) {
          if (f is! File || !f.path.toLowerCase().endsWith('.json')) continue;
          try {
            final decoded = (jsonDecode(await f.readAsString()) as Map).cast<String, dynamic>();
            final metaRaw = decoded['meta'];
            if (metaRaw is Map) {
              final meta = SessionMeta.fromJson(metaRaw.cast<String, dynamic>());
              if (wantCwd != null && _normCwd(meta.cwd) != wantCwd) continue;
              out.add(meta);
            }
          } on FormatException {
            continue;
          } on FileSystemException {
            continue;
          }
        }
      }
    }
    out.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return out;
  }

  /// 从事件中提取可检索文本。
  static String searchableEventText(AgentEvent e) {
    if (e.type == EventTypes.userMessage) return e.data['text']?.toString() ?? '';
    if (e.type == EventTypes.assistantMessage && e.data['blocks'] is List) {
      return (e.data['blocks'] as List)
          .whereType<Map>()
          .map((b) => b['text']?.toString() ?? '')
          .where((t) => t.isNotEmpty)
          .join(' ');
    }
    if (e.type == EventTypes.toolResult) return e.data['content']?.toString() ?? '';
    return '';
  }

  static String _snippet(String text, String q) {
    final idx = text.toLowerCase().indexOf(q.toLowerCase());
    if (idx < 0) return text.length > 80 ? '${text.substring(0, 80)}…' : text;
    final start = max(0, idx - 30);
    final end = min(text.length, idx + q.length + 50);
    return text.substring(start, end).replaceAll('\n', ' ');
  }

  /// 全文搜索会话事件：优先用倒排索引定位候选会话，再取摘要；索引不可用时回退全量扫描。
  static Future<List<({SessionMeta meta, String snippet})>> searchSessions(String query,
      {String? home}) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return [];
    final root = Directory(sessionRoot(home));
    final metas = await listSessions(home: home);
    final metaById = {for (final m in metas) m.sessionId: m};

    final candidates = <String>{};
    var indexTermCount = 0;
    if (await root.exists()) {
      await for (final proj in root.list()) {
        if (proj is! Directory) continue;
        final indexFile = File('${proj.path}${Platform.pathSeparator}_index.json');
        if (!await indexFile.exists()) continue;
        final idx = await SearchIndex.open(indexFile.path);
        indexTermCount += idx.termCount;
        candidates.addAll(idx.search(q));
      }
    }

    final ordered = indexTermCount > 0
        ? metas.where((m) => candidates.contains(m.sessionId)).toList()
        : metas; // 没有任何索引时扫描全部

    final result = <({SessionMeta meta, String snippet})>[];
    for (final meta in ordered) {
      final store = await SessionStore.open(meta.sessionId, home: home);
      final events = await store.loadEvents();
      for (final e in events) {
        final text = searchableEventText(e);
        if (text.toLowerCase().contains(q)) {
          result.add((meta: metaById[meta.sessionId] ?? meta, snippet: _snippet(text, q)));
          break;
        }
      }
    }
    return result;
  }
}
