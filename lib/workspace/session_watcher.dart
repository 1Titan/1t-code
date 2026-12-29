import 'dart:async';
import 'dart:io';

import 'package:bao_remote/local.dart'
    show WatchChange, WatchEvent, watchRecursively;
import 'package:path/path.dart' as p;

/// Watches folders of session transcript files (`.jsonl`) for changes made
/// by other programs — BaoCode, Claude Code in a terminal — and reports
/// them once they settle for [debounce].
///
/// A transcript is appended to in bursts while a conversation runs, so the
/// changes are batched: [onChanged] is called once the files have been
/// quiet for [debounce]. A [pollEvery] scan besides the file events is the
/// safety net for file systems whose watch misses events; its first scan
/// only remembers what is there, so nothing is reported for a folder as it
/// is found.
class SessionFileWatcher {
  SessionFileWatcher({
    required this.onChanged,
    this.debounce = const Duration(milliseconds: 400),
    this.pollEvery = const Duration(seconds: 2),
    this.nativeEvents = true,
  });

  /// Told the paths (normalized) of the `.jsonl` files that changed.
  final void Function(Set<String> changed) onChanged;

  /// How long changes must settle before they are reported.
  final Duration debounce;

  /// How often the folders are scanned besides the file events.
  final Duration pollEvery;

  /// Whether the platform's file events are watched; false watches by the
  /// scan alone (under test, say).
  final bool nativeEvents;

  final Set<String> _roots = {};
  final Map<String, StreamSubscription<WatchEvent>> _watches = {};
  final Set<String> _pending = {};
  final Map<String, ({DateTime modified, int size})> _known = {};
  Timer? _debounceTimer;
  Timer? _pollTimer;
  bool _disposed = false;
  bool _scanning = false;

  /// Whether anything is watched.
  bool get isWatching => _roots.isNotEmpty;

  /// Watches [root] — a folder holding `.jsonl` transcripts, at any depth —
  /// for changes. One already watched is left as it is.
  void addRoot(String root) {
    if (_disposed || root.trim().isEmpty) return;
    final normalized = p.normalize(root);
    if (!_roots.add(normalized)) return;
    // Remember what is there now, so the first scan already sees only what
    // changed since.
    _seed(normalized);
    _pollTimer ??= Timer.periodic(pollEvery, (_) => unawaited(_scan()));
    if (!nativeEvents || !FileSystemEntity.isWatchSupported) return;
    try {
      if (!Directory(normalized).existsSync()) return;
      _watches[normalized] = watchRecursively(normalized)
          .listen(
            _onEvent,
            onError: (Object _) {},
            cancelOnError: false,
          );
    } on Object {
      // Not watchable (e.g. gone meanwhile): the scan still covers it.
    }
  }

  void _seed(String root) {
    try {
      for (final entity in Directory(root).listSync(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is! File) continue;
        final path = p.normalize(entity.path);
        if (!_isTranscript(path)) continue;
        final stat = entity.statSync();
        if (stat.type != FileSystemEntityType.file) continue;
        _known[path] = (modified: stat.modified, size: stat.size);
      }
    } on FileSystemException {
      // Gone meanwhile: the scans ignore it too.
    }
  }

  void _onEvent(WatchEvent event) {
    if (_disposed) return;
    final path = p.normalize(event.path);
    if (!_isTranscript(path)) return;
    if (event.change == WatchChange.deleted) {
      _known.remove(path);
    } else {
      // Kept current so the scan does not report it once more.
      final stat = File(path).statSync();
      if (stat.type != FileSystemEntityType.file) return;
      _known[path] = (modified: stat.modified, size: stat.size);
    }
    _schedule(path);
  }

  static bool _isTranscript(String path) => path.toLowerCase().endsWith('.jsonl');

  void _schedule(String path) {
    _pending.add(path);
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, _flush);
  }

  void _flush() {
    _debounceTimer = null;
    if (_disposed || _pending.isEmpty) return;
    final changed = Set<String>.of(_pending);
    _pending.clear();
    onChanged(changed);
  }

  Future<void> _scan() async {
    if (_disposed || _scanning) return;
    _scanning = true;
    try {
      final changed = <String>{};
      for (final root in _roots) {
        final directory = Directory(root);
        if (!await directory.exists()) continue;
        await for (final entity in directory.list(
          recursive: true,
          followLinks: false,
        )) {
          if (entity is! File) continue;
          final path = p.normalize(entity.path);
          if (!_isTranscript(path)) continue;
          final FileStat stat;
          try {
            stat = await entity.stat();
          } on FileSystemException {
            continue;
          }
          if (stat.type == FileSystemEntityType.notFound) continue;
          final before = _known[path];
          _known[path] = (modified: stat.modified, size: stat.size);
          if (before != null &&
              (before.modified != stat.modified || before.size != stat.size)) {
            changed.add(path);
          }
        }
      }
      if (changed.isNotEmpty && !_disposed) onChanged(changed);
    } on FileSystemException {
      // A folder went away meanwhile; the next scan tries again.
    } finally {
      _scanning = false;
    }
  }

  /// Stops watching; a report not yet made is dropped.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _pollTimer?.cancel();
    _pollTimer = null;
    for (final watch in _watches.values) {
      unawaited(watch.cancel());
    }
    _watches.clear();
    _roots.clear();
    _pending.clear();
    _known.clear();
  }
}
