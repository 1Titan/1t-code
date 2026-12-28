import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../application/application.dart';
import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';
import '../sessions/session_drawer.dart';

part 'command_palette_view.dart';

/// 命令面板条目类别。
enum PaletteCategory { builtin, custom, session, model }

const double _paletteMaxWidth = 600;
const double _paletteMinWidth = 560;
const double _paletteWidthRatio = 0.62;
const double _paletteTopRatio = 0.15;
const double _paletteMaxHeightRatio = 0.60;
const double _paletteHeaderHeight = 48;
const double _paletteFooterHeight = 36;
const double _paletteRowHeight = 44;
const double _paletteGroupHeight = 31;
const double _paletteListPadding = 6;
const double _paletteNameWidth = 120;
const double _paletteTagWidth = 56;

class _PaletteEntry {
  const _PaletteEntry({
    required this.label,
    required this.subtitle,
    required this.category,
    required this.icon,
    required this.onRun,
    this.mono = false,
  });

  final String label;
  final String subtitle;
  final PaletteCategory category;
  final IconData icon;
  final VoidCallback onRun;
  final bool mono;

  bool matches(String needle) {
    if (needle.isEmpty) return true;
    final lower = needle.toLowerCase();
    return label.toLowerCase().contains(lower) ||
        subtitle.toLowerCase().contains(lower);
  }
}

/// Ctrl+K 命令面板：内置命令、自定义命令、会话跳转与模型切换的混合搜索。
class CommandPaletteOverlay extends StatefulWidget {
  /// 创建命令面板。
  const CommandPaletteOverlay({
    super.key,
    required this.controller,
    required this.onClose,
  });

  /// 应用控制器。
  final AppController controller;

  /// 关闭面板回调（Esc、点击遮罩或执行条目后调用）。
  final VoidCallback onClose;

  @override
  State<CommandPaletteOverlay> createState() => _CommandPaletteOverlayState();
}

class _CommandPaletteOverlayState extends State<CommandPaletteOverlay> {
  final TextEditingController _queryController = TextEditingController();
  final FocusNode _inputFocus = FocusNode(debugLabel: 'command-palette');
  final ScrollController _scroll = ScrollController();
  final GlobalKey _selectedKey = GlobalKey();
  final List<CustomCommandInfo> _customCommands = [];
  final List<ModelOption> _models = [];
  String _query = '';
  int _highlight = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _inputFocus.addListener(_onFocusChange);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _inputFocus.requestFocus();
    });
    unawaited(_loadDynamic());
  }

  @override
  void dispose() {
    _inputFocus.removeListener(_onFocusChange);
    _queryController.dispose();
    _inputFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (mounted) setState(() {});
  }

  Future<void> _loadDynamic() async {
    final binding = widget.controller.binding;
    if (binding != null) {
      try {
        final commands = await binding.customCommands();
        if (mounted) _customCommands.addAll(commands);
      } on Object {
        // 自定义命令不可用时跳过该分组。
      }
      try {
        final models = await widget.controller.chat.loadModels();
        if (mounted) _models.addAll(models);
      } on Object {
        // 模型列表不可用时跳过该分组。
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _runSlash(String command) async {
    widget.onClose();
    await widget.controller.chat.executeSlashCommand(command);
  }

  Future<void> _openSession(String sessionId) async {
    widget.onClose();
    try {
      await widget.controller.switchSession(sessionId);
    } on Object {
      // 切换失败由 AppController 写入 bootError，由外壳展示。
    }
  }

  Future<void> _selectModel(String modelId) async {
    widget.onClose();
    await widget.controller.chat.setModel(modelId);
  }

  List<_PaletteEntry> _entries(String language) {
    final entries = <_PaletteEntry>[
      for (final command in kBuiltinSlashCommands)
        _PaletteEntry(
          label: '/${command.id}',
          subtitle: tr('gui.cmd.${command.id}'),
          category: PaletteCategory.builtin,
          icon: Icons.terminal,
          mono: true,
          onRun: () => _runSlash('/${command.id}'),
        ),
      for (final command in _customCommands)
        _PaletteEntry(
          label: '/${command.name}',
          subtitle: command.description,
          category: PaletteCategory.custom,
          icon: Icons.extension_outlined,
          mono: true,
          onRun: () => _runSlash('/${command.name}'),
        ),
      for (final session in widget.controller.sessions.items)
        _PaletteEntry(
          label: sessionListTitle(session),
          subtitle:
              '${formatRelativeTime(session.updatedAt, language: language)}'
              '${session.model.trim().isEmpty ? '' : ' · ${session.model}'}',
          category: PaletteCategory.session,
          icon: Icons.forum_outlined,
          onRun: () => _openSession(session.sessionId),
        ),
      for (final model in _models)
        _PaletteEntry(
          label: model.label,
          subtitle: model.id,
          category: PaletteCategory.model,
          icon: Icons.memory,
          onRun: () => _selectModel(model.id),
        ),
    ];
    final needle = _query.trim();
    return entries.where((entry) => entry.matches(needle)).toList();
  }

  void _onQueryChanged(String value) {
    setState(() {
      _query = value;
      _highlight = 0;
    });
  }

  void _onHoverItem(int index) {
    if (_highlight == index || !mounted) return;
    setState(() => _highlight = index);
  }

  void _move(int delta, int count) {
    if (count <= 0) return;
    setState(() {
      _highlight = (_highlight + delta + count) % count;
    });
    _revealSelected();
  }

  void _revealSelected() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _selectedKey.currentContext;
      if (target == null || !mounted) return;
      Scrollable.ensureVisible(
        target,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 120),
        curve: Curves.easeOut,
      );
    });
  }

  void _runHighlighted(List<_PaletteEntry> entries) {
    if (entries.isEmpty) return;
    final index = _highlight.clamp(0, entries.length - 1);
    entries[index].onRun();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      if (event is KeyDownEvent) widget.onClose();
      return KeyEventResult.handled;
    }
    final entries = _entries(uiLanguageOf(context));
    if (key == LogicalKeyboardKey.arrowDown) {
      _move(1, entries.length);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      _move(-1, entries.length);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (event is KeyDownEvent) _runHighlighted(entries);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Stack(
      key: const Key('command-palette-overlay'),
      children: [
        Positioned.fill(
          child: ModalBarrier(
            dismissible: true,
            onDismiss: widget.onClose,
            color: t.overlay,
            semanticsLabel: tr('gui.composer.shortcut.palette'),
          ),
        ),
        Positioned.fill(
          child: SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                t.space4,
                MediaQuery.sizeOf(context).height * _paletteTopRatio,
                t.space4,
                t.space4,
              ),
              child: Align(
                alignment: Alignment.topCenter,
                child: CallbackShortcuts(
                  bindings: {
                    const SingleActivator(LogicalKeyboardKey.escape):
                        widget.onClose,
                  },
                  child: _card(context, t),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
