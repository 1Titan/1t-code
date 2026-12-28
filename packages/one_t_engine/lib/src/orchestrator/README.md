# orchestrator

Orchestrator 多 agent 模式（面向「许愿式编程」）：用户用一句话提出愿望，主代理负责规格化、拆解任务并通过 `DispatchTasks` 工具派发给多个子代理，子代理在各自独立的会话与上下文中并行实现，主代理汇总、验收与收尾。

## 文件

- `prompts.dart`：三类提示词
  - `orchestratorSystemPrompt`：主代理系统提示词（许愿式编程原则、规格文档 `docs/wish-spec.md`、拆解与 `DispatchTasks` 使用规范、验收与最终交付格式）。
  - `subAgentSystemPrompt`：每个子代理独立会话的系统提示词（身份/角色、文件边界、禁止反问、交付与汇报格式）。
  - `subAgentTaskPrompt`：主代理派发任务时发送给子代理的任务提示词（自动拼入原始愿望、任务说明、独占文件、批次目标/接口约定/规格提示、交付要求）。
- `orchestrator.dart`：`OrchestratorManager`（派发、并发池、子代理 `Engine` 生命周期、事件采集、权限转发、取消与清理）与内部 `DispatchTasks` 工具。

## 子代理如何运行

- 每个子代理拥有独立的 `Engine` 与 `SessionStore`（存放在 `<stateHome>/orchestrator/<主会话ID>/<agentId>`，不出现在 `/resume` 列表中），继承主引擎的模型、provider、工具、skills/commands，但**不含 `DispatchTasks`**、不向用户提问、不触发记忆更新。
- 所有子代理默认使用 `auto` 权限模式（工作区写入与普通命令自动通过）；仅当检测到 `rm`、`rmdir`、`del`、`Remove-Item`、`git clean -f` 等删除类命令（或越界写、项目 deny 规则）时才转交主 TUI 询问。
- 主代理被要求最多 3 次只读调研后立即调用 `DispatchTasks` 派发（默认首批至少 2 个子代理），TUI 在主代理未派发任何子代理时会自动提醒（最多 2 次）。
- 主代理在一次 `DispatchTasks` 调用中可传入多个任务（`name`、`role`、`prompt`、`files`），管理器最多并发 4 个子代理执行，全部完成后把各子代理的最终汇报汇总返回给主代理。
- 子代理的权限询问会串行转发到 TUI 的提问弹窗（允许 / 始终允许 / 拒绝），结果回传给对应子代理引擎。
- 子代理事件实时记录在 `OrchestratorAgent.events` 并通过 `updates` 流通知 TUI，用于查看实时进度；主代理取消或退出时会取消所有子代理。

## TUI 使用

- `/orchestrator <愿望>`：开启模式并提交愿望（主代理系统提示词与 `DispatchTasks` 工具生效）。
- 右侧出现子代理组件面板（`lib/src/tui/orchestrator_panel.dart`）：无框线的实心色块卡片，每个子代理一张可点击卡片，显示编号/名称、状态（○ 等待 / ● 运行中 / ✓ 完成 / ✗ 出错 / ◌ 取消）、角色、当前正在做什么（最近工具调用、等待权限确认、思考/生成中…）与负责文件；顶部另有「主会话」卡片可返回主会话。
- **点击**任意子代理卡片（Orchestrator 模式期间启用鼠标点击上报，SGR 坐标命中整张卡片）即跳转到该子代理只读会话查看实时进度；`Esc` 或点击「主会话」卡片返回；`Ctrl+G` 仍可循环切换。终端过窄（<84 列）时退回顶部紧凑标签栏。
- `/orchestrator agents` 查看状态摘要，`/orchestrator <编号|名称>` 直接进入，`/orchestrator off` 退出模式并取消未完成子代理。

## 测试

`test/orchestrator_test.dart` 覆盖提示词内容、主代理派发两个子代理并行完成并回报、子代理系统/任务提示词注入、权限询问转发、点击坐标解析与 `Ctrl+G` 映射。
