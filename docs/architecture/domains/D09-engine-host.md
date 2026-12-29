# D09 引擎与内核宿主

> 领域 ID：D09 ｜ slug：D09-engine-host ｜ 分层：runtime ｜ 中文名：引擎与内核宿主

## 1. 概述与职责

D09 是 1t-code 的运行时底座，负责“模型怎么被调用、工具怎么被执行、内核插件怎么被宿主运行”三件事。它包含两套用 Dart 编写的 Agent 引擎——纯 Dart、零第三方依赖的 `packages/one_t_engine` 与无 Flutter 依赖、兼容 Claude Code `stream-json` 协议的 `packages/bao_agent`——以及用 Bun 运行的内核插件宿主 `kernels/` 与随应用分发的 `assets/kernel_host/` 资产。

核心职责：

- 提供 `one_t_engine` 引擎：主循环、Provider 注册与 SSE 流式解析、内置工具、权限规则、OS 沙箱、会话存储、MCP 客户端与子代理编排。
- 提供 `bao_agent` 独立编码代理：`AgentEngine` / `AgentLoop` / `AgentIsolate`、工具与权限引擎、hooks、MCP、工作树与 CLI。
- 通过 `kernels/host/src/runner.ts` 承载内核插件：newline-delimited JSON-RPC 2.0、Wire Protocol v2（向下兼容 v1）、按 `instanceId` 复用多会话。
- 维护插件公共契约：`kernels/sdk` 的类型与 `defineKernel`/`createSessionEmitter`，`kernels/acp` 的 `createAcpKernel` ACP 桥接。
- 维护官方插件包（Codex、Antigravity）与 `kernels/catalog.json`，并由 `tool/bundle_kernel_host.dart` 打包生成 `assets/kernel_host/`。

## 2. 范围

| 路径 | 类型 | 说明 |
| --- | --- | --- |
| `packages/one_t_engine` | Dart 包（79 文件） | 纯 Dart 自研 Agent 引擎，`pubspec.yaml` 声明零运行时依赖，入口 `packages/one_t_engine/lib/one_t_engine.dart` |
| `packages/one_t_engine/lib/src/engine` | 目录 | `engine.dart` 主引擎与回合循环 |
| `packages/one_t_engine/lib/src/tools` | 目录 | `builtin.dart`、`tool.dart`、`file_tools.dart`、`shell_tool.dart`、`web_tools.dart`、`background.dart` 等内置工具 |
| `packages/one_t_engine/lib/src/providers` | 目录 | `registry.dart`、`anthropic.dart`、`openai_chat.dart`、`openai_responses.dart`、`sse.dart` 等 Provider |
| `packages/one_t_engine/lib/src/sessions` | 目录 | `store.dart`、`search_index.dart`、`worktree.dart` 会话持久化 |
| `packages/one_t_engine/lib/src/permissions` | 目录 | `permissions.dart` 权限规则与决策 |
| `packages/one_t_engine/lib/src/sandbox` | 目录 | `sandbox.dart` OS 沙箱探测与命令包装 |
| `packages/one_t_engine/lib/src/orchestrator` | 目录 | `orchestrator.dart`、`prompts.dart` 子代理编排 |
| `packages/one_t_engine/lib/src/mcp` | 目录 | `client.dart`、`oauth.dart` MCP 客户端 |
| `packages/one_t_engine/lib/src/extensions` | 目录 | `commands.dart`、`hooks.dart`、`skills.dart`、`plugins.dart` 等扩展点 |
| `packages/one_t_engine/lib/src/context` | 目录 | `context.dart`、`memory.dart`、`project_rules.dart` 上下文与项目规则 |
| `packages/bao_agent` | Dart 包（112 文件） | 独立编码代理库与 CLI，入口 `packages/bao_agent/lib/bao_agent.dart` 与 `packages/bao_agent/bin/bao_agent.dart` |
| `packages/bao_agent/lib/src/engine` | 目录 | `engine.dart`、`agent_loop.dart`、`isolate.dart`、`session.dart`、`session_store.dart`、`toolbox.dart` 等 |
| `packages/bao_agent/lib/src/api` | 目录 | `anthropic_client.dart`、`model_client.dart`、`sse.dart`、`message_accumulator.dart` |
| `packages/bao_agent/lib/src/tools` | 目录 | `tool.dart`、`bash_tool.dart`、`read_tool.dart`、`edit_tools.dart`、`web_tools.dart`、`mcp_tools.dart` 等 |
| `packages/bao_agent/lib/src/permissions` | 目录 | `permission_engine.dart`、`rules.dart`、`decision.dart`、`shell_command.dart` |
| `packages/bao_agent/lib/src/mcp` | 目录 | `mcp_manager.dart`、`mcp_bridge.dart`、`jsonrpc.dart`、`transports.dart` |
| `packages/bao_agent/lib/src/cli` | 目录 | `agent_cli.dart` 命令行入口 |
| `kernels` | Bun workspace（89 文件） | `kernels/package.json` 定义 `sdk`、`acp`、`host`、`plugins/*` 工作区 |
| `kernels/host` | 包 | `kernels/host/src/runner.ts`、`kernels/host/package.json` |
| `kernels/acp` | 包 | `kernels/acp/src/bridge.ts`、`kernels/acp/src/client.ts`、`kernels/acp/src/index.ts` |
| `kernels/sdk` | 包 | `kernels/sdk/src/index.ts`、`kernels/sdk/src/types.ts`、`kernels/sdk/src/emitter.ts`、`kernels/sdk/src/balancer.ts` |
| `kernels/plugins` | 目录 | `kernels/plugins/codex/src/index.ts`、`kernels/plugins/antigravity/src/index.ts` 等官方插件 |
| `kernels/catalog.json` | 文件 | 官方插件目录（Codex 为 `codex-app-server` 协议，Antigravity 为 `acp` 协议） |
| `assets/kernel_host` | 目录（6 文件） | `assets/kernel_host/VERSION`、`assets/kernel_host/runner.js`、`assets/kernel_host/sdk.js`、`assets/kernel_host/acp.js`、`assets/kernel_host/bundled.tar.gz`、`assets/kernel_host/catalog.json` |

`kernels/host` 仅归 D09；它是内核插件进程的实际入口，而不是构建产物目录。

## 3. 关键文件

- `packages/one_t_engine/lib/one_t_engine.dart` — one_t_engine 公共库入口，导出引擎、工具、权限、Provider、会话、MCP 与编排器 API
- `packages/one_t_engine/lib/src/engine/engine.dart` — one_t_engine 主引擎 Engine：回合循环、工具执行、审批询问、上下文压缩与会话事件
- `packages/one_t_engine/lib/src/tools/builtin.dart` — 构造内置工具注册表（Read/Write/Edit/Glob/Grep/Bash/WebFetch/WebSearch/Task 等）
- `packages/one_t_engine/lib/src/providers/registry.dart` — 模型 Provider 注册表与 API Key 解析，创建 Anthropic/OpenAI/兼容/mock Provider
- `packages/one_t_engine/lib/src/sessions/store.dart` — 会话元数据与事件日志持久化存储，供会话目录、恢复与搜索索引使用
- `packages/one_t_engine/lib/src/permissions/permissions.dart` — 权限规则匹配与 allow/ask/deny 决策，含 glob 目标匹配与审批来源
- `packages/one_t_engine/lib/src/sandbox/sandbox.dart` — 各平台 OS 沙箱探测与命令包装，不可用时降级为仅审批门控
- `packages/one_t_engine/lib/src/orchestrator/orchestrator.dart` — 子代理编排器：为每个子代理创建独立 Engine + SessionStore 并派发任务
- `packages/one_t_engine/lib/src/mcp/client.dart` — MCP 客户端：stdio 与 Streamable HTTP 连接、工具列表与调用、OAuth 支持
- `packages/bao_agent/lib/src/engine/agent_loop.dart` — bao_agent 单回合循环 AgentLoop：模型请求、流式累积、工具调用与结果追加
- `packages/bao_agent/lib/src/api/anthropic_client.dart` — Anthropic Messages API 客户端：SSE 流式、重试、超时、代理与 baseUrl 配置
- `packages/bao_agent/lib/src/tools/tool.dart` — bao_agent 工具抽象与 ToolOutput（content/isError/result/followUp）定义
- `kernels/host/src/runner.ts` — Bun 内核插件宿主 runner：stdio JSON-RPC 2.0、protocolVersion 1/2、会话复用与事件转发
- `kernels/acp/src/bridge.ts` — ACP 桥接 createAcpKernel：启动 ACP CLI、会话生命周期、session/update 翻译与 fs/terminal 回调
- `kernels/catalog.json` — 官方内核插件目录，列出 codex 与 antigravity 的元数据、能力与协议模式

## 4. 核心组件与数据流

### 4.1 one_t_engine（自研 Dart 引擎）

`packages/one_t_engine` 是零第三方依赖的纯 Dart 包。`Engine`（`packages/one_t_engine/lib/src/engine/engine.dart`，1050 行）驱动一次用户回合：从 `providers/registry.dart` 取得对应 Provider（Anthropic、OpenAI Chat、OpenAI Responses 或 mock），经 SSE 解析流式文本与工具调用；工具调用进入 `tools/builtin.dart` 注册的内置工具表（文件读写、精确编辑、Shell、后台任务、WebFetch/WebSearch、Todo、Task、Skill、AskUserQuestion），在执行前经过 `permissions/permissions.dart` 的 allow/ask/deny 决策与 `sandbox/sandbox.dart` 的命令包装，随后把工具结果写回上下文继续请求模型。会话事件由 `sessions/store.dart` 持久化，`mcp/client.dart` 提供外部 MCP 工具，`orchestrator/orchestrator.dart` 为子代理创建独立 Engine 实例，`extensions/` 提供命令、hooks、技能与插件扩展点。

### 4.2 bao_agent（独立编码代理）

`packages/bao_agent` 不依赖 Flutter，可作为库或通过 `packages/bao_agent/bin/bao_agent.dart` / `packages/bao_agent/lib/src/cli/agent_cli.dart` 独立运行。`AgentEngine`（`packages/bao_agent/lib/src/engine/engine.dart`，2189 行）与 `AgentLoop`（`packages/bao_agent/lib/src/engine/agent_loop.dart`，1705 行）实现与 `claude -p --input-format stream-json` 一致的输入/输出消息协议；`AgentIsolate`（`packages/bao_agent/lib/src/engine/isolate.dart`）把单个会话放入独立 isolate；`api/anthropic_client.dart` 负责 SSE 流式、重试与超时；`tools/` 下的工具集配合 `permissions/permission_engine.dart` 与 `hooks/hooks.dart` 执行调用；`mcp/` 管理 MCP 服务与桥接；`config/` 读取与 Claude Code 兼容的设置、CLAUDE.md、技能、子代理与插件配置。`packages/bao_agent/lib/src/tools/web_tools.dart` 通过 `bao_websearch` 接入搜索后端。

### 4.3 Bun 内核插件宿主（kernels）

`kernels/` 是 Bun workspace（`kernels/package.json`）。`kernels/host/src/runner.ts`（2053 行）以 `bun run runner.js --plugin <pluginDir> --entry <entryPath>` 启动，在导入插件前把 `console.*` 与 `process.stdout.write` 重定向到 stderr，通过 `Bun.plugin` 注入捆绑的 `@baocode/kernel-sdk` 与 `@baocode/kernel-acp`，在 stdin/stdout 上以换行分隔的 JSON-RPC 2.0 通信。宿主方法包括 `initialize`（协商 `protocolVersion: 1 | 2`）、`session/create`、`session/prepare`、`session/send`、`session/cancel`、`session/release`、`session/dispose`、`plugin/*` 与 `catalog/*`；runner 向宿主发出 `host/beforeEdit`、`host/afterEdit`、`host/openUrl`、`host/mcpCall`、`host/getSecret` 等请求，并以 `session/event`、`session/state`、`session/stream`、`host/log` 等通知回传事件、状态补丁与原始流式帧。

`kernels/sdk/src/index.ts` 与 `kernels/sdk/src/types.ts` 定义 Wire Protocol v2 全部类型、`defineKernel`、`createSessionEmitter` 等；`kernels/acp/src/bridge.ts`（2997 行）通过 `createAcpKernel` 把任意 ACP CLI 包装为内核插件，处理 `initialize` / `session/new` / `session/prompt` / `session/cancel`、`session/update` 翻译、权限请求，以及受工作区约束的 `fs/read_text_file`、`fs/write_text_file` 与 `terminal/*` 服务端请求。官方插件位于 `kernels/plugins/codex/src/index.ts`（原生 app-server 协议）与 `kernels/plugins/antigravity/src/index.ts`（ACP 协议），由 `kernels/catalog.json` 汇总。

### 4.4 分发资产与宿主桥接

`tool/bundle_kernel_host.dart`（674 行）以钉死的 Bun `1.4.2` 构建 `assets/kernel_host/`：`runner.js` 来自 `kernels/host/src/runner.ts`，`sdk.js` 来自 `kernels/sdk/src/index.ts`，`acp.js` 来自 `kernels/acp/src/index.ts`，`bundled.tar.gz` 为官方插件打包产物，`catalog.json` 复制自 `kernels/catalog.json`，`VERSION` 取五个输出的 SHA-256 前 16 位。运行期由 D03 的 `lib/kernel/plugins/plugin_runtime_assets_io.dart` 把 `assets/kernel_host` 解压到数据目录 `<kernelsDir>/.runtime/<version>/`，`lib/kernel/plugins/bun_runtime_io.dart` 解析或下载 Bun，`lib/kernel/plugins/plugin_process_io.dart` 拉起 runner 进程；本领域内部引擎则通过 `lib/kernel/kernels/one_t_engine_kernel.dart`（D03 适配层）与 `lib/kernel/plugins/plugin_kernel.dart`（D03 代理层）消费。

## 5. 依赖关系

按固定依赖表，本领域 `dependencies = ["D06", "D07", "D08", "D10"]`：

- **D06 远程与网络**：内核插件的 `supportsRemote` 能力使插件可在 SSH/WSL 主机上经 `bao_remote` 的远程进程通道运行（见 `lib/remote/remote_plugin_host.dart` 与 `kernels/README.md`）；Provider 与 WebFetch 的 HTTP 出站复用应用网络代理配置。
- **D07 浏览器与调试**：`packages/bao_agent/lib/src/tools/web_tools.dart` 依赖 `bao_websearch` 包实现 WebSearch/WebFetch 工具，工具调用链与浏览器自动化工具同属 Agent 工具生态。
- **D08 平台与数据**：引擎从数据目录读取设置、凭据与会话（`~/.1t-code/settings.json`、`credentials.json`、`session` 目录），密钥字段由 OS 密钥库注入插件；`kernelsDir` 来自平台数据目录。
- **D10 构建与发布**：`tool/bundle_kernel_host.dart` 在构建期生成 `assets/kernel_host/`，Bun 1.4.2 运行时与桌面安装包一并发布，CI 校验 `VERSION` 哈希。

被依赖（按固定依赖表，D06、D07、D10 依赖 D09）：

- **D06**：远程主机上的插件与 `baocode-server` 复用内核宿主协议与 Bun 运行时。
- **D07**：浏览器/网页相关工具与 Agent 工具调用链、内核插件的 ACP 桥接协同。
- **D10**：发布流水线打包 `kernels/` 与 Bun 运行时为 `assets/kernel_host/`，构建期需要 D09 源码与钉死版本。

已知跨 layer 双向依赖：D09↔D06、D09↔D07（固定依赖表互列）、D09↔D10（D10 打包资产、D09 运行时消费其产物）。本领域自身无自环。

## 6. 扩展点与风险/已知环

扩展点：

- 新增内核插件：在 `kernels/plugins` 下新建插件目录并按 `kernels/README.md` 的 `package.json` 规范声明 `baocode` 元数据与 `capabilities`，导出 `defineKernel({...})`，并登记到 `kernels/catalog.json`；支持 `protocolMode: "events"` 或 `"claude-stream"`。
- ACP 适配：直接使用 `kernels/acp/src/bridge.ts` 的 `createAcpKernel` 包装任意实现 Agent Client Protocol 的 CLI，无需自写会话状态机。
- SDK 层：`kernels/sdk` 提供 `createSessionEmitter`、`ForeignBrief` 格式化、MCP 回环桥接与账号均衡器（`kernels/sdk/src/balancer.ts`）。
- 引擎层：`packages/one_t_engine/lib/src/extensions/`（命令、hooks、技能、插件、输出样式）、`packages/one_t_engine/lib/src/mcp/` 与 `packages/bao_agent/lib/src/mcp/` 允许挂接外部工具与服务。

风险与已知环：

- 双 Dart 引擎并存：`one_t_engine` 与 `bao_agent` 在工具、权限、会话、MCP 上职责重叠，功能演进需双线维护，易出现行为差异。
- Bun 版本钉死：`tool/bundle_kernel_host.dart` 的 `expectedBunVersion = '1.4.2'` 需与 `BunRuntime.pinnedVersion` 及 CI 保持一致，版本漂移会导致 `assets/kernel_host/VERSION` 校验或插件运行失败。
- stdout 污染：runner 依赖 stdout 仅输出 JSON-RPC，插件任何直接写 stdout 的行为都必须被重定向到 stderr，否则会破坏协议帧。
- 大文件维护成本：`kernels/host/src/runner.ts`（2053 行）、`kernels/acp/src/bridge.ts`（2997 行）与 `kernels/plugins/codex/src/index.ts`（4174 行）体量大，协议版本升级需回归测试覆盖。
- 沙箱降级：`packages/one_t_engine/lib/src/sandbox/sandbox.dart` 在无可用 OS 沙箱的平台退化为仅审批门控，安全性依赖权限规则。
- 已知环：D09 与 D06、D07、D10 在固定依赖表中互为依赖（跨层环），属架构允许的展示环，不由本领域内文件直接 import 引起。

## 7. 交互流程

- **F02 Agent 对话回合与工具调用**：用户在 D01/D02 发送输入后，D03 KernelRegistry 选用内核；若为自研内核，`lib/kernel/kernels/one_t_engine_kernel.dart` 适配 `packages/one_t_engine/lib/src/engine/engine.dart`，由 `packages/one_t_engine/lib/src/providers/registry.dart` 流式调用模型，工具调用经 `packages/one_t_engine/lib/src/tools/builtin.dart`、`packages/one_t_engine/lib/src/permissions/permissions.dart` 与 `packages/one_t_engine/lib/src/sandbox/sandbox.dart` 执行，WebSearch 经 `packages/bao_agent/lib/src/tools/web_tools.dart` 接入 `bao_websearch`（D07）；若为插件内核，宿主向 `kernels/host/src/runner.ts` 发送 `session/send`，runner 通过 `session/event`/`session/state` 回传审批与步骤事件，最终由 D03 KernelEvent 汇总、D01 渲染、D08 持久化会话与用量。
- **F08 内核插件安装与 Bun 宿主**：用户在 D01 触发插件安装后，D03 的插件安装器写入数据目录；构建期 `tool/bundle_kernel_host.dart` 生成 `assets/kernel_host/`，运行期 D10 分发的 Bun 1.4.2 由 `lib/kernel/plugins/bun_runtime_io.dart` 解析并与 `assets/kernel_host/runner.js` 启动 `kernels/host/src/runner.ts`；runner 以 JSON-RPC 2.0 初始化插件，D03 的 `lib/kernel/plugins/plugin_kernel.dart` 代理会话并转发 `session/*` 请求与 `host/*` 回调。
- **F03 编排器 worker 执行**：编排器派生的 worker 会话同样经由本领域内核执行（自研引擎或插件宿主），其工具调用与事件回传路径与 F02 一致。
- **F04 SSH 远程主机项目**：远程插件由 D06 的 `lib/remote/remote_plugin_host.dart` 经远程进程通道执行同一套 `kernels/host` 协议，要求插件声明 `supportsRemote: true`。
