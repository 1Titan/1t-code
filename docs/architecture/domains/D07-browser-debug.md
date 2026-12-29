# D07 浏览器与调试（browser-debug）

> 层级：logic ｜ 归属目录：`lib/browser`、`lib/debug`、`lib/diagnostics`、`lib/images`、`browser_extension`、`packages/bao_websearch` ｜ 规模：88 个文件（67 个 lib Dart + 9 个扩展文件 + 12 个搜索包文件），约 35,718 行 ｜ 数据：`docs/architecture/data/D07-browser-debug.js`

## 1. 概述与职责

D07 是 1t-code 面向「外部浏览器、调试器与可观测性」的逻辑层：一方面通过用户本机浏览器里的 1t-code 扩展（`browser_extension/`）和原生消息宿主接入用户自己的浏览器，把共享标签页经 Chrome DevTools Protocol（CDP）开放给 Agent 做网页自动化与调试；另一方面承载从 VS Code 移植的 DAP 调试子系统（`lib/debug`）、运行期诊断与崩溃报告（`lib/diagnostics`）、图片生成工具（`lib/images`）以及无搜索 API 的多引擎网页搜索包（`packages/bao_websearch`）。

核心职责：

1. 以 `BrowserBridge` 监听本机回环 socket，接受 native messaging host 转发的扩展消息，维护多浏览器连接与共享标签页（`1t-code` 标签组）并转发 CDP 请求与事件。
2. 以 `BrowserTools` 向 Agent 注册 `mcp__baocode__browser_*` 工具族：标签页与导航、页面快照/截图/点击/输入、Console/Network/Performance 等 DevTools 能力、Elements/Application 检查、Sources 断点调试、请求拦截、用户操作录制与历史查询。
3. 提供通用 DAP 调试器：`DebugService` 管理启动配置、会话树、焦点、监视表达式与断点；`DebugAdapter`/`DebugSession` 负责协议收发与状态机；UI 层渲染 Run and Debug 视图与 Debug Console。
4. 收集慢帧、输入延迟、按键卡顿、崩溃报告与诊断包，脱敏打包后上传，支撑故障定位。
5. 提供 `generate_image` 图片生成工具与图片压缩/选择步骤，并提供多引擎联邦搜索及 Anthropic `web_search` 兜底实现。

## 2. 范围（目录/文件/包清单）

| 目录/文件 | 说明 |
| --- | --- |
| `lib/browser/` | 浏览器桥与工具集（19 个 Dart 文件）：`browser_bridge.dart`、`browser_tools.dart` 及其 part 文件 `browser_actions.dart`、`browser_page.dart`、`browser_debug_tools.dart`、`browser_records.dart`、`browser_inspect.dart`、`browser_intercept.dart`、`browser_sources.dart`、`browser_watch.dart`、`browser_history.dart`，以及 `browser_analysis.dart`、`source_map.dart`、`browser_steps.dart`、`browser_keys.dart`、`browser_welcome.dart`、`extension_store.dart`、`windows_local_app_data.dart`、`windows_local_app_data_ffi.dart` |
| `lib/debug/` | DAP 调试子系统（34 个 Dart 文件），分 `lib/debug/base/`、`lib/debug/common/`、`lib/debug/service/`、`lib/debug/session/`、`lib/debug/ui/` 五层 |
| `lib/diagnostics/` | 运行期诊断（10 个 Dart 文件）：`frame_watch.dart`、`input_lag.dart`、`key_watch.dart`、`app_event_watch.dart`、`hang_watch.dart`、`exit_watch.dart`、`jank_sample.dart`、`crash_reports.dart`、`diagnostics_bundle.dart`、`diagnostics_upload.dart` |
| `lib/images/` | 图片生成（4 个 Dart 文件）：`image_tools.dart`、`image_steps.dart`、`image_picks.dart`、`jpeg_images.dart` |
| `browser_extension/` | MV3 浏览器扩展（9 个文件）：`manifest.json`、`background.js`、`browser_extension/_locales/zh_CN/messages.json`、`browser_extension/icons/icon-128.png` |
| `packages/bao_websearch/` | 网页搜索 Dart 包（12 个文件）：`packages/bao_websearch/lib/bao_websearch.dart`、`packages/bao_websearch/lib/src/engine.dart`、`packages/bao_websearch/lib/src/federation.dart`、`packages/bao_websearch/lib/src/anthropic.dart`、`packages/bao_websearch/lib/src/catalog.dart`、`packages/bao_websearch/lib/src/native_support.dart`、`packages/bao_websearch/tool/live_search.dart`、`packages/bao_websearch/pubspec.yaml`、`packages/bao_websearch/NOTICE.md` |
| `windows/BrowserBridge/host.cpp`、`macos/BrowserBridge/host.c` | 原生消息宿主（归 D10 构建/原生宿主），把扩展的 native messaging 连接转为本机 socket 交给 `BrowserBridge` |

## 3. 关键文件

以下列表与 `docs/architecture/data/D07-browser-debug.js` 的 `keyFiles` 完全一致：

- `lib/browser/browser_bridge.dart` — BrowserBridge：本机回环 socket、native messaging host 安装、BrowserConnection/BrowserTab 与 CDP 请求转发
- `lib/browser/browser_tools.dart` — BrowserTools：注册/注销 mcp__baocode__browser_* 工具箱并聚合各 part 工具文件
- `lib/browser/browser_page.dart` — 注入页面的 __bao 助手：元素编号、按文本查找与页面动作前后状态对比
- `lib/browser/browser_debug_tools.dart` — browser_console / network / request / performance / emulate / coverage / memory 等 DevTools 工具
- `lib/browser/browser_records.dart` — BrowserRecords：从首次使用起持续保留共享标签页的 console、网络、对话框与下载记录
- `lib/browser/browser_intercept.dart` — 基于 Fetch 域的请求拦截规则：阻断、本地应答、改写请求/响应或延迟
- `lib/browser/source_map.dart` — Source Map v3（含 index map）解析与行列映射
- `browser_extension/background.js` — MV3 service worker：维护 1t-code 标签组，透传 cdp / call / subscribe / configure 与事件
- `browser_extension/manifest.json` — 扩展清单 MV3：nativeMessaging、debugger、tabs、tabGroups 等权限与固定扩展 id
- `packages/bao_websearch/lib/bao_websearch.dart` — 网页搜索包入口：导出联邦搜索与 Anthropic web_search 适配
- `packages/bao_websearch/lib/src/federation.dart` — WebSearch：并发查询多引擎并按倒数排名融合（RRF）合并结果
- `lib/debug/service/debug_service.dart` — DebugService：启动/重启/停止调试会话、配置解析、焦点、监视表达式与断点分发
- `lib/debug/session/debug_adapter.dart` — DebugAdapter：带序号与回调的 DAP 请求/响应/事件/反向请求收发
- `lib/debug/ui/debug_view.dart` — Run and Debug 侧栏视图（配置、变量、监视、调用栈、断点）与 Debug Console 面板
- `lib/diagnostics/diagnostics_bundle.dart` — DiagnosticsBundle：打包日志与崩溃报告、路径与敏感信息脱敏

其他重要文件：`lib/browser/browser_actions.dart`、`lib/browser/browser_inspect.dart`、`lib/browser/browser_sources.dart`、`lib/browser/browser_watch.dart`、`lib/browser/browser_history.dart`、`lib/browser/extension_store.dart`、`lib/debug/common/debug_model.dart`、`lib/debug/common/variable_resolver.dart`、`lib/debug/service/debug_configuration_manager.dart`、`lib/debug/session/debug_session.dart`、`lib/debug/ui/debug_console_view.dart`、`lib/diagnostics/crash_reports.dart`、`lib/diagnostics/frame_watch.dart`、`lib/diagnostics/diagnostics_upload.dart`、`lib/images/image_tools.dart`、`packages/bao_websearch/lib/src/engine.dart`、`packages/bao_websearch/lib/src/anthropic.dart`。

## 4. 核心组件与数据流

**浏览器桥与扩展（BrowserBridge / browser_extension）**
`background.js` 作为 MV3 service worker 只做两件事：守住 `1t-code` 标签组的边界（哪些标签页被共享、工具栏按钮开关、跟随 opener），以及把 1t-code 的请求原样透传给 `chrome.debugger` / `chrome.tabs`。它经 `nativeMessaging` 连接宿主名 `dev.baocode.browser` 的原生宿主（`windows/BrowserBridge/host.cpp`、`macos/BrowserBridge/host.c`），宿主再连到 `BrowserBridge` 监听的本机回环 socket。消息为 4 字节小端长度 + JSON；协议含 `BRIDGE` 版本号（当前 1）与 `CAPABILITIES = ['cdp.session','call','subscribe','configure']`，两端版本不一致时拒绝使用（见 `lib/browser/extension_store.dart` 与 `browser_bridge.dart` 的 `mismatched`）。

**浏览器工具集（BrowserTools 与各 part 文件）**
`browser_tools.dart` 通过 `BrowserTools.start()` 在 `lib/workbench.dart` 启动，按 `BrowserBridge.used` 与设置项 `browser.enabled` 动态注册/注销工具到 `lib/kernel/claude_code/claude_sdk_tools.dart`。所有带 `tabId` 的工具统一注入 `browser` 与 `description` 参数，并在执行前 `_watchTab` 开启记录。工具族包括：

- 标签与导航：`browser_tabs`、`browser_open`、`browser_navigate`、`browser_evaluate`、`browser_close`（`browser_tools.dart`）。
- 页面动作：`browser_snapshot`、`browser_screenshot`、`browser_click`、`browser_type`、`browser_press`、`browser_scroll`、`browser_act`（`browser_actions.dart`，经 `browser_page.dart` 注入的 `window.__bao` 助手定位元素并对比动作前后状态）。
- DevTools：`browser_console`、`browser_network`、`browser_request`、`browser_performance`、`browser_emulate`、`browser_coverage`、`browser_memory`（`browser_debug_tools.dart` + `browser_records.dart` + `browser_analysis.dart`）。
- Elements/Application：`browser_inspect`、`browser_storage`、`browser_dialog`（`browser_inspect.dart`）。
- Sources：`browser_sources`、`browser_breakpoints`、`browser_debugger`（`browser_sources.dart` + `source_map.dart`）。
- 拦截与录制：`browser_intercept`（`browser_intercept.dart`，Fetch 域规则）、`browser_watch`（`browser_watch.dart`，录制用户点击/输入/跳转与页面错误）、`browser_history`（`browser_history.dart`，按日 JSON 落盘，由 `BrowserTools.start()` 中的 `BrowserHistory.instance.start()` 启动）。

截图与导出图片经 `lib/images/jpeg_images.dart` 压缩为 JPEG 后回传模型，减少上下文消耗；历史与记录写入 `lib/platform/data_dir.dart` 定位的数据目录。

**DAP 调试子系统（lib/debug）**
数据流：`DebugService`（`lib/debug/service/debug_service.dart`）读取 `DebugConfigurationManager`（`lib/debug/service/debug_configuration_manager.dart`，解析工作区的 launch.json、compound 与扩展 provider）→ 经 `variable_resolver.dart` 替换 `${…}` 变量 → 由 `Debugger`/`DebugTypeRegistry` 找到调试类型并创建适配器 → `DebugAdapter`（`lib/debug/session/debug_adapter.dart`）通过 `DebugAdapterTransport` 发送带序号的 DAP 请求 → `DebugSession`（`lib/debug/session/debug_session.dart`）维护线程、调用栈、作用域、变量、断点与输出 → 结果汇总到 `debug_model.dart` 的会话模型并通知 `lib/debug/ui/` 各视图。`lib/debug/base/event.dart` 提供 `Emitter`、`DisposableStore`、`RunOnceScheduler`、`SequentialQueue` 等 VS Code 基础原语；`debug_host.dart` 把 IDE 的工作区、设置、编辑器、任务、通知等依赖收敛为一个宿主接口，由 D04 的 `lib/ide/ide_debug_host.dart` 与 `lib/ide/services/debug_view.dart` 提供并嵌入 IDE 工作台。

**诊断与崩溃报告（lib/diagnostics）**
`FrameWatch`、`InputLag`、`KeyWatch`、`AppEventWatch` 以 `WidgetsBindingObserver` 监听帧、输入与前台状态，把超过阈值的慢事件写入 `lib/platform/event_log.dart`；`crash_reports.dart` 读取系统崩溃/挂起报告并脱敏；`diagnostics_bundle.dart` 把日志目录与崩溃报告打包并 `redactHome`；`diagnostics_upload.dart` 上传并返回报告编号（如 D7F3K2QX）。`jank_sample.dart`/`hang_watch.dart`/`exit_watch.dart` 负责平台侧采样与退出信号记录，在 `lib/main.dart` 启动时装配。

**图片生成（lib/images）与网页搜索（packages/bao_websearch）**
`ImageTools.start()` 在 `lib/workbench.dart` 注册 `generate_image` 工具，调用 `lib/models/image_api.dart` 的模型图像接口并落盘（D02/D08）；`image_steps.dart` 渲染对话中的图片步骤，`image_picks.dart` 让用户挑选上游模型，`jpeg_images.dart` 把不透明 PNG 转 JPEG。`bao_websearch` 通过 `catalog.dart` 列出通用/代码/论文引擎，`engine.dart` 解析 HTML/JSON 搜索结果，`federation.dart` 并发抓取并做 RRF 合并；被 `lib/models/proxy/model_proxy.dart`、`packages/bao_agent/lib/src/tools/web_tools.dart` 使用，`anthropic.dart` 为不支持服务端 `web_search` 的 API 提供兜底。

## 5. 依赖关系

**D07 依赖：**

- D02（对话与模型）：`browser_tools.dart` 引用 `lib/chat/chat_models.dart` 的 `ToolKind`、`lib/chat/widgets/content_image.dart` 的 `imagePixelSize`；`lib/images/image_tools.dart` 依赖模型与图像 API；`bao_websearch` 被模型代理调用。
- D03（内核与协作）：工具统一注册到 `lib/kernel/claude_code/claude_sdk_tools.dart`（`ClaudeSdkTools` 的 `register` / `unregister` / `instruct`），`lib/images/image_tools.dart` 使用 `lib/kernel/kernel_types.dart`。
- D04（IDE 与编辑器）：`browser_tools.dart` 使用 `lib/ide/file_service.dart` 的文件存在性校验；`lib/debug` 的 UI 与宿主由 `lib/ide/ide_debug_host.dart`、`lib/ide/services/debug_view.dart` 装配进 IDE 工作台。
- D08（平台与数据）：`browser_bridge.dart`、`browser_tools.dart`、`browser_history.dart` 使用 `lib/platform/data_dir.dart` 与 `lib/platform/event_log.dart`；诊断模块依赖平台日志与设置。
- D09（引擎与内核宿主）：`bao_websearch` 被 `packages/bao_agent/lib/src/tools/web_tools.dart` 使用。

**被依赖（据固定依赖表）：** D01、D02、D03、D04、D09、D10。其中 D10 负责构建原生消息宿主（`windows/BrowserBridge/host.cpp`、`macos/BrowserBridge/host.c`）与打包扩展；D01 在 `lib/main.dart`、`lib/workbench.dart` 启动 `BrowserBridge`/`ImageTools` 并展示诊断对话框与浏览器设置页。

> 说明：实现上 `browser_tools.dart` 还直接 import `lib/remote/port_forwards.dart` 等远程模块（D06）以支持经 SSH 隧道访问浏览器，属于代码级复用细节；固定依赖表登记的 D07 依赖为 `D02、D03、D04、D08、D09`，数据文件 `dependencies` 严格与注册表一致。

## 6. 扩展点与风险/已知环

**扩展点**

- 扩展协议：`background.js` 的 `CAPABILITIES` 与 `BRIDGE` 版本为增量扩展点，新方法只需在 `CAPABILITIES` 声明；`background.js` 刻意保持轻薄，页面内能力均放在 `lib/browser/` 经 CDP 实现。
- 浏览器工具：`BrowserTools._all` 汇总 `_tools`、`_actionTools`、`_debugTools`、`_inspectTools`、`_sourceTools`、`_interceptTool`、`_watchTool`、`_historyTool`，新增工具按 part 文件追加即可并自动获得 `tabId`/`browser`/`description` 注入。
- 调试器：`DebugTypeRegistry` 与扩展的 `contributes.debuggers` / `contributes.breakpoints` 允许扩展注册调试类型、断点语言与适配器工厂；`DebugConfigurationProvider` 支持 initial/dynamic/resolve 钩子。
- 诊断：`DiagnosticsUploader.platform()` 可替换上传地址；`JankSampler` 按平台提供采样器。
- 搜索：`catalog.dart` 的引擎目录与 `SearchEngine`（`HtmlEngine`/`JsonEngine`）可增删搜索源。

**风险与已知问题**

- 扩展与宿主三端（`background.js` ↔ native host ↔ `BrowserBridge`）协议版本必须一致，扩展版本过旧会触发 `mismatched` 而不可用；`extension_store.dart` 在 1t-code 未发布自有扩展商店时回退到仓库目录/固定扩展 id 页面。
- 共享标签页录制（`browser_watch`）与详细历史模式属于高敏数据，代码中明确不记录密码，但仍需用户明确开启并注意本地落盘文件。
- `lib/debug` 为 VS Code 上游移植，文件体量大（34 文件、约 1.5 万行），且 `lib/debug` 与 D04 存在双向耦合（debug 引用 ide 组件，ide 装配 debug 服务），构成 D04↔D07 环的一部分。
- 浏览器工具依赖 `lib/browser/windows_local_app_data_ffi.dart` 在 Windows 上读取浏览器 profile 路径，平台差异集中在少数文件中。
- 诊断脱敏（`redactCrashReport`、`redactHome`）为尽力而为的文本替换，上传前仍需用户知情。

## 7. 交互流程

- **F07 浏览器扩展桥与网页自动化**：Agent 经 D03 发起工具调用 `browser_*` → D07 `BrowserTools` 解析 `tabId` 并调用 `BrowserBridge` 本机 socket → D10 构建的原生消息宿主（`windows/BrowserBridge/host.cpp`、`macos/BrowserBridge/host.c`）转发 → D07 `browser_extension/background.js` 经 `chrome.debugger` 执行 CDP → 结果回到工具并截图/记录经 D08 数据目录落盘（`BrowserRecords`、`BrowserHistory`、`jpeg_images.dart`）。
- **F02 Agent 对话回合与工具调用（D07 分支）**：模型请求 `web_search` 时，若上游不支持服务端工具，由 D09 `bao_agent` 经 `packages/bao_websearch` 的 `WebSearch` 联邦检索结果并回填对话。
- **调试会话（关联 D04）**：用户在 D04 IDE 的 Run and Debug 视图选择配置并启动 → D07 `DebugService` 解析 `launch.json`、创建适配器 → `DebugAdapter`/`DebugSession` 与调试适配器交换 DAP → `lib/debug/ui/` 视图与 `lib/ide/debug_editor_glue.dart` 展示断点、变量与内联值。
- **诊断上报**：应用发生慢帧/输入延迟/崩溃 → `lib/diagnostics/` 写入 `event_log` 或读取系统崩溃报告 → 用户在诊断对话框触发上传 → `diagnostics_bundle.dart` 打包脱敏 → `diagnostics_upload.dart` 上传并返回报告编号。
