window.ARCH_DOMAINS = window.ARCH_DOMAINS || [];
window.ARCH_DOMAINS.push({
  id: "D02",
  slug: "D02-chat-models",
  name: "对话与模型",
  layer: "presentation",
  summary: "对话前台领域：ChatScreen/ChatHistoryView/Composer 呈现会话，ChatSession 驱动内核事件与审查回滚，Workspace 管理工作区与线程，ModelProviders/ModelProxy 接入上游模型，UsageLedger 记录并计费用量。",
  paths: [
    "lib/chat",
    "lib/chat/composer",
    "lib/chat/side_panel",
    "lib/chat/panels",
    "lib/workspace",
    "lib/models",
    "lib/usage",
    "lib/swarm"
  ],
  responsibilities: [
    "渲染会话界面：虚拟化历史列表、输入框（附件/提及/命令/模型选择）、审批与待办面板、右侧文件与 Git 栏",
    "维护 ChatSession 状态机：连接内核、消费 KernelEvent 转为 ChatItem、队列发送、草稿与编排器看板桥接",
    "管理 Workspace 项目、AgentThread、布局与内核偏好，并监听外部程序写入的会话记录",
    "管理模型供应商配置、密钥、Codex/Antigravity 账号与本地 ModelProxy 流式转发",
    "按天记录调用用量、计算价格与配额，并向 Agent 暴露 usage_report / model_prices 工具"
  ],
  keyFiles: [
    { path: "lib/chat/chat_screen.dart", role: "会话主界面：标题栏、历史/实时回合列表、面板槽位与输入框布局" },
    { path: "lib/chat/chat_session.dart", role: "会话状态机：连接内核、消费 KernelEvent、队列、草稿与审查" },
    { path: "lib/chat/chat_feed.dart", role: "ChatFeed 抽象与 SubagentFeed，统一会话/子代理历史视图接口" },
    { path: "lib/chat/chat_models.dart", role: "UI 视图模型：ChatItem 密封类、TurnUsage、ToolCallItem、PlanItem 等" },
    { path: "lib/chat/chat_history_view.dart", role: "历史视图：虚拟滚动、折叠、选择、查找高亮与贴底滚动" },
    { path: "lib/chat/composer/composer.dart", role: "输入框组件：附件、提及、命令、润色与发送" },
    { path: "lib/chat/side_panel/side_panel_view.dart", role: "会话右侧栏：文件/Git/终端分区、标签页与侧栏轨道" },
    { path: "lib/chat/panels/interaction_panel.dart", role: "权限审批与交互面板：选项行与批准预览" },
    { path: "lib/workspace/workspace.dart", role: "工作区状态：项目、线程、布局、内核偏好与会话持久化" },
    { path: "lib/workspace/session_watcher.dart", role: "监听 .jsonl 会话记录变化并防抖通知" },
    { path: "lib/models/model_providers.dart", role: "供应商配置持久化、密钥与默认/辅助/图像模型设置" },
    { path: "lib/models/model_runtime.dart", role: "机器侧模型运行时：拉取上游模型、启动代理与生成会话环境" },
    { path: "lib/models/proxy/model_proxy.dart", role: "本地模型代理：鉴权、SSE 转发、超时、用量与搜索注入" },
    { path: "lib/usage/usage_ledger.dart", role: "按天分文件的用量账本、对话索引与父子会话归并" },
    { path: "lib/usage/usage_prices.dart", role: "模型价格表、阶梯/时间窗计价与费用计算" }
  ],
  dependencies: ["D01", "D03", "D04", "D05", "D06", "D07", "D08"],
  components: [
    { name: "ChatScreen / ChatHistoryView", desc: "组合标题栏、虚拟化历史列表、面板槽位与输入框的会话主视图" },
    { name: "ChatSession / Transcript", desc: "连接内核并把 KernelEvent 转为 ChatItem，管理队列、草稿、审查与编排器桥接" },
    { name: "ChatComposer", desc: "富文本输入框，支持附件、文件提及、斜杠命令、模型选择与润色" },
    { name: "AgentSidePanel / InteractionPanel", desc: "右侧文件与 Git 栏，以及内核权限/选择请求的审批面板" },
    { name: "Workspace / SessionFileWatcher", desc: "项目、线程、布局与会话持久化，监听外部会话文件变化" },
    { name: "ModelProviders / ModelRuntime / ModelProxy", desc: "上游供应商配置与密钥、模型列举、本地代理流式转发与账号配额" },
    { name: "UsageLedger / UsagePrices / UsageQuota", desc: "用量按天账本、价格与配额计算、用量仪表盘与 Agent 用量工具" },
    { name: "SwarmModel 重导出", desc: "重导出 bao_remote/acp.dart 的团队快照、边与停滞模型供界面使用" }
  ],
  stats: { files: 296, lines: 138373 }
});
