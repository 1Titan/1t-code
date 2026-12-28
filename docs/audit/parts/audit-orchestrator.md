# 审计分片：orchestrator / permissions

- 范围：lib/src/orchestrator/**、lib/src/permissions/**（含 README）
- 审计人：audit-orchestrator
- 日期：2026-12-28

## 模块概况

- 文件数与总行数：5 个文件、972 行（Dart 3 个文件 935 行 + README 2 个 37 行）；有效代码行（去空行与 `//` 注释行，awk 统计）：`orchestrator.dart` 431、`prompts.dart` 132、`permissions.dart` 259。
  - 证据：`find lib/src/orchestrator lib/src/permissions -type f | xargs wc -l | sort -n` → `6 README.md / 31 README.md / 152 prompts.dart / 304 permissions.dart / 479 orchestrator.dart / 972 total`。
- 入口/公开导出（`lib/one_t_code.dart:34-36` 导出 `src/orchestrator/orchestrator.dart`、`src/orchestrator/prompts.dart`、`src/permissions/permissions.dart`）：
  - orchestrator：`OrchestratorAgentStatus`、`OrchestratorAgent`、`OrchestratorManager`、`orchestratorSystemPrompt`、`subAgentSystemPrompt`、`subAgentTaskPrompt`（6 个，单文件均 ≤ 15）。
  - permissions：`DecisionKind`、`PermissionDecision`、`PermissionRule`、`globToRegExp`、`detectDangerousCommand`、`resolvePath`、`isWithinDirectory`、`PermissionEngine`（8 个）。
- 外部引用（grep 结果）：
  - `grep -rn "orchestrator/" lib bin test tool --include=*.dart`（排除自身）→ 仅 `lib/one_t_code.dart:34-35`、`lib/src/tui/app.dart:20`、`lib/src/tui/orchestrator_panel.dart:4`；测试 `test/orchestrator_test.dart`。
  - `grep -rn "permissions/" lib bin test tool --include=*.dart`（排除自身）→ `lib/one_t_code.dart:36`、`lib/src/app/bootstrap.dart:17`、`lib/src/config/settings.dart:8`、`lib/src/engine/engine.dart:19`、`lib/src/tools/file_tools.dart:5`、`lib/src/tools/precise_edit.dart:7`。
- 依赖的本项目模块（import 目标）：
  - `orchestrator.dart`：`../context/context.dart`(show stateHome)、`../core/errors.dart`、`../core/events.dart`、`../core/models.dart`、`../engine/engine.dart`、`../permissions/permissions.dart`、`../sessions/store.dart`、`../tools/tool.dart`、`prompts.dart`（12 条 import，含 3 个 dart:）。
  - `prompts.dart`：无 import（纯字符串模板）。
  - `permissions.dart`：`dart:io`、`../core/events.dart`、`../core/models.dart`（3 条 import）。

## 1. 死代码候选

| # | 文件:行号 / 符号 | 类型 | 置信度（可删/待确认/不可删） | 证据（全局搜索命令与结论） | 建议动作 | 优先级（P0/P1/P2/无） |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `lib/src/permissions/permissions.dart:164,172` `PermissionEngine.extraDangerCheck` | 死字段/死构造参数 | 可删 | `grep -rn "extraDangerCheck\|extraDanger" lib bin test tool --include=*.dart` 仅命中 `permissions.dart:164`（声明）与 `:172`（构造赋值），全仓库无任何读取点，`_evaluateCore` 未使用它 | 删除字段与构造参数；若预留给外部扩展则补实现/测试 | P2 |
| 2 | `lib/src/permissions/permissions.dart:16-17` `PermissionDecision.isAllowed` / `isDenied` | 死 getter（公开 API） | 待确认 | `grep -rn "isAllowed\|isDenied" lib bin test tool --include=*.dart` 仅两处声明本身，无任何调用（engine 直接用 `decision.kind == DecisionKind.allow/deny`，见 `engine.dart:931-932`） | 删除 getter，或统一 engine 改用 getter 后保留 | P2 |
| 3 | `lib/src/orchestrator/orchestrator.dart:74,384-387` `OrchestratorManager._disposers` | 死字段/死循环 | 可删 | `grep -rn "_disposers" lib --include=*.dart` 仅 `orchestrator.dart:74`（初始化为空 `[]`）、`:384-387`（遍历并 clear）；全文件无任何 `add` 写入点，循环体永不执行 | 删除字段与 dispose 中循环 | P2 |
| 4 | `lib/src/permissions/permissions.dart:163,175` `PermissionEngine.resolve` 注入参数 | 未使用的注入缝 | 待确认 | `grep -rn "resolve:" lib bin test tool --include=*.dart` 无命中，所有构造调用（`bootstrap.dart:134`、`engine.dart:878`、`orchestrator.dart:240`、`test/helpers.dart:56` 等）均未传 `resolve`；字段仅在内部 `targetOf` 使用默认实现 | 若不计划测试注入则内联删除该参数与字段 | P2 |
| 5 | `lib/src/orchestrator/orchestrator.dart:66,80` `_providerFactory` | 仅测试使用的注入参数 | 待确认 | `grep -rn "providerFactory" lib bin test tool --include=*.dart` 仅 `test/orchestrator_test.dart:178,241,286,320` 使用，生产代码 `lib/src/tui/app.dart:303` 未传 | 保留（测试所需的 DI 缝），在注释中标注仅测试使用 | P2 |
| 6 | `lib/src/permissions/permissions.dart:45-51` `PermissionRule.fromJson` | 仅测试引用（公开 API） | 待确认 | `grep -rn "PermissionRule.fromJson" lib bin test tool` 仅 `test/permissions_test.dart:132` 一处；`lib/src/config/settings.dart:370` 只用 `PermissionRule.parse` | 可保留为公共 API（已在 `one_t_code.dart` 导出）；若无外部消费者可降级或删除 | P2 |
| 7 | `lib/src/permissions/permissions.dart:71` `globToRegExp({bool caseSensitive})` | 未使用参数 | 待确认 | `grep -rn "globToRegExp" lib bin test tool` 仅 `permissions.dart:35`（默认）与 `test/permissions_test.dart:122-125`（默认），全仓库无 `caseSensitive: false` 调用 | 保留或标注为对外选项 | P2 |
| 8 | `lib/src/orchestrator/orchestrator.dart:369` `OrchestratorManager.cancelAll` | 公开但仅内部调用 | 待确认 | `grep -rn "cancelAll" lib bin test tool --include=*.dart` 仅 `orchestrator.dart:369` 定义与 `:378`（`dispose` 内调用） | 可改为私有 `_cancelAll`，或保留对外取消接口 | P2 |
| 9 | `lib/src/orchestrator/orchestrator.dart:425-464` `_DispatchTasksTool.spec` 内若干字段 | — | 不可删 | `refs`：schema 由主代理模型读取；注释称"最大 12 个子任务"与 `:125` 一致、"最多并发 4"与 `maxConcurrent=4` 一致 | 无需动作 | 无 |

## 2. 复杂代码与八类模式命中

阈值（小型项目档位）：单文件有效代码行 ≤400；单函数 ≤50；参数 ≤4；圈复杂度 ≤10；认知复杂度 ≤15；嵌套深度 ≤3；文件内导入数 ≤30；单文件导出符号 ≤15。

| # | 位置（文件:起止行） | 指标 | 实测数值 | 模式（多余抽象/绕路逻辑/布尔开关/隐式状态/过度泛化/重复实现/死分支/命名背离） | 重构建议 | 优先级 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `lib/src/orchestrator/orchestrator.dart:1-479` | 单文件有效代码行 | 431（阈值 400） | 过度泛化/文件过大 | 拆分为 `orchestrator_manager.dart`（管理器）、`orchestrator_agent.dart`（模型/状态）、`dispatch_tool.dart`（`_DispatchTasksTool` + `_SubagentPermissionEngine`） | P1 |
| 2 | `lib/src/orchestrator/orchestrator.dart:210-317` `_runAgentBody` | 函数长度（单函数行数） | 108 行（`awk 'NR>=210 && NR<=317' \| wc -l` 含起止行 = 108；阈值 50） | 隐式状态/绕路逻辑（创建 Engine→订阅事件→start→submit→汇总状态集中在单函数） | 拆出 `_buildWorkerEngine(agent)`、`_collectOutcome(agent, w)`、`_cleanup()` 三个阶段函数 | P1 |
| 3 | `lib/src/orchestrator/orchestrator.dart:121-184` `dispatch` | 函数长度 | 64 行（阈值 50） | 布尔开关/隐式状态（inputs 多别名解析 + 内联创建循环 + 汇总拼接） | 拆出 `_createAgents(rawTasks, ...)` 与 `_formatBatchReport(batchNo, created)` | P1 |
| 4 | `lib/src/permissions/permissions.dart:217-286` `_evaluateCore` | 函数长度 | 70 行（阈值 50） | 绕路逻辑/布尔开关（多模式按 `if` 链依次判断，注释步骤编号从 "4." 开始，1-3 已缺失） | 拆出 `_evaluateRules`、`_applyModePolicy`，并用具名常量替代魔法序号注释 | P1 |
| 5 | `lib/src/permissions/permissions.dart:110-144` `resolvePath` | 嵌套深度、死分支 | 嵌套深度 4（`while`→`try`→`if`，`while` 位于 `catch` 内，起 126-136 行；阈值 3）；115-119 行 `isLinkSync` 后 `resolveSymbolicLinksSync` 与 120-121 行重复 | 死分支/重复实现 | 删除 115-119 行的重复 symlink 分支（120-121 行已覆盖），将祖先回溯提取为 `_resolveExistingAncestor` 降嵌套 | P1 |
| 6 | `lib/src/orchestrator/prompts.dart:96-152` `subAgentTaskPrompt` | 参数个数、函数长度 | 8 个参数（wish/agentName/agentRole/prompt/files/batchSummary/mainNotes/specNote；阈值 4）；57 行（阈值 50） | 过度泛化/隐式状态（3 个可选可空字符串各自 `trim().isNotEmpty` 分支） | 引入 `SubTaskPromptInput` 值对象把可选字段聚合，抽取 `_appendSection(title, body)` | P1 |
| 7 | `lib/src/orchestrator/orchestrator.dart:135,138` | 重复实现 | 同一字段 `(t['name'] as String? ?? '').trim()` / `(t['role'] as String? ?? '').trim()` 各求值两次 | 重复实现 | 先取局部变量再判空 | P2 |
| 8 | `lib/src/orchestrator/orchestrator.dart:392-418,395-398` `_SubagentPermissionEngine._deletion` | 重复实现 | 与 `permissions.dart:89-100` `_dangerousCommands` 中 `rm`/`Remove-Item` 规则语义部分重叠，但两处正则独立维护（子代理检测所有删除命令，主引擎只查高危删除） | 重复实现（部分） | 将删除类命令正则抽到 permissions 模块统一导出，子代理侧只做叠加判断 | P2 |
| 9 | `lib/src/orchestrator/orchestrator.dart:238,266-273` | 隐式状态（事件回调持有 `worker` 引用且 `sub` 在 `dispose` 后才 `cancel`） | `sub = w.events.listen(...)`（274）在 `start()` 前注册，失败路径由 `finally` 兜底；`agent.engine` 既作状态又作取消句柄 | 隐式状态 | 为 `OrchestratorAgent` 增加显式 `disposeWorker` 语义，或在 `OrchestratorManager` 统一持有 subscription；命名分离 | P2 |
| 10 | `lib/src/orchestrator/orchestrator.dart:341-354` `_handleWorkerPermission` | 串行队列隐式状态 | `_askChain = gate.future` 后 `await prev`，队列依赖可变的 `_askChain` 字段；`gate` 仅 `complete()` 不会带错误（已用 try/finally 保障） | 隐式状态 | 用 `Future` 链辅助方法（如 `_serialize(() async {...})`）封装，显式化意图 | P2 |

补充核查（未超阈值的项目）：
- 文件内导入数：orchestrator.dart 12、prompts.dart 0、permissions.dart 3（均 ≤30）。
- 单文件导出符号：orchestrator 3、prompts 3、permissions 8（均 ≤15）。
- 构造参数：`OrchestratorAgent` 7 个具名参数、`PermissionEngine` 6 个具名参数、`orchestratorSystemPrompt` 2 个、`subAgentSystemPrompt` 4 个、`OrchestratorManager` 4 个；均以具名参数为主，除 `subAgentTaskPrompt` 外未超 4。证据：`dart` 静态源码行号见上表，无 Node/Python 脚本。
- 布尔开关检查：`grep -n "bool " lib/src/orchestrator/orchestrator.dart` 仅 `_disposed`（73、90），语义清晰，无透传布尔参数。

## 3. 循环依赖与边界违规

| # | 依赖链 / 违规导入 | 说明 | 修复方案 |
| --- | --- | --- | --- |
| 1 | 无循环依赖 | 依赖方向：`tui/app.dart` → `orchestrator.dart` → (`engine.dart`、`sessions/store.dart`、`tools/tool.dart`、`permissions.dart`、`context.dart`、`core`)；`engine.dart` → `permissions.dart`；`permissions.dart` → `core`。反向 grep：`grep -rn "orchestrator" lib/src/engine/ lib/src/tools/` 无命中；`grep -rn "orchestrator\|engine\|tui\|tools" lib/src/permissions/` 无命中 | 无需修复 |
| 2 | `lib/src/permissions/README.md:6` 文档与实现不符 | README 称"`resolvePath` 也在此模块，供工具与沙箱复用"，但 `grep -rn "permissions" lib/src/sandbox/` 无命中，`lib/src/sandbox/sandbox.dart` 只 import `dart:io`，未复用 `resolvePath`/`isWithinDirectory`；实际复用方为 `engine.dart`、`tools/file_tools.dart`、`tools/precise_edit.dart` | 修正 README（去掉沙箱或改为实际调用方），若沙箱确实需要路径边界校验则补用 `isWithinDirectory` |
| 3 | `lib/src/orchestrator/orchestrator.dart:226,228-234,240-244` 路径拼接 | 直接以 `$stateHome${sep}orchestrator...` 拼路径，符合 AGENTS.md（统一通过 `context.dart` 的 `stateHome`）；但未复用 `projectDataHome`/封装 helper，属可接受的内部布局 | 无需强制修复；可提取 `_workerHome(sessionId, agentId)` 常量模板以避免硬编码 `orchestrator` 子目录名 |
| 4 | `lib/src/orchestrator/orchestrator.dart:236-239` 访问 `mainOpts.tools.all` | 通过 `ToolRegistry.all` 公开 getter 克隆工具注册表，属于公开接口，不构成边界违规 | 无需修复 |

## 4. 未核查项

- 未运行 `dart analyze` / `dart test`（审计任务只读、不验证编译，且禁止修改源码）；函数圈复杂度/认知复杂度为人工按源码结构估算，未用工具逐函数精确计算。
- 只读审计 `lib/src/orchestrator/**` 与 `lib/src/permissions/**`；被调用方（`engine.dart`、`tui/app.dart`、`sessions/store.dart`）仅检查了接口签名与符号引用，未深入审计其内部实现。

## 5. 分片结论

- P0：0 项；P1：6 项；P2：12 项
- 关键位置：
  - 死代码：`lib/src/permissions/permissions.dart:164,172`（`extraDangerCheck` 死字段）、`:16-17`（`isAllowed/isDenied` 无调用）、`lib/src/orchestrator/orchestrator.dart:74,384-387`（`_disposers` 永空）。
  - 复杂度超阈：`orchestrator.dart` 有效 431 行 > 400；`_runAgentBody` 108 行、`dispatch` 64 行、`_evaluateCore` 70 行、`subAgentTaskPrompt` 57 行且 8 参数、`resolvePath` 嵌套深度 4 且死分支重复。
  - 边界：无循环依赖；`lib/src/permissions/README.md:6` 对沙箱复用的描述与实现不一致。
