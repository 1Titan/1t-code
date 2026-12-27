/// 系统提示词中强制执行的增量规则（`id` 用于在已有提示词中检测并去重/替换同类规则）。
class ProjectRule {
  final String id;
  final List<String> matchHints;
  final String text;
  const ProjectRule({required this.id, required this.matchHints, required this.text});
}

/// 五条硬性规则：已有提示词/项目记忆中若已包含同类规则则不再重复插入（以已有表述生效）。
/// 注意：项目引导文件（AGENTS.md / CLAUDE.md / 项目专属 skill）由模型在首次处理项目任务时自行检测并创建，
/// 程序启动时不会代为创建。
const List<ProjectRule> kProjectRules = [
  ProjectRule(
    id: 'instructions',
    matchHints: ['CLAUDE.md` 的内容只能是', 'CLAUDE.md 的内容只能是', '@../AGENTS.md'],
    text: '你（模型）在首次处理某个项目的任务时，必须检测项目根目录是否有 `AGENTS.md` 与 `CLAUDE.md`：'
        '已存在则读取并遵守；缺失则由你使用 Write 工具创建（`CLAUDE.md` 的内容只能是 `@../AGENTS.md`）。'
        '程序启动时不会代你创建；寒暄类消息不要触发该检测。',
  ),
  ProjectRule(
    id: 'skills',
    matchHints: ['自动创建 skill', 'project-<', '对应当前项目的 skill'],
    text: '你（模型）在处理项目任务时，检测项目中是否有 `.agent/skills/` 或 `.claude/skills/`：'
        '任一存在就不新建目录；再检测其中是否有当前项目的专属 skill（`project-<项目名>/SKILL.md`），'
        '没有则由你使用 Write 工具自动创建（含 frontmatter、目录地图、构建/测试命令与约定），已有则按其说明执行。'
        '程序启动时不会代你创建。',
  ),
  ProjectRule(
    id: 'comments',
    matchHints: ['垃圾注释', '无意义注释'],
    text: '禁止生成垃圾注释：不写装饰性分隔注释（如 `// ---------- renderer ----------`、`// ==== 模块 ====`）、'
        '不写无信息量或复述代码的注释（如“// 定义变量”“// 返回结果”“// 忽略”）、不写被注释掉的废弃代码；'
        '只在解释“为什么”或复杂约束时写简短注释。Write/Edit/MultiEdit/PreciseEdit 会在写入前自动检测并拒绝垃圾注释。',
  ),
  ProjectRule(
    id: 'readme',
    matchHints: ['每个子模块', '子模块都要有 README'],
    text: '每个子模块（新建或修改的功能模块目录）都必须有 `README.md` 介绍其职责、对外接口与使用方式；缺失时先补上再交付。',
  ),
  ProjectRule(
    id: 'sycophancy',
    matchHints: ['禁止讨好', '不要讨好'],
    text: '禁止讨好用户：不写奉承、空泛夸奖或“好问题”式客套，不过度道歉，不迎合用户的错误判断；直接给出事实、方案与可验证的结果，有分歧时坦诚说明理由。',
  ),
];

/// 根据现有提示词/记忆文本判断哪些规则尚未存在；已存在的同类规则不重复插入。
List<ProjectRule> missingProjectRules(String existingPrompt) {
  final out = <ProjectRule>[];
  for (final r in kProjectRules) {
    final exists = r.matchHints.any((h) => h.isNotEmpty && existingPrompt.contains(h));
    if (!exists) out.add(r);
  }
  return out;
}

/// 生成增量规则段落（全部已覆盖时返回空字符串）。
String buildIncrementalRulesSection(String existingPrompt) {
  final missing = missingProjectRules(existingPrompt);
  if (missing.isEmpty) return '';
  final sb = StringBuffer();
  sb.writeln('# 硬性规则（必须遵守）');
  for (var i = 0; i < missing.length; i++) {
    sb.writeln('${i + 1}. ${missing[i].text}');
  }
  sb.writeln('- 回复前自动逐条检查是否违反以上规则；若发现违反，先修正输出再回复，不得把违规内容交付给用户。');
  return sb.toString().trimRight();
}
