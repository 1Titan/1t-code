# 审计分片：extensions

- 范围：lib/src/extensions/**（6 个 Dart 文件 + README.md；排除依赖目录、构建产物、生成代码）
- 审计人：audit-extensions
- 日期：2026-12-28

## 模块概况

- 文件数与总行数：6 个 Dart 文件 + 1 个 README，共 680 行（README 8 行，Dart 672 行）。有效代码行（`grep -vcE '^\s*($|//|///|\*|/\*)'` 测得）：commands.dart 139/127、hooks.dart 138/123、output_styles.dart 45/37、plugins.dart 140/127、skill_commands.dart 66/54、skills.dart 144/129；全部远低于单文件 400 行阈值。
- 入口/公开导出：`lib/one_t_code.dart:23-28` 全部导出 `commands.dart`、`hooks.dart`、`output_styles.dart`、`plugins.dart`、`skill_commands.dart`、`skills.dart`（`grep -n "src/extensions/" lib/one_t_code.dart`）。
- 依赖的本项目模块（`grep -rn "^import" lib/src/extensions/`）：
  - `extensions/commands.dart:3` → `../context/context.dart`（userDataHome, projectDataHome）；`:4` → `skills.dart`（parseFrontmatter, listPluginDirs）
  - `extensions/skills.dart:3` → `../context/context.dart`
  - `extensions/skill_commands.dart:3` → `skills.dart`（parseFrontmatter）
  - `extensions/output_styles.dart:3` → `../context/context.dart`
  - `extensions/plugins.dart:4` → `../context/context.dart`；`:5` → `../core/errors.dart`（ConfigError）
  - `extensions/hooks.dart:5` → `../config/settings.dart`（Settings, HookConfig）
- 被引用方（`grep -rn "extensions/" lib bin test tool`）：`lib/src/app/bootstrap.dart:11,13,14,15`、`lib/src/engine/engine.dart:13,16,17,18`、`lib/src/headless/plain.dart:8`、`lib/src/tui/app.dart:16,17,18`、`bin/1t.dart:12`（直接 import 内部路径）。

## 1. 死代码候选

| # | 文件:行号 / 符号 | 类型 | 置信度（可删/待确认/不可删） | 证据（全局搜索命令与结论） | 建议动作 | 优先级（P0/P1/P2/无） |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `lib/src/extensions/plugins.dart:15-16,25-26,86-87` `PluginInfo.hasHooks` / `hasMcp` | 未消费字段（写入后无读取方） | 待确认 | `grep -rn "hasHooks\|hasMcp" lib bin test tool` → 仅命中 `lib/src/extensions/plugins.dart:15,16,25,26,86,87`（定义与赋值），`bin/1t.dart:459-463` 与 `lib/src/tui/app.dart:1638` 打印插件时只使用 name/version/description/dir/skills/commands/agents。注意 `hooks.json`/`mcp.json` 的插件加载能力本身也未见实现（`grep -rn "hooks\.json\|mcp\.json" lib` 仅命中 plugins.dart 的存在性检查与项目级 mcp.json 的无关逻辑） | 二选一：在 `1t plugins list` / `/plugin list` 中展示这两个标志，或删除字段与赋值（若属预留能力，至少在 `plugins.dart` 注释说明） | P2 |
| 2 | `lib/src/extensions/hooks.dart:24` `HookEvents.notification` | 未触发的事件常量 | 待确认 | `grep -rn "HookEvents\." lib bin test tool \| grep -v "lib/src/extensions/hooks.dart"` → 仅 sessionStart/userPromptSubmit/stop/preCompact/preToolUse/postToolUse/subagentStop 被 `lib/src/engine/engine.dart:192,343,403,493,696,751,981` 及 `test/engine_test.dart:297` 使用；`notification` 无任何引用（`grep -rn "HookEvents.notification" lib bin test tool` 输出为空） | 若保留对外 hook 事件清单，在 README/注释标明未触发；否则删除常量或补齐触发点 | P2 |
| 3 | `lib/src/extensions/commands.dart:6-16` `CustomCommand.name` / `.description` / `.source` | 公开模型字段未读取 | 待确认 | `grep -rn "findCommand" lib bin test tool` → 调用点 `lib/src/tui/app.dart:892,1376`、`test/context_test.dart:249`、`test/features_test.dart:385`，随后只访问 `custom.expand(args)`（app.dart:1378）与 `.expand('prod')`（features_test.dart:385）；`grep -rn "custom\." lib/src/tui/app.dart` 仅命中 `custom.expand`。`CommandRegistry.commandNames`（app.dart:1307,1420）直接取 key，替代了 `name`；`description`/`source` 无读取方（`CommandRegistry.discover:103-108` 仍写入） | 可删 `description`/`source` 或用于 `/help` 展示自定义命令说明；`name` 若保留作模型自描述，可在注释标注 | P2 |
| 4 | `lib/src/extensions/commands.dart:35,42,100` `AgentDef.source` | 公开模型字段未读取 | 待确认 | `grep -rn "def\.\|findAgent" lib/src/engine/engine.dart lib/src/tui/app.dart` → engine.dart:853 起仅用 `def.tools`（858-861）、`def.model`（867）、`def.systemPrompt`（886）、`def.name`（891）；app.dart:1530 仅用 `?.description`；`source` 无读取方（测试 `test/context_test.dart:251-255` 也只断言 tools/model/systemPrompt） | 删除字段或用于 `/agents` 展示来源（user/project/plugin） | P2 |
| 5 | `lib/src/extensions/output_styles.dart:11` `OutputStyleRegistry.find` | 公共 API，库内无调用 | 不可删 | `grep -rn "\.find(" lib bin test tool` → 库内调用仅为 `skills.find`（engine.dart:455,731）与 `reg.find`（test/context_test.dart:234-236、test/features_test.dart:336）；`OutputStyleRegistry.find` 仅 `test/features_test.dart:336` 使用，库内只用 `resolve`（engine.dart:133,308）与 `names`（app.dart:1611） | 保留（已导出且有测试覆盖） | 无 |
| 6 | `lib/src/extensions/skills.dart:65` `SkillRegistry.byName` | 公共 getter，仅内部 `find` 使用 | 不可删 | `grep -rn "\.byName" lib bin test tool` → 仅 `skills.dart:65` 定义与 `:67` `find` 内部调用；外部 `grep -rn "byName"` 无命中 | 保留，或改为私有缓存 Map 以避免 `find` 每次 O(n) 重建（见复杂表 #5） | 无 |
| 7 | `lib/src/extensions/hooks.dart:109-138` `splitWindowsCommand` | 顶层公开函数，仅 Windows 分支内部调用 | 不可删 | `grep -rn "splitWindowsCommand" lib bin test tool` → 仅 `hooks.dart:54` 调用与 `:109` 定义；Windows 上由 `test/context_test.dart:266` `HookRunner.run` 间接覆盖 | 保留；建议补直接单测（引号/空参数/制表符） | P2（仅测试缺口） |
| 8 | `lib/src/extensions/skill_commands.dart:24-28` `SkillCommand.composeMessage` 等全文件符号 | 全部有引用 | 不可删 | `grep -rn "discoverSkillCommands\|composeMessage" lib bin test tool` → `headless/plain.dart:42,136`、`tui/app.dart:206,1388`、`test/subsystems_test.dart:301,310,315`；`SkillCommand` 的 name/description/path/body 均被 composeMessage/app.dart:1314,1422/subsystems_test:307-311 使用 | 无 | 无 |
| 9 | `lib/src/extensions/skills.dart:36` `parseFrontmatter`、`:131` `listPluginDirs` | 公开符号，被模块内其他文件使用 | 不可删 | `grep -rn "parseFrontmatter\|listPluginDirs" lib bin test tool` → skill_commands.dart:3,49、commands.dart:4,85、skills.dart:90、test/context_test.dart:277,280 | 无 | 无 |

## 2. 复杂代码与八类模式命中

| # | 位置（文件:起止行） | 指标 | 实测数值 | 模式（多余抽象/绕路逻辑/布尔开关/隐式状态/过度泛化/重复实现/死分支/命名背离） | 重构建议 | 优先级 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `lib/src/extensions/commands.dart:56-116` `CommandRegistry.discover` | 函数长度 | 61 行（阈值 50，超出 11 行）；参数 2（`cwd` + 命名参数 `home`，合规）；嵌套深度 3（for→try→if isAgents，含 try 计 3） | 隐式状态：`:75` `entry.dir.endsWith('${sep}agents')` 靠路径后缀判断命令/代理，而非在 `dirs` 元组里显式带 `kind` 字段；重复实现：`:86` 的 `.md` 去后缀与 output_styles:31、plugins:39 相同的正则重复 | 在 `dirs` 记录中增加 `bool isAgents`（或直接拆成两个循环/复用共用 `listMdFiles` 辅助函数）；把插件命令/代理循环合并到小型私有函数 | P1 |
| 2 | `lib/src/extensions/hooks.dart:48-105` `HookRunner._runOne` | 函数长度 | 58 行（阈值 50，超出 8 行）；参数 3（合规）；嵌套深度 3（try→try→if；try→if→if）；分支点约 9 处（exitCode/out 空/JSON/decision/blockOnError/timeout） | 绕路逻辑：启动进程、写 stdin、等待 stdout+stderr+exitCode、解析 JSON 决策、超时与 blockOnError 处理全塞在一个函数；`on SocketException`/`on IOException` 两个空 catch 块（:66-69） | 拆为 `_startProcess`、`_awaitResult`、`_parseOutput` 三个私有函数；每个 ≤30 行且参数 ≤3 | P1 |
| 3 | `lib/src/extensions/output_styles.dart:19-44` `OutputStyleRegistry.discover` | 嵌套深度 | 嵌套 5 层：`for dir` → `try` → `await for e` → `if isFile&&.md`（仅 continue）→ 内层 `try` → `if text.isNotEmpty`（`for(1){ try(2){ await for(3){ try(4){ if(5) } } } }`）；函数行数 26（合规），嵌套超过阈值 3 | 绕路逻辑：内外两层 try 捕获 FileSystemException 嵌套过深；目录遍历的过滤/读取逻辑与 commands/skills/plugins 四处重复 | 抽出 `_loadStyleDir(String dir, Map<String,String> out)` 异步函数，把两层 try 扁平化为单层（内层按文件读取失败时 catch 后 continue），discover 只剩 for+await 调用 | P1 |
| 4 | `lib/src/extensions/skills.dart:80-128` `SkillRegistry.discover` | 函数长度/八类模式 | 49 行（未超 50，临界）；嵌套 2；分支约 7 | 命名背离：`:113` 注释“先发现的不覆盖：用户 < 项目 < 兼容 < 插件按优先级，项目应优先于用户，故后写覆盖先前”自相矛盾——“先发现的不覆盖”与实现（`found[name] = ...` 后写覆盖）相反，且插件优先级被放到最后覆盖项目；“隐式状态”：覆盖优先级仅由 `roots` 列表顺序决定，无显式说明 | 修正注释为准确语义（“后写覆盖先写：用户 < 项目 < .agent < .claude < 插件”），并明确插件是否应覆盖项目级 skill；与 commands.discover 抽共用扫描辅助函数 | P2 |
| 5 | `lib/src/extensions/skills.dart:65-67` `byName` / `find` | 绕路逻辑/效率 | `byName` 每次调用重建整个 Map（`{for (final s in all) ...}`），`find` 每次查找 O(n) 重建；调用点 `lib/src/engine/engine.dart:455,731`（在 skill 名列表循环中逐个 `find`） | 绕路逻辑：`find` 经 getter 重建全部映射 | 在 `SkillRegistry` 构造时缓存 `late final Map<String, Skill> _byName`，`byName` 返回它 | P2 |
| 6 | `lib/src/extensions/plugins.dart:32-56,91-104` 与 `skills.dart:131-144` `listPluginDirs`、`plugins.dart:30` `_pluginsRoot` | 重复实现 | 同一“插件根目录 `~/.1t-code/plugins`”在 `plugins.dart:30` 与 `skills.dart:132` 各拼一次；同一“遍历 plugins 子目录”在 `plugins.dart`（`listPlugins:91-104`）与 `listPluginDirs:131-144` 各写一遍；`.md` 去后缀正则在 `output_styles.dart:31`、`commands.dart:86`、`plugins.dart:39` 共 3 处；路径末段基名提取 `e.uri.pathSegments.where((s)=>s.isNotEmpty).last` 在 `skills.dart:108`、`skill_commands.dart:50`、`plugins.dart:51,109` 共 4 处 | 重复实现 | 在 `plugins.dart` 暴露 `pluginDirs(home)`/`mdBaseName(path)` 等小工具供 skills/commands/output_styles 复用（注意避免 extensions 内环：skills 目前不依赖 plugins，应把共享工具放在单独 `paths.dart` 或让 plugins 依赖 skills 的无状态辅助） | P2 |
| 7 | `lib/src/extensions/hooks.dart:33` `_hooksFor` | 多余抽象 | 单行转发 `settings.hooksFor(event)`，仅 `:36` 一处调用（`grep -n "_hooksFor" lib/src/extensions/hooks.dart` → 33,36） | 多余抽象 | 删除私有方法，`run` 内直接 `settings.hooksFor(event)` | P2 |
| 8 | `lib/src/extensions/hooks.dart:109-138` `splitWindowsCommand` | 布尔开关 | `hasToken` 与 `sb.isNotEmpty` 双状态并存（:113,126,129,133,136），循环内 3 处判断 | 布尔开关 | 用 `StringBuffer.isEmpty` 单一状态判断 token 是否存在：去掉 `hasToken`，引号开始时仅记 `quote`；或保留但补单测锁定空引号 `""` 行为 | P2 |
| 9 | `lib/src/extensions/commands.dart:128-132` `buildReviewPrompt` catch 块；`output_styles.dart:30-31` | 死分支/冗余 | `commands.dart:128-132` 两个 catch 均为空且注释相同（“没有 git/无 git 环境”）；`output_styles.dart:30` 已用 `toLowerCase().endsWith('.md')` 过滤，`:31` 正则又传 `caseSensitive: false`，大小写分支永远不会命中不同结果 | 死分支 | catch 合并为一个 `on Object`（保留注释解释），或忽略两者改为 `catch (_)`；去后缀正则改为 `RegExp(r'\.md$')` 或直接复用 `.md` 长度截取 | P2 |
| 10 | `lib/src/extensions/README.md:6-7` | 命名背离（文档漂移） | README 第 7 行称 commands.dart 只读 `.1t-code/commands`、`.1t-code/agents`，实际 `commands.dart:60-69` 还扫描用户级 `~/.1t-code/commands|agents` 与所有插件目录 `plugins/<p>/commands|agents`；第 6 行未说明 skill_commands 仅认 `.agent/skills`（与 skills.dart 的 `.claude/skills` 区分），未提及优先级 | 命名背离 | 更新 README 列出候选目录优先级与插件来源 | P2 |

阈值（小型项目档位）：单文件有效代码行 ≤400；单函数 ≤50；参数 ≤4；圈复杂度 ≤10；认知复杂度 ≤15；嵌套深度 ≤3；文件内导入数 ≤30；单文件导出符号 ≤15。
补充实测：单文件导出符号数（本文件顶层 class/函数/常量）：commands.dart 4（CustomCommand, AgentDef, CommandRegistry, buildReviewPrompt）、hooks.dart 4（HookOutcome, HookEvents, HookRunner, splitWindowsCommand）、output_styles.dart 1、plugins.dart 4（PluginInfo, listPlugins, installPlugin, removePlugin）、skill_commands.dart 2、skills.dart 4（Skill, parseFrontmatter, SkillRegistry, listPluginDirs）——均 ≤15；文件内导入数 1–3 条——均 ≤30；所有函数参数最多 3 个（`installPlugin` 3、`_runOne` 3、`discover` 2）——均 ≤4。

## 3. 循环依赖与边界违规

| # | 依赖链 / 违规导入 | 说明 | 修复方案 |
| --- | --- | --- | --- |
| 1 | extensions 内部：`commands.dart` → `skills.dart`；`skill_commands.dart` → `skills.dart`；`skills.dart` 不反向导入二者（`grep -rn "^import '\.\./\|^import '" lib/src/extensions/`） | 分片内无环，方向为 commands/skill_commands → skills（仅复用 `parseFrontmatter`/`listPluginDirs`） | 无需修复 |
| 2 | extensions 外部：`lib/src/engine/engine.dart:13,16,17,18`、`lib/src/app/bootstrap.dart:11,13,14,15`、`lib/src/headless/plain.dart:8`、`lib/src/tui/app.dart:16,17,18` → extensions | 仅上层 app/engine/headless/tui 依赖 extensions；extensions 只依赖 `context`、`config/settings`、`core/errors`，且经 `grep -rn "extensions" lib/src/context lib/src/config lib/src/core` 确认这些底层模块均不导入 extensions，无跨层回边、无环 | 无需修复 |
| 3 | `bin/1t.dart:12` `import 'package:one_t_code/src/extensions/plugins.dart';` | 边界提示：CLI 直接导入 `src/` 深层路径（跳过公共入口 `package:one_t_code/one_t_code.dart`，该入口已在 `lib/one_t_code.dart:26` 导出 plugins）。同文件另有 11 条同类深层导入，属项目既有风格，非本分片独有违规 | 低优先：可改为统一从 `package:one_t_code/one_t_code.dart` 导入（需与 audit-app 分片结论对齐，不单独为本分片改动） |
| 4 | `lib/src/extensions/hooks.dart:5` `import '../config/settings.dart';`（未限定 show） | 轻微边界：仅使用 `Settings`/`HookConfig`，其余文件（commands/skills/output_styles/plugins）均用 `show` 限定符号 | 改为 `import '../config/settings.dart' show Settings, HookConfig;`（plugins 用到了 ConfigError 已 show） |

## 4. 未核查项

- 运行行为/测试执行：本分片为只读静态审计，未运行 `dart test`；`splitWindowsCommand` 的 Windows 引号分支仅有 `test/context_test.dart:266` 的间接覆盖，未验证边界输入（如空引号、制表符分隔）。
- `hooks.json`/`mcp.json` 在插件目录中的实际加载逻辑不在本分片范围（未见实现代码，可能属规划中特性）。

## 5. 分片结论

- P0：0 项；P1：3 项；P2：11 项（死代码候选 4 项待确认 + 复杂/模式命中 10 项中 P1 3、P2 7；另有边界提示 2 项）
- 关键位置：
  - P1：`lib/src/extensions/commands.dart:56-116`（61 行超长 + 路径后缀隐式判定 + 重复实现）
  - P1：`lib/src/extensions/hooks.dart:48-105`（58 行超长 + 逻辑全塞一处）
  - P1：`lib/src/extensions/output_styles.dart:19-44`（嵌套 5 层）
  - 死代码待确认：`plugins.dart:15-16,86-87`（hasHooks/hasMcp 未消费）、`hooks.dart:24`（HookEvents.notification 未触发）、`commands.dart:6-16,35`（CustomCommand/AgentDef 的 source 等字段未读）
  - 语义/文档问题：`skills.dart:113` 覆盖优先级注释与实现矛盾、`extensions/README.md:7` 扫描目录描述不全、`skills.dart:65-67` `find` 每次 O(n) 重建 Map
  - 循环依赖：无；分层单向（上层 app/engine/headless/tui → extensions → context/config/core）
