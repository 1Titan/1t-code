part of 'command_palette.dart';

extension _PaletteView on _CommandPaletteOverlayState {
  String _groupKey(PaletteCategory category) => switch (category) {
    PaletteCategory.builtin => 'gui.palette.group.builtin',
    PaletteCategory.custom => 'gui.palette.group.custom',
    PaletteCategory.session => 'gui.palette.group.sessions',
    PaletteCategory.model => 'gui.palette.group.models',
  };

  /// 右侧来源标签：仅自定义命令显示，内置命令不显示标签。
  String? _tagLabel(PaletteCategory category) =>
      category == PaletteCategory.custom ? tr('gui.slash.source.custom') : null;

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
              fontSize: t.textMicro,
              fontWeight: t.weightMedium,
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
    return MouseRegion(
      onEnter: (_) => onHover(),
      child: FocusableAction(
        key: Key('palette-item-$index'),
        semanticLabel: '${entry.label} ${entry.subtitle}'.trim(),
        selected: selected,
        borderRadius: BorderRadius.circular(t.radiusSm),
        onTap: entry.onRun,
        child: Container(
          key: selected ? _selectedKey : null,
          constraints: const BoxConstraints(minHeight: _paletteRowHeight),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: selected ? t.rowSelected : t.transparent,
            borderRadius: BorderRadius.circular(t.radiusSm),
          ),
          child: Stack(
            children: [
              if (selected)
                Positioned(
                  left: 0,
                  top: 8,
                  bottom: 8,
                  child: Container(
                    width: 2,
                    decoration: BoxDecoration(
                      color: t.primary,
                      borderRadius: BorderRadius.circular(t.radiusFull),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 12, 0),
                child: _itemContent(t, entry),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _entryLabel(AppTokens t, _PaletteEntry entry) {
    if (!entry.mono) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(entry.icon, size: t.iconSm, color: t.textMuted),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: Text(
              entry.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.text,
                fontSize: t.textBody,
                fontWeight: t.weightMedium,
                height: 1.4,
              ),
            ),
          ),
        ],
      );
    }
    return SizedBox(
      width: _paletteNameWidth,
      child: Text(
        entry.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: t.text,
          fontSize: t.textCode,
          fontWeight: t.weightSemibold,
          fontFamily: AppTokens.fontMono.first,
          fontFamilyFallback: AppTokens.fallbackMono,
          height: 1.4,
        ),
      ),
    );
  }

  Widget _tagCell(AppTokens t, String? tag) {
    return SizedBox(
      width: _paletteTagWidth,
      child: tag == null
          ? null
          : Align(
              alignment: Alignment.centerRight,
              child: Text(
                tag,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: t.textMicro,
                  height: 1.4,
                ),
              ),
            ),
    );
  }

  Widget _itemContent(AppTokens t, _PaletteEntry entry) {
    return Row(
      children: [
        _entryLabel(t, entry),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            entry.subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.textMuted,
              fontSize: t.textSm,
              height: 1.4,
            ),
          ),
        ),
        const SizedBox(width: 8),
        _tagCell(t, _tagLabel(entry.category)),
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
            SizedBox(width: t.space3),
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
                    height: t.lineHeightBody / t.textBody,
                  ),
                  decoration: InputDecoration.collapsed(
                    hintText: tr('gui.palette.search'),
                    hintStyle: TextStyle(
                      color: t.textMuted,
                      fontSize: t.textBody,
                      height: t.lineHeightBody / t.textBody,
                    ),
                  ),
                ),
              ),
            ),
            if (_loading) _fieldSpinner(t),
          ],
        ),
      ),
    );
  }

  Widget _fieldSpinner(AppTokens t) {
    return Padding(
      padding: EdgeInsets.only(left: t.space2),
      child: SizedBox(
        width: 14,
        height: 14,
        child: CircularProgressIndicator(strokeWidth: 2, color: t.primary),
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
            onHover: () => _onHoverItem(index),
          ),
        );
      }
    }
    return items;
  }

  Widget _list(
    AppTokens t,
    List<_PaletteEntry> entries,
    int highlight,
    double maxListHeight,
  ) {
    if (entries.isEmpty) {
      return SizedBox(
        height: 120,
        child: Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: t.space4),
            child: Text(
              tr('gui.slash.empty'),
              textAlign: TextAlign.center,
              style: TextStyle(color: t.textMuted, fontSize: t.textSm),
            ),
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
          padding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: _paletteListPadding,
          ),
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
      height += count * _paletteRowHeight;
    }
    return height;
  }

  /// 将列表视口高度对齐到整行边界，避免默认视图出现半行裁切。
  double _quantizedHeight(List<_PaletteEntry> entries, double maxHeight) {
    final total = _contentHeight(entries);
    if (total <= maxHeight) return total;
    var used = _paletteListPadding;
    for (final category in PaletteCategory.values) {
      final count = entries.where((entry) => entry.category == category).length;
      if (count == 0) continue;
      if (used + _paletteGroupHeight > maxHeight) return used;
      used += _paletteGroupHeight;
      for (var i = 0; i < count; i++) {
        if (used + _paletteRowHeight > maxHeight) return used;
        used += _paletteRowHeight;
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
    final hints = [
      tr('gui.palette.hint.navigate'),
      tr('gui.palette.hint.run'),
      tr('gui.palette.hint.close'),
    ].join(' · ');
    return Container(
      constraints: const BoxConstraints(minHeight: _paletteFooterHeight),
      padding: EdgeInsets.symmetric(horizontal: t.space4, vertical: 4),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: t.borderHairline)),
      ),
      child: Row(
        children: [
          if (count > 0)
            Text(
              '$count',
              key: const Key('palette-result-count'),
              style: hintStyle.copyWith(
                fontFeatures: AppTokens.tabularFeatures,
              ),
            ),
          SizedBox(width: t.space3),
          Expanded(
            child: Text(
              hints,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: hintStyle,
            ),
          ),
        ],
      ),
    );
  }

  ({double width, double height, double listHeight}) _panelMetrics(
    Size screen,
  ) {
    final width = (screen.width * _paletteWidthRatio).clamp(
      _paletteMinWidth,
      _paletteMaxWidth,
    );
    final panelWidth = width > screen.width - 32 ? screen.width - 32 : width;
    final height = screen.height * _paletteMaxHeightRatio;
    final listHeight =
        (height - _paletteHeaderHeight - _paletteFooterHeight - 1).clamp(
          88.0,
          double.infinity,
        );
    return (width: panelWidth, height: height, listHeight: listHeight);
  }

  Widget _card(BuildContext context, AppTokens t) {
    final entries = _entries(uiLanguageOf(context));
    final highlight = entries.isEmpty
        ? 0
        : _highlight.clamp(0, entries.length - 1);
    final metrics = _panelMetrics(MediaQuery.sizeOf(context));
    return Semantics(
      container: true,
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: tr('gui.composer.shortcut.palette'),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: metrics.width,
          maxHeight: metrics.height,
        ),
        child: DecoratedBox(
          key: const Key('command-palette'),
          decoration: BoxDecoration(
            color: t.surfaceRaised,
            borderRadius: BorderRadius.circular(t.radiusLg),
            border: Border.all(color: t.borderOverlay),
            boxShadow: [t.shadowLg],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(t.radiusLg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _field(t),
                Divider(height: 1, thickness: 1, color: t.borderHairline),
                Flexible(
                  child: _list(t, entries, highlight, metrics.listHeight),
                ),
                _footer(t, entries.length),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
