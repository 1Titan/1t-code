import '../core/thinking.dart';
import '../i18n/i18n.dart';
import 'screen.dart';
import 'width.dart';

/// 磁吸挡位：把连续位置（0..count-1 的浮点轨道位置）吸附到最近的挡位下标。
int snapThinkingIndex(double position, int count) {
  if (count <= 0) return 0;
  if (position.isNaN) return 0;
  final i = position.round();
  return i < 0 ? 0 : (i >= count ? count - 1 : i);
}

/// `/thinking` 覆盖输入栏的思考强度调节组件状态。
class ThinkingOverlay {
  int index;

  ThinkingOverlay(ThinkingLevel initial) : index = ThinkingLevel.values.indexOf(initial);

  ThinkingLevel get level => ThinkingLevel.values[index];

  void moveBy(int delta) {
    index = snapThinkingIndex((index + delta).toDouble(), ThinkingLevel.values.length);
  }

  /// 磁吸到给定连续位置（例如拖动或滚轮累计后的位置）。
  void snapTo(double position) {
    index = snapThinkingIndex(position, ThinkingLevel.values.length);
  }

  bool setLabel(String label) {
    final l = ThinkingLevel.tryParse(label);
    if (l == null) return false;
    index = ThinkingLevel.values.indexOf(l);
    return index >= 0;
  }
}

/// 在输入栏区域（从 [top] 开始共 [height] 行）绘制思考强度组件，完全覆盖原输入框。
/// 所有行宽度 ≤ cols；写入范围限定在 top..top+height-1 内。
void drawThinkingOverlay(
  Screen screen, {
  required int top,
  required int height,
  required int cols,
  required ThinkingOverlay overlay,
  required Theme theme,
}) {
  if (height <= 0 || cols <= 0) return;
  final level = overlay.level;
  final border = theme.fg(theme.border, '─' * cols);

  String levelName(ThinkingLevel l) => tr('thinking.level.${l.label}');
  String levelDesc(ThinkingLevel l) => tr('thinking.desc.${l.label}');

  final track = StringBuffer();
  track.write(theme.primary(theme.bold(' ${tr('thinking.title')} ')));
  for (var i = 0; i < ThinkingLevel.values.length; i++) {
    final l = ThinkingLevel.values[i];
    final selected = i == overlay.index;
    final near = (i - overlay.index).abs() == 1;
    if (selected) {
      track.write(theme.color
          ? '\x1b[48;5;${theme.accent}m\x1b[30m${theme.bold(' ● ${levelName(l)} ')}\x1b[0m'
          : '【● ${levelName(l)}】');
    } else {
      final label = ' ○ ${levelName(l)} ';
      track.write(near ? theme.subtle(label) : theme.dim(label));
    }
    if (i < ThinkingLevel.values.length - 1) {
      track.write(theme.fg(theme.border, '──'));
    }
  }

  final detail = ' ${levelDesc(level)}';
  final jsonLine = theme.subtle(' ${I18n.isChinese ? 'JSON：' : 'JSON: '}${level.jsonPreview}');
  final help = theme.subtle(tr('thinking.help', vars: {'n': '${ThinkingLevel.values.length}'}));

  final List<String> rows;
  if (height == 1) {
    rows = [track.toString()];
  } else if (height == 2) {
    rows = [track.toString(), jsonLine];
  } else if (height == 3) {
    rows = [track.toString(), jsonLine, help];
  } else if (height == 4) {
    rows = [border, track.toString(), jsonLine, help];
  } else if (height == 5) {
    rows = [border, track.toString(), detail, jsonLine, help];
  } else {
    final middle = <String>[if (height >= 7) '', detail, jsonLine];
    final capacity = height - 4;
    rows = [
      border,
      track.toString(),
      ...middle.take(capacity).map((l) => truncateToWidth(l, cols, preserveAnsi: true)),
      border,
      help,
    ];
  }
  for (var i = 0; i < rows.length && i < height; i++) {
    screen.put(top + i, 0, rows[i]);
  }
}
