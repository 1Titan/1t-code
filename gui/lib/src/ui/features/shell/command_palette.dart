import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../application/application.dart';
import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';
import '../sessions/session_drawer.dart';

/// 命令面板条目类别。
enum PaletteCategory { builtin, custom, session, model }

const double _paletteWidth = 640;
const double _paletteHeaderHeight = 52;
const double _paletteFooterHeight = 36;
const double _paletteRowHeight = 44;
const double _paletteGroupHeight = 31;
const double _paletteRowRadius = 10;
const double _paletteListPadding = 6;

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
    }
    if (binding != null) {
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

  String _groupKey(PaletteCategory category) => switch (category) {
    PaletteCategory.builtin => 'gui.palette.group.builtin',
    PaletteCategory.custom => 'gui.palette.group.custom',
    PaletteCategory.session => 'gui.palette.group.sessions',
    PaletteCategory.model => 'gui.palette.group.models',
  };

  String _categoryKey(PaletteCategory category) => switch (category) {
    PaletteCategory.builtin => 'gui.slash.source.builtin',
    PaletteCategory.custom => 'gui.slash.source.custom',
    PaletteCategory.session => 'gui.shell.sessions',
    PaletteCategory.model => 'gui.dialog.model.title',
  };

  Widget _groupHeader(AppTokens t, PaletteCategory category) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _paletteGroupHeight),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            tr(_groupKey(category)),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.textMuted,
              fontSize: t.textMeta,
              fontWeight: t.weightSemibold,
              height: 1.4,
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(
    AppTokens t,
    _PaletteEntry entry,
    int index,
    bool selected, {
    required VoidCallback onHover,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: MouseRegion(
        onEnter: (_) => onHover(),
        child: FocusableAction(
          key: Key('palette-item-$index'),
          semanticLabel: '${entry.label} ${entry.subtitle}'.trim(),
          selected: selected,
          borderRadius: BorderRadius.circular(_paletteRowRadius),
          onTap: entry.onRun,
          child: Container(
            key: selected ? _selectedKey : null,
            constraints: const BoxConstraints(minHeight: _paletteRowHeight),
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: selected
                  ? t.primarySubtle
                  : t.surfaceRaised.withValues(alpha: 0),
              borderRadius: BorderRadius.circular(_paletteRowRadius),
            ),
            child: Stack(
              children: [
                if (selected)
                  Positioned(
                    left: 0,
                    top: 8,
                    bottom: 8,
                    child: Container(
                      width: 3,
                      decoration: BoxDecoration(
                        color: t.primary,
                        borderRadius: BorderRadius.circular(t.radiusFull),
                      ),
                    ),
                  ),
                Padding(
                  padding: EdgeInsets.only(left: selected ? 8 : 0),
                  child: _itemContent(t, entry, selected),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _itemContent(AppTokens t, _PaletteEntry entry, bool selected) {
    final labelStyle = TextStyle(
      color: t.text,
      fontSize: entry.mono ? t.textCode : t.textBody,
      fontWeight: entry.mono ? t.weightSemibold : t.weightMedium,
      fontFamily: entry.mono ? AppTokens.fontMono.first : null,
      fontFamilyFallback: entry.mono ? AppTokens.fontMono.sublist(1) : null,
      height: 1.4,
    );
    return Row(
      children: [
        Icon(entry.icon, size: 16, color: t.textMuted),
        const SizedBox(width: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 190),
          child: Text(
            entry.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: labelStyle,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            entry.subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.textMuted,
              fontSize: t.textMeta,
              height: 1.4,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          selected ? '↵' : tr(_categoryKey(entry.category)),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: t.textMuted,
            fontSize: t.textMeta,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  Widget _field(AppTokens t) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _paletteHeaderHeight),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: t.space4, vertical: 6),
        child: Row(
          children: [
            Icon(Icons.search, size: 18, color: t.textMuted),
            SizedBox(width: t.space2 + 2),
            Expanded(
              child: Focus(
                onKeyEvent: _onKey,
                child: TextField(
                  key: const Key('command-palette-input'),
                  controller: _queryController,
                  focusNode: _inputFocus,
                  autofocus: true,
                  onChanged: _onQueryChanged,
                  onSubmitted: (_) =>
                      _runHighlighted(_entries(uiLanguageOf(context))),
                  style: TextStyle(
                    color: t.text,
                    fontSize: t.textBody,
                    height: t.lineHeightMd / t.textBody,
                  ),
                  decoration: InputDecoration.collapsed(
                    hintText: tr('gui.palette.search'),
                    hintStyle: TextStyle(
                      color: t.textMuted,
                      fontSize: t.textBody,
                      height: t.lineHeightMd / t.textBody,
                    ),
                  ),
                ),
              ),
            ),
            if (_loading)
              Padding(
                padding: EdgeInsets.only(left: t.space2),
                child: SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: t.primary,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _listItems(
    AppTokens t,
    List<_PaletteEntry> entries,
    int highlight,
  ) {
    final items = <Widget>[];
    var entryIndex = 0;
    for (final category in PaletteCategory.values) {
      final group = entries
          .where((entry) => entry.category == category)
          .toList(growable: false);
      if (group.isEmpty) continue;
      items.add(_groupHeader(t, category));
      for (final entry in group) {
        final index = entryIndex++;
        items.add(
          _item(
            t,
            entry,
            index,
            index == highlight,
            onHover: () {
              if (_highlight != index && mounted) {
                setState(() => _highlight = index);
              }
            },
          ),
        );
      }
    }
    return items;
  }

  Widget _list(
    BuildContext context,
    AppTokens t,
    List<_PaletteEntry> entries,
    int highlight,
    double maxListHeight,
  ) {
    if (entries.isEmpty) {
      return SizedBox(
        height: 120,
        child: Center(
          child: Text(
            tr('gui.slash.empty'),
            textAlign: TextAlign.center,
            style: TextStyle(color: t.textMuted, fontSize: t.textBody),
          ),
        ),
      );
    }
    final listHeight = _quantizedHeight(entries, maxListHeight);
    return SizedBox(
      height: listHeight,
      child: Scrollbar(
        controller: _scroll,
        thumbVisibility: entries.length > 6,
        child: ListView(
          controller: _scroll,
          padding: const EdgeInsets.symmetric(vertical: _paletteListPadding),
          children: _listItems(t, entries, highlight),
        ),
      ),
    );
  }

  double _contentHeight(List<_PaletteEntry> entries) {
    var height = _paletteListPadding * 2;
    for (final category in PaletteCategory.values) {
      final count = entries.where((entry) => entry.category == category).length;
      if (count == 0) continue;
      height += _paletteGroupHeight;
      height += count * (_paletteRowHeight + 2);
    }
    return height;
  }

  /// 将列表视口高度对齐到整行边界，避免默认视图出现半行裁切。
  double _quantizedHeight(List<_PaletteEntry> entries, double maxHeight) {
    final total = _contentHeight(entries);
    if (total <= maxHeight) return total;
    // 溢出时以顶部内边距起算，让视口恰好在下一行之前结束。
    var used = _paletteListPadding;
    for (final category in PaletteCategory.values) {
      final count = entries.where((entry) => entry.category == category).length;
      if (count == 0) continue;
      if (used + _paletteGroupHeight > maxHeight) return used;
      used += _paletteGroupHeight;
      for (var i = 0; i < count; i++) {
        final row = _paletteRowHeight + 2;
        if (used + row > maxHeight) return used;
        used += row;
      }
    }
    return used < 88 ? maxHeight : used;
  }

  Widget _footer(AppTokens t, int count) {
    final hintStyle = TextStyle(
      color: t.textMuted,
      fontSize: t.textMeta,
      height: 1.4,
    );
    return Container(
      constraints: const BoxConstraints(minHeight: _paletteFooterHeight),
      padding: EdgeInsets.symmetric(horizontal: t.space4, vertical: 4),
      decoration: BoxDecoration(
        color: t.canvas,
        border: Border(top: BorderSide(color: t.borderSubtle)),
      ),
      child: Row(
        children: [
          if (count > 0)
            Text(
              '$count',
              key: const Key('palette-result-count'),
              style: hintStyle,
            )
          else
            const SizedBox.shrink(),
          const Spacer(),
          Text(tr('gui.palette.hint.navigate'), style: hintStyle),
          SizedBox(width: t.space3),
          Text(tr('gui.palette.hint.run'), style: hintStyle),
          SizedBox(width: t.space3),
          Text(tr('gui.palette.hint.close'), style: hintStyle),
        ],
      ),
    );
  }

  Widget _card(BuildContext context, AppTokens t) {
    final language = uiLanguageOf(context);
    final entries = _entries(language);
    final highlight = entries.isEmpty
        ? 0
        : _highlight.clamp(0, entries.length - 1);
    final screen = MediaQuery.sizeOf(context);
    final maxPanelHeight = screen.height * 0.72;
    final maxListHeight =
        (maxPanelHeight - _paletteHeaderHeight - _paletteFooterHeight - 1)
            .clamp(88.0, double.infinity);
    return Semantics(
      container: true,
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: tr('gui.composer.shortcut.palette'),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: _paletteWidth,
          maxHeight: maxPanelHeight,
        ),
        child: DecoratedBox(
          key: const Key('command-palette'),
          decoration: BoxDecoration(
            color: t.surfaceRaised,
            borderRadius: BorderRadius.circular(t.radiusLg),
            border: Border.all(color: t.borderSubtle),
            boxShadow: [t.shadowLg],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(t.radiusLg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _field(t),
                Divider(height: 1, thickness: 1, color: t.borderSubtle),
                Flexible(
                  child: _list(context, t, entries, highlight, maxListHeight),
                ),
                _footer(t, entries.length),
              ],
            ),
          ),
        ),
      ),
    );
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
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: EdgeInsets.all(t.space6),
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
