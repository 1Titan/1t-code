import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../ppt/ppt_service.dart';
import 'ppt_work_bus.dart';

/// Controller behind the sidebar PPT work panel.
///
/// Keeps the currently open presentation's outline and rendered slide PNGs up
/// to date, saves user edits with debounce, and mirrors live `ppt_edit` tool
/// activity from [PptWorkBus] so the panel refreshes "as if typed".
class PptWorkController extends ChangeNotifier {
  PptWorkController({
    PptService? service,
    this.debounce = const Duration(milliseconds: 500),
  }) : _service = service ?? PptService() {
    _activitySub =
        PptWorkBus.instance.activity.listen(_onActivity, onError: (_) {});
    _filesSub =
        PptWorkBus.instance.filesChanged.listen(_onFilesChanged, onError: (_) {});
  }

  final PptService _service;

  /// Debounce window for [updateSlide] continuous typing.
  final Duration debounce;

  StreamSubscription<PptToolActivity>? _activitySub;
  StreamSubscription<String>? _filesSub;

  String? _activePath;
  PptOutline? _outline;
  Map<int, String> _renderPaths = <int, String>{};
  int _selectedPage = 1;
  bool _busy = false;
  String? _error;
  PptToolActivity? _liveActivity;

  Timer? _editTimer;
  Timer? _refreshTimer;
  Future<void> _serial = Future<void>.value();
  final Map<int, _PendingSlide> _pending = <int, _PendingSlide>{};
  int _selfReportSuppress = 0;
  bool _disposed = false;

  /// Absolute path of the opened presentation (null when closed).
  String? get activePath => _activePath;

  /// Latest parsed outline of [activePath].
  PptOutline? get outline => _outline;

  /// 1-based page → rendered PNG path.
  Map<int, String> get renderPaths => _renderPaths;

  /// 1-based selected page.
  int get selectedPage => _selectedPage;

  bool get busy => _busy;

  String? get error => _error;

  /// Live tool activity (model editing a slide right now).
  PptToolActivity? get liveActivity => _liveActivity;

  bool get isOpen => _activePath != null;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _setBusy(bool value) {
    if (_busy == value) return;
    _busy = value;
    _notify();
  }

  /// Opens [path] in the sidebar: validates, parses the outline, renders the
  /// first slide and marks it as the active PPT on [PptWorkBus].
  Future<void> open(String path) async {
    final abs = p.normalize(p.absolute(path.trim()));
    if (p.extension(abs).toLowerCase() != '.pptx') {
      _error = '不是 .pptx 文件: $abs';
      _notify();
      return;
    }
    if (!File(abs).existsSync()) {
      _error = 'PPT 文件不存在: $abs';
      _notify();
      return;
    }
    await _serial;
    _cancelPending();
    _setBusy(true);
    try {
      final outline = await _service.outline(abs);
      final render = await _service.render(abs, slides: const [1]);
      _activePath = abs;
      _outline = outline;
      _renderPaths = <int, String>{
        if (render.isNotEmpty) render.first.slide: render.first.path,
      };
      _selectedPage = 1;
      _error = null;
      _liveActivity = null;
      PptWorkBus.instance.setActivePath(abs);
      _notify();
    } on PptException catch (e) {
      _error = e.message;
      _notify();
    } catch (e) {
      _error = '$e';
      _notify();
    } finally {
      _setBusy(false);
    }
  }

  /// Creates a new one-slide presentation and opens it.
  ///
  /// When [savePath] is omitted the deck is saved to
  /// `~/1t-code/presentations/<timestamp>.pptx`.
  Future<void> createNew({
    String title = '未命名演示文稿',
    String? savePath,
  }) async {
    await _serial;
    _cancelPending();
    _setBusy(true);
    try {
      final target = _newDeckPath(savePath);
      await Directory(p.dirname(target)).create(recursive: true);
      final jsonPath = await _service.writeTempJson([
        <String, Object?>{'title': title},
      ], prefix: 'outline');
      await _service.create(jsonPath, target);
      _setBusy(false);
      await open(target);
    } on PptException catch (e) {
      _error = e.message;
      _notify();
    } catch (e) {
      _error = '$e';
      _notify();
    } finally {
      _setBusy(false);
    }
  }

  String _newDeckPath(String? savePath) {
    final raw = savePath?.trim();
    if (raw != null && raw.isNotEmpty) {
      final abs = p.normalize(p.absolute(raw));
      return p.extension(abs).toLowerCase() == '.pptx' ? abs : '$abs.pptx';
    }
    final home = Platform.environment['HOME'] ??
        Platform.environment['USERPROFILE'] ??
        Directory.current.path;
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final stamp = '${now.year}${two(now.month)}${two(now.day)}-'
        '${two(now.hour)}${two(now.minute)}${two(now.second)}';
    return p.normalize(
      p.join(home, '1t-code', 'presentations', 'presentation-$stamp.pptx'),
    );
  }

  /// Closes the current presentation and clears active path on the bus.
  Future<void> close() async {
    _cancelPending();
    _activePath = null;
    _outline = null;
    _renderPaths = <int, String>{};
    _selectedPage = 1;
    _error = null;
    _liveActivity = null;
    PptWorkBus.instance.setActivePath(null);
    _notify();
  }

  /// Selects a 1-based page; renders it lazily when not cached yet.
  void selectPage(int page) {
    final count = _outline?.slideCount ?? 0;
    if (count < 1) return;
    final clamped = page.clamp(1, count);
    if (_selectedPage != clamped) {
      _selectedPage = clamped;
      _notify();
    }
    if (!_renderPaths.containsKey(clamped)) {
      unawaited(_ensurePageRendered(clamped));
    }
  }

  /// Edits one slide from the sidebar fields. Consecutive typing is debounced
  /// ([debounce] = true, default 500ms); only changed fields are saved.
  Future<void> updateSlide(
    int page, {
    String? title,
    String? bulletsText,
    String? notesText,
    bool debounce = true,
  }) async {
    final outline = _outline;
    final path = _activePath;
    if (outline == null || path == null) return;
    if (page < 1 || page > outline.slideCount) return;
    final slide = outline.slides[page - 1];

    final newTitle = title;
    final newBullets = bulletsText == null ? null : _splitBullets(bulletsText);
    final newNotes = notesText;
    final titleChanged = newTitle != null && newTitle != slide.title;
    final bulletsChanged = newBullets != null &&
        !listEquals(newBullets, slide.bullets);
    final notesChanged = newNotes != null && newNotes != slide.notes;
    if (!titleChanged && !bulletsChanged && !notesChanged) return;

    final pending = _pending.putIfAbsent(page, _PendingSlide.new);
    if (titleChanged) pending.title = newTitle;
    if (bulletsChanged) pending.bullets = newBullets;
    if (notesChanged) pending.notes = newNotes;

    _editTimer?.cancel();
    if (!debounce || this.debounce <= Duration.zero) {
      await _flushPending(page);
      return;
    }
    _editTimer = Timer(this.debounce, () {
      unawaited(_flushPending(page));
    });
  }

  List<String> _splitBullets(String text) => text
      .split(RegExp(r'\r?\n'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  Future<void> _flushPending(int page) async {
    final pending = _pending.remove(page);
    if (pending == null || pending.isEmpty) return;
    final path = _activePath;
    if (path == null) return;
    await _enqueue(() async {
      final action = <String, Object?>{'action': 'update_slide', 'slide': page};
      if (pending.title != null) action['title'] = pending.title;
      if (pending.bullets != null) action['bullets'] = pending.bullets;
      if (pending.notes != null) action['notes'] = pending.notes;
      await _runEdit(path, action, page: page);
    });
  }

  /// Flushes any pending debounced edit immediately.
  Future<void> flushPending() async {
    _editTimer?.cancel();
    final pages = _pending.keys.toList();
    for (final page in pages) {
      await _flushPending(page);
    }
  }

  /// Adds a new slide after [after] (default: selected page).
  Future<void> addSlide({int? after}) async {
    final path = _activePath;
    final outline = _outline;
    if (path == null || outline == null) return;
    await flushPending();
    final pos = (after ?? _selectedPage).clamp(1, outline.slideCount);
    await _enqueue(() async {
      try {
        _setBusy(true);
        final json = await _service.writeTempJson(
          <String, Object?>{'action': 'add_slide', 'afterSlide': pos},
          prefix: 'edit',
        );
        final result = await _service.editAction(path, json);
        final fresh = await _service.outline(path);
        _outline = fresh;
        final inserted = result.affectedSlides.isNotEmpty
            ? result.affectedSlides.first
            : pos + 1;
        _renderPaths.removeWhere((k, _) => k > pos);
        _selectedPage = inserted.clamp(1, fresh.slideCount);
        _renderPaths.remove(_selectedPage);
        _error = null;
        await _renderInto(_selectedPage);
        _reportOwnChange(path);
        _notify();
      } on PptException catch (e) {
        _error = e.message;
        _notify();
      } catch (e) {
        _error = '$e';
        _notify();
      } finally {
        _setBusy(false);
      }
    });
  }

  /// Deletes [page] (keeps at least one slide).
  Future<void> deleteSlide(int page) async {
    final path = _activePath;
    final outline = _outline;
    if (path == null || outline == null) return;
    if (outline.slideCount <= 1) {
      _error = '至少保留 1 页';
      _notify();
      return;
    }
    if (page < 1 || page > outline.slideCount) return;
    await flushPending();
    await _enqueue(() async {
      try {
        _setBusy(true);
        final json = await _service.writeTempJson(
          <String, Object?>{'action': 'delete_slide', 'slide': page},
          prefix: 'edit',
        );
        await _service.editAction(path, json);
        final fresh = await _service.outline(path);
        _outline = fresh;
        _renderPaths.removeWhere((k, _) => k >= page);
        _selectedPage = _selectedPage.clamp(1, fresh.slideCount);
        _renderPaths.remove(_selectedPage);
        _error = null;
        await _renderInto(_selectedPage);
        _reportOwnChange(path);
        _notify();
      } on PptException catch (e) {
        _error = e.message;
        _notify();
      } catch (e) {
        _error = '$e';
        _notify();
      } finally {
        _setBusy(false);
      }
    });
  }

  /// Re-reads the outline and re-renders the selected page.
  Future<void> refresh() async {
    final path = _activePath;
    if (path == null) return;
    await _enqueue(() async {
      try {
        _setBusy(true);
        final fresh = await _service.outline(path);
        _outline = fresh;
        _selectedPage = _selectedPage.clamp(1, fresh.slideCount);
        _renderPaths.removeWhere((k, _) => k > fresh.slideCount);
        _renderPaths.remove(_selectedPage);
        await _renderInto(_selectedPage);
        _error = null;
        _notify();
      } on PptException catch (e) {
        _error = e.message;
        _notify();
      } catch (e) {
        _error = '$e';
        _notify();
      } finally {
        _setBusy(false);
      }
    });
  }

  Future<void> _runEdit(
    String path,
    Map<String, Object?> action, {
    required int page,
  }) async {
    try {
      _setBusy(true);
      final json = await _service.writeTempJson(action, prefix: 'edit');
      await _service.editAction(path, json);
      final fresh = await _service.outline(path);
      _outline = fresh;
      _selectedPage = _selectedPage.clamp(1, fresh.slideCount);
      final target = page.clamp(1, fresh.slideCount);
      _renderPaths.remove(target);
      await _renderInto(target);
      _error = null;
      _reportOwnChange(path);
      _notify();
    } on PptException catch (e) {
      _error = e.message;
      _notify();
    } catch (e) {
      _error = '$e';
      _notify();
    } finally {
      _setBusy(false);
    }
  }

  Future<void> _renderInto(int page) async {
    final path = _activePath;
    if (path == null) return;
    final images = await _service.render(path, slides: [page]);
    if (images.isEmpty) return;
    _renderPaths[page] = images.first.path;
  }

  Future<void> _ensurePageRendered(int page) async {
    final path = _activePath;
    if (path == null) return;
    try {
      final images = await _service.render(path, slides: [page]);
      if (images.isEmpty || _activePath != path) return;
      _renderPaths[page] = images.first.path;
      _notify();
    } on PptException catch (e) {
      _error = e.message;
      _notify();
    } catch (_) {
      // Ignore lazy render failures; the page can be retried on selection.
    }
  }

  void _reportOwnChange(String path) {
    _selfReportSuppress++;
    PptWorkBus.instance.reportFilesChanged(path);
  }

  void _onActivity(PptToolActivity a) {
    if (a.tool != 'ppt_edit') return;
    final active = _activePath;
    if (active == null) return;
    final target = a.path;
    if (target != null && target.trim().isNotEmpty) {
      final norm = p.normalize(p.absolute(target.trim()));
      if (norm != active) return;
    }
    if (a.phase == PptActivityPhase.started) {
      _liveActivity = a;
      _error = null;
      _notify();
      return;
    }
    // completed
    _liveActivity = null;
    if (a.ok == true) {
      _error = null;
      _notify();
      unawaited(_refreshAfterTool(a.page));
    } else {
      _error = a.message ?? 'PPT 编辑失败';
      _notify();
    }
  }

  Future<void> _refreshAfterTool(int? page) async {
    await refresh();
    final outline = _outline;
    if (page == null || outline == null) return;
    if (page < 1 || page > outline.slideCount) return;
    if (_renderPaths.containsKey(page) && page == _selectedPage) return;
    await _enqueue(() async {
      try {
        _renderPaths.remove(page);
        await _renderInto(page);
        _notify();
      } catch (_) {
        // refresh() already surfaced any error state.
      }
    });
  }

  void _onFilesChanged(String changedPath) {
    if (_selfReportSuppress > 0) {
      _selfReportSuppress--;
      return;
    }
    final active = _activePath;
    if (active == null || changedPath.trim().isEmpty) return;
    final norm = p.normalize(p.absolute(changedPath.trim()));
    if (norm != active) return;
    _refreshTimer?.cancel();
    _refreshTimer = Timer(const Duration(milliseconds: 200), () {
      unawaited(refresh());
    });
  }

  Future<void> _enqueue(Future<void> Function() task) {
    final next = _serial.then((_) => task());
    _serial = next.catchError((_) {});
    return next;
  }

  void _cancelPending() {
    _editTimer?.cancel();
    _editTimer = null;
    _refreshTimer?.cancel();
    _refreshTimer = null;
    _pending.clear();
  }

  /// Stops listening to the bus and cancels timers; safe to call before
  /// [dispose] (e.g. in tests or when the panel detaches).
  void disposeBus() {
    _activitySub?.cancel();
    _activitySub = null;
    _filesSub?.cancel();
    _filesSub = null;
    _cancelPending();
    _liveActivity = null;
    _selfReportSuppress = 0;
  }

  @override
  void dispose() {
    disposeBus();
    _disposed = true;
    super.dispose();
  }
}

class _PendingSlide {
  String? title;
  List<String>? bullets;
  String? notes;

  bool get isEmpty => title == null && bullets == null && notes == null;
}
