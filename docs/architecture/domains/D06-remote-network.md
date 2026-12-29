# D06 远程与网络（remote-network）

- 领域 ID：D06
- slug：D06-remote-network
- 层级：runtime
- 依赖：D02、D03、D04、D08、D09

## 1. 概述与职责

D06 负责 1t-code 与"当前机器之外"以及"桌面之外设备"的全部连接能力，包含三条主线：

1. **SSH/WSL 远程项目**：项目位置以 ssh:// 前缀（或 wsl+ 发行版）标识，经 SshHost 建立连接并在远端启动 baocode-server，客户端通过 JSON-RPC 把文件、Git、搜索、终端 PTY、LSP、Claude Code、插件宿主、MCP、浏览器等 IDE 与内核服务透明代理到远端主机。
2. **手机配对与 Link/iroh**：桌面端 LinkHost 通过二维码或近场发现完成配对，bao_link 定义身份、配对、节点与请求协议，bao_iroh 提供基于 iroh 的 QUIC 直连/中继与端到端加密传输；workspace_bridge 将桌面工作区镜像给手机，bots/screen_host_service 等经 Link 与手机交互。
3. **网络代理**：lib/network 统一解析系统或应用代理设置、执行连接探测并处理 TLS；remote_proxy 把本机回环代理反向转发到远端进程，保证远端插件/Claude/内置 MCP 的代理环境一致。

本领域是运行时支撑层，不直接定义 UI 页面，但包含随宿主进程运行的远程服务端实现与原生 FFI/生成入口；kernels/host 及内核宿主归 D09，不在 D06 范围。

## 2. 范围

| 路径 | 类型 | 说明 |
| --- | --- | --- |
| `lib/remote` | 目录 | SSH 远程项目宿主、服务代理、端口转发、远程 Claude/插件/MCP/浏览器集成与配置对话框 |
| `lib/link` | 目录 | 桌面端 LinkHost、工作区桥接、会话/交互编解码、屏幕宿主、配额与推送 |
| `lib/network` | 目录 | 应用级网络代理、代理设置、连接测试、TLS 与平台相关实现 |
| `packages/bao_remote` | 包 | 远端 RPC 协议与 baocode-server 实现（客户端、服务器、文件/Git/LSP/PTY/Claude/插件模块） |
| `packages/bao_link` | 包 | 纯 Dart 链路协议：身份、配对、发现、中继、节点连接、请求与流、会话镜像 |
| `packages/bao_iroh` | 包 | iroh 原生传输的 Dart FFI 绑定与 Rust 实现、构建 hook |

按仓库内全部 Dart 源码统计（排除 test、.dart_tool、build），本领域共 163 个 Dart 文件、约 6.6 万行。

## 3. 关键文件

- `lib/remote/project_host.dart` — ProjectHost 抽象：按项目位置返回本地 LocalHost 或远端 SshHost，统一 IDE 服务入口
- `lib/remote/ssh_host.dart` — SshHost 连接状态机，负责 SSH 建连、重连、运行 baocode-server 并暴露 RemoteClient
- `lib/remote/remote_services.dart` — 远程 IDE 服务实现：文件、Git、搜索、终端与 LSP 进程经宿主连接转发
- `lib/remote/remote_claude.dart` — 按项目宿主启动 Claude Code：本地、远程插件或远程内置核心
- `lib/remote/remote_files.dart` — 远程主机选择与 ~/.ssh/config 解析（HostName/User/Port/ProxyJump/IdentityFile）
- `lib/remote/port_forwards.dart` — SSH 本地/远程端口转发管理与 PortForward 生命周期
- `lib/remote/remote_proxy.dart` — 为远端进程生成代理环境变量，并将本机回环代理反向转发到远端
- `lib/remote/remote_plugin_host.dart` — 远程插件执行引擎：同步运行时/宿主包/插件包并建立远程插件通道
- `lib/link/link_host.dart` — LinkHost：配对手机管理、默认 UDP 端口 47100、推送与 Link 协议请求分发
- `lib/link/workspace_bridge.dart` — 把 Workspace 的项目、会话、bot 与文件投送到已配对手机
- `lib/network/network_proxy.dart` — 应用级网络代理入口：跟随设置启动代理、解析 ProxyRoute 与探测连通性
- `packages/bao_remote/bin/baocode_server.dart` — baocode-server 可执行入口：stdin/stdout JSON-RPC、--session 守护会话与 code 子命令
- `packages/bao_remote/lib/src/server/remote_server.dart` — 远端 RPC 服务实现：文件浏览、搜索、Git、PTY、LSP、Claude、插件与 TCP 转发
- `packages/bao_link/lib/bao_link.dart` — bao_link 库导出：配对、身份、发现、中继、节点、协议与会话镜像
- `packages/bao_iroh/lib/src/iroh.dart` — iroh FFI 绑定：endpoint、ed25519 密钥、QUIC 直连/中继与整消息流

## 4. 核心组件与数据流

### 4.1 远程项目宿主（ProjectHost 层）

- `lib/remote/remote_location.dart` 定义位置语法：本地路径、ssh://host/绝对路径、wsl+发行版；由 `lib/remote/project_host.dart` 中的 ProjectHost.of 选择 LocalHost 或 SshHosts 缓存的 SshHost。
- `lib/remote/ssh_host.dart` 维护 idle/connecting/connected/reconnecting 状态，失败可重试；连接建立后通过 `packages/bao_remote/lib/src/client/ssh_launcher.dart` 在远端运行 baocode-server，并持有 RemoteClient。
- `lib/remote/remote_services.dart` 把 IDE 服务映射为远端调用；对 watch、搜索、终端、LSP 进程等长连接流，使用 resilientStream 在断线重连后自动重新订阅。
- `lib/remote/remote_host_dialog.dart`、`lib/remote/ssh_server_form.dart` 提供主机配置与密码输入界面；`lib/remote/remote_binaries.dart` 负责远端二进制（baocode-server 等）同步与版本匹配。

### 4.2 baocode-server 协议栈（bao_remote）

- `packages/bao_remote/lib/src/protocol.dart` 定义 RemoteProtocol 的方法与通知：流式请求以 streamData/streamDone/streamError/streamCancel 传递；进程类请求以 processOutput/processExit 传递。
- `packages/bao_remote/lib/src/rpc/rpc_peer.dart` 在文本行上实现双向 JSON-RPC 2.0，支持取消（$/cancel）；`packages/bao_remote/lib/src/rpc/resumable_channel.dart` 支持断线续传通道。
- `packages/bao_remote/lib/src/server/remote_server.dart` 汇总各服务模块：`packages/bao_remote/lib/src/server/server_session.dart`（会话守护与重连）、`packages/bao_remote/lib/src/server/server_pty.dart`、`packages/bao_remote/lib/src/server/server_lsp.dart`、`packages/bao_remote/lib/src/server/server_claude.dart`、`packages/bao_remote/lib/src/server/server_plugins.dart`、`packages/bao_remote/lib/src/server/server_tcp.dart` 等。

### 4.3 远程 Claude、插件与回连

- `lib/remote/remote_claude.dart` 依据 RemoteHostSettings 决定在远端启动 Claude Code 插件或内置核心；`lib/remote/remote_claude_install.dart` 处理远端安装。
- `lib/remote/remote_plugin_host.dart` 同步运行时、宿主包与插件包并校验，绑定远程插件生命周期（MCP 桥接、loopback TCP 转发、交接记录）。
- `lib/remote/remote_mcp_server.dart`、`lib/remote/remote_browser.dart`、`lib/remote/remote_lsp.dart`、`lib/remote/remote_skills.dart`、`lib/remote/remote_oauth_bridge.dart` 复用同一 RemoteClient 通道。
- `lib/remote/port_forwards.dart` 管理本地转发与远程转发；`lib/remote/remote_proxy.dart` 把本机回环代理反向转发到远端并重写 HTTP(S)_PROXY/NO_PROXY 环境变量，保证远端进程不走错代理。

### 4.4 手机 Link 与 iroh

- `lib/link/link_host.dart` 是桌面侧总入口：管理已配对手机（PairedPhone）、默认 UDP 端口 47100、配额（`lib/link/link_quota.dart`）、推送（`lib/link/phone_push.dart`）与请求分发；平台适配位于 `lib/link/link_platform_io.dart`。
- `lib/link/workspace_bridge.dart` 把 Workspace 的项目/会话/agents 暴露给手机，允许上传文件到远程主机，并在需要时连接项目宿主；`lib/link/chat_codec.dart` 与 `lib/link/interaction_codec.dart` 负责会话与交互内容编解码。
- `lib/link/screen_host_service.dart`、`lib/link/virtual_display_manager.dart` 提供桌面屏幕共享；`lib/link/qr_view.dart` 展示配对二维码。
- `packages/bao_link/lib/src/pairing.dart`、`identity.dart`、`discovery.dart`、`relays.dart`、`node.dart`、`peer.dart`、`protocol.dart`、`iroh_link.dart` 构成纯 Dart 协议层：设备密钥身份、扫码/近场配对、中继列表、请求/事件/双向通道抽象；`packages/bao_link/lib/src/iroh_link.dart` 中的 IrohLinkNode 用 QUIC 直连或中继实现。
- `packages/bao_iroh/lib/src/iroh.dart`、`packages/bao_iroh/lib/src/ffi.dart` 与 `packages/bao_iroh/rust/src/lib.rs`（含 frame/dns/log 模块）提供 iroh endpoint 的 FFI；`packages/bao_iroh/hook/build.dart` 在构建时编译 Rust 侧，Web 平台无原生实现。

### 4.5 应用网络代理

- `lib/network/network_proxy.dart` 按平台条件导入 `lib/network/network_proxy_io.dart` 或 stub；`lib/network/proxy_settings.dart` 解析 http.proxyMode/http.proxy 等设置生成 ProxyRoute。
- `lib/network/connection_test.dart` 提供经代理的连通性探测，`lib/network/tls.dart`、`lib/network/http_timeout.dart`、`lib/network/windows_internet_settings.dart` 提供传输层辅助。

## 5. 依赖关系

D06 依赖的领域：

- D02 对话与模型：link 的会话镜像/交互编解码复用 chat/chat_models 与 chat_session 结构，bots 经 Link 对话。
- D03 内核与协作：远程 Claude 与插件宿主对接内核插件体系、bots、customize/customization_store；remote_claude/remote_plugin_host 经端口转发回连。
- D04 IDE 与编辑器：remote_services 实现 FileService、GitService、LSP 与终端抽象，ProjectHost 被 IDE 侧按项目位置选用。
- D08 平台与数据：使用 platform/data_dir、app_paths、event_log 以及 settings 中的代理配置。
- D09 引擎与内核宿主：bao_remote 的服务器复用 bao_agent（AgentPaths、内置 agent CLI），远程插件引擎对接内核宿主运行时；但 kernels/host 本身归 D09。

依赖 D06 的领域（按固定依赖表反查）：D01、D02、D03、D04、D05、D07、D08、D09、D10。

## 6. 扩展点与风险/已知环

- **传输替换点**：bao_link 以 LinkNode/LinkPeer 抽象传输，iroh 实现位于 `packages/bao_iroh`；新增传输（如局域网直连、其它中继）只需实现节点与连接接口。
- **远程能力扩展点**：baocode-server 的 RPC 方法由 RemoteProtocol 统一登记，各服务模块（server_files、server_git、server_pty、server_lsp 等）独立挂载；新增远程服务需同步客户端 RemoteClient 与协议定义。
- **代理注入点**：remoteProxyEnvironment 是远端进程环境变量的唯一入口，新增远端进程类型应复用它，避免回环代理不可达。
- **风险：跨层环**。固定依赖表存在 D06 与 D09、D08 的相互依赖（例如远程服务依赖引擎/内核宿主，而内核插件又通过 lib/remote 在远程主机运行；LinkHost 由 D01 启动但使用 D02/D03 状态），属于运行时层与上层/基础设施层的双向协作，需要在修改时保持接口稳定。
- **风险：原生构建与平台差异**。bao_iroh 依赖 Rust 工具链与构建 hook，Web 平台不可用；lib/network 与 lib/remote 大量使用条件导入（io/stub/ffi），需在各平台分别验证编译。
- **风险：长连接与并发**。SSH 重连会重建 server 进程；端口转发缓存与 resilientStream 需正确处理取消与失败清理，否则可能泄漏监听端口或远端进程。

## 7. 交互流程

- **F04 SSH 远程主机项目**：D01 打开 ssh:// 项目 → D06 SshHost.connect 启动 baocode-server（`lib/remote/ssh_host.dart`、`packages/bao_remote/bin/baocode_server.dart`）→ D04 文件/Git/终端/LSP 透明远程（`lib/remote/remote_services.dart`）→ D03 remote_claude/remote_plugin_host 经 port_forwards 回连（`lib/remote/remote_claude.dart`、`lib/remote/remote_plugin_host.dart`、`lib/remote/port_forwards.dart`）→ D10 预构建 baocode-server 分发。
- **F05 手机配对与 Link/iroh**：D01 设置配对（`lib/link/qr_view.dart`）→ D06 LinkHost 与 bao_link 配对与密钥（`lib/link/link_host.dart`、`packages/bao_link/lib/src/pairing.dart`）→ bao_iroh QUIC/中继（`packages/bao_iroh/lib/src/iroh.dart`、`packages/bao_link/lib/src/iroh_link.dart`）→ D02 workspace_bridge 同步会话（`lib/link/workspace_bridge.dart`）→ D03 bots 经 LinkHost 对话。

完整跨层步骤见 D11 跨层关键流程文档中的 F04 与 F05。
