import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../application/application.dart';
import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';
import 'slash_palette.dart';
import 'thinking_selector.dart';

part '_composer_views.dart';
part '_composer_widgets.dart';

/// 聊天页底部输入区：多行输入、斜杠命令面板、思考强度、发送/停止与内联错误。
///
/// 数据全部来自传入的 [ChatController]（`isRunning`、`lastCommandError`、
/// `thinkingLevel`）；停止调用 `chat.cancel()`，错误关闭调用
/// `chat.clearCommandError()`。
class ComposerBar extends StatefulWidget {
  /// 创建输入区。
  const ComposerBar({
    super.key,
    required this.chat,
    this.disabled = false,
    this.onOpenPalette,
    this.onDismissError,
    this.textController,
  });

  /// 对话控制器：提供运行态、错误、思考挡位并接收提交/停止/切换动作。
  final ChatController chat;

  /// 可选外部文本控制器；外壳可借此回填示例提示词。
  final TextEditingController? textController;

  /// 禁用态（未配置）：输入框与按钮灰化，不弹出斜杠面板。
  final bool disabled;

  /// Ctrl+K 回调：由外壳打开全局命令面板；为空时本地填入 `/` 打开斜杠面板。
  final VoidCallback? onOpenPalette;

  /// 关闭内联错误时的附加回调；内部始终清除控制器错误。
  final VoidCallback? onDismissError;

  @override
  State<ComposerBar> createState() => _ComposerBarState();
}

class _ComposerBarState extends State<ComposerBar> {
  late final TextEditingController _controller;
  late final bool _ownsController;
  final FocusNode _focusNode = FocusNode(debugLabel: 'composer-input');
  String? _query;
  String? _dismissedQuery;
  int _highlight = 0;
  String? _lastCommandName;
  List<CustomCommandInfo> _customCommands = const [];

  @override
  void initState() {
    super.initState();
    _ownsController = widget.textController == null;
    _controller = widget.textController ?? TextEditingController();
    _controller.addListener(_onTextChanged);
    _focusNode.addListener(_onFocusChanged);
    _loadCustomCommands();
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  void _setHighlight(int value) {
    if (_highlight != value) setState(() => _highlight = value);
  }

  @override
  void didUpdateWidget(covariant ComposerBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.chat, widget.chat)) {
      _customCommands = const [];
      _loadCustomCommands();
    }
  }

  void _loadCustomCommands() {
    if (!widget.chat.isAttached) return;
    unawaited(_refreshCustomCommands());
  }

  Future<void> _refreshCustomCommands() async {
    final commands = await widget.chat.loadCustomCommands();
    if (!mounted) return;
    if (_sameCommands(_customCommands, commands)) return;
    setState(() => _customCommands = commands);
  }

  bool _sameCommands(List<CustomCommandInfo> a, List<CustomCommandInfo> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].name != b[i].name ||
          a[i].description != b[i].description ||
          a[i].isSkill != b[i].isSkill) {
        return false;
      }
    }
    return true;
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _focusNode.removeListener(_onFocusChanged);
    if (_ownsController) _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    if (!mounted) return;
    final next = _slashQuery();
    if (next != null) _loadCustomCommands();
    setState(() {
      if (next != _query) {
        _query = next;
        _dismissedQuery = null;
        _highlight = 0;
      }
    });
  }

  bool get _canSend => _controller.text.trim().isNotEmpty;

  bool _isComposing(TextEditingValue value) => value.composing.isValid;

  String? _slashQuery() {
    if (widget.disabled) return null;
    final text = _controller.text;
    if (!text.startsWith('/') || text.contains(RegExp(r'\s'))) return null;
    return text;
  }

  List<SlashPaletteItem>? _visibleItems() {
    final query = _query;
    if (query == null || query == _dismissedQuery || widget.disabled) {
      return null;
    }
    return buildSlashItems(query, custom: _customCommands);
  }

  void _setText(String text) {
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _restoreDraft(String text) {
    if (_controller.text.isNotEmpty) return;
    _setText(text);
    final query = _query;
    if (query != null) setState(() => _dismissedQuery = query);
  }

  void _insertNewline() {
    final value = _controller.value;
    final text = value.text;
    final selection = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: text.length);
    final next = text.replaceRange(selection.start, selection.end, '\n');
    _controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: selection.start + 1),
    );
  }

  void _dismissPalette() {
    setState(() => _dismissedQuery = _query);
  }

  void _moveHighlight(int delta, int count) {
    if (count <= 0) return;
    final current = _highlight.clamp(0, count - 1);
    setState(() => _highlight = (current + delta + count) % count);
  }

  void _confirmHighlighted(List<SlashPaletteItem> items) {
    if (items.isEmpty) return;
    final index = _highlight.clamp(0, items.length - 1);
    _selectItem(items[index]);
  }

  void _selectItem(SlashPaletteItem item) {
    _setText(item.input);
    _focusNode.requestFocus();
    if (!item.needsArg) _submit();
  }

  void _openPaletteShortcut() {
    final callback = widget.onOpenPalette;
    if (callback != null) {
      callback();
      return;
    }
    _setText('/');
    _focusNode.requestFocus();
  }

  /// 工具栏「＋ /」触发：直接填入 `/` 打开斜杠面板并聚焦输入框。
  void _openSlashPalette() {
    if (!_controller.text.startsWith('/')) _setText('/');
    _focusNode.requestFocus();
  }

  void _cancel() {
    widget.chat.cancel();
    _focusNode.requestFocus();
  }

  void _dismissError() {
    widget.onDismissError?.call();
    widget.chat.clearCommandError();
  }

  void _onThinkingSelected(ThinkingOption option) {
    widget.chat.setThinkingLevel(option);
  }

  Future<void> _submit() async {
    if (widget.disabled || widget.chat.isRunning) return;
    final value = _controller.value;
    if (_isComposing(value)) return;
    final text = value.text.trim();
    if (text.isEmpty) return;
    _lastCommandName = _commandName(text);
    _controller.clear();
    final future = text.startsWith('/')
        ? _runSlashCommand(text)
        : widget.chat.submit(text);
    await future;
    if (!mounted) return;
    if (widget.chat.lastCommandError != null) _restoreDraft(text);
  }

  Future<void> _runSlashCommand(String text) async {
    final name = _commandName(text).toLowerCase();
    if (findSlashCommand(name) != null) {
      await widget.chat.executeSlashCommand(text);
      return;
    }
    final ran = await widget.chat.runCustomCommand(text);
    if (!ran) await widget.chat.executeSlashCommand(text);
  }

  String _commandName(String text) {
    final body = text.startsWith('/') ? text.substring(1) : text;
    return body.trim().split(RegExp(r'\s')).first;
  }

  String _resolveError(String raw) {
    if (!raw.startsWith('gui.')) return raw;
    if (raw == 'gui.composer.error.unknownCommand') {
      return tr(raw, vars: {'name': _lastCommandName ?? ''});
    }
    return tr(raw);
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (widget.disabled) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    final key = event.logicalKey;
    final ctrl = keyboard.isControlPressed || keyboard.isMetaPressed;
    if (event is KeyDownEvent && ctrl && key == LogicalKeyboardKey.keyK) {
      _openPaletteShortcut();
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent && ctrl && key == LogicalKeyboardKey.keyL) {
      _controller.clear();
      return KeyEventResult.handled;
    }
    final paletteOpen = _visibleItems() != null;
    if (_isComposing(_controller.value)) {
      return _dismissOnEscape(paletteOpen, event, key);
    }
    if (paletteOpen) {
      final paletteResult = _handlePaletteKey(event, key);
      if (paletteResult != KeyEventResult.ignored) return paletteResult;
    }
    return _handleSubmitKey(event, key, keyboard.isShiftPressed, ctrl);
  }

  KeyEventResult _dismissOnEscape(
    bool paletteOpen,
    KeyEvent event,
    LogicalKeyboardKey key,
  ) {
    if (!paletteOpen || event is! KeyDownEvent) return KeyEventResult.ignored;
    if (key != LogicalKeyboardKey.escape) return KeyEventResult.ignored;
    _dismissPalette();
    return KeyEventResult.handled;
  }

  KeyEventResult _handlePaletteKey(KeyEvent event, LogicalKeyboardKey key) {
    final items = _visibleItems() ?? const <SlashPaletteItem>[];
    if (key == LogicalKeyboardKey.escape && event is KeyDownEvent) {
      _dismissPalette();
      return KeyEventResult.handled;
    }
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      _moveHighlight(1, items.length);
      return items.isEmpty ? KeyEventResult.ignored : KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      _moveHighlight(-1, items.length);
      return items.isEmpty ? KeyEventResult.ignored : KeyEventResult.handled;
    }
    if (items.isEmpty) return KeyEventResult.ignored;
    final shift = HardwareKeyboard.instance.isShiftPressed;
    final enter =
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter;
    if (enter && !shift) {
      _confirmHighlighted(items);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.tab && !shift) {
      _confirmHighlighted(items);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  KeyEventResult _handleSubmitKey(
    KeyEvent event,
    LogicalKeyboardKey key,
    bool shift,
    bool ctrl,
  ) {
    final enter =
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter;
    if (!enter) return KeyEventResult.ignored;
    if (shift && !ctrl) {
      if (event is KeyDownEvent) _insertNewline();
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent) _submit();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.chat,
      builder: (context, _) => _buildSurface(context),
    );
  }
}
