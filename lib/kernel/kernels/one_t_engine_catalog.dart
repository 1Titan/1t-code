import 'dart:io';

import 'package:one_t_engine/one_t_engine.dart' as engine;

import '../agent_kernel.dart';

/// Lists and deletes the sessions 1t-code's engine keeps under
/// `~/.1t-code/session/<project>/<timestamp>/<sessionId>.json`.
class OneTEngineCatalog implements SessionCatalog, DeletesSessionIn {
  const OneTEngineCatalog();

  @override
  Future<List<ProjectRecord>> projects() async {
    final metas = await engine.SessionStore.listSessions();
    final grouped = <String, List<SessionRecord>>{};
    for (final meta in metas) {
      grouped.putIfAbsent(meta.cwd, () => []).add(_record(meta));
    }
    final projects = [
      for (final entry in grouped.entries)
        ProjectRecord(path: entry.key, sessions: entry.value),
    ];
    projects.sort((a, b) {
      final left = a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final right = b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return right.compareTo(left);
    });
    return projects;
  }

  @override
  Future<List<SessionRecord>> sessionsIn(String cwd) async {
    final metas = await engine.SessionStore.listSessions(cwd: cwd);
    return [for (final meta in metas) _record(meta)];
  }

  @override
  Future<void> delete(String id) => _delete(id);

  @override
  Future<void> deleteIn(String id, String cwd) => _delete(id);

  static SessionRecord _record(engine.SessionMeta meta) => SessionRecord(
    id: meta.sessionId,
    title: meta.title.isEmpty ? meta.sessionId : meta.title,
    updatedAt: meta.updatedAt,
    cwd: meta.cwd,
  );

  Future<void> _delete(String id) async {
    if (id.isEmpty) return;
    try {
      final store = await engine.SessionStore.open(id);
      final file = File(store.filePath);
      if (await file.exists()) await file.delete();
      try {
        final dir = Directory(store.sessionDir);
        if (await dir.exists()) await dir.delete(recursive: false);
      } on FileSystemException {
        // Not empty (or already gone): leave the rest where it is.
      }
    } on engine.HarnessError {
      // Already gone.
    } on FileSystemException {
      // Already gone.
    }
  }
}
