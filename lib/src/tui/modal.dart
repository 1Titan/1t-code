import 'dart:math';

import '../i18n/i18n.dart';
import '../providers/model_listing.dart';
import '../sessions/store.dart';
import 'screen.dart';
import 'width.dart';

/// 选择题弹窗的数据描述（权限确认 / 模型提问 / 通用选择共用）。
class ChoiceModalSpec {
  /// 标题（嵌入顶部边框，如「需要确认」「模型提问」）。
  final String title;
  final String icon;

  /// 键值说明行（值可折行）；label 为短标签，value 为内容。
  final List<(String label, String value)> details;

  /// 纵向排列的选项。
  final List<String> options;
  final int selected;

  /// 底部操作提示。
  final String help;

  /// 标题与选中项使用的强调色（256 色号），默认主题 accent。
  final int? accent;
  const ChoiceModalSpec({
    required this.title,
    this.icon = '?',
    this.details = const [],
    required this.options,
    required this.selected,
    required this.help,
    this.accent,
  });
}

String _bgChip(Theme theme, int bg, String text) =>
    theme.color ? '\x1b[48;5;${bg}m\x1b[30m$text\x1b[0m' : '> $text';

/// 居中绘制选择弹窗：
/// 顶部边框内嵌标题；详情按「标签列 + 折行内容」排版（长命令最多显示 4 行，其余以「… 其余 N 字」收尾）；
/// 选项逐行纵向排列、选中项整行高亮；底部为操作提示。任何一行都不超过弹窗宽度，弹窗整体不超出屏幕。
void drawChoiceModal(
  Screen screen, {
  required int cols,
  required int rows,
  required ChoiceModalSpec spec,
  required Theme theme,
}) {
  final accent = spec.accent ?? theme.accent;
  // 弹窗宽度：屏幕宽度 - 4，限制在 [16, 78]；窄屏时贴近屏幕边缘
  final boxWidth = (cols - 4).clamp(16, 78) > cols - 2 ? cols - 2 : (cols - 4).clamp(16, 78);
  final inner = boxWidth - 4; // │ + 空格 + 内容(inner) + 空格 + │
  final titlePlain = '${spec.icon} ${spec.title}';
  final titleShown = displayWidth(titlePlain) <= inner - 4 ? titlePlain : truncateToWidth(titlePlain, inner - 4, preserveAnsi: false);
  final title = theme.fg(accent, theme.bold(titleShown));
  final side = theme.fg(theme.border, '│');

  // 内容行（每行显示宽度 <= inner）
  final content = <String>[];

  if (spec.details.isNotEmpty) {
    var labelW = 0;
    for (final d in spec.details) {
      final w = displayWidth(d.$1);
      if (w > labelW) labelW = w;
    }
    if (labelW > 8) labelW = 8;
    for (final d in spec.details) {
      final label = padToWidth(truncateToWidth(d.$1, labelW, preserveAnsi: false), labelW, ellipsis: '');
      final avail = inner - labelW - 2;
      if (avail < 6) continue;
      final lines = wrapToWidth(d.$2, avail);
      const maxLines = 4;
      final shown = lines.take(maxLines).toList();
      final truncated = lines.length > maxLines;
      final restChars = truncated ? lines.skip(maxLines).join().length : 0;
      for (var i = 0; i < shown.length; i++) {
        final prefixPlain = i == 0 ? '$label  ' : '${' ' * labelW}  ';
        final styled = i == 0
            ? '${theme.subtle(label)}  ${shown[i]}'
            : '${' ' * labelW}  ${shown[i]}';
        // 兜底：保证整行不超过 inner（防止异常宽字符造成溢出）
        content.add(displayWidth(styled) > inner ? truncateToWidth(styled, inner, ellipsis: '', preserveAnsi: true) : styled);
        assert(displayWidth(prefixPlain) + displayWidth(shown[i]) <= inner);
      }
      if (truncated) {
        final note = '${' ' * labelW}  ${theme.subtle(tr('modal.details.more', vars: {'n': '$restChars'}))}';
        content.add(displayWidth(note) > inner ? truncateToWidth(note, inner, ellipsis: '', preserveAnsi: true) : note);
      }
    }
    content.add('');
  }

  for (var i = 0; i < spec.options.length; i++) {
    final selected = i == spec.selected;
    final numLabel = '${i + 1}. ';
    final wrapped = wrapToWidth(spec.options[i], inner - 3);
    for (var k = 0; k < wrapped.length; k++) {
      final prefix = k == 0 ? numLabel : ' ' * numLabel.length;
      final plain = '$prefix${wrapped[k]}';
      if (selected) {
        content.add(_bgChip(theme, accent, padToWidth(plain, inner, ellipsis: ' ')));
      } else {
        content.add('${theme.subtle(prefix)}${k == 0 ? '' : ''}${wrapped[k]}');
      }
    }
  }

  if (spec.help.isNotEmpty) {
    content.add('');
    for (final l in wrapToWidth(spec.help, inner)) {
      content.add(theme.subtle(l));
    }
  }

  // 边框：顶边内嵌标题，左右与底边严格与 boxWidth 对齐
  final titleW = displayWidth(titleShown);
  final topFill = boxWidth - 5 - titleW; // "╭─"(2) + " "(1) + 标题 + " "(1) + fill + "╮"(1) = boxWidth
  final top = topFill >= 0
      ? '${theme.fg(theme.border, '╭─')} $title ${theme.fg(theme.border, '${'─' * topFill}╮')}'
      : theme.fg(theme.border, '╭${'─' * (boxWidth - 2)}╮');
  final bottom = theme.fg(theme.border, '╰${'─' * (boxWidth - 2)}╯');

  final maxInnerRows = rows - 2 > 0 ? rows - 2 : 0;
  final visible = content.length > maxInnerRows ? content.sublist(0, maxInnerRows) : content;
  final boxHeight = visible.length + 2;
  final topRow = max(0, min((rows - boxHeight) ~/ 2, rows - boxHeight));
  final left = max(0, (cols - boxWidth) ~/ 2);

  screen.put(topRow, left, padToWidth(top, boxWidth, ellipsis: ''));
  for (var i = 0; i < visible.length; i++) {
    final line = padToWidth(visible[i], inner, ellipsis: '');
    screen.put(topRow + 1 + i, left, '$side $line $side');
  }
  screen.put(topRow + 1 + visible.length, left, bottom);
}

/// 计算会话选择器当前可见窗口的起始下标（保证选中项在窗口内）。
int pickerWindowTop({required int selected, required int top, required int visibleCount, required int total}) {
  var t = top;
  if (selected < t) t = selected;
  if (selected >= t + visibleCount) t = selected - visibleCount + 1;
  final maxTop = max(0, total - visibleCount);
  return t.clamp(0, maxTop);
}

/// 会话选择器整页界面：标题 + 会话列表（选中行整行高亮）+ 底部操作提示。
void drawSessionPicker(
  Screen screen, {
  required int cols,
  required int rows,
  required List<SessionMeta> sessions,
  required int selected,
  required int top,
  required Theme theme,
}) {
  final total = sessions.length;
  const listTop = 2;
  const footerRows = 2;
  final visibleCount = max(1, rows - 1 - listTop - footerRows);
  final winTop = pickerWindowTop(selected: selected, top: top, visibleCount: visibleCount, total: total);

  screen.put(1, 0,
      truncateToWidth(
          '  ${theme.primary(theme.bold(tr('picker.title')))}  ${theme.subtle(tr('picker.subtitle', vars: {'n': '$total'}))}',
          cols,
          preserveAnsi: true));

  for (var i = 0; i < visibleCount && winTop + i < total; i++) {
    final idx = winTop + i;
    final s = sessions[idx];
    final isSelected = idx == selected;
    final t = s.updatedAt.toLocal().toString().substring(0, 16);
    final title = s.title.trim().isEmpty ? tr('picker.untitled') : s.title.trim().replaceAll('\n', ' ');
    final arrow = isSelected ? '▸' : ' ';
    final plain = '$arrow ${idx + 1}. $t  ${s.sessionId}  $title';
    final padded = padToWidth(truncateToWidth(plain, cols, preserveAnsi: false), cols, ellipsis: '');
    if (isSelected) {
      screen.put(listTop + i, 0, theme.color ? '\x1b[48;5;${theme.accent}m\x1b[30m$padded\x1b[0m' : '> $padded');
    } else {
      screen.put(listTop + i, 0, theme.subtle(padded));
    }
  }
  if (total > visibleCount) {
    screen.put(
        listTop + visibleCount,
        0,
        theme.subtle(tr('picker.footer', vars: {
          'a': '${winTop + 1}',
          'b': '${min(total, winTop + visibleCount)}',
          'n': '$total',
        })));
  }
  screen.put(rows - 2, 0,
      theme.subtle(truncateToWidth(tr('picker.help'), cols, preserveAnsi: false)));
}

/// 模型选择器整页界面：标题 + 从 provider API 获取的模型列表 + 底部操作提示。
void drawModelPicker(
  Screen screen, {
  required int cols,
  required int rows,
  required List<ModelInfo> models,
  required String current,
  required int selected,
  required int top,
  required Theme theme,
}) {
  final total = models.length;
  const listTop = 2;
  const footerRows = 2;
  final visibleCount = max(1, rows - 1 - listTop - footerRows);
  final winTop = pickerWindowTop(selected: selected, top: top, visibleCount: visibleCount, total: total);

  screen.put(
      1,
      0,
      truncateToWidth(
          '  ${theme.primary(theme.bold(tr('modelPicker.title')))}  ${theme.subtle(tr('modelPicker.subtitle', vars: {'n': '$total'}))}',
          cols,
          preserveAnsi: true));

  for (var i = 0; i < visibleCount && winTop + i < total; i++) {
    final idx = winTop + i;
    final m = models[idx];
    final isSelected = idx == selected;
    final isCurrent = m.id == current;
    final arrow = isSelected ? '▸' : ' ';
    final curMark = isCurrent ? '  ${tr('modelPicker.current')}' : '';
    final plain = '$arrow ${idx + 1}. ${m.label}$curMark';
    final padded = padToWidth(truncateToWidth(plain, cols, preserveAnsi: false), cols, ellipsis: '');
    if (isSelected) {
      screen.put(listTop + i, 0, theme.color ? '\x1b[48;5;${theme.accent}m\x1b[30m$padded\x1b[0m' : '> $padded');
    } else if (isCurrent) {
      screen.put(listTop + i, 0, theme.primary(padded));
    } else {
      screen.put(listTop + i, 0, theme.subtle(padded));
    }
  }
  if (total > visibleCount) {
    screen.put(
        listTop + visibleCount,
        0,
        theme.subtle(tr('picker.footer', vars: {
          'a': '${winTop + 1}',
          'b': '${min(total, winTop + visibleCount)}',
          'n': '$total',
        })));
  }
  screen.put(rows - 2, 0, theme.subtle(truncateToWidth(tr('modelPicker.help'), cols, preserveAnsi: false)));
}

/// 可滚动的信息弹窗状态：用于 /stats、/context、/help 等展示类命令。
class InfoModalState {
  final String title;
  final List<String> lines;
  int scroll = 0;
  InfoModalState(this.title, this.lines);
}

/// 进度条字符串：已知总量时按百分比填充，未知总量时显示滚动条与已下载量。
String progressBar(int received, int? total, {int width = 28}) {
  if (total != null && total > 0) {
    final ratio = (received / total).clamp(0.0, 1.0);
    final filled = (ratio * width).round();
    final pct = (ratio * 100).toStringAsFixed(0).padLeft(3);
    return '${'█' * filled}${'░' * (width - filled)} $pct%';
  }
  final pos = (received ~/ 200000) % width;
  final cells = List.filled(width, '░');
  for (var i = 0; i < 5; i++) {
    cells[(pos + i) % width] = '█';
  }
  return cells.join();
}

String formatBytes(int bytes) {
  if (bytes >= 1024 * 1024) return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  if (bytes >= 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '$bytes B';
}

/// 更新下载进度弹窗：标题、进度条、已下载量、状态/错误提示。
void drawUpdateProgressModal(
  Screen screen, {
  required int cols,
  required int rows,
  required String title,
  required int received,
  required int? total,
  required bool installing,
  String? error,
  required Theme theme,
}) {
  final lines = <String>[];
  if (error != null) {
    lines.add('更新失败：$error');
    lines.add('');
    lines.add('按 Esc / Enter 关闭');
  } else if (installing) {
    lines.add('下载完成，正在启动新版本并结束当前进程…');
  } else {
    lines.add(progressBar(received, total));
    final totalText = total != null && total > 0 ? ' / ${formatBytes(total)}' : '';
    lines.add('已下载 ${formatBytes(received)}$totalText');
  }
  drawInfoModal(
    screen,
    cols: cols,
    rows: rows,
    modal: InfoModalState(title, lines),
    theme: theme,
  );
}

/// 把信息文本按弹窗内部宽度折行（保留 ANSI 样式）。
List<String> wrapInfoLines(List<String> raw, int innerWidth) {
  final wrapped = <String>[];
  for (final line in raw) {
    if (line.trim().isEmpty) {
      wrapped.add('');
      continue;
    }
    wrapped.addAll(wrapToWidth(line, innerWidth));
  }
  return wrapped;
}

/// 居中绘制可滚动信息弹窗：自动折行、显示滚动位置、底部关闭提示。
/// 任何一行都不会超出屏幕；[modal.scroll] 会被收敛到合法范围。
void drawInfoModal(
  Screen screen, {
  required int cols,
  required int rows,
  required InfoModalState modal,
  required Theme theme,
}) {
  final boxWidth = min(cols - 2, max(24, (cols - 2).clamp(24, 86)));
  final inner = boxWidth - 4;
  final wrapped = wrapInfoLines(modal.lines, inner);
  final maxVisible = max(1, rows - 4);
  final maxScroll = max(0, wrapped.length - maxVisible);
  modal.scroll = modal.scroll.clamp(0, maxScroll);
  final start = modal.scroll;
  final end = min(wrapped.length, start + maxVisible);
  final visible = end > start ? wrapped.sublist(start, end) : const <String>[];
  final boxHeight = visible.length + 2;
  final topRow = max(0, min((rows - boxHeight - 1) ~/ 2, rows - boxHeight - 1));
  final left = max(0, (cols - boxWidth) ~/ 2);

  final titleText = ' ${modal.title} ';
  final indicator = wrapped.length > maxVisible ? ' ${start + 1}-$end / ${wrapped.length} ' : '';
  final fill = max(0, boxWidth - 4 - displayWidth(titleText) - displayWidth(indicator));
  final top = '${theme.fg(theme.border, '╭─')}${theme.primary(theme.bold(titleText))}'
      '${theme.subtle(indicator)}${theme.fg(theme.border, '${'─' * fill}╮')}';
  final bottom = theme.fg(theme.border, '╰${'─' * (boxWidth - 2)}╯');
  final side = theme.fg(theme.border, '│');

  screen.put(topRow, left, truncateToWidth(top, boxWidth, preserveAnsi: true));
  for (var i = 0; i < visible.length; i++) {
    final line = truncateToWidth(visible[i], inner, preserveAnsi: true);
    final pad = inner - displayWidth(line);
    screen.put(topRow + 1 + i, left, '$side ${line}${' ' * (pad > 0 ? pad : 0)} $side');
  }
  screen.put(topRow + 1 + visible.length, left, bottom);
  screen.put(
    topRow + boxHeight,
    left,
    theme.subtle(truncateToWidth(tr('info.help'), boxWidth, preserveAnsi: false)),
  );
}
