# D01 外壳与工作台 UI（D01-shell-ui）

> 所属分层：**presentation**（展示层）　｜　数据文件：`docs/architecture/data/D01-shell-ui.js`　｜　统计口径：77 个 Dart 文件 / 约 123,033 行

## 1) 概述与职责

D01 是 1t-code 的组合根（composition root）与桌面工作台外壳。它一方面在 `lib/main.dart` 中按固定顺序完成启动装配（数据目录、日志与崩溃监控、设置文件、网络代理、主题、快捷键、Workspace、多窗口、插件宿主、Link/Bots、更新与遥测等），另一方面在 `lib/workbench.dart` 及其子目录中实现用户可见的主界面骨架：侧边栏会话/项目导航、对话与 IDE 的布局切换、终端与侧板容器、多窗口管理，以及主题、本地化、快捷键、功能引导、图标等横切 UI 基础设施。

本领域不实现具体业务能力（对话回合、内核、编辑器、终端仿真、远程协议、浏览器自动化、平台数据存储等各自归属 D02–D10），而是负责**装配、布局、路由、呈现与交互外壳**，把各领域能力以页面、面板、对话框和命令的形式挂载进窗口。

主要职责：

- 启动装配与依赖注入：`main()` 初始化数据目录、日志、设置、主题、快捷键同步、Workspace、`AppWindows`、`KernelPluginManager`、`LinkHost`、`Bots`、Stash 等，并用 `BaoCodeApp` 为每个窗口构建 `MaterialApp`。
- 工作台外壳与布局：`Workbench` 维护侧栏宽度/抽屉、聊天网格与多窗格拖拽、IDE/对话布局切换、终端面板、侧板与标题栏等顶层状态。
- 会话与项目导航：`Sidebar` 提供分组、置顶、归档、拖拽、右键菜单与快速入口；`SidebarAttention` 聚合需要用户注意的会话。
- 多窗口：`AppWindows` 与 `WindowHost` 管理 chat/ide/agent/stash 四类窗口的创建、恢复、聚焦、关闭与 `code` 命令参数解析。
- 视觉与交互基础设施：颜色主题服务、Material 颜色快照、字体与 UI 缩放、光学材质；本地化字符串与命令标题；快捷键解析与 `when` 表达式；功能引导、欢迎页、项目图标。

## 2) 范围（目录 / 文件 / 包清单）

| 相对路径 | 文件数（Dart） | 行数（Dart） | 说明 |
|---|---:|---:|---|
| `lib/main.dart` | 1 | 1,401 | 应用入口、`main()` 启动装配、`BaoCodeApp` 窗口根组件与退出生命周期 |
| `lib/workbench.dart` | 1 | 6,801 | 顶层 `Workbench` 工作台外壳、布局与路由、命令面板与快捷键分发 |
| `lib/sidebar/` | 4 | 8,111 | `lib/sidebar/sidebar.dart`（6,142）、`lib/sidebar/sidebar_attention.dart`（1,542）、`lib/sidebar/sidebar_menu.dart`（402）、`lib/sidebar/sidebar_times.dart`（25） |
| `lib/window/` | 5 | 2,848 | `lib/window/app_windows.dart`（1,758）、`lib/window/window_host.dart`（391）、`lib/window/code_args.dart`（352）、`lib/window/window_frame.dart`（182）、`lib/window/window_settings.dart`（165） |
| `lib/theme/` | 24 | 14,735 | `lib/theme/app_theme.dart`、`lib/theme/workbench_theme.dart`、`lib/theme/code_font.dart`、`lib/theme/ui_zoom.dart`、`lib/theme/window_blur.dart`、`lib/theme/theme_surface_style.dart`、`lib/theme/theme_transition.dart`、`lib/theme/icon_registry.dart`、`lib/theme/codicons.dart`、`lib/theme/file_icon_theme.dart`、`lib/theme/optical/`（5 个光学材质文件）等 |
| `lib/l10n/` | 6 | 76,829 | `lib/l10n/app_localizations.dart`（27,095）、`lib/l10n/app_localizations_en.dart`（16,659）、`lib/l10n/app_localizations_zh.dart`（15,705）、`lib/l10n/app_localizations_vi.dart`（16,691）、`lib/l10n/l10n.dart`、`lib/l10n/command_titles.dart`（634）；另有 3 个 ARB 源文件 `lib/l10n/app_en.arb`、`lib/l10n/app_zh.arb`、`lib/l10n/app_vi.arb` |
| `lib/keybindings/` | 13 | 6,593 | `lib/keybindings/keybinding_service.dart`、`lib/keybindings/keybinding_resolver.dart`、`lib/keybindings/when_expression.dart`、`lib/keybindings/key_chord.dart`、`lib/keybindings/keymap.dart`、`lib/keybindings/default_keybindings.dart`、`lib/keybindings/chat_keybindings.dart`、`lib/keybindings/window_keybindings.dart`、`lib/keybindings/workbench_keybindings.dart`、`lib/keybindings/vscode_import.dart`、`lib/keybindings/keybindings_editing.dart`、`lib/keybindings/keybindings_sync.dart`、`lib/keybindings/import_dialog.dart` |
| `lib/tips/` | 6 | 1,887 | `lib/tips/feature_tips_controller.dart`（512）、`lib/tips/feature_tips_view.dart`、`lib/tips/feature_tip.dart`、`lib/tips/builtin_tips.dart`、`lib/tips/welcome_dialog.dart`、`lib/tips/star_prompt.dart` |
| `lib/icons/` | 17 | 3,828 | `lib/icons/project_icon.dart`、`lib/icons/project_icon_picker.dart`、`lib/icons/project_icon_view.dart`、`lib/icons/project_icon_scanner.dart`、`lib/icons/icon_library.dart`、`lib/icons/icon_storage.dart`、`lib/icons/icon_storage_io.dart`、`lib/icons/icon_storage_stub.dart`、`lib/icons/emoji_catalog.dart`、`lib/icons/emoji_sheet.dart`、`lib/icons/emoji_sheet_io.dart`、`lib/icons/emoji_sheet_stub.dart`、`lib/icons/site_icon.dart`、`lib/icons/site_icon_io.dart`、`lib/icons/site_icon_stub.dart`、`lib/icons/site_icons.dart`、`lib/icons/brand_logos.dart` |

合计 77 个 Dart 文件、123,033 行（与数据文件 `stats: { files: 77, lines: 123033 }` 一致）。`lib/l10n/` 的生成代码占全部行数约 62%，是体量最大的单一来源；`l10n.yaml` 定义了生成配置（`arb-dir: lib/l10n`、模板 `lib/l10n/app_en.arb`、输出类 `AppLocalizations`），由 `flutter gen-l10n` 在 `flutter pub get` 时刷新。

## 3) 关键文件

- `lib/main.dart` — 应用入口 main() 与 BaoCodeApp：启动装配、数据目录/日志恢复、设置与主题加载、Workspace/窗口/插件/更新等服务初始化及退出清理（1401 行）
- `lib/workbench.dart` — 顶层 Workbench 工作台：窗口布局、侧栏与对话/IDE/终端/侧板组合、命令面板、快捷键分发与各领域视图挂载（6801 行）
- `lib/sidebar/sidebar.dart` — Sidebar 会话与项目侧边栏：分组/置顶/归档/拖拽/重命名、行渲染与底部入口（6142 行）
- `lib/sidebar/sidebar_attention.dart` — 侧边栏注意力聚合：AttentionEntry/AttentionBucket 排序与铃铛按钮弹出层，汇总审批/提问/未读/运行中会话
- `lib/sidebar/sidebar_menu.dart` — SidebarMenu 弹出菜单组件与 SidebarMenuItem 模型，用于侧栏右键与下拉菜单
- `lib/window/app_windows.dart` — AppWindows 多窗口管理器：chat/ide/agent/stash 窗口创建、恢复、委托 WindowDelegate、窗口标题与关闭流程（1758 行）
- `lib/window/window_host.dart` — WindowHost 抽象与 ChannelWindowHost 平台通道实现：多视图创建、聚焦、关闭、菜单与托盘事件
- `lib/window/code_args.dart` — CodeArgs/CodeTarget：解析 code 命令行参数（路径、-n/-r/-g/远程位置等）并映射为窗口打开请求
- `lib/theme/app_theme.dart` — AppColors/AppMetrics/AppFonts 与 buildAppTheme：从工作台颜色主题派生 Material 颜色快照与尺寸字体常量
- `lib/theme/workbench_theme.dart` — WorkbenchThemeService/WorkbenchColors/WorkbenchThemeScope：VS Code 风格颜色主题选择、持久化、自动明暗与全局重绘
- `lib/l10n/app_localizations.dart` — flutter gen-l10n 生成的 AppLocalizations 基类与多语言委托/支持语言列表（27095 行）
- `lib/keybindings/keybinding_service.dart` — KeybindingService：合并默认/扩展/keymap/用户 keybindings.json，按平台与上下文解析按键并通知变更
- `lib/keybindings/when_expression.dart` — when 子句解析与求值：支持 !/&&/||/==/!=/括号的上下文键表达式
- `lib/tips/feature_tips_controller.dart` — FeatureTipsController：首次启动检查清单、升级提示、场景触发引导的通知与持久化控制
- `lib/icons/project_icon.dart` — ProjectIcon 模型（emoji/codicon/图库/brand 四类）及 JSON 序列化，供项目图标选择与展示

## 4) 核心组件与数据流

**启动装配（组合根）**：`main()` 先调用 `resolveDataDirectory()` / `recoverDataDirectory()` 确定数据目录，安装 `ErrorLog`、`EventLog` 与退出监视，再依次执行 `SettingsFiles.instance.load()/watch()`、`startNetworkProxy()`、`KernelPluginManager.initialize()`、`Workspace(...).load()`、`CustomizationStore`、`Bots`、`LinkHost`、`AppWindows(...).start()`、`StashStore/StashController` 等。随后恢复 `WorkbenchThemeService` 与 `KeybindingsSync`，构造 `BaoCodeApp` 并调用 `runApp`（多窗口模式下为 `runWidget`）。

**BaoCodeApp 窗口根**：`_BaoCodeAppState` 在 `WorkbenchThemeScope` 与 `AppLocaleScope` 之下为每个 `AppWindow` 构建独立 `MaterialApp`（含 `AppLocalizations.delegate` 等本地化委托）；通过 `UiZoom`、`SystemTextScale` 与 `PixelSnappedTextScaler` 实现整窗缩放与文本缩放，通过 `ColorThemeTransition` 做主题切换动画，并用 `AppLifecycleListener.onExitRequested` 统一处理未保存文档确认、更新安装、停止 Claude/LSP/PTY/插件进程与远端 SSH 关闭。多窗口时每个 `AppWindow` 对应一个 `QuietView` 视图，`home` 为 `Workbench` 或 `StashPanelView`。

**Workbench 外壳**：`Workbench` 是有状态组件并实现 `WindowDelegate`，通过 `LayoutBuilder` 在宽度小于 `narrowWidth = 720` 时把侧栏切换为覆盖抽屉；`_buildContent` 依据 `WorkspaceLayout`、窗口类型与当前会话组装聊天网格（多窗格、拖拽重排）、内嵌 IDE（`IdeWorkbench`）、终端面板（`ChatTerminals`）、侧板与 `Sidebar`。它同时维护命令面板动作、窗口/聊天快捷键分发（`KeybindingService.instance.resolveEvent`）、设置/自定义/插件打开器的作用域注入，以及远程屏幕横幅与通知 Toast。

**侧边栏与注意力**：`Sidebar` 读取 `Workspace` 的项目与会话，按项目/日期/状态分组，支持置顶、归档、拖拽排序、重命名菜单（`SidebarMenu`）与底部入口（搜索、Customize、Plugins、Stash、设置、更新）。`SidebarAttentionSnapshot` 将候选会话归入 `needsInput / unread / running / pinned / recentCompleted` 桶并按加权分数排序，由 `SidebarAttentionButton` 的铃铛与弹出层展示。

**多窗口**：`AppWindows` 维护 `AppWindowKind { chat, ide, agent, stash }` 与每个窗口的 `WindowFrame`，通过 `WindowHost`（默认 `ChannelWindowHost`）与平台通道通信；`CodeArgs` 将 `code` 命令行参数解析为路径、行号与打开模式，`WindowSettings` 解析新窗口/恢复/关闭确认等设置项。窗口关闭与退出经 `WindowDelegate` 回调到各 `Workbench`。

**主题、字体与材质**：`WorkbenchThemeService` 恢复并应用 `workbench.colorTheme`，解析 `WorkbenchColors` 并通过 `WorkbenchThemeScope` 触发全局重建；`AppColors` 从 `WorkbenchColors` 缓存派生背景、表面、强调色、气泡与内联代码等 Material 语义色。`CodeFont`、`LinuxCodeFonts`、`WindowBlur`、`UiZoom`、`PixelSnappedTextScaler` 与 `optical/` 下的 `OpticalAmbientBackdrop`、`OpticalCardSurface` 等提供字体、缩放与光学材质。

**快捷键**：`lib/keybindings/default_keybindings.dart`、`lib/keybindings/chat_keybindings.dart`、`lib/keybindings/window_keybindings.dart`、`lib/keybindings/workbench_keybindings.dart` 定义命令目录与默认键位；`KeybindingService` 叠加扩展贡献、所选 `Keymap` 与用户 `keybindings.json`，`KeybindingResolver` 结合 `WhenExpression` 上下文键解析最终命令；`KeybindingsSync` 跟随设置文件热更新，`lib/keybindings/vscode_import.dart` 支持从 VS Code 系列导入。

**本地化、引导与图标**：`lib/l10n/l10n.dart` 提供 `context.l10n` 英文回退与平台文件管理器名；`lib/l10n/command_titles.dart` 按命令 id 输出本地化标题。`FeatureTipsController` 管理首次启动清单、升级提示与场景通知，`WelcomeFrame`、`StarPrompt` 负责欢迎与 GitHub Star 引导。`ProjectIcon` 统一 emoji、codicon、图库图片与品牌 logo 四类项目图标。

## 5) 依赖关系

**D01 依赖的领域**（与固定依赖表一致）：`D02`、`D03`、`D04`、`D05`、`D06`、`D07`、`D08`。

- D02 对话与模型：`Workbench` 挂载聊天界面与侧板/终端组件，侧栏列表来自 `Workspace`。
- D03 内核与协作：启动时初始化 `KernelPluginManager`、`CustomizationStore`、`StashStore`，`Workbench` 挂载编排器工具/Board 与图视图、Stash、Customize 及插件页面，并接入命令面板工具。
- D04 IDE 与编辑器：`Workbench` 内嵌 `IdeWorkbench`、文件/命令面板、主题选择器与语言服务回调。
- D05 终端与原生：`BaoBash` 初始化、聊天终端面板与 PTY 清理；原生 `lib/bash_exe/bao_bash_view.dart` 反向引用外壳形成 D01↔D05 已知环。
- D06 远程与网络：`SshHosts`、`RemoteLocation`、`ProjectHost`、端口转发与远程 Claude/插件宿主挂载入口；`LinkHost` 与屏幕横幅。
- D07 浏览器与调试：`browser_bridge`、浏览器工具/欢迎页入口与图片工具在 `Workbench` 中接入。
- D08 平台与数据：数据目录、设置文件、日志/事件、通知/注意力宿主、更新控制器与遥测在 `main()` 启动阶段装配。

**被依赖的领域**（反向依赖）：`D02`、`D03`、`D04`、`D05`、`D10`。

- D02/D03/D04 在其 UI 中复用 D01 的主题、本地化、快捷键与公共组件。
- D05 因 `bao_bash_view` 胶水层触发对 D01 的反向引用（跨层环）。
- D10 构建与发布：桌面 Runner、Web 入口与打包流程打包/启动本领域入口 `lib/main.dart` 及其生成资源。

## 6) 扩展点与风险 / 已知环

**扩展点**：

- `WindowHost` 为平台多窗口实现留出抽象；`ChannelWindowHost` 是桌面默认实现，测试或受限环境可替换为单窗口行为。
- `Workbench` 通过构造参数注入 `ConversationSearch`、`CustomizationStore`、`AppSettings`、`languagesFor`、`gitFor`、`repositoriesIn`、`terminalBackend`、`ideEditorBuilder` 等能力，各领域可在不修改外壳的前提下接入。
- `IconRegistry` 与 `ThemeExtensions` 允许扩展贡献图标与颜色主题；`KeybindingService` 接受扩展贡献（`ContributedKeybinding`）、keymap 与用户配置覆盖。
- `FeatureTip`/`builtInFeatureTips` 以数据方式登记功能引导；`ProjectIcon` 为项目图标新增类型提供密封类分派。

**风险与已知环**：

- **D01↔D05 环**：`lib/bash_exe/bao_bash_view.dart` 作为跨层胶水把终端原生能力接回外壳，同时 D01 启动时初始化 `BaoBash` 并持有 `ChatTerminals`。
- **D01↔D02/D03/D04 的展示层耦合**：`Workbench` 单文件达 6,801 行，直接引用聊天、IDE、内核工具、Stash、Customize 等大量具体类型，修改任一领域的构造接口都可能牵动外壳。
- **l10n 生成代码体量**：`lib/l10n/` 共 76,829 行，其中 `lib/l10n/app_localizations.dart` 27,095 行、三语实现各约 1.5–1.7 万行；ARB 文件合计约 1.9 万行，需通过 `l10n.yaml` 重新生成，避免手工编辑生成文件。
- **平台差异分支**：标题栏绘制（`WindowControls.drawsHeader`）、圆角裁剪、无头输入法语义屏蔽（Windows/macOS `ExcludeSemantics`）与 Linux GTK 圆角等平台特判集中在 `lib/main.dart` 与 `lib/workbench.dart`，回归需覆盖多平台。
- **工作台环境已移除了旧的工作模式子系统**，本领域范围仅包含当前可见的 shell/UI 代码，不引用任何已删除目录。

## 7) 交互流程

- **F01 应用启动与数据目录解析**：`lib/main.dart` 的 `main()` 在 D08 解析数据目录后依次完成日志、设置、网络代理、插件宿主、`Workspace` 与 `AppWindows` 初始化，最终 `runApp(BaoCodeApp)` / `runWidget(BaoCodeApp)` 呈现工作台；后台服务（更新、遥测、注意力、LinkHost、Bots）在首帧前后启动。
- **F02 Agent 对话回合与工具调用**：用户在 `Workbench` 挂载的对话界面输入并发送，`Workspace`/`ChatSession` 经 D03 内核与 D09 引擎流式回传事件，D01 负责消息流、权限/步骤卡片、侧栏状态与通知呈现，并持久化到 D08。
- **F03 编排器 Plan+QA 门禁与 Board**：用户在工作台发起编排后，D03 的 `orchestrator_plan` 与事件板产生计划/Q&A 事件，D01 通过 Board Dock 与图视图入口展示进度，并把 `session_new` 派生 worker 的状态回显在侧栏与注意力面板。
- **F04 SSH 远程主机项目**：用户从侧栏或欢迎页打开 `ssh://` 项目，`Workbench`/`Sidebar` 展示远端主机状态与远程横幅；D06 建立 `SshHost` 连接后，D04 文件/终端与 D03 远程内核透明运行在远端。
- **F05 手机配对与 Link/iroh**：用户从设置/侧栏入口发起配对，D06 `LinkHost` 与 `bao_link`、`bao_iroh` 建立连接；D01 负责设置页入口、二维码/配对界面与手机在线状态提示。
- **F06 自动更新与发布**：`AppSettings` 与更新控制器驱动的「Restart to Update」按钮出现在 `Sidebar` 底部与设置/通知中；`lib/main.dart` 在退出请求时先确认安装器可启动再执行退出重启。
- **F07 浏览器扩展桥与网页自动化**：`Workbench` 挂载浏览器欢迎页/工具面板与通知，D07 的 `browser_tools`、`BrowserBridge` 与 `browser_extension` 在后台执行网页操作，结果以侧板/通知形式回到工作台。
- **F08 内核插件安装与 Bun 宿主**：设置/插件页面触发安装后，`main()` 初始化的 `KernelPluginManager` 管理插件生命周期，外壳展示插件列表、权限提示与运行状态。
