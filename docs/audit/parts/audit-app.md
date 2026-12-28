# 审计分片：app + headless

- 范围：`lib/src/app/**`、`lib/src/headless/**`（含各自 README；排除依赖目录、构建产物、生成代码）
- 审计人：audit-app
- 日期：2026-12-28

## 模块概况

- 文件数与总行数：4 个 Dart 文件 + 2 个 README；Dart 源码 219 + 218 + 185 + 152 = **774 行**（`wc -l lib/src/app/*.dart lib/src/headless/*.dart`）。有效代码行（`grep -vE '^\s*$|^\s*//'`）：bootstrap.dart 200、onboarding.dart 198、exec.dart 167、plain.dart 146。
- 入口/公开导出：`lib/one_t_code.dart` 第 5、6、29、30 行导出全部 4 个文件。
  - `lib/src/app/bootstrap.dart`：`AppBundle`、`bootstrap()`、`currentGitBranch()`（顶层函数 3 个）
  - `lib/src/app/onboarding.dart`：`runSetupWizard()`
  - `lib/src/headless/exec.dart`：`HeadlessResult`、`runHeadless()`、`echoMock()`
  - `lib/src/headless/plain.dart`：`runPlainRepl()`
- 被引用情况（`grep -rn "app/bootstrap\|app/onboarding\|headless/exec\|headless/plain\|runHeadless\|runPlainRepl\|runSetupWizard\|AppBundle\|currentGitBranch\|HeadlessResult\|echoMock" lib bin test tool --include=*.dart`，排除本分片自身）：
  - `bootstrap`：`bin/1t.dart:328`、`lib/src/tui/app.dart:6,117`、`lib/src/acp/acp_server.dart:5,13`
  - `runSetupWizard`：`bin/1t.dart:291`、`test/onboarding_test.dart:63`
  - `runHeadless`：`bin/1t.dart:235,260`、`test/headless_test.dart:61,167`、`test/extras_test.dart:253`
  - `echoMock`：`bin/1t.dart:225,298`
  - `runPlainRepl`：`bin/1t.dart:299`、`test/extras_test.dart:179,214`、`test/subsystems_test.dart:341`
  - `currentGitBranch`：仅定义处 `lib/src/app/bootstrap.dart:208`，全仓库（含 `.md`）无其他引用。
- 依赖的本项目模块（import 目标）：
  - bootstrap.dart（21 条 import）：`../config/{mcp_config,settings}`、`../context/{context,memory}`、`../core/{events,models,thinking,logger}`、`../engine/engine`、`../extensions/{commands,hooks,output_styles,skills}`、`../mcp/client`、`../permissions/permissions`、`../providers/{mock,registry}`、`../sandbox/sandbox`、`../sessions/store`、`../tools/builtin`
  - onboarding.dart（4 条）：`../config/{credentials,settings}`、`../context/context`
  - exec.dart（7 条）：`../app/bootstrap`、`../config/settings`、`../core/events`、`../providers/mock`
  - plain.dart（8 条）：`../app/bootstrap`、`../config/settings`、`../core/events`、`../extensions/skill_commands`、`../providers/mock`
- `dart analyze lib/src/app lib/src/headless` → `No issues found!`

## 1. 死代码候选

| # | 文件:行号 / 符号 | 类型 | 置信度（可删/待确认/不可删） | 证据（全局搜索命令与结论） | 建议动作 | 优先级（P0/P1/P2/无） |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `lib/src/app/bootstrap.dart:208-219` `currentGitBranch()` | 顶层公开函数，无任何调用 | 待确认（内部零引用，但经 `one_t_code.dart:5` 导出为公共 API，无法排除外部使用） | `grep -rn "currentGitBranch" . --include=*.dart --include=*.md` → 仅命中定义行 `bootstrap.dart:208`；`bin/1t.dart`、`lib/src/tui/app.dart`、`lib/src/acp/acp_server.dart`、`test/`、`tool/` 均无引用（bin/test 导入列表见模块概况） | 若无外部消费者则删除，并同步删除 `bootstrap.dart:1` 的 `dart:io` 若不再使用（bootstrap 其他位置未用 `Process`/`FileSystemException`，需再确认）；保守做法：先标注 `@Deprecated` 或以本审计报告告知维护者 | P2 |
| 2 | `lib/src/app/bootstrap.dart:57` `bootstrap()` 参数 `String? sessionId` | 命名参数，调用方零传入 | 待确认（公共导出 API，但仓库内无调用方传参） | 模块概况中 `bootstrap(` 全部 3 个调用点（`bin/1t.dart:328`、`tui/app.dart`、`acp_server.dart`）及 `grep -rn "sessionId:" lib bin test --include=*.dart` 均未出现对 bootstrap 的 `sessionId:` 传参；仅在 `bootstrap.dart:80` 内部透传给 `SessionStore.create` | 可删或在文档标注仅库使用者可用；删除后需保留 `SessionStore.create` 的可选参数 | P2 |
| 3 | `lib/src/app/bootstrap.dart:64` `bootstrap()` 参数 `String? worktreesRootOverride` | 命名参数，调用方零传入 | 待确认（同上，公共导出 API） | `grep -rn "worktreesRootOverride" lib bin test --include=*.dart` → 仅命中 `bootstrap.dart:64` 定义与 `:175` 透传，无任何调用方；`EngineOptions.worktreesRoot` 在仓库内也无其他设置点 | 确认是否仍有嵌入式/测试用途；若无则删除参数及透传 | P2 |
| 4 | `lib/src/headless/exec.dart:177-180` `_short()` 与 `lib/src/headless/plain.dart:149-152` `_short()` | 私有工具函数在两文件完全相同（逐字符一致） | 可删（合并为共享私有工具或移入公共小工具文件） | `sed -n '177,180p' lib/src/headless/exec.dart` 与 `sed -n '149,152p' lib/src/headless/plain.dart` 内容一致：`v.toString().replaceAll('\n', ' '); s.length > 100 ? ...`；`grep -rn "_short(" lib/src --include=*.dart` 仅本分片两处 | 在 `headless/` 内抽取一个共享文件（如 `headless/common.dart` 不导出）或改调已有通用截断函数，两处复用 | P2 |
| 5 | `lib/src/app/onboarding.dart:177-198,201-218` `_runeWidth` / `_displayWidth` / `_wrapPlain` | 与 `lib/src/tui/width.dart` 的 `runeWidth`/`displayWidth`/`wrapToWidth` 重复实现 | 待确认（功能重复，但 onboarding 刻意不依赖 tui 层以避免拉入终端模块，且 `wrapToWidth` 支持 ANSI/保留样式，行为不完全等价） | `grep -n "^[A-Za-z].*(" lib/src/tui/width.dart` → `runeWidth:39`、`displayWidth:47`、`wrapToWidth:117`；onboarding 的 `_wrapPlain` 注释“纯文本，不切断宽字符”，只处理无 ANSI 文本 | 若允许 app 层依赖 tui/width.dart（纯函数、无 IO），可改为复用 `runeWidth`/`displayWidth`；或把纯宽度工具下沉到 `core/` 共享，避免三份宽度表维护 | P2 |
| 6 | `lib/src/app/onboarding.dart:153` `'type': provider == 'openai-compatible' ? 'openai-compatible' : provider` | 三元恒等分支（两分支结果均为 `provider`） | 可删 | `onboarding.dart:82-97` 中 `provider` 仅被赋值为 `'anthropic'`/`'openai'`/`'openai-compatible'`，三元两边恒等 | 改为 `'type': provider,` | P2 |
| 7 | `lib/src/headless/exec.dart:165-167` 退出码嵌套三元 | 冗余分支（`sawError` 在两处分别判断） | 可删（等价简化为线性判断） | 原式：`timedOut ? 3 : (sawError && resultText.isEmpty ? 1 : (permissionDenied && resultText.isEmpty ? 2 : (sawError ? 1 : 0)))`；当 `sawError && resultText.isNotEmpty` 时落入最后 `sawError ? 1 : 0` → 仍为 1，因此 `sawError` 真值恒返回 1，内层两分支可合并 | 抽 `int _exitCode({required bool timedOut, required bool sawError, required bool permissionDenied, required bool hasText})`：`timedOut ? 3 : sawError ? 1 : (permissionDenied && !hasText ? 2 : 0)` | P1 |
| 8 | `lib/src/headless/exec.dart:47-48` + `:57-58` 重复设置 `mode` | 绕路逻辑：`if (mode != null) s = s.copyWith(permissionMode: mode)` 后又传 `modeOverride: mode`，而 bootstrap 内部 `bootstrap.dart:69` 用 `modeOverride ?? s.permissionMode` 覆盖 | 可删（第 48 行冗余） | `exec.dart:48` 的复制在 `bootstrap` 内被 `modeOverride` 恒覆盖（mode 非空时两者相同；mode 为空时 `s` 本已含原 permissionMode）；`provider` 覆盖（`:47`）仍必要，因为 bootstrap 无 providerOverride 参数 | 删除 `if (mode != null) s = s.copyWith(permissionMode: mode);`，仅保留 `modeOverride: mode` | P2 |

## 2. 复杂代码与八类模式命中

| # | 位置（文件:起止行） | 指标 | 实测数值 | 模式（多余抽象/绕路逻辑/布尔开关/隐式状态/过度泛化/重复实现/死分支/命名背离） | 重构建议 | 优先级 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `lib/src/app/bootstrap.dart:52-206` `bootstrap()` | 函数长度、参数个数 | 155 行（阈值 50）；12 个命名参数（cwd, settings, mock, resumeSessionId, sessionId, modelOverride, modeOverride, maxTurnsOverride, loadMcp, onStatus, askUser, worktreesRootOverride，阈值 4）；文件 200 有效行 ≤400；嵌套最深 2（`if (loadMcp…)` 内 `for`）；圈/认知复杂度未工具化实测 | 多余抽象 + 过度泛化：一个装配函数同时承担 Settings 合并、Provider 构造、MCP 连接、技能/命令/样式发现、权限/沙箱/hooks、记忆回调、resume 重放；参数中多个 `*Override` 与 `settings` 语义重叠 | 拆为少量具名步骤：`_resolveSettings()`、`_buildProvider()`、`_setupMcp()`、`_buildEngine()`；用配置对象（如 `BootstrapOptions`）承载参数，或让调用方先 `Settings.copyWith` 再只传 `settings`；保留 `bootstrap()` 为薄入口 | P1 |
| 2 | `lib/src/app/bootstrap.dart:145-158` `completeForMemory` 嵌套闭包 | 嵌套函数与主流程耦合 | 14 行局部闭包，捕获 `provider` 与 `engine`（`:181` 又在闭包里引用 `engine.state.model`，形成 engine ↔ onTurnComplete 闭包的隐式耦合） | 隐式状态 + 多余抽象：局部辅助函数可提升为顶层私有函数，参数显式传入 provider/model | 提为 `Future<String> _completeForMemory(ModelProvider p, String model, String prompt)`（无状态），onTurnComplete 处显式传 `provider`/`engine.state.model` | P2 |
| 3 | `lib/src/app/bootstrap.dart:61` `loadMcp` 参数 | 布尔开关穿透 | 同一 `loadMcp` 由 `exec.dart:41`、`plain.dart:21`、`bin/1t.dart:334` 三层透传，仅控制 `:118` 一个分支 | 布尔开关 | 可在 `Settings` 中承载（如 `Settings.loadMcp`）或由调用方构造 `mcpConfigs` 传入，减少签名膨胀；与 #1 的 `BootstrapOptions` 一并处理 | P2 |
| 4 | `lib/src/app/onboarding.dart:9-175` `runSetupWizard()` | 函数长度、参数个数、文件内闭包 | 167 行（阈值 50）；5 个参数（cwd, reason, readLine, out, userHome，阈值 4）；函数内定义 6 个局部函数（paint/bold/cyan/dim/green/box/ask）；嵌套最深 2；有效行 198 ≤400 | 多余抽象 + 隐式状态：4 个颜色闭包 + 2 个 IO 闭包都捕获同一 `ansi`/`o`，且整段为直线式长流程 | 抽 `_AnsiStyle`（或顶层 `_paint/ansi code` 函数）与 `_BoxWriter`（封装 `box`/`ask`），把三段步骤拆为 `_askProvider()`、`_askModelAndEndpoint()`、`_askApiKey()` 返回小记录；参数收为 `SetupWizardOptions` | P1 |
| 5 | `lib/src/app/onboarding.dart:118,119,152-157` | 别名与重复表达式 | `effectiveModel = defaultModel`、`baseShown = baseUrl ?? '默认'` 无实义别名；`dataHomeOverride: userHome != null ? dh : null` 在 `:79` 与 `:174` 重复；`:167` 与 `:172` 的模型展示表达式重复 | 绕路逻辑 + 重复实现 | 直接使用原变量或内联；把两处 `Settings.load(...)` 收成一个 `_reloadSettings` 局部函数 | P2 |
| 6 | `lib/src/headless/exec.dart:28-175` `runHeadless()` | 函数长度、参数个数 | 148 行（阈值 50）；14 个参数（cwd, prompt, outputFormat, mode, maxTurns, model, provider, resume, settings, mock, out, err, loadMcp, timeout，阈值 4）；嵌套最深 3（listen→switch→for→if）；有效行 167 ≤400 | 过度泛化 + 布尔开关 + 隐式状态：`outputFormat` 用裸字符串 `text|json|stream-json`（`:26` 注释），非法值既不输出 JSON 也不输出 text 也不报错（`:148-162` 仅判断 `json`/`text`），形成隐式“第四态”；`timeout`/`mock`/`out`/`err` 多为测试注入参数混在业务参数中 | 定义 `enum HeadlessOutputFormat { text, json, streamJson }` 并做参数校验/兜底；把运行期可注入项收进 `HeadlessIo { out, err, mock }` 或 `HeadlessOptions`；按“解析参数 → 订阅事件 → 执行/超时 → 输出结果”拆 3-4 个私有步骤函数 | P1 |
| 7 | `lib/src/headless/exec.dart:71-78` + `:83-88` 事件补发与监听分发 | 重复实现 | `if (outputFormat == 'stream-json') ... else collected.add(...)` 在两处逐字重复；历史补发与实时监听之间未加锁（先遍历 `engine.history` 再 `listen`，若期间产生事件可能漏/重） | 重复实现 + 隐式状态（竞态） | 抽 `void emit(Event e)` 闭包供两处复用；先订阅再接历史，或由 engine 提供带游标的事件流避免竞态 | P2 |
| 8 | `lib/src/headless/exec.dart:139` `await Future.delayed(Duration(milliseconds: 20))` | 魔数等待 | 硬编码 20ms 延迟用于等待事件刷新 | 隐式状态 / 绕路逻辑 | 明确等待 `engine` 的 turn 完成信号（如 `await engine.submit(prompt)` 已覆盖时删除该延迟，写测试验证）；若确需 flush，命名常量并注释原因 | P2 |
| 9 | `lib/src/headless/plain.dart:13-147` `runPlainRepl()` | 函数长度、参数个数 | 135 行（阈值 50）；12 个参数（cwd, settings, mock, resumeSessionId, modelOverride, modeOverride, maxTurnsOverride, loadMcp, input, output, errorOutput, interactive，阈值 4）；嵌套最深 3（`await for`→`if startsWith('/')`→`if skill != null`）；有效行 146 ≤400 | 过度泛化 + 布尔开关 + 命名背离：`interactive` 同时控制权限 y/n 询问与自动拒绝（`:58-62`, `:82`）；命令处理为 7 段并列 `if` 链；`/help`（`:91`）宣称支持 `/model [name]`，但只实现 `/model <name>`，裸 `/model` 会落到 `:141` 被当作普通消息提交给模型 | 拆分 `_handleSlashCommand(text)` 返回枚举（handled/notCommand/prompt）；`/model` 无参时打印当前模型；`interactive` 改由调用方决定 `askUser` 回调或明确命名 `autoDenyPermissions`；运行时可注入项收进 `PlainIo` 记录 | P1 |
| 10 | `lib/src/headless/plain.dart:44,55-62,82-88` `pendingPermission` Map | 隐式状态 | 用 `Map<String, Map<String, dynamic>>` 按 id 缓存待确认；非交互时仍写入（`:56`）却永不删除（仅 `:82` interactive 分支读取）；`:83` 取 `keys.last` 假设一次只有一个待确认 | 隐式状态 | 只保留一个 `Map<String, dynamic>? pending` 或队列；非交互路径不必入 Map；配合 `interactive` 重命名说明意图 | P2 |
| 11 | `lib/src/headless/exec.dart:183-185` `echoMock` | 公开演示辅助 | 3 行函数，被 `bin/1t.dart:225,298` 使用；无问题但属于 headless 层倒挂依赖测试用 MockProvider | 命名背离（公开 API 语义是“演示/测试辅助”，放在 headless 业务文件中） | 保持导出以免破坏 bin/test；如后续整理公共 API，可移至 `providers/mock.dart` 或测试辅助，并在 README 标注 | 无 |
| 12 | 全分片：无其余命中 | — | 4 个文件有效行均 <400（200/198/167/146）；除 4 个超长主函数外，其余函数均 ≤18 行（`_wrapPlain` 18、`completeForMemory` 14、`_runeWidth` 14、`box` 12、`currentGitBranch` 12）；导入数 21/4/7/8 ≤30；单文件导出符号 3/1/3/1 ≤15；`dart analyze` 零告警。未发现“多余抽象类层次”类问题（全分片无继承/抽象类，仅 `AppBundle`/`HeadlessResult` 两个纯数据类） | — | 无需重构 | 无 |

阈值（小型项目档位）：单文件有效代码行 ≤400；单函数 ≤50；参数 ≤4；圈复杂度 ≤10；认知复杂度 ≤15；嵌套深度 ≤3；文件内导入数 ≤30；单文件导出符号 ≤15。

## 3. 循环依赖与边界违规

| # | 依赖链 / 违规导入 | 说明 | 修复方案 |
| --- | --- | --- | --- |
| 1 | 分片内无环：`headless/exec.dart`、`headless/plain.dart` → `app/bootstrap.dart` → `config/context/core/engine/extensions/mcp/permissions/providers/sandbox/sessions/tools` | 单向分层（headless 依赖 app，app 不依赖 headless）。全仓库检查 `grep -rn "import '../app/\|import '../headless/\|import 'package:one_t_code/src/app/\|import 'package:one_t_code/src/headless/" lib bin test tool`：仅 `acp/acp_server.dart:5`、`tui/app.dart:6`、`bin/1t.dart:6,7,13,14` 指向 app/headless，无下层模块反向导入 app/headless，无环 | 无需修复 |
| 2 | `headless/exec.dart:5,8`、`headless/plain.dart:5,9` 导入 `../app/bootstrap.dart` 且同时导入 `../providers/mock.dart`；`app/bootstrap.dart:18` 导入 `../providers/mock.dart` | 生产装配层直接依赖 MockProvider（仅作为可选参数 `MockProvider? mock` 测试/演示入口）。属于可接受的测试缝，但把测试替身带入生产代码路径；bootstrap 同时导入 21 个模块（全为向下依赖） | 可保留现状；如需收紧，把 `mock` 注入改为 `Provider? providerOverride` 或工厂，使 app 层不直接引用 mock 实现 |
| 3 | `bin/1t.dart:6,7,13,14` 以 `package:one_t_code/src/...` 直接导入内部路径，而非公共入口 `package:one_t_code/one_t_code.dart` | bin 位于本分片之外，仅作边界观察记录：内部路径导入绕过 barrel，重构文件位置时需同步改 bin | 统一改为导入 `package:one_t_code/one_t_code.dart`（该 barrel 已导出这 4 个文件） |

## 4. 未核查项

- 圈复杂度 / 认知复杂度未用工具（如 lizard / dart 无内置度量）逐函数精确计算，仅按控制流结构人工估计：4 个超长函数（`bootstrap`、`runSetupWizard`、`runHeadless`、`runPlainRepl`）的 if/switch/for 分支数估算均接近或超过阈值 10（大致 15-30 个决策点），需在 #1 重构时用实测工具复核。
- `AppBundle` 各字段在 `tui/app.dart`、`acp/acp_server.dart` 中是否每项都被使用，只抽查了主要字段（`commands`/`skills`/`outputStyles`/`store`/`mcp`/`sandbox` 均有使用），未逐字段做全量精确调用计数。
- `Settings.load` / `Settings.saveUserSettings` 的 `dataHomeOverride` 语义与 `userHome` 的交互依赖 `config/settings.dart`（他分片范围），本分片仅按调用面记录。
- README.md 与源码行为一致性：两份 README 描述与实现一致（`exec` 退出码 0/1/2/3、`plain` 命令与权限询问、`bootstrap`/`onboarding` 职责），未发现文档声称但代码不存在的符号。

## 5. 分片结论

- P0：0 项；P1：5 项；P2：13 项
- 关键位置：
  - `lib/src/app/bootstrap.dart:52-206`（155 行 / 12 参数的巨型装配函数）、`:64`/`:57` 两个无调用方参数、`:208-219` `currentGitBranch` 全局零引用、`:145-158` 嵌套闭包耦合
  - `lib/src/app/onboarding.dart:9-175`（167 行 / 5 参数）、`:153` 恒等三元、`:177-218` 与 `tui/width.dart` 重复的宽度/折行工具、`:118-119` 无实义别名
  - `lib/src/headless/exec.dart:28-175`（148 行 / 14 参数、裸字符串 `outputFormat` 隐式非法态、`:165-167` 冗余退出码三元、`:47-48` 重复设置 mode、`:71-88` 重复分发逻辑与历史/监听竞态、`:139` 20ms 魔数等待）、`:177-180` `_short` 重复
  - `lib/src/headless/plain.dart:13-147`（135 行 / 12 参数、`interactive` 双重语义、`/model` 与 `/help` 宣称不一致的命名背离、`:44,82-88` `pendingPermission` 隐式状态）、`:149-152` `_short` 重复
