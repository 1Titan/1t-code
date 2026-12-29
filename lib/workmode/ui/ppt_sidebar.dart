import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../theme/workbench_theme.dart' show themeColors;
import '../live/ppt_work_bus.dart' show PptActivityPhase, PptToolActivity;
import '../live/ppt_work_controller.dart';
import '../ppt/ppt_models.dart';

part 'ppt_sidebar_dialog.dart';
part 'ppt_sidebar_fields.dart';
part 'ppt_sidebar_parts.dart';
part 'ppt_sidebar_status.dart';

/// In-memory list of recently opened presentations (newest first).
final List<String> _pptRecentPaths = <String>[];

/// A dedicated PPT work sidebar: shows the open presentation's slides,
/// editable text and a rendered preview. Model edits reported through
/// [PptWorkController.liveActivity] appear live, like a person typing.
class PptWorkSidebar extends StatefulWidget {
  const PptWorkSidebar({super.key, required this.controller, this.width});

  final PptWorkController controller;
  final double? width;

  @override
  State<PptWorkSidebar> createState() => _PptWorkSidebarState();
}

class _PptWorkSidebarState extends State<PptWorkSidebar> {
  final _title = TextEditingController();
  final _bullets = TextEditingController();
  final _notes = TextEditingController();
  final _titleFocus = FocusNode(debugLabel: 'ppt-title');
  final _bulletsFocus = FocusNode(debugLabel: 'ppt-bullets');
  final _notesFocus = FocusNode(debugLabel: 'ppt-notes');
  Timer? _typingTimer;
  bool _typing = false;
  String _pageKey = '';
  String _renderStamp = '';
  bool _hadRender = false;

  PptWorkController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _c.addListener(_onControllerChanged);
    for (final f in [_titleFocus, _bulletsFocus, _notesFocus]) {
      f.addListener(_onFocusChanged);
    }
    _syncEditors();
    _refreshRenderCache();
  }

  @override
  void didUpdateWidget(PptWorkSidebar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _pageKey = '';
      _syncEditors();
      _refreshRenderCache();
    }
  }

  @override
  void dispose() {
    _c.removeListener(_onControllerChanged);
    _typingTimer?.cancel();
    for (final f in [_titleFocus, _bulletsFocus, _notesFocus]) {
      f.removeListener(_onFocusChanged);
      f.dispose();
    }
    _title.dispose();
    _bullets.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _onFocusChanged() {
    _syncEditors();
    if (mounted) setState(() {});
  }

  void _onControllerChanged() {
    _syncEditors();
    _refreshRenderCache();
  }

  PptSlide? _slideFor(PptOutline? outline, int page) {
    if (outline == null) return null;
    for (final s in outline.slides) {
      if (s.index == page) return s;
    }
    return null;
  }

  /// Mirrors the controller outline into the text fields without ever
  /// overwriting text the user is typing into (or has just typed).
  void _syncEditors() {
    final outline = _c.outline;
    final page = _c.selectedPage;
    final key = outline == null ? '' : '${outline.path}#$page';
    final slide = _slideFor(outline, page);
    final title = slide?.title ?? '';
    final bullets = slide?.bullets.join('\n') ?? '';
    final notes = slide?.notes ?? '';
    if (key != _pageKey) {
      _pageKey = key;
      _setAll(title, bullets, notes);
      return;
    }
    if (slide == null || _typing || _c.busy || _c.error != null) return;
    if (!_titleFocus.hasFocus && _title.text != title) _title.text = title;
    if (!_bulletsFocus.hasFocus && _bullets.text != bullets) {
      _bullets.text = bullets;
    }
    if (!_notesFocus.hasFocus && _notes.text != notes) _notes.text = notes;
  }

  void _setAll(String title, String bullets, String notes) {
    if (_title.text != title) _title.text = title;
    if (_bullets.text != bullets) _bullets.text = bullets;
    if (_notes.text != notes) _notes.text = notes;
  }

  /// Evicts the cached preview image when the rendered PNG on disk changed,
  /// so re-renders of the same path show up immediately.
  void _refreshRenderCache() {
    final path = _c.renderPaths[_c.selectedPage];
    if (path == null) {
      _renderStamp = '';
      _hadRender = false;
      return;
    }
    String stamp;
    try {
      final st = File(path).statSync();
      stamp = '$path|${st.modified.microsecondsSinceEpoch}|${st.size}';
    } on FileSystemException {
      stamp = path;
    }
    if (stamp == _renderStamp) return;
    _renderStamp = stamp;
    if (_hadRender) FileImage(File(path)).evict().ignore();
    _hadRender = true;
  }

  void _onFieldChanged() {
    if (_c.outline == null) return;
    _typing = true;
    _typingTimer?.cancel();
    _typingTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      setState(() => _typing = false);
      _syncEditors();
    });
    _c
        .updateSlide(
          _c.selectedPage,
          title: _title.text,
          bulletsText: _bullets.text,
          notesText: _notes.text,
        )
        .ignore();
    if (mounted) setState(() {});
  }

  void _rememberRecent(String path) {
    _pptRecentPaths.remove(path);
    _pptRecentPaths.insert(0, path);
    if (_pptRecentPaths.length > 5) _pptRecentPaths.removeLast();
  }

  Future<void> _openFromDialog() async {
    if (_c.busy) return;
    final path = await showDialog<String>(
      context: context,
      builder: (_) => _PptOpenDialog(recent: List.of(_pptRecentPaths)),
    );
    final trimmed = path?.trim() ?? '';
    if (trimmed.isEmpty) return;
    _rememberRecent(trimmed);
    _c.open(trimmed).ignore();
  }

  void _newPresentation() {
    if (_c.busy) return;
    _c.createNew().ignore();
  }

  void _closePresentation() {
    if (_c.busy) return;
    _c.close().ignore();
  }

  void _refresh() {
    if (_c.busy) return;
    _c.refresh().ignore();
  }

  void _addSlide() {
    if (_c.busy) return;
    _c.addSlide().ignore();
  }

  void _deleteSlide() {
    if (_c.busy) return;
    _c.deleteSlide(_c.selectedPage).ignore();
  }

  void _selectPage(int page) {
    if (_c.busy) return;
    _c.selectPage(page);
  }

  bool _editingSlide(PptToolActivity? a, int page) {
    if (a == null || a.phase != PptActivityPhase.started) return false;
    if (a.action.isNotEmpty &&
        a.action != 'update_slide' &&
        a.action != 'set_title') {
      return false;
    }
    return a.slide == null || a.slide == page;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final panel = Container(
          color: AppColors.background,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _PptHeader(
                fileName: _c.outline?.path == null
                    ? null
                    : _pptBaseName(_c.outline!.path),
                isOpen: _c.isOpen,
                busy: _c.busy,
                onNew: _newPresentation,
                onOpen: _openFromDialog,
                onRefresh: _refresh,
                onClose: _closePresentation,
              ),
              Expanded(
                child: _c.isOpen && _c.outline != null
                    ? _buildOpen(context, _c.outline!)
                    : _buildEmpty(context),
              ),
            ],
          ),
        );
        return widget.width == null
            ? panel
            : SizedBox(width: widget.width, child: panel);
      },
    );
  }

  Widget _buildEmpty(BuildContext context) {
    return _PptEmptyState(
      busy: _c.busy,
      error: _c.error,
      onNew: _newPresentation,
      onOpen: _openFromDialog,
    );
  }

  Widget _buildOpen(BuildContext context, PptOutline outline) {
    final page = _c.selectedPage;
    final activity = _c.liveActivity;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PptLiveBar(activity: activity, page: page),
        _PptPageStrip(
          count: outline.slideCount,
          selected: page,
          busy: _c.busy,
          onSelect: _selectPage,
          onAdd: _addSlide,
          onDelete: _deleteSlide,
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: _buildEditorBody(page, activity),
          ),
        ),
        _PptStatusRow(
          error: _c.error,
          saving: _typing || _c.busy,
          onRetry: _refresh,
        ),
        const _PptHintFooter(),
      ],
    );
  }

  Widget _buildEditorBody(int page, PptToolActivity? activity) {
    final live = _editingSlide(activity, page);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _fieldSlot(
          focus: _titleFocus,
          controller: _title,
          label: _pptLabelTitle,
          hint: '输入标题',
          liveText: live ? _pptInputText(activity, const ['title']) : null,
        ),
        const SizedBox(height: 8),
        _fieldSlot(
          focus: _bulletsFocus,
          controller: _bullets,
          label: _pptLabelBullets,
          hint: '每行一条要点',
          liveText: live ? _pptInputBullets(activity) : null,
          multiline: true,
        ),
        const SizedBox(height: 8),
        _fieldSlot(
          focus: _notesFocus,
          controller: _notes,
          label: _pptLabelNotes,
          hint: '演讲者备注',
          liveText: live ? _pptInputText(activity, const ['notes']) : null,
          multiline: true,
        ),
        const SizedBox(height: 12),
        _PptPreview(
          path: _c.renderPaths[page],
          stamp: _renderStamp,
          updating:
              activity != null &&
              activity.phase == PptActivityPhase.started,
        ),
      ],
    );
  }

  Widget _fieldSlot({
    required FocusNode focus,
    required TextEditingController controller,
    required String label,
    required String hint,
    required String? liveText,
    bool multiline = false,
  }) {
    final showPreview =
        !focus.hasFocus &&
        liveText != null &&
        liveText.isNotEmpty &&
        liveText != controller.text;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      child: showPreview
          ? _PptTypingField(
              key: ValueKey('typing-$label'),
              label: label,
              text: liveText,
            )
          : KeyedSubtree(
              key: ValueKey('field-$label'),
              child: _PptTextField(
                label: label,
                controller: controller,
                focusNode: focus,
                hint: hint,
                multiline: multiline,
                onChanged: _onFieldChanged,
              ),
            ),
    );
  }
}

String _pptBaseName(String path) {
  final normalized = path.replaceAll('\\', '/');
  final i = normalized.lastIndexOf('/');
  return i < 0 ? normalized : normalized.substring(i + 1);
}
