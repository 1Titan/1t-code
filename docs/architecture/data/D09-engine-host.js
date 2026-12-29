window.ARCH_DOMAINS = window.ARCH_DOMAINS || [];
window.ARCH_DOMAINS.push({
  id: "D09",
  slug: "D09-engine-host",
  name: "引擎与内核宿主",
  layer: "runtime",
  summary: "承载 1t-code 的两套 Dart Agent 引擎（纯 Dart 的 one_t_engine 与独立编码代理 bao_agent）、Bun 内核插件宿主（kernels/host）及官方内核插件/SDK/ACP 桥接，并通过 assets/kernel_host 资产随应用分发。它是对话回合中模型流式调用与工具执行、以及内核插件安装运行的运行时底座。",
  paths: [
    "packages/one_t_engine",
    "packages/bao_agent",
    "kernels",
    "kernels/host",
    "kernels/acp",
    "kernels/sdk",
    "kernels/plugins",
    "assets/kernel_host"
  ],
  responsibilities: [
    "提供纯 Dart 自研 Agent 引擎 one_t_engine：主循环、模型 Provider 注册与 SSE 流式解析、内置工具集、权限规则、OS 沙箱、会话持久化、MCP 客户端与子代理编排",
    "提供无 Flutter 依赖的独立编码代理 bao_agent：AgentEngine/AgentLoop/AgentIsolate、Claude 兼容 stream-json 协议、工具与权限引擎、hooks、MCP 与 CLI",
    "通过 kernels/host 的 Bun stdio JSON-RPC 2.0 runner 承载第三方与官方内核插件，按 instanceId 复用会话并转发事件、状态与流式帧",
    "维护内核插件公共契约：kernels/sdk 的 Wire Protocol v2 类型与 defineKernel/createSessionEmitter，kernels/acp 的 ACP CLI 适配桥接",
    "维护官方内核插件包（codex、antigravity）与 catalog.json，并由 tool/bundle_kernel_host.dart 打包为 assets/kernel_host 随桌面端分发",
    "向 D03 KernelRegistry 与远程主机宿主（D06）提供统一的内核执行与插件宿主运行时能力"
  ],
  keyFiles: [
    { path: "packages/one_t_engine/lib/one_t_engine.dart", role: "one_t_engine 公共库入口，导出引擎、工具、权限、Provider、会话、MCP 与编排器 API" },
    { path: "packages/one_t_engine/lib/src/engine/engine.dart", role: "one_t_engine 主引擎 Engine：回合循环、工具执行、审批询问、上下文压缩与会话事件" },
    { path: "packages/one_t_engine/lib/src/tools/builtin.dart", role: "构造内置工具注册表（Read/Write/Edit/Glob/Grep/Bash/WebFetch/WebSearch/Task 等）" },
    { path: "packages/one_t_engine/lib/src/providers/registry.dart", role: "模型 Provider 注册表与 API Key 解析，创建 Anthropic/OpenAI/兼容/mock Provider" },
    { path: "packages/one_t_engine/lib/src/sessions/store.dart", role: "会话元数据与事件日志持久化存储，供会话目录、恢复与搜索索引使用" },
    { path: "packages/one_t_engine/lib/src/permissions/permissions.dart", role: "权限规则匹配与 allow/ask/deny 决策，含 glob 目标匹配与审批来源" },
    { path: "packages/one_t_engine/lib/src/sandbox/sandbox.dart", role: "各平台 OS 沙箱探测与命令包装，不可用时降级为仅审批门控" },
    { path: "packages/one_t_engine/lib/src/orchestrator/orchestrator.dart", role: "子代理编排器：为每个子代理创建独立 Engine + SessionStore 并派发任务" },
    { path: "packages/one_t_engine/lib/src/mcp/client.dart", role: "MCP 客户端：stdio 与 Streamable HTTP 连接、工具列表与调用、OAuth 支持" },
    { path: "packages/bao_agent/lib/src/engine/agent_loop.dart", role: "bao_agent 单回合循环 AgentLoop：模型请求、流式累积、工具调用与结果追加" },
    { path: "packages/bao_agent/lib/src/api/anthropic_client.dart", role: "Anthropic Messages API 客户端：SSE 流式、重试、超时、代理与 baseUrl 配置" },
    { path: "packages/bao_agent/lib/src/tools/tool.dart", role: "bao_agent 工具抽象与 ToolOutput（content/isError/result/followUp）定义" },
    { path: "kernels/host/src/runner.ts", role: "Bun 内核插件宿主 runner：stdio JSON-RPC 2.0、protocolVersion 1/2、会话复用与事件转发" },
    { path: "kernels/acp/src/bridge.ts", role: "ACP 桥接 createAcpKernel：启动 ACP CLI、会话生命周期、session/update 翻译与 fs/terminal 回调" },
    { path: "kernels/catalog.json", role: "官方内核插件目录，列出 codex 与 antigravity 的元数据、能力与协议模式" }
  ],
  dependencies: ["D06", "D07", "D08", "D10"],
  components: [
    { name: "one_t_engine 引擎核心", desc: "packages/one_t_engine 下的纯 Dart Agent 引擎：Engine、内置工具、Provider、权限、沙箱、会话、MCP 与子代理编排" },
    { name: "bao_agent 独立编码代理", desc: "packages/bao_agent 下的无 Flutter 编码代理库与 CLI，实现 stream-json 协议、工具集、权限引擎、hooks、MCP 与工作树" },
    { name: "Bun 内核宿主 runner", desc: "kernels/host/src/runner.ts 以 Bun 运行，通过 newline-delimited JSON-RPC 2.0 与宿主通信并复用多会话实例" },
    { name: "内核 SDK 与 ACP 桥接", desc: "kernels/sdk 提供 Wire Protocol v2 类型、defineKernel 与 createSessionEmitter；kernels/acp 将 ACP CLI 适配为内核插件" },
    { name: "官方内核插件", desc: "kernels/plugins/codex（原生 app-server）与 kernels/plugins/antigravity（ACP）插件包及 catalog.json 索引" },
    { name: "宿主打包资产", desc: "assets/kernel_host 下由 tool/bundle_kernel_host.dart 生成的 runner.js、sdk.js、acp.js、bundled.tar.gz、catalog.json 与 VERSION" }
  ],
  stats: { files: 280, lines: null }
});
