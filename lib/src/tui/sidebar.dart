import '../core/state.dart';
import '../i18n/i18n.dart';
import 'screen.dart';
import 'width.dart';

/// 右侧 TODO 侧边栏宽度（含左侧竖分隔线）；没有任务或屏幕过窄时返回 0（不显示侧边栏）。
int todoSidebarWidth(int cols, int todoCount) {
  if (todoCount == 0 || cols < 72) return 0;
  return (cols * 0.27).round().clamp(24, 34);
}

/// 生成右侧 TODO 侧边栏内容行（显示宽度不超过 [width]，最多 [maxRows] 行）。
/// 第一行是标题与完成进度，其后每个任务一行（长文本折行，完成项变灰），放不下时末尾提示剩余数量。
List<String> buildTodoSidebarLines({
  required List<TodoItem> todos,
  required int width,
  required int maxRows,
  required Theme theme,
}) {
  if (width <= 4 || maxRows <= 0 || todos.isEmpty) return const [];
  final done = todos.where((t) => t.status == 'completed').length;
  final inner = width;
  final title = '${theme.primary(theme.bold(tr('sidebar.title')))} ${theme.subtle('$done/${todos.length}')}';
  if (maxRows == 1) return [truncateToWidth(title, inner, preserveAnsi: true)];
  final lines = <String>[truncateToWidth(title, inner, preserveAnsi: true)];
  final bodyMax = maxRows - 1;
  final body = <String>[];
  var shownItems = 0;
  var hiddenItems = 0;
  for (final t in todos) {
    final mark = switch (t.status) {
      'completed' => theme.ok('☑'),
      'in_progress' => theme.primary('◐'),
      _ => theme.subtle('☐'),
    };
    final text = t.status == 'completed'
        ? theme.subtle(t.content)
        : (t.status == 'in_progress' ? theme.bold(t.content) : t.content);
    final wrapped = wrapToWidth(text, inner - 2 > 6 ? inner - 2 : 6);
    // 至少要为当前任务留出 1 行；如果剩余空间只够放提示，就把它计为隐藏
    final reserveForMore = (body.length + wrapped.length >= bodyMax && shownItems + 1 < todos.length) ? 1 : 0;
    final canTake = bodyMax - body.length - reserveForMore;
    if (canTake <= 0) {
      hiddenItems++;
      continue;
    }
    final take = wrapped.length < canTake ? wrapped.length : canTake;
    for (var k = 0; k < take; k++) {
      body.add(k == 0
          ? '$mark ${wrapped[k]}'
          : '  ${wrapped[k]}');
    }
    if (take < wrapped.length) {
      // 当前任务被截断：加上省略号即视为已展示，后续任务计为隐藏
      body[body.length - 1] = '${body.last}${theme.subtle('…')}';
      shownItems++;
      hiddenItems += todos.length - (shownItems + hiddenItems);
      break;
    }
    shownItems++;
  }
  lines.addAll(body);
  if (hiddenItems > 0 && lines.length < maxRows) {
    // 还有空位才显示剩余数量提示；没空位时保持满行
    lines.add(theme.subtle(tr('sidebar.more', vars: {'n': '$hiddenItems'})));
  }
  return lines.take(maxRows).toList();
}
