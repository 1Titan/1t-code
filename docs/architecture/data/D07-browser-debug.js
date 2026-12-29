window.ARCH_DOMAINS = window.ARCH_DOMAINS || [];
window.ARCH_DOMAINS.push({
  id: "D07",
  slug: "D07-browser-debug",
  name: "浏览器与调试",
  layer: "logic",
  summary: "通过用户本机浏览器扩展（browser_extension）与原生消息宿主把共享标签页暴露给 Agent，经 CDP 提供网页自动化、DevTools 诊断、请求拦截、源码调试与用户操作录制；同时承载从 VS Code 移植的 DAP 调试子系统（lib/debug）、运行时性能与崩溃诊断（lib/diagnostics）、图片生成工具（lib/images）以及无搜索 API 的多引擎网页搜索（bao_websearch）。",
  paths: [
    "lib/browser",
    "lib/debug",
    "lib/diagnostics",
    "lib/images",
    "browser_extension",
    "packages/bao_websearch"
  ],
  responsibilities: [
    "通过 BrowserBridge 的本机回环 socket 与 native messaging host 连接用户浏览器中的 1t-code 扩展，管理共享标签页（1t-code 标签组）并转发 DevTools 协议与浏览器 API 调用。",
    "以 mcp__baocode__browser_* 工具族向 Agent 提供页面快照/截图/点击/输入等自动化动作，以及 console、network、performance、DOM 样式、存储、断点、请求拦截与用户操作录制能力。",
    "实现基于 DAP 的通用调试器：DebugService 管理会话/配置/断点/监视表达式，DebugAdapter 与 DebugSession 负责协议收发，UI 层提供 Run and Debug 视图与 Debug Console。",
    "收集运行期慢帧、输入延迟、按键卡顿、崩溃报告与诊断包，脱敏后打包上传，支撑故障排查。",
    "提供 generate_image 图片生成工具与图片压缩/选择步骤，并提供多引擎联邦搜索与 Anthropic web_search 兜底实现。"
  ],
  keyFiles: [
    { path: "lib/browser/browser_bridge.dart", role: "BrowserBridge：本机回环 socket、native messaging host 安装、BrowserConnection/BrowserTab 与 CDP 请求转发" },
    { path: "lib/browser/browser_tools.dart", role: "BrowserTools：注册/注销 mcp__baocode__browser_* 工具箱并聚合各 part 工具文件" },
    { path: "lib/browser/browser_page.dart", role: "注入页面的 __bao 助手：元素编号、按文本查找与页面动作前后状态对比" },
    { path: "lib/browser/browser_debug_tools.dart", role: "browser_console / network / request / performance / emulate / coverage / memory 等 DevTools 工具" },
    { path: "lib/browser/browser_records.dart", role: "BrowserRecords：从首次使用起持续保留共享标签页的 console、网络、对话框与下载记录" },
    { path: "lib/browser/browser_intercept.dart", role: "基于 Fetch 域的请求拦截规则：阻断、本地应答、改写请求/响应或延迟" },
    { path: "lib/browser/source_map.dart", role: "Source Map v3（含 index map）解析与行列映射" },
    { path: "browser_extension/background.js", role: "MV3 service worker：维护 1t-code 标签组，透传 cdp / call / subscribe / configure 与事件" },
    { path: "browser_extension/manifest.json", role: "扩展清单 MV3：nativeMessaging、debugger、tabs、tabGroups 等权限与固定扩展 id" },
    { path: "packages/bao_websearch/lib/bao_websearch.dart", role: "网页搜索包入口：导出联邦搜索与 Anthropic web_search 适配" },
    { path: "packages/bao_websearch/lib/src/federation.dart", role: "WebSearch：并发查询多引擎并按倒数排名融合（RRF）合并结果" },
    { path: "lib/debug/service/debug_service.dart", role: "DebugService：启动/重启/停止调试会话、配置解析、焦点、监视表达式与断点分发" },
    { path: "lib/debug/session/debug_adapter.dart", role: "DebugAdapter：带序号与回调的 DAP 请求/响应/事件/反向请求收发" },
    { path: "lib/debug/ui/debug_view.dart", role: "Run and Debug 侧栏视图（配置、变量、监视、调用栈、断点）与 Debug Console 面板" },
    { path: "lib/diagnostics/diagnostics_bundle.dart", role: "DiagnosticsBundle：打包日志与崩溃报告、路径与敏感信息脱敏" }
  ],
  dependencies: ["D02", "D03", "D04", "D08", "D09"],
  components: [
    { name: "浏览器桥（BrowserBridge）", desc: "监听本机回环 socket，接收 native messaging host（windows/BrowserBridge/host.cpp、macos/BrowserBridge/host.c）转来的扩展消息，管理多浏览器连接与共享标签页。" },
    { name: "浏览器工具集（BrowserTools）", desc: "按设置与连接状态注册 mcp__baocode__browser_* 工具：标签页/导航/求值、页面动作、DevTools、Elements/Application 检查、Sources 调试、请求拦截、用户操作录制与历史查询。" },
    { name: "浏览器扩展（browser_extension）", desc: "MV3 background.js 保持对 1t-code 标签组的边界控制，按 BRIDGE/CAPABILITIES 协议转发 CDP 会话与浏览器 API 调用。" },
    { name: "DAP 调试子系统（lib/debug）", desc: "源自 VS Code 的调试模型：base（Emitter/Disposable）、common（模型/变量解析/REPL/存储）、service（会话管理与配置）、session（DAP 传输与协议会话）、ui（断点/调用栈/变量/控制台等视图）。" },
    { name: "诊断与崩溃报告（lib/diagnostics）", desc: "FrameWatch、InputLag、KeyWatch、AppEventWatch 写入慢事件日志；crash_reports 读取并脱敏系统崩溃报告；diagnostics_upload 打包上传并返回报告编号。" },
    { name: "图片生成（lib/images）", desc: "generate_image 工具调用模型图像 API，保存产物并压缩为 JPEG 回传模型；image_steps/image_picks 渲染图片步骤与模型选择卡片。" },
    { name: "网页搜索（packages/bao_websearch）", desc: "无搜索 API 的多引擎 HTML/JSON 抓取与 RRF 融合，同时为不支持服务端 web_search 的 API 兜底。" }
  ],
  stats: { files: 88, lines: 35718 }
});
