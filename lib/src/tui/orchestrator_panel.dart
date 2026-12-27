import 'dart:math';

import '../core/events.dart';
import '../orchestrator/orchestrator.dart';
import 'screen.dart';
import 'transcript.dart' show toolSummary;
import 'width.dart';

/// 每个子代理卡片在侧边栏中的行范围（[start]、[end] 为包含边界的面板内行号）。
class OrchestratorCardHit {
  final String id;
  final int start;
  final int end;
  const OrchestratorCardHit(this.id, this.start, this.end);
}

class OrchestratorPanel {
  final List<String> lines;
  final List<OrchestratorCardHit> hits;
  const OrchestratorPanel(this.lines, this.hits);
}

/// Orchestrator 右侧子代理面板宽度（含左侧竖分隔线）；终端过窄时返回 0，退回顶部标签栏。
int orchestratorSidebarWidth(int cols) {
  if (cols < 84) return 0;
  return (cols * 0.36).round().clamp(30, 44);
}

const int _cLabel = 244; // #808080 标签弱化
const int _cContent = 252; // #d0d0d0 内容
const int _cDim = 241; // 次级说明 / 耗时
const int _cBlue = 75; // #5fafff 强调蓝
const int _cBlueBright = 39; // #00afff 选中竖条
const int _cAmber = 214; // #ffaf00 运行中
const int _cGreen = 114; // #87d787 完成
const int _cRed = 203; // #ff5f5f 出错
const int _cCardBg = 236; // #303030 卡片背景
const int _cPillFg = 153; // #afd7ff 徽章文字
const int _cPillBg = 24; // #005f87 徽章背景

/// 生成右侧 Orchestrator 子代理组件面板：
/// 外框标题（ORCHESTRATOR + 子代理数量徽章）→ 主会话信息卡（愿望/权限两列）→
/// 每个子代理一张嵌套卡片（左侧选中竖条、标题行含状态与耗时、角色/状态/文件两列）。
OrchestratorPanel buildOrchestratorPanel({
  required List<OrchestratorAgent> agents,
  required String wish,
  required String? viewingId,
  required String permissionLabel,
  required int width,
  required int maxRows,
  required Theme theme,
  required int tick,
}) {
  if (width < 18 || maxRows <= 0) return const OrchestratorPanel([], []);
  final lines = <String>[];
  final hits = <OrchestratorCardHit>[];

  bool add(String line) {
    if (lines.length >= maxRows) return false;
    lines.add(line);
    return true;
  }

  final color = theme.color;
  String fg(int c, String s) => color ? '\x1b[38;5;${c}m$s\x1b[0m' : s;
  String bold(String s) => color ? '\x1b[1m$s\x1b[0m' : s;
  String italic(String s) => color ? '\x1b[3m$s\x1b[0m' : s;
  String bg(int c, String s) {
    if (!color) return s;
    final code = '\x1b[48;5;${c}m';
    return '$code${s.replaceAll('\x1b[0m', '\x1b[0m$code')}\x1b[0m';
  }

  String pill(String text, {int fgColor = _cPillFg, int bgColor = _cPillBg}) {
    if (!color) return '[$text]';
    return '\x1b[48;5;${bgColor}m\x1b[38;5;${fgColor}m $text \x1b[0m';
  }

  /// 一行卡片内容：左侧选中竖条 + 1 空格 + 内容（按内部宽度裁剪/补满），整行铺卡片背景。
  String cardRow(String stylizedContent, {required bool selected, int barWidth = 1}) {
    final inner = width - 2;
    final clipped = truncateToWidth(stylizedContent, inner, preserveAnsi: true);
    final padded = padToWidth(clipped, inner, ellipsis: ' ');
    final bar = selected ? fg(_cBlueBright, '▌') : ' ';
    return bg(_cCardBg, '$bar $padded');
  }

  /// 两列行：左侧固定宽度弱化标签，右侧内容单行省略。
  String labelRow(String label, String styledContent, {required bool selected}) {
    final inner = width - 2;
    const labelW = 4;
    final contentW = max(4, inner - labelW - 1);
    final content = padToWidth(truncateToWidth(styledContent, contentW, preserveAnsi: true), contentW, ellipsis: ' ');
    return cardRow('${fg(_cLabel, padToWidth(label, labelW))} $content', selected: selected);
  }

  // ---------- 顶部标题：ORCHESTRATOR + 子代理数量徽章 ----------
  final countPlain = ' ${agents.length} 子代理 ';
  final countPill = pill('${agents.length} 子代理');
  final leftPlain = ' ORCHESTRATOR $countPlain';
  final leftStyled = ' ${fg(_cBlue, bold('ORCHESTRATOR'))} $countPill';
  const rightPlain = '主会话 ';
  final rightStyled = viewingId == null ? fg(_cBlue, rightPlain) : fg(_cDim, rightPlain);
  final leftW = displayWidth(leftPlain);
  final rightW = displayWidth(rightPlain);
  String header;
  if (leftW + rightW + 1 <= width) {
    header = '$leftStyled${' ' * (width - leftW - rightW)}$rightStyled';
  } else {
    header = padToWidth(truncateToWidth(leftStyled, width, preserveAnsi: true), width, ellipsis: ' ');
  }
  add(header);
  if (maxRows == 1) return OrchestratorPanel(lines, hits);
  if (lines.length < maxRows) add(''); // 标题与主会话卡片之间空一行

  // ---------- 主会话卡片 ----------
  {
    final selected = viewingId == null;
    final start = lines.length;
    final wishPlain = wish.trim().isEmpty ? '等待输入愿望…' : wish.trim().replaceAll('\n', ' ');
    final rows = <String>[
      labelRow('愿望', fg(_cContent, wishPlain), selected: selected),
      labelRow('权限', '${pill(permissionLabel)} ${fg(_cDim, '· ${agents.length} 子代理')}', selected: selected),
    ];
    final needed = rows.length;
    if (lines.length + needed <= maxRows) {
      for (final r in rows) {
        add(r);
      }
      hits.add(OrchestratorCardHit('main', start, lines.length - 1));
      if (lines.length < maxRows) add('');
    }
  }

  if (agents.isEmpty) {
    add(padToWidth(fg(_cLabel, '  等待主代理拆解并派发子代理…'), width, ellipsis: ' '));
    return OrchestratorPanel(lines, hits);
  }

  // ---------- 子代理卡片 ----------
  for (var idx = 0; idx < agents.length; idx++) {
    final a = agents[idx];
    final selected = viewingId == a.id;
    final inner = width - 2;

    final dur = a.durationMs != null
        ? '${(a.durationMs! / 1000).toStringAsFixed(1)}s'
        : (a.startedAtMs != null && a.status == OrchestratorAgentStatus.running
            ? '${((DateTime.now().millisecondsSinceEpoch - a.startedAtMs!) / 1000).toStringAsFixed(1)}s'
            : '');
    final statusColor = switch (a.status) {
      OrchestratorAgentStatus.running => _cAmber,
      OrchestratorAgentStatus.done => _cGreen,
      OrchestratorAgentStatus.error => _cRed,
      OrchestratorAgentStatus.cancelled => _cLabel,
      OrchestratorAgentStatus.pending => _cLabel,
    };
    final statusPlain = '${a.statusIcon} ${a.statusLabel}${dur.isEmpty ? '' : ' · $dur'}';
    final statusStyled = '${fg(statusColor, '${a.statusIcon} ${a.statusLabel}')}${dur.isEmpty ? '' : fg(_cDim, ' · $dur')}';
    final leftTitle = '${a.index} ${a.name}';
    final titleAvail = max(4, inner - displayWidth(statusPlain) - 2);
    final titleShown = truncateToWidth(leftTitle, titleAvail, preserveAnsi: false);
    final titlePlainW = displayWidth(titleShown);
    final statusW = displayWidth(statusPlain);
    final titleLine =
        '${bold(fg(_cContent, titleShown))}${' ' * max(0, inner - titlePlainW - statusW)}$statusStyled';

    final rolePlain = a.role;
    final activity = describeAgentActivity(a);
    final activityLines = wrapToWidth(activity, max(4, inner - 5)).take(2).toList();
    String styleActivity(String text) {
      final t = text.trim();
      if (t.contains('等待权限')) return fg(_cAmber, text);
      if (t.contains('出错') || t.contains('失败')) return fg(_cRed, text);
      if (t.contains('思考中') || t.contains('生成回复') || t.contains('整理下一步') || t.contains('读取任务')) {
        const frames = ['⠋', '⠙', '⠹', '⠸', '⠼', '⠴', '⠦', '⠧', '⠇', '⠏'];
        final glyph = color ? fg(_cLabel, frames[tick % frames.length]) : '*';
        return '$glyph ${italic(fg(_cLabel, text))}';
      }
      if (t.contains('已完成')) {
        final i = t.indexOf('已完成');
        return '${fg(_cGreen, t.substring(0, i + 3))}${fg(_cDim, t.substring(i + 3))}';
      }
      return fg(_cContent, text);
    }

    final rows = <String>[
      cardRow(titleLine, selected: selected),
      labelRow('角色', fg(_cLabel, rolePlain), selected: selected),
      for (var i = 0; i < activityLines.length; i++)
        labelRow(i == 0 ? '状态' : '    ',
            i == 0 ? styleActivity(activityLines[i]) : fg(_cLabel, activityLines[i]),
            selected: selected),
      if (a.files.isNotEmpty)
        labelRow('文件', fg(_cContent, a.files.join(', ')), selected: selected),
    ];

    final needed = rows.length;
    if (lines.length + needed > maxRows) {
      final hidden = agents.length - idx;
      add(padToWidth(fg(_cLabel, '  … 还有 $hidden 个子代理'), width, ellipsis: ' '));
      break;
    }
    final start = lines.length;
    for (final r in rows) {
      add(r);
    }
    hits.add(OrchestratorCardHit(a.id, start, lines.length - 1));
    if (idx < agents.length - 1 && lines.length < maxRows) add('');
  }
  return OrchestratorPanel(lines, hits);
}

/// 子代理当前正在做什么（用于卡片摘要）。
String describeAgentActivity(OrchestratorAgent a) {
  switch (a.status) {
    case OrchestratorAgentStatus.pending:
      return '排队等待派发';
    case OrchestratorAgentStatus.done:
      return '已完成，等待主代理验收';
    case OrchestratorAgentStatus.error:
      final msg = (a.error ?? '未知错误').split('\n').first.trim();
      return msg.isEmpty ? '执行出错' : '出错：$msg';
    case OrchestratorAgentStatus.cancelled:
      return '已取消';
    case OrchestratorAgentStatus.running:
      break;
  }
  for (final e in a.events.reversed) {
    switch (e.type) {
      case EventTypes.permissionRequested:
        final tool = e.data['tool']?.toString() ?? '';
        final target = e.data['target']?.toString() ?? '';
        return '等待权限确认：$tool${target.isEmpty ? '' : ' → $target'}';
      case EventTypes.toolCall:
        final name = e.data['name']?.toString() ?? '工具';
        final input = (e.data['input'] as Map?)?.cast<String, dynamic>() ?? const {};
        return '$name(${toolSummary(name, input)})';
      case EventTypes.toolResult:
        final name = e.data['name']?.toString() ?? '工具';
        final err = e.data['isError'] == true;
        return '$name ${err ? '执行失败' : '已完成'}，继续推理中…';
      case EventTypes.thinkingDelta:
        return '思考中…';
      case EventTypes.assistantDelta:
        return '生成回复中…';
      case EventTypes.assistantMessage:
        return '整理下一步…';
      case EventTypes.userMessage:
        return '读取任务提示词…';
      default:
        break;
    }
  }
  return '运行中…';
}
