# D02 对话与模型（D02-chat-models）

## 1. 概述与职责

D02 属于 **presentation** 层，是 1t-code 桌面应用里用户直接对话的前台领域，负责把一次 Agent 会话从「输入 → 展示 → 模型接入 → 用量记账」完整串起来。它不直接实现任何模型内核，而是通过 `lib/kernel`（D03）的 `KernelRegistry` / `KernelDescriptor` / `AgentKernel` 拿到运行中的内核实例，再把内核发出的 `KernelEvent` 流翻译成界面可渲染的对话条目。

核心职责：

- 会话界面：`ChatScreen` 组合虚拟化历史列表 `ChatHistoryView`、输入框 `ChatComposer`、反馈/审批面板 `InteractionPanel` 与右侧 `AgentSidePanelView`。
- 会话状态机：`ChatSession` 持有 `Transcript`、草稿、队列消息、编辑审查（`ChangeReview`）、内核切换、上下文用量与编排器看板桥接。
- 工作区模型：`Workspace` 管理项目、线程（`AgentThread`）、内核选择、会话持久化与恢复，`SessionFileWatcher` 监听其它程序写入的会话记录。
- 模型供应商与运行时：`ModelProviders` 从 settings.json 读写上游供应商与密钥，`ModelRuntime` 负责列出模型与启动本地代理，`ModelProxy` 提供 Anthropic/OpenAI 兼容聚合代理（含 Codex、Antigravity 账号与配额）。
- 用量账本：`UsageLedger`、`UsagePrices`、`UsageQuota` 按天记录每次调用、计算费用与配额窗口，并接入代理流量抓取 `UsageCapture`。

## 2. 范围

| 目录 / 文件 | 说明 |
| --- | --- |
| `lib/chat` | 会话界面与模型：`chat_screen.dart`、`chat_session.dart`、`chat_models.dart`、`chat_feed.dart`、`chat_history_view.dart`、`chat_find.dart`、`chat_column.dart`、`chat_minimap.dart` 等 |
| `lib/chat/composer` | 输入框子系统：`composer.dart`、`composer_controller.dart`、文件/图片/粘贴/提及/模型选择器等 |
| `lib/chat/panels` | 交互与状态面板：审批 `interaction_panel.dart`、待办 `todo_panel.dart`、上下文用量 `context_usage_panel.dart`、队列/限额/MCP/健康横幅等 |
| `lib/chat/side_panel` | 右侧栏：文件预览/编辑、Git 变更、终端预览、显示文件管理（`side_panel_view.dart`、`side_panel_controller.dart`） |
| `lib/chat/review` | 变更审查与回滚：`change_review.dart`、`review_store.dart`、`unpatch.dart` |
| `lib/chat/floating`、`lib/chat/selection`、`lib/chat/widgets` | 浮层定位与单例注册、跨条目文本选择、消息与工具步骤渲染组件 |
| `lib/workspace` | 工作区与线程：`workspace.dart`、`project_workspace.dart`、`main_window.dart`、`session_watcher.dart`、`chat_grid.dart`、`terminal_deck.dart` |
| `lib/models` | 供应商配置与运行时：`model_providers.dart`、`model_provider.dart`、`model_runtime.dart`、`upstream.dart`、`proxy/`、`codex/`、`antigravity/` |
| `lib/swarm` | 仅 `swarm_model.dart`，重导出 `bao_remote/acp.dart` 中的编排团队快照模型与辅助函数 |
| `lib/usage` | 用量：`usage_ledger.dart`、`usage_prices.dart`、`usage_quota.dart`、`usage_capture.dart`、`usage_trace.dart`、`usage_tools.dart`、`ui/` |

合计 296 个文件、约 13.8 万行源码（`stats`：files=296，lines=138373；其中 `lib/chat` 158 文件约 7.6 万行，`lib/workspace` 47 文件约 2.26 万行，`lib/models` 63 文件约 2.12 万行，`lib/usage` 27 文件约 1.85 万行，`lib/swarm` 1 文件）。

## 3. 关键文件

- `lib/chat/chat_screen.dart` — 会话主界面：标题栏、历史/实时回合虚拟列表、面板槽位与输入框的自上而下布局
- `lib/chat/chat_session.dart` — 会话状态机：连接内核、消费 `KernelEvent`、队列发送、草稿、审查与编排器桥接
- `lib/chat/chat_feed.dart` — `ChatFeed` 抽象与子代理 `SubagentFeed`，统一会话与子代理的历史视图接口
- `lib/chat/chat_models.dart` — 仅 UI 的视图模型：`ChatItem` 密封类、`TurnUsage`、`ToolCallItem`、`PlanItem`、`DiffLineType` 等
- `lib/chat/chat_history_view.dart` — 大文件历史视图：虚拟滚动、折叠、选择、查找高亮、跳到最新与贴底滚动
- `lib/chat/composer/composer.dart` — 输入框组件：附件、提及、斜杠命令、润色与发送按钮
- `lib/chat/side_panel/side_panel_view.dart` — 会话右侧栏区域：文件/Git/终端等分区、标签页与侧栏轨道
- `lib/chat/panels/interaction_panel.dart` — 权限审批与交互面板：选项行、批准预览与记忆项
- `lib/workspace/workspace.dart` — 工作区状态：项目、线程状态、布局、内核偏好、会话加载与持久化
- `lib/workspace/session_watcher.dart` — 监听 `.jsonl` 会话记录变化并防抖通知，兼容外部 Claude Code/BaoCode 写入
- `lib/models/model_providers.dart` — 供应商配置持久化与密钥管理、默认/辅助/图像模型键与旧 Antigravity 迁移
- `lib/models/model_runtime.dart` — 机器侧模型运行时接口：拉取上游模型、启动代理、生成会话环境变量
- `lib/models/proxy/model_proxy.dart` — 本地模型代理：鉴权、SSE 转发、超时控制、用量与搜索注入
- `lib/usage/usage_ledger.dart` — 按天分文件的用量账本与对话索引，父子会话（worker→协调者）用量归并
- `lib/usage/usage_prices.dart` — 模型价格表、阶梯/时间窗计价与费用计算结果

## 4. 核心组件与数据流

1. **输入流**：`ChatComposer` 通过 `ComposerController`（继承 `MarkdownController`，以原子 embed 表示标签/图片/粘贴）管理富文本，提交 `ComposerMessage` 给 `ChatSession`；发送时 `ChatSession` 调用内核的 `KernelTurn`，并把排队消息在合适位置插入对话。
2. **内核事件流**：`ChatSession._connect` 用 `KernelDescriptor.create(kernelContext)` 创建内核并 `listen(_apply)`。内核事件写入 `Transcript`，经 `ChatItem` 视图模型（用户消息、助手文本、思考、工具调用、计划、通知、内核切换、压缩、终端项等）驱动 `ChatHistoryView` 渲染。`ChatFeed` 抽出了父会话与 `SubagentFeed` 的公共读接口。
3. **审查与回滚**：`ChangeReview` / `ReviewStore` 记录文件编辑前后的快照，`unpatch.dart` 依据 unified diff 反推旧文本，支持逐文件保留或撤回（`AutoKeepChangesSetting`、`RewindFilesSetting`）；`ChatSession` 通过 `WatchesEdits` 接口挂钩支持编辑监视的内核。
4. **右侧栏与面板**：`AgentSidePanelArea` 依据 `ChatLayout` 与 `SidePanelSection` 切换文件预览、Git 变更（`git_changes.dart`）等；`InteractionPanel` 由内核的权限/选择请求驱动；`TodoDock` 仅在回合运行期间停靠展示计划进度；`ContextUsagePanel` 从输入框用量环打开，展示上下文占用构成。
5. **工作区与线程**：`Workspace` 维护 `Project`、`AgentThread`、多根工作区 `ProjectWorkspace`、布局（chat/ide）与会话加载；`SessionFileWatcher` 定期轮询 + 文件事件感知外部会话文件，防抖后回调；`Workspace` 还向 `UsageLedger` 注册父子会话归并关系。
6. **模型接入**：`ModelProviders` 管理上游列表（`ModelProvider`、`Upstream`）、`SecretStore` 密钥、Codex/Antigravity 账号；`ModelRuntime` 在桌面端通过 `ModelProxy` 暴露本地代理端点并生成会话环境变量，`ModelProxy` 负责转发流式响应、跟踪 `UsageTrace` 并通过回调写入 `UsageLedger`。
7. **用量账本**：`UsageLedger` 以 `UsageStorage` 按日文件 + 索引持久化 `UsageCall`/`UsageRecord`，`UsagePrices`/`UsageQuota` 计算费用与 Claude 计划配额窗口，`usage_tools.dart` 向 Agent 暴露 `mcp__baocode__usage_report` 与 `mcp__baocode__model_prices` 工具，`lib/usage/ui` 提供仪表盘与按对话视图。
8. **子代理/团队视图**：`lib/swarm/swarm_model.dart` 只是对 `bao_remote/acp.dart` 的重导出，为界面提供 `SwarmSnapshot`、`SwarmEdge`、`SwarmStall` 等团队看板数据类型，不包含独立逻辑。

## 5. 依赖关系

依赖的领域：

- **D01**（外壳与工作台 UI）：`ChatScreen`/`Workspace` 被 `workbench.dart`、`sidebar` 和窗口系统装配；依赖主题、l10n、键位、侧栏。
- **D03**（内核与协作）：`ChatSession` 依赖 `KernelRegistry`、`KernelDescriptor`、`KernelEvent`、`Transcript`，并把编排器 `OrchestratorRuntime`/`OrchestratorBoardStore` 接入会话。
- **D04**（IDE 与编辑器）：右侧栏与预览复用 `FileService`、Git 模型、编辑器和 Markdown 渲染组件。
- **D05**（终端与原生）：右侧栏终端预览、终端任务与 `chat_terminal.dart` 相关区域。
- **D06**（远程与网络）：`ModelRuntime`/`ModelProxy` 走应用网络代理，远程项目路径（`RemoteLocation`）影响工作区与会话。
- **D07**（浏览器与调试）：侧栏网页预览与浏览器桥（`BrowserBridge`）、搜索注入。
- **D08**（平台与数据）：设置 `UserSettings`、`SecretStore`、数据目录与偏好存储、session 文件监听。

被依赖的领域：D01（工作台、侧栏、窗口）、D03（编排器/内核状态展示）、D04、D06、D07、D08 等通过 `Workspace`/`ModelProviders`/`UsageLedger`/`ChatSession` 反向访问本领域，形成 D01↔D02 等跨层环（属预期设计：外壳托管对话，对话回调外壳打开编辑器/终端）。

## 6. 扩展点与风险 / 已知环

- **扩展点**：新增内核只需在 D03 注册 `KernelDescriptor`，`ChatSession` 自动可切换；新增模型协议走 `ModelProvider`/`ModelProxy` 转发层与 `lib/models/proxy/translate`；新增用量来源实现 `UsageStorage` 或写入 `UsageLedger`；新增面板通过 `lib/chat/panels/*` 与 `ChatScreen` 槽位注入。
- **已知环**：D01↔D02 双向依赖（`workbench.dart` 装配 `Workspace`/`ChatScreen`，而 `Workspace` 通过回调触发窗口/导航）；D02 与 D04/D05 同样存在通过回调接口（如 `openEditor`、`onOpenTerminalTask`）形成的逻辑双向依赖。
- **风险点**：`chat_history_view.dart`（约 6451 行）、`workspace.dart`（约 6111 行）、`chat_screen.dart`（约 2894 行）、`composer.dart`（约 2826 行）单体体量大，维护与测试成本高；`ModelProxy` 同时承担协议翻译、流式超时、搜索与用量统计（约 2288 行），新增协议易引入耦合；`UsageLedger` 的静态父子会话映射有容量上限（4000）且为进程内状态，需注意测试隔离（`clearParentSessions`）；数据类（`ChatItem`）频繁增长需保持向后兼容。
- **平台 stub**：`*_io.dart` / `*_stub.dart` 成对存在（paste、preference、review、usage_storage、secret_store 等），Web 构建下不可用功能需保持空实现不抛异常。

## 7. 交互流程

本领域主要承载以下跨层流程（详见 D11 跨层关键流程）：

- **F02 Agent 对话回合与工具调用**：D01 输入与 Thread 发送 `KernelTurn` → D02 `ChatSession` 创建/连接内核（D03 选择注册表）→ D09 流式调用模型与执行工具 → D07 `web_search` → D03 `KernelEvent`（权限/步骤）回传 → D02 经 `ChatItem` 渲染并由 D01 展示 → D08 持久化会话与 D02 `UsageLedger` 记录用量。
- **F03 编排器 Plan+QA 门禁与 Board**：用户在 D02 对话中发起编排，D03 `orchestrator_plan` 流转，`ChatSession` 通过 `OrchestratorRuntime`/`OrchestratorBoardStore` 把 board 事件转为界面展示（`orchestrator/ui/orchestrator_board_dock.dart`），团队快照数据来自 `lib/swarm/swarm_model.dart` 重导出的 ACP 模型。
- **F05 手机配对与 Link/iroh**：D02 的 `workspace_bridge` 相关数据经 D06 同步会话内容。
- **F01 应用启动**：D08 加载设置后 `ModelProviders.current`、`UsageLedger.current` 被 `main.dart` 指向真实 settings/数据目录，`Workspace.load` 恢复项目与会话。
