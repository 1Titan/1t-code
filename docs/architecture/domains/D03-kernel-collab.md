# D03 内核与协作（kernel-collab）

> 层级：logic ｜ 归属目录：`lib/kernel`、`lib/orchestrator`、`lib/bots`、`lib/customize`、`lib/stash`、`lib/extensions` ｜ 规模：203 个 Dart 文件，约 104,863 行 ｜ 数据：`docs/architecture/data/D03-kernel-collab.js`

## 1. 概述与职责

D03 是 1t-code 的「Agent 运行时与多智能体协作」逻辑层，位于顶层 UI（D01/D02）与底层引擎宿主（D09）、远程网络（D06）、平台数据（D08）之间。它用统一的 `AgentKernel` 接口屏蔽不同 Agent 后端（Claude Code、内置 1t-code Dart 引擎、Codex、第三方内核插件与 ACP）的差异，并提供事件溯源的多智能体编排器（Plan+QA 门禁与 Board）、Bot 生命周期、用户自定义配置、Stash 便签与 VSIX 扩展管理。

核心职责：

1. 定义 `AgentKernel` 抽象与 `KernelEvent` 事件流，经 `KernelRegistry` 注册并按需创建内核；上层只展示内核动态声明的能力。
2. 实现编排器 v3 的强制门禁：`orchestrator_plan(propose/iterate/review/approve)`，只有 QA 给出 `verdict=pass` 且 `score≥70` 的评审后，指挥官 `approve` 才解锁 `session_new` 派生 worker；`files_owned` 通过路径重叠检测加锁，防止并发写冲突。
3. 维护事件溯源看板（`board.jsonl` + 快照 + 读游标），通过 `board_post`/`board_read`、实时状态探针与图视图向协调者与成员提供协作上下文。
4. 管理内核插件的发现、安装、更新、健康检查与运行（Bun 宿主 + `PluginKernel` 代理）。
5. 提供 Bot 的持久化生命（timeline、`PEOPLE.md`、`WORLD.md`、群聊节拍与权限）、自定义配置（skills / subagents / commands / MCP）、Stash 便签以及扩展（VSIX/OpenVSX）。

## 2. 范围（目录/文件/包清单）

| 目录/文件 | 说明 |
| --- | --- |
| `lib/kernel/` | 内核抽象与适配器主目录（108 个 Dart 文件，约 44,918 行） |
| `lib/kernel/agent_kernel.dart` | `AgentKernel` 接口、`KernelContext`、`KernelCapability` |
| `lib/kernel/kernel_registry.dart` | `KernelRegistry`：内置内核注册表 |
| `lib/kernel/kernel_types.dart` | `KernelDescriptor`、`KernelOption`、`KernelCommand` 等类型 |
| `lib/kernel/kernel_event.dart` | sealed `KernelEvent` 事件族 |
| `lib/kernel/claude_code/` | Claude Code 适配器（内核、传输、翻译器、设置、引导、恢复） |
| `lib/kernel/codex/` | Codex 适配器与传输 |
| `lib/kernel/kernels/` | 内置 `one_t_engine` 内核与目录（`one_t_engine_kernel.dart`、`one_t_engine_catalog.dart`） |
| `lib/kernel/plugins/` | 内核插件管理、安装、Bun 运行时、`PluginKernel`、清单/图标/本地化 |
| `lib/kernel/acp/` | ACP 连接导出与 MCP 端点/HTTP 服务器 |
| `lib/kernel/antigravity/` | Antigravity 交接支持 |
| `lib/kernel/mock/` | 测试用 `MockKernels` 与脚本 |
| `lib/orchestrator/` | 编排器（14 个文件，约 16,881 行）：计划、运行时、看板、工具、宿主、技能与 UI |
| `lib/orchestrator/ui/` | Board Dock、Board Feed、阻塞横幅、图视图 |
| `lib/bots/` | Bot 模块（14 个文件，约 6,236 行） |
| `lib/customize/` | 自定义配置与插件视图（18 个文件，约 12,024 行） |
| `lib/stash/` | Stash 便签（26 个文件，约 17,567 行） |
| `lib/extensions/` | VSIX 解析、画廊客户端、管理后端与扩展 UI（23 个文件，约 7,237 行） |

## 3. 关键文件

以下列表与 `docs/architecture/data/D03-kernel-collab.js` 的 `keyFiles` 完全一致：

- `lib/kernel/agent_kernel.dart` — AgentKernel 抽象接口、KernelContext 与 KernelCapability 能力枚举
- `lib/kernel/kernel_registry.dart` — KernelRegistry：可选用内核（Claude Code、1t-code 引擎）的注册表
- `lib/kernel/kernel_types.dart` — KernelDescriptor / KernelOption / KernelCommand 等内核通用类型
- `lib/kernel/kernel_event.dart` — sealed KernelEvent 事件族（TurnStarted/TextDelta/ItemUpserted/InteractionRequested 等）
- `lib/kernel/one_t_engine_kernel.dart` — 导出内置 one_t_engine 内核实现（lib/kernel/kernels/one_t_engine_kernel.dart）
- `lib/kernel/claude_code/claude_code_kernel.dart` — Claude Code 内核适配器：传输、事件翻译、设置与恢复
- `lib/kernel/codex/codex_kernel.dart` — Codex 内核适配器（经 CodexTransport 驱动）
- `lib/kernel/plugins/kernel_plugin_manager.dart` — 内核插件管理器：安装、更新、健康检查、启用与运行状态
- `lib/kernel/acp/acp_connection.dart` — ACP 连接入口（转发 bao_remote 的 ACP 实现）
- `lib/kernel/transcript.dart` — 会话记录（Transcript）模型与序列化
- `lib/orchestrator/orchestrator_plan.dart` — OrchestratorPlan / OrchestratorPlanReview / OrchestratorPlanGate：Plan+QA 门禁状态机
- `lib/orchestrator/orchestrator_runtime.dart` — OrchestratorRuntime：成员管理、派工、files_owned 锁、看板投递与门禁校验
- `lib/orchestrator/orchestrator_board.dart` — OrchestratorBoardStore / OrchestratorEvent / OrchestratorSnapshot：事件溯源看板与实时状态
- `lib/orchestrator/orchestrator_tools.dart` — 注册 board_post / board_read / orchestrator_plan / orchestrator_control MCP 工具与技能
- `lib/orchestrator/ui/orchestrator_graph_view.dart` — 编排器图视图：成员节点与依赖边的自绘布局

其他重要文件：`lib/orchestrator/orchestrator_host.dart`、`lib/orchestrator/orchestrator_skill.dart`、`lib/orchestrator/orchestrator_board_io.dart`、`lib/orchestrator/orchestrator_tools_io.dart`、`lib/orchestrator/ui/orchestrator_board_dock.dart`、`lib/orchestrator/ui/orchestrator_board_feed.dart`、`lib/orchestrator/ui/orchestrator_coordinator_blocked_banner.dart`、`lib/kernel/claude_code/claude_code_transport.dart`、`lib/kernel/claude_code/claude_code_translator.dart`、`lib/kernel/codex/codex_transport.dart`、`lib/kernel/plugins/plugin_kernel.dart`、`lib/kernel/plugins/plugin_installer.dart`、`lib/kernel/plugins/bun_runtime_io.dart`、`lib/bots/bots.dart`、`lib/bots/bot_life.dart`、`lib/bots/bot_tools.dart`、`lib/bots/bot_prompt.dart`、`lib/customize/customization_store.dart`、`lib/customize/customizations.dart`、`lib/customize/customize_view.dart`、`lib/customize/mcp_probe.dart`、`lib/stash/stash_store.dart`、`lib/stash/stash_controller.dart`、`lib/stash/stash_forge.dart`、`lib/stash/stash_panel_view.dart`、`lib/extensions/vsix/vsix_reader.dart`、`lib/extensions/vsix/extension_manifest.dart`、`lib/extensions/gallery/open_vsx_client.dart`、`lib/extensions/gallery/extension_management_backend.dart`、`lib/extensions/ui/extensions_view.dart`。

## 4. 核心组件与数据流

### 4.1 内核抽象层

`AgentKernel`（`agent_kernel.dart:12`）定义单一接口：`descriptor`、`events`、`health`、`send(KernelTurn)`、`answer(requestId, answer)`、`cancel()`、`restart()`、`prepare()`、`release()`、`dispose()`、`stopped`。可选能力通过 `KernelCapability` 枚举（model、mode、permission、effort、commands、mcp、fork、rename、skills、subagents、remote 等）动态声明，UI 只显示已声明能力。

- **KernelRegistry**（`kernel_registry.dart:11`）是静态注册表，当前注册 `claude-code`（经 `startClaude`/`readClaudeHistory` 等宿主函数创建 `ClaudeCodeKernel`）和内置 `one_t_engine`（`OneTEngineKernel`，`isBuiltin: true`）；`use()` 可在测试中替换内核列表。Codex、Antigravity 与 ACP 通过内核插件机制接入。
- **事件流**：`KernelEvent` 为 sealed 类，包含 `TurnStarted`、`ActivityReported`、`TurnEnded`、`ItemUpserted`、`HistoryPrepended`、`TextDelta`、`ItemCompleted` 以及权限/交互请求等，由适配器转发给 D02 会话层渲染与 D08 持久化。
- **实现**：`ClaudeCodeKernel` 是体量最大的适配器（约 6,460 行），配合 `ClaudeTransport`（本地/远程/进程传输）、`claude_code_translator`、`claude_settings_guard`、`forked_runs`、`turn_stats`；`OneTEngineKernel`（约 1,600 行）桥接 D09 的 `packages/one_t_engine`；`CodexKernel` 经 `CodexTransport` 驱动。
- **插件内核**：`KernelPluginManager`（约 1,066 行）负责插件目录、下载/校验（`plugin_installer`）、Bun 运行时（`BunRuntime`，`bun_runtime_io.dart`）、进程通道（`plugin_channel`/`plugin_process`）、事件编解码（`plugin_event_codec`）与 `PluginKernel`（约 1,100 行）会话代理；`plugin_tools` 将插件工具暴露给宿主。

### 4.2 编排器：Plan+QA 门禁与 Board

- **计划模型**（`orchestrator_plan.dart`）：`OrchestratorPlan` 含 goal/architecture/plan/spec/tasks/acceptance；`OrchestratorPlanProposal` 每次提案递增版本并清空先前 QA 评审；`OrchestratorPlanReview` 仅当 `verdict == pass && score >= 70`（`passThreshold`）时 `passed` 为真。
- **门禁状态机**（`OrchestratorPlanGate`，`orchestrator_plan.dart:675`）：`planning → pendingApproval → executing`。`propose()` 要求 PLAN 与 SPEC 同时存在并通过 `validateForPlanning`；`addReview()` 校验评分范围 0–100 且失败评审必须给出 issues；`approve(merge?)` 仅在存在通过评审时成功，此后 `canSpawnWorkers` 为真。
- **运行时**（`OrchestratorRuntime`，`orchestrator_runtime.dart:620`）：持有 `_planGate`，实现 `proposePlan`/`submitReview`/`approvePlan`；管理成员（协调者、planner、QA、worker 角色）、会话派生（`session_new` 仅在 `sessionTools` 校验通过后允许）、`OrchestratorSpawnReservation` 预留防并发 TOCTOU、`files_owned` 路径重叠检测（`orchestratorPathsOverlap`）与 `OrchestratorOwnershipConflictException`。
- **看板**（`orchestrator_board.dart`）：`OrchestratorEvent`（type、from、to、text、seq、ts）写入 `board.jsonl`（`OrchestratorBoardStore.appendEvent`，平台 IO 在 `orchestrator_board_io.dart`）；`OrchestratorBoardMessage`、`OrchestratorLiveProbe`、`OrchestratorMemberView`、`OrchestratorEdge`、`OrchestratorSnapshot` 由事件流重放出成员状态表；`OrchestratorMentions` 解析 `@name`/`@指挥官`/`@all`，投递结果以 `OrchestratorPostDelivery` 返回（woken/deferred/skipped/overCap 等）。`[done]` 释放 `files_owned` 锁。
- **工具与宿主**：`OrchestratorTools` 注册 `board_post`、`board_read`、`orchestrator_plan`、`orchestrator_control` 四个 MCP 工具，安装 `1t-code-orchestrator/SKILL.md`，并将 `SessionTools.orchestratorBridge` 指向 `RuntimeOrchestratorSessionBridge`；`WorkspaceOrchestratorHost`（`orchestrator_host.dart:336`）把成员会话、模型/effort 选择与派生回调接到 `Workspace`。
- **UI**：`OrchestratorBoardDock`（概览/看板/图三个标签页）、`OrchestratorBoardFeed`（事件流与引用跳转）、`OrchestratorGraphView`（成员节点与依赖边）、`OrchestratorCoordinatorBlockedBanner`（配额/认证阻塞提示）。

### 4.3 协作外围

- **Bots**（`lib/bots/bots.dart:43`）：`Bots` 作为 `ChangeNotifier` 实现 `ClaudeSdkGate` 与 `SessionToolsBots`；`BotLife` 以文件保存时间线（每日 Markdown）、`PEOPLE.md`、`WORLD.md`，`bot_tools` 暴露给 Bot 的工具访问，`bot_permissions`、`bot_pacer`、`bot_groups`/`bot_group_prompt`、`bot_watch` 负责权限、节拍、群聊与文件夹监听。
- **自定义**（`lib/customize/customization_store.dart:15`）：`CustomizationStore` 读取 Claude 配置目录与项目 `.claude`，按 `CustomizationKind`（skills、subagents、commands、MCP 等）与 `CustomizationScope`（user/synced/project/local/plugin）列出与增删；`mcp_probe` 探测 MCP 服务器；`plugin_ui_slots` 与 `plugins_view` 承载插件 UI 插槽。
- **Stash**（`lib/stash/stash_store.dart:16`）：`StashStore` 用 `StashDisk`（`stash_disk_io.dart`）持久化每条便签（一个 Markdown 文件 + `.stash.json` 元数据），支持忽略 issue、合并重定向；`StashController` 驱动 AI 澄清/拆解，`stash_forge`/`stash_forge_view` 对接 Forge issue，`stash_search_palette`、`stash_panel_view` 提供界面。
- **扩展**（`lib/extensions/`）：`vsix_reader.dart`/`zip_reader.dart` 解析 VSIX，`extension_manifest.dart` 解析 `package.json` 贡献点，`open_vsx_client.dart` 与 `extension_management_backend.dart` 实现画廊安装与启停，`extensions_view.dart`、`extension_detail.dart` 提供管理界面；`theme_extensions.dart` 适配主题扩展。

## 5. 依赖关系

**D03 依赖：**

| 依赖 | 原因 |
| --- | --- |
| D01 | 编排器 UI/扩展视图挂载到工作台；主题与图标资源；`Workbench` 注入服务 |
| D02 | 内核事件进入 Chat/Workspace 会话；模型选择与 `session_new` 通过 Workspace 会话工具 |
| D04 | 自定义配置跳转编辑器/文件管理器；IDE 打开 MCP 配置文件 |
| D06 | `remote_claude`、`remote_plugin_host`、ACP 经远程主机与端口转发运行；Bots 经 Link 通信 |
| D07 | 内核工具调用 `browser_*` 等浏览器/调试能力（经工具注册表） |
| D08 | 数据目录、设置文件（`~/.1t-code/settings.json`）、日志与通知 |

**被依赖：** D01（Board Dock/图视图/扩展页/Stash 面板）、D02（会话使用内核）、D04（自定义配置与编辑器联动）、D05（`bao_bash` 跨层胶水经工具层）、D06（远程 Claude 与插件宿主）、D07（浏览器工具由内核工具调用）、D08（设置/数据目录被内核与 Stash 使用）、D10（构建期打包内核宿主与插件运行时资产）。

## 6. 扩展点与风险/已知环

**扩展点：**

- 新增内核：实现 `AgentKernel`（及可选能力接口），在 `KernelRegistry` 注册一行即可；`MockKernels` 便于测试替换。
- 内核插件：通过 `plugin_manifest.dart` 声明内核清单，由 `kernel_plugin_manager.dart` 安装并在 Bun 宿主中启动，`PluginKernel` 代理其会话，无需修改主程序。
- 编排器工具：`OrchestratorTools` 统一注册 MCP 工具与服务器说明，桥接 `SessionTools`。
- 自定义配置：`CustomizationKind`/`CustomizationScope` 枚举可扩展新类别；`plugin_ui_slots.dart` 提供插件 UI 扩展点。
- 扩展管理：`ExtensionManagementBackend` mixin（`OpenVsxGalleryInstall`）可替换画廊来源。

**风险与已知环：**

- `lib/kernel/claude_code/claude_code_kernel.dart` 约 6,460 行、`orchestrator_runtime.dart` 2,922 行、`orchestrator_board.dart` 2,091 行、`orchestrator_graph_view.dart` 2,488 行，单文件体量大、耦合高，修改需配套定向测试。
- 内核适配器大量使用 `*_io.dart` / `*_stub.dart` 条件导入区分桌面与 Web，需保持两套实现签名一致。
- `lib/kernel/kernel_modes.dart` 仍保留 `isLegacyWorkModeId` 判断旧模式 ID，属于兼容残留在新代码中应避免继续扩散。
- 跨层环：D03 通过内核工具调用 D07 浏览器能力，D07 的页面/记录又依赖 D03 内核事件展示；D03 与 D06 在远程 Claude/插件宿主上双向依赖。这些环属于逻辑层与浏览器/远程层的固有交互，编译层面通过接口注入而非直接循环导入。
- 看板持久化依赖 `orchestrator_board_io.dart` 的文件锁与 `board.jsonl` 追加写，异常退出后需依赖事件重放恢复快照。

## 7. 交互流程

- **F03 编排器 Plan+QA 门禁与 Board**：用户发起编排 → D03 `orchestrator_plan(propose)` 写入 PLAN+SPEC → 只读 QA 成员 `review(score, verdict)` → 达到 `pass && score≥70` 后指挥官 `approve` → `session_new` 派生 worker 并锁定 `files_owned` → D09 worker 执行 → `board_post`/`board_read` 事件板协调 → D01 Board Dock 与图视图展示。这是 D03 最核心的端到端流程。
- **F02 Agent 对话回合与工具调用**：D01 输入 → D02 调用 `AgentKernel.send(KernelTurn)`（经 D03 `KernelRegistry` 选择内核）→ D09 引擎流式调用模型与工具 → 内核以 `KernelEvent` 回传权限请求/文本/步骤 → 回到 D02 渲染与 D08 持久化。
- **F08 内核插件安装与 Bun 宿主**：用户在 D01 安装插件 → D03 `plugin_installer` 写入数据目录 → D10 打包的 BunRuntime 与 `kernels/host/src/runner.ts` 以 JSON-RPC 通信 → D03 `PluginKernel` 代理会话。
- **F05 手机配对与 Link/iroh**：D03 `Bots` 经 D06 `LinkHost` 与手机端对话，消息落入 Bot 生命文件。
- **F07 浏览器扩展桥**：D03 内核工具调用 `browser_*`，经 D07 浏览器桥与 D10 原生宿主执行网页自动化，结果以事件回流内核。
