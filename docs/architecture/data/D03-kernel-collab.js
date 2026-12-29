window.ARCH_DOMAINS = window.ARCH_DOMAINS || [];
window.ARCH_DOMAINS.push({
  id: "D03",
  slug: "D03-kernel-collab",
  name: "内核与协作",
  layer: "logic",
  summary: "统一 Agent 内核抽象（Claude Code / 1t-code 引擎 / Codex / ACP / 内核插件）与基于事件溯源看板的多智能体编排器（Plan+QA 门禁、Board、派工），以及 Bot 生命周期、自定义配置（skills/agents/MCP）、Stash 便签与 VSIX 扩展管理。",
  paths: [
    "lib/kernel",
    "lib/orchestrator",
    "lib/bots",
    "lib/customize",
    "lib/stash",
    "lib/extensions"
  ],
  responsibilities: [
    "以 AgentKernel 接口与 KernelRegistry 统一各 Agent 运行时的会话、事件流、权限交互与能力声明，向上层 UI 屏蔽模型/引擎差异。",
    "实现编排器 Plan+QA 门禁（propose / review / approve）与事件溯源 Board（board_post / board_read），派生 worker、锁定 files_owned 并驱动图视图。",
    "管理内核插件（Bun 宿主、plugin_installer、PluginKernel）与 ACP 连接，向用户提供可安装的外部 Agent 内核。",
    "承载 Bot 的持久化生命（timeline / PEOPLE.md / WORLD.md）、群聊与权限/节拍控制。",
    "管理用户/项目级自定义配置（skills、subagents、commands、MCP 服务器）与 Stash 便签、VSIX 扩展的读取、安装与启用。"
  ],
  keyFiles: [
    { path: "lib/kernel/agent_kernel.dart", role: "AgentKernel 抽象接口、KernelContext 与 KernelCapability 能力枚举" },
    { path: "lib/kernel/kernel_registry.dart", role: "KernelRegistry：可选用内核（Claude Code、1t-code 引擎）的注册表" },
    { path: "lib/kernel/kernel_types.dart", role: "KernelDescriptor / KernelOption / KernelCommand 等内核通用类型" },
    { path: "lib/kernel/kernel_event.dart", role: "sealed KernelEvent 事件族（TurnStarted/TextDelta/ItemUpserted/InteractionRequested 等）" },
    { path: "lib/kernel/one_t_engine_kernel.dart", role: "导出内置 one_t_engine 内核实现（lib/kernel/kernels/one_t_engine_kernel.dart）" },
    { path: "lib/kernel/claude_code/claude_code_kernel.dart", role: "Claude Code 内核适配器：传输、事件翻译、设置与恢复" },
    { path: "lib/kernel/codex/codex_kernel.dart", role: "Codex 内核适配器（经 CodexTransport 驱动）" },
    { path: "lib/kernel/plugins/kernel_plugin_manager.dart", role: "内核插件管理器：安装、更新、健康检查、启用与运行状态" },
    { path: "lib/kernel/acp/acp_connection.dart", role: "ACP 连接入口（转发 bao_remote 的 ACP 实现）" },
    { path: "lib/kernel/transcript.dart", role: "会话记录（Transcript）模型与序列化" },
    { path: "lib/orchestrator/orchestrator_plan.dart", role: "OrchestratorPlan / OrchestratorPlanReview / OrchestratorPlanGate：Plan+QA 门禁状态机" },
    { path: "lib/orchestrator/orchestrator_runtime.dart", role: "OrchestratorRuntime：成员管理、派工、files_owned 锁、看板投递与门禁校验" },
    { path: "lib/orchestrator/orchestrator_board.dart", role: "OrchestratorBoardStore / OrchestratorEvent / OrchestratorSnapshot：事件溯源看板与实时状态" },
    { path: "lib/orchestrator/orchestrator_tools.dart", role: "注册 board_post / board_read / orchestrator_plan / orchestrator_control MCP 工具与技能" },
    { path: "lib/orchestrator/ui/orchestrator_graph_view.dart", role: "编排器图视图：成员节点与依赖边的自绘布局" }
  ],
  dependencies: ["D01", "D02", "D04", "D06", "D07", "D08"],
  components: [
    { name: "内核抽象层（lib/kernel）", desc: "AgentKernel 接口 + KernelEvent 事件流 + KernelRegistry，各引擎以适配器接入，UI 仅展示已声明能力。" },
    { name: "编排器门禁与看板（lib/orchestrator）", desc: "Plan 提案、QA 评分（pass 且 score≥70）、指挥官 approve 解锁执行；事件溯源 board.jsonl 与快照驱动 Board Dock 与图视图。" },
    { name: "编排器工具与宿主", desc: "orchestrator_tools 向 Agent 注册 MCP 工具，orchestrator_host 将成员会话、模型与派生接入 Workspace。" },
    { name: "内核插件系统（lib/kernel/plugins）", desc: "BunRuntime 托管宿主、plugin_installer 安装、PluginKernel 代理外部内核会话。" },
    { name: "Bots（lib/bots）", desc: "Bot 对话、群组提示、文件化生命记忆、节拍与权限控制。" },
    { name: "自定义配置（lib/customize）", desc: "CustomizationStore 读写用户/项目/插件级 skills、subagents、MCP 服务器与插件 UI 插槽。" },
    { name: "Stash 与扩展（lib/stash、lib/extensions）", desc: "StashStore 便签持久化与 AI/Forge 流程；VSIX 解析、OpenVSX 画廊与管理后端。" }
  ],
  stats: { files: 203, lines: 104863 }
});
