import 'dart:io';

import '../core/events.dart';
import '../core/models.dart';

enum DecisionKind { allow, ask, deny }

class PermissionDecision {
  final DecisionKind kind;
  final String reason;
  final String target;

  /// 模型在工具参数 description 里提供的一句话说明（展示在审批弹窗，便于用户理解要做什么）。
  final String? modelNote;
  const PermissionDecision(this.kind, this.reason, this.target, {this.modelNote});
  bool get isAllowed => kind == DecisionKind.allow;
  bool get isDenied => kind == DecisionKind.deny;
}

class PermissionRule {
  final String tool; // 工具名或 * 通配
  final String? targetPattern; // 目标 glob，如 "git *"；null 表示任意
  final DecisionKind action;
  final String source; // user | project | local | session
  const PermissionRule({
    required this.tool,
    this.targetPattern,
    required this.action,
    this.source = 'session',
  });

  bool matches(String toolName, String target) {
    if (tool != '*' && tool != toolName) return false;
    if (targetPattern == null || targetPattern == '*') return true;
    return globToRegExp(targetPattern!).hasMatch(target);
  }

  Map<String, dynamic> toJson() => {
        'tool': tool,
        if (targetPattern != null) 'target': targetPattern,
        'action': action.name,
        'source': source,
      };

  factory PermissionRule.fromJson(Map<String, dynamic> j) => PermissionRule(
        tool: j['tool'] as String? ?? '*',
        targetPattern: j['target'] as String?,
        action: DecisionKind.values.firstWhere((a) => a.name == j['action'],
            orElse: () => DecisionKind.ask),
        source: j['source'] as String? ?? 'project',
      );

  /// 解析 "Bash(git *)" / "Read" / "Bash" 形式的规则字符串。
  factory PermissionRule.parse(String text, String action, {String source = 'project'}) {
    final m = RegExp(r'^([A-Za-z0-9_]+)(?:\((.*)\))?$').firstMatch(text.trim());
    final kind = DecisionKind.values.firstWhere((a) => a.name == action,
        orElse: () => DecisionKind.ask);
    if (m == null) {
      return PermissionRule(tool: text.trim(), action: kind, source: source);
    }
    return PermissionRule(
      tool: m.group(1)!,
      targetPattern: m.group(2),
      action: kind,
      source: source,
    );
  }
}

/// 简单的 * 通配 glob → 正则（支持 * 与 ?，其余字符转义）。
RegExp globToRegExp(String glob, {bool caseSensitive = true}) {
  final sb = StringBuffer('^');
  for (final r in glob.runes) {
    final c = String.fromCharCode(r);
    switch (c) {
      case '*':
        sb.write('.*');
      case '?':
        sb.write('.');
      default:
        sb.write(RegExp.escape(c));
    }
  }
  sb.write(r'$');
  return RegExp(sb.toString(), caseSensitive: caseSensitive, dotAll: true);
}

/// 危险命令检测（Bash / Shell）。
final List<({RegExp re, String reason})> _dangerousCommands = [
  (re: RegExp(r'\brm\s+(-[a-zA-Z]*[rf][a-zA-Z]*\s+)+(/|~|\$HOME)(\s|$|\*)'), reason: '递归删除根目录或家目录'),
  (re: RegExp(r'\bmkfs(\.\w+)?\b'), reason: '格式化文件系统'),
  (re: RegExp(r'\bdd\b.*\bof=/dev/'), reason: '直接写块设备'),
  (re: RegExp(r'>\s*/dev/(sd|nvme|disk)'), reason: '覆盖磁盘设备'),
  (re: RegExp(r':\(\)\s*\{\s*:\s*\|\s*:\s*&\s*\}\s*;\s*:'), reason: 'fork bomb'),
  (re: RegExp(r'\b(shutdown|reboot|halt|poweroff)\b'), reason: '关闭或重启系统'),
  (re: RegExp(r'\b(curl|wget)\b[^|]*\|\s*(sudo\s+)?(sh|bash|zsh|pwsh|powershell)\b'), reason: '下载并直接执行脚本'),
  (re: RegExp(r'\b(chmod|chown)\s+-R\s+\S+\s+(/|~)(\s|$)'), reason: '递归修改根目录权限'),
  (re: RegExp(r'\bformat\s+[a-zA-Z]:', caseSensitive: false), reason: '格式化磁盘'),
  (re: RegExp(r'\bRemove-Item\b.*-Recurse.*\b(C:\\|~|\$HOME)\b', caseSensitive: false), reason: '递归删除根目录或家目录'),
];

String? detectDangerousCommand(String command) {
  for (final d in _dangerousCommands) {
    if (d.re.hasMatch(command)) return d.reason;
  }
  return null;
}

/// 规范化并解析路径（处理 ..、符号链接；目标不存在时解析最近的已存在祖先）。
String resolvePath(String cwd, String path) {
  final p = path.startsWith('/') || RegExp(r'^[A-Za-z]:[\\/]').hasMatch(path) || path.startsWith(r'\\')
      ? path
      : '$cwd${Platform.pathSeparator}$path';
  final abs = File(p).absolute.path;
  try {
    if (FileSystemEntity.isLinkSync(abs)) return File(abs).resolveSymbolicLinksSync();
  } on FileSystemException {
    // 不是链接或无法读取，继续规范化
  }
  try {
    return File(abs).resolveSymbolicLinksSync();
  } on FileSystemException {
    // 目标可能不存在：向上找最近存在的祖先再拼接
    var dir = Directory(abs);
    final tail = <String>[];
    while (true) {
      try {
        if (dir.existsSync()) break;
      } on FileSystemException {
        break;
      }
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      tail.insert(0, dir.uri.pathSegments.where((s) => s.isNotEmpty).last);
      dir = parent;
    }
    try {
      final base = dir.resolveSymbolicLinksSync();
      return [base, ...tail].join(Platform.pathSeparator).replaceAll('/', Platform.pathSeparator);
    } on FileSystemException {
      return abs;
    }
  }
}

bool isWithinDirectory(String root, String path) {
  final r = resolvePath(root, '.');
  final p = resolvePath(r, path);
  final sep = Platform.pathSeparator;
  final normR = r.endsWith(sep) ? r : '$r$sep';
  final caseInsensitive = Platform.isWindows || Platform.isMacOS;
  final a = caseInsensitive ? normR.toLowerCase() : normR;
  final b = caseInsensitive ? p.toLowerCase() : p;
  return b == (caseInsensitive ? r.toLowerCase() : r) || b.startsWith(a);
}

/// 权限引擎：deny > ask > allow，规则之后再看模式与边界。
class PermissionEngine {
  PermissionMode mode;
  final List<PermissionRule> rules;
  final List<String> allowedDirs;
  final String cwd;
  final String Function(String path) resolve;
  final List<String> Function(String command)? extraDangerCheck;

  PermissionEngine({
    required this.cwd,
    this.mode = PermissionMode.defaultMode,
    List<PermissionRule>? rules,
    List<String>? allowedDirs,
    String Function(String path)? resolve,
    this.extraDangerCheck,
  })  : rules = rules ?? [],
        allowedDirs = allowedDirs ?? const [],
        resolve = resolve ?? ((p) => resolvePath(cwd, p));

  /// 计算工具调用的权限目标（用于展示与规则匹配）。
  String targetOf(String tool, Map<String, dynamic> input) {
    switch (tool) {
      case 'Bash':
      case 'Shell':
        return (input['command'] as String? ?? '').trim();
      case 'Read':
      case 'Write':
      case 'Edit':
      case 'MultiEdit':
      case 'NotebookEdit':
        final raw = (input['file_path'] ?? input['notebook_path'] ?? '') as String;
        return resolve(raw);
      case 'Glob':
      case 'Grep':
        return (input['path'] as String? ?? '.').toString();
      case 'WebFetch':
        return input['url'] as String? ?? '';
      default:
        return '';
    }
  }

  bool _inWritableZone(String absPath) {
    if (isWithinDirectory(cwd, absPath)) return true;
    for (final d in allowedDirs) {
      if (isWithinDirectory(d, absPath)) return true;
    }
    return false;
  }

  /// 权限评估。若模型在工具参数中提供了 description，会作为 modelNote 附带在结果上。
  PermissionDecision evaluate(ToolSpec spec, Map<String, dynamic> input) {
    final raw = input['description'];
    final note = raw is String && raw.trim().isNotEmpty ? raw.trim() : null;
    final d = _evaluateCore(spec, input);
    if (note == null || d.modelNote != null) return d;
    return PermissionDecision(d.kind, d.reason, d.target, modelNote: note);
  }

  PermissionDecision _evaluateCore(ToolSpec spec, Map<String, dynamic> input) {
    final target = targetOf(spec.name, input);
    final isWrite = spec.risk == Risk.write;
    final outsideWorkspace =
        (spec.name == 'Write' || spec.name == 'Edit' || spec.name == 'MultiEdit' || spec.name == 'NotebookEdit') &&
            !_inWritableZone(target);

    final matched = rules.where((r) => r.matches(spec.name, target)).toList();
    final deny = matched.where((r) => r.action == DecisionKind.deny).firstOrNull;
    if (deny != null) {
      return PermissionDecision(DecisionKind.deny, '规则禁止（${deny.source}: ${deny.tool}）', target);
    }

    if (mode == PermissionMode.plan && !spec.isReadOnly) {
      return PermissionDecision(DecisionKind.deny, 'plan 模式只允许只读工具', target);
    }

    if (spec.risk == Risk.exec) {
      final danger = detectDangerousCommand(target);
      if (danger != null) {
        return PermissionDecision(DecisionKind.ask, '危险命令：$danger', target);
      }
    }

    // 4. bypass 模式：除 deny 与越界写外放行
    if (mode == PermissionMode.bypassPermissions) {
      if (outsideWorkspace) {
        return PermissionDecision(DecisionKind.ask, '写入工作区之外：$target', target);
      }
      return PermissionDecision(DecisionKind.allow, 'bypassPermissions 模式', target);
    }

    // 5. 显式 ask / allow 规则
    final askRule = matched.where((r) => r.action == DecisionKind.ask).firstOrNull;
    final allowRule = matched.where((r) => r.action == DecisionKind.allow).firstOrNull;
    if (askRule != null) {
      return PermissionDecision(DecisionKind.ask, '规则要求确认（${askRule.source}）', target);
    }
    if (allowRule != null) {
      if (outsideWorkspace) {
        return PermissionDecision(DecisionKind.ask, '写入工作区之外：$target', target);
      }
      return PermissionDecision(DecisionKind.allow, '规则允许（${allowRule.source}）', target);
    }

    // 6. 工作区边界（越界写永远询问）
    if (outsideWorkspace) {
      return PermissionDecision(DecisionKind.ask, '写入工作区之外：$target', target);
    }

    // 7. auto 模式：非高危的操作全部自动通过（高危命令已在第 3 步转为 ask，deny 规则已在第 1 步处理）
    if (mode == PermissionMode.auto) {
      return PermissionDecision(DecisionKind.allow, 'auto 模式：非高危操作自动通过', target);
    }

    // 8. 默认策略
    switch (spec.risk) {
      case Risk.readOnly:
        return PermissionDecision(DecisionKind.allow, '只读工具', target);
      case Risk.write:
        if (isWrite && mode == PermissionMode.acceptEdits) {
          return PermissionDecision(DecisionKind.allow, 'acceptEdits 模式', target);
        }
        return PermissionDecision(DecisionKind.ask, '需要确认写入', target);
      case Risk.exec:
      case Risk.network:
      case Risk.delegate:
        return PermissionDecision(DecisionKind.ask, '需要确认执行', target);
    }
  }

  PermissionRule addSessionAllow(String tool, String target) {
    String? pattern;
    if (tool == 'Bash' || tool == 'Shell') {
      // 允许前缀：命令第一个词 + *
      final first = target.trim().split(RegExp(r'\s+')).firstOrNull ?? '';
      pattern = first.isEmpty ? null : '$first *';
    }
    final rule = PermissionRule(
      tool: tool,
      targetPattern: pattern,
      action: DecisionKind.allow,
      source: 'session',
    );
    rules.insert(0, rule);
    return rule;
  }
}
