import '../core/events.dart';
import '../core/models.dart';
import 'diff.dart';
import 'markdown.dart';
import 'screen.dart';
import 'width.dart';

sealed class TuiItem {}

class UserItem extends TuiItem {
  final String text;
  final int imageCount;
  UserItem(this.text, {this.imageCount = 0});
}

class AssistantItem extends TuiItem {
  String text = '';
  String thinking = '';
  bool done = false;
  void appendText(String t) => text += t;
  void appendThinking(String t) => thinking += t;
}

class ToolItem extends TuiItem {
  String id;
  String name;
  String summary;
  String status; // streaming | running | done | error
  String content = '';
  int durationMs = 0;
  String? diffOld;
  String? diffNew;
  bool isNewFile = false;

  /// Write/Edit 逐行进度：当前已写入的行号与总行数（运行中用于实时 diff 展示）。
  int? progressLine;
  int? progressTotal;

  /// 模型还在流式生成工具参数时已接收的原始 JSON 片段与调用下标。
  String rawInput = '';
  int? streamIndex;
  ToolItem({
    required this.id,
    required this.name,
    required this.summary,
    this.status = 'running',
    this.diffOld,
    this.diffNew,
    this.isNewFile = false,
  });

  bool get hasDiff => diffNew != null;
}

class InfoItem extends TuiItem {
  final String text;
  final bool isError;
  InfoItem(this.text, {this.isError = false});
}

/// 工具摘要对应的首选参数键。
const List<String> _toolSummaryKeys = [
  'file_path', 'notebook_path', 'command', 'pattern', 'url', 'query', 'description', 'prompt', 'name', 'question',
];

String _shortSummary(String raw) {
  final oneLine = raw.replaceAll('\n', ' ⏎ ');
  return oneLine.length > 80 ? '${oneLine.substring(0, 80)}…' : oneLine;
}

String toolSummary(String name, Map<String, dynamic> input) {
  String pick(List<String> keys) {
    for (final k in keys) {
      final v = input[k];
      if (v != null) return v.toString();
    }
    return '';
  }

  final raw = switch (name) {
    'Bash' || 'Shell' => pick(['command']),
    'Read' || 'Write' || 'Edit' || 'MultiEdit' || 'PreciseEdit' => pick(['file_path']),
    'NotebookEdit' => pick(['notebook_path']),
    'Glob' => pick(['pattern']),
    'Grep' => pick(['pattern']),
    'WebFetch' => pick(['url']),
    'WebSearch' => pick(['query']),
    'Task' => pick(['description', 'prompt']),
    'Skill' => pick(['name']),
    'AskUserQuestion' => pick(['question']),
    'TodoWrite' => '${(input['todos'] as List?)?.length ?? 0} 项',
    _ => input.isEmpty ? '' : input.toString(),
  };
  return _shortSummary(raw);
}

/// 从（可能不完整的）JSON 片段中提取某个字符串字段已接收的部分，供流式预览使用。
List<String> extractPartialJsonStrings(String raw, String key) {
  final pattern = RegExp('"${RegExp.escape(key)}"\\s*:\\s*"');
  final out = <String>[];
  var from = 0;
  while (true) {
    final m = pattern.firstMatch(raw.substring(from));
    if (m == null) break;
    final start = from + m.end;
    final decoded = _decodePartialJsonString(raw, start);
    out.add(decoded.text);
    if (!decoded.closed) break;
    from = decoded.next;
  }
  return out;
}

String? extractPartialJsonString(String raw, String key) {
  final all = extractPartialJsonStrings(raw, key);
  return all.isEmpty ? null : all.first;
}

({String text, bool closed, int next}) _decodePartialJsonString(String raw, int start) {
  final sb = StringBuffer();
  var i = start;
  while (i < raw.length) {
    final c = raw.codeUnitAt(i);
    if (c == 0x22) return (text: sb.toString(), closed: true, next: i + 1);
    if (c == 0x5c && i + 1 < raw.length) {
      final n = raw[i + 1];
      switch (n) {
        case 'n':
          sb.write('\n');
        case 't':
          sb.write('\t');
        case 'r':
          sb.write('\r');
        case 'b':
          sb.write('\b');
        case 'f':
          sb.write('\f');
        case '"':
          sb.write('"');
        case '\\':
          sb.write('\\');
        case '/':
          sb.write('/');
        case 'u':
          if (i + 6 > raw.length) return (text: sb.toString(), closed: false, next: raw.length);
          final code = int.tryParse(raw.substring(i + 2, i + 6), radix: 16);
          if (code != null) {
            sb.writeCharCode(code);
            i += 6;
            continue;
          }
          return (text: sb.toString(), closed: false, next: raw.length);
        default:
          sb.write(n);
      }
      i += 2;
      continue;
    }
    sb.writeCharCode(c);
    i++;
  }
  return (text: sb.toString(), closed: false, next: raw.length);
}

String partialToolSummary(String name, String rawInput) {
  if (rawInput.isEmpty) return '';
  final keys = switch (name) {
    'Bash' || 'Shell' => const ['command'],
    'Read' || 'Write' || 'Edit' || 'MultiEdit' || 'PreciseEdit' => const ['file_path'],
    'NotebookEdit' => const ['notebook_path'],
    'Glob' || 'Grep' => const ['pattern'],
    'WebFetch' => const ['url'],
    'WebSearch' => const ['query'],
    'Task' => const ['description', 'prompt'],
    'Skill' => const ['name'],
    'AskUserQuestion' => const ['question'],
    _ => _toolSummaryKeys,
  };
  for (final k in keys) {
    final v = extractPartialJsonString(rawInput, k);
    if (v != null && v.isNotEmpty) return _shortSummary(v);
  }
  return '';
}

/// 把事件流投影为终端可渲染的 transcript（与 SessionState 分离的展示模型）。
class TranscriptModel {
  final List<TuiItem> items = [];
  bool running = false;

  /// 每次内容变化递增，供界面缓存已渲染的 transcript 行。
  int revision = 0;

  void addInfo(String text, {bool error = false}) {
    items.add(InfoItem(text, isError: error));
    revision++;
  }

  void clear() {
    items.clear();
    revision++;
  }

  /// 从已恢复的会话消息重建 transcript（resume / `/resume` 切换 / fork 后进入时使用）。
  void seedFromMessages(List<Message> messages) {
    items.clear();
    final tools = <String, ToolItem>{};
    for (final m in messages) {
      switch (m.role) {
        case Role.user:
          final text = m.blocks.whereType<TextBlock>().map((b) => b.text).join('\n');
          if (text.trim().isEmpty && m.blocks.whereType<ImageBlock>().isEmpty) continue;
          // 上下文压缩写入的摘要消息不是用户输入，作为提示行展示
          if (text.startsWith('[此前对话已压缩，摘要如下]')) {
            addInfo('上下文已压缩：保留摘要 ${text.length} 字（完整内容见 /context）');
            continue;
          }
          items.add(UserItem(text, imageCount: m.blocks.whereType<ImageBlock>().length));
        case Role.assistant:
          final text = m.blocks.whereType<TextBlock>().map((b) => b.text).join('\n');
          final thinking = m.blocks.whereType<ThinkingBlock>().map((b) => b.thinking).join('\n');
          final a = AssistantItem()
            ..text = text
            ..thinking = thinking
            ..done = true;
          if (text.trim().isNotEmpty || thinking.trim().isNotEmpty) items.add(a);
          for (final tu in m.toolUses) {
            final summary = toolSummary(tu.name, tu.input);
            final diff = _diffFromInput(tu.name, tu.input);
            final item = ToolItem(
              id: tu.id,
              name: tu.name,
              summary: summary,
              diffOld: diff?.$1,
              diffNew: diff?.$2,
              isNewFile: diff?.$3 ?? false,
            );
            tools[tu.id] = item;
            items.add(item);
          }
        case Role.tool:
          for (final b in m.blocks.whereType<ToolResultBlock>()) {
            final item = tools[b.toolUseId];
            if (item != null) {
              item.status = b.isError ? 'error' : 'done';
              item.content = b.content;
            } else {
              addInfo(b.content.trim().isEmpty ? '（工具结果）' : b.content.trim(), error: b.isError);
            }
          }
        case Role.system:
          break;
      }
    }
    running = false;
  }

  /// 从工具入参还原 diff 数据（历史消息里没有 toolCall 事件载荷，Write 的新文件只能按新建展示）。
  (String?, String, bool)? _diffFromInput(String name, Map<String, dynamic> input) {
    if (name == 'Edit') {
      final o = input['old_string'];
      final n = input['new_string'];
      if (o is String && n is String) return (o, n, false);
    } else if (name == 'MultiEdit' && input['edits'] is List) {
      final olds = <String>[];
      final news = <String>[];
      for (final e in input['edits'] as List) {
        if (e is Map) {
          olds.add('${e['old_string'] ?? ''}');
          news.add('${e['new_string'] ?? ''}');
        }
      }
      return (olds.join('\n'), news.join('\n'), false);
    } else if (name == 'Write' && input['content'] is String) {
      return ('', input['content'] as String, true);
    }
    return null;
  }

  AssistantItem _currentAssistant() {
    final last = items.isEmpty ? null : items.last;
    if (last is AssistantItem && !last.done) return last;
    final a = AssistantItem();
    items.add(a);
    return a;
  }

  void apply(AgentEvent e) {
    revision++;
    final d = e.data;
    switch (e.type) {
      case EventTypes.userMessage:
        items.add(UserItem(d['text'] as String? ?? '', imageCount: ((d['images'] as List?) ?? const []).length));
        running = true;
      case EventTypes.taskStarted:
        addInfo('后台任务 ${d['id']} 已启动：${d['command']}');
      case EventTypes.taskCompleted:
        addInfo('后台任务 ${d['id']} 已结束（退出码 ${d['exitCode']}${d['killed'] == true ? '，已终止' : ''}）');
      case EventTypes.assistantDelta:
        _currentAssistant().appendText(d['text'] as String? ?? '');
      case EventTypes.thinkingDelta:
        _currentAssistant().appendThinking(d['text'] as String? ?? '');
      case EventTypes.assistantMessage:
        final blocks = (d['blocks'] as List?) ?? const [];
        final text = blocks
            .whereType<Map>()
            .where((b) => b['type'] == 'text')
            .map((b) => b['text']?.toString() ?? '')
            .join('\n');
        final thinking = blocks
            .whereType<Map>()
            .where((b) => b['type'] == 'thinking')
            .map((b) => b['thinking']?.toString() ?? '')
            .join('\n');
        // 流式期间 tool_input_delta 可能已在当前 AssistantItem 之后插入 ToolItem，
        // 因此从末尾向前找尚未定稿的 AssistantItem，避免重复渲染思考/正文。
        AssistantItem? open;
        for (final it in items.reversed) {
          if (it is AssistantItem && !it.done) {
            open = it;
            break;
          }
          if (it is UserItem) break;
        }
        if (open != null) {
          // 流式增量已写入：保留增量文本（通常与最终文本一致），只补齐缺失
          if (open.text.isEmpty && text.isNotEmpty) open.text = text;
          if (open.thinking.isEmpty && thinking.isNotEmpty) open.thinking = thinking;
          open.done = true;
        } else {
          final a = AssistantItem()
            ..text = text
            ..thinking = thinking
            ..done = true;
          items.add(a);
        }
      case EventTypes.toolInputDelta:
        final id = d['id'] as String? ?? '';
        final name = d['name'] as String? ?? '';
        final index = (d['index'] as num?)?.toInt();
        ToolItem? item;
        for (final t in items.whereType<ToolItem>().toList().reversed) {
          if (t.status != 'streaming') continue;
          if ((id.isNotEmpty && t.id == id) || (index != null && t.streamIndex == index)) {
            item = t;
            break;
          }
        }
        if (item == null) {
          item = ToolItem(
            id: id.isEmpty ? 'stream-${index ?? 0}' : id,
            name: name.isEmpty ? '…' : name,
            summary: '',
            status: 'streaming',
          )..streamIndex = index;
          items.add(item);
        }
        if (name.isNotEmpty && (item.name == '…' || item.name.isEmpty)) item.name = name;
        item.rawInput += d['delta'] as String? ?? '';
        final partial = partialToolSummary(item.name, item.rawInput);
        if (partial.isNotEmpty) item.summary = partial;
      case EventTypes.toolCall:
        final diff = (d['diff'] as Map?)?.cast<String, dynamic>();
        final id = d['id'] as String? ?? '';
        final name = d['name'] as String? ?? '?';
        final summary =
            toolSummary(name, (d['input'] as Map?)?.cast<String, dynamic>() ?? const {});
        ToolItem? streaming;
        for (final t in items.whereType<ToolItem>().toList().reversed) {
          if (t.status != 'streaming') continue;
          if (t.id == id) {
            streaming = t;
            break;
          }
          if (streaming == null && (t.name == name || t.name == '…')) streaming = t;
        }
        if (streaming != null) {
          streaming
            ..id = id
            ..name = name
            ..summary = summary
            ..status = 'running'
            ..diffOld = diff?['old'] as String?
            ..diffNew = diff?['new'] as String?
            ..isNewFile = diff?['new_file'] as bool? ?? false;
        } else {
          items.add(ToolItem(
            id: id,
            name: name,
            summary: summary,
            diffOld: diff?['old'] as String?,
            diffNew: diff?['new'] as String?,
            isNewFile: diff?['new_file'] as bool? ?? false,
          ));
        }
      case EventTypes.toolResult:
        final id = d['id'] as String? ?? '';
        final item = items.whereType<ToolItem>().where((t) => t.id == id && t.status == 'running').lastOrNull;
        if (item != null) {
          item.status = d['isError'] == true ? 'error' : 'done';
          item.content = d['content'] as String? ?? '';
          item.durationMs = (d['durationMs'] as num?)?.toInt() ?? 0;
        }
      case EventTypes.toolProgress:
        final id = d['id'] as String? ?? '';
        final item = items.whereType<ToolItem>().where((t) => t.id == id && t.status == 'running').lastOrNull;
        if (item != null) {
          item.progressLine = (d['line'] as num?)?.toInt();
          item.progressTotal = (d['total'] as num?)?.toInt();
        }
      case EventTypes.info:
        addInfo(d['message'] as String? ?? '');
      case EventTypes.error:
        addInfo(d['message'] as String? ?? 'unknown error', error: true);
        running = false;
        for (final a in items.whereType<AssistantItem>()) {
          if (!a.done) a.done = true;
        }
      case EventTypes.contextCompacted:
        addInfo('上下文已压缩：移除 ${d['removed'] ?? '?'} 条历史消息，保留摘要');
      case EventTypes.cancelled:
        running = false;
        addInfo('已取消当前任务');
      case EventTypes.turnCompleted:
        running = false;
        for (final item in items.reversed) {
          if (item is AssistantItem) {
            item.done = true;
            break;
          }
          if (item is UserItem) break;
        }
      case EventTypes.sessionStarted:
      case EventTypes.sessionForked:
      case EventTypes.rewound:
        break;
      default:
        break;
    }
  }

  List<String> _wrapPrefixed(String text, String firstPrefix, String contPrefix, int width) {
    final prefixWidth = displayWidth(firstPrefix);
    final inner = (width - prefixWidth).clamp(8, 4000);
    final wrapped = wrapToWidth(text, inner);
    final out = <String>[];
    for (var i = 0; i < wrapped.length; i++) {
      out.add('${i == 0 ? firstPrefix : contPrefix}${wrapped[i]}');
    }
    if (out.isEmpty) out.add(firstPrefix);
    return out;
  }

  List<String> _renderUser(UserItem item, int width, Theme theme) {
    final badge = item.imageCount > 0 ? '  [图片 x${item.imageCount}]' : '';
    final marker = theme.primary(theme.bold('❯'));
    return _wrapPrefixed('${item.text}$badge', '$marker ', '  ', width);
  }

  static const _thinkingFrames = ['✻', '✶', '✷', '✸', '✹', '✺', '✹', '✸'];

  /// 流式阶段旋转的思考图标（frame 来自界面刷新计时器）。
  static String thinkingGlyph(int frame) => _thinkingFrames[frame % _thinkingFrames.length];

  List<String> _renderAssistant(AssistantItem a, int width, Theme theme, {int frame = 0}) {
    final out = <String>[];
    final avail = width - 2 > 8 ? width - 2 : 8;
    final thinking = a.thinking.trim();
    final hasText = a.text.trim().isNotEmpty;
    // 思考过程始终显示在正文之前；流式阶段实时跟随生成，结束后显示完成态
    if (thinking.isEmpty) {
      if (!hasText) {
        if (!a.done) out.add(theme.subtle('${thinkingGlyph(frame)} 思考中…'));
        return out;
      }
    } else {
      out.addAll(_thinkingBlock(thinking, width, theme, streaming: !a.done, frame: frame));
      if (hasText) out.add('');
    }
    if (!hasText) return out;
    final md = renderMarkdown(a.text, avail, theme);
    final dot = theme.ok(theme.bold('●'));
    for (var i = 0; i < md.length; i++) {
      final prefix = i == 0 ? '$dot ' : '  ';
      final suffix = (i == md.length - 1 && !a.done) ? theme.primary('▍') : '';
      out.add(truncateToWidth('$prefix${md[i]}$suffix', width, preserveAnsi: true));
    }
    return out;
  }

  /// 思考过程展示：标题行 + 最多 8 行预览（约 1600 字）。
  /// 流式阶段显示最近的内容（跟随生成），结束后显示开头的内容。
  List<String> _thinkingBlock(String thinking, int width, Theme theme, {required bool streaming, int frame = 0}) {
    final avail = width - 2 > 8 ? width - 2 : 8;
    final out = <String>[];
    final chars = thinking.length;
    if (streaming) {
      final glyph = thinkingGlyph(frame);
      out.add(truncateToWidth('${theme.primary('$glyph 思考中…')}${theme.subtle('  已思考 $chars 字')}', width, preserveAnsi: true));
    } else {
      out.add(truncateToWidth(theme.subtle('✻ 已思考 $chars 字'), width, preserveAnsi: true));
    }
    const maxLines = 8;
    const maxChars = 1600;
    var source = thinking;
    var omittedHead = false;
    var omittedTail = false;
    if (source.length > maxChars) {
      if (streaming) {
        source = source.substring(source.length - maxChars);
        omittedHead = true;
      } else {
        source = source.substring(0, maxChars);
        omittedTail = true;
      }
    }
    var wrapped = wrapToWidth(source.replaceAll(RegExp(r'\n{3,}'), '\n\n'), avail);
    if (wrapped.length > maxLines) {
      if (streaming) {
        wrapped = wrapped.sublist(wrapped.length - maxLines);
        omittedHead = true;
      } else {
        wrapped = wrapped.take(maxLines).toList();
        omittedTail = true;
      }
    }
    if (omittedHead) out.add(theme.subtle('  …'));
    for (final l in wrapped) {
      final trimmed = l.trimRight();
      if (trimmed.isEmpty) {
        out.add('');
        continue;
      }
      out.add(truncateToWidth('  ${theme.subtle(trimmed)}', width, preserveAnsi: true));
    }
    if (omittedTail) out.add(theme.subtle('  …'));
    return out;
  }

  /// 工具输出内容按行拆开，去掉开头多余空行（避免 Bash 输出以换行开头时预览只剩空白）。
  List<String> _contentLines(String raw) {
    final cleaned = raw.replaceAll('\r\n', '\n').replaceFirst(RegExp(r'^\n+'), '');
    if (cleaned.trim().isEmpty) return const [];
    return cleaned.trimRight().split('\n');
  }

  /// 渲染工具输出预览。
  /// [wrap] 为 false（折叠预览）时每个源行只占一行、超出宽度用省略号截断；
  /// 为 true（Ctrl+O 展开）时才按宽度折行，避免长单行命令输出把整屏撑满。
  List<String> _detail(String firstPrefix, String contPrefix, List<String> lines, int width, Theme theme,
      {bool error = false, bool wrap = false}) {
    final out = <String>[];
    final avail = width - displayWidth(firstPrefix) > 8 ? width - displayWidth(firstPrefix) : 8;
    for (var i = 0; i < lines.length; i++) {
      final prefix = i == 0 ? firstPrefix : contPrefix;
      final styled = error ? theme.err(lines[i]) : theme.subtle(lines[i]);
      if (wrap) {
        final wrapped = wrapToWidth(styled, avail);
        for (var k = 0; k < wrapped.length; k++) {
          out.add('${k == 0 ? prefix : contPrefix}${wrapped[k]}');
        }
      } else {
        out.add('$prefix${truncateToWidth(styled, avail, preserveAnsi: true)}');
      }
    }
    return out;
  }

  List<String> _renderTool(ToolItem t, int width, Theme theme, bool expandAll) {
    final glyph = switch (t.status) {
      'running' => theme.primary('⏺'),
      'error' => theme.err('✗'),
      _ => theme.ok('✓'),
    };
    final duration = t.status == 'running' ? '' : theme.subtle(' · ${t.durationMs}ms');
    final head = '$glyph ${theme.bold(t.name)}${t.summary.isEmpty ? '' : '(${theme.subtle(t.summary)})'}$duration';
    final out = <String>[truncateToWidth(head, width, preserveAnsi: true)];
    final branch = '  ${theme.fg(theme.border, '⎿')} ';
    final cont = '    ';

    if (t.status == 'streaming') {
      out.addAll(_renderStreamingTool(t, width, theme, expandAll));
      return out;
    }

    if (t.hasDiff && t.status == 'running') {
      out.addAll(_renderLiveWrite(t, width, theme, expandAll));
      return out;
    }

    if (t.hasDiff && t.status != 'running') {
      if (t.status == 'error') {
        final all = _contentLines(t.content);
        final errLines = all.isEmpty ? const ['操作失败'] : (expandAll ? all : all.where((l) => l.trim().isNotEmpty).take(4).toList());
        out.addAll(_detail(branch, cont, errLines, width, theme, error: true, wrap: expandAll));
        return out;
      }
      final diffLines = renderDiffLines(
        t.diffOld ?? '',
        t.diffNew!,
        width: width - 2,
        theme: theme,
        maxChanges: expandAll ? 10000 : 8,
        expand: expandAll,
        newFile: t.isNewFile,
      );
      if (t.isNewFile) {
        final added = diffLines.length;
        final info = '新建文件（${diffLines.length >= (expandAll ? 10000 : 8) ? '…' : ''}${added > 0 ? _countAdded(t.diffNew!) : 0} 行）';
        if (!expandAll && added > 8) {
          out.add('$branch${theme.subtle(info)}');
        }
      }
      for (final l in diffLines) {
        out.add(truncateToWidth('  $l', width, preserveAnsi: true));
      }
      if (diffLines.isEmpty) {
        out.add('$branch${theme.subtle('无内容变化')}');
      }
      return out;
    }

    if (t.status == 'running') return out;
    final content = t.content.trimRight();
    if (t.status == 'error') {
      final all = _contentLines(content);
      if (all.isEmpty) {
        out.add('$branch${theme.err('操作失败')}');
        return out;
      }
      final limit = expandAll ? 30 : 4;
      final nonEmpty = all.where((l) => l.trim().isNotEmpty).toList();
      final lines = expandAll ? all.take(limit).toList() : nonEmpty.take(limit).toList();
      out.addAll(_detail(branch, cont, lines, width, theme, error: true, wrap: expandAll));
      if (nonEmpty.length > limit && !expandAll) {
        out.add('    ${theme.err('… +${nonEmpty.length - limit} 行（Ctrl+O 展开）')}');
      }
      return out;
    }
    if (content.isEmpty) return out;
    final all = _contentLines(content);
    final nonEmpty = all.where((l) => l.trim().isNotEmpty).toList();
    if (nonEmpty.isEmpty) return out;

    if (t.name == 'Read') {
      final lineCount = RegExp(r'^\s*\d+\t', multiLine: true).allMatches(content).length;
      if (!expandAll) {
        out.add('$branch${theme.subtle('读取 $lineCount 行（Ctrl+O 展开）')}');
        return out;
      }
      const limit = 80;
      final lines = all.take(limit).toList();
      out.addAll(_detail(branch, cont, lines, width, theme, wrap: true));
      if (all.length > limit) out.add('    ${theme.subtle('… +${all.length - limit} 行')}');
      return out;
    }
    if (t.name == 'TodoWrite') {
      out.add('$branch${theme.subtle('任务清单已更新')}');
      return out;
    }
    if (t.name == 'Glob' || t.name == 'Grep') {
      final meta = t.name == 'Glob' ? '共 ${nonEmpty.length} 个文件' : '匹配 ${nonEmpty.length} 行';
      final limit = expandAll ? 30 : 3;
      out.add('$branch${theme.subtle('$meta${nonEmpty.length > limit && !expandAll ? '（Ctrl+O 展开）' : ''}')}');
      final source = expandAll ? all : nonEmpty;
      out.addAll(_detail(branch, cont, source.take(limit).toList(), width, theme, wrap: expandAll));
      if (nonEmpty.length > limit) out.add('    ${theme.subtle('… +${nonEmpty.length - limit} 行${expandAll ? '' : '（Ctrl+O 展开）'}')}');
      return out;
    }
    // Task / Bash / WebFetch / Skill 等：折叠时每个输出行占一行（超宽截断），展开时折行显示
    final limit = expandAll ? 30 : 3;
    final source = expandAll ? all : nonEmpty;
    out.addAll(_detail(branch, cont, source.take(limit).toList(), width, theme, wrap: expandAll));
    if (nonEmpty.length > limit) out.add('    ${theme.subtle('… +${nonEmpty.length - limit} 行${expandAll ? '' : '（Ctrl+O 展开）'}')}');
    return out;
  }

  int _countAdded(String text) {
    final lines = text.replaceAll('\r\n', '\n').split('\n');
    return lines.isNotEmpty && lines.last.isEmpty ? lines.length - 1 : lines.length;
  }

  /// 模型流式生成工具参数期间的实时预览：Write/Edit 逐行显示已到达的内容，
  /// 其他工具显示已接收的参数字符数。
  List<String> _renderStreamingTool(ToolItem t, int width, Theme theme, bool expandAll) {
    final out = <String>[];
    final branch = '  ${theme.fg(theme.border, '⎿')} ';
    String? content;
    var verb = '正在生成写入内容';
    if (t.name == 'Write') {
      content = extractPartialJsonString(t.rawInput, 'content');
    } else if (t.name == 'Edit') {
      content = extractPartialJsonString(t.rawInput, 'new_string');
      verb = '正在生成编辑内容';
    } else if (t.name == 'MultiEdit') {
      final vals = extractPartialJsonStrings(t.rawInput, 'new_string');
      content = vals.isEmpty ? null : vals.join('\n');
      verb = '正在生成编辑内容';
    } else if (t.name == 'PreciseEdit') {
      content = extractPartialJsonString(t.rawInput, 'new_text');
      verb = '正在生成编辑内容';
    }
    if (content == null) {
      out.add('$branch${theme.subtle('正在生成参数…（已接收 ${t.rawInput.length} 字符）')}');
      return out;
    }
    final raw = content.replaceAll('\r\n', '\n');
    final all = raw.split('\n');
    final lines = all.isNotEmpty && all.last.isEmpty ? all.sublist(0, all.length - 1) : all;
    final total = lines.length;
    final cap = expandAll ? 10000 : 8;
    final start = total > cap ? total - cap : 0;
    if (start > 0) {
      out.add('  ${theme.subtle('⋮ 前面 $start 行已折叠，自动跟随当前行')}');
    }
    final avail = width - 4 > 8 ? width - 4 : 8;
    for (var i = start; i < total; i++) {
      final isLast = i == total - 1;
      final wrapped = lines[i].isEmpty ? const [''] : wrapToWidth(lines[i].replaceAll('\t', '  '), avail);
      for (var k = 0; k < wrapped.length; k++) {
        final cursor = isLast && k == wrapped.length - 1 ? theme.primary('▍') : '';
        final text = k == 0 ? '${theme.ok('+')} ${theme.ok(wrapped[k])}$cursor' : '  ${theme.ok(wrapped[k])}$cursor';
        out.add(truncateToWidth('  $text', width, preserveAnsi: true));
      }
    }
    final window = start > 0 ? '（显示第 ${start + 1}–$total 行）' : '';
    out.add('  ${theme.subtle('$verb：第 $total 行$window · 已接收 ${t.rawInput.length} 字符')}');
    return out;
  }

  /// 运行中的 Write / Edit 实时展示：已写入的行逐行出现；
  /// 当已写入行数超过显示上限时，窗口自动滚动显示最新的 [cap] 行并标出当前写到第几行。
  List<String> _renderLiveWrite(ToolItem t, int width, Theme theme, bool expandAll) {
    final out = <String>[];
    final raw = (t.diffNew ?? '').replaceAll('\r\n', '\n');
    final all = raw.isEmpty ? const <String>[] : raw.split('\n');
    final lines = all.isNotEmpty && all.last.isEmpty ? all.sublist(0, all.length - 1) : all;
    final total = t.progressTotal ?? lines.length;
    final written = (t.progressLine ?? 0).clamp(0, lines.length);
    final verb = t.name == 'Write' ? '正在写入' : '正在编辑';
    final branch = '  ${theme.fg(theme.border, '⎿')} ';
    if (written == 0 && total == 0) {
      out.add('$branch${theme.subtle('$verb…')}');
      return out;
    }
    if (written == 0) {
      out.add('$branch${theme.subtle('$verb 第 0/$total 行')}');
      return out;
    }
    final cap = expandAll ? 10000 : 8;
    final start = written > cap ? written - cap : 0;
    final end = written;
    if (start > 0) {
      out.add('  ${theme.subtle('⋮ 前面 $start 行已折叠，自动跟随当前行')}');
    }
    final avail = width - 4 > 8 ? width - 4 : 8;
    for (var i = start; i < end && i < lines.length; i++) {
      final wrapped = lines[i].isEmpty ? const [''] : wrapToWidth(lines[i].replaceAll('\t', '  '), avail);
      for (var k = 0; k < wrapped.length; k++) {
        final content = k == 0 ? '${theme.ok('+')} ${theme.ok(wrapped[k])}' : '  ${theme.ok(wrapped[k])}';
        out.add(truncateToWidth('  $content', width, preserveAnsi: true));
      }
    }
    final window = start > 0 ? '（显示第 ${start + 1}–${end.clamp(0, lines.length)} 行）' : '';
    out.add('  ${theme.subtle('$verb：第 $written/$total 行$window')}');
    return out;
  }

  /// 渲染完整 transcript 为终端行（每行不含换行符，宽度不超过 width）。
  /// [frame] 驱动流式阶段的思考图标动画（默认 0）。
  List<String> renderLines(int width, Theme theme, {bool expandTools = false, int frame = 0}) {
    final lines = <String>[];
    TuiItem? prev;
    for (final item in items) {
      // 思考过程结束后空一行再显示后续内容（工具调用 / 文本 / 下一条消息）
      final afterThinking = prev is AssistantItem && prev.done && prev.thinking.trim().isNotEmpty;
      // 条目间距：工具卡片与提示紧跟其所属块，其余条目之间空一行
      final noBlank = !afterThinking &&
          ((item is ToolItem) || (item is InfoItem && prev is ToolItem) || (prev is InfoItem && item is ToolItem));
      if (lines.isNotEmpty && !noBlank) lines.add('');
      switch (item) {
        case UserItem():
          lines.addAll(_renderUser(item, width, theme));
        case AssistantItem():
          lines.addAll(_renderAssistant(item, width, theme, frame: frame));
        case ToolItem():
          lines.addAll(_renderTool(item, width, theme, expandTools));
        case InfoItem():
          final prefix = item.isError ? '✗ ' : '· ';
          final content = item.isError ? theme.err('$prefix${item.text}') : theme.subtle('$prefix${item.text}');
          lines.addAll(wrapToWidth(content, width));
      }
      prev = item;
    }
    return lines;
  }
}
