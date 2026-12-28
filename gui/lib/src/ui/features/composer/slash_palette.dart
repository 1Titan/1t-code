import 'package:material_ui/material_ui.dart';

import '../../../application/application.dart';
import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';

part '_slash_tiles.dart';

/// 斜杠面板候选项的来源，用于显示来源标签（仅 Custom/Skill 显示）。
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

/// 固定行高（v3 紧凑 40）：保证任意滚动位置都不会出现半行裁切。
const double _paletteRowExtent = 40;

/// 同时最多可见的候选项数量，其余通过滚动查看。
const int _paletteVisibleRows = 8;

/// 选中态左侧竖条宽度（2px primary）。
const double _selectionBarWidth = 2;

/// 输入框上方的斜杠命令浮层：高亮由宿主控制，键盘导航由输入框消费。
///
/// v3：`surfaceRaised` + `shadowLg` + `radiusLg` 14，普通主题不描边；
/// 高对比主题零阴影 + `borderOverlay` 2px 边框。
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
    if (widget.items.length <= _paletteVisibleRows) return list;
    return Scrollbar(
      controller: _scroll,
      thumbVisibility: true,
      interactive: true,
      child: list,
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
    final radius = BorderRadius.circular(t.radiusLg);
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
          borderRadius: radius,
          border: highContrast
              ? Border.all(color: t.borderOverlay, width: 2)
              : null,
          boxShadow: highContrast ? null : [t.shadowLg],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: widget.items.isEmpty
              ? _EmptyHint(tokens: t)
              : _buildList(t, selected, reduceMotion),
        ),
      ),
    );
  }
}
