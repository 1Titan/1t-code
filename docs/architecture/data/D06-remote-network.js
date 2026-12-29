window.ARCH_DOMAINS = window.ARCH_DOMAINS || [];
window.ARCH_DOMAINS.push({
  id: "D06",
  slug: "D06-remote-network",
  name: "远程与网络",
  layer: "runtime",
  summary: "SSH/WSL 远程主机项目与 baocode-server JSON-RPC 协议、端口转发与代理隧道，以及手机配对 Link/iroh 传输层和应用级网络代理。",
  paths: [
    "lib/remote",
    "lib/link",
    "lib/network",
    "packages/bao_remote",
    "packages/bao_link",
    "packages/bao_iroh"
  ],
  responsibilities: [
    "以 ssh:// 位置标识远程项目，通过 SshHost 拉起 baocode-server 并把文件、Git、搜索、终端、LSP 等 IDE 服务透明代理到远端",
    "让远程主机上的 Claude Code、插件宿主、MCP、浏览器与代理环境变量通过端口转发/反向转发回连本地能力",
    "提供桌面端网络代理层的解析、TLS 与连接探测，并把代理配置注入远端进程",
    "通过 bao_link/bao_iroh 完成手机扫码或近场配对、端到端加密的 QUIC/中继连接与多路请求",
    "把桌面工作区（项目、会话、bot、屏幕）经 LinkHost 与 workspace_bridge 镜像给已配对手机"
  ],
  keyFiles: [
    { path: "lib/remote/project_host.dart", role: "ProjectHost 抽象：按项目位置返回本地 LocalHost 或远端 SshHost，统一 IDE 服务入口" },
    { path: "lib/remote/ssh_host.dart", role: "SshHost 连接状态机，负责 SSH 建连、重连、运行 baocode-server 并暴露 RemoteClient" },
    { path: "lib/remote/remote_services.dart", role: "远程 IDE 服务实现：文件、Git、搜索、终端与 LSP 进程经宿主连接转发" },
    { path: "lib/remote/remote_claude.dart", role: "按项目宿主启动 Claude Code：本地、远程插件或远程内置核心" },
    { path: "lib/remote/remote_files.dart", role: "远程主机选择与 ~/.ssh/config 解析（HostName/User/Port/ProxyJump/IdentityFile）" },
    { path: "lib/remote/port_forwards.dart", role: "SSH 本地/远程端口转发管理与 PortForward 生命周期" },
    { path: "lib/remote/remote_proxy.dart", role: "为远端进程生成代理环境变量，并将本机回环代理反向转发到远端" },
    { path: "lib/remote/remote_plugin_host.dart", role: "远程插件执行引擎：同步运行时/宿主包/插件包并建立远程插件通道" },
    { path: "lib/link/link_host.dart", role: "LinkHost：配对手机管理、默认 UDP 端口 47100、推送与 Link 协议请求分发" },
    { path: "lib/link/workspace_bridge.dart", role: "把 Workspace 的项目、会话、bot 与文件投送到已配对手机" },
    { path: "lib/network/network_proxy.dart", role: "应用级网络代理入口：跟随设置启动代理、解析 ProxyRoute 与探测连通性" },
    { path: "packages/bao_remote/bin/baocode_server.dart", role: "baocode-server 可执行入口：stdin/stdout JSON-RPC、--session 守护会话与 code 子命令" },
    { path: "packages/bao_remote/lib/src/server/remote_server.dart", role: "远端 RPC 服务实现：文件浏览、搜索、Git、PTY、LSP、Claude、插件与 TCP 转发" },
    { path: "packages/bao_link/lib/bao_link.dart", role: "bao_link 库导出：配对、身份、发现、中继、节点、协议与会话镜像" },
    { path: "packages/bao_iroh/lib/src/iroh.dart", role: "iroh FFI 绑定：endpoint、ed25519 密钥、QUIC 直连/中继与整消息流" }
  ],
  dependencies: ["D02", "D03", "D04", "D08", "D09"],
  components: [
    { name: "ProjectHost / RemoteLocation", desc: "以 ssh://host/path 或 wsl+<distro> 统一本地与远端项目，决定服务实现" },
    { name: "SshHost + RemoteClient", desc: "SSH 连接状态机、断线重连、baocode-server 启动与 JSON-RPC 客户端" },
    { name: "bao_remote 协议与服务器", desc: "基于行文本的 JSON-RPC 2.0（RemoteProtocol），承载流式请求与进程通道" },
    { name: "PortForwards / remote_proxy", desc: "本地/远程/反向端口转发，供远程 Claude、插件、MCP 与代理回连" },
    { name: "LinkHost + workspace_bridge", desc: "桌面端配对手机、工作区镜像、会话与交互编解码" },
    { name: "bao_link + bao_iroh", desc: "纯 Dart 链路协议层与 iroh Rust 原生传输层，支持中继与端到端加密" },
    { name: "NetworkProxy", desc: "系统/应用代理配置解析、请求路由、连接测试与 TLS 辅助" }
  ],
  stats: { files: 163, lines: 66336 }
});
