# BaoCode 移植侦察 · 外壳 / 主题 / 设置 / 快捷键 / 侧栏（shell-ui）

源：`D:\31702\baocode`（Flutter 桌面应用，Windows 主目标，`version: 2.0.19+52`，`sdk: ^3.13.4`）。
范围内源码 **约 17.9 万行 Dart**（不含 l10n 生成码约 5.9 万行也在内），外加 `windows/runner/` 约 1.07 万行 C++。
**关键前提**：BaoCode 全部使用 SDK 自带的 `package:flutter/material.dart` / `widgets.dart` / `services.dart`（271 + 165 + 162 处），**没有任何 `material_ui`**；而 1t-code `gui/` 现状是统一 `package:material_ui/material_ui.dart` 且测试明令禁止 `package:flutter/material.dart`（`gui/test/architecture_layers_test.dart:201`）。这是移植最大的结构性摩擦点。

---

## 1) 文件清单（路径 | 行数 | 职责 | 关键类/函数）

### 1.1 入口与外壳
| 路径 | 行数 | 职责 | 关键符号 |
|---|---|---|---|
| lib/main.dart | 1400 | 启动序列：数据目录解析/恢复 → 错误日志/事件日志/崩溃上报 → 设置文件预加载 → 网络代理 → 插件管理器 → Workspace 加载 → AppWindows 创建 → 主题恢复 → 键位同步 → `BaoCodeApp` 启动 | `main()`, `followSettingsFiles()`, `BaoCodeApp/_BaoCodeAppState`, `_app()`, `_withoutSemantics` |
| lib/workbench.dart | 6780 | 主工作台：标题栏、侧栏/抽屉、聊天窗格网格、IDE 嵌入、侧面板、终端、快捷面板、设置/自定义/插件视图挂接、键位分发 | `Workbench`, `_WorkbenchState implements WindowDelegate`, `narrowWidth=720`, `minSidebarWidth=200`, `maxSidebarWidth=420`, `sidebarWindowMargin=20` |
| lib/window/app_windows.dart | 1758 | 多窗口管理（同进程多 FlutterView）：chat / ide / agent / stash 四类窗口；位置记忆/恢复、层叠、退出确认 | `AppWindowKind{chat,ide,agent,stash}`, `AppWindow`, `AppWindows extends ChangeNotifier implements WindowHostEvents` |
| lib/window/window_host.dart | 391 | 原生窗口抽象（方法通道 `baocode/windows`） | `WindowHost` 抽象类、`ChannelWindowHost`、`WindowMenuEntry` |
| lib/window/window_frame.dart | 182 | 窗口矩形/屏幕可用区/层叠算法 | `WindowFrame`, `ScreenArea` |
| lib/window/window_settings.dart | 165 | `window.*` 设置解析（VS Code 命名） | `WindowSettings`, `OpenInNewWindow`, `IdeWindows`, `RestoreWindows`, `NewWindowDimensions`, `ConfirmBeforeClose`, `TerminalConfirmOnExit` |
| lib/window/code_args.dart | 352 | `code` 命令行参数解析（`-n/-r/-g`、`baocode://` 链接、Open with 标记） | `CodeArgs` |

### 1.2 侧栏
| 路径 | 行数 | 职责 | 关键符号 |
|---|---|---|---|
| lib/sidebar/sidebar.dart | 6137 | 智能体会话侧栏：按文件夹树/项目/时间/状态分组、搜索、置顶、归档、拖放排序、重命名、项目图标、主机切换、「插件/搜索/自定义」导航行、新建 agent 按钮、状态点、侧栏头 | `Sidebar`, `SidebarLink`, `SidebarGrouping{folders,project,time,status}`, `relativeTime()`, `StatusIndicator`, `SidebarIconButton` |
| lib/sidebar/sidebar_attention.dart | 1542 | 通知中心弹层（待批准/提问/计划/未读/运行中/完成），筛选、全部已读 | `AttentionBucket`, `AttentionReason`, `AttentionEntry`, `SidebarAttentionSnapshot`, `SidebarAttentionButton` |
| lib/sidebar/sidebar_menu.dart | 402 | 侧栏下拉菜单组件 | `SidebarMenuItem`, `SidebarMenu` |
| lib/sidebar/sidebar_times.dart | 25 | `sidebar.showTimes` 设置 | `SidebarTimes` |

### 1.3 主题 / 视觉
| 路径 | 行数 | 职责 | 关键符号 |
|---|---|---|---|
| lib/theme/workbench_theme.dart | 1315 | **VS Code 色彩主题服务**（移植自 VS Code `workbenchThemeService`）：从 `packages/bao_editor` 的 TextMate 主题数据恢复、自动深浅色、缺失色补全/对比度守卫、主题扩展 | `WorkbenchThemeService`（单例 ChangeNotifier）, `WorkbenchColors`, `ThemeSettingDefaults`（`Bao Dark`/`Bao Light`/`Obsidian Indigo`/HC Dark/Light）, `WorkbenchThemeScope`, `ColorThemeStorage`, `migrateThemeSettingsId` |
| lib/theme/workbench_theme_initial_colors.dart | 303 | 主题首帧初始色（防闪白/闪黑） | `COLOR_THEME_*_INITIAL_COLORS` |
| lib/theme/app_theme.dart | 620 | 把 VS Code color id 映射为 Flutter `AppColors` 语义色（缓存快照）；`ThemeData buildAppTheme()`；尺寸/字体常量 | `AppColors`, `AppMetrics`（`titleBarHeight=30`, `headerHeight=32`, `windowButtonWidth=46`, `windowButtonGlyph=10`）, `AppFonts`（`windowsFallbacks`, `icons='Segoe Fluent Icons'`）, `buildAppTheme` |
| lib/theme/code_font.dart | 225 | 代码字体/字号/连字/终端字号/`window.uiScale` 设置 | `CodeFont`（`families/size/ligatures/uiScale` ValueNotifier）, `SystemTextScale` |
| lib/theme/ui_zoom.dart | 120 | 整体界面缩放（同 VS Code zoomLevel，布局+绘制+命中一起缩放） | `UiZoom`, `RenderUiZoom` |
| lib/theme/pixel_snapped_text_scaler.dart | 85 | Windows 文本像素对齐（消除分数像素模糊） | `PixelSnappedTextScaler` |
| lib/theme/theme_transition.dart | 103 | 切换主题时画布颜色过渡 | `ColorThemeTransition` |
| lib/theme/window_blur.dart | 39 | `window.blur` 系统模糊（macOS 材质 / Win11 亚克力） | `WindowBlur` |
| lib/theme/app_theme 附 | — | 玻璃/亚克力着色、气泡色推导、选择色半透明化 | `_AppColorsCache`, `seeThroughSelection()` |
| lib/theme/codicons.dart | 4034 | 由脚本从 `@vscode/codicons@0.0.46` 生成的 **789 个**图标常量 | `Codicons`（`fontFamily='codicon'`） |
| lib/theme/svg_icons.dart | 72 | 非 codicon 的 7 个 SVG 图标（来自 assets/icons/） | `SvgIcons`, `AppIcon` |
| lib/theme/icon_registry.dart | 213 | 图标注册表：codicon + 扩展 `contributes.icons`（woff 字体加载） | `ThemeIcon`, `IconRegistry`, `ExtensionGlyph` |
| lib/theme/woff.dart | 80 | woff 字体解码到 Flutter 字体 | — |
| lib/theme/theme_surface_style.dart | 509 | 「Obsidian Indigo」专属高光/描边/渐变表面规范（其它主题返回 null，零开销） | `ThemeSurfaceStyle.current/forThemeId`, `SpecularMetrics`, `SpecularScale` |
| lib/theme/thickness_border.dart | 309 | 1px 四段渐变圆角边框 Decoration | `ThicknessBorderDecoration` |
| lib/theme/theme_optical_widgets.dart + optical/*（5 文件） | 54+~4500 | 「光学」玻璃质感控件（悬停边光、运行边框、阴影图集、表面、环境常亮背板）—— `OpticalAmbientBackdrop` 等 | `optical_core.dart`, `optical_hover_rim.dart`, `optical_running_border.dart`, `optical_shadow_atlas.dart`, `optical_surfaces.dart` |
| lib/theme/material_file_icons.dart | 224 | Material Icon Theme 文件/文件夹图标（1130 个 SVG，按文件名/扩展名/目录名解析） | `MaterialFileIcons`, `FileIcon`, `FolderIcon` |
| lib/theme/file_icon_theme.dart | 449 | VS Code `workbench.iconTheme` 文件图标主题（扩展贡献，SVG/字体 glyph） | `FileIconThemeService`, `FileIconThemeData`, `FileIconThemeIcon` |
| lib/theme/finder_icons.dart | 687 | CustomPainter 手绘 macOS Finder 风格文件/目录/磁盘/电脑图标 | `FinderFileIcon`, `FinderFolderIcon`, `FinderDiskIcon`, `FinderComputerIcon` |
| lib/theme/linux_code_fonts.dart | 199 | Linux 已安装代码字体枚举与 CJK UI 回退 | `LinuxCodeFonts` |

### 1.4 设置
| 路径 | 行数 | 职责 | 关键符号 |
|---|---|---|---|
| lib/settings/user_settings.dart | 337 | 设置文件模型：`User/settings.json`（JSONC 扁平点号键）、`argv.json`（locale）、`state/storage.json`（全局 KV）；`SettingsFiles` 汇总并监听 | `UserSettings`, `ArgvSettings`, `GlobalStorage`, `SettingsFiles`, `ColorThemeSettings` |
| lib/settings/jsonc.dart | 1463 | 完整 JSONC（注释/尾逗号）扫描/解析/**原位编辑**（保留注释与格式），移植自 node-jsonc-parser | `parseJsonc`, `modifyJsonc`, `applyEdits` |
| lib/settings/jsonc_file.dart | 347 | JSONC 文件读写、去抖落盘、失败保留上次好值、文件监听 | `JsoncFile`, `JsoncFileException` |
| lib/settings/app_settings.dart | 339 | 设置对话框的控制器/工厂：页面构建、keymap 列表、keybindings 编辑服务、tips、更新/诊断/数据目录/自定义 | `AppSettings`, `buildPage()`, `buildNotice()` |
| lib/settings/app_locale.dart | 129 | 语言设置（en/zh/vi + system），`LocaleStorage` | `AppLocale`, `supportedLocales` |
| lib/settings/settings_dialog.dart | 905 | 设置对话框外壳：左侧 18 个分节列表 + 搜索 + 可拖宽/可收成抽屉（同主侧栏），右侧页面；分类 `preferences` / `advanced` | `SettingsSection`(18), `SettingsCategory`, `SettingsDialog`, `showSettingsDialog`, `SettingsOpener` |
| lib/settings/pages/*.dart | ~1.3 万 | 18 个设置页 + 子对话框（见 §4） | `appearance_page`(1092), `general_page`(1256), `models_page`(3475), `keybindings_page`(1498), `mobile_page`(886), `ssh_page`(533), `accounts_page`(508), `notifications_page`(260), 等 |
| lib/settings/settings_transfer.dart | 135 | 设置导入/导出（`baocode-settings.json`：settings+keybindings+可选上游密钥） | `SettingsTransfer` |
| lib/settings/data_dir_service.dart + data_dir_startup.dart | 755+361 | 数据目录迁移/校验/启动恢复 UI | `DataDirectoryService`, `DataDirectoryRecovery` |

### 1.5 快捷键
| 路径 | 行数 | 职责 | 关键符号 |
|---|---|---|---|
| lib/keybindings/key_chord.dart | 556 | 按键和弦解析/显示/从 Flutter KeyEvent 构造（`shift+cmd+e`、`ctrl+k ctrl+s`），移植自 VS Code | `KeyChord` |
| lib/keybindings/when_expression.dart | 330 | `when` 子句解析与求值（`!`/`&&`/`||`/`==`/`!=`/括号） | `WhenExpression` |
| lib/keybindings/keymap.dart | 193 | 键位方案（VS Code keymap 扩展格式）；内置 3 套 + 数据目录 `keymaps/*.json` | `Keymap`, `KeymapCatalog`, `baocode.keymap` 设置 |
| lib/keybindings/keybinding_resolver.dart | 321 | 解析优先级（defaults < contributed < keymap < user），支持序列和弦、when 求值 | `KeybindingResolver`, `KeybindingItem`, `KeybindingSource` |
| lib/keybindings/keybinding_service.dart | 313 | 全局单例：生效键位、上下文键表、命令表、分发 | `KeybindingService.instance` |
| lib/keybindings/keybindings_sync.dart | 107 | 跟踪 `keybindings.json` + `baocode.keymap` 设置 | `KeybindingsSync` |
| lib/keybindings/keybindings_editing.dart | 354 | 写入用户 keybindings.json（增/改/删/重置） | `KeybindingsEditingService` |
| lib/keybindings/default_keybindings.dart | 1023 | 默认键位 + **命令目录**（`CommandInfo(id,title,category)`，约 300+ 条） | `defaultKeybindings`, `commandCatalog`, `CommandInfo` |
| lib/keybindings/chat_keybindings.dart | 761 | 聊天窗口命令（New Chat/Send/Cancel/模型选择/历史/@ / 建议）与上下文键 | `ComposerSendShortcut`（`chat.composer.sendShortcut`）, `ChatContextKeys` |
| lib/keybindings/workbench_keybindings.dart | 1370 | IDE 工作台命令（文件/编辑/视图/终端/任务等 VS Code 命令 id） | — |
| lib/keybindings/window_keybindings.dart | 129 | 窗口命令：New/Close Window、Switch Window、FullScreen、Zoom In/Out/Reset、Show Chat Window | `WindowCommandIds`, `windowKeybindings` |
| lib/keybindings/vscode_import.dart | 645 | 从已装 VS Code/Cursor 等导入 keybindings（探测安装目录） | `VsCodeInstalls` |
| lib/keybindings/import_dialog.dart | 491 | 导入对话 UI | — |
| assets/keymaps/*.json | 3 套 | Atom / IntelliJ / Sublime 内置 keymap（+ LICENSES 3 文件） | `ms-vscode.atom-keybindings`, `k--kato.intellij-idea-keybindings`, `ms-vscode.sublime-keybindings` |

### 1.6 平台 / 通知 / 提示 / 图标 / 定制 / l10n
| 路径 | 行数 | 职责 | 关键符号 |
|---|---|---|---|
| lib/platform/app_platform.dart | 39 | 平台判定（macOS/Windows/Linux/Web、Win11、是否测试宿主） | `AppPlatform` |
| lib/platform/data_dir.dart | 441 | 数据目录布局（VS Code user-data 风格）与解析/迁移指针 `~/.baocode/config-dir.json`；环境变量 `BAOCODE_DATA_DIR` | `DataDirectory`, `DataDirectoryPointer`, `resolveDataDirectory`, `writeFileAtomically` |
| lib/platform/app_binding.dart | 89 | 自定义 WidgetsBinding + 剪贴板探测代理（macOS 卡死修复） | `AppBinding`, `ClipboardProbeMessenger` |
| lib/platform/context_menu.dart + _io | 88+237 | 资源管理器/Finder 右键「Open with BaoCode / Open with Fast Ide」（Windows 注册表） | `ContextMenu.status/install/uninstall` |
| lib/platform/shell_command.dart + _io + stub | 104+581+4 | 安装/卸载 `code` 命令（Windows `code.cmd` 写入用户 PATH） | `ShellCommand` |
| lib/platform/svg_color_scheme.dart / svg_file* / svg_styles.dart / svg_text_transform.dart | ~440 | SVG 按深浅色方案裁剪、SVG 读取 | `svg_color_scheme.dart` |
| lib/platform/held_keys.dart、child_process_registry.dart、open_requests.dart、event_log.dart、error_log.dart、memory_budget.dart、native_md_clipboard.dart、native_path.dart、local_paths*、desktop_dir*、app_paths.dart | ~1500 | 按键修饰跟踪、子进程登记、`baocode/open` 打开请求、事件/错误日志、内存预算、原生剪贴板、桌面路径 | — |
| lib/notifications/attention_host.dart | 201 | 通知宿主接口 + `ChannelAttentionHost`（通道 `baocode/attention`：托盘、通知、任务栏徽章、闪烁、声音） | `TrayState`, `AttentionHost`, `ChannelAttentionHost` |
| lib/notifications/attention_service.dart | 290 | 通知策略：agent 需输入/完成时系统通知+声音、Dock 弹跳/任务栏闪烁、图标计数、托盘菜单同步 | `AttentionService` |
| lib/notifications/attention_settings.dart | 125 | `notifications.enabled/sound/when/events`、`tray.enabled` | `AttentionSettings` |
| lib/notifications/notification_sound.dart + system_sounds_* | 56+122 | 内置 4 种通知音 + 系统音/自定义文件播放 | `NotificationSoundValue` |
| lib/tips/feature_tips_controller.dart + feature_tips_view.dart + builtin_tips.dart + feature_tip.dart + star_prompt.dart + welcome_dialog.dart | 512+554+108+123+189+401 | 功能提示（首次启动清单卡片、升级/情景提示、侧栏 "Setup n/m"、GitHub Star 请求、功能欢迎卡片） | `FeatureTipsController`, `FeatureTipsCard`, `FeatureTipsEntry`, `FeatureTipIds{contextMenu,shellCommand,importKeybindings,colorTheme}`, `StarPrompt`, `WelcomeFrame` |
| lib/icons/brand_logos.dart | 123 | 模型/厂商单色 logo、Claude 彩色 logo、BaoCode  logo | `BrandLogo`, `ClaudeColorLogo`, `BaoCodeLogo` |
| lib/icons/icon_library.dart / icon_storage* / project_icon* / emoji_* / site_icon* | ~3500 | 用户上传图标库、项目图标（emoji/codicon/图标库/品牌 logo）、emoji 选择表、站点 favicon 抓取 | `IconLibrary`, `ProjectIcon` 子类, `EmojiSheet`, `SiteIcons` |
| lib/customize/*（12 文件） | ~1.2 万 | Customize 视图（Claude Code 的 skills/subagents/commands/rules/MCP/hooks/plugins 浏览编辑）+ Plugins 视图 + agent plugins 面板 + 插件 UI slots | `CustomizationStore`, `Customization`, `CustomizeView`, `PluginsView`, `PluginUiSlotRunner` |
| lib/l10n/l10n.dart | 45 | `context.l10n` 扩展，无 Localizations 时回落英文；平台相关文案（Finder/Explorer/File Manager） | `AppLocalizationsContext`, `englishLocalizations` |
| lib/l10n/app_en.arb / app_zh.arb / app_vi.arb | 10301 / 4439 / 4430 | ARB：**en 6971 键**，zh 4431 键、vi 4427 键（约 64% 已翻译，其余 gen-l10n 回落英文） | `l10n.yaml`：arb-dir `lib/l10n`, template `app_en.arb`, 输出 `app_localizations.dart` |
| lib/l10n/app_localizations*.dart | 26714+~48000 | **生成码**（勿手改；`flutter pub get` 触发生成） | `AppLocalizations`, Locales: en / vi / zh |
| lib/l10n/command_titles.dart | 634 | 命令标题本地化映射 | — |
| assets/* | — | branding(4 文件: app_icon.png, logo.svg, gitee/gitlab.svg)、codicons(codicon.ttf+LICENSE)、icons(32 svg)、material_icons(1130 文件)、keymaps(6)、lsp(4) | — |
| windows/runner/*（29 文件） | 10726 | Windows 原生外壳：多窗口、自绘标题栏命中测试、托盘/通知、单实例、剪贴板图像、拖放、崩溃/卡顿报告、WebView2 登录窗等 | 见 §6 |

---

## 2) 启动与 Workbench 布局架构

### 2.1 启动序列（main.dart:178-565）
1. `resolveDataDirectory()` → 数据目录（`BAOCODE_DATA_DIR` > `~/.baocode/config-dir.json` > 平台默认 `AppPaths.dataDir`）；失败则弹 `DataDirectoryRecoveryApp` 恢复 UI。
2. 安装 `ErrorLog`（logs/errors.log）、`EventLog`、退出监视；回收残留 claude/LSP/pty/插件进程；`AppBinding.ensureInitialized()`；`MemoryBudget.apply()`；诊断 Watch。
3. `SettingsFiles.instance.load()`（settings.json / keybindings.json / argv.json / storage.json）→ `watch()` 热监听；网络代理、Linux 字体、渠道设置；`EmojiSheet.start`。
4. 构造全局单例：`Workspace`（项目/会话/布局/偏好持久化）、`CustomizationStore`、`Bots`、`LinkHost`、`KernelPluginManager`、`StashController`、`ForgeAccounts`、`UsageLedger`。
5. 等 `workspace.restored`（首帧前恢复主题/布局）→ `AppWindows(...)..start()`。
6. 解析启动请求（`LaunchRequest.of(arguments)` / macOS `OpenRequests.launchRequest`）→ `windows.prepareLaunch`；决定初始 `workspace.layout`（chat / IDE）。
7. `WorkbenchThemeService.instance.restore(...)` + `initialize()`；`KeymapCatalog` + `KeybindingsSync..start()`；构造 `AppSettings`；`ThemeExtensions.apply()`。
8. `runWidget(BaoCodeApp(...))`（多窗口模式）或 `runApp(...)`。

### 2.2 根 Widget（`BaoCodeApp._BaoCodeAppState`）
- 外层 `WorkbenchThemeScope(restyle: merge(CodeFont.families/size/ligatures, WindowBlur))` —— 主题/字体变化**重建整棵树**，因为控件直接读 `WorkbenchThemeService.instance.colors` 而非 InheritedWidget。
- `AppLocaleScope` + `ListenableBuilder(_locale)` → 多窗口模式用 `ViewCollection` 为每个 `AppWindow` 生成一个 `QuietView`（即一个 FlutterView）。
- 每个窗口一个 `MaterialApp`：`theme: buildAppTheme()`、`themeAnimationDuration: Duration.zero`、`scrollBehavior: BaoScrollBehavior`、`locale: _locale.locale`、`supportedLocales: [en, vi, zh]`、localizations delegates（`AppLocalizations` + Global*）。`builder` 中做 `UiZoom`（`CodeFont.uiScale`）、`PixelSnappedTextScaler`（Windows）、标题栏拖拽偏移 `WindowControls.setTitleBarDrop`、`ColorThemeTransition.wrap`。
- `home`: stash 窗口 → `StashPanelView`；否则 `Workbench(key: (viewId,generation))`。
- 退出：`AppLifecycleListener.onExitRequested` 确认未保存文件→停 claude/remote/lsp/pty/插件→写日志→`AppExitResponse.exit`。
- 无障碍：Windows/macOS 上整体 `ExcludeSemantics`（规避 Flutter 语义树桥崩溃，`main.dart:1366-1383`）——**移植时若 1t-code 需要 a11y 不要照抄此规避**。

### 2.3 状态管理方式
- **无 Provider/Riverpod/Bloc**。各领域是 **手写 ChangeNotifier 单例/对象**（`Workspace`、`WorkbenchThemeService.instance`、`KeybindingService.instance`、`AppWindows`、`IconRegistry.instance`、`FileIconThemeService.instance`、`FeatureTipsController`、`AttentionService`…），由 `ListenableBuilder`/`AnimatedBuilder`/`addListener` 订阅，或 `InheritedWidget/InheritedNotifier`（`SettingsOpener`、`CustomizeOpener`、`AppLocaleScope`、`IdeNotificationsScope`、`SystemTextScale`）。
- 轻量状态用 `ValueNotifier`（`CodeFont.uiScale`、`_width`、`_chatNavigation`、`keymaps`）。
- 偏好持久化：`PreferenceStore.file(...)`（state/state.json、drafts.json 等 JSON 文件）+ `GlobalStorage`（state/storage.json）。

### 2.4 主布局（Workbench）
- 顶层 `LayoutBuilder`：`constraints.maxWidth < 720` → **窄布局**（侧栏变抽屉 + 遮罩，`_buildNarrow`）；否则 **宽布局** `_buildWide`：`Row[ 侧栏(AnimatedContainer 宽 200..420, 可拖拽 5px 把手, 可停靠右侧) , Expanded(窗格区域) ]`；切换时长 200ms easeOutCubic。
- 侧栏宽/停靠/右侧等写入 `Workspace` 状态（重启保留）；侧栏、侧面板与窗格最小宽冲突时按 `_sidePanelLast` 让位。
- 顶部：`WindowControls.drawsHeader`（Windows/Linux）时自绘 `WindowHeader`（高 32：菜单栏、侧栏开关、会话工具、窗口按钮）；macOS 用系统标题栏 + 28px 交通灯留白。
- 内容区 `_buildContent`：`_agentThread` 时聊天（+ 可选终端/侧面板）；`_showsIde` 时 `IdeWorkbench`（多工作区用 `Offstage` 保留多个 IDE 空间）；`Workspace.layout` 决定 chat/IDE。
- 窗格区 `_buildPanes` 按 `workspace.grid` 走 `ChatGridView`（最多 4 窗格拖拽排列，见 workspace/chat_grid*.dart，属其它切片）。
- 浮层：`ChatDragLayer`、`IdeNotificationToasts`、快捷面板 `_openPalette`（`search/search_palette.dart`）、`showQuickPick`。
- 所有内容包在 `Material(color: AppColors.windowCanvas)` + `ThemeSurfaceStyle` 可选的 `OpticalAmbientBackdrop`。
- 分发/命令：`WindowControls.setMenuCommands(viewId, _runMenuCommand)`；全局键位由 `KeybindingService` + `Workspace` context keys 判定；macOS 菜单来自原生。
- 每 15s 轮询 `workspace.refreshIfChanged`（仅前台），启动 `AppLifecycleListener(onResume: refresh)`。

---

## 3) 视觉系统

- **颜色来源**：不是 Material ThemeData seed，而是 **VS Code 色彩主题的 color id**（`sideBar.background`、`editor.background`、`editorWidget.background`、`menu.background`、`panel.border`、`descriptionForeground`、`button.background`、`agentsChatInput.background`（自研 id）等）。主题 JSON 来自 `packages/bao_editor` 的 TextMate 主题包（`textmate_manifest.dart`），由 `WorkbenchThemeService` 加载、`ColorThemeData`（VS Code 移植）解析；`WorkbenchColors.[]` 以继承规则兜底 `*Foreground` → `foreground`。
- **内置主题**：`Bao Dark`、`Bao Light`（默认深浅）、`Obsidian Indigo`（触发 `ThemeSurfaceStyle` 专属光学表面）、`Default High Contrast`、`Default High Contrast Light`，其余来自 VS Code 主题捆绑 + 扩展主题（`lib/extensions/theme_extensions.dart`，Open VSX / .vsix 安装到 `<data>/extensions/`）。
- **自动深浅**：`window.autoDetectColorScheme` + `workbench.preferredLightColorTheme/preferredDarkColorTheme`；系统亮度变化触发 `setPlatformBrightness`。
- **主题存储**：`workbench.colorTheme` 写 settings.json；`colorThemeData` 缓存写 `state/state.json` 使首帧即正确色。
- **语义色层**：`AppColors`（`background/windowCanvas/sidebarSurface/conversationSurface/surface/surfaceRaised/code/border/partBorder/bubbleFill/text/textMuted/textFaint/accent/added/removed/caution/inlineCode/textSelection` 等），惰性缓存并在主题变化时失效。
- **字体**：UI 用系统默认 + Windows 回退链 `Consolas, Cascadia Mono, Microsoft YaHei UI, monospace`；代码字体来自 `CodeFont`（`editor.fontFamily/fontSize/fontLigatures`, `terminal.integrated.fontSize`, `window.uiScale`），`AppFonts.mono/codeStyle/uiCodeStyle`。
- **圆角/密度/尺寸**：`ThemeData(visualDensity: VisualDensity.compact)`；`AppMetrics`：标题栏 30、Windows 自绘头 32、窗口按钮宽 46、字形 10、内容缩进 8、macOS 交通灯宽 78；设置对话框导航列宽 240（180–400），窄于 720 变抽屉；sidebar 200–420、拖拽把手 5、切换 200ms。
- **动效**：主题切换 `ColorThemeTransition`（颜色画布渐变+内容淡入淡出，尊重 `disableAnimations`）；侧栏/抽屉 200ms easeOutCubic；光学控件自带动画（optical_* 系列）。
- **图标体系**：
  - codicon 字体（`assets/codicons/codicon.ttf`，pubspec `fonts: family: codicon`），`Codicons.xxx` 789 个常量；
  - `SvgIcons`（7 个 SVG，`assets/icons/`，由 `AppIcon` 用 flutter_svg 渲染，`fontFamily='bao-svg'` 伪 IconData）；
  - `ThemeIcon(id)`：codicon 或扩展字体图标（`IconRegistry`，woff 加载）；
  - 文件图标：`MaterialFileIcons`（assets/material_icons，1130 SVG，按名称/最长扩展名/目录名及 open/closed 查找）或扩展文件图标主题（`FileIconThemeService`）；
  - Finder 风手绘图标（finder_icons.dart，CustomPainter）；
  - 品牌：`BrandLogo`（assets/model_icons/）、`ClaudeColorLogo`（assets/provider_logos/）、`BaoCodeLogo`（assets/branding/logo.svg）；
  - Material `Icons.*` 仅少量用于 SidebarGrouping 等。
- **自定义外观（customize 目录）**：不是主题定制，而是 **Claude Code 扩展管理 UI**（skills/agents/commands/rules/MCP/hooks/plugins，读写 `~/.claude` 与项目 `.claude`/CLAUDE.md/.mcp.json），另有 `plugin_ui_slots.dart` 让插件在 UI 中注入 toggle/button 槽位。`agent_plugins_pane.dart` 6387 行是最大单文件。
- **外观设置页**（`appearance_page.dart`）：主题选择 + 模型 + 自动深浅；`chat.maxWidth`；用户消息样式；文件编辑展示；回复滚动；minimap（开关/弹性/透明度）；`markMessageHue`；`window.blur`；`sidebar.showTimes`；`message.showTimes`；`replyImage.branding`；`chat.wordWrap`；像素 loader（20 种风格 + 速度）；代码字体族/字号/连字、终端字号、界面缩放 `window.uiScale`；编辑器换行/小地图；终端复制选中。
- **l10n**：3 个 ARB（en 模板），en 6971 键 / zh 4431 / vi 4427；生成码在仓库内提交（`app_localizations*.dart` 共约 7.3 万行），`pubspec` 开启 `generate: true`，依赖 `flutter_localizations` + `intl`。访问方式 `context.l10n.<key>`（344 个文件引用）。另有 `command_titles.dart` 做命令标题本地化。

---

## 4) 设置系统

- **数据模型**：`User/settings.json` 是**扁平点号键** JSONC 对象（如 `"workbench.colorTheme": "Bao Dark"`、`"editor.fontSize": 14`、`"window.uiScale": 100`）；`User/keybindings.json` 是 VS Code 格式数组；`argv.json` 存 `locale`；`state/storage.json` 存应用 KV（全局存储）；`state/state.json` 存工作区/主题缓存等大状态。无统一 Dart 设置类——各功能自带 `XxxSetting.follow(settings, (k)=>settings[k])` 静态读取器（在 `followSettingsFiles()` 里一次性挂接，约 40 个）。
- **存储位置**：数据目录（`DataDirectory`）：`User/`、`argv.json`、`keymaps/`、`state/`、`servers/`、`language-packs/`、`checkpoints/`、`cache/`、`pastes/`、`workspaces/`、`icons/`、`logs/`、`extensions/`、`browsers/` 等。默认 `AppPaths.dataDir`（来自 `bao_remote` 包，实际为 `~/BaoCode`）；`~/.baocode/config-dir.json` 可迁移；`BAOCODE_DATA_DIR` 覆盖。
- **写入机制**：`JsoncFile.edit()` 用 `modifyJsonc` 原位修改（保留注释、键序、缩进），去抖写盘 + 原子替换；解析失败保留上次好值并通过 `SettingsFiles.broken` 在 UI 报错。
- **设置对话框**：`showSettingsDialog` → `showIdeModal` 全窗模态（透明遮罩），`SettingsDialog`：左导航（返回、搜索、分节标题「偏好/高级」、可拖宽、可折叠、窄窗抽屉），右页面列；`AppSettings.buildPage` 分派 18 页：
  `general`(1256) · `appearance`(1092) · `models`(3475) · `builtinCore`(286) · `usage`(外部) · `network`(306) · `ssh`(533) · `mobile`(886) · `browser`(391) · `notifications`(260) · `stash`(135) · `accounts`(508) · `customize`(48→CustomizeView) · `language`(75) · `keyboard`(1498) · `updates`(276) · `about`(216) · `dataDirectory`(365)。
- 通用控件在 `settings/pages/settings_widgets.dart`（808 行：`SettingsPage` 布局、`SettingsColors`、开关/下拉/行）与 `settings_dropdown.dart`；设置导入导出在 `settings_transfer.dart`。
- **通知设置**：`notifications.enabled`、`notifications.sound`（microwave/manOhYeah/gulpGulpGulpGulp/none/`system`/文件路径）、`notifications.when`（`unfocused`/`always`）、`notifications.events`（`needsInput`/`finished`）、`tray.enabled`（默认 true）。

---

## 5) 快捷键系统

- **资产格式**（`assets/keymaps/<id>.json` 与数据目录 `keymaps/<id>.json` 相同）：`{"id":"publisher.name","name":"Atom","version":"3.3.0","keybindings":[{"key":..,"mac":..,"win":..,"linux":..,"command":..,"when":..,"args":..}]}`。内置 3 套：Atom、IntelliJ、Sublime（含 LICENSES）。
- **默认键位**：`default_keybindings.dart` 的 `defaultKeybindings`（VS Code 默认键位，BaoCode 有差异如 ⌘J 切聊天）约 80+ 条，另有 chat(66)/workbench(97)/window(14)/IDE 快捷键若干；命令目录 `commandCatalog` 约数百个 `CommandInfo`。
- **解析**：`KeybindingResolver` 合并 `defaults < 扩展 contributed < keymap < 用户 keybindings.json`（用户 `-command` 可解绑），按平台（win/mac/linux）选键，解析 `when`（`KeyChord`/`WhenExpression` 自研移植 VS Code），支持 chord 序列（`ctrl+k ctrl+s`）。`KeybindingService.instance` 启动时 `KeybindingsSync` 监听 `keybindings.json` 与 `baocode.keymap` 设置并热更新；`ComposerSendShortcut`（`chat.composer.sendShortcut` enter/ctrlEnter）也在此联动。
- **自定义**：设置→键盘页（搜索/录制按键对话框/改 when/删除/重置/选 keymap/从 VS Code/Cursor 导入 `VsCodeInstalls`）；`KeybindingsEditingService` 写回 `User/keybindings.json`（保留注释）。stash 全局热键（`StashChannel` 原生 RegisterHotKey）单独在 `stash_page.dart`。
- **依赖**：`KeybindingEntry` 来自 `packages/bao_editor/monaco/flutter/keybinding_entry.dart`（VS Code 移植包），`editor_keybindings.dart` 也来自该包。

---

## 6) 窗口 / 平台能力（Windows）

Windows runner（`windows/runner/`，29 文件 10726 行）是自己大幅改造过的而非模板：
- `main.cpp`：单实例互斥量 `Local\BaoCode.SingleInstance`（第二实例把参数通过 `OpenRequests` 交给首个）；默认窗口 1024×760，最小 client 400×540；居中置屏；启动参数 `--open`/协议链接/`Open with` 标记。
- `win32_window.*`（1112+263）：无边框自绘、`setAppearance`（DWM 深色标题栏）、`setWindowBlur`（Win11 亚克力 backdrop）、全屏、最小尺寸、高 DPI、hit-test 重同步。
- `window_channel.cpp`（1324 行）+ `caption_areas.cpp`：通道 `baocode/window`（每个附加窗口 `baocode/window.<viewId>`）——Dart 侧 `WindowControls` 调用：`setHitTestAreas`（把标题栏按钮/可拖区像素交给系统做 caption）、`setTitleBarDrop`、`setAppearance`、`setWindowBlur`、`setAlwaysOnTop`、`toggleFullScreen`、`windowCommand`（最小化/最大化/关闭/拖拽移动/双击标题栏）、`growWindow`、`corners`、`pickDirectory`/`pickSaveFile`、`open`/`revealInFinder`/`trashItem`、`startFileDrag`/`armFileDrag`/`disarmFileDrag`、剪贴板 `canPaste/hasPasteboardText/readPasteboardText/readPasteboardMarkdown/writePasteboard*`、`showContextMenu`、`setRecentItems`、`setFileMenuTitles/setFileMenuChecked`。
- `app_windows.cpp/.h`（971+250）+ `view_window.cpp`（722）：通道 `baocode/windows`，同引擎多 FlutterView（多窗口），窗口位置记忆、层叠、菜单/托盘窗口列表、`close/hide/minimize/focus/frame/screens`。
- `attention.cpp`（1192）：通道 `baocode/attention`——系统托盘（Shell_NotifyIcon + 托盘菜单 + 开机/前台行为）、Toast 通知、任务栏按钮徽章/闪烁、播放内置/系统/文件声音、选声音对话框。
- `flutter_window.cpp`、`open_requests.cpp`（`baocode/open`）、`drop_target.cpp`/`drag_source.cpp`（`baocode/drop` 文件拖放）、`clipboard_images.cpp`、`context_menu.cpp`（托盘/Shell 右键）、`crash_report.cpp`、`hang_watchdog.cpp`、`log_folder.cpp`（`baocode/logs` 重定向日志目录）、`stash_channel.cpp`（`baocode/stash` 全局热键）、`stash_ocr.cpp`、`login_window.cpp`（`baocode/login_window` WebView2 渠道版登录）、`CMakeLists.txt`（链接 dwmapi/ole32/shell32/uuid/windowscodecs/winmm/dbghelp/runtimeobject/wer/wtsapi32 + 下载 WebView2 SDK 静态库；`/utf-8`、`NOMINMAX`）。
- **Dart 侧通道名全集**：`baocode/window`、`baocode/window.<viewId>`、`baocode/windows`、`baocode/attention`、`baocode/open`、`baocode/drop`、`baocode/logs`、`baocode/stash`、`baocode/login_window`（另有 macOS/Linux 各自的 runner）。
- 平台上其它能力：右键菜单（Windows 注册表 / macOS Finder 扩展）、`code` 命令安装（用户 PATH 下 `code.cmd` / `/usr/local/bin` 脚本）、自动更新（`lib/update/`，非本范围）、远程 SSH/WSL 项目。

---

## 7) 与其它模块的耦合点

`main.dart`/`workbench.dart` import 了 `lib/` 下几乎全部模块。范围内文件强依赖：
- **`packages/bao_editor`**：`textmate_manifest.dart`/`textmate_syntax.dart`（主题与语法高亮数据）、`monaco/vs/.../color.dart`、`color_utils.dart`、`theme.dart`、`color_theme_data.dart`、`workbench_theme_service.dart`（主题服务移植的底座）、`monaco/flutter/keybinding_entry.dart`、`editor_keybindings.dart`、`language_assets.dart`、`editor_document_model.dart`、`editor_surface_controller.dart`（外观页预览）、`textmate/textmate_worker.dart`。**这是主题/键位移植的核心依赖，1t-code 没有对应包**。
- **`packages/bao_remote`**：`local.dart` 的 `AppPaths`（`lib/platform/app_paths.dart` 仅 re-export）、`client.dart`（`SshPrompt`）。
- **`lib/workspace/*`（另一切片）**：`Workspace`（会话/项目/布局/偏好）、`window_controls.dart`（通道封装）、`window_header/*`（自绘标题栏）、`window_header/window_buttons.dart`、`title_bar_double_click.dart`、`islands.dart`、`chat_grid*.dart`、`preference_store.dart`、`project_workspace.dart`、`terminal_deck.dart`。
- **`lib/ide/*`**：`IdeWorkbench`（IDE 工作区）、`IdeColorThemePicker`、`IdeModernUI`、`ide_modal.dart`（设置用）、`ide_notifications.dart`、`ide_button/input/list/hover/menu/quick_input` 等。
- **`lib/chat/*`**、**`lib/extensions/theme_extensions.dart`**（主题扩展，`ai/theme_customizations`）、**`lib/update/*`**、**`lib/usage/*`**、**`lib/search/*`**、**`lib/remote/*`**、**`lib/stash/*`**、**`lib/telemetry/*`**、**`lib/kernel/*`** 等。
- 第三方包（pubspec）：`flutter_svg ^2.3.0`（SVG 图标/品牌）、`path ^1.9.1`、`intl`、`flutter_localizations`、`quill_native_bridge ^11.0.0`（剪贴板 HTML）、`bonsoir`（局域网发现，Mobile）、`clock`、`crypto`、`csslib`、`html`、`xml`、`image`、`super_sliver_list`、`flutter_math_fork`、`markdown`、`mermaid_*`、`pinenacl`、`qr`，以及 workspace 包 `bao_agent/bao_editor/bao_link/bao_markdown/bao_pty/bao_remote/bao_sampler/bao_screen/bao_websearch/bao_xterm/bao_conpty/bao_iroh`、`mermaid_core`。
- 平台条件导入（`if (dart.library.io)`）：大量 `*_io.dart`/`*_stub.dart`，移植到纯桌面目标可只保留 io 分支。

---

## 8) 移植要点与风险

### 8.1 必须整体复制的目录/资产
- Dart：`lib/theme/**`、`lib/l10n/**`（含生成码与 3 个 arb）、`lib/keybindings/**`（除 `vscode_import.dart` 可选）、`lib/settings/**`（`jsonc*.dart`、`user_settings.dart`、`app_settings.dart`、`settings_dialog.dart`、`pages/**`）、`lib/sidebar/**`、`lib/window/**`、`lib/notifications/**`、`lib/tips/**`、`lib/icons/**`、`lib/platform/**`（按需裁剪）、`lib/customize/**`。
- 资产声明（pubspec `flutter.assets`）：`assets/lsp/`、`assets/material_icons/`、`assets/material_icons/icons/`、`assets/codicons/LICENSE`、`assets/icons/`、`assets/model_icons/`、`assets/provider_logos/`、`assets/branding/`、`assets/keymaps/`、`assets/keymaps/LICENSES/`、`assets/sounds/`、`assets/emoji/`、`assets/network/`、`assets/welcome/`、`assets/kernel_host/`；字体 `family: codicon` → `assets/codicons/codicon.ttf`；`generate: true` + `l10n.yaml`。
- Windows：`windows/runner/` 全部 29 文件 + 对应 `windows/CMakeLists.txt`（`BINARY_NAME`、`BrowserBridge`、插件注册表）；`Runner.rc`/资源图标；`windows/runner/CMakeLists.txt` 的额外链接库与 WebView2 下载逻辑（若不做渠道版登录窗可删 `login_window.cpp`/`stash_ocr.cpp`/`BrowserBridge`）。

### 8.2 与 1t-code 环境的直接冲突 / 不可直接用的 API
1. **Material 包不同（最大风险）**：BaoCode 用 `package:flutter/material.dart`（`ThemeData`、`MaterialApp`、`Colors`、`Theme.of`、`ColorScheme`、`InkWell`、`showDialog`、各类 Material 控件），1t-code `gui/` 用 `material_ui ^1.14.0`（pub.dev 上的 Flutter Material 独立包）且架构测试禁止 `package:flutter/material.dart`。移植有两条路：A) 引入一个内部 shim：把 baocode 代码的 `import 'package:flutter/material.dart'` 统一替换为 `package:material_ui/material_ui.dart`（需核对 `material_ui` 是否导出 `ThemeData/ColorScheme/Colors/VisualDensity/TooltipThemeData/ThemeExtension` 等全部所用 API 及版本差异，特别是 `Color.withValues`、`TextScaler`、`AppLifecycleListener` 等较新 SDK API）；B) 放宽 1t-code 架构测试允许 SDK material。**建议先做 A 的 API 差异盘点再决定**，并注意 `buildAppTheme()` 用了 `ColorScheme.fromSeed`、`ThemeData(brightness, fontFamilyFallback, scaffoldBackgroundColor, colorScheme, dividerColor, visualDensity, tooltipTheme, ...)`。
2. **`packages/bao_editor` 依赖**：主题（`WorkbenchThemeService`）与键位（`KeybindingEntry`）强依赖 bao_editor 的 VS Code 移植代码与 TextMate 主题资产（`packages/bao_editor/assets/textmate`）。1t-code 若不复用该包，需要：(a) 把主题服务降级为自研 `AppColors` 常量表（放弃 VS Code 主题扩展/第三方主题），或 (b) 连同 `bao_editor` 相关 monaco/vs/theme 子集一起移植（工作量大、且 bao_editor 是另一个 100% 复刻范围外的包，需与编排确认是否移植）。`AppearanceSettingsPage` 还直接 import bao_editor 的 `EditorDocumentModel/EditorSurfaceController` 做代码字体预览。
3. **`packages/bao_remote` 的 `AppPaths`**（`lib/platform/app_paths.dart` re-export）→ 1t-code 若无此包需自写 `AppPaths.home/dataDir`。
4. **`lib/workspace/*`、`lib/ide/*`、`lib/chat/*`、`lib/extensions/*`、`lib/update/*` 等** 为其它切片/非本范围，`Workbench`/`main.dart` 与它们深度耦合（`Workspace` 59 文件 2.2 万行、`IdeWorkbench` 等），需按编排的整体移植顺序集成，无法单独编译 `workbench.dart`。
5. **flutter_svg**：1t-code `gui/pubspec.yaml` 目前没有 `flutter_svg`（SVG 图标、品牌 logo、material 文件图标都要它），需新增依赖；若禁止新第三方包则要替换为预渲染 PNG 或丢掉这些图标。
6. **Windows runner**：1t-code `gui/windows/` 现有 runner 是模板；BaoCode runner 与 Dart 侧通道完全成对，必须成套移植（`baocode/window`、`baocode/windows`、`baocode/attention`、`baocode/open`、`baocode/drop`、`baocode/logs`、`baocode/stash`、`baocode/login_window`）。若先移植 Dart 外壳而不移植 runner，`WindowControls` 多数方法已 `catch MissingPluginException` 静默降级，但 `WindowHeader` 的 `setHitTestAreas` 不生效会导致 Windows 上标题栏不能拖拽/按钮失效——必须同时移植 `window_channel.cpp`+`caption_areas.cpp`+`win32_window.cpp` 或在 Dart 侧禁用 `drawsHeader` 回退系统标题栏。
7. **字号/缩放 API**：`TextScaler`、`MediaQuery.withClampedTextScaling`/`copyWith(textScaler:)`、`AppLifecycleListener`、`ViewCollection`、`runWidget`、`Color.withValues`、`FontFeature`/`dart:ui` 新 API — 需要 Flutter 3.27+/3.29+；1t-code 目标为 Flutter 3.50.4（高于 baocode 的 sdk ^3.13.4），兼容性应无问题，但 `material_ui` 的 API 面需核对。
8. **平台专属文件**：`platform/shell_command_io.dart`、`context_menu_io.dart`、`data_dir.dart`、`app_binding.dart`、`linux_code_fonts.dart` 含 Windows/macOS/Linux 分支；`app_binding.dart` 仅 macOS 剪贴板路径特殊；`_roundCorners` 仅 Linux。纯 Windows 移植可简化但保留接口。
9. **l10n 规模**：en 6971 键（生成 3596 个 getter/方法），全部 18 个设置页与外壳强依赖 `context.l10n`；1t-code 现有 l10n 体系需评估是整套复用 ARB 还是映射到现有体系。zh/vi 仅约 64% 翻译，其余回落英文——若要求完整中文界面需补译。
10. **`lib/customize/` 属于 Claude Code 定制 UI**（非主题定制），依赖 `~/.claude` 文件系统与内核插件体系；1t-code 若无 Claude Code 内核概念，可先不移植或改为纯展示。
11. **`lib/l10n/app_localizations*.dart` 是生成码**（约 7.3 万行），移植时应带 ARB 重新 `flutter gen-l10n`，不要手改。
12. **主题视觉复杂度**：`optical/*`（约 4500 行）+ `ThemeSurfaceStyle` 仅在 `Obsidian Indigo` 启用的高端光学表面；1t-code 若要 100% 复刻需连同主题资产（`Bao Dark`/`Bao Light`/`Obsidian Indigo` 的 JSON 颜色表，位于 `packages/bao_editor/assets/textmate`）一起移植，否则默认主题无法还原。
13. **无状态管理库**：1t-code 有自己的 `AppScope`/`AppController`（InheritedNotifier）体系；BaoCode 的全局单例（`Workspace`、`WorkbenchThemeService.instance`、`KeybindingService.instance`、`IconRegistry.instance`）在 `main()` 里集中装配 `followSettingsFiles()`，移植时可在 1t-code 组合根做等价装配。
14. **a11y 注意**：BaoCode 在 Windows 上 `ExcludeSemantics` 整体关闭语义树（历史 Flutter bug 规避）；1t-code 的 a11y 测试/规范若要求语义，不要复制这段规避。
