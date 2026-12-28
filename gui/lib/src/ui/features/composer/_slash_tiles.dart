part of 'slash_palette.dart';

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.tokens});

  final AppTokens tokens;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: EdgeInsets.all(tokens.space4),
        child: Row(
          children: [
            Icon(
              Icons.search_off,
              size: tokens.iconMd,
              color: tokens.textMuted,
            ),
            SizedBox(width: tokens.space2),
            Expanded(
              child: Text(
                tr('gui.slash.empty'),
                style: TextStyle(
                  color: tokens.textMuted,
                  fontSize: tokens.textSm,
                  height: tokens.leadingNormal,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaletteTile extends StatelessWidget {
  const _PaletteTile({
    super.key,
    required this.item,
    required this.selected,
    required this.reduceMotion,
    required this.onTap,
    required this.onHover,
  });

  final SlashPaletteItem item;
  final bool selected;
  final bool reduceMotion;
  final VoidCallback onTap;
  final VoidCallback onHover;

  bool get _hasSourceTag => item.source != SlashPaletteSource.builtin;

  String _semanticLabel() {
    final parts = <String>[
      '/${item.id}',
      if (item.usage != null) item.usage!,
      item.description,
      if (_hasSourceTag) tr('gui.slash.source.${item.source.name}'),
    ];
    return parts.join(' ');
  }

  TextStyle _mono(AppTokens t, double size, Color color, FontWeight weight) =>
      TextStyle(
        color: color,
        fontFamily: AppTokens.fontMono.first,
        fontFamilyFallback: AppTokens.fallbackMono,
        fontSize: size,
        fontWeight: weight,
        height: t.leadingTight,
      );

  Widget _selectionBar(AppTokens t) {
    return SizedBox(
      height: t.space5,
      child: AnimatedContainer(
        key: ValueKey('slash-tile-bar-${item.id}'),
        duration: reduceMotion ? Duration.zero : t.durationFast,
        curve: t.easeStandard,
        width: selected ? _selectionBarWidth : 0,
        decoration: BoxDecoration(
          color: selected ? t.primary : t.transparent,
          borderRadius: BorderRadius.circular(t.radiusFull),
        ),
      ),
    );
  }

  Widget _commandText(AppTokens t) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            '/${item.id}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            softWrap: false,
            style: _mono(t, t.textCode, t.text, t.weightSemibold),
          ),
        ),
        if (item.usage != null)
          Flexible(
            child: Padding(
              padding: EdgeInsets.only(left: t.space1),
              child: Text(
                item.usage!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
                style: _mono(t, t.textXs, t.textMuted, t.weightRegular),
              ),
            ),
          ),
      ],
    );
  }

  Widget _tile(AppTokens t) {
    return AnimatedContainer(
      key: ValueKey('slash-tile-${item.id}'),
      duration: reduceMotion ? Duration.zero : t.durationFast,
      curve: t.easeStandard,
      padding: EdgeInsets.symmetric(horizontal: t.space2),
      decoration: BoxDecoration(
        color: selected ? t.rowSelected : t.transparent,
        borderRadius: BorderRadius.circular(t.radiusSm),
      ),
      child: Row(
        children: [
          _selectionBar(t),
          SizedBox(width: t.space2),
          Icon(
            Icons.terminal,
            size: t.iconSm,
            color: selected ? t.primary : t.textMuted,
          ),
          SizedBox(width: t.space2),
          Flexible(flex: 3, child: _commandText(t)),
          SizedBox(width: t.space2),
          Expanded(
            flex: 2,
            child: Text(
              item.description,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.textMuted,
                fontSize: t.textXs,
                height: t.leadingDense,
              ),
            ),
          ),
          if (_hasSourceTag) ...[
            SizedBox(width: t.space2),
            _SourceTag(tokens: t, source: item.source),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: _semanticLabel(),
      onTap: onTap,
      excludeSemantics: true,
      child: FocusRing(
        borderRadius: BorderRadius.circular(t.radiusSm),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            onHover: (hovered) {
              if (hovered) onHover();
            },
            excludeFromSemantics: true,
            borderRadius: BorderRadius.circular(t.radiusSm),
            hoverColor: t.rowHover,
            focusColor: t.transparent,
            splashFactory: NoSplash.splashFactory,
            child: _tile(t),
          ),
        ),
      ),
    );
  }
}

/// 来源标签：仅 Custom / Skill 显示，中性底色 + 文本，不裁切。
class _SourceTag extends StatelessWidget {
  const _SourceTag({required this.tokens, required this.source});

  final AppTokens tokens;
  final SlashPaletteSource source;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: tokens.space2, vertical: 1),
      decoration: BoxDecoration(
        color: tokens.badgeNeutralBg,
        borderRadius: BorderRadius.circular(tokens.radiusFull),
      ),
      child: Text(
        tr('gui.slash.source.${source.name}'),
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          color: tokens.badgeNeutralText,
          fontSize: tokens.textMicro,
          height: tokens.leadingMicro,
        ),
      ),
    );
  }
}
