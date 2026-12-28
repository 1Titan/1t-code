import 'package:material_ui/material_ui.dart';

import '../../../application/application.dart';
import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';

/// 斜杠面板候选项的来源，用于显示来源徽标。
enum SlashPaletteSource { builtin, custom, skill }

/// 斜杠面板中的一条候选项；[description] 与 [usage] 均为已本地化文本。
final class SlashPaletteItem {
  /// 创建候选项。
  const SlashPaletteItem({
    required this.id,
    required this.description,
    this.usage,
    this.source = SlashPaletteSource.builtin,
    this.needsArg = false,
  });

  /// 命令名（不含前导斜杠）。
  final String id;

  /// 本地化描述。
  final String description;

  /// 本地化参数提示；无参数时为 null。
  final String? usage;

  /// 候选项来源。
  final SlashPaletteSource source;

  /// 是否必须携带参数才能执行；确认时填入 `/id ` 等待输入。
  final bool needsArg;

  /// 确认该项后写入输入框的文本。
  String get input => needsArg ? '/$id ' : '/$id';
}

/// 按输入过滤内置命令并映射为面板候选项；缺失的用量提示 key 不显示。
List<SlashPaletteItem> buildBuiltinSlashItems(String query) {
  final items = <SlashPaletteItem>[];
  for (final command in filterSlashCommands(query)) {
    items.add(
      SlashPaletteItem(
        id: command.id,
        description: tr(command.descriptionKey),
        usage: _optionalTranslation(command.usageKey),
        needsArg: command.needsArg,
      ),
    );
  }
  return items;
}

String? _optionalTranslation(String? key) {
  if (key == null) return null;
  final text = tr(key);
  return text == key ? null : text;
}

/// 把自定义命令与 skill 命令过滤并映射为面板候选项；同名内置命令不重复列出。
List<SlashPaletteItem> buildCustomSlashItems(
  String query,
  List<CustomCommandInfo> commands,
) {
  final normalized = query.trim().toLowerCase();
  final needle = normalized.startsWith('/')
      ? normalized.substring(1)
      : normalized;
  final prefix = <SlashPaletteItem>[];
  final substring = <SlashPaletteItem>[];
  for (final command in commands) {
    final name = command.name.trim();
    if (name.isEmpty || findSlashCommand(name) != null) continue;
    final lowerName = name.toLowerCase();
    final description = command.description.trim();
    final matchesDescription =
        description.isNotEmpty && description.toLowerCase().contains(needle);
    if (needle.isNotEmpty &&
        !lowerName.contains(needle) &&
        !matchesDescription) {
      continue;
    }
    final item = SlashPaletteItem(
      id: name,
      description: description,
      source: command.isSkill
          ? SlashPaletteSource.skill
          : SlashPaletteSource.custom,
    );
    if (needle.isNotEmpty && lowerName.startsWith(needle)) {
      prefix.add(item);
    } else {
      substring.add(item);
    }
  }
  return [...prefix, ...substring];
}

/// 合并内置命令与自定义命令候选项：内置在前，自定义（含 skill）在后。
List<SlashPaletteItem> buildSlashItems(
  String query, {
  List<CustomCommandInfo> custom = const [],
}) => [
  ...buildBuiltinSlashItems(query),
  ...buildCustomSlashItems(query, custom),
];

/// 固定行高：保证任意滚动位置都不会出现半行裁切。
const double _paletteRowExtent = 44;

/// 同时最多可见的候选项数量，其余通过滚动查看。
const int _paletteVisibleRows = 8;

/// 选中态左侧竖条宽度。
const double _selectionBarWidth = 3;

/// 输入框上方的斜杠命令浮层：高亮由宿主控制，键盘导航由输入框消费。
class SlashPalette extends StatefulWidget {
  /// 创建面板。
  const SlashPalette({
    super.key,
    required this.items,
    required this.highlightedIndex,
    required this.onSelected,
    this.onHighlightChanged,
  });

  /// 候选列表；为空时展示空结果占位。
  final List<SlashPaletteItem> items;

  /// 当前高亮索引（宿主维护，越界时自动收拢）。
  final int highlightedIndex;

  /// 点击候选项或外部确认时回调。
  final ValueChanged<SlashPaletteItem> onSelected;

  /// 鼠标悬停同步高亮索引。
  final ValueChanged<int>? onHighlightChanged;

  @override
  State<SlashPalette> createState() => _SlashPaletteState();
}

class _SlashPaletteState extends State<SlashPalette> {
  final ScrollController _scroll = ScrollController();
  final Map<String, GlobalKey> _itemKeys = {};

  @override
  void didUpdateWidget(covariant SlashPalette oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.highlightedIndex != widget.highlightedIndex ||
        oldWidget.items != widget.items) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealSelected());
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _revealSelected() {
    if (!mounted || widget.items.isEmpty) return;
    final index = widget.highlightedIndex.clamp(0, widget.items.length - 1);
    final target = _itemKeys[widget.items[index].id]?.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(target, duration: Duration.zero);
  }

  GlobalKey _keyFor(String id) => _itemKeys.putIfAbsent(id, GlobalKey.new);

  Widget _buildList(AppTokens t, int selected, bool reduceMotion) {
    final list = ListView.builder(
      controller: _scroll,
      shrinkWrap: true,
      itemExtent: _paletteRowExtent,
      padding: EdgeInsets.symmetric(vertical: t.space1, horizontal: t.space1),
      itemCount: widget.items.length,
      itemBuilder: (context, index) {
        final item = widget.items[index];
        return _PaletteTile(
          key: _keyFor(item.id),
          item: item,
          selected: index == selected,
          reduceMotion: reduceMotion,
          onTap: () => widget.onSelected(item),
          onHover: () => widget.onHighlightChanged?.call(index),
        );
      },
    );
    final clipped = ClipRRect(
      borderRadius: BorderRadius.circular(t.radiusMd),
      child: list,
    );
    if (widget.items.length <= _paletteVisibleRows) return clipped;
    return Scrollbar(
      controller: _scroll,
      thumbVisibility: true,
      interactive: true,
      child: clipped,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final highContrast = MediaQuery.highContrastOf(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final selected = widget.items.isEmpty
        ? -1
        : widget.highlightedIndex.clamp(0, widget.items.length - 1);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Container(
        key: const Key('slash-palette'),
        constraints: BoxConstraints(
          maxHeight: _paletteRowExtent * _paletteVisibleRows + t.space1 * 2,
        ),
        decoration: BoxDecoration(
          color: t.surfaceRaised,
          borderRadius: BorderRadius.circular(t.radiusMd),
          border: Border.all(color: t.borderHairline),
          boxShadow: highContrast ? null : [t.shadowLg],
        ),
        child: widget.items.isEmpty
            ? _EmptyHint(tokens: t)
            : _buildList(t, selected, reduceMotion),
      ),
    );
  }
}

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

  String _semanticLabel() {
    final parts = <String>[
      '/${item.id}',
      if (item.usage != null) item.usage!,
      item.description,
      tr('gui.slash.source.${item.source.name}'),
    ];
    return parts.join(' ');
  }

  Widget _selectionBar(AppTokens t) {
    final transparent = t.surface.withValues(alpha: 0);
    return SizedBox(
      height: t.space5,
      child: AnimatedContainer(
        key: ValueKey('slash-tile-bar-${item.id}'),
        duration: reduceMotion ? Duration.zero : t.durationFast,
        curve: t.easeStandard,
        width: selected ? _selectionBarWidth : 0,
        decoration: BoxDecoration(
          color: selected ? t.primary : transparent,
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
            style: TextStyle(
              color: t.text,
              fontFamily: 'monospace',
              fontSize: t.textCode,
              fontWeight: t.weightSemibold,
              height: t.leadingTight,
            ),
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
                style: TextStyle(
                  color: t.textMuted,
                  fontFamily: 'monospace',
                  fontSize: t.textXs,
                  height: t.leadingTight,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _tile(AppTokens t) {
    final radius = BorderRadius.circular(t.radiusSm);
    return AnimatedContainer(
      key: ValueKey('slash-tile-${item.id}'),
      duration: reduceMotion ? Duration.zero : t.durationFast,
      curve: t.easeStandard,
      padding: EdgeInsets.symmetric(horizontal: t.space2),
      decoration: BoxDecoration(
        color: selected ? t.primarySubtle : t.surface.withValues(alpha: 0),
        borderRadius: radius,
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
          SizedBox(width: t.space2),
          _SourceBadge(tokens: t, source: item.source),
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
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            onHover: (hovered) {
              if (hovered) onHover();
            },
            excludeFromSemantics: true,
            borderRadius: BorderRadius.circular(t.radiusSm),
            hoverColor: t.overlayHover,
            focusColor: t.surface.withValues(alpha: 0),
            splashFactory: NoSplash.splashFactory,
            child: _tile(t),
          ),
        ),
      ),
    );
  }
}

class _SourceBadge extends StatelessWidget {
  const _SourceBadge({required this.tokens, required this.source});

  final AppTokens tokens;
  final SlashPaletteSource source;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: tokens.space2,
        vertical: tokens.space1 / 2,
      ),
      decoration: BoxDecoration(
        color: tokens.overlayHover,
        borderRadius: BorderRadius.circular(tokens.radiusFull),
      ),
      child: Text(
        tr('gui.slash.source.${source.name}'),
        style: TextStyle(
          color: tokens.textMuted,
          fontSize: tokens.textXs,
          height: tokens.leadingTight,
        ),
      ),
    );
  }
}
