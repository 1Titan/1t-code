# D11 跨层关键流程（F01–F08）

## 1. 概述与职责

D11 不是新的代码领域，而是对 1t-code 十个领域（D01–D10）之间跨层协作路径的梳理。它把应用启动、对话回合、编排器门禁、SSH 远程、手机配对、自动更新、浏览器扩展桥、内核插件八条关键流程固定为 F01–F08，供离线架构图（`docs/architecture/index.html`）的流程视图与搜索使用。

- 数据文件：`docs/architecture/data/D11-flows.js`，仅写入 `window.ARCH_FLOWS`（8 条 F01–F08，每条 4–12 步）。
- D11 不进入 `window.ARCH_DOMAINS`，不出现在分层卡片中；它是流程数据，不是分层领域。
- 每条流程的 `steps[].from` / `steps[].to` 严格为 `D01`..`D10` 之一，`label`、`desc` 非空。
- 本文档第 7 节的 F01–F08 流程表与 `D11-flows.js` 完全一致。

## 2. 范围

D11 覆盖的是跨领域调用链，涉及的全部目录/文件/包如下（均为仓库内真实存在路径）：

| 路径 | 所属领域 | 说明 |
|---|---|---|
| `lib/main.dart` | D01 | 应用入口与启动装配（数据目录、日志、设置、插件、工作区、后台服务） |
| `lib/workbench.dart` | D01 | 顶层工作台状态与路由 |
| `lib/chat/chat_session.dart` | D02 | 对话会话，构造 `KernelTurn` 并连接内核事件 |
| `lib/workspace/workspace.dart` | D02 | 项目/线程/会话工作区加载与状态 |
| `lib/kernel/kernel_registry.dart` | D03 | 内核注册表（`claude-code`、`one_t_engine` 及插件内核） |
| `lib/kernel/agent_kernel.dart` | D03 | 内核抽象与 `send(KernelTurn)` 契约 |
| `lib/orchestrator/orchestrator_runtime.dart` | D03 | 编排器运行时与 Plan/QA 门禁 |
| `lib/remote/ssh_host.dart` | D06 | SSH 主机连接与 `ProjectHost` 实现 |
| `lib/link/link_host.dart` | D06 | 手机配对与 Link 宿主 |
| `lib/update/update_service.dart` | D08 | 自动更新检查、下载与验签 |
| `lib/browser/browser_bridge.dart` | D07 | 浏览器扩展桥本地 socket/回环端口 |
| `packages/bao_agent/lib/src/engine/agent_loop.dart` | D09 | 内置 Agent 引擎循环 |
| `packages/bao_remote/bin/baocode_server.dart` | D06 | 远端 baocode-server 入口 |
| `packages/bao_iroh/lib/src/iroh.dart` | D06 | iroh QUIC/中继连接 |
| `kernels/host/src/runner.ts` | D09 | Bun 内核宿主 JSON-RPC 入口 |
| `windows/BrowserBridge/host.cpp` | D10 | Windows 原生消息宿主 |
| `macos/BrowserBridge/host.c` | D10 | macOS 原生消息宿主 |
| `tool/bundle_kernel_host.dart` | D10 | 打包 Bun 1.4.2 与内核宿主产物 |
| `tool/build_remote_server.dart` | D10 | 构建远端 baocode-server 产物 |
| `tool/release_manifest.dart` | D10 | 生成发布清单与签名 |
| `.github/workflows/release.yml` | D10 | CI 发布流水线 |
| `assets/kernel_host/` | D10 | 随包分发的内核宿主运行时（`runner.js`、`bundled.tar.gz`） |
| `browser_extension/background.js` | D07 | 浏览器扩展后台脚本（CDP 操作） |

## 3. 关键文件

- `lib/main.dart` — 应用入口：解析数据目录、安装日志、加载设置、启动代理/插件/工作区与后台服务。
- `lib/platform/data_dir.dart` — 数据目录解析与恢复（`resolveDataDirectory` / `recoverDataDirectory`）。
- `lib/platform/error_log.dart` — 错误日志与崩溃记录安装。
- `lib/settings/user_settings.dart` — `SettingsFiles` 读取、监听与写入设置文件。
- `lib/network/network_proxy.dart` — `startNetworkProxy` 全局网络代理初始化。
- `lib/kernel/plugins/kernel_plugin_manager.dart` — 内核插件管理器与初始化、会话创建。
- `lib/kernel/plugins/plugin_installer.dart` — 从 GitHub/npm/bundled 安装插件。
- `lib/kernel/plugins/plugin_kernel.dart` — 插件内核（代理 JSON-RPC 宿主）。
- `lib/kernel/kernel_registry.dart` — 对话可选内核的注册表。
- `lib/chat/chat_session.dart` — 对话会话，向内核发送 `KernelTurn` 并消费事件。
- `lib/orchestrator/orchestrator_runtime.dart` — 编排器运行时、Plan 提交/评审/批准与 worker 调度。
- `lib/orchestrator/orchestrator_board.dart` — 事件板（`board.jsonl`）与文件锁。
- `lib/remote/ssh_host.dart` — SSH 主机连接、重连与远程二进制管理。
- `lib/link/link_host.dart` — 手机配对、密钥与 `WorkspaceBridge` 分发。
- `lib/update/update_signature.dart` — Ed25519 发布签名校验。
- `lib/browser/browser_bridge.dart` — 浏览器桥 socket/回环监听与扩展消息转发。
- `packages/bao_websearch/lib/bao_websearch.dart` — `web_search` 工具代理。
- `tool/bundle_kernel_host.dart` — 固定 Bun 1.4.2 并打包内核宿主。
- `kernels/host/src/runner.ts` — 插件宿主的 JSON-RPC stdin/stdout 协议实现。

## 4. 核心组件与数据流

D11 中的每条流程都由“入口（UI 或系统事件）→ 领域服务 → 运行时/网络/原生能力 → 结果回传与持久化”组成：

- 启动链路：`lib/main.dart` 是组合根，串起 `DataDirectory` → `ErrorLog`/`EventLog` → `SettingsFiles` → `startNetworkProxy` → `KernelPluginManager.initialize` → `Workspace.load` → `runApp`，随后异步启动更新、遥测与 `LinkHost`/`Bots`。
- 对话链路：`ChatSession` 根据 `KernelRegistry.all` 选内核，经 `AgentKernel.send` 驱动 `one_t_engine` 或 `claude_code` 内核；`bao_agent` 在 `agent_loop` 中调用 `web_search` 等工具，事件以 `KernelEvent` 回传 UI，用量写入 `UsageLedger`。
- 编排链路：`orchestrator_runtime.dart` 维护 `plan → review → approve` 门禁与 `files_owned` 互斥，`orchestrator_board.dart` 追加事件到 `state/orchestrator/board.jsonl`，`OrchestratorBoardDock` / `OrchestratorGraphView` 呈现看板与关系图。
- 远程链路：`SshHost` 通过 `RemoteBinaries` 在远端拉起 `baocode-server`，`RemoteFiles`/`RemoteLsp`/`RemoteClaudeTransport`/`RemotePluginHost` 把 D04、D03 的请求经 `PortForwards` 转发到远端。
- 手机链路：`LinkHost` 用 `bao_link` 配对并持久化 `state/mobile.json`，`IrohEndpoint` 建立 QUIC/中继连接，`WorkspaceBridge` 同步 D02 的会话，`Bots` 处理手机消息，`LinkQuota` 校验配额。
- 更新链路：CI 用 `tool/release_manifest.dart` 产出带 SHA-256 与 Ed25519 签名的清单；`UpdateService` 拉取、下载并校验；`UpdateController`/`UpdateInstaller` 调用平台安装器并重启。
- 浏览器链路：`browser_tools.dart` 发起工具调用，`BrowserBridge` 监听 `baocode-browser.sock`（Windows 为回环端口），原生消息宿主（`windows/BrowserBridge/host.cpp`、`macos/BrowserBridge/host.c`）连接 socket 并转发给 `browser_extension/background.js`，由扩展通过 CDP 操作标签页。
- 插件链路：`PluginInstaller` 把插件写入数据目录，`BunRuntime.instance` 以 1.4.2 版本运行 `kernels/host` 产物 `runner.js`，`PluginKernel` 通过 JSON-RPC 代理会话并注册到内核列表。

## 5. 依赖关系

D11 是流程覆盖层，没有反向代码依赖；其流程覆盖的领域依赖方向如下：

- 依赖（被流程串联的领域）：D10（构建产物/原生 Runner/扩展宿主）、D01（UI 与启动装配）、D08（平台与数据）、D02（对话与工作区）、D03（内核与编排）、D04（IDE/编辑器/终端面板）、D05（终端与原生）、D06（远程与网络）、D07（浏览器与网页搜索）、D09（引擎与内核宿主）。
- 被依赖：无（D11 不进入 `window.ARCH_DOMAINS`，不被任何领域依赖；仅被离线架构图的流程视图读取）。

## 6. 扩展点与风险/已知环

- 已知跨层环：D01↔D02、D01↔D05、D03↔D06、D06↔D02 在流程中自然成环（如 F02 的 UI→会话→内核→事件→UI，F05 的 LinkHost→Workspace→Bridge→LinkHost），这是交互驱动的正常回路；架构图只对领域依赖边做双向错开。
- 扩展点：新增内核只需在 `lib/kernel/kernel_registry.dart` 增加描述符；新增浏览器工具在 `lib/browser/browser_tools.dart`；新增更新通道在 `lib/update/update_service.dart`；新增插件来源在 `lib/kernel/plugins/plugin_installer.dart`。新增跨层流程时同步追加 `window.ARCH_FLOWS` 与本文第 7 节表格。
- 风险：`lib/main.dart` 单文件启动逻辑较长（1401 行），启动顺序耦合；`lib/kernel/plugins/` 文件众多，插件进程生命周期与 Bun 运行时版本（`tool/bundle_kernel_host.dart` 固定 1.4.2）强绑定；浏览器桥依赖原生消息宿主与扩展端 `background.js` 版本匹配；`lib/link/` 与 `lib/remote/` 同时涉及本机与远端线程，调试成本高。
- 约束：流程数据与本文档不引用已删除的旧 work-mode 目录与文档路径。

## 7. 交互流程

以下 F01–F08 流程表与 `docs/architecture/data/D11-flows.js` 完全一致（`from → to`：`fromLabel` → `toLabel`；动作：`label`）。

### F01 应用启动与数据目录解析（11 步）

F01：从原生 Runner 启动 Dart main，解析数据目录并初始化日志、设置、网络代理、插件、工作区与后台服务，最终渲染工作台。

| # | from → to | fromLabel → toLabel | label |
|---|---|---|---|
| 1 | D10 → D01 | 原生 Runner（windows/runner/main.cpp、macos/Runner/MainFlutterWindow.swift） → main()（lib/main.dart） | 启动 Flutter 引擎并进入 Dart 入口 |
| 2 | D01 → D08 | main() → resolveDataDirectory / recoverDataDirectory（lib/platform/data_dir.dart） | 解析并恢复数据目录 ~/.1t-code |
| 3 | D08 → D01 | ErrorLog / EventLog（lib/platform/error_log.dart、lib/platform/event_log.dart） → main() 启动序列 | 安装错误日志与事件/崩溃监控 |
| 4 | D01 → D08 | main() → SettingsFiles.load / watch（lib/settings/user_settings.dart） | 加载并监听 settings.json 等设置文件 |
| 5 | D01 → D06 | main() → startNetworkProxy（lib/network/network_proxy.dart） | 按设置启动全局网络代理 |
| 6 | D01 → D03 | main() → KernelPluginManager.initialize（lib/kernel/plugins/kernel_plugin_manager.dart） | 创建并初始化内核插件管理器与 Bun 运行时 |
| 7 | D01 → D02 | main() → Workspace.load（lib/workspace/workspace.dart） | 构建 Workspace 并加载项目、线程与主题 |
| 8 | D02 → D01 | Workspace.restored → runApp / runWidget（BaoCodeApp） | 等待恢复完成后启动工作台窗口 |
| 9 | D01 → D08 | main() 后台服务 → _startUpdates / _startTelemetry（lib/update/update_controller.dart、lib/telemetry/telemetry_service.dart） | 后台启动自动更新、遥测与注意力通知 |
| 10 | D01 → D06 | main() → LinkHost.load（lib/link/link_host.dart） | 启动手机配对监听服务与 Bots 调度 |
| 11 | D06 → D02 | LinkHost → WorkspaceBridge（lib/link/workspace_bridge.dart） | 绑定工作区供已配对手机访问 |

### F02 Agent 对话回合与工具调用（9 步）

F02：用户在对话界面发送消息，ChatSession 构造 KernelTurn 并选择内核，引擎流式调用模型、执行工具并经 KernelEvent 回传渲染与落盘用量。

| # | from → to | fromLabel → toLabel | label |
|---|---|---|---|
| 1 | D01 → D02 | Composer 输入与发送（lib/chat/composer/composer.dart） → ChatSession.send / KernelTurn（lib/chat/chat_session.dart） | 用户消息构造为 KernelTurn 进入会话 |
| 2 | D02 → D03 | ChatSession → KernelRegistry.all 选择内核（lib/kernel/kernel_registry.dart） | 按内核描述符选择 claude-code / one_t_engine / 插件内核 |
| 3 | D03 → D09 | AgentKernel.send（lib/kernel/agent_kernel.dart） → OneTEngineKernel / ClaudeCodeKernel / bao_agent agent_loop | 流式请求模型并驱动工具调用循环 |
| 4 | D09 → D07 | web_search 工具调用（packages/bao_agent/lib/src/tools/web_tools.dart） → bao_websearch 代理搜索（packages/bao_websearch/lib/bao_websearch.dart） | 代理执行 web_search 并抓取网页结果 |
| 5 | D07 → D09 | 搜索结果文本与引用 → agent_loop 工具结果（packages/bao_agent/lib/src/engine/agent_loop.dart） | 把网页摘要回填到模型上下文 |
| 6 | D09 → D03 | 流式输出与工具事件 → KernelEvent（lib/kernel/kernel_event.dart） | 转换为统一内核事件 |
| 7 | D03 → D01 | KernelEvent 增量文本、工具步骤与权限请求 → ChatSession 消息流与交互面板 | 实时渲染回答、工具卡片与审批请求 |
| 8 | D01 → D03 | 用户审批 / 停止 / 队列消息 → AgentKernel 控制通道 | 权限决定与中断指令回传内核 |
| 9 | D02 → D08 | ChatSession 会话与调用记录 → UsageLedger 与会话存储（lib/usage/usage_ledger.dart） | 用量与会话记录持久化到 ~/.1t-code |

### F03 编排器 Plan+QA 门禁与 Board（9 步）

F03：协调者提交 PLAN+SPEC 提案，经 QA 评分和 approve 解锁执行阶段后派生 worker，worker 通过事件板与 files_owned 互斥协作，并在 Board Dock/图视图展示。

| # | from → to | fromLabel → toLabel | label |
|---|---|---|---|
| 1 | D01 → D03 | 用户发起编排（Sidebar / 编排模式） → OrchestratorRuntime.orchestrator_plan propose（lib/orchestrator/orchestrator_runtime.dart） | 提交 PLAN+SPEC 提案并落盘 docs/PLAN.md、docs/SPEC.md |
| 2 | D03 → D01 | 提案状态广播 → OrchestratorBoardDock 待审视图（lib/orchestrator/ui/orchestrator_board_dock.dart） | 展示提案与待 QA 质检状态 |
| 3 | D01 → D03 | QA 成员调用 orchestrator_plan(review) → recordPlanReview 写入 review 事件 | 记录质检评分与 verdict |
| 4 | D01 → D03 | 协调者调用 orchestrator_plan(approve) → approvePlan 解锁执行阶段（lib/orchestrator/orchestrator_plan.dart） | 通过门禁后批准计划 |
| 5 | D03 → D09 | session_new 派生 worker（files_owned 互斥） → Worker 内核会话与 Agent 引擎 | worker 在独立上下文中执行任务 |
| 6 | D09 → D03 | worker 工具调用与结果 → OrchestratorRuntime 会话汇总 | 回传进度、文件锁与完成状态 |
| 7 | D01 → D03 | worker 调用 board_post / board_read（lib/orchestrator/orchestrator_tools.dart） → OrchestratorBoard 事件板（lib/orchestrator/orchestrator_board.dart） | 写入事件并释放 files_owned 锁 |
| 8 | D03 → D08 | OrchestratorBoard 事件流 → state/orchestrator/board.jsonl 数据目录 | 事件溯源持久化计划、review 与 board 消息 |
| 9 | D03 → D01 | 事件板快照 → OrchestratorBoardDock / OrchestratorGraphView（lib/orchestrator/ui/orchestrator_graph_view.dart） | 展示协作看板与派系依赖图 |

### F04 SSH 远程主机项目（8 步）

F04：打开 ssh:// 项目后 SshHost 连接远端并启动 baocode-server，IDE 文件/Git/终端/LSP 与 Claude Code、插件宿主透明运行于远端主机。

| # | from → to | fromLabel → toLabel | label |
|---|---|---|---|
| 1 | D01 → D06 | 打开 ssh:// 远程项目（lib/remote/open_remote.dart、lib/remote/remote_location.dart） → SshHost.connect / RemoteBinaries（lib/remote/ssh_host.dart） | 建立 SSH 连接并准备远端 baocode-server |
| 2 | D10 → D06 | tool/build_remote_server.dart 预构建产物 → baocode-server（packages/bao_remote/bin/baocode_server.dart） | 随发行版分发并安装远端服务端 |
| 3 | D06 → D04 | ProjectHost 远程文件/Git/LSP（lib/remote/remote_files.dart、lib/remote/remote_lsp.dart） → IDE 资源管理器、Git 与编辑器（lib/ide/） | 文件、Git、LSP 请求透明转发到远端 |
| 4 | D06 → D05 | SSH 远端 PTY 通道 → 终端面板（lib/ide/terminal/terminal_panel.dart、packages/bao_xterm） | 终端会话运行于远端主机 |
| 5 | D06 → D03 | RemoteClaudeTransport / RemotePluginHost（lib/remote/remote_claude.dart、lib/remote/remote_plugin_host.dart） → ClaudeCodeKernel / PluginKernel | 在远端启动 Claude Code 与插件宿主 |
| 6 | D03 → D06 | 远端进程端口请求 → PortForwards.open（lib/remote/port_forwards.dart） | 端口转发回连远端服务 |
| 7 | D06 → D01 | SshHosts 连接/重连/状态通知（lib/remote/remote_status.dart） → 侧栏、状态栏与宿主对话框 | 展示连接状态与重连提示 |
| 8 | D06 → D08 | RemoteHostSettings / ssh_passwords（lib/remote/remote_host_settings.dart） → 设置与凭据存储（lib/settings/app_settings.dart） | 持久化远程主机配置与密码 |

### F05 手机配对与 Link/iroh（8 步）

F05：用户展示配对码用手机扫码配对，LinkHost 借助 bao_link/bao_iroh 建立 QUIC 连接，经 WorkspaceBridge 同步会话并让 Bots 应答手机消息。

| # | from → to | fromLabel → toLabel | label |
|---|---|---|---|
| 1 | D01 → D06 | 设置 → 移动设备配对（lib/link/qr_view.dart） → LinkHost 生成配对码（lib/link/link_host.dart、packages/bao_link/lib/bao_link.dart） | 展示二维码与安全码等待手机确认 |
| 2 | D06 → D08 | LinkHost 本机密钥与 PairedPhone → state/mobile.json（lib/platform/data_dir.dart） | 保存设备密钥与已配对手机列表 |
| 3 | D06 → D02 | iroh QUIC/中继连接（packages/bao_iroh/lib/src/iroh.dart） → WorkspaceBridge（lib/link/workspace_bridge.dart） | 手机连通后挂载工作区桥接 |
| 4 | D02 → D06 | Workspace 会话、消息与终端事件 → WorkspaceBridge / chat_codec（lib/link/chat_codec.dart） | 实时同步会话流与交互请求到手机 |
| 5 | D06 → D03 | 手机对话消息 → Bots 机器人（lib/bots/bots.dart、lib/bots/bot_life.dart） | 已配对手机消息交给 Bots 处理 |
| 6 | D03 → D06 | Bots 回复与工具结果 → LinkHost 推送通道 | 机器人回复经 LinkHost 回发手机 |
| 7 | D06 → D02 | LinkQuota 配额检查（lib/link/link_quota.dart） → ModelProviders / codexService（lib/models/model_providers.dart） | 手机发起对话前校验模型配额 |
| 8 | D06 → D01 | 连接与配对状态变化 → 设置页配对列表与界面 | 刷新配对状态、支持解除配对 |

### F06 自动更新与发布（7 步）

F06：CI 用 release_manifest 生成签名发布清单，UpdateService 拉取并校验 SHA-256 与 Ed25519 签名，UpdateController 触发 UpdateInstaller 安装并重启。

| # | from → to | fromLabel → toLabel | label |
|---|---|---|---|
| 1 | D10 → D08 | release.yml + tool/release_manifest.dart（.github/workflows/release.yml） → 签名发布清单（version/size/sha256/Ed25519） | CI 构建各平台安装包并发布签名清单 |
| 2 | D08 → D10 | UpdateService.check（lib/update/update_service.dart） → GitHub Releases 发布资产 | 拉取发布清单并比较版本 |
| 3 | D10 → D08 | 安装包资产 → UpdateService 下载（lib/update/update_io.dart） | 下载安装包到本地并校验大小 |
| 4 | D08 → D01 | UpdateSignature.verify SHA-256/Ed25519（lib/update/update_signature.dart） → UpdateController 状态通知（lib/update/update_controller.dart） | 验签通过后向设置页与通知提示可用更新 |
| 5 | D01 → D08 | 用户点击安装 / 自动更新 → UpdateController.install / UpdateInstaller（lib/update/installer_io.dart） | 触发安装流程并准备安装器 |
| 6 | D08 → D10 | UpdateInstaller 调用平台安装器 → 平台安装包（msi/dmg/deb） | 运行安装程序替换应用文件 |
| 7 | D10 → D01 | 安装完成重启 → 新版本 main() 启动 | 进入新版本并重新加载工作台 |

### F07 浏览器扩展桥与网页自动化（7 步）

F07：Agent 调用 browser_* 工具经 BrowserBridge 本地 socket、原生消息宿主转发到浏览器扩展 background.js，通过 CDP 操作标签页并记录截图与诊断。

| # | from → to | fromLabel → toLabel | label |
|---|---|---|---|
| 1 | D03 → D07 | Agent 工具调用 browser_*（lib/browser/browser_tools.dart） → BrowserBridge（lib/browser/browser_bridge.dart） | 请求经本地 socket / 回环端口发送到扩展桥 |
| 2 | D07 → D10 | BrowserBridge 监听 baocode-browser.sock → 原生消息宿主（windows/BrowserBridge/host.cpp、macos/BrowserBridge/host.c） | 原生宿主连接 socket 并桥接浏览器扩展 |
| 3 | D10 → D07 | native messaging 消息 → background.js（browser_extension/background.js）经 CDP 操作标签页 | 在浏览器中执行导航、点击、截图等动作 |
| 4 | D07 → D03 | 执行结果、页面快照与调试信息 → browser_tools 返回 Agent | 把页面状态与截图返回给模型 |
| 5 | D07 → D08 | browser_records / 截图（lib/browser/browser_records.dart） → 会话记录与数据目录（lib/platform/data_dir.dart） | 记录网页操作与截图落盘 |
| 6 | D03 → D07 | browser_intercept / browser_debug_tools（lib/browser/browser_intercept.dart、lib/browser/browser_debug_tools.dart） → browser_inspect / source_map（lib/browser/source_map.dart） | 网络拦截、源码映射与页面调试 |
| 7 | D07 → D08 | 诊断产物 → DiagnosticsBundle（lib/diagnostics/diagnostics_bundle.dart） | 收集桥接日志与页面证据用于诊断 |

### F08 内核插件安装与 Bun 宿主（8 步）

F08：用户安装插件后 PluginInstaller 写入数据目录，BunRuntime 1.4.2 与随包 kernels/host 以 JSON-RPC 启动宿主，PluginKernel 代理会话供对话选择。

| # | from → to | fromLabel → toLabel | label |
|---|---|---|---|
| 1 | D01 → D03 | 设置 → 插件安装/启用（lib/customize/agent_plugins_pane.dart） → KernelPluginManager 与 PluginInstaller（lib/kernel/plugins/plugin_installer.dart） | 发起插件安装并解析来源（GitHub/npm/bundled） |
| 2 | D03 → D08 | 插件包下载、解压与校验 → 数据目录 plugins/ 与图标缓存（lib/kernel/plugins/plugin_icon.dart） | 写入用户数据目录并登记清单 |
| 3 | D08 → D03 | 已安装插件清单与资源 → KernelPluginManager 加载 PluginKernel | 读取插件 manifest 与运行资源 |
| 4 | D03 → D10 | BunRuntime 1.4.2 与随包内核宿主（assets/kernel_host/、tool/bundle_kernel_host.dart） → kernels/host/src/runner.ts（构建产物 runner.js） | 以 Bun 启动 JSON-RPC 宿主进程 |
| 5 | D10 → D09 | kernel host 运行时（assets/kernel_host/runner.js） → kernels/host/src/runner.ts 协议宿主 | 宿主加载插件入口并提供 JSON-RPC 通道 |
| 6 | D09 → D03 | JSON-RPC 事件、工具与模型调用 → PluginKernel 会话（lib/kernel/plugins/plugin_kernel.dart） | 会话事件与工具请求回传内核适配器 |
| 7 | D03 → D02 | PluginKernel 注册为 AgentKernel / PluginClaudeTransport（lib/kernel/plugins/plugin_claude_transport.dart） → ChatSession 内核选项（lib/chat/chat_session.dart） | 插件内核出现在对话内核选择器中 |
| 8 | D02 → D03 | 用户发送 KernelTurn → PluginKernel.send（lib/kernel/plugins/plugin_kernel.dart） | 会话请求经 JSON-RPC 宿主代理执行 |
