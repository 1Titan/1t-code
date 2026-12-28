# BaoCode v2.0.19 移植侦察总览（overview）

> 只读侦察产物，源仓库 `D:\31702\baocode`（version `2.0.19+52`，见 `pubspec.yaml:21`）。
> 目标：为其 100% 复刻移植到 `D:\31702\1t-code` 提供全貌与风险判断。未经核实的内容明确标注「未核实」。

## 1. 顶层目录清单

| 路径 | 作用 |
| --- | --- |
| `lib/` | 应用 Dart 代码，37 个顶层子目录 + `main.dart`、`workbench.dart`，共 1120 个 `.dart`（与任务描述一致），580,923 行（含 `l10n` 生成文件与大量本地化字符串） |
| `packages/` | 12 个本地 workspace 包（见 §1.1） |
| `kernels/` | Bun 插件宿主运行时 + 内核插件（TS），见 §1.2 |
| `assets/` | 声明资源，见 §2.3 |
| `browser_extension/` | Chrome MV3 原生消息扩展（`manifest.json`，`nativeMessaging`/`debugger` 权限，v0.2.2，Chrome ≥125） |
| `site/`、`site-redesign/`、`site-worker/` | 官网 baocode.dev 静态站源码（13MB / 4.9MB / Cloudflare Worker `index.js`）；另有 `wrangler.jsonc` |
| `windows/`、`linux/`、`macos/` | 原生平台 runner 与辅助模块，见 §5 |
| `web/` | Flutter Web 壳（`index.html`/`manifest.json`）；pubspec 中多处 `kIsWeb` 分支 |
| `tool/` | 构建/打包/发布/资源生成脚本（`build_windows.dart`、`build_macos.dart`、`package_linux_deb.sh`、`build_remote_server.dart`、`bundle_kernel_host.dart`、`baocode.iss` 等 ~60 项） |
| `test/` | 726 个 `*_test.dart`，7246 个 `test`/`testWidgets` 用例，324,507 行，见 §6 |
| `docs/` | 14 篇设计文档（`workbench-architecture.md`、`stash.md`、`ssh-remote.md`、`mobile-link.md`、`auto-update.md`、`release.md`、`windows.md`、`extensions.md`、`markdown-preview-goal.md` 等） |
| `release-notes/` | 按版本的中英文更新日志 `x.y.z.{en,zh}.md`（自 1.0.0 起至 2.x） |
| `contributors/`、`CONTRIBUTORS.md`、`docs/contributor-scoring.md` | 贡献者排行与评分机制 |
| `l10n.yaml` | `flutter gen-l10n`：`arb-dir: lib/l10n`，模板 `app_en.arb`，输出 `AppLocalizations` |
| `dart_test.yaml` | 6 个 skip 标签：`e2e`、`lsp-smoke`、`exthost`、`ssh-e2e`、`remote-plugin-e2e`、`wsl-e2e`（需 `--run-skipped -t <tag>`） |
| `analysis_options.yaml` | `package:flutter_lints/flutter.yaml`，排除 `build/ macos/ web/ windows/ linux/` |
| `devtools_options.yaml` | Flutter DevTools 配置（未展开） |
| `.github/` | 12 个 workflow（`release.yml`、`checks.yml`、`mobile.yml`、`bao_iroh.yml`、`bash-exe.yml`、`remote.yml`、`plugins.yml`、`extension.yml`、`pr_gate.yml` 等）+ `scripts/pr_gate.js` + 3 个 action |
| `CLAUDE.md` | 仅 3 行：用用户语言回复；改代码后只跑相关测试 |
| `CONTRIBUTING.md` | PR 规则：先开 issue 获 `accepted`、单 PR ≤400 行、`type(scope): summary`、UI 用自有组件而非原生 Material/Cupertino、许可说明 |
| `README*.md` | 5 种语言（en/zh/ja/fr/es）；功能与「从源码构建」指令来源 |

### 1.1 packages/ 12 个本地 workspace 包

| 包 | Dart 文件/行数 | 作用 | 许可证文件 |
| --- | --- | --- | --- |
| `bao_agent` | 100 / 40,261 | 内置智能体：settings、CLAUDE.md、skills、subagents、commands、hooks、plugins、MCP | 无独立 LICENSE（未核实） |
| `bao_editor` | 266 / 120,934 | Monaco v0.57.0 移植到 Flutter（编辑器/语法高亮/VS Code 主题/TextMate，Oniguruma C 编译） | MIT |
| `bao_xterm` | 134 / 50,070 | xterm.js 的 Dart 移植 | MIT |
| `bao_pty` + `bao_conpty` | 7 / 799 + 4 / 1,278 | 伪终端：forkpty（POSIX）/ ConPTY（Windows，`dart:ffi`） | MIT |
| `bao_remote` | 103 / 41,539 | SSH 远程端（含 `bin/`、`tool/`） | 无独立 LICENSE（未核实） |
| `bao_link` + `bao_iroh` | 19 / 6,307 + 5 / 1,241 | 手机互联/端到端加密：iroh（Rust 经 native assets hook 编译） | iroh 有 MIT；link 无 |
| `bao_markdown` | 22 / 13,781 | 所见即所得 Markdown 编辑器 | 无独立 LICENSE（未核实） |
| `bao_websearch` | 10 / 1,706 | 无搜索 API 的网页搜索 | 有 `NOTICE.md`，无 LICENSE（未核实） |
| `bao_sampler` | 4 / 306 | 性能采样器（Windows/Linux，C hook） | 无 |
| `bao_screen` | 12 / 4,487 | 屏幕采集/远程桌面（带 android/ios/linux/macos/windows 等 flutter 平台目录） | 无 |

### 1.2 kernels/（Bun/TS，`kernels/README.md`）

- `kernels/package.json`：npm workspaces = `sdk`、`acp`、`host`、`plugins/*`，`bun test`，GPL-3.0-only。
- `sdk/`（`@baocode/kernel-sdk`）：类型、`defineKernel`、`createSessionEmitter`、MCP loopback 等，零外部依赖。
- `acp/`（`@baocode/kernel-acp`）：stdio JSON-RPC 2.0 `AcpClient`/`createAcpKernel`。
- `host/`（`@baocode/kernel-host`）：Bun stdio JSON-RPC 2.0 runner，由 BaoCode 启动。
- `plugins/`：官方插件 `plugins/codex`、`plugins/antigravity`。
- `catalog.json`：官方插件目录，当前仅 `codex`、`antigravity` 两项（含 `cli.binary`、`installCommand`、能力声明、协议 `codex-app-server`）。
- 测试：26 个 `*.test.ts`，314 个 `(it|test)(`。
- tsconfig：`tsconfig.base.json`、`tsconfig.json` 及各包 `tsconfig.json`。
- 运行时打包：`assets/kernel_host/{acp.js,runner.js,sdk.js,bundled.tar.gz,catalog.json,VERSION}`（473KB）；`tool/bundle_kernel_host.dart:12` 固定 Bun `1.4.2` 与 `BunRuntime.pinnedVersion` 一致。**运行不需要系统 Node/Bun**，内置 `bundled.tar.gz` 提供 Bun 运行时（未核实是否可直接跨平台使用）。

## 2. pubspec.yaml 依赖与配置

### 2.1 环境与版本
- `name: baocode`，`publish_to: 'none'`，`version: 2.0.19+52`。
- `environment: sdk: ^3.13.4`；`pubspec.lock` 记录 `dart: >=3.13.4 <4.0.0`、`flutter: >=3.44.0`。
- `workspace:` 列出全部 12 个 `packages/*`；根 `dependencies` 以 `path:` 引入其中 10 个（`bao_agent, bao_editor, bao_link, bao_pty, bao_remote, bao_sampler, bao_screen, bao_websearch, bao_xterm, bao_markdown`；另 2 个 `bao_conpty`/`bao_iroh` 仅作为传递依赖）。

### 2.2 dependencies（除本地包）
`bonsoir ^7.1.5`（局域网发现）、`clock ^1.1.2`、`crypto ^3.0.6`、`csslib ^1.0.2`、`flutter`、`flutter_localizations`、`flutter_math_fork ^0.7.4`、`flutter_svg ^2.3.0`、`html ^0.15.0`、`intl any`、`markdown ^7.4.0`、`mermaid_core 0.3.0`、`mermaid_flutter 0.3.0`、`path ^1.9.1`、`pinenacl ^0.6.0`、`qr ^4.0.0`、`quill_native_bridge ^11.0.0`、`super_sliver_list ^0.4.1`、`xml ^7.0.1`、`image ^4.13.1`。
dev：`flutter_test`、`flutter_lints ^6.0.0`、`vector_graphics_compiler ^1.3.0`、`vm_service ^15.0.0`。
传递/锁文件含 `hooks`、`code_assets`、`native_toolchain_c`、`native_toolchain_rust`、`ffi` 等（`pubspec.lock:132,212,320,496,504`）。

### 2.3 flutter 配置
- `generate: true`（gen-l10n）；字体 family `codicon` → `assets/codicons/codicon.ttf`；`uses-material-design: true`。
- assets 目录声明：`assets/lsp/`、`assets/material_icons/`（含 `icons/`，2.9MB）、`assets/codicons/LICENSE`、`assets/icons/`、`assets/model_icons/`、`assets/provider_logos/`、`assets/branding/`（应用图标）、`assets/keymaps/`（含 `LICENSES/`）、`assets/sounds/`（884KB）、`assets/emoji/`、`assets/network/`、`assets/welcome/`（首屏演示对话）、`assets/kernel_host/`。`assets/codicons/` 字号从 `assets/codicons/codicon.ttf` 加载。注意 `codicons` 目录由 `assets/codicons/LICENSE` 单文件引入但同目录有字体；`assets/` 下还有未在 pubspec 显式列出的目录见 `ls assets`。

### 2.4 packages 包依赖要点
- `bao_editor`：`hooks ^2.0.2` + `native_toolchain_c ^0.19.2`，hook 编译 Oniguruma（`packages/bao_editor/hook/build.dart`，保留 `native/oniguruma` 源码与 LICENSE.txt）。
- `bao_iroh`：`hooks` + `native_toolchain_rust ^1.0.6`，`rust/rust-toolchain.toml` 固定 Rust `1.97.1`。
- `bao_pty`、`bao_sampler`：`native_toolchain_c`。`bao_conpty`：`dart:ffi` 无 hook。
- `bao_agent`、`bao_remote` 依赖 `bao_websearch`/`bao_conpty` 等；各包自带 `test/`、部分带 `bin/`/`tool/`。

## 3. 功能总清单（基于 README_CN/README + lib 目录）

| 功能 | 依据 | 关键入口（lib 相对路径） |
| --- | --- | --- |
| 界面骨架：Agent 模式/IDE 模式切换 | README | `main.dart`、`workbench.dart`、`workspace/`（`chat_grid.dart`、`window_header/`、`editor_launcher.dart`、`aside_card.dart`） |
| 对话（消息、富文本输入、粘贴/拖拽文件、富文本图片） | README | `chat/`（`chat_screen.dart`、`chat_session.dart`、`composer/`、`widgets/` 63 文件、`panels/`、`review/`、`side_panel/`、`floating/`） |
| 内核/Agent 运行时：Claude Code、Codex、Antigravity、ACP、内置 mock | `kernels/`、`lib/kernel/` | `kernel/kernel_registry.dart`、`kernel/agent_kernel.dart`、`kernel/claude_code/`（最大子目录）、`kernel/codex/`、`kernel/antigravity/`、`kernel/acp/`、`kernel/plugins/` |
| 内置智能体（无 CLI 时） | README | `packages/bao_agent/` |
| 工作台/窗口：多窗口、截图式标题栏、代码命令、`--open` 等 | `lib/window/` | `window/app_windows.dart`、`window/window_host.dart`、`window/code_args.dart`、`platform/app_binding.dart` |
| 会话/项目/线程/草稿/工作区状态 | 功能清单 | `workspace/`（46 文件）、`chat/chat_session.dart`、`chat/chat_history_view.dart`、`platform/data_dir.dart` |
| 会话搜索 | README/目录 | `search/search_palette.dart`、`search/conversation_search.dart`、`search/claude_conversation_search.dart` |
| 远程 SSH / 主机 / WSL / 端口转发 / 远程服务端 | README、`docs/ssh-remote.md` | `remote/`（31 文件：`ssh_host.dart`、`project_host.dart`、`port_forwards.dart`、`remote_session_store.dart`）、`packages/bao_remote/`、`tool/build_remote_server.dart` |
| 手机互联（扫码配对、端到端加密、同屏） | README、`docs/mobile-link.md` | `link/`（`link_host.dart`、`qr_view.dart`、`workspace_bridge.dart`、`screen_host_service.dart`）、`packages/bao_link`、`packages/bao_iroh` |
| 浏览器控制与扩展 | README | `browser/`（19 文件：`browser_bridge.dart`、`browser_tools.dart`、`browser_debug_tools.dart`）、`browser_extension/`、`windows/linux/macos/BrowserBridge/`、`packages/bao_websearch` |
| 模型与本地代理（协议适配、供应商、密钥、OAuth、账户额度） | README | `models/`（62 文件：`models.dart`、`proxy/model_proxy.dart`、`proxy/translate/`、`claude_resets.dart`、`magpie.dart`、`auxiliary_model_menu.dart`、`models/codex/`、`models/antigravity/`） |
| 用量与计费（token/缓存/价格/峰谷/配额） | README | `usage/`（27 文件：`usage_ledger.dart`、`usage_prices.dart`、`ui/usage_dashboard.dart`、`usage_quota.dart`） |
| Stash（跨应用灵感/待办、OCR、AI、编辑器、Git 集成） | README、`docs/stash.md` | `stash/`（26 文件：`stash_controller.dart`、`stash_host.dart`、`stash_editor.dart`、`stash_ocr` 平台侧）、`windows/runner/stash_*.cpp`、`macos/Runner/StashPanel.swift` |
| 自定义：插件、MCP、Skill、子代理、规则、命令、Hooks | README | `customize/`（18 文件：`customization_store.dart`、`customize_view.dart`、`mcp_probe.dart`、`agent_plugins_pane.dart`） |
| 扩展市场（Open VSX / .vsix、主题扩展） | `docs/extensions.md` | `extensions/`（23 文件：`gallery/`、`vsix/`、`adapters/`、`theme_extensions.dart`） |
| Bots（手机侧拟人聊天） | 目录 | `bots/`（14 文件：`bot.dart`、`bots.dart`、`bot_pacer.dart`、`bot_life.dart`） |
| Orchestrator / Swarm（会话编排、看板、Swarm 模型） | `lib/orchestrator`、`lib/swarm` | `orchestrator/`（13 文件：`orchestrator_runtime.dart`、`orchestrator_board.dart`、`orchestrator_tools.dart`、`ui/`）、`swarm/swarm_model.dart` |
| IDE：编辑器、文件树、标签、搜索、Git、终端、LSP、调试、Markdown 预览、颜色主题 | README、`docs/workbench-architecture.md` | `ide/`（300 文件：`ide_workbench.dart`、`ide_workspace.dart`、`ide_editor.dart`、`git/`、`lsp/`、`lsp_ui/`、`terminal/`、`search/`、`workbench/`、`services/`、`extensions/`、`markdown/`）、`packages/bao_editor`、`packages/bao_xterm`、`packages/bao_markdown`、`packages/bao_pty` |
| Git 托管（GitHub/GitLab 账户、Stash 关联） | 目录 | `forge/`（7 文件：`forge_accounts.dart`、`forge_api.dart`、`forge_view.dart`） |
| 通知与注意力（系统通知、铃铛、声音、托盘/菜单栏常驻） | README | `notifications/`（6 文件）、`sidebar/sidebar_attention.dart`、`workspace/` 相关 |
| 自动更新（后台/手动/关闭、签名校验） | README、`docs/auto-update.md` | `update/`（11 文件：`update_controller.dart`、`update_service.dart`、`update_signature.dart`、`installer_io.dart`） |
| 设置（JSONC 设置/同步/导入导出、数据目录、语言、网络代理） | 目录 | `settings/`（40 文件：`settings_dialog.dart`、`jsonc_file.dart`、`user_settings.dart`、`pages/`）、`network/`（8 文件：`network_proxy.dart`） |
| 快捷键（VS Code/IntelliJ/Sublime/Atom 键位、导入、when 表达式） | README | `keybindings/`（13 文件：`keymap.dart`、`keybinding_service.dart`、`vscode_import.dart`、`when_expression.dart`）、`assets/keymaps/` |
| 多语言（en/zh/vi） | `l10n.yaml` | `l10n/`（`app_en.arb` 条目数 8036，含元数据；`app_zh.arb` 4434、`app_vi.arb` 4428）、`l10n.dart`、`command_titles.dart` |
| 主题（VS Code 主题、文件图标、codicon、字体、文本缩放） | README | `theme/`（24 文件：`app_theme.dart`、`theme_service*.dart`、`codicons.dart`、`file_icon_theme.dart`、`material_file_icons.dart`） |
| 项目图标 / 表情 | 目录 | `icons/`（17 文件：`icon_library.dart`、`project_icon.dart`、`emoji_sheet.dart`）、`assets/emoji/` |
| 图片工具（给智能体的图片读取/生成） | 目录 | `images/`（4 文件：`image_tools.dart`、`image_picks.dart`、`image_steps.dart`）、`models/image_api.dart` |
| 调试与诊断（崩溃上报、卡顿/挂起/事件监控、诊断包、遥测） | 目录 | `diagnostics/`（10 文件）、`debug/`（34 文件，含 `service/`、`session/`、`ui/`）、`telemetry/`（5 文件）、`platform/error_log.dart`、`platform/event_log.dart` |
| 渠道构建/账户登录 | 目录 | `channel/`（14 文件：`channel_gate.dart`、`channel_setup.dart`、`account/`）、`windows/runner/login_window.cpp`、`macos/Runner/LoginWindow.swift`、`linux/runner/login_window.cc` |
| Windows bash 适配 | README | `bash_exe/`（4 文件：`bao_bash.dart`、`bao_bash_view.dart`）、`tool/build_windows.dart` 中的 bash.exe 下载 |
| 引导/提示（首启欢迎、功能提示、开发者工具） | 目录 | `tips/`（6 文件）、`devtools_options.yaml`、`assets/welcome/` |
| 基础组件 | 目录 | `base/`（10 文件：`smooth_scroll.dart`、`quiet_view.dart`、`uri.dart` 等） |

> 合计约 **35 个功能域**（`lib/` 顶层 36 个子目录 + `main.dart`/`workbench.dart`，`grep` 统计 `ls lib | wc -l` 为 38）。

## 4. 应用启动链路（`lib/main.dart`）

1. `main(List<String>)` `lib/main.dart:178`。
2. 在非 Web 下 `resolveDataDirectory()`（`:184`，定义于 `lib/platform/data_dir.dart`）；失败则 `recoverDataDirectory`；随后安装 `ErrorLog`（`:192`）、`EventLog`、`watchExit`。
3. 并发清理残留子进程：`reapClaudeProcesses`（`:202`）、`reapLspProcesses`、`reapPtyProcesses`、`reapKernelPluginProcesses`。
4. `AppBinding.ensureInitialized()`（`:206`）、`MemoryBudget.apply()`、启动 `AppEventWatch/FrameWatch/KeyWatch`（`:209-212`）。
5. 设置编辑器语言包 `MonacoLanguageAssets.defaultPacks`（`:217`）。
6. 读取 `SettingsFiles.instance` 并 `load()`/`watch()`（`:223-228`），读取网络代理 `startNetworkProxy`（`:233`）、Linux 字体、渠道初始化 `_beginChannelSetup`/`_openChannelGate`。
7. 启动 Emoji 缓存、`prepareClaudeOnboarding()`、`AppLocale`（`:246`）。
8. 创建 `KernelPluginManager.current` 并异步 `initialize()`（`:252-258`），迁移旧 Antigravity 供应商/插件；加载 `ResumeAfterReset`。
9. 创建 `Workspace`（`:283`）：偏好、草稿、图标库、欢迎会话、会话/项目加载；配置 `SshHosts`、`UsageLedger`、`CustomizationStore`（`:326`）、Bots、LinkHost（手机）、Stash、账号等。
10. `await workspace.restored`（`:352`）后启动多窗口 `windows.start()`（`:398`）、Stash 面板与快捷键、启动 `WorkbenchThemeService` 与扩展主题/图标主题、`OpenRequests.launchRequest()`/`windows.prepareLaunch`（`:452`）、读取键位同步、各工作区配置。
11. 末端 `runApp(app)`（`:563`）；`BaoCodeApp`（`:993`）根据 `windows.started` 决定每窗口一视图或单窗口 `Workbench`。

`Workbench`（`lib/workbench.dart:210`，`_WorkbenchState` `:310`，`initState` `:745`，`build` `:3360`）是根页面：
- `initState`：键盘事件处理、窗口通道与菜单命令（`WindowControls`）、SSH 密码回调、插件提示处理器、文件拖放；主窗口启动 `BrowserTools.start()`、`ImageTools.start()`、`UsageTools.start()`、`PluginTools.start()`、`SessionTools.register`、`OrchestratorTools.start`、`LocalTools.start`、`PortForwards.instance.watch()`、`OpenRequests.listen`。
- `build` → `_buildContent`（`:3451`）/`_buildWide`（`:3635`）/`_buildNarrow`（`:3750`）：`_buildSidebar`、`_buildHeader`、`_buildPanes`/`_buildGrid`（工作区网格：chat / IDE / stash / customize / plugins，`:5376-5420`）。
- IDE 模式由 `lib/ide/ide_workbench.dart` 的 `IdeWorkbench` 承载，采用「服务 + 注册表 + 贡献 + 界面分块」架构（详见 `docs/workbench-architecture.md`）：`WorkbenchServices`、`ContextKeyService`、`ActionRegistry`、`StatusbarService`、`WorkbenchStorage`、`EditorPaneRegistry`、`QuickAccessRegistry`，每个窗口一个 `WorkbenchScope`。

## 5. 平台 / 原生构建要求

### 5.1 Windows（`windows/`）
- `windows/CMakeLists.txt`：`project(baocode)`，`BINARY_NAME baocode`，`cxx_std_17`，`/W4 /WX /wd4100`，定义 `_DISABLE_CONSTEXPR_MUTEX_CONSTRUCTOR`；子目录 `runner`、`BrowserBridge`、`wer`、`flutter`。
- `windows/runner/CMakeLists.txt` 源文件（`add_executable`）：`main.cpp`、`flutter_window.cpp`、`win32_window.cpp`、`window_channel.cpp`、`caption_areas.cpp`、`attention.cpp`、`clipboard_images.cpp`、`context_menu.cpp`、`crash_report.cpp`、`drag_source.cpp`、`drop_target.cpp`、`hang_watchdog.cpp`、`log_folder.cpp`、`login_window.cpp`、`open_requests.cpp`、`stash_channel.cpp`、`stash_ocr.cpp`、`utils.cpp`、`view_window.cpp`、`app_windows.cpp`；另 `.h`、`resource.h`、`resources/app_icon.ico`、`app_icon_dev.ico`、`runner.exe.manifest`、`Runner.rc`。
- 链接库：`dwmapi ole32 ... runtimeobject wer wtsapi32`，并链接 WebView2 SDK（登录窗口）及 `BrowserBridge`（`host.cpp`，本机消息宿主）、`wer`（`wer_module.cpp`）。
- 安装包：`dart run tool/build_windows.dart` 生成 `BaoCode-<version>-setup.exe`，需 **Inno Setup**（`tool/baocode.iss`），并下载/内置 OpenSSH for Windows、bash.exe（`tool/build_windows.dart:41,94`）。
- 文档 `docs/windows.md`：窗口无系统标题栏由 Flutter 绘制、`baocode/window` 通道、`baocode/drop` 拖放、Win32 细节。

### 5.2 Linux（`linux/`）
- 标准 Flutter Linux runner：`linux/CMakeLists.txt`、`linux/flutter/*`、`linux/runner/{main.cc,my_application.cc,clipboard.cc,login_window.cc}`、`linux/BrowserBridge/CMakeLists.txt`；打包 `tool/package_linux_deb.sh`（Ubuntu 22.04+ 构建 .deb/.tar.gz）。

### 5.3 macOS（`macos/`）
- `macos/Runner/AppDelegate.swift`、`MainFlutterWindow.swift`、`StashPanel.swift`、`LoginWindow.swift`、`Attention.swift`、`FocusWatch.swift`、`HangWatchdog.swift`、`AppWindows.swift`；`FinderExtension/`（FinderSync.swift 等）；`BrowserBridge/build_host.sh` + `host.c`；`packaging/dmg-background.tiff`；`dart run tool/build_macos.dart` 产 dmg/zip。

### 5.4 Native Assets / 工具链
- 需要 **C 编译器**（MSVC / clang / gcc）编译 Oniguruma、forkpty/pty、采样器（`hooks ^2.0.2` + `native_toolchain_c`）。
- 需要 **Rust 工具链 + rustup**（`native_toolchain_rust`，`rust/rust-toolchain.toml` 指定 1.97.1，下载多个 target 或使用 CI 预编译 `build/prebuilt/<target>/`）用于 `bao_iroh`（手机互联核心）；`.github/actions/setup-rust`、`bao-iroh-prebuilt`、`.github/workflows/bao_iroh.yml`。
- `packages/bao_editor/hook/build.dart` 在 Windows 经 `windows_vswhere.dart` 定位 MSVC；`_oniguruma` 源码列表编译；非 Windows 用 `-std=gnu11`。
- Bun 1.4.2 仅构建 `assets/kernel_host/` 时需要（`tool/bundle_kernel_host.dart`），应用运行用打包产物；`kernels/` 测试需 `bun test`（需安装 Bun）。
- `tool/` 下还有 `.mjs`/`.py` 资源生成脚本（Node、Python 视生成步骤需要，未逐一核实）。
- 运行时外部依赖：Antigravity / Claude Code CLI（可选，未安装则走 `bao_agent` 内置智能体）、`git`、`ssh`、`openssh`（Windows 打包）、各路 LSP 服务器（`assets/lsp/`、`lib/ide/lsp/install` 下载安装）。

## 6. 测试规模

- 根项目 `test/`：726 个 `*_test.dart`（`find test -name '*_test.dart' | wc -l`），全部 `.dart` 759 个，324,507 行；`test`/`testWidgets` 用例数 7246。
- 包的测试：`bao_editor` 77 文件 1115 用例、`bao_xterm` 47 文件 1265 用例、`bao_agent` 24 文件 263 用例、`bao_remote` 11 文件 116 用例、`bao_markdown` 7 文件 80 用例、`bao_link` 4 文件 58 用例、`bao_screen` 4 文件 32 用例、`bao_websearch` 3 文件 22 用例、`bao_iroh` 1 文件 17 用例、`bao_pty` 1 文件 17 用例、`bao_conpty` 1 文件 11 用例、`bao_sampler` 0。
- `kernels/`：26 个 `*.test.ts`，314 个用例（`bun test`）。
- `dart_test.yaml` 6 个默认 skip 标签：`e2e`（真实 Claude CLI，花钱）、`lsp-smoke`、`exthost`、`ssh-e2e`、`remote-plugin-e2e`、`wsl-e2e`。README 与 CLAUDE.md 均明确**全量测试很慢，改动后只跑相关子目录**（如 `flutter test test/update`）。
- `.github/workflows/checks.yml` 应跑 `flutter analyze`/相关测试（未逐行核实）。

## 7. 许可证与版权注意事项

- **应用主体：GPL-3.0-only**（`LICENSE` 为 GNU GPL v3 全文；README「许可证」节、CONTRIBUTING「许可」声明）。
- **MIT 包**：`bao_editor`、`bao_xterm`、`bao_pty`、`bao_conpty`、`bao_iroh`（各自 `LICENSE` 为 MIT，Copyright (c) 2026 BaoCode）。CONTRIBUTING：修改文件的贡献按该文件所在部分许可（GPL-3.0-only 或 MIT）。
- `bao_agent`、`bao_link`、`bao_markdown`、`bao_remote`、`bao_sampler`、`bao_screen`、`bao_websearch` 无独立 LICENSE 文件，推测随根 GPL-3.0-only（未核实，`bao_websearch` 另有 `NOTICE.md`）。
- 第三方组件许可随源码：`assets/codicons/LICENSE`、`assets/keymaps/LICENSES/`、VS Code/Monaco 源码（`bao_editor/lib/monaco/LICENSE.txt`、Microsoft 声明）、`assets/material_icons`（Material 图标 Apache-2.0，未核实文件）、Oniguruma `COPYING`。`packages/bao_editor/HANDOFF.md` 要求：移植 Monaco/VS Code 源码必须保留 LICENSE/声明、注明上游 commit、不得提交完整上游树或压缩 JS。
- **目标仓库 1t-code 当前许可**：`AGENTS.md` 载明为 **1Titan Open Source License 1.0**（`LicenseRef-1Titan-1.0`，正文在独立仓库 `1Titan/1titan-open-source-license`），与 GPL-3.0-only 的兼容性需用户/法务判断（见 §8）。
- 品牌：README 声明「BaoCode 是独立项目，与 Anthropic 或 Google 无隶属关系」；代码签名政策 SignPath.io/SignPath Foundation；扩展/移动隐私说明在官网 `site/`。

## 8. 移植到 1t-code 的初步风险与待用户决策

### 风险（按严重度）
1. **GPL-3.0-only 传染性与 1t-code 现有许可冲突**：BaoCode 应用主体及 `kernels/` 为 GPL-3.0-only（仅 5 个编辑器/终端/iroh 包为 MIT），若整体移植进 `1t-code` 必须以 GPL-3.0-only 发布整个衍生作品（或至少对应的 Flutter 应用部分）；而 1t-code 根仓库为 `LicenseRef-1Titan-1.0`，未核实两者兼容。这是**最高优先级决策点**。
2. **规模与工程量**：`lib/` 1120 文件 58 万行 + packages 约 30 万行 + kernels + 原生 Windows/macOS/Linux runner + 726 个测试；`bao_editor`（Monaco 移植）与 `bao_xterm` 自身在源仓库 `HANDOFF.md` 中明确"未 100% 完成/不能宣称完全兼容"。100% 复刻成本极高，建议分期（先内核/对话/工作区，再 IDE、远程、手机、浏览器）。
3. **工具链与 SDK 要求**：需 Dart `^3.13.4` / Flutter `>=3.44.0`（1t-code 根 `pubspec.yaml` 要求 `sdk: ^3.6.0`，`gui/pubspec.yaml` 要求 `sdk: ^3.14.4`，版本需统一并确认本机 Flutter）；需 C 编译器（MSVC/clang + CMake）、Rust 1.97.1 + rustup（iroh）、Bun 1.4.2（仅重新打包 kernel_host 时）、Inno Setup（Windows 安装包）、OpenSSH for Windows 等原生依赖。
4. **第三方依赖与 1t-code「零第三方依赖」约束冲突**：1t-code 根包 `pubspec.yaml` 仅 `test` 一个 dev 依赖且 `AGENTS.md` 硬性规定零第三方运行时依赖；BaoCode 引入 19 个 pub.dev 依赖 + `hooks`/`native_toolchain_*` 构建钩子 + 12 个本地包。现有 `gui/` 已是独立 Flutter 应用（依赖 `material_ui` 和 `one_t_code` 路径包），移植需决定：是否替换/并存 `gui/`，根 `one_t_code` TUI 引擎是否保留。
5. **平台/原生接口不可移植部分**：`windows/runner/*.cpp`（BrowserBridge、stash OCR、hang watchdog、WER、WebView2 登录窗、caption hit-test）、macOS `FinderExtension`/`StashPanel.swift`、`bao_iroh` Rust 及 `bao_screen` 平台工程；`lib/` 中大量 `*_io.dart`/`*_stub.dart` 条件导入与 `kIsWeb` 分支需在 1t-code 的平台/窗口模型上重建。1t-code 当前无 `windows/linux/macos` 桌面 runner（根为 Dart 非 Flutter 包）。
6. **数据目录与既有数据兼容**：BaoCode 默认数据目录为 `%APPDATA%\baocode`（Windows）/`~/Library/Application Support/baocode`（macOS）/`~/.config/baocode`（Linux），可用 `BAOCODE_DATA_DIR` 覆盖，搬迁指针在 `~/.baocode/config-dir.json`（`lib/platform/data_dir.dart:179-212,334`）；而 1t-code `AGENTS.md` 硬性规定用户数据只读写 `~/.1t-code`、项目级 `<cwd>/.1t-code`，并禁止旧路径。移植后若保留 BaoCode 的 `~/.baocode` 会违反 1t-code 规则；若改为 `~/.1t-code` 则需全面替换路径常量、设置/会话/插件/密钥存储格式并处理迁移。
7. **命名/标识**：应用名 `baocode`、可执行名 `baocode`、包名 `baocode`/`one_t_code_gui`、应用 ID（`macos/Runner/Configs/AppInfo.xcconfig` 中的 bundle id 未核实具体值）、Windows `Runner.rc` 产品信息、通道名 `baocode/window`、`baocode/drop`、原生消息宿主 `dev.baocode.browser.json`、环境变量 `BAOCODE_DATA_DIR`/`BAOCODE_NATIVE_EDITOR`/`BAOCODE_EXTHOST_DIR`、JS 包 `@baocode/*`、更新清单/签名 URL 等，都需决策是否改名。
8. **许可证/版权与声明**：移植后必须保留原 GPL/MIT/第三方许可与署名；`site/` 与 README 的品牌素材（logo、截图、Sound 文件授权）是否可复用未核实。
9. **测试可运行性**：根套件 7246 用例 + 包 2979 用例 + kernel 314 用例，全量极慢，且 `e2e`/`exthost`/`ssh-e2e`/`wsl-e2e`/`lsp-smoke` 依赖真实 CLI、Docker、WSL、VS Code server 等外部环境；在 CI/本机（Windows）全量回归可能不可行，需要分层验收策略。
10. **外部生态依赖**：Antigravity/Claude Code CLI、Codex CLI、各模型供应商、Open VSX、GitHub/GitLab API、BaoCode 中继服务（手机互联）、更新服务器等，离线/无账号下不可完整验证。

### 需要用户决策的点
- **许可**：是否接受整个移植产物以 GPL-3.0-only 发布（替换或放弃 `LicenseRef-1Titan-1.0`）？是否只移植 MIT 部分（`bao_editor/bao_xterm/bao_pty/bao_iroh`）？
- **范围/分期**：100% 复刻全功能（含远程、手机、浏览器扩展、Bots、Orchestrator、渠道登录、自动更新、官网）还是先做核心工作台？`site/`、`site-redesign/`、`site-worker/`、`browser_extension/` 是否纳入？
- **与 1t-code 现有代码关系**：是否替换 1t-code 根 `one_t_code` TUI/CLI 引擎与 `lib/src/*`？是否替换/合并 `gui/`（现为独立 Flutter GUI，59 个测试文件）？`docs/`、`AGENTS.md` 规则（零第三方依赖、每模块 README、`~/.1t-code`）是否对移植后的 Flutter 应用继续适用？
- **命名与 ID**：应用名、包名（`one_t_code_gui`/`baocode`）、可执行文件名、bundle ID、通道名、环境变量、`@baocode/*` 内核插件命名空间是否改名？
- **数据目录**：保留 BaoCode 默认 `%APPDATA%\baocode` 并做迁移，还是强制改为 `~/.1t-code`（与现有 1t-code 用户数据合并）？
- **平台优先级**：是否先只支持 Windows（当前开发环境）还是同时保留 macOS/Linux/Web/移动端（`bao_screen` 含 android/ios 工程）？
- **外部服务**：手机互联中继、自动更新服务器、遥测/崩溃上报、扩展市场是否保留/自建/关闭？
- **SDK 升级**：是否升级到 Dart `^3.13.4` + Flutter `>=3.44.0` 并确认本机工具链？是否接受引入 19 个第三方 pub 依赖与 native assets 构建钩子（C/Rust/Bun）。

---
*源仓库版本：BaoCode `2.0.19+52`；本文件由 bc-recon-overview 只读侦察生成，未修改源仓库。*
