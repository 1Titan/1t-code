window.ARCH_FLOWS = window.ARCH_FLOWS || [];
window.ARCH_FLOWS.push({
  id: "F01",
  name: "应用启动与数据目录解析",
  desc: "从原生 Runner 启动 Dart main，解析数据目录并初始化日志、设置、网络代理、插件、工作区与后台服务，最终渲染工作台。",
  steps: [
    { from: "D10", to: "D01", fromLabel: "原生 Runner（windows/runner/main.cpp、macos/Runner/MainFlutterWindow.swift）", toLabel: "main()（lib/main.dart）", label: "启动 Flutter 引擎并进入 Dart 入口" },
    { from: "D01", to: "D08", fromLabel: "main()", toLabel: "resolveDataDirectory / recoverDataDirectory（lib/platform/data_dir.dart）", label: "解析并恢复数据目录 ~/.1t-code" },
    { from: "D08", to: "D01", fromLabel: "ErrorLog / EventLog（lib/platform/error_log.dart、lib/platform/event_log.dart）", toLabel: "main() 启动序列", label: "安装错误日志与事件/崩溃监控" },
    { from: "D01", to: "D08", fromLabel: "main()", toLabel: "SettingsFiles.load / watch（lib/settings/user_settings.dart）", label: "加载并监听 settings.json 等设置文件" },
    { from: "D01", to: "D06", fromLabel: "main()", toLabel: "startNetworkProxy（lib/network/network_proxy.dart）", label: "按设置启动全局网络代理" },
    { from: "D01", to: "D03", fromLabel: "main()", toLabel: "KernelPluginManager.initialize（lib/kernel/plugins/kernel_plugin_manager.dart）", label: "创建并初始化内核插件管理器与 Bun 运行时" },
    { from: "D01", to: "D02", fromLabel: "main()", toLabel: "Workspace.load（lib/workspace/workspace.dart）", label: "构建 Workspace 并加载项目、线程与主题" },
    { from: "D02", to: "D01", fromLabel: "Workspace.restored", toLabel: "runApp / runWidget（BaoCodeApp）", label: "等待恢复完成后启动工作台窗口" },
    { from: "D01", to: "D08", fromLabel: "main() 后台服务", toLabel: "_startUpdates / _startTelemetry（lib/update/update_controller.dart、lib/telemetry/telemetry_service.dart）", label: "后台启动自动更新、遥测与注意力通知" },
    { from: "D01", to: "D06", fromLabel: "main()", toLabel: "LinkHost.load（lib/link/link_host.dart）", label: "启动手机配对监听服务与 Bots 调度" },
    { from: "D06", to: "D02", fromLabel: "LinkHost", toLabel: "WorkspaceBridge（lib/link/workspace_bridge.dart）", label: "绑定工作区供已配对手机访问" }
  ]
});
window.ARCH_FLOWS.push({
  id: "F02",
  name: "Agent 对话回合与工具调用",
  desc: "用户在对话界面发送消息，ChatSession 构造 KernelTurn 并选择内核，引擎流式调用模型、执行工具并经 KernelEvent 回传渲染与落盘用量。",
  steps: [
    { from: "D01", to: "D02", fromLabel: "Composer 输入与发送（lib/chat/composer/composer.dart）", toLabel: "ChatSession.send / KernelTurn（lib/chat/chat_session.dart）", label: "用户消息构造为 KernelTurn 进入会话" },
    { from: "D02", to: "D03", fromLabel: "ChatSession", toLabel: "KernelRegistry.all 选择内核（lib/kernel/kernel_registry.dart）", label: "按内核描述符选择 claude-code / one_t_engine / 插件内核" },
    { from: "D03", to: "D09", fromLabel: "AgentKernel.send（lib/kernel/agent_kernel.dart）", toLabel: "OneTEngineKernel / ClaudeCodeKernel / bao_agent agent_loop", label: "流式请求模型并驱动工具调用循环" },
    { from: "D09", to: "D07", fromLabel: "web_search 工具调用（packages/bao_agent/lib/src/tools/web_tools.dart）", toLabel: "bao_websearch 代理搜索（packages/bao_websearch/lib/bao_websearch.dart）", label: "代理执行 web_search 并抓取网页结果" },
    { from: "D07", to: "D09", fromLabel: "搜索结果文本与引用", toLabel: "agent_loop 工具结果（packages/bao_agent/lib/src/engine/agent_loop.dart）", label: "把网页摘要回填到模型上下文" },
    { from: "D09", to: "D03", fromLabel: "流式输出与工具事件", toLabel: "KernelEvent（lib/kernel/kernel_event.dart）", label: "转换为统一内核事件" },
    { from: "D03", to: "D01", fromLabel: "KernelEvent 增量文本、工具步骤与权限请求", toLabel: "ChatSession 消息流与交互面板", label: "实时渲染回答、工具卡片与审批请求" },
    { from: "D01", to: "D03", fromLabel: "用户审批 / 停止 / 队列消息", toLabel: "AgentKernel 控制通道", label: "权限决定与中断指令回传内核" },
    { from: "D02", to: "D08", fromLabel: "ChatSession 会话与调用记录", toLabel: "UsageLedger 与会话存储（lib/usage/usage_ledger.dart）", label: "用量与会话记录持久化到 ~/.1t-code" }
  ]
});
window.ARCH_FLOWS.push({
  id: "F03",
  name: "编排器 Plan+QA 门禁与 Board",
  desc: "协调者提交 PLAN+SPEC 提案，经 QA 评分和 approve 解锁执行阶段后派生 worker，worker 通过事件板与 files_owned 互斥协作，并在 Board Dock/图视图展示。",
  steps: [
    { from: "D01", to: "D03", fromLabel: "用户发起编排（Sidebar / 编排模式）", toLabel: "OrchestratorRuntime.orchestrator_plan propose（lib/orchestrator/orchestrator_runtime.dart）", label: "提交 PLAN+SPEC 提案并落盘 docs/PLAN.md、docs/SPEC.md" },
    { from: "D03", to: "D01", fromLabel: "提案状态广播", toLabel: "OrchestratorBoardDock 待审视图（lib/orchestrator/ui/orchestrator_board_dock.dart）", label: "展示提案与待 QA 质检状态" },
    { from: "D01", to: "D03", fromLabel: "QA 成员调用 orchestrator_plan(review)", toLabel: "recordPlanReview 写入 review 事件", label: "记录质检评分与 verdict" },
    { from: "D01", to: "D03", fromLabel: "协调者调用 orchestrator_plan(approve)", toLabel: "approvePlan 解锁执行阶段（lib/orchestrator/orchestrator_plan.dart）", label: "通过门禁后批准计划" },
    { from: "D03", to: "D09", fromLabel: "session_new 派生 worker（files_owned 互斥）", toLabel: "Worker 内核会话与 Agent 引擎", label: "worker 在独立上下文中执行任务" },
    { from: "D09", to: "D03", fromLabel: "worker 工具调用与结果", toLabel: "OrchestratorRuntime 会话汇总", label: "回传进度、文件锁与完成状态" },
    { from: "D01", to: "D03", fromLabel: "worker 调用 board_post / board_read（lib/orchestrator/orchestrator_tools.dart）", toLabel: "OrchestratorBoard 事件板（lib/orchestrator/orchestrator_board.dart）", label: "写入事件并释放 files_owned 锁" },
    { from: "D03", to: "D08", fromLabel: "OrchestratorBoard 事件流", toLabel: "state/orchestrator/board.jsonl 数据目录", label: "事件溯源持久化计划、review 与 board 消息" },
    { from: "D03", to: "D01", fromLabel: "事件板快照", toLabel: "OrchestratorBoardDock / OrchestratorGraphView（lib/orchestrator/ui/orchestrator_graph_view.dart）", label: "展示协作看板与派系依赖图" }
  ]
});
window.ARCH_FLOWS.push({
  id: "F04",
  name: "SSH 远程主机项目",
  desc: "打开 ssh:// 项目后 SshHost 连接远端并启动 baocode-server，IDE 文件/Git/终端/LSP 与 Claude Code、插件宿主透明运行于远端主机。",
  steps: [
    { from: "D01", to: "D06", fromLabel: "打开 ssh:// 远程项目（lib/remote/open_remote.dart、lib/remote/remote_location.dart）", toLabel: "SshHost.connect / RemoteBinaries（lib/remote/ssh_host.dart）", label: "建立 SSH 连接并准备远端 baocode-server" },
    { from: "D10", to: "D06", fromLabel: "tool/build_remote_server.dart 预构建产物", toLabel: "baocode-server（packages/bao_remote/bin/baocode_server.dart）", label: "随发行版分发并安装远端服务端" },
    { from: "D06", to: "D04", fromLabel: "ProjectHost 远程文件/Git/LSP（lib/remote/remote_files.dart、lib/remote/remote_lsp.dart）", toLabel: "IDE 资源管理器、Git 与编辑器（lib/ide/）", label: "文件、Git、LSP 请求透明转发到远端" },
    { from: "D06", to: "D05", fromLabel: "SSH 远端 PTY 通道", toLabel: "终端面板（lib/ide/terminal/terminal_panel.dart、packages/bao_xterm）", label: "终端会话运行于远端主机" },
    { from: "D06", to: "D03", fromLabel: "RemoteClaudeTransport / RemotePluginHost（lib/remote/remote_claude.dart、lib/remote/remote_plugin_host.dart）", toLabel: "ClaudeCodeKernel / PluginKernel", label: "在远端启动 Claude Code 与插件宿主" },
    { from: "D03", to: "D06", fromLabel: "远端进程端口请求", toLabel: "PortForwards.open（lib/remote/port_forwards.dart）", label: "端口转发回连远端服务" },
    { from: "D06", to: "D01", fromLabel: "SshHosts 连接/重连/状态通知（lib/remote/remote_status.dart）", toLabel: "侧栏、状态栏与宿主对话框", label: "展示连接状态与重连提示" },
    { from: "D06", to: "D08", fromLabel: "RemoteHostSettings / ssh_passwords（lib/remote/remote_host_settings.dart）", toLabel: "设置与凭据存储（lib/settings/app_settings.dart）", label: "持久化远程主机配置与密码" }
  ]
});
window.ARCH_FLOWS.push({
  id: "F05",
  name: "手机配对与 Link/iroh",
  desc: "用户展示配对码用手机扫码配对，LinkHost 借助 bao_link/bao_iroh 建立 QUIC 连接，经 WorkspaceBridge 同步会话并让 Bots 应答手机消息。",
  steps: [
    { from: "D01", to: "D06", fromLabel: "设置 → 移动设备配对（lib/link/qr_view.dart）", toLabel: "LinkHost 生成配对码（lib/link/link_host.dart、packages/bao_link/lib/bao_link.dart）", label: "展示二维码与安全码等待手机确认" },
    { from: "D06", to: "D08", fromLabel: "LinkHost 本机密钥与 PairedPhone", toLabel: "state/mobile.json（lib/platform/data_dir.dart）", label: "保存设备密钥与已配对手机列表" },
    { from: "D06", to: "D02", fromLabel: "iroh QUIC/中继连接（packages/bao_iroh/lib/src/iroh.dart）", toLabel: "WorkspaceBridge（lib/link/workspace_bridge.dart）", label: "手机连通后挂载工作区桥接" },
    { from: "D02", to: "D06", fromLabel: "Workspace 会话、消息与终端事件", toLabel: "WorkspaceBridge / chat_codec（lib/link/chat_codec.dart）", label: "实时同步会话流与交互请求到手机" },
    { from: "D06", to: "D03", fromLabel: "手机对话消息", toLabel: "Bots 机器人（lib/bots/bots.dart、lib/bots/bot_life.dart）", label: "已配对手机消息交给 Bots 处理" },
    { from: "D03", to: "D06", fromLabel: "Bots 回复与工具结果", toLabel: "LinkHost 推送通道", label: "机器人回复经 LinkHost 回发手机" },
    { from: "D06", to: "D02", fromLabel: "LinkQuota 配额检查（lib/link/link_quota.dart）", toLabel: "ModelProviders / codexService（lib/models/model_providers.dart）", label: "手机发起对话前校验模型配额" },
    { from: "D06", to: "D01", fromLabel: "连接与配对状态变化", toLabel: "设置页配对列表与界面", label: "刷新配对状态、支持解除配对" }
  ]
});
window.ARCH_FLOWS.push({
  id: "F06",
  name: "自动更新与发布",
  desc: "CI 用 release_manifest 生成签名发布清单，UpdateService 拉取并校验 SHA-256 与 Ed25519 签名，UpdateController 触发 UpdateInstaller 安装并重启。",
  steps: [
    { from: "D10", to: "D08", fromLabel: "release.yml + tool/release_manifest.dart（.github/workflows/release.yml）", toLabel: "签名发布清单（version/size/sha256/Ed25519）", label: "CI 构建各平台安装包并发布签名清单" },
    { from: "D08", to: "D10", fromLabel: "UpdateService.check（lib/update/update_service.dart）", toLabel: "GitHub Releases 发布资产", label: "拉取发布清单并比较版本" },
    { from: "D10", to: "D08", fromLabel: "安装包资产", toLabel: "UpdateService 下载（lib/update/update_io.dart）", label: "下载安装包到本地并校验大小" },
    { from: "D08", to: "D01", fromLabel: "UpdateSignature.verify SHA-256/Ed25519（lib/update/update_signature.dart）", toLabel: "UpdateController 状态通知（lib/update/update_controller.dart）", label: "验签通过后向设置页与通知提示可用更新" },
    { from: "D01", to: "D08", fromLabel: "用户点击安装 / 自动更新", toLabel: "UpdateController.install / UpdateInstaller（lib/update/installer_io.dart）", label: "触发安装流程并准备安装器" },
    { from: "D08", to: "D10", fromLabel: "UpdateInstaller 调用平台安装器", toLabel: "平台安装包（msi/dmg/deb）", label: "运行安装程序替换应用文件" },
    { from: "D10", to: "D01", fromLabel: "安装完成重启", toLabel: "新版本 main() 启动", label: "进入新版本并重新加载工作台" }
  ]
});
window.ARCH_FLOWS.push({
  id: "F07",
  name: "浏览器扩展桥与网页自动化",
  desc: "Agent 调用 browser_* 工具经 BrowserBridge 本地 socket、原生消息宿主转发到浏览器扩展 background.js，通过 CDP 操作标签页并记录截图与诊断。",
  steps: [
    { from: "D03", to: "D07", fromLabel: "Agent 工具调用 browser_*（lib/browser/browser_tools.dart）", toLabel: "BrowserBridge（lib/browser/browser_bridge.dart）", label: "请求经本地 socket / 回环端口发送到扩展桥" },
    { from: "D07", to: "D10", fromLabel: "BrowserBridge 监听 baocode-browser.sock", toLabel: "原生消息宿主（windows/BrowserBridge/host.cpp、macos/BrowserBridge/host.c）", label: "原生宿主连接 socket 并桥接浏览器扩展" },
    { from: "D10", to: "D07", fromLabel: "native messaging 消息", toLabel: "background.js（browser_extension/background.js）经 CDP 操作标签页", label: "在浏览器中执行导航、点击、截图等动作" },
    { from: "D07", to: "D03", fromLabel: "执行结果、页面快照与调试信息", toLabel: "browser_tools 返回 Agent", label: "把页面状态与截图返回给模型" },
    { from: "D07", to: "D08", fromLabel: "browser_records / 截图（lib/browser/browser_records.dart）", toLabel: "会话记录与数据目录（lib/platform/data_dir.dart）", label: "记录网页操作与截图落盘" },
    { from: "D03", to: "D07", fromLabel: "browser_intercept / browser_debug_tools（lib/browser/browser_intercept.dart、lib/browser/browser_debug_tools.dart）", toLabel: "browser_inspect / source_map（lib/browser/source_map.dart）", label: "网络拦截、源码映射与页面调试" },
    { from: "D07", to: "D08", fromLabel: "诊断产物", toLabel: "DiagnosticsBundle（lib/diagnostics/diagnostics_bundle.dart）", label: "收集桥接日志与页面证据用于诊断" }
  ]
});
window.ARCH_FLOWS.push({
  id: "F08",
  name: "内核插件安装与 Bun 宿主",
  desc: "用户安装插件后 PluginInstaller 写入数据目录，BunRuntime 1.4.2 与随包 kernels/host 以 JSON-RPC 启动宿主，PluginKernel 代理会话供对话选择。",
  steps: [
    { from: "D01", to: "D03", fromLabel: "设置 → 插件安装/启用（lib/customize/agent_plugins_pane.dart）", toLabel: "KernelPluginManager 与 PluginInstaller（lib/kernel/plugins/plugin_installer.dart）", label: "发起插件安装并解析来源（GitHub/npm/bundled）" },
    { from: "D03", to: "D08", fromLabel: "插件包下载、解压与校验", toLabel: "数据目录 plugins/ 与图标缓存（lib/kernel/plugins/plugin_icon.dart）", label: "写入用户数据目录并登记清单" },
    { from: "D08", to: "D03", fromLabel: "已安装插件清单与资源", toLabel: "KernelPluginManager 加载 PluginKernel", label: "读取插件 manifest 与运行资源" },
    { from: "D03", to: "D10", fromLabel: "BunRuntime 1.4.2 与随包内核宿主（assets/kernel_host/、tool/bundle_kernel_host.dart）", toLabel: "kernels/host/src/runner.ts（构建产物 runner.js）", label: "以 Bun 启动 JSON-RPC 宿主进程" },
    { from: "D10", to: "D09", fromLabel: "kernel host 运行时（assets/kernel_host/runner.js）", toLabel: "kernels/host/src/runner.ts 协议宿主", label: "宿主加载插件入口并提供 JSON-RPC 通道" },
    { from: "D09", to: "D03", fromLabel: "JSON-RPC 事件、工具与模型调用", toLabel: "PluginKernel 会话（lib/kernel/plugins/plugin_kernel.dart）", label: "会话事件与工具请求回传内核适配器" },
    { from: "D03", to: "D02", fromLabel: "PluginKernel 注册为 AgentKernel / PluginClaudeTransport（lib/kernel/plugins/plugin_claude_transport.dart）", toLabel: "ChatSession 内核选项（lib/chat/chat_session.dart）", label: "插件内核出现在对话内核选择器中" },
    { from: "D02", to: "D03", fromLabel: "用户发送 KernelTurn", toLabel: "PluginKernel.send（lib/kernel/plugins/plugin_kernel.dart）", label: "会话请求经 JSON-RPC 宿主代理执行" }
  ]
});
