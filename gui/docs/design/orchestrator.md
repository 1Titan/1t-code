# Orchestrator 面板、待办与用量（GUI 设计稿）

> 范围：右侧 inspector 的 Orchestrator 子代理面板、顶部栏子代理标签、Todos 面板、上下文与用量面板。
> 契约目录：`lib/src/application/orchestrator_controller.dart`、`lib/src/ui/features/orchestrator/orchestrator_panel.dart`（另含 todos/stats 子组件）。
> 语义真源：`lib/src/orchestrator/orchestrator.dart`、`lib/src/tui/orchestrator_panel.dart`、`lib/src/tui/stats.dart`、`lib/src/core/state.dart`。

## 1. 数据来源与真相边界（已核实）

- **子代理状态只存在于 `OrchestratorManager` 内部**：`OrchestratorAgent{id('a1','a2'…), index(1 起), name, role, taskPrompt, fullTaskPrompt, files, status(pending/running/done/error/cancelled), output, error, startedAtMs, durationMs, events}`；每次变化触发 `manager.updates`（`Stream<void>`，同步广播）。GUI 不走 TUI 的 `OrchestratorManager` 引用，而是由 `EngineGateway`/`OrchestratorController` 用主 `Engine` 创建并持有它（与 TUI `app.dart:302-318` 同构：注册 `dispatchTool`、`setExtraSystemPrompt(manager.systemPrompt)`、会话级放行 `DispatchTasks`、绑定愿望 `setWish`）。
- **主引擎事件流上没有子代理生命周期事件**。`EventTypes.taskStarted/taskCompleted` 只属于**后台 Bash 任务**（`tools/background.dart:71,74`：`{id, command}` / `{id, exitCode, killed}`），由 chat 的 InfoItem 展示，**不得**当成子代理事件。
- 主引擎与子代理相关的可见事件：`user_message`（首条非空文本绑定为愿望）；`tool_call{name:'DispatchTasks', input:{summary?, context?|notes?, spec?, tasks:[{name, role, prompt, files[]}]}, risk:'delegate'}`；`tool_result{name:'DispatchTasks', content: 汇总报告(含每子代理 状态/耗时/输出≤8000 字), isError}`；`turn_completed{usage, cost}`；`permission_requested{tool:'DispatchTasks',…}`。
- 子代理事件（每个 `agent.events` 是独立 worker Engine 的完整 `AgentEvent` 流）：`user_message`（首条=任务提示词，视图以「任务：<taskPrompt 前 220 字>」代替）、`tool_call{id,name,input,risk,diff?}`、`tool_result{id,name,content,isError,durationMs}`、`permission_requested{id,tool,target,reason,risk,input,modelNote?}`、`permission_decided{id,allow,by,reason}`、`thinking_delta{text}`、`assistant_delta{text}`、`assistant_message{blocks}`、`turn_completed{usage,cost}`、`error{message,kind?}`、`cancelled{}`。
- **子代理权限询问不是主事件**：`OrchestratorManager._handleWorkerPermission` 把 `permission_requested` 转成主 `askUser` 回调，问题文本为 `子代理「name」（role）请求使用 tool\n目标：…\n风险：…`，选项固定 `['允许','始终允许','拒绝']`，并用 `_askChain` 全局串行。GUI 需把该 askUser 交给 PermissionDialog 的「子代理」变体（标题显示来源子代理），回答后 worker 侧 `agent.events` 会出现 `permission_decided`。
- 子代理会话落盘路径：`<stateHome>/orchestrator/<主会话 sessionId>/<agentId>`（SessionStore，title `[name] role`），可用于查看/导出。

## 2. Orchestrator 视图模型（`AgentCardView`，纯 Dart domain）

| 字段 | 类型 | 来源 |
|---|---|---|
| `agentId` | String | `agent.id`（`a1`…），主会话用 `'main'` |
| `index` | int | `agent.index`（1 起，重放时按 `agents` 顺序重新编号） |
| `name` / `role` | String | `agent.name`（重名自动加 `-N` 后缀）/ `agent.role`（默认 `implementer`） |
| `status` | enum `queued / working / waitingPermission / done / error / cancelled` | 见下映射 |
| `durationMs` | int? | 完成态取 `agent.durationMs`；`working` 时用 `now - startedAtMs` 每秒刷新（`Ticker`/Timer，150ms 量级即可） |
| `startedAtMs` | int? | `agent.startedAtMs` |
| `activity` | `AgentActivity{kicker(任务/思考/生成/整理/等待权限/…), detail(工具摘要或错误首行), activeTool?}` | 从 `agent.events` 末尾向前找第一条命中事件（见规则表），算法复刻 `describeAgentActivity` |
| `files` | List<String> | `agent.files`（DispatchTasks task.files，可空） |
| `taskPromptPreview` | String | `agent.taskPrompt` 首 220 字（点击子代理时作为只读会话头部） |
| `errorMessage` | String? | `agent.error` 首行 |
| `isSelected` | bool | `controller.selectedAgentId == agentId` |
| `transcript` | `TranscriptModel` | 从 `agent.events` 增量投影（跳过首条 user_message），只读复用 chat 的 `TranscriptModel.apply` |

状态映射：`pending→queued`；`running→waitingPermission`（当 `events` 中最后一条 `permission_requested` 的 `id` 晚于最后一次同 id 的 `permission_decided`，或直接看最后事件为 `permission_requested`）否则 `working`；`done→done`；`error→error`；`cancelled→cancelled`（对应 TUI「已取消」，图标 ◌，中性色）。

## 3. 事件 → 视图更新规则表

| 触发 | 视图变化 |
|---|---|
| `manager.updates`（任何子代理增删/状态变/事件追加） | 重新快照 `manager.agents`，对每个 agent 只增量消费 `events[cursor..]` 更新 activity/transcript；刷新 `durationMs` |
| 新建 agent（`DispatchTasks` 调用进入 `manager.dispatch`） | 追加 `AgentCardView(status: queued, activity: 排队等待派发)`；顺序=批次内 tasks 顺序 |
| agent `status=running` + 首次事件 `user_message` | `working`，activity「读取任务提示词…」 |
| `tool_call` | activity「`<name>(<toolSummary(name,input)>)`」（摘要规则同 `tui/transcript.dart:71-95`：Bash→command、Read/Write/Edit→file_path、Glob/Grep→pattern、TodoWrite→N 项…，截断 60 字符）；chat 式 tool 卡片亦可入 transcript |
| `tool_result{isError}` | activity「`<name>` 已完成/执行失败，继续推理中…」；tool 卡片状态 success/error；`durationMs` 记录 |
| `thinking_delta` | activity「思考中…」（spinner + 斜体弱化） |
| `assistant_delta` | activity「生成回复中…」 |
| `assistant_message` | activity「整理下一步…」 |
| `permission_requested`（worker 内） | `waitingPermission`；activity「等待权限确认：tool → target」；卡片状态点转 warning；同时在主 askUser 队列里出现对应 PermissionDialog |
| `permission_decided`（同 id） | 回 `working`；activity 交给后续事件 |
| 最后事件 `turn_completed` 且 worker 结束无 `lastError` | `done`，`durationMs=now-startedAtMs`，activity「已完成，等待主代理验收」 |
| worker `lastError != null` 或异常 | `error`，activity「出错：<error 首行>」，durationMs 取实际 |
| 父取消/`manager.cancelAll()`/`dispose()` | `cancelled`，activity「已取消」 |
| 主 `tool_call{name:'DispatchTasks'}` | 可在主 transcript 插入信息条「已派发本批 N 个子代理」；不改变卡片（卡片以 `manager.agents` 为准） |
| 主 `tool_result{name:'DispatchTasks'}` | 批次结束；可标记该批次收尾，不改写已完成卡片状态（状态任以 agent 为准） |
| 主 `turn_completed` / `error` / `cancelled` | 仅更新用量面板与主会话卡片的运行态，不动子代理卡片 |
| `/orchestrator off` 或切换权限模式退出 | `controller.exitOrchestrator()`：清空卡片、`selectedAgentId=null`、取消订阅、移除 `DispatchTasks`、清 extraSystemPrompt |

## 4. OrchestratorPanel（右侧 inspector 内）

布局（宽度 ≥300px；顶部标题行 + 主会话卡片 + 可滚动子代理卡片列表）：

- **标题行**：`ORCHESTRATOR`（labelLarge，字重 600，`text.primary`，可选 letterSpacing 0.4，不整句全大写长文案）+ 数量徽章 Pill `N 子代理`（primary.weak 底 / primary 文字）；右侧「主会话」文字按钮（选中主会话时高亮为 primary，否则 textMuted）。
- **主会话卡片**（SurfaceCard，selected 时左侧 3px primary 竖条 + surfaceRaised 底）：两列 LabelRow —— 「愿望」：`manager.wish` 单行省略，空时占位 `orb.wish.placeholder`（弱化斜体）；「权限」：权限模式 StatusBadge（`mode.label`，如 `auto · 低风险自动通过` 简写为 `auto`）+ 文本 `· N 子代理`。整卡可点击，`selectedAgentId=null`。
- **子代理卡片**（每代理一张 SurfaceCard，间距 8，选中态同上；键盘可聚焦，Enter/Space 选中；卡片语义 `Semantics(button:true, label:'#1 core-engine 运行中 2.3s')`）：
  - 标题行：`#index name`（titleSmall 单行省略）+ 右侧「状态点 + 状态文字 + · 耗时」（耗时 `1.2s` 一位小数，未开始不显示；颜色：working=warning、waitingPermission=warning、done=success、error=danger、queued/cancelled=textMuted；状态点用图标形状区分：○ 排队 / spinner 运行 / 手形或感叹 waiting / ✓ 完成 / ✕ 错误 / ⊘ 取消，**不只靠颜色**）。
  - 角色行：Label「角色」+ `role`（textMuted）。
  - 活动行：Label「状态」+ spinner（仅 working 类）+ 文案（最多 2 行省略；waitingPermission 用 warning 色、error 用 danger 色、done 用 success 色前缀 + textMuted 后缀）。
  - 文件行（files 非空时）：Label「文件」+ 横向 Wrap 的 FileChip（等宽字体 xs、surfaceRaised 底、圆角 radius-sm、最多显示 3 个 + `+N` 悬停看全部）。
  - 列表过长时滚动（ListView），不截断卡片；超过 12 个可折叠为「还有 N 个」按钮（实际单批 ≤12）。
- **点击卡片**：`controller.selectAgent(agentId)`，主区切换到该子代理只读 transcript（顶部提示条「正在查看子代理 name（role）· 状态 · 返回主会话」，输入框隐藏或禁用并提示「子代理只读」）；主会话卡片/提示条按钮/Esc 回到主会话。选中卡片保持高亮 `isSelected`。
- **窄屏退化**：expanded 用右侧 inspector；medium 下 inspector 可折叠，折叠后子代理以**顶部 Tab 标签栏**（主会话 + 各子代理）留在主区顶部；compact 隐藏 inspector，顶部标签栏横向可滚动（仅显示 编号+名称+状态图标，选中填充 primary 底）。

## 5. 顶部栏子代理标签与 Ctrl+G

- medium/compact（以及 expanded 中 inspector 折叠时）在 top_bar 下/主区顶显示标签条：`主会话` + `1 core-engine ●`、`2 docs ✓`…；每项 = 状态图标 + 编号 + 名称，选中项 primary 底/白字或 primary 下划线（对比度达标），未选中 textMuted；标签宽度上限 160px 省略；溢出横向滚动并保留当前项可见。
- 快捷键 **Ctrl+G**：循环顺序 `主会话 → a1 → a2 → … → 主会话`（与 TUI `_cycleAgentView` 一致）；在 input 聚焦且输入法 composing 时不触发；在 settings/命令面板可用快捷键列表标注。标签可点击切换；屏幕阅读器通过 `SemanticsService.announce` 播报当前查看目标。
- 未进入 Orchestrator 模式时，顶部栏不显示标签、不注册 Ctrl+G。

## 6. Todos 面板

- 数据：主引擎 `todo_updated{todos:[{content, status: pending|in_progress|completed, activeForm?}]}`（`state.dart:192-198`），由 `reduceEvent` 投影到 `SessionState.todos`；GUI 的 `TranscriptModel` 同步保存最近一次全量替换（无增量合并）。查看子代理时展示该子代理 `agent.events` 推导出的 todos（只读）。
- 组件 `TodosPanel`（inspector Tab「待办」或侧栏「待办」入口）：标题「待办」+ 进度徽章 `done/total`（如 `2/5`）+ 细进度条（primary）；列表项：状态图标（○ pending / ◐ spinner in_progress / ✓ completed）+ 文本（in_progress 用 `activeForm ?? content` 且字重 500；pending 正常；completed `textMuted` + 删除线或 ✓ 前置弱化）；长文本最多 2 行省略，tooltip 全文。
- 空态：`todos.empty.title`「暂无待办」+ `todos.empty.body`「主代理会用 TodoWrite 维护阶段进度」；加载/流式中保持已有列表，不闪空。

## 7. 用量面板（`StatsPanel`，inspector Tab「用量」/「上下文」）

| 行 | 取值 | 来源 |
|---|---|---|
| 模型 | `state.model`（空则 `effectiveModel`） | `SessionState.model`（`model_changed`） |
| Provider | `providerName`（`mainEngine.options.provider.name`） | bootstrap/provider |
| 权限模式 | `mode.displayName`（中文走 i18n `mode.*`） | `SessionState.mode`（`mode_changed`） |
| 思考挡位 | `thinkingLevel.displayName` + 说明 | `SessionState.thinkingLevel`（`thinking_level_changed`） |
| 上下文 | `~X / Y tokens (pct%)` + 细进度条（>80% warning，>90% danger） | `contextTokens` 估算 + `caps.contextWindow` |
| Token | 输入 `inputTokens`（缓存读 `cacheReadTokens` / 写 `cacheWriteTokens`）· 输出 `outputTokens` · 合计 `total` | `SessionState.usage`（`turn_completed.usage` 累加） |
| 费用 | `$cost` 保留 4 位小数（≥1 时 2 位） | `SessionState.cost`（`turn_completed.cost`） |
| 压缩 | `compactionCount` 次 | `context_compacted` 计数 |
| 会话 | `sessionId`（等宽、可复制）+ 会话目录/路径 + 已运行时长 + 消息数/工具调用数/事件数 `lastSeq` | `SessionState` + `SessionStore` |
| 工作目录 | `cwd`（可复制） | `SessionState.cwd` |

数字格式化纯函数放在 `domain/format.dart`（`_fmtTokens`：≥1e6 → `1.2M`，≥1e3 → `1.2k`；费用 `\$0.0123`；耗时 `1.2s`/`2m 5s`/`1h 3m`）。Orchestrator 模式下可附加「子代理用量合计」折叠行（对 `agent.events` 的 `turn_completed` 累加 usage/cost，标注为估算）。

## 8. 空状态 / 加载态 / 错误态

- **未进入 Orchestrator**（inspector Orchestrator Tab）：空态插图（线性图标）+ 标题 `orch.empty.title`「尚未开启多智能体模式」+ 说明 `orch.empty.body`「主代理会把愿望拆解为并行子任务，并在这里显示每个子代理的进度」+ 主操作按钮「用 Orchestrator 开始」（等价输入 `/orchestrator on` 进入待命）、次操作「用 /orchestrator <愿望>」提示；权限模式显示当前值。
- **已进入但无子代理**：主会话卡片 + 占位 `orch.waiting_dispatch`「等待主代理拆解并派发子代理…」（运行时显示 spinner；若尚未提交愿望则显示「输入你的愿望开始」）；主代理一轮未派发时 GUI 同样自动催促（复刻 TUI `_submitOrchestrator` 的 nudge，最多 2 次），并显示信息条「主代理尚未派发子代理，正在要求其立即派发…」。
- **加载态**：点击卡片查看子代理会话若尚未投影完，显示 3 行骨架；>300ms 才出现。创建 OrchestratorManager / 加载历史会话时 inspector 显示骨架卡片。
- **错误态**：`manager` 创建失败或主引擎提交失败 → 面板内联 ErrorState（发生了什么 + 原因 + 重试按钮）；单个子代理 `error` 在卡片内显示 `出错：<首行>`（点击查看完整错误与出错前输出）+ 操作「重新派发该子任务」（填入 composer 让用户确认，不自动执行）。
- **部分失败**：批次中部分子代理 error/ cancelled → 面板顶部汇总条「N 完成 · M 出错 · K 取消」warning 底。

## 9. 文案 key 清单（`tr('gui.…')`，zh/en 成对，由 i18n worker 添加）

`gui.orch.`：`panel.title`(ORCHESTRATOR)、`badge.count`(N 子代理)、`main.title`(主会话)、`main.wish_label`(愿望)、`main.permission_label`(权限)、`main.agent_count`(N 子代理)、`wish.placeholder`(等待输入愿望…)、`waiting_dispatch`、`empty.title`、`empty.body`、`empty.start`、`empty.enter_wish_hint`、`status.queued`(排队等待派发)、`status.working`(运行中)、`status.done`(已完成，等待主代理验收)、`status.cancelled`(已取消)、`status.error_prefix`(出错：)、`status.waiting_permission`(等待权限确认：)、`activity.reading_task`(读取任务提示词…)、`activity.thinking`(思考中…)、`activity.generating`(生成回复中…)、`activity.organizing`(整理下一步…)、`activity.tool_done`(已完成，继续推理中…)、`activity.tool_failed`(执行失败)、`activity.running`(运行中…)、`card.role_label`(角色)、`card.activity_label`(状态)、`card.files_label`(文件)、`card.more_files`(+N)、`card.more_agents`(… 还有 N 个子代理)、`tabs.main`(主会话)、`tab.label`、`viewing_banner`(正在查看子代理 {name}（{role}）· {status})、`viewing_readonly`(子代理会话只读)、`back_to_main`(返回主会话)、`task_preview`(任务：{text})、`cycle_hint`(Ctrl+G 切换)、`nudge_pending`(主代理尚未派发子代理，正在要求其立即派发…)、`batch.summary`({done} 完成 · {failed} 出错 · {cancelled} 取消)、`perm.title`(子代理「{name}」请求权限)、`error.load_title`、`error.retry`(重试)、`action.start`(用 Orchestrator 开始)、`selected`(已选中)。

`gui.todos.`：`panel.title`(待办)、`progress`({done}/{total})、`status.pending`、`status.in_progress`、`status.completed`、`empty.title`(暂无待办)、`empty.body`、`loading`、`error.title`、`error.retry`。

`gui.stats.`：`panel.title`(上下文与用量)、`model`(模型)、`provider`、`permission_mode`(权限模式)、`thinking_level`(思考挡位)、`context`(上下文)、`context.value`({used} / {window} tokens · {pct}%)、`tokens`(Token 用量)、`tokens.input`(输入)、`tokens.output`(输出)、`tokens.cache_read`(缓存读)、`tokens.cache_write`(缓存写)、`tokens.total`(合计)、`cost`(估算费用)、`compactions`(已压缩 {count} 次)、`session_id`(会话 ID)、`session_path`(会话路径)、`cwd`(工作目录)、`messages`(消息 {messages} 条 · 工具调用 {tools} 次 · 事件 {events} 条)、`age`(已运行 {duration})、`subagent_usage`(子代理用量合计（估算）)、`copy`(复制)、`copied`(已复制)、`empty.title`(暂无用量数据)、`error.title`、`error.retry`。

## 10. 实现与验收要点

- `OrchestratorController extends ChangeNotifier`：持有 `OrchestratorManager`，暴露 `OrchestratorView{active, wish, permissionMode, agents:List<AgentCardView>, selectedAgentId, batchSummary}`；`selectAgent(id?)`、`cycleSelection()`、`exit()`；订阅 `manager.updates` 时合并 100ms 节流（流式 delta 高频），但状态变更（permission_requested/工具切换/状态变化）立即刷新。
- 不新增第三方依赖；不修改根包 `lib/src/orchestrator/**` 即可实现（如后续需要事件化，可在 `OrchestratorManager` 增加 `Stream<OrchestratorUpdate>`，属根包改动、不在本稿范围）。
- 测试：domain 单测覆盖状态映射与 activity 规则（pending/running+各事件/permission 往返/done/error/cancelled）；widget 测试覆盖三尺寸类布局（expanded/medium/compact）、Ctrl+G 循环、只读会话、空/加载/错误/部分失败、亮暗主题对比度与 200% 文字缩放。
