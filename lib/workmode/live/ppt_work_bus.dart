/// Process-wide live bus between the PPT tools (model edits) and the sidebar
/// PPT work panel (user edits). Pure Dart — no Flutter dependency.
library;

import 'dart:async';

enum PptActivityPhase { started, completed }

/// One live activity event emitted while the model runs a PPT tool.
class PptToolActivity {
  const PptToolActivity({
    required this.phase,
    required this.tool,
    this.path,
    this.action = '',
    this.slide,
    this.input = const <String, dynamic>{},
    this.ok,
    this.message,
    this.page,
  });

  final PptActivityPhase phase;

  /// Tool name: `ppt` or `ppt_edit`.
  final String tool;

  /// Target .pptx path (absolute when known).
  final String? path;

  /// Tool action (`update_slide`, `add_slide`, ...).
  final String action;

  /// Requested 1-based slide index, when the tool call names one.
  final int? slide;

  /// Raw tool input (for showing typing / waiting state in the UI).
  final Map<String, dynamic> input;

  /// Result flag, set on [PptActivityPhase.completed].
  final bool? ok;

  /// Human readable result / error message on completion.
  final String? message;

  /// 1-based slide affected by the completed edit, when known.
  final int? page;
}

/// Singleton bus shared by the PPT tools, the sidebar controller and the
/// sidebar UI.
class PptWorkBus {
  PptWorkBus._();

  static final PptWorkBus instance = PptWorkBus._();

  String? _activePath;

  /// Path of the PPT currently opened in the sidebar (null when none).
  String? get activePath => _activePath;

  void setActivePath(String? path) {
    final trimmed = path?.trim();
    _activePath = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  final _activityController =
      StreamController<PptToolActivity>.broadcast(sync: false);
  final _filesChangedController = StreamController<String>.broadcast(sync: false);

  /// Model tool activity stream (started / completed).
  Stream<PptToolActivity> get activity => _activityController.stream;

  /// Emits a .pptx path whenever its content changed (tool edit or sidebar save).
  Stream<String> get filesChanged => _filesChangedController.stream;

  void reportActivity(PptToolActivity a) {
    if (!_activityController.isClosed) _activityController.add(a);
  }

  void reportFilesChanged(String path) {
    final p = path.trim();
    if (p.isEmpty || _filesChangedController.isClosed) return;
    _filesChangedController.add(p);
  }
}
