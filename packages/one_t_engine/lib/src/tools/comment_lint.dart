class JunkCommentFinding {
  final int line;
  final String comment;
  final String reason;
  const JunkCommentFinding({required this.line, required this.comment, required this.reason});
}

const Set<String> _codeExtensions = {
  '.dart', '.py', '.js', '.mjs', '.cjs', '.ts', '.tsx', '.jsx', '.go', '.rs', '.java', '.kt', '.kts',
  '.cs', '.c', '.h', '.cc', '.cpp', '.hpp', '.swift', '.rb', '.php', '.sh', '.bash', '.zsh', '.ps1',
  '.lua', '.scala', '.vue', '.svelte',
};

const Set<String> _hashCommentExtensions = {'.py', '.sh', '.bash', '.zsh', '.rb', '.ps1'};

const Set<String> _trivialComments = {
  '定义变量', '返回结果', '初始化', '初始化变量', '导入模块', '导入依赖', '结束', '开始', '获取', '获取数据',
  '设置', '设置属性', '创建', '创建对象', '调用', '调用方法', '循环', '循环遍历', '判断', '判断条件', '处理',
  '处理数据', '渲染', '声明', '声明变量', '主函数', '类定义', '全局变量', '构造函数', '默认值', '同上', '其他',
  '返回值', '方法', '函数', '类', '常量',
};

bool isCodeFile(String? path) {
  if (path == null) return true;
  final lower = path.toLowerCase();
  final dot = lower.lastIndexOf('.');
  if (dot < 0) return false;
  return _codeExtensions.contains(lower.substring(dot));
}

final RegExp _dividerPattern = RegExp(r'^[-=_*~#]{3,}.*[-=_*~#]{3,}$');
final RegExp _pureDecoration = RegExp(r'^[-=_*~#.。!！?？\s]+$');
final RegExp _commentedCodePattern = RegExp(
  r'^(if|else|for|while|switch|case|return|var|final|const|let|function|class|def|import|from|print|console\.|System\.|await|try|catch)\b',
);
final RegExp _codePunctuation = RegExp(r'[;{}]|=>|\(.*\)\s*$|[=]');

/// 检测代码中的垃圾注释：装饰性分隔注释、无信息量/复述代码的注释、被注释掉的废弃代码。
/// 仅检查代码文件；文档注释（`///`）与文件级注释不检查。
List<JunkCommentFinding> findJunkComments(String content, {String? filePath}) {
  if (!isCodeFile(filePath)) return const [];
  final ext = _extensionOf(filePath);
  final hashStyle = ext.isNotEmpty && _hashCommentExtensions.contains(ext);
  final findings = <JunkCommentFinding>[];
  final lines = content.replaceAll('\r\n', '\n').split('\n');
  for (var i = 0; i < lines.length; i++) {
    final body = _extractCommentBody(lines[i], hashStyle: hashStyle);
    if (body == null) continue;
    final finding = _classify(body);
    if (finding != null) {
      findings.add(JunkCommentFinding(line: i + 1, comment: lines[i].trim(), reason: finding));
    }
  }
  return findings;
}

String _extensionOf(String? path) {
  if (path == null) return '';
  final lower = path.toLowerCase();
  final slash = lower.lastIndexOf('/');
  final back = lower.lastIndexOf('\\');
  final base = slash > back ? slash : back;
  final dot = lower.lastIndexOf('.');
  if (dot <= base) return '';
  return lower.substring(dot);
}

String? _extractCommentBody(String raw, {required bool hashStyle}) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  if (trimmed.startsWith('#!')) return null;
  if (trimmed.startsWith('///')) return null;
  if (trimmed.startsWith('//')) return trimmed.substring(2).trim();
  if (trimmed.startsWith('/*')) {
    var body = trimmed.substring(2);
    if (body.endsWith('*/')) body = body.substring(0, body.length - 2);
    return body.replaceAll('*', ' ').trim();
  }
  if (hashStyle) {
    if (trimmed.startsWith('#')) return trimmed.substring(1).trim();
    return null;
  }
  // 行尾注释：只取字符串之外出现的 `//`
  final idx = _trailingCommentIndex(raw);
  if (idx >= 0) return raw.substring(idx + 2).trim();
  return null;
}

int _trailingCommentIndex(String line) {
  var quote = '';
  var escaped = false;
  for (var i = 0; i < line.length - 1; i++) {
    final c = line[i];
    if (quote.isNotEmpty) {
      if (escaped) {
        escaped = false;
      } else if (c == '\\') {
        escaped = true;
      } else if (c == quote) {
        quote = '';
      }
      continue;
    }
    if (c == '"' || c == "'" || c == '`') {
      quote = c;
      continue;
    }
    if (c == '/' && line[i + 1] == '/') return i;
  }
  return -1;
}

String? _classify(String body) {
  final compact = body.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (compact.isEmpty) return '空注释';
  if (_pureDecoration.hasMatch(compact)) return '无意义的分隔/占位注释';
  final noSpace = compact.replaceAll(' ', '');
  if (_dividerPattern.hasMatch(noSpace)) return '装饰性分隔注释（如 // ---------- 分区名 ----------）';
  final normalized = compact.replaceAll(RegExp(r'[\s。.,，!！?？:：;；]+'), '');
  if (_trivialComments.contains(normalized)) return '复述代码的无信息量注释';
  if (_commentedCodePattern.hasMatch(compact) && _codePunctuation.hasMatch(compact)) {
    return '被注释掉的废弃代码';
  }
  return null;
}

/// 若待写入内容包含垃圾注释，返回给模型的拒绝信息；否则返回 null。
String? junkCommentRejection(String content, String? filePath) {
  final findings = findJunkComments(content, filePath: filePath);
  if (findings.isEmpty) return null;
  final detail = findings
      .take(5)
      .map((f) => '  第 ${f.line} 行：「${f.comment}」— ${f.reason}')
      .join('\n');
  final more = findings.length > 5 ? '\n  … 共 ${findings.length} 处' : '';
  return '检测到垃圾注释，已拒绝写入（请删除后重试）：\n$detail$more';
}
