# 审计分片：cross（跨模块分析）

- 范围：`lib/src/**`（76 个文件）+ `lib/one_t_code.dart`；外部使用面 `bin/`、`test/`、`tool/`
- 审计人：audit-cross
- 日期：2026-12-28
- 方法：静态解析所有相对 `import`/`export` 构建文件级与模块级有向图并枚举环；N=5 行归一化块（去空白、字符串/数字归一）匹配跨文件重复；正则提取导出文件顶层公开符号并全局检索 `bin/ test/ tool/`。只读分析，未修改源码。

## 模块概况

- 文件数与总行数：`lib/src` 76 个 `.dart`，17,633 行；另有入口 `lib/one_t_code.dart`（74 行，73 条 `export`）。
- 入口/公开导出：`lib/one_t_code.dart` 导出 73/76 个源文件；未导出 3 个：`providers/http_support.dart`、`tools/misc_tools.dart`、`tools/shell_tool.dart`。
- 依赖的本项目模块（顶层目录共 18 个）：acp、app、config、context、core、engine、extensions、headless、i18n、mcp、orchestrator、permissions、providers、sandbox、sessions、tools、tui、update。

### 模块规模表

import 数 = 该模块所有文件 `import` 行总数（含 `dart:` 与相对导入）；括号内为相对导入数。

| 模块 | 文件数 | 总行数 | import 数（相对） | 内部被谁依赖（模块级入边） |
| --- | ---: | ---: | ---: | --- |
| tui | 19 | 6022 | 91（70） | 无（最上层，仅 bin 引用） |
| tools | 9 | 1740 | 50（33） | app、engine、mcp、orchestrator |
| providers | 9 | 1496 | 52（33） | app、headless、mcp、tui |
| engine | 1 | 1036 | 23（20） | app、headless、orchestrator、tui |
| core | 9 | 1003 | 12（7） | 全部模块（含反向依赖 context） |
| mcp | 2 | 855 | 17（10） | app |
| sessions | 3 | 723 | 12（5） | app、engine、orchestrator、tui |
| extensions | 6 | 678 | 17（8） | app、engine、headless、tui |
| config | 3 | 662 | 13（7） | app、engine、extensions、headless、mcp、providers |
| context | 3 | 648 | 7（5） | app、config、context、engine、extensions、mcp、orchestrator、providers、sessions、tui |
| orchestrator | 2 | 633 | 12（9） | tui |
| update | 2 | 526 | 10（4） | tui |
| app | 2 | 439 | 25（23） | acp、headless、tui |
| headless | 2 | 339 | 15（9） | 无（bin 引用） |
| permissions | 1 | 305 | 3（2） | app、config、engine、orchestrator、tools |
| i18n | 1 | 238 | 1（0） | tui |
| acp | 1 | 173 | 6（3） | 无（bin 引用） |
| sandbox | 1 | 117 | 1（0） | app、engine、tools |
| **合计** | **76** | **17633** | **367（248）** | — |

跨模块依赖边数量（出现次数）Top：`tui→core` 15、`providers→core` 15、`tools→core` 12、`engine→core` 7、`mcp→core` 5、`app→config`/`app→core`/`app→extensions`/`engine→extensions`/`extensions→context` 各 4。

## 1. 死代码候选（导出面，均为“待确认”）

> 仅统计“符号在 `bin/ test/ tool/` 的文本中 0 次出现”，不代表可删除：多数是库公开 API 或仅被 `lib/src` 内部使用。证据命令：`grep -rnw "<Sym>" bin test tool`（脚本以单词边界匹配全部外部 `.dart`）。

| # | 文件:符号 | 类型 | 置信度 | 证据（命令与结论） | 建议动作 | 优先级 |
| --- | --- | --- | --- | --- | --- | --- |
| E1 | `lib/src/context/project_rules.dart`：`ProjectRule`、`kProjectRules`、`missingProjectRules`、`buildIncrementalRulesSection` | 整文件导出无外部使用 | 待确认 | `grep -rnw "buildIncrementalRulesSection\|missingProjectRules\|ProjectRule\|kProjectRules" bin test tool` → 无命中；仅 `lib/src/context/context.dart:6` 与 `engine/context` 内部引用 | 若要精简公共 API，可改为不导出或仅导出需要的符号 | P2 |
| E2 | `lib/src/extensions/skill_commands.dart`：`SkillCommand` | 整文件导出无外部使用 | 待确认 | `grep -rnw "SkillCommand" bin test tool` → 无命中；`extensions/commands.dart` 内部引用 | 同上 | P2 |
| E3 | `lib/src/tui/win_console.dart`：`enableWindowsVtConsole`、`restoreWindowsConsole` | 整文件导出无外部使用 | 待确认 | `grep -rnw "enableWindowsVtConsole\|restoreWindowsConsole" bin test tool` → 无命中；`tui/terminal.dart` 内部引用 | 同上 | P2 |
| E4 | 其余 95 个公开符号在外部 0 次命中，典型：`lib/src/tools/file_tools.dart` 的 `ReadTool/WriteTool/EditTool/MultiEditTool/NotebookEditTool/GlobTool/GrepTool`、`lib/src/tools/precise_edit.dart` 的 `LineIndex/PreciseEditResult/PreciseEditTool`、`lib/src/tools/comment_lint.dart` 的 `junkCommentRejection/isCodeFile/findJunkComments/JunkCommentFinding`、`lib/src/providers/anthropic.dart` 的 `AnthropicProvider`、`lib/src/providers/openai_chat.dart` 的 `OpenAiChatProvider`、`lib/src/providers/openai_responses.dart` 的 `OpenAiResponsesProvider`、`lib/src/tui/modal.dart` 的 `drawInfoModal/drawSessionPicker/drawModelPicker/wrapInfoLines/drawUpdateProgressModal` 等 | 导出符号外部未用 | 待确认 | 逐符号单词边界检索 `bin test tool`，共 95 个未命中（脚本 `TOTAL UNUSED OUTSIDE lib/: 95`） | 多数是测试通过 `buildBuiltinRegistry()` / `Engine` 间接使用的公开 API，不建议据此删除；若需要收紧 API 可分批改为 `show` 导出 | P2 |

## 2. 重复实现与复杂代码

以下均为跨文件重复证据（含 N=5 行精确归一化命中 + 人工核对）。

| # | 位置（文件:起止行） | 指标 | 实测数值 | 模式 | 重构建议 | 优先级 |
| --- | --- | --- | --- | --- | --- | --- |
| D1 | `providers/anthropic.dart:199-300`、`providers/openai_chat.dart:146-234`、`providers/openai_responses.dart:136-234` | 重复流式循环骨架（取消检查、`sseJson` 迭代、`jsonDecode` 兜底 `{'__raw_invalid_json': raw}`、`UsageEvent(TokenUsage(...))`、catch 分支 `mapStreamError(e)`） | 3 处；`request.cancel?.isCancelled ?? false` 每文件 5 次；`__raw_invalid_json` 3 处；`capabilities(String model) => modelCapabilities[model] ?? capabilitiesWithCatalog(...)` 3 份完全相同（anthropic:35-37、openai_chat:35-37、openai_responses:33-35） | 重复实现 | 在 `http_support.dart` 提取公共 `streamSse` 驱动/工具参数 JSON 解析（`decodeToolInput(raw)`）/ `emitUsage` 辅助；`capabilities` 覆盖可下沉到混入或基类 | P1 |
| D2 | `providers/http_support.dart:74-113`（`_mapHttpError`）与 `providers/model_listing.dart:85-113`（`_mapError`） | 重复 HTTP 错误解析：JSON `error.message` 提取、`retry-after` 秒数解析、401/403/429 映射 | 归一化后 5 行块连续命中 5 段（`retry-after` 解析 7 行完全相同） | 重复实现 | 让 `model_listing.dart` 复用 `http_support.dart` 的错误映射（提取 `parseHttpErrorBody` / `parseRetryAfter`） | P1 |
| D3 | `headless/exec.dart:177-180` 与 `headless/plain.dart:149-152` | 同名 `_short(Object? v)` 函数逐字符相同 | 2 份，各 4 行 | 重复实现 | 提取到头文件共享私有 helper（如 `headless/common.dart`） | P2 |
| D4 | `tui/modal.dart:150-201`（`drawSessionPicker`）与 `tui/modal.dart:204-253`（`drawModelPicker`） | 整页选择器脚手架重复：`listTop/footerRows/visibleCount/pickerWindowTop` 计算、标题行、选中行高亮、footer 翻页提示 | 两函数各约 50 行，结构约 70% 相同（仅数据行渲染与 footer 文案不同） | 重复实现 / 过度泛化候选 | 抽取通用 `drawPickerFrame(...)`，列表项渲染用回调传入 | P2 |
| D5 | `engine/engine.dart:1015-1018`（`TaskToolDepth.max = 2`）与 `tools/misc_tools.dart:63`（`TaskTool.maxDepth = 2`） | 同一业务常量复制，并以注释“避免循环导入 misc_tools 的深度常量”规避依赖方向 | 2 份同值常量；`engine.dart:850` 与 `misc_tools.dart:86` 各自校验 | 重复实现 / 绕路逻辑（为绕开 tools↔engine 依赖而复制常量） | 将深度常量迁至 `core`（如 `core/models.dart` 或独立常量文件），两处共用 | P2 |
| D6 | `context/memory.dart:185`、`engine/engine.dart:764`、`orchestrator/orchestrator.dart:366`（以及 D3 的 `_short`） | 各自实现字符串截断 `_clip`/`clip`/`_short` | 4 处实现（截断长度、后缀 `...`/`\n…（已截断…）` 各不相同） | 重复实现 | 在 `core` 提供统一 `clipText`（可带自定义后缀），语义不同的保留参数化 | P2 |
| D7 | 其余归一化 5 行块命中：`tools/background.dart:107-115`、`tools/file_tools.dart:384-392`、`tools/misc_tools.dart:8-16` 的 `ToolSpec` 样板；`tools/shell_tool.dart:29-30` / `web_tools.dart:70-71` 的参数 `description` 说明 | 工具 schema 样板与描述文本重复 | 3 处 `ToolSpec` 头部结构相同，若干参数描述重复 | 重复实现（低风险） | 可选：为常用 `inputSchema` 片段（如 `description` 参数）提供 builder 常量 | P2 |

### 复杂代码与八类模式命中（跨模块视角）

| # | 位置（文件:起止行） | 指标 | 实测数值 | 模式 | 重构建议 | 优先级 |
| --- | --- | --- | --- | --- | --- | --- |
| C1 | `lib/src/tui/app.dart` 整文件 | 单文件行数 | 2224 行（阈值 ≤400），模块 `tui` 合计 6022 行、19 文件 | 复杂度集中 | 按弹窗/头部/输入/会话切换拆分为多个文件 | P1 |
| C2 | `lib/src/tui/transcript.dart` | 单文件行数 | 797 行（>400） | 复杂度集中 | 拆分渲染与增量 JSON 解析 | P2 |
| C3 | `lib/src/tools/file_tools.dart` | 单文件行数 | 493 行（>400） | 复杂度集中 | 按工具拆分 | P2 |
| C4 | `lib/src/tui/app.dart` 单文件导入数 | 导入数 | 跨模块依赖 app/context/core/engine/extensions/i18n/orchestrator/providers/sessions/update 共 10 个模块 | 边界过宽 | 结合 C1 拆分，降低 tui 顶层聚合 | P2 |

## 3. 循环依赖与边界违规

解析结果：**文件级环 2 个，模块级环 1 个**（模块环由文件环之一放大；另一文件环在 tools 模块内部）。

| # | 依赖链 / 违规导入 | 说明 | 修复方案 |
| --- | --- | --- | --- |
| L1 | `lib/src/context/context.dart:5` `import 'memory.dart' show userMemoryPath;` → `lib/src/context/memory.dart:3` `import 'context.dart' show stateHome;` → 回到 `context.dart` | 文件级 2 节点环（context 模块内部）：`context.dart` 需要记忆路径常量，`memory.dart` 需要 `stateHome` 拼路径 | 将路径常量（`userMemoryFileName`/`userMemoryPath`）下沉到 `context.dart` 或独立 `paths.dart`，`context.dart` 不再 import `memory.dart` |
| L2 | `lib/src/tools/background.dart:8` `import 'tool.dart';` → `lib/src/tools/tool.dart:7` `import 'background.dart';` → 回到 `background.dart` | 文件级 2 节点环（tools 模块内部）：`ToolContext.background` 需要 `BackgroundManager` 类型，`background.dart` 的 `BashOutputTool`/`KillShellTool` 继承 `BaseTool` | 把 `ToolContext`/`BaseTool` 契约抽到不依赖具体工具的 `tool.dart` 基础层，将 `BackgroundManager` 接口或类型定义移到 `tool.dart` 侧（或使用 `abstract interface` 解耦） |
| L3 | 模块级环：`context` → `core`（`lib/src/context/context.dart:3-4` import `../core/events.dart`、`../core/models.dart`）与 `core` → `context`（`lib/src/core/logger.dart:3` `import '../context/context.dart' show dataHome;`） | 分层违规：AGENTS.md 规定 `core` 为纯模型/事件/错误层，但 `core/logger.dart` 反向依赖 `context` 的 `dataHome`，形成 `context ↔ core` 模块环 | 将 `dataHome`/路径推导逻辑下沉到独立 leaf（如 `core/paths.dart`，或让 `HarnessLogger` 由调用方注入路径），`context` 再从 `core` 复用；`core` 不得 import 任何其它业务模块 |
| L4 | 跨模块边界观察：`headless` 依赖 `app`（入口层）与 `providers`（2 处），`tui` 依赖 `orchestrator`/`update`（单向，无环） | 不构成环，但 `headless → app`（`headless/exec.dart`、`plain.dart` 使用 `app/bootstrap.dart`）使 headless 与 TUI 入口共享 `AppBundle`，耦合入口装配；`app → headless` 不存在，方向可接受 | 记录为观察项；若后续 headless 需要独立测试，可将 `bootstrap` 抽为不依赖 TUI 的工厂 |
| L5 | 依赖方向统计：`tui` 是唯一无入边的顶层模块（仅 `bin` 引用），`core` 被 18 个模块中 17 个引用 | 除 L3 外模块图整体为 DAG（topological 可行） | 维持禁止 `core→业务模块` 的约束，可加 CI 检查（如 `grep -rn "import '../context" lib/src/core` 必须为空） |

### 导出审计（任务 3）

- 入口 `lib/one_t_code.dart` 共 73 条 `export`，覆盖 73 个文件；3 个源文件未被导出：`providers/http_support.dart`、`tools/misc_tools.dart`、`tools/shell_tool.dart`。
- 外部（`bin/ test/ tool/`）符号命中为 0 的导出符号共 95 个，见第 1 节 E1–E4；证据脚本按单词边界匹配 `bin/ test/ tool/` 全部 `.dart`。
- 3 个导出文件整体在外部 0 命中：`context/project_rules.dart`、`extensions/skill_commands.dart`、`tui/win_console.dart`（均仅被 `lib/src` 内部 import；`bin/1t.dart` 直接 import 具体 `src/` 路径，未走 `one_t_code.dart`）。

### 公开 API 一致性（任务 4，仅报告）

- AGENTS.md 提及的公共概念核对：`stateHome` / `userDataHome` / `projectDataHome` / `setDataHomeOverride`（`context/context.dart`，已导出）、`LineIndex` / `PreciseEditResult` / `PreciseEditEngine` / `PreciseEditTool`（`tools/precise_edit.dart`，已导出；注意 AGENTS 写的 `PreciseEdit` 是工具名而非类名）、`junkCommentRejection`（`tools/comment_lint.dart`，已导出）、`MockProvider`（`providers/mock.dart`，已导出）、`reduceEvent` / `EventTypes` / `TranscriptModel` / `SessionStore`（已导出）；`EngineHarness` 为 `test/helpers.dart` 测试辅助，不属于库公开 API。**未发现 AGENTS 明确要求导出而漏导出的符号。**
- 潜在不一致（待确认）：未导出的 3 个文件包含公开工具/基础设施符号：`tools/shell_tool.dart` 的 `BashTool`、`tools/misc_tools.dart` 的 `TodoWriteTool` / `TaskTool` / `SkillTool` / `AskUserQuestionTool`、`providers/http_support.dart` 的 `HttpResponseHandle` / `postJsonForStream` / `mapStreamError` / `sseJson`。这些符号对 `package:one_t_code/one_t_code.dart` 消费者不可见，只能经 `buildBuiltinRegistry()` 间接获取；与 AGENTS“新增公共符号必须同步导出”存在张力。测试也未从外部直接引用它们（`grep -rnw "BashTool\|TodoWriteTool\|TaskTool\|SkillTool\|AskUserQuestionTool" test bin tool` 无命中）。
- 部分导出使用 `show` 收窄：`tools/file_tools.dart` 仅导出 `pathGlobToRegExp`（`ReadTool`/`WriteTool`/`EditTool`/`MultiEditTool`/`NotebookEditTool`/`GlobTool`/`GrepTool` 不可从公共入口直接取）；`tools/web_tools.dart` 仅导出 `isLoopbackOrPrivateHost`、`stripHtml`（`WebFetchTool`/`WebSearchTool` 未导出）。属有意收敛还是遗漏需维护者确认。

## 4. 未核查项

- 环检测仅覆盖 `lib/src/**` 的静态 `import`/`export`；未解析 `part`/`part of`（仓库未使用）、条件导入或 `bin/1t.dart` 直接 import `src/` 形成的“星形入口”，不影响环结论。
- 重复检测采用文本归一化（小写保留、字符串/数字替换为占位），可能漏掉重命名后的同构逻辑（如各 provider 字段名不同但结构相似的解析代码），已用人工抽查补足主要项；未做 AST/语义级克隆检测。
- 导出符号提取基于行首正则，可能漏掉 `extension` 成员、getter、顶层箭头函数写法（`foo() => ...`）或抽象类中的静态成员；95 个“外部未用”符号均为“待确认”，未逐一核对是否为有意公开 API。
- 未运行 `dart analyze`/`dart test`（只读审计，不改源码）；未评估运行时性能与内存。

## 5. 分片结论

- 文件级循环依赖 2 个（L1 `context/context.dart ↔ context/memory.dart`，L2 `tools/background.dart ↔ tools/tool.dart`）；模块级循环依赖 1 个（L3 `context ↔ core`，源于 `core/logger.dart` 反向依赖 `context.dart` 的 `dataHome`）；另记录 2 个边界观察项（L4/L5）。
- 跨文件重复实现 6 组（D1–D6，含 providers 三份流式循环、HTTP 错误映射两份、headless `_short` 两份、picker 渲染两份、`TaskToolDepth` 常量两份、截断函数四处），低风险 schema 样板重复 1 组（D7）。
- 导出面：3 个源文件未导出（`http_support.dart`、`misc_tools.dart`、`shell_tool.dart`）；95 个公开符号在 `bin/test/tool` 无直接命中（待确认）；3 个导出文件整体无外部引用。
- 公开 API 一致性：AGENTS 提及符号无漏导出；未导出文件中的 `BashTool` 等工具类与 `show` 收窄导出为待确认项。
- P0：0 项；P1：3 项（D1、D2、C1）；P2：若干（见明细，含 L1/L2/L3 修复、D3–D7、E1–E4）。
- 关键位置：`lib/src/core/logger.dart:3`、`lib/src/context/context.dart:5`、`lib/src/context/memory.dart:3`、`lib/src/tools/background.dart:8`、`lib/src/tools/tool.dart:7`、`lib/src/providers/anthropic.dart:199`、`lib/src/providers/openai_chat.dart:146`、`lib/src/providers/openai_responses.dart:136`、`lib/src/providers/http_support.dart:74`、`lib/src/providers/model_listing.dart:85`、`lib/src/headless/exec.dart:177`、`lib/src/headless/plain.dart:149`、`lib/src/tui/modal.dart:150`、`lib/src/engine/engine.dart:1015`、`lib/src/tools/misc_tools.dart:63`、`lib/one_t_code.dart`。
