# 审计分片：engine

- 范围：`lib/src/engine/**`（仅 `engine.dart`、`README.md`；排除依赖目录、构建产物、生成代码）
- 审计人：audit-engine
- 日期：2026-12-28
- 只读审计；未修改任何源码，未运行 `dart analyze`/测试（读源码 + grep/awk 实测）

## 模块概况

- 文件数与总行数：2 个文件，共 1041 行；`engine.dart` 1035 行（非空 978 行，非空非注释 931 行，注释 47 行），`README.md` 6 行。
  - 证据：`wc -l lib/src/engine/*` → `6 README.md` / `1035 engine.dart` / `1041 total`；`awk 'NF && $0 !~ /^[[:space:]]*\/\// {n++} END{print n}' lib/src/engine/engine.dart` → `931`；`grep -c '^[[:space:]]*//' lib/src/engine/engine.dart` → `47`。
- 入口/公开导出：`lib/one_t_code.dart:22` `export 'src/engine/engine.dart';`。文件顶层公开符号 4 个：`PermissionAsk`（26-45）、`EngineOptions`（47-100）、`Engine`（102-1013）、`TaskToolDepth`（1016-1018）；私有 `_ModelResult`（1020-1035）。
  - `Engine` 单类 912 行（102-1013），公开成员约 20 个（options/history/outputStyle/setExtraSystemPrompt/events/state/isRunning/settings/thinkingLevel/restoreFrom/start/submit/cancel/answerPermission/setOutputStyle/setMode/setModel/setThinkingLevel/compact/background/dispose）。
- 依赖的本项目模块（import 目标，共 20 个相对导入 + 3 个 dart: 导入 = 23 个，≤30 阈值）：
  - `config/settings.dart`、`context/context.dart`、`context/memory.dart`、`core/errors.dart`、`core/events.dart`、`core/models.dart`、`core/state.dart`、`core/thinking.dart`、`core/logger.dart`、`core/redact.dart`、`extensions/commands.dart`、`extensions/hooks.dart`、`extensions/output_styles.dart`、`extensions/skills.dart`、`permissions/permissions.dart`、`sandbox/sandbox.dart`、`sessions/store.dart`、`sessions/worktree.dart`、`tools/background.dart`、`tools/tool.dart`。
  - 证据：`grep -c "^import" lib/src/engine/engine.dart` → `23`；`grep -n "^import" lib/src/engine/engine.dart`（行 1-24）。
- 反向引用（谁 import engine）：仅 `lib/one_t_code.dart:22`、`lib/src/app/bootstrap.dart:10`、`lib/src/orchestrator/orchestrator.dart:9`、`lib/src/tui/app.dart:14`。
  - 证据：`grep -rn "engine/engine.dart\|/engine.dart'" --include=*.dart lib bin test tool`。

## 1. 死代码候选

| # | 文件:行号 / 符号 | 类型 | 置信度（可删/待确认/不可删） | 证据（全局搜索命令与结论） | 建议动作 | 优先级（P0/P1/P2/无） |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `engine.dart:73,97,99` `EngineOptions._initialRules` / `initialRules` getter | 未使用字段+getter | 可删（仓库内；属公开导出 API 需评估外部消费者） | `grep -rn "initialRules" lib test tool bin` 仅命中 `engine.dart:73,97,99` 三行，`engine.dart` 内也无任何读取 | 删除字段、初始化列表项与 getter；若作为公开 API 保留则补测试/文档 | P2 |
| 2 | `engine.dart:142-143` `Engine.outputStyle` getter | 未使用 getter | 可删（仓库内） | `grep -rn "\.outputStyle\b" lib test tool bin --include=*.dart` 命中仅 `settings.dart`/`context.dart`/`output_styles.dart`/`tui/app.dart:1613`（`bundle.settings.outputStyle`），无 `engine.outputStyle` 调用；`grep -rn "engine\.outputStyle" ...` 无输出 | 删除 getter；内部直接用 `_outputStyle` | P2 |
| 3 | `engine.dart:153` `Engine.settings` getter | 未使用 getter | 可删（仓库内） | `grep -rn "engine\.settings" lib test tool bin --include=*.dart` 无输出；`grep -rn "\.settings\b" ... \| grep -i engine` 仅命中 `mainOpts.settings`/`options.settings`/`bundle.settings` | 删除 getter | P2 |
| 4 | `engine.dart:117,134,728,964` `Engine.background` 公开字段 | 仅内部使用的公开成员 | 可删（改私有，待确认外部库消费者） | `grep -rn "\.background\b" lib test tool bin --include=*.dart` 仅命中 `ctx.background`（tools/background.dart:125,155、shell_tool.dart:48、tool.dart:36），无 `engine.background` | 改名为 `_background` | P2 |
| 5 | `engine.dart:1015-1018` `TaskToolDepth`（与 `lib/src/tools/misc_tools.dart:63` `static const maxDepth = 2;` 重复） | 重复常量/无外部引用的公开类 | 待确认（仓库内仅 1 处使用；公开导出但无外部引用；与 misc_tools 常量值相同形成漂移风险） | `grep -rn "TaskToolDepth" lib bin test tool --include=*.dart` 仅 `engine.dart:850`、`engine.dart:1016`；`grep -rn "maxDepth" lib/src/tools/misc_tools.dart` → 63/86/87；`grep -rn "TaskToolDepth"` 无 test 引用 | 将常量上移到 `tools/tool.dart`（engine 已 import），engine 与 misc_tools 共用；删除 `TaskToolDepth` | P2 |
| 6 | `engine.dart:888,935` `counter = {'n': 0}` | 永不更新的隐式计数器 | 可删 | `grep -n "counter" lib/src/engine/engine.dart` 仅 888（初始化）与 935（读取 `counter['n']! + 1`），无任何自增/赋值；恒为 1；`c.id` 本身已唯一 | 删除 map，id 改为 `'sub-${c.id}'` | P2 |
| 7 | `engine.dart:483-486` `_maybeCompact` 中 `if (!force && est <= threshold && rawEst > threshold)` 分支 | 死分支（不可达） | 可删（逻辑错误，应调整顺序而非纯删除） | `engine.dart:480` 为 `if (!force && est <= threshold) return;`；随后 483 要求 `!force && est <= threshold` 为真才进入 → 对 `!force` 恒已被 480 返回，对 `force=true` 首个条件为假；整段 483-486（含"已对旧工具输出做微压缩" info 事件）永不执行 | 把 480 的提前 return 移到 486 之后（先判断 rawEst/est 差值再决定是否返回），恢复"微压缩提示"行为并补测试 | P1 |
| 8 | `engine.dart:500` `res.summary.trim().isEmpty \|\| res.keepFrom == 0 && _state.messages.length <= 4` 中的 `_state.messages.length <= 4` | 恒假子条件 | 可删 | 到达 500 前必经 487-492：`if (_state.messages.length <= 4) { if (force) throw ...; return; }`，故进入 495-505 时 `messages.length >= 5`，`<= 4` 恒假；等价条件为 `res.summary.trim().isEmpty` | 简化为 `if (res.summary.trim().isEmpty) return;` | P2 |
| 9 | `engine.dart:70-72,458` `onTurnComplete` 返回值 `String?` | 文档承诺的行为未实现/返回值被丢弃 | 待确认（`bootstrap.dart:183` 返回 `outcome.message`，`_maybeUpdateMemory` 未接收该返回值） | 注释 70-72："返回非空字符串时作为 info 事件展示"；`engine.dart:458` 为 `await cb(TurnMemoryInput(...));` 未赋值；`grep -rn "onTurnComplete" lib test` 显示 `bootstrap.dart:177-184` 构造 `return outcome.message;` 但引擎侧无消费；`test/subsystems_test.dart:1158,1195` 的回调返回值未被断言为 info 事件 | 二选一：在 `_maybeUpdateMemory` 中 `final msg = await cb(...); if (msg != null && msg.trim().isNotEmpty) await _emit(EventTypes.info, {'message': msg});`，或修改注释/回调签名为 `Future<void>` | P1 |
| 10 | `engine.dart:773-779` `_diffPayloadFor` 中 `catch (FileSystemException) { old = null; } on FormatException { old = null; }` | 无效果 catch（`old` 初值即 null） | 可删 | 772 行 `String? old;` 已为 null，775-779 两个 catch 只写 `old = null`；等价于把 774 的 `readAsStringSync` 包一层吞异常但无任何状态变化 | 合并为 `try { ... } on Object { old = null; }` 或直接保留单 catch，删除重复 catch 块 | P2 |
| 11 | `engine.dart:533,542` `_ModelResult(cancelled: true, text: ..., thinking: ..., toolCalls: ..., usage: ...)` | 取消路径携带的字段从未被消费 | 待确认 | 调用方 `engine.dart:378-382` 仅判断 `result.cancelled` 后 emit `cancelled`/`turnCompleted` 并 return，未读取 `text/thinking/toolCalls`；`usage` 在 377 已被累加但 380 输出的是 `const TokenUsage().toJson()`（0 用量），出现两处不一致（对照 426/432 用 `turnUsage`） | 统一取消路径：要么去掉多余字段，要么 380 行改用 `turnUsage.toJson()` 并统一语义；补取消场景测试 | P2 |
| 12 | `engine.dart:152` `isRunning => _currentCancel != null && !(_currentCancel?.isCancelled ?? true)` | 冗余空安全分支（`?? true` 不可达） | 可删 | 左操作数已保证 `_currentCancel != null`，右侧 `_currentCancel?` 不会为 null，`?? true` 永不走 | 改为 `final c = _currentCancel; return c != null && !c.isCancelled;` | P2 |

## 2. 复杂代码与八类模式命中

实测方法：`awk` 统计每行花括号净深度（含类体 1 层，方法体为第 2 层）并求各函数最大深度；函数起止行由 `awk` 列出方法头 + 人工核对闭合行。

- 证据（函数头）：`awk '/^  [A-Za-z_].*\(.*\)/ && !/^    / {print NR": "$0}' lib/src/engine/engine.dart`（输出见下各表行号）
- 证据（最大深度）：`awk` 按函数累计 `{`/`}`（剔除 `//` 注释）→ `_runSubagent maxBraceDepth=9`、`_runTurn=8`、`_callModelWithRetry=7`、`_diffPayloadFor=7`、`restoreFrom=5`、`_executeToolCalls=5`、`_askPermission=4`、`_runSingleTool=4`、`_maybeCompact=4`、其余 ≤3。
- 有效代码行：`engine.dart` 931 行；`Engine` 类 102-1013 共 912 行。

| # | 位置（文件:起止行） | 指标 | 实测数值 | 模式（多余抽象/绕路逻辑/布尔开关/隐式状态/过度泛化/重复实现/死分支/命名背离） | 重构建议 | 优先级 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `engine.dart:1-1035`（单文件）；`Engine` 类 `102-1013` | 单文件有效代码行、单类行数、模块职责数 | 总 1035 行 / 有效 931 行（阈值 400，超 2.3×）；`Engine` 912 行、约 20 个公开成员；承载主循环、权限、重试、压缩、子代理、worktree、后台任务、记忆、事件持久化 8 类职责 | 过度泛化（上帝类/上帝文件） | 按职责拆成独立协作者：`TurnRunner`（331-442 + 143-180）、`ToolCallExecutor`（617-759）、`ModelCaller`（528-615 + 512-526）、`Compactor`（473-510）、`SubagentRunner`（848-994）、`PermissionBroker`（295-304 + 817-845），`Engine` 只保留编排与事件/状态投影 | P1 |
| 2 | `engine.dart:331-442` `_runTurn` | 函数长度/嵌套/重复实现/隐式状态 | 112 行（阈值 50，超 2.2×）；参数 2；控制嵌套 6 层（最大花括号深度 8，见 415-416：`try > for > if > for > if > await _emit({...})`）；取消事件三处重复 emit（379-381、425-427、431-432）；`_refreshProjectInstructions` 在同轮开头 337 与首轮请求前 360 重复调用（每 turn 两次读盘）；`_currentCancel` 隐式状态贯穿 | 重复实现 + 绕路逻辑 + 隐式状态 | 抽取 `_emitCancelled(usage)`、`_finishTurn(...)`；删除 337 或 360 其一；把"模型调用→组装 blocks→执行工具"拆为单轮辅助函数；用 `TurnContext` 流式传参替代字段 | P1 |
| 3 | `engine.dart:848-983` `_runSubagent` | 函数长度/参数/嵌套/重复实现/隐式状态 | 136 行（超 2.7×）；参数 5 个（`prompt, agent, isolation, depth, parentCancel`，阈值 4）；最大花括号深度 9 → 控制嵌套 7 层（954-956：`try > for > for > else > if > else > closure > try`）；流式解析循环 906-917 与 `_callModelWithRetry` 541-570 重复；`ToolContext` 构造 949-965 与 `_runSingleTool` 708-739 重复；snapshot 闭包 954-959 与 713-721 重复；权限判定 930-947 与 667-694 重复；`counter` map 恒 0（见 §1-6）；魔数 `'worktree'`（872） | 重复实现 + 隐式状态 + 过度泛化（字符串开关） | 拆分：`_prepareSubagent`（参数/定义/worktree）、`_streamSubagentTurn`（复用统一 stream 聚合器）、`_executeSubagentToolCall`（复用统一权限+执行+Context 构造）；`isolation` 改枚举；`depth/parentCancel` 收进上下文对象 | P1 |
| 4 | `engine.dart:641-759` `_runSingleTool` | 函数长度/嵌套/圈复杂度 | 119 行（超 2.4×）；参数 2；最大花括号深度 4（控制嵌套 3）；单函数含未知工具分支(645-654)、权限三态 switch(669-694)、hook pre/post(696-705,751-758)、ToolContext 7 个闭包(708-739)、异常转结果(741-747) | 过长 + 重复实现（权限分支与子代理重复） | 拆为 `_checkPermission`、`_buildToolContext`、`_runToolBody`；权限询问流程与 `_runSubagent` 共用 | P1 |
| 5 | `engine.dart:528-615` `_callModelWithRetry` | 函数长度/嵌套/布尔开关 | 88 行（超 1.76×）；参数 3；最大花括号深度 7（控制嵌套 5，557 `try > await for > switch > await _emit({...})`）；布尔开关 `overflowRetried`/`emittedAny`/`attempt`；重试退避公式含 `Random().nextInt(200)` 硬编码 | 过长 + 布尔开关 + 绕路逻辑 | 流聚合抽为 `_aggregateStream(req)` 返回记录；重试策略抽 `RetryPolicy`；溢出重试与可重试错误拆成两个方法 | P1 |
| 6 | `engine.dart:762-805` `_diffPayloadFor` | 函数长度/嵌套/重复实现 | 44 行（未超 50）；最大花括号深度 7（控制嵌套 5，791-792 `try > switch > if > for > if`）；三工具名硬编码 switch(767/781/786)；两个无效果 catch（775-779） | 重复实现 + 死分支 + 过度泛化（按工具名分派而非 Tool 接口） | diff 生成下沉为 Tool 可选方法/策略表；删除两个空 catch | P2 |
| 7 | `engine.dart:473-510` `_maybeCompact` | 函数长度/布尔开关/死分支 | 38 行；参数 3（含 `force=false` 开关）；死分支 483-486、恒假子条件 500（详见 §1-7、§1-8）；`var est` 赋值后未再变更 | 死分支 + 布尔开关 + 命名背离（名为 `_maybe` 但 `force` 时可抛异常） | 按 §1-7 修正判断顺序；`force` 拆出独立 `compactNow()` 公开方法（`compact()` 327-329 已存在），内部 method 不再抛 | P1 |
| 8 | `engine.dart:617-639` `_executeToolCalls` | 嵌套/魔数/闭包重建 | 23 行；最大花括号深度 5；`parallelSafe` 局部函数在 while 每轮重新定义（623）；批大小魔数 `batch.length < 4`（626）；`'Task'` 字符串特判（623） | 绕路逻辑 + 隐式状态 | `parallelSafe` 提为私有方法；批大小提为常量；`'Task'` 改为 `spec.isReadOnly` 或工具能力标记 | P2 |
| 9 | `engine.dart:47-100` `EngineOptions` | 参数个数（构造器） | 构造器 75-97 共 23 个具名参数、类内 22 个字段（阈值 4）；其中 `_initialRules` 为死字段（§1-1） | 过度泛化（上帝配置对象） | 拆为 `EngineRuntimeDeps`（cwd/settings/provider/store/tools/permissions/sandbox）与 `EngineHooks`（hooks/skills/commands/memoryFiles/askUser/sleep/outputStyles/worktreesRoot/logger/thinking/onTurnComplete/maxRetries/maxSubagentTurns） | P2 |
| 10 | `engine.dart:807-815` `_emitToolResult` | 参数个数 | 5 个位置参数（`id, name, content, isError, durationMs`，阈值 4） | 参数过多 | 收成 `({required String id, ...})` 具名参数或 `ToolResult` 记录 | P2 |
| 11 | `engine.dart:26-45` `PermissionAsk` | 参数个数 | 构造器 7 个必填具名参数（阈值 4） | 参数过多（DTO，可接受但可收敛） | 保持 DTO 可接受；若后续扩展可拆分 `PermissionAskTarget` | P2 |
| 12 | `engine.dart:159-180` `restoreFrom` | 嵌套深度 | 22 行；最大花括号深度 5 → 控制嵌套 4 层（`for > if > if > if`，161/162/169） | 嵌套超阈值（轻微） | 把 `sessionStarted` 解析抽为 `_applySessionStarted(s, e)` | P2 |
| 13 | `engine.dart:541-570` vs `906-917`（流事件聚合）；`708-739` vs `949-965`（ToolContext 构造）；`667-694` vs `930-947`（权限评估）；`713-721` vs `954-959`（snapshot 闭包） | 重复实现 | 4 组逻辑双写，且两边已出现行为漂移（例如子代理不处理 `ThinkingDelta`/`UsageEvent`、无 hook pre/postToolUse、snapshot 失败静默不记 info） | 重复实现 | 提取 `_aggregateModelStream`、`_buildToolContext`、`_authorizeToolCall`、`_snapshotFile` 4 个共享函数，主循环与子代理复用 | P1 |
| 14 | `engine.dart:379-381,425-427,431-432` 取消结算三处；`380` 用 `const TokenUsage()` 而 `426/432` 用 `turnUsage` | 重复实现 + 行为不一致 | 3 处 `cancelled`+`turnCompleted` emit 重复；第 377 行已把 `result.usage` 累加进 `turnUsage`，但 380 行又输出空用量，取消分支用量统计不一致 | 重复实现 + 隐式状态 | 抽 `_emitCancelled(TokenUsage usage)` 统一三处，明确取消时是否计入已消耗用量并补测试 | P2 |
| 15 | `engine.dart:337` 与 `engine.dart:360` `_refreshProjectInstructions()` | 重复调用/绕路逻辑 | 同一 turn 内无条件调用两次（turn 开头 + 首轮模型请求前），每次 `loadProjectInstructionFiles` 读盘 | 绕路逻辑 | 删除 337 行（循环内 360 已覆盖首轮），保留单次刷新 | P2 |

## 3. 循环依赖与边界违规

| # | 依赖链 / 违规导入 | 说明 | 修复方案 |
| --- | --- | --- | --- |
| 1 | `engine.dart` 直接反向依赖检查：仅 `app/bootstrap.dart:10`、`orchestrator/orchestrator.dart:9`、`tui/app.dart:14`、`one_t_code.dart:22` 引用 engine；engine 的 20 个相对导入（`grep -n "^import" lib/src/engine/engine.dart`）均不 import engine；`grep -rn "app/bootstrap.dart\|orchestrator/orchestrator.dart\|tui/app.dart" lib/src --include=*.dart \| grep import` 仅显示 app 层（acp/headless/tui）引用它们，未被 engine 依赖链引入 | **engine 自身无循环依赖**；分层方向正确（app → engine → core/context/…） | 无需修复；建议在 `engine.dart` 顶部仅保留必要 import 作为边界约束 |
| 2 | `engine.dart:23` `import '../tools/background.dart'` + `engine.dart:24` `import '../tools/tool.dart'`；而被 engine 同时依赖的 `tools/tool.dart:8` 与 `tools/background.dart:8` 互相 import 形成 2 节点环 | engine 未加入该环，但位于该环之上，环内任一方签名的变更都会影响 engine（`ToolContext.background` 类型、`BackgroundManager` 回调） | 将 `ToolContext`/`Tool` 抽象与 `BackgroundManager` 实现拆到不同文件（如 `tool.dart` 仅保留接口、`background.dart` 依赖接口），消除 tools 层互导 |
| 3 | `engine.dart:1015-1017` `TaskToolDepth` 注释称"避免循环导入 misc_tools 的深度常量"，但 engine 实际并未 import `misc_tools`，只在 `tools/tool.dart` 导入链之外复制常量 `2`；`misc_tools.dart:63` 另有同名语义 `maxDepth = 2` | 不是语法环，而是用复制常量规避假想环导致的跨模块重复，存在数值漂移风险（改一处另一处静默不一致） | 把最大深度常量定义在双方已依赖的 `tools/tool.dart`（如 `TaskDepth.max`），engine 与 misc_tools 共用；删除 `TaskToolDepth` |
| 4 | `engine.dart:5-24` 导入 20 个项目模块，覆盖 config/context/core/extensions/permissions/sandbox/sessions/tools 7 个目录；其中 `extensions/*`（commands/hooks/output_styles/skills）按分层语义是应用扩展层 | 无环但扇出过大：engine 同时依赖工具、扩展、会话存储、worktree、权限、沙箱，导致上述模块任一变更都波及 engine，是 §2-1 上帝类之外的耦合放大器 | 结合 §2-1 拆分：把 hooks/skills/commands 访问收敛到注入的回调接口（如 `EngineExtensions`），`tools/background.dart`、`sessions/worktree.dart` 由子代理/工具执行器协作者持有，减少 Engine 直接 import 面 |

## 4. 未核查项

- 未运行 `dart analyze`、`dart test` 与运行时 profiler（本分片为只读静态审计，禁止改源码）；圈复杂度/认知复杂度为按源码人工估算，未用工具精确计数。
- 未核查 `lib/src/engine/` 之外模块的完整审计（除 engine 的 import 图与引用 grep）。
- 未核查生成代码/依赖包内部实现；`_emit` 落盘失败路径（`engine.dart:211-217` 用 `_state.lastSeq` 构造内存事件，未推进 seq）仅作风险记录，未做运行时复现：若后续持久化事件继续递增，历史中错误事件与被持久化事件可能出现重复 `seq`，建议另立 issue 补测试。

## 5. 分片结论

- P0：0 项；P1：9 项（§1-7、§1-9、§2-1、§2-2、§2-3、§2-4、§2-5、§2-7、§2-13）；P2：18 项（§1-1、§1-2、§1-3、§1-4、§1-5、§1-6、§1-8、§1-10、§1-11、§1-12、§2-6、§2-8、§2-9、§2-10、§2-11、§2-12、§2-14、§2-15）
- 关键位置：
  - 文件/上帝类：`lib/src/engine/engine.dart:1-1035`（有效 931 行；`Engine` 类 102-1013 = 912 行）
  - 超长/超复杂函数：`_runSubagent` 848-983（136 行、5 参数、嵌套 7）、`_runSingleTool` 641-759（119 行）、`_runTurn` 331-442（112 行、嵌套 6）、`_callModelWithRetry` 528-615（88 行）
  - 确定性死分支/逻辑错误：`_maybeCompact` 483-486（不可达，"微压缩"提示永不触发）、500（恒假子条件 `messages.length <= 4`）
  - 文档与实现背离：`EngineOptions.onTurnComplete` 注释 70-72 承诺的 info 展示在 458 行丢弃返回值
  - 重复实现簇：流聚合 541-570/906-917、ToolContext 708-739/949-965、权限 667-694/930-947、snapshot 713-721/954-959、取消结算 379-381/425-427/431-432
  - 跨模块重复常量：`engine.dart:1016` `TaskToolDepth.max` vs `tools/misc_tools.dart:63` `maxDepth`（均 =2）
  - 循环依赖：engine 无环；相邻环 `tools/tool.dart:8` ↔ `tools/background.dart:8`
