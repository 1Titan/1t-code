import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../application/application.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';
import '_dialog_common.dart';
import '_dialog_shell.dart';

part '_model_parts.dart';

/// 模型选择弹窗：加载列表、搜索过滤、手动输入与切换失败回显。
class ModelPickerDialog extends StatefulWidget {
  /// 创建模型选择弹窗。
  const ModelPickerDialog({
    super.key,
    required this.loadModels,
    required this.onSelect,
    this.currentModel,
  });

  /// 拉取当前提供方模型列表；失败时抛出异常。
  final Future<List<ModelOption>> Function() loadModels;

  /// 选择模型回调；抛出异常表示切换失败。
  final Future<void> Function(String modelId) onSelect;

  /// 当前生效的模型 id。
  final String? currentModel;

  @override
  State<ModelPickerDialog> createState() => _ModelPickerDialogState();
}

class _ModelPickerDialogState extends State<ModelPickerDialog> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _manualController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  List<ModelOption>? _models;
  bool _loading = true;
  String? _error;
  String _query = '';
  int _highlight = 0;
  bool _selecting = false;
  String? _switchError;
  int _loadToken = 0;

  List<ModelOption> get _visible {
    final needle = _query.trim().toLowerCase();
    final models = _models ?? const <ModelOption>[];
    if (needle.isEmpty) return models;
    return models
        .where(
          (m) =>
              m.id.toLowerCase().contains(needle) ||
              m.label.toLowerCase().contains(needle),
        )
        .toList(growable: false);
  }

  bool get _canUse {
    if (_loading || _selecting) return false;
    final models = _models;
    if (models != null && models.isNotEmpty) return _visible.isNotEmpty;
    if (_error != null || models != null) {
      return _manualController.text.trim().isNotEmpty;
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _manualController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final token = ++_loadToken;
    setState(() {
      _loading = true;
      _error = null;
      _models = null;
    });
    try {
      final models = await widget.loadModels();
      if (!mounted || token != _loadToken) return;
      final index = models.indexWhere((m) => m.id == widget.currentModel);
      setState(() {
        _models = List<ModelOption>.of(models);
        _loading = false;
        _highlight = index < 0 ? 0 : index;
      });
    } on Object catch (error) {
      if (!mounted || token != _loadToken) return;
      setState(() {
        _loading = false;
        _models = null;
        _error = describeDialogError(error);
        _highlight = 0;
      });
    }
  }

  Future<void> _select(String modelId) async {
    if (_selecting) return;
    final id = modelId.trim();
    if (id.isEmpty) return;
    if (id == widget.currentModel) {
      Navigator.of(context).maybePop(false);
      return;
    }
    setState(() {
      _selecting = true;
      _switchError = null;
    });
    try {
      await widget.onSelect(id);
      if (!mounted) return;
      Navigator.of(context).maybePop(true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _selecting = false;
        _switchError = tr(
          'gui.dialog.model.switchFailed',
          vars: {'error': describeDialogError(error)},
        );
      });
    }
  }

  Future<void> _use() async {
    if (!_canUse) return;
    final models = _models;
    if (models != null && models.isNotEmpty) {
      final visible = _visible;
      if (visible.isEmpty) return;
      final index = _highlight.clamp(0, visible.length - 1);
      await _select(visible[index].id);
      return;
    }
    await _select(_manualController.text);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final listMode = _models != null && _models!.isNotEmpty;
    if (listMode &&
        (key == LogicalKeyboardKey.arrowDown ||
            key == LogicalKeyboardKey.arrowUp)) {
      final length = _visible.length;
      if (length == 0) return KeyEventResult.handled;
      final delta = key == LogicalKeyboardKey.arrowDown ? 1 : -1;
      setState(() => _highlight = (_highlight + delta + length) % length);
      return KeyEventResult.handled;
    }
    final isEnter =
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter;
    if (!isEnter || _selecting || _loading) return KeyEventResult.ignored;
    _use();
    return KeyEventResult.handled;
  }

  Widget _currentLine(AppTokens t) {
    final current = widget.currentModel?.trim() ?? '';
    if (current.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: t.space2,
      runSpacing: t.space1,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          current,
          style: TextStyle(
            color: t.text,
            fontSize: t.textCode,
            fontFamily: AppTokens.fontMono.join(','),
          ),
        ),
        StatusBadge(
          label: tr('gui.shared.current'),
          tone: BadgeTone.info,
          icon: Icons.check,
        ),
      ],
    );
  }

  Widget _manualField(AppTokens t) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: TextField(
        key: const Key('model-manual-input'),
        controller: _manualController,
        autofocus: true,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _use(),
        style: TextStyle(color: t.text, fontSize: t.textMd),
        decoration: dialogInputDecoration(
          t,
          hintText: tr('gui.dialog.model.manualPlaceholder'),
          prefixIcon: Icon(Icons.edit_outlined, size: t.iconSm),
        ),
      ),
    );
  }

  Widget _searchField(AppTokens t) {
    return TextField(
      key: const Key('model-search'),
      controller: _searchController,
      autofocus: true,
      onChanged: (value) => setState(() {
        _query = value;
        _highlight = 0;
      }),
      onSubmitted: (_) => _use(),
      style: TextStyle(color: t.text, fontSize: t.textMd),
      decoration: dialogInputDecoration(
        t,
        hintText: tr('gui.dialog.model.search'),
        prefixIcon: Icon(Icons.search, size: t.iconSm, color: t.textMuted),
      ),
    );
  }

  Widget _errorBody(AppTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_switchError != null) ...[
          DialogErrorBanner(message: _switchError!),
          SizedBox(height: t.space3),
        ],
        DialogErrorBanner(
          message: tr(
            'gui.dialog.model.loadError',
            vars: {'error': _error ?? tr('gui.shared.error.unknown')},
          ),
        ),
        SizedBox(height: t.space3),
        Align(
          alignment: Alignment.centerLeft,
          child: AppButton(
            key: const Key('model-retry'),
            label: tr('gui.dialog.common.retry'),
            icon: Icons.refresh,
            variant: AppButtonVariant.secondary,
            onPressed: _load,
          ),
        ),
        SizedBox(height: t.space3),
        _manualField(t),
        SizedBox(height: t.space2),
        _currentLine(t),
      ],
    );
  }

  Widget _emptyBody(AppTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_switchError != null) ...[
          DialogErrorBanner(message: _switchError!),
          SizedBox(height: t.space3),
        ],
        Text(
          tr('gui.dialog.model.empty'),
          style: TextStyle(
            color: t.textMuted,
            fontSize: t.textMd,
            height: t.leadingNormal,
          ),
        ),
        SizedBox(height: t.space3),
        _manualField(t),
        SizedBox(height: t.space2),
        _currentLine(t),
      ],
    );
  }

  List<Widget> _listHeader(AppTokens t) {
    return [
      if (_switchError != null) ...[
        DialogErrorBanner(message: _switchError!),
        SizedBox(height: t.space3),
      ],
      _searchField(t),
      SizedBox(height: t.space2),
    ];
  }

  Widget _emptyHint(AppTokens t) {
    return Text(
      tr('gui.dialog.model.empty'),
      style: TextStyle(
        color: t.textMuted,
        fontSize: t.textMd,
        height: t.leadingNormal,
      ),
    );
  }

  Widget _listBody(AppTokens t) {
    final visible = _visible;
    final header = _listHeader(t);
    if (visible.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [...header, _emptyHint(t)],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ...header,
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 360),
            child: Scrollbar(
              controller: _scrollController,
              thumbVisibility: true,
              child: ListView.separated(
                key: const Key('model-list'),
                controller: _scrollController,
                shrinkWrap: false,
                padding: EdgeInsets.zero,
                itemCount: visible.length,
                separatorBuilder: (_, _) => SizedBox(height: t.space1 / 2),
                itemBuilder: (context, i) {
                  final option = visible[i];
                  return _ModelRow(
                    key: ValueKey('model-option-${option.id}'),
                    option: option,
                    highlighted: i == _highlight,
                    current: option.id == widget.currentModel,
                    enabled: !_selecting,
                    onTap: () => _select(option.id),
                    onFocus: () {
                      if (_highlight != i) setState(() => _highlight = i);
                    },
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _content(AppTokens t) {
    if (_loading) {
      return DialogSkeleton(
        key: const Key('model-skeleton'),
        lines: 6,
        lineHeight: 44,
        gap: 2,
        radius: 10,
      );
    }
    final Widget body;
    if (_error != null) {
      body = _errorBody(t);
    } else if (_models == null || _models!.isEmpty) {
      body = _emptyBody(t);
    } else {
      body = _listBody(t);
    }
    final isList = _models != null && _models!.isNotEmpty && _error == null;
    if (isList) return body;
    return SingleChildScrollView(child: body);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKey,
      child: DialogShell(
        title: tr('gui.dialog.model.title'),
        icon: Icons.memory,
        iconTone: BadgeTone.info,
        maxWidth: 520,
        scrollable: false,
        actions: [
          AppButton(
            key: const Key('model-cancel'),
            label: tr('gui.dialog.common.cancel'),
            variant: AppButtonVariant.secondary,
            onPressed: _selecting
                ? null
                : () => Navigator.of(context).maybePop(false),
          ),
          AppButton(
            key: const Key('model-use'),
            label: tr('gui.dialog.model.useModel'),
            loading: _selecting,
            onPressed: _canUse ? _use : null,
          ),
        ],
        child: _content(t),
      ),
    );
  }
}
