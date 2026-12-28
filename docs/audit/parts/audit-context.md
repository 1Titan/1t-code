# 审计分片：context

- 范围：lib/src/context/**（context.dart、memory.dart、project_rules.dart、README.md）
- 审计人：audit-context
- 日期：2026-12-28

## 模块概况

- 文件数与总行数：4 个文件（3 个 .dart + README.md）；总行数 645（`wc -l lib/src/context/*.dart` → context.dart 392、memory.dart 185、project_rules.dart 68）。有效代码行（去空行与整行注释）：context.dart 336、memory.dart 150、project_rules.dart 59。README.md 7 行，内容与三个文件的职责一致。
- 入口/公开导出（从 lib/one_t_code.dart 导出）：
  - `lib/one_t_code.dart:10-12` 导出 `src/context/context.dart`、`src/context/memory.dart`、`src/context/project_rules.dart`。
  - context.dart 公开符号 22 个（`MemoryFile`、`homeDir`、`setDataHomeOverride`、`dataHomeOverride`、`stateHome`、`dataHome`、`userDataHome`、`projectDataDirName`、`projectDataHome`、`projectInstructionFileNames`、`loadProjectInstructionFiles`、`loadMemoryFiles`、`formatMemoryFiles`、`PromptInput`、`buildSystemPrompt`、`estimateTokens`、`estimateMessageTokens`、`estimateContextTokens`、`microCompactMessages`、`CompactionResult`、`buildSummarizePrompt`、`summarizeMessages`）；memory.dart 12 个；project_rules.dart 4 个。
- 依赖的本项目模块（import 目标）：
  - `lib/src/context/context.dart:1` `dart:io`；`:3` `../core/events.dart`；`:4` `../core/models.dart`；`:5` `memory.dart`；`:6` `project_rules.dart`。
  - `lib/src/context/memory.dart:1` `dart:io`；`:3` `context.dart`。
  - `lib/src/context/project_rules.dart`：无 import。
- 被引用的位置（`grep -rn "context/\|one_t_code.dart" lib bin test tool --include=*.dart`，排除 lib/one_t_code.dart）：
  - 相对导入：`app/bootstrap.dart:5-6`、`app/onboarding.dart:5`、`config/credentials.dart:4`、`config/settings.dart:4`、`core/logger.dart:3`、`engine/engine.dart:6-7`、`extensions/{commands,output_styles,plugins,skills}.dart`、`mcp/oauth.dart:6`、`orchestrator/orchestrator.dart:5`、`sessions/{store,worktree}.dart`、`tui/{app,keybindings}.dart`。
  - 经桶文件 `package:one_t_code/one_t_code.dart`：test/ 全部 25 个测试文件 + tool/bench/*、tool/installer/installer.dart、tool/package/*（bin/1t.dart 只导入具体 src 文件，不经过 context）。

## 1. 死代码候选

| # | 文件:行号 / 符号 | 类型 | 置信度（可删/待确认/不可删） | 证据（全局搜索命令与结论） | 建议动作 | 优先级（P0/P1/P2/无） |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `lib/src/context/context.dart:22` `String? get dataHomeOverride` | 未使用的公开 getter | 可删 | `grep -rn "dataHomeOverride\b" lib bin test tool --include=*.dart`：除声明行 `:22` 与私有字段读写（`:16,:27`）外，其余命中全部是别的函数的命名参数（`context.dart:111,112,137`、`config/settings.dart:287,288`、`app/bootstrap.dart` 无、`app/onboarding.dart:79,174`）和测试传参（`test/context_test.dart:27,38,42`），无任何地方读取该 getter | 删除 `get dataHomeOverride`；测试如需读取改为直接断言 `stateHome` | P2 |
| 2 | `lib/src/context/project_rules.dart:3,6` `ProjectRule.id` 字段 | 只写不读的字段 | 待确认（仅作数据标识，可收窄/删除） | `grep -rn "\.id\b" lib/src/context/` 无命中；`project_rules.dart` 中仅 `:3` 声明、`:6` 构造参数赋值，`:48-55 missingProjectRules` 只读 `matchHints`，`:58-68 buildIncrementalRulesSection` 只读 `text`；外部 `grep -rn "ProjectRule" test tool` 无命中 | 若不需要按 id 替换规则则删除字段（同时删 5 处 `id:` 构造参数）；否则在文档注释里写明用途 | P2 |
| 3 | `lib/src/context/memory.dart:21,33` `TurnMemoryInput.sessionId` 字段 | 只写不读的字段 | 待确认（构造方仍在传值） | `grep -rn "sessionId" lib/src/context/` 仅命中 `memory.dart:21,33` 声明与构造参数；`buildMemoryDraftPrompt`（`:79-117`）使用 `cwd/userMessage/assistantReply/usedSkills/usedTools`，不含 `sessionId`；全仓构造点仅 `engine.dart:459` 与 `test/subsystems_test.dart:381,1054,1094`，均无读取 | 若记忆更新无需区分会话则删除该字段及调用方传参，简化 `TurnMemoryInput` | P2 |
| 4 | `lib/src/context/context.dart:14` `homeDir`、`:41` `projectDataDirName` | 仅模块内使用的公开符号 | 待确认（可改私有） | `grep -rn "homeDir\b\|projectDataDirName" lib bin tool --include=*.dart \| grep -v one_t_code.dart`：`homeDir` 仅 `context.dart:14` 声明与 `:31` 使用；`projectDataDirName` 仅 `:41` 声明与 `:43` 使用；test/ 0 命中（`tool/installer/installer.dart:88` 的 `_homeDir` 是无关私有函数） | 改为 `_homeDir`/`_projectDataDirName` 或从桶导出中隐藏，缩小公开 API 面 | P2 |
| 5 | context.dart 内仅在模块内/类型位使用的导出符号：`estimateMessageTokens`(:280)、`buildSummarizePrompt`(:348)、`CompactionResult`(:341)、memory.dart `userMemoryFileName`(:6)、`userMemoryDir`(:8)、`defaultMaxMemoryChars`(:41)、`buildMemoryProofreadPrompt`(:119)、`MemoryUpdateOutcome`(:147)、project_rules.dart `ProjectRule`(:2)、`kProjectRules`(:12)、`missingProjectRules`(:48)、`buildIncrementalRulesSection`(:58) | 公开面过大（模块外零调用） | 不可删（内部有真实调用，仅导出多余） | 逐符号 `grep -rn "\b<符号>\b" lib bin test tool --include=*.dart \| grep -v "^lib/src/context/"`：上述符号仅 `projectInstructionFileNames` 有 1 处外部引用（`engine.dart:257`）、`formatMemoryFiles` 1 处（`test/subsystems_test.dart:376`），其余均 0 命中；内部均有使用（如 `estimateContextTokens` 调 `estimateMessageTokens`、`summarizeMessages` 调 `buildSummarizePrompt`、`updateMemoryFile` 返回 `MemoryUpdateOutcome`、`buildSystemPrompt` 调 `buildIncrementalRulesSection`） | 若要收窄公开 API，可将 `lib/one_t_code.dart` 的三条 export 改为 `show` 白名单（只暴露外部实际引用的符号） | P2 |

## 2. 复杂代码与八类模式命中

阈值（小型项目档位）：单文件有效代码行 ≤400；单函数 ≤50；参数 ≤4；圈复杂度 ≤10；认知复杂度 ≤15；嵌套深度 ≤3；文件内导入数 ≤30；单文件导出符号 ≤15。

| # | 位置（文件:起止行） | 指标 | 实测数值 | 模式（多余抽象/绕路逻辑/布尔开关/隐式状态/过度泛化/重复实现/死分支/命名背离） | 重构建议 | 优先级 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `lib/src/context/context.dart:195-264` `buildSystemPrompt` | 函数长度、导出符号数 | 70 行（>50 阈值）；1 个参数；嵌套深度 1；其中约 60 行为硬编码提示词字符串（`:198-234`）；同文件导出符号 22 个（>15 阈值，`grep -nE "^(class\|const\|final\|String\|Future\|List\|int\|bool\|void\|enum)" context.dart` 计 22 个公开声明） | 过度集中的硬编码文本（非八类之一，归为长函数） | 把固定提示词段落（工作范围/工作规则/安全规则/回复风格/环境说明）抽成顶层 `const` 字符串或 `List<String>`，函数只做拼装与条件段插入；导出面按 #1.5 收窄 | P2 |
| 2 | `lib/src/context/context.dart:311-339` `microCompactMessages` | 嵌套深度、布尔开关 | 29 行；3 个参数；嵌套 4 层（`for i`→`if i>=cutoff`→`for b`→`if b is ToolResultBlock && …`，>3 阈值）；局部 `bool changed`（`:322`）仅用于最后决定是否 `copyWith` | 布尔开关 | 抽出 `Message _compactMessage(Message m, int maxChars)` 返回新消息或原消息，外层收集后比较引用即可去掉 `changed`；循环改为 `sublist` 分区（`messages.sublist(0, cutoff)` / `sublist(cutoff)`）把嵌套降到 2 层 | P2 |
| 3 | `lib/src/context/context.dart:111-158` `loadMemoryFiles` | 函数长度、绕路逻辑、隐式状态 | 48 行（接近 50）；3 个参数；内部闭包 `add`（`:116-132`）捕获并修改外层 `var total`（`:114`）作为共享状态；`:135-139` 用嵌套三元表达式区分 `home` / `dataHomeOverride` / 默认三种用户记忆路径，且手工拼 `'$dh${Platform.pathSeparator}1t.md'` 重复了 `userMemoryPath`/`userMemoryDir` 的路径规则 | 隐式状态 + 绕路逻辑 | 把 `total` 改为函数返回值或 `({List<MemoryFile> files, int used})` 传递；路径统一走 `userMemoryPath(home: home ?? …)`，去掉重复拼接；`add` 提升为顶层私有函数或复用 `MemoryStore.read` | P2 |
| 4 | `lib/src/context/context.dart:16-31` 全局可变 `_dataHomeOverride` + `stateHome` | 隐式状态 | 模块级可变变量经 `setDataHomeOverride`（`:19`）写入，`stateHome`（`:26-32`）被 `sessions/store.dart:129,132`、`orchestrator/orchestrator.dart:226`、`core/logger.dart:11`、`mcp/oauth.dart:61`、`sessions/worktree.dart:35` 等隐式读取；`test/*` 中 7 处 `setDataHomeOverride(...)` 依赖全局时序 | 隐式状态 | 保留测试用途也可接受，但建议在注释中标明仅测试用（已有 `:18` 注释），或改为由 `AppBundle`/参数显式注入数据目录，减少隐式全局依赖 | P2 |
| 5 | `lib/src/context/context.dart:89-107` `loadProjectInstructionFiles` 与 `:111-158` `loadMemoryFiles` | 重复实现 | 两者都读取 `CLAUDE.md`/`AGENTS.md`/`1t.md` 三件套：前者顺序 `['CLAUDE.md','AGENTS.md','1t.md']`（`:49`）并做 `@path` 展开（`:98`）；后者按层级目录顺序 `AGENTS.md/CLAUDE.md/1t.md/AGENTS.local.md`（`:152-155`）且不展开 `@`（`:123` 仅 `_readMemoryText`）。调用方 `app/bootstrap.dart:133` 用 `loadMemoryFiles` 作为 `options.memoryFiles`，`engine.dart:243` 每次请求又用 `loadProjectInstructionFiles` 重读 cwd 层，再由 `engine.dart:254-263 _memoryFilesForRequest` 按路径去重 | 重复实现（且读取顺序/`@` 展开行为不一致） | 明确分工：`loadMemoryFiles` 只负责用户级与父目录层级文件，cwd 层统一由 `loadProjectInstructionFiles` 提供；或让两条路径共用同一个“读文件+展开+截断”私有函数，避免顺序/展开差异 | P2 |
| 6 | `lib/src/context/memory.dart:41` `defaultMaxMemoryChars = 8000` 与 `lib/src/context/context.dart:45` `_maxMemoryFileChars = 8000` | 重复实现（重复常量） | 两处默认上限同为 8000，无共享定义；`scope` 分别限制 `memory.dart` 的记忆输出与 `context.dart` 的单个记忆文件读取 | 重复实现 | 把上限常量集中到一处（如 context.dart 导出 `defaultMaxMemoryChars`，或新建常量并在 memory.dart import），避免调整时只改一边 | P2 |
| 7 | `lib/src/context/context.dart:26-38` | 重复实现（路径计算入口过多） | 存在三条计算 `<home>/.1t-code` 的路径：`stateHome`（`:26-32`，含覆盖+env）、`dataHome`（`:35`，同义别名）、`userDataHome(home:)`（`:38`，传入 home 时忽略 env/覆盖）；另有 `memory.dart:8-13 userMemoryDir` 第四条实现 | 命名背离 + 重复实现 | 收敛为单一 `configRoot({String? home})`，`dataHome`/`stateHome` 保留其中一个并全仓替换；`userDataHome`/`userMemoryDir`/`stateHome` 互相委托 | P2 |
| 8 | `lib/src/context/context.dart:35` `dataHome => stateHome` | 多余抽象 / 命名背离 | 注释自述“保留旧名称兼容现有调用方”；外部 `dataHome` 19 处引用（`core/logger.dart`、`mcp/oauth.dart`、`sessions/worktree.dart`、`tui/app.dart` 等），`stateHome` 10 处（`sessions/store.dart`、`orchestrator/orchestrator.dart` 等），同一概念两个名字 | 命名背离 | 统一命名为 `stateHome`（或 `dataHome`）一次性替换全部调用点，删掉别名 getter | P2 |

## 3. 循环依赖与边界违规

| # | 依赖链 / 违规导入 | 说明 | 修复方案 |
| --- | --- | --- | --- |
| 1 | `lib/src/context/context.dart:5` (`import 'memory.dart' show userMemoryPath`) ⇄ `lib/src/context/memory.dart:3` (`import 'context.dart' show stateHome`) | 文件级直接循环依赖。Dart 编译期可解析，无运行时问题，但两个文件互相反向依赖内部实现，任一方拆分都受牵制 | 抽出叶子模块 `lib/src/context/paths.dart`（放 `homeDir`、`stateHome`、`dataHome`、`userDataHome`、`projectDataHome`、`userMemoryDir/Path`），由 `context.dart` 与 `memory.dart` 单向导入它，并在桶文件 export；或把 `userMemoryPath` 移到 context.dart 消除 memory→context 的导入 |
| 2 | `lib/src/core/logger.dart:3` → `lib/src/context/context.dart:3-4`（`../core/events.dart`、`../core/models.dart`） | 目录层面 core 与 context 互相依赖（无文件级环：`core/events.dart`、`core/models.dart` 不导入 context/logger，已核对 `core/*.dart` import 列表）。context 作为基础路径模块反向依赖 core 的模型/事件，导致 core 底层日志又重新依赖 context 目录路径 | 将 `stateHome` 等纯路径工具下沉到 `lib/src/core/paths.dart`，由 core/logger 与 context 共同单向依赖 core 内部模块；`buildSystemPrompt` 等依赖 `Message`/`PermissionMode` 的组装代码可留在 context 或上移到 engine |
| 3 | 其他导入方向核对（无违规） | `grep -rn "context/" lib --include=*.dart`：导入方为 `app/engine/config/extensions/mcp/orchestrator/sessions/tui`，均为上层功能模块单向依赖 context；`project_rules.dart` 不 import 任何文件，仅被 `context.dart:6` 引用；无其他环 | 无需修复 |

## 4. 未核查项

- 未执行 `dart analyze` / `dart test`（只读审计，且项目要求不改源码）；死代码判断基于全仓 grep 静态引用，Dart 无反射，测试中通过桶文件使用符号的调用已计入。
- 未审计 docs/、skills 等非代码文档中对 context 符号的文字引用；未逐一核查提示词文本中出现的工具名是否与 `lib/src/tools/` 注册名一致（初步 `grep` 显示 `MultiEdit`/`PreciseEdit`/`KillShell`/`NotebookEdit`/`TodoWrite`/`WebFetch` 在 tools 中各至少 1 处命中，未深入比对命名）。
- README.md 与代码一致性：已核对职责描述（路径约定、记忆读写与两阶段更新、五条规则增量注入）与实现相符；未检查描述详略是否遗漏 `dataHome` 别名等细节。

## 5. 分片结论

- P0：0 项；P1：0 项；P2：15 项（死代码 5 项、复杂代码/八类模式 8 项、循环依赖/边界违规 2 项）
- 关键位置：
  - `lib/src/context/context.dart:22 dataHomeOverride` getter 全仓无读取，可直接删除。
  - `lib/src/context/context.dart:5` 与 `lib/src/context/memory.dart:3` 互相导入（文件级循环依赖）。
  - `lib/src/context/context.dart:195-264 buildSystemPrompt` 70 行超长函数；同文件公开导出 22 个 > 15。
  - `lib/src/context/context.dart:311-339 microCompactMessages` 嵌套 4 层 + `changed` 布尔开关。
  - `lib/src/context/context.dart:89-158` 两套文件加载逻辑重复且读取顺序/`@` 展开不一致。
  - `lib/src/context/project_rules.dart:3 ProjectRule.id`、`lib/src/context/memory.dart:21 TurnMemoryInput.sessionId` 只写不读。
  - `lib/src/context/context.dart:26-38` 与 `lib/src/context/memory.dart:8-13` 路径计算四重入口（stateHome/dataHome/userDataHome/userMemoryDir）。
