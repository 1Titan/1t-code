# 审计分片：tools

- 范围：lib/src/tools/**（排除依赖目录、构建产物、生成代码）
- 审计人：audit-tools
- 日期：2026-12-28

## 模块概况

- 文件数与总行数：9 个 Dart 文件 + 1 个 README，共 1741 行（Dart 1731 行；README 10 行）。
  - 实测命令：`find lib/src/tools -type f | xargs wc -l | sort -n` → background.dart 164 / builtin.dart 32 / comment_lint.dart 137 / misc_tools.dart 157 / precise_edit.dart 237 / shell_tool.dart 162 / tool.dart 153 / web_tools.dart 196 / file_tools.dart 493；README.md 10。
  - `dart analyze lib/src/tools` → `No issues found!`（Dart SDK 3.14.5）。
- 入口/公开导出（lib/one_t_code.dart:49-55）：
  - `export 'src/tools/background.dart'`、`builtin.dart`、`comment_lint.dart`、`precise_edit.dart`、`tool.dart` 全量导出；
  - `file_tools.dart show pathGlobToRegExp`；`web_tools.dart show isLoopbackOrPrivateHost, stripHtml`；
  - `misc_tools.dart`、`shell_tool.dart` 未从公共库导出，仅经 `builtin.dart` 的 `buildBuiltinRegistry` 注册使用。
- 依赖的本项目模块（import 目标，`grep -rn "^import" lib/src/tools/*.dart`）：
  - `../core/errors.dart`、`../core/models.dart`、`../core/state.dart`、`../core/events.dart`、`../core/sha256.dart`
  - `../permissions/permissions.dart`、`../sandbox/sandbox.dart`
  - 外部引用本模块的位置（`grep -rn "tools/" lib bin test tool --include='*.dart'`）：`lib/src/app/bootstrap.dart:22`（builtin）、`lib/src/engine/engine.dart:23-24`（background、tool）、`lib/src/mcp/client.dart:10`（tool）、`lib/src/orchestrator/orchestrator.dart:12`（tool）；`test/` 经 `package:one_t_code/one_t_code.dart` 使用。

## 1. 死代码候选

| # | 文件:行号 / 符号 | 类型 | 置信度（可删/待确认/不可删） | 证据（全局搜索命令与结论） | 建议动作 | 优先级（P0/P1/P2/无） |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | lib/src/tools/shell_tool.dart:83,134 `errBuf`（局部 `StringBuffer`） | 未使用局部变量 | 可删 | `grep -n "errBuf" lib/src/tools/shell_tool.dart` → 仅 83 行声明、134 行 `+ errBuf.toString()`，全文无 `.write` 调用，恒为空串。分析器不报是因为该变量被读取。 | 删除 83 行及 134 行的 `+ errBuf.toString()`。 | P2 |
| 2 | lib/src/tools/precise_edit.dart:74-85 `PreciseEditResult.isError` | 不可达字段（写入后从不读取） | 待确认（公共导出类字段） | `grep -rnF "PreciseEditResult" lib test --include='*.dart'` 只命中定义文件；唯一调用方 `PreciseEditTool.run`（precise_edit.dart:233-235）只用 `res.ok`/`res.content`/`res.metadata`，从未读 `isError`；全仓 `\.isError` 命中均为 `ToolResult.isError`（models.dart:165 等）。 | 删除字段并在构造处去掉 `isError: true`；或改为只暴露 `ok`/`content`。 | P2 |
| 3 | lib/src/tools/precise_edit.dart:109 `PreciseEditEngine.invalidate` | 无调用方的公开方法 | 待确认（导出 API） | `grep -rn "invalidate(" lib test --include='*.dart'` → 仅 `precise_edit.dart:109` 自身、`tui/screen.dart:130`（渲染器）、`test/tui_test.dart:184`（渲染器），无任何 `PreciseEditEngine.invalidate` 调用。 | 若保留缓存 API 则应让 Write/Edit/MultiEdit/NotebookEdit 调用它（见 §2 #14）；否则删除。 | P2 |
| 4 | lib/src/tools/precise_edit.dart:92 `cachedIndexes` | 测试/诊断 getter | 不可删 | `grep -rn "cachedIndexes" lib test` → 仅定义与 `test/subsystems_test.dart:908` 断言；注释标明“测试/诊断用”。 | 保留。 | 无 |
| 5 | lib/src/tools/builtin.dart:10 `buildBuiltinRegistry(preciseEditEngine:)` 参数 | 生产路径无人传参 | 待确认（公共导出函数参数） | `grep -rn "preciseEditEngine\|PreciseEditEngine" lib test --include='*.dart'` → 仅 builtin.dart:10,17 与 precise_edit.dart 自身；唯一生产调用方 `lib/src/app/bootstrap.dart:106-109` 只传 `allowPrivateFetch`、`searchUrl`。`PreciseEditTool` 因此总自建引擎（precise_edit.dart:192）。 | 若无需跨工具共享缓存，删除该参数；否则让 bootstrap 构造并注入共享 `PreciseEditEngine`。 | P2 |
| 6 | lib/src/tools/shell_tool.dart:14,16,39,41 `BashTool.shellOverride` | 无调用方传参 | 可删 | `grep -rn "shellOverride" lib bin test tool --include='*.dart'` → 仅 shell_tool.dart 自身；注册处 `builtin.dart:21` 使用无参 `BashTool()`；文件未从公共库导出。 | 删除字段/构造参数与 `?? shellOverride` 分支。 | P2 |
| 7 | lib/src/tools/background.dart:53 `BackgroundManager.list()` | 无调用方 | 可删 | `grep -rnF ".list()" lib test --include='*.dart' \| grep -i "bg\|background"` → 无结果；其余 `.list()` 均为 `Directory.list()`。 | 删除；需要诊断时再加。 | P2 |
| 8 | lib/src/tools/misc_tools.dart:86-88 `TaskTool` 的 `ctx.depth >= maxDepth` 分支 | 生产路径不可达分支 | 待确认（依赖宿主注入方式） | 引擎主上下文 `engine.dart:711` 恒 `depth: 0`；子代理上下文 `engine.dart:952` 传 `depth: depth + 1` 但 `engine.dart:961` 设 `runSubagent: null`，故 `TaskTool.run` 先在 misc_tools.dart:85 返回“不支持子代理”，86-88 永不触发；`runSubagent` 闭包（engine.dart:726）固定回传 `depth: 0`。 | 统一把当前 `depth` 透传进 `runSubagent` 回调（与 orchestrator.dart:468 的 `ctx.depth >= 2` 对齐），或删除该分支。 | P2 |
| 9 | lib/src/tools/tool.dart:61 `ToolRegistry.has` | 仅测试使用 | 不可删 | `grep -rn "\.has(" lib test --include='*.dart'`（排除 `args.has`/`store.has`）→ 仅 `test/subsystems_test.dart:887`。 | 保留。 | 无 |
| 10 | lib/src/tools/comment_lint.dart:23 `isCodeFile` | 导出 API，仅内部调用 | 不可删 | `grep -rn "isCodeFile" lib test` → comment_lint.dart:23 定义、:41 内部调用；属公共导出符号。 | 保留。 | 无 |

## 2. 复杂代码与八类模式命中

阈值（小型项目档位）：单文件有效代码行 ≤400；单函数 ≤50；参数 ≤4；圈复杂度 ≤10；认知复杂度 ≤15；嵌套深度 ≤3；文件内导入数 ≤30；单文件导出符号 ≤15。

实测文件规模（`for f in lib/src/tools/*.dart; do grep -vE '^\s*$|^\s*//' "$f" | wc -l; done`）：

| 文件 | 总行 | 有效代码行 | import 数 | 是否超阈值 |
| --- | --- | --- | --- | --- |
| file_tools.dart | 493 | 467 | 7 | 超（>400） |
| precise_edit.dart | 237 | 200 | 8 | 否 |
| web_tools.dart | 196 | 181 | 5 | 否 |
| background.dart | 164 | 145 | 7 | 否 |
| misc_tools.dart | 157 | 147 | 3 | 否 |
| shell_tool.dart | 162 | 147 | 6 | 否 |
| tool.dart | 153 | 135 | 7 | 否 |
| comment_lint.dart | 137 | 122 | 0 | 否 |
| builtin.dart | 32 | 30 | 7 | 否 |

| # | 位置（文件:起止行） | 指标 | 实测数值 | 模式（多余抽象/绕路逻辑/布尔开关/隐式状态/过度泛化/重复实现/死分支/命名背离） | 重构建议 | 优先级 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | lib/src/tools/file_tools.dart:176,182-190（`WriteTool.run`） | 正确性缺陷（循环边界） | `lastWriteIdx = hasTrailingNewline ? rawLines.length : rawLines.length - 1`；以 `"a\n"` 为例：`rawLines=['a','']`、`lastWriteIdx=2`，i=0 写 `a\n`，i=1 写 `''` 且 `1<2` 再写 `\n`，落盘为 `"a\n\n"`，**凡以换行结尾的内容都会多写一个空行**。测试 `test/tools_test.dart:25` 用 `'l1\nl2\nl3\n'` 写入但只断言 `Read` 第 2 行，未断言文件字节，故未捕获。 | 死分支 | `lastWriteIdx` 统一取 `rawLines.length - 1`（两种结尾都成立）；在 `tools_test.dart` 增加落盘内容精确断言。 | P0 |
| 2 | lib/src/tools/file_tools.dart:1-493 | 单文件有效代码行 | 有效 467 > 400；承载 7 个工具 + 3 个路径/遍历辅助函数 | 重复实现 | 拆为 `read_tool.dart` / `write_edit_tools.dart`（Write/Edit/MultiEdit + 进度辅助）/ `notebook_tool.dart` / `search_tools.dart`（Glob/Grep + `_walkFiles`/`_looksBinary`/`pathGlobToRegExp`）。 | P1 |
| 3 | lib/src/tools/shell_tool.dart:45-161（`BashTool.run`） | 函数长度 / 状态标志 | 117 行 > 50；局部可变布尔/缓冲 5 个以上：`sandboxed`、`truncatedOut`、`truncatedErr`、`timedOut`、`cancelled` + 死变量 `errBuf` | 隐式状态 | 抽出 `_startProcess`、`_pumpOutput`（封装限长读取，返回 `(bytes, truncated)`）、`_formatResult`，将逃逸标志改为结果记录对象。 | P1 |
| 4 | lib/src/tools/precise_edit.dart:112-185（`PreciseEditEngine.editRange`） | 函数长度 / 参数个数 | 74 行 > 50；5 个参数（absPath、startLine、endLine、newText、expectedSha256）> 4；返回自造 `PreciseEditResult` | 绕路逻辑 | 用 `({String absPath, int startLine, int endLine, String newText})` 请求对象或把 `expectedSha256` 合并进校验对象；拆分“校验范围/哈希”与“原子替换写盘”两个私有方法；直接返回 `ToolResult`。 | P1 |
| 5 | lib/src/tools/tool.dart:68-131（`validateJsonSchema`） | 函数长度 | 64 行 > 50 | 绕路逻辑 | 按 type/string/number/object/array 拆为私有校验函数；类型开关保持无状态。 | P2 |
| 6 | lib/src/tools/tool.dart:11-39（`ToolContext`） | 构造参数 / 字段数 | 11 个字段与构造参数（cwd、cancel、depth、sandbox、snapshot、setTodos、runSubagent、askUser、loadSkill、background、onProgress）> 4 | 过度泛化（上帝上下文） | 按关注点分组为子对象（如 `ToolHooks`、`SubagentPort`）或传能力接口；保持注入显式。 | P2 |
| 7 | lib/src/tools/web_tools.dart:79-131（`WebFetchTool.run`） | 函数长度 / 嵌套深度 | 53 行 > 50；控制嵌套 `try → await for → if cancel → if >max` = 4 > 3 | 绕路逻辑 | 抽出 `_resolveAndGuard(uri)`（含内网校验）、`_readLimited(resp, cancel)`；返回统一结果后组装文本。 | P2 |
| 8 | lib/src/tools/file_tools.dart:166-203（`WriteTool.run`） | 嵌套深度 | `try → if(rawLines) → for → if(cancel)` = 4 > 3（另 #1 正确性缺陷同函数） | 绕路逻辑 | 抽 `_writeLines(sink, rawLines, ctx, total)` 降低嵌套；配合 #1 修复边界。 | P2 |
| 9 | lib/src/tools/file_tools.dart:446-492（`GrepTool.run`） | 嵌套深度 | `for → try → for → if(match) → if(count>=200)` = 5 > 3；函数 47 行接近 50 | 隐式状态 | 抽 `_searchFile(...)` 返回命中行列表，外层只负责 glob 过滤与 200 条上限。 | P2 |
| 10 | lib/src/tools/shell_tool.dart:101-107（stderr 限长监听） | 条件分支缺陷（与 stdout 分支不对称） | `errBytes` 未满但单块超 `remain` 时只写入 `sublist`，**未置 `truncatedErr = true`**；只有满缓冲后才置位；第 134 行还拼接了恒空的 `errBuf` | 死分支 | 复用 #3 的限长读取助手，对 stdout/stderr 用同一 `(bytes, truncated)` 逻辑。 | P2 |
| 11 | lib/src/tools/shell_tool.dart:37-42 vs lib/src/tools/background.dart:57-65 | 重复实现 | 两处各自硬编码 Windows `cmd.exe /c`、POSIX `/bin/sh -c`；`BackgroundManager.start` 无法感知 `BashTool.shellOverride`，行为不一致 | 重复实现 | 抽出共享 `buildShellCommand(command, {shellOverride})`，前台/后台复用并尊重沙箱包装。 | P2 |
| 12 | lib/src/tools/precise_edit.dart:74-85（`PreciseEditResult`） | 类型重复 | 字段 `ok/isError/content/metadata` 与 `core/models.dart:165-169` 的 `ToolResult(content, isError, metadata)` 等价，调用方还需手动映射（precise_edit.dart:233-235） | 多余抽象 | 删除 `PreciseEditResult`，`editRange` 直接返回 `ToolResult`。 | P2 |
| 13 | lib/src/tools/file_tools.dart:176,209 与 lib/src/tools/precise_edit.dart:168 | 重复实现（行数/换行计数） | 三处各自计算 `'\n'.allMatches(text).length + (text.endsWith('\n') ? 0 : 1)`（precise_edit.dart:168 另算 `newLineCount`）；`WriteTool.run` 内联进度循环与 `_emitLineProgress`（file_tools.dart:207-217）逻辑重叠 | 重复实现 | 提取 `countNewLines(String)` 工具函数到 `precise_edit.dart` 或独立 `line_utils.dart`；Write 复用 `_emitLineProgress` 的计数约定。 | P2 |
| 14 | lib/src/tools/precise_edit.dart:88-107,164-167（`PreciseEditEngine._cache`） | 隐式状态（缓存一致性） | 缓存仅靠 `matches(stat)` 的 `size + modified` 判断（precise_edit.dart:39、101-102）；`Write/Edit/MultiEdit/NotebookEdit` 改文件后不调用 `invalidate`（`invalidate` 无调用方，见 §1 #3）；同毫秒同大小改写会读到旧行索引。 | 隐式状态 | 统一文件写入后调用 `preciseEditEngine.invalidate(abs)`，或将引擎实例挂到共享上下文；至少改为按内容哈希或重新 read 校验。 | P2 |
| 15 | lib/src/tools/background.dart:46,68,72-75 | 隐式状态（资源生命周期） | `_tasks[id] = task` 后仅在退出时设 `exitCode`，从不从 `_tasks` 移除；`killAll`（93-103）也只 kill 不清理；长会话中后台任务表与输出缓冲无界增长 | 隐式状态 | 任务完成并读取后按 TTL 清理，或设置最大保留任务数（如 20）；`killAll` 后清空表。 | P2 |
| 16 | lib/src/tools/misc_tools.dart:86-88（`TaskTool` 深度检查） | 死分支 | `ctx.depth >= maxDepth` 不可达（证据见 §1 #8：engine.dart:711/726/952/961）；该分支返回文案“子代理嵌套深度已达上限（2 层）”易误导维护者 | 死分支 | 按 §1 #8 透传真实 depth 或删除分支，并只保留一处深度上限常量。 | P2 |

八类模式排查结论：多余抽象 #12；绕路逻辑 #4,5,7,8；布尔开关 #3 中 `sandboxed/truncatedOut/truncatedErr/timedOut/cancelled`；隐式状态 #14,15；过度泛化 #6；重复实现 #2,11,13；死分支 #1,10,16（另 `TaskTool` 文案与实现不一致）；命名背离未发现明显命中（`BashTool` 同时含 `BashOutput/KillShell` 类属文件组织问题，已归 #2 的拆分建议）。`comment_lint.dart`、`builtin.dart` 未发现超阈值项或死分支。

## 3. 循环依赖与边界违规

| # | 依赖链 / 违规导入 | 说明 | 修复方案 |
| --- | --- | --- | --- |
| 1 | lib/src/tools/tool.dart:8 `import 'background.dart';` ↔ lib/src/tools/background.dart:8 `import 'tool.dart';` | 模块内循环依赖：`tool.dart` 为 `ToolContext.background` 字段引用 `BackgroundManager`；`background.dart` 为 `BackgroundTask/BashOutputTool/KillShellTool` 定义引用 `BaseTool`、`ToolSpec`、`ToolResult`、`ToolContext`。`grep -rn "^import" lib/src/tools/*.dart` 可复核。Dart 允许循环 import 但造成强耦合，且 §1 #7 的 `BackgroundManager.list`、§2 #11 的命令构造重复都与此结构有关。 | 拆分 `background.dart`：把 `BackgroundTask`/`BackgroundManager`（含协议接口）移到 `background_manager.dart`，只依赖 `core/events.dart`、`core/models.dart`、`sandbox/sandbox.dart`，不 import `tool.dart`；`tool.dart` 只 import 该新文件；`background.dart` 保留 `BashOutputTool`/`KillShellTool` 并 import 两者。 |
| 2 | 模块外依赖方向（核对无违规） | 出边：`tools/* → core/{errors,models,state,events,sha256}`、`permissions/permissions.dart`、`sandbox/sandbox.dart`；这些目标文件的 import（`grep -rn "^import" lib/src/core/... lib/src/sandbox/sandbox.dart lib/src/permissions/permissions.dart`）均不指向 `tools/`，无跨模块回边。入边：`app/bootstrap.dart`（组合根）、`engine/engine.dart`、`mcp/client.dart`、`orchestrator/orchestrator.dart` 仅依赖 `tools/tool.dart` 抽象与 `tools/background.dart`，方向为“外层 → 内层工具模块”，符合分层。 | 保持；修复 #1 后依赖图无环。 |

## 4. 未核查项

- 未运行完整的 `dart test`（仅执行 `dart analyze lib/src/tools`，无告警）；§2 #1（Write 末尾换行多写空行）与 #10（stderr 部分截断未置位）由静态逐行推演得出，未新增测试文件验证。
- `web_tools.dart` 内网地址判定未做安全专项审计（仅确认 `isLoopbackOrPrivateHost` 覆盖 IPv4 私网/环回/链路本地与 IPv6 loopback/ULA/link-local；未核查 IPv4-mapped IPv6、CGNAT 100.64/10 等边界），建议在安全分片复核。
- `lib/src/tools/README.md` 与实现一致性已核对（除 README 称 “Write 写入前统一校验垃圾注释” 对 NotebookEdit 未生效这一事实外，无虚假描述；NotebookEdit 不改写 claim）。NotebookEdit 写前仅快照、不调用 `junkCommentRejection`（file_tools.dart:349-380），若需全工具一致可在后续补齐。

## 5. 分片结论

- P0：1 项；P1：3 项；P2：20 项（§1 中 7 项 P2 + §2 中 12 项 P2 + §3 中 1 项 P2；§1 #4/#9/#10 标为“不可删/无优先级”）
- 关键位置：
  - **P0 正确性缺陷**：[file_tools.dart:176](D:/31702/1t-code/lib/src/tools/file_tools.dart#L176) / [file_tools.dart:182-190](D:/31702/1t-code/lib/src/tools/file_tools.dart#L182-L190) `WriteTool.run` 对以 `\n` 结尾的 content 多写一个空行（现有测试未断言落盘字节）。
  - **P1 复杂度**：[file_tools.dart:1-493](D:/31702/1t-code/lib/src/tools/file_tools.dart#L1-L493)（有效 467 行 > 400）；[shell_tool.dart:45-161](D:/31702/1t-code/lib/src/tools/shell_tool.dart#L45-L161) `BashTool.run` 117 行；[precise_edit.dart:112-185](D:/31702/1t-code/lib/src/tools/precise_edit.dart#L112-L185) `editRange` 74 行 / 5 参数。
  - **循环依赖**：[tool.dart:8](D:/31702/1t-code/lib/src/tools/tool.dart#L8) ↔ [background.dart:8](D:/31702/1t-code/lib/src/tools/background.dart#L8)。
  - **确定性死代码**：[shell_tool.dart:83](D:/31702/1t-code/lib/src/tools/shell_tool.dart#L83) `errBuf`；[shell_tool.dart:14](D:/31702/1t-code/lib/src/tools/shell_tool.dart#L14) `shellOverride`；[background.dart:53](D:/31702/1t-code/lib/src/tools/background.dart#L53) `BackgroundManager.list`；[precise_edit.dart:78](D:/31702/1t-code/lib/src/tools/precise_edit.dart#L78) `PreciseEditResult.isError`；[precise_edit.dart:109](D:/31702/1t-code/lib/src/tools/precise_edit.dart#L109) `invalidate` 无调用方。
