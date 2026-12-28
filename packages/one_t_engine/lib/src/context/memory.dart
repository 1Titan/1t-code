import 'dart:io';

import 'context.dart' show stateHome;

/// 用户级记忆文件名与目录：`~/.1t-code/1t.md`。
const String userMemoryFileName = '1t.md';

String userMemoryDir({String? home}) {
  final sep = Platform.pathSeparator;
  if (home != null) return '$home$sep.1t-code';
  // 测试通过 setDataHomeOverride 隔离数据目录、或设置 ONE_T_HOME 时，记忆文件也放在隔离目录中
  return stateHome;
}

String userMemoryPath({String? home}) =>
    '${userMemoryDir(home: home)}${Platform.pathSeparator}$userMemoryFileName';

/// 一轮用户任务结束后用于更新记忆的素材。
class TurnMemoryInput {
  final String cwd;
  final String sessionId;
  final String userMessage;
  final String assistantReply;

  /// 本轮实际加载成功的 skills（名称 + 描述）。
  final List<({String name, String description})> usedSkills;

  /// 本轮实际调用过的工具名（去重、按首次出现顺序）。
  final List<String> usedTools;

  const TurnMemoryInput({
    required this.cwd,
    required this.sessionId,
    required this.userMessage,
    required this.assistantReply,
    this.usedSkills = const [],
    this.usedTools = const [],
  });
}

const int defaultMaxMemoryChars = 8000;

class MemoryStore {
  final String path;
  const MemoryStore(this.path);

  factory MemoryStore.forUser({String? home}) => MemoryStore(userMemoryPath(home: home));

  Future<String> read() async {
    final f = File(path);
    if (!await f.exists()) return '';
    try {
      return await f.readAsString();
    } on FileSystemException {
      return '';
    }
  }

  /// 原子写入：先写临时文件再重命名，失败时不留半截文件。
  Future<void> write(String content) async {
    final f = File(path);
    await f.parent.create(recursive: true);
    final tmp = File('$path.tmp');
    await tmp.writeAsString(content, flush: true);
    try {
      await tmp.rename(path);
    } on FileSystemException {
      // Windows 上目标已存在时 rename 可能失败：退化为覆盖写
      await f.writeAsString(content, flush: true);
      try {
        await tmp.delete();
      } on FileSystemException {
        // 忽略临时文件清理失败
      }
    }
  }
}

String buildMemoryDraftPrompt({
  required String currentMemory,
  required TurnMemoryInput input,
  int maxChars = defaultMaxMemoryChars,
}) {
  final sb = StringBuffer();
  sb.writeln('你是 1t-code 的项目记忆维护助手。请根据下面这一轮真实发生的任务，更新用户级记忆文件 `~/.1t-code/1t.md` 的完整内容。');
  sb.writeln();
  sb.writeln('要求：');
  sb.writeln('1. 只保留有事实依据的内容：项目结构、技术栈与约定、用户明确表达的偏好/纠正、已确认的结论与进展、常用 skills 及其适用场景。');
  sb.writeln('   寒暄问候、没有实际执行的想法、被拒绝或失败的工具尝试、与项目无关的闲聊一律不要写入记忆。');
  sb.writeln('2. 不得臆测或把推测写成事实；无法确认的信息不要写，发现旧记忆与这轮事实冲突时以新事实为准并修正。');
  sb.writeln('3. 每一句话都要通顺、无病句、无错别字、标点正确；使用简洁的中文要点句，避免口语、重复与空话。');
  sb.writeln('4. 用 Markdown 组织（如 `# 项目记忆`、`## 项目概况`、`## 约定与偏好`、`## 进展要点`、`## 常用 Skills`），没有内容的章节可以省略。');
  sb.writeln('5. 全文不超过 $maxChars 个字符；只输出记忆文件的最终内容，不要输出解释、说明或代码围栏。');
  sb.writeln();
  sb.writeln('<current_memory>');
  sb.writeln(currentMemory.trim().isEmpty ? '（暂无）' : currentMemory.trim());
  sb.writeln('</current_memory>');
  sb.writeln();
  sb.writeln('<turn>');
  sb.writeln('工作目录：${input.cwd}');
  sb.writeln('用户消息：\n${input.userMessage.trim()}');
  sb.writeln();
  sb.writeln('助手回复：\n${_clip(input.assistantReply.trim(), 4000)}');
  if (input.usedSkills.isNotEmpty) {
    sb.writeln();
    sb.writeln('本轮实际使用的 skills：');
    for (final s in input.usedSkills) {
      sb.writeln('- ${s.name}：${_clip(s.description.trim(), 200)}');
    }
  }
  if (input.usedTools.isNotEmpty) {
    sb.writeln();
    sb.writeln('本轮实际调用的工具：${input.usedTools.join('、')}');
  }
  sb.writeln('</turn>');
  return sb.toString();
}

String buildMemoryProofreadPrompt(String draft, {int maxChars = defaultMaxMemoryChars}) {
  return '请校对下面这份 1t-code 项目记忆文件：逐句检查并修正病句、错别字、标点错误、含糊不清或前后矛盾的表述，'
      '删除没有事实依据的推测与对项目的错误理解，保持事实不变、简洁准确。'
      '全文不超过 $maxChars 个字符，只输出修订后的完整 Markdown 文件内容，不要附加任何解释或代码围栏。\n\n'
      '<memory_file>\n$draft\n</memory_file>';
}

/// 清理模型输出：去掉可能包裹的代码围栏与首尾空白，统一换行。
String sanitizeMemoryOutput(String raw) {
  var s = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n').trim();
  final fence = RegExp(r'^```[a-zA-Z0-9_-]*\n([\s\S]*?)\n```$');
  final m = fence.firstMatch(s);
  if (m != null) s = m.group(1)!.trim();
  return '$s\n';
}

/// 判断模型输出是否可作为记忆文件：非空、长度受限、不是拒绝/寒暄类回复。
bool isValidMemoryOutput(String content, {int maxChars = defaultMaxMemoryChars}) {
  final t = content.trim();
  if (t.isEmpty || t.length > maxChars) return false;
  const refusalPrefixes = ['抱歉', '对不起', '我无法', '无法完成', '作为 AI', '作为一个'];
  for (final p in refusalPrefixes) {
    if (t.startsWith(p)) return false;
  }
  // 至少得包含一个标题或列表项，避免写入纯寒暄
  return t.contains('#') || t.contains('- ') || t.contains('* ');
}

class MemoryUpdateOutcome {
  final bool updated;
  final String path;
  final String? message;
  const MemoryUpdateOutcome({required this.updated, required this.path, this.message});
}

/// 更新记忆文件：先生成合并草稿，再校对消去病句与误解；校验失败时保留原文件不覆盖。
Future<MemoryUpdateOutcome> updateMemoryFile({
  required MemoryStore store,
  required TurnMemoryInput input,
  required Future<String> Function(String prompt) complete,
  int maxChars = defaultMaxMemoryChars,
}) async {
  final current = await store.read();
  final draft = sanitizeMemoryOutput(
    await complete(buildMemoryDraftPrompt(currentMemory: current, input: input, maxChars: maxChars)),
  );
  if (!isValidMemoryOutput(draft, maxChars: maxChars)) {
    return MemoryUpdateOutcome(
      updated: false,
      path: store.path,
      message: '记忆更新被跳过：模型返回的内容未通过校验，已保留原记忆文件',
    );
  }

  var finalContent = draft;
  try {
    final polished = sanitizeMemoryOutput(await complete(buildMemoryProofreadPrompt(draft, maxChars: maxChars)));
    if (isValidMemoryOutput(polished, maxChars: maxChars)) finalContent = polished;
  } on Object {
    // 校对失败时退回已通过校验的草稿
  }

  await store.write(finalContent);
  return MemoryUpdateOutcome(updated: true, path: store.path, message: '已更新记忆文件：${store.path}');
}

String _clip(String s, int max) => s.length <= max ? s : '${s.substring(0, max)}...';
