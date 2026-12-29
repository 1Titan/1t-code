# D08 平台与数据（D08-platform-data）

## 1. 概述与职责

D08 是 1t-code 的基础设施层，负责应用运行所依赖的平台适配、用户数据目录、设置持久化、自动更新、渠道门禁、代码托管平台（forge）账号、系统通知/注意力服务、匿名遥测，以及被各领域复用的 `lib/base` 共享 UI 工具。

核心职责：

- 解析并恢复用户数据目录（默认 `~/.1t-code`，Windows 为 `%USERPROFILE%\.1t-code`），提供 VS Code 风格的数据布局（`User/`、`state/`、`logs/`、`cache/`、`secrets/`、`extensions/`、`browser/`、`images/`、`workspaces/`、`checkpoints/`、`servers/`、`pastes/` 等）。
- 以 JSONC 方式读写 `User/settings.json`、`keybindings.json`、`argv.json` 与 `state/storage.json`，保留用户注释与格式，并提供设置导入/导出。
- 管理版本清单拉取、SHA-256 与 Ed25519 签名校验、下载、安装与重启更新（F06）。
- 承载渠道构建的门禁与首次配置、渠道站点账号登录与适配器。
- 提供 GitHub/GitLab/Gitee/GitCode 的账号与 REST API 访问能力。
- 提供系统通知、托盘/Dock 提示与提示音，以及按日聚合、可关闭的遥测上报。
- 向所有领域提供 `lib/base` 下与平台无关的通用 UI/数据小工具（URI、取消令牌、平滑滚动、步进时钟等）。

## 2. 范围（目录/文件/包清单表）

统计口径：`lib/` 下 8 个子目录共 123 个 `.dart` 文件、约 36957 行（不含 `test/`）。

| 目录 | 文件数 | 约行数 | 说明 |
| --- | ---: | ---: | --- |
| `lib/platform` | 30 | 3460 | 数据目录、平台绑定、日志、shell 命令安装、桌面/本地路径、SVG/上下文菜单等平台适配（含 `*_io.dart` / `*_stub.dart` 条件实现） |
| `lib/settings` | 40 | 21744 | JSONC 解析与文件监听、用户设置、数据目录迁移服务与恢复页、设置对话框及 `lib/settings/pages/` 下 30 个设置页 |
| `lib/update` | 11 | 2262 | 版本比较、更新清单与签名、更新服务/控制器、存储、平台安装器 |
| `lib/channel` | 14 | 3492 | 渠道构建门禁 `channel_gate.dart`、渠道配置与欢迎页、`lib/channel/account/` 账号登录与 newapi/sub2api 适配器 |
| `lib/forge` | 7 | 2962 | Forge 地址/引用解析、REST API、账号（设备码/令牌，令牌存入系统钥匙串）、视图 |
| `lib/notifications` | 6 | 794 | 注意力服务、宿主托盘/图标、设置、提示音 |
| `lib/telemetry` | 5 | 356 | 遥测服务、存储、平台 HTTP 发送（io/stub） |
| `lib/base` | 10 | 1887 | 跨领域共享 UI 工具与 VS Code 移植工具（URI、取消令牌、滚动、时钟、选择容器等） |

主要文件清单：

- `lib/platform/`：`data_dir.dart`、`app_paths.dart`、`app_binding.dart`、`app_platform.dart`、`desktop_dir.dart`、`desktop_dir_io.dart`、`event_log.dart`、`error_log.dart`、`shell_command.dart`、`shell_command_io.dart`、`shell_command_stub.dart`、`child_process_registry.dart`、`open_requests.dart`、`held_keys.dart`、`local_paths.dart`、`local_paths_io.dart`、`native_path.dart`、`native_md_clipboard.dart`、`context_menu.dart`、`context_menu_io.dart`、`context_menu_stub.dart`、`svg_styles.dart`、`svg_file.dart`、`svg_color_scheme.dart`、`windows_build.dart`、`windows_build_io.dart`、`memory_budget.dart`。
- `lib/settings/`：`user_settings.dart`、`app_settings.dart`、`settings_dialog.dart`、`data_dir_service.dart`、`data_dir_startup.dart`、`jsonc.dart`、`jsonc_file.dart`、`settings_transfer.dart`、`app_locale.dart`、`shell_command_actions.dart`；设置页 `lib/settings/pages/general_page.dart`、`models_page.dart`、`appearance_page.dart`、`keybindings_page.dart`、`data_dir_page.dart`、`updates_page.dart`、`notifications_page.dart`、`accounts_page.dart`、`channel_account_page.dart`、`language_page.dart`、`network_page.dart`、`ssh_page.dart`、`mobile_page.dart`、`browser_page.dart`、`customize_page.dart`、`stash_page.dart`、`builtin_core_page.dart`、`about_page.dart`、`diagnostics_dialog.dart`、`settings_widgets.dart`、`settings_dropdown.dart`、`settings_transfer_group.dart`、`model_dialogs.dart`、`model_display_names_dialog.dart`、`codex_import_dialog.dart`、`upstream_import_dialog.dart`、`claude_settings_guard_dialog.dart`、`featured_upstreams_strip.dart`、`network_test_view.dart`、`stash_hotkey_field.dart`。
- `lib/update/`：`update_service.dart`、`update_controller.dart`、`update_manifest.dart`、`update_signature.dart`、`update_store.dart`、`update_settings.dart`、`update_io.dart`、`update_platform.dart`、`installer_io.dart`、`installer_stub.dart`、`version.dart`。
- `lib/channel/`：`channel_gate.dart`、`channel_setup.dart`、`channel_setup_io.dart`、`channel_setup_platform.dart`、`channel_setup_stub.dart`、`channel_setup_welcome.dart`；账号子目录 `lib/channel/account/channel_account.dart`、`account_api.dart`、`account_send.dart`、`account_send_io.dart`、`account_send_stub.dart`、`login_window.dart`、`newapi_adapter.dart`、`sub2api_adapter.dart`。
- `lib/forge/`：`forge_api.dart`、`forge_accounts.dart`、`forge_address.dart`、`forge_ref.dart`、`forge_io.dart`、`forge_io_stub.dart`、`forge_view.dart`。
- `lib/notifications/`：`attention_service.dart`、`attention_host.dart`、`attention_settings.dart`、`notification_sound.dart`、`system_sounds_io.dart`、`system_sounds_stub.dart`。
- `lib/telemetry/`：`telemetry_service.dart`、`telemetry_store.dart`、`telemetry_platform.dart`、`telemetry_io.dart`、`telemetry_stub.dart`。
- `lib/base/`：`uri.dart`、`cancellation.dart`、`give_way_row.dart`、`mouse_navigation.dart`、`quiet_view.dart`、`safe_selection_indexes.dart`、`shown_when_ready.dart`、`smooth_scroll.dart`、`step_clock.dart`、`tooltip_scroll.dart`。
- 外部包依赖：`packages/bao_remote/lib/local.dart`（被 `lib/platform/app_paths.dart` 再导出 `AppPaths`）。

## 3. 关键文件

- `lib/platform/data_dir.dart` — 数据目录解析与布局（`resolveDataDirectory`、`DataDirectory.defaultPath` 默认 `~/.1t-code`、`ONE_T_DATA_DIR`/`BAOCODE_DATA_DIR`、`config-dir.json` 指针、`DataDirectorySource` 来源枚举）。
- `lib/platform/app_paths.dart` — 再导出 `package:bao_remote/local.dart` 的 `AppPaths`，统一应用路径常量。
- `lib/platform/app_binding.dart` — `AppBinding` 自定义 Flutter binding，在 macOS 上通过窗口探测剪贴板是否有文本以避开主线程阻塞。
- `lib/platform/event_log.dart` — `EventLog` 事件日志（`logs/events.log`，单次打开不逐行 flush，超限滚动为 `events.1.log`，记录启动/退出/崩溃前后事件）。
- `lib/platform/error_log.dart` — `ErrorLog` 未处理错误日志（`logs/errors.log`，重复错误按次数折叠，限制栈行数与文件大小）。
- `lib/settings/user_settings.dart` — `UserSettings`（`User/settings.json`）、`ArgvSettings`（`argv.json` 语言）、`GlobalStorage`（`state/storage.json`）与 `SettingsFiles` 单例装配。
- `lib/settings/data_dir_startup.dart` — `recoverDataDirectory` 与 `DataDirectoryRecoveryApp`：数据目录不可用时在正式 UI 之前提供重试/临时默认/另选目录。
- `lib/settings/app_settings.dart` — `AppSettings` 设置对话框装配，汇总键绑定、模型、渠道、Forge、更新、主题等设置页。
- `lib/update/update_service.dart` — `UpdateService`：检查更新、拉取清单、下载、校验（SHA-256/Ed25519）、状态机与跳过/强制更新策略。
- `lib/update/update_controller.dart` — `UpdateController`：面向 UI 的“重启以更新”流程、通知提示、变更日志链接与退出前安装。
- `lib/update/update_manifest.dart` — `UpdateManifest`、`UpdateAsset`、`UpdateUrlPolicy`：清单解析与允许的下载来源校验（纯 Dart，亦供发布工具复用）。
- `lib/update/update_signature.dart` — `UpdateSignature` 与内置 Ed25519 公钥 `updatePublicKey`，签名覆盖版本/平台/大小/SHA-256。
- `lib/update/installer_io.dart` — `platformUpdates` 与各平台 `UpdateInstaller` 实现（Windows/macOS/Linux 下载并准备安装）。
- `lib/channel/channel_gate.dart` — `ChannelGate`：渠道版应用首次配置、站点列表查询与登录门禁状态机（`ChannelStage`）。
- `lib/base/uri.dart` — 移植自 VS Code 的 `VsUri`（scheme/authority/path/query/fragment 解析与 JSON 序列化），跨领域共享。

## 4. 核心组件与数据流

### 4.1 数据目录与布局（`lib/platform/data_dir.dart`）

`resolveDataDirectory()` 按以下优先级确定目录并返回 `DataDirectoryResolution`：

1. 环境变量 `ONE_T_DATA_DIR`（兼容 `BAOCODE_DATA_DIR`）。
2. `~/.1t-code/config-dir.json`（`DataDirectoryPointer`，用户迁移数据后的指针）。
3. 平台默认位置 `DataDirectory.defaultPath`（`%USERPROFILE%\.1t-code` 或 `~/.1t-code`）。

目录由 `ONE_T_DATA_DIR`/指针指定但不可用时（盘符失效、指针解析失败），`main.dart` 调用 `recoverDataDirectory(resolution)` 显示 `DataDirectoryRecoveryApp`，由用户选择重试、本次临时使用默认目录或另选目录（写入指针），默认目录绝不未经询问直接使用。数据布局与 VS Code 用户数据目录一致：`User/{settings.json,keybindings.json,lsp.json}`、`argv.json`、`state/storage.json`、`logs/{errors.log,events.log}`、`checkpoints/`、`workspaces/`、`cache/`、`pastes/`、`extensions/`、`browser/`、`images/`、`secrets/`、`servers/`、`language-packs/`、`keymaps/`。

设置迁移由 `lib/settings/data_dir_service.dart` 的 `DataDirectoryService` 完成：检查目标目录（`DataDirectoryContents.empty/baocodeData/other`）、复制与校验、重链接、保留/清理旧数据。运行期设置页 `lib/settings/pages/data_dir_page.dart` 调用该服务。

### 4.2 设置与 JSONC 持久化（`lib/settings/`）

- `lib/settings/jsonc.dart` 移植自微软 `jsonc-parser` 3.3.1，支持注释与尾逗号，就地编辑并保留用户格式/注释，负责 `modifyJsonc`、`parseJsonc` 等。
- `lib/settings/jsonc_file.dart` 封装带防抖写入与监听的 JSONC 文件；`UserSettings` 以点分键（如 `"workbench.colorTheme"`）读写 `settings.json`。
- `ArgvSettings` 在首帧前读取 `argv.json` 中的 `locale`（`app_locale.dart` 实现 `LocaleStorage`）。
- `GlobalStorage` 存储跨运行状态（如更新跳过版本、遥测安装 ID），定义在 `state/storage.json`。
- `SettingsFiles` 单例持有 `UserSettings`、`ArgvSettings`、`GlobalStorage` 等；`AppSettings`（`app_settings.dart`）与 `lib/settings/settings_dialog.dart` 把这些能力接到设置 UI。
- `lib/settings/settings_transfer.dart` 导出/导入 `baocode-settings.json`（设置、键绑定，可选密钥），机器特有键（如 Claude 路径）不随迁。
- 平台日志：`ErrorLog` 与 `EventLog` 写入 `logs/`，被诊断包与设置页（`lib/settings/pages/diagnostics_dialog.dart`、`updates_page.dart`）使用。

### 4.3 自动更新（`lib/update/`）

`lib/main.dart` 通过 `platformUpdates(...)` 构造平台后端与安装器，再创建 `UpdateService`（配置 `UpdateBackend`、`UpdateStore`、`UpdateInstaller`、当前 `AppVersion`）。`UpdateService` 负责：读取 `update.mode`（`update.settings.dart`：`automatic`/`manual`/`none`）、拉取 `update-manifest.json`、按 `UpdateUrlPolicy` 校验来源、比较 `AppVersion`、选择平台资产、下载并校验大小与 SHA-256、用 `UpdateSignature` 验证 Ed25519 签名。`UpdateController` 负责“重启以更新”的交互与退出前安装，状态经 `GlobalUpdateStore` 持久化到 `state/storage.json`。清单与签名模块为纯 Dart（无 Flutter 依赖），被 `tool/release_manifest.dart` 复用。

### 4.4 渠道门禁与 Forge（`lib/channel/`、`lib/forge/`）

- `ChannelSetup`（`channel_setup.dart`）记录渠道归属（`ChannelAttribution`：channel/referrer/direct/none）与首次配置状态（`GlobalChannelSetupStore` 存 `state/storage.json` 的 `channel.setup`/`channel.attribution`）；`ChannelGate` 依 `ChannelStage` 推进 setup→finding→offline/unavailable/signIn/ready。
- `lib/channel/account/` 提供渠道账号登录窗口与 API，适配 `newapi_adapter.dart`、`sub2api_adapter.dart`，按 `ChannelAccountSite` 的协议（anthropic/openai-chat/openai-responses）接入模型。
- `lib/forge/forge_ref.dart` 从链接和 Git 远程地址识别 GitHub/GitLab/Gitee/GitCode 的仓库与 issue/MR（不联网）；`forge_api.dart` 调用各平台 REST API；`forge_accounts.dart` 管理设备码 OAuth 或用户令牌，令牌存入系统钥匙串（`SecretStore`）。

### 4.5 通知与遥测（`lib/notifications/`、`lib/telemetry/`）

- `AttentionService` 监听 `Workspace` 与内核事件：代理提问/给出计划（`needsInput`）或结束回合（`finished`）时，在用户未注视时发送系统通知与提示音、Dock 弹跳/任务栏闪烁，并维护应用图标计数与托盘菜单；`AttentionHost` 与 `system_sounds_io.dart` 承担平台侧。
- `TelemetryService` 按 UTC 日聚合活跃天，生成随机安装 ID，存放在 `GlobalStorage`（`telemetry.installId`、`telemetry.lastActiveDay`、`telemetry.pendingDays`），通过 `telemetry_io.dart` 的 HTTP 发送；`telemetry_stub.dart` 为无 IO 环境桩实现。

### 4.6 跨领域共享 UI 工具（`lib/base/`）

`lib/base/` 不是单个业务模块，而是被 D01/D02/D04 等领域共同依赖的通用小工具层：`uri.dart`（VS Code `VsUri`）、`cancellation.dart`（`CancellationToken`/`CancellationTokenSource`）、`smooth_scroll.dart`、`step_clock.dart`、`give_way_row.dart`、`quiet_view.dart`、`safe_selection_indexes.dart`、`shown_when_ready.dart`、`tooltip_scroll.dart`、`mouse_navigation.dart`。它不读写数据目录，也不含平台 IO。

## 5. 依赖关系

按固定依赖表，D08 依赖：

- D02（对话与模型）：`lib/notifications/attention_service.dart` 引用 `lib/chat/chat_models.dart`；`lib/forge/forge_accounts.dart` 使用系统钥匙串 `SecretStore`。
- D03（内核与协作）：`attention_service.dart` 引用 `lib/kernel/kernel_types.dart` 的内核事件类型。
- D06（远程与网络）：`lib/platform/app_paths.dart` 再导出 `packages/bao_remote/lib/local.dart` 的 `AppPaths`。
- D10（构建与发布）：更新清单与签名格式与 `tool/release_manifest.dart`、CI 发布清单共享（`update_manifest.dart`、`update_signature.dart`、`version.dart` 均为纯 Dart），渠道/渠道构建常量与发布构建对齐。

被以下领域依赖（均在其 `dependencies` 中列出 D08）：

- D01（`main.dart` 启动装配数据目录、恢复页、设置、更新控制器、遥测、注意力服务、日志）
- D02（设置中的模型提供方、钥匙串）
- D03（插件/内核配置写入数据目录、日志）
- D04（编辑器设置、JSONC、主题/键绑定持久化）
- D06（设置项与共享路径）
- D07（浏览器记录/截图落盘到数据目录）
- D09（引擎宿主读取配置与日志）
- D10（发布清单/版本工具共用纯 Dart 模块）

D05 未在固定依赖表中依赖 D08。

## 6. 扩展点与风险/已知环

- **跨领域共享 UI 工具**：`lib/base/` 被多个领域直接引用，修改其接口（如 `VsUri`、`CancellationToken`）会影响 D01/D02/D04 等，需要全局回归；它在架构上归入 D08 基础设施层，但语义上是“无状态工具库”。
- **平台条件实现**：`lib/platform/`、`lib/channel/`、`lib/forge/`、`lib/notifications/`、`lib/telemetry/` 中大量使用 `*_io.dart` / `*_stub.dart` 条件导入（web/无 IO 环境走 stub），新增平台能力必须成对提供实现与桩，避免 Web 构建失败。
- **数据目录迁移风险**：`DataDirectoryService.migrate` 涉及跨卷复制、重试（`retryWhileInUse`）、校验与 `secrets/` 权限收紧；指针文件损坏会导致恢复页流程，需保持 `DataDirectory.markers`（`User`、`state`、`argv.json`）判定一致。
- **JSONC 体积与兼容性**：`lib/settings/jsonc.dart` 约 1463 行，是移植代码，注释/尾逗号边界行为需与 VS Code 保持一致；`settings_transfer.dart` 的 `machineKeys` 需随新机器特有设置同步维护。
- **自动更新安全边界**：更新信任链依赖 `UpdateUrlPolicy`（允许的 GitHub 来源）、SHA-256 与 Ed25519 签名；默认 `defaultManifestUrl` 可被 `ONE_T_UPDATE_URL` 覆盖，调试构建在没有自托管 URL 时不启用更新（`platformUpdates` 返回 null）。`installer_stub.dart` 在不支持的平台保证安全降级。
- **渠道构建默认关闭**：`ChannelSetup` 中的页面 URL、客户端 ID 等常量为空，只有 `BAOCODE_CHANNEL` 构建配置后才启用；`ForgeAccounts` 的 GitHub/GitLab 设备流客户端 ID 默认也为空，未配置时仅能用个人令牌。
- **日志与隐私**：`EventLog` 明确只记录发生了什么、不记录用户文本/标题；`TelemetryService` 依赖用户设置开关，扩展遥测字段时需遵守同一隐私约束。
- **已知环**：D08 自身无环；它与 D02、D03、D10 存在跨层双向依赖（D02/D03/D10 在其依赖表中列 D08，而 D08 的依赖表列它们），这是固定依赖表允许的组合，不代表运行时初始化环（运行时 `main.dart` 按数据目录→设置→更新/遥测顺序装配）。

## 7. 交互流程

### F01 应用启动与数据目录解析（D10→D08）

原生 Runner 启动 Dart `main` 后，D08 依次完成：`resolveDataDirectory()` 确定 `~/.1t-code`（或 `ONE_T_DATA_DIR`/`config-dir.json` 指向的目录），失败时经 `recoverDataDirectory()` 进入恢复页；随后初始化 `ErrorLog`/`EventLog` 与崩溃监控，加载并监听 `SettingsFiles`（`User/settings.json`、`argv.json`、`state/storage.json`），读取 `argv.json` 的界面语言；再交由 D02/D03 等初始化网络代理、内核插件与工作区，最后 `runApp` 启动工作台；`UpdateService`、`TelemetryService`、`AttentionService`、LinkHost、Bots 等在后台启动。

### F06 自动更新与发布（D10→D08）

CI `release.yml` 与 `tool/release_manifest.dart` 生成签名清单（`update-manifest.json`），内含各平台资产的大小、SHA-256 与 Ed25519 签名；D08 的 `UpdateService` 拉取清单并按 `UpdateUrlPolicy` 校验来源，比较 `AppVersion`，下载后校验 SHA-256 与 `UpdateSignature`；D01 的设置页（`lib/settings/pages/updates_page.dart`）或应用通知触发 `UpdateController` 的“重启以更新”，退出前由 `UpdateInstaller`（`installer_io.dart`）准备并安装，重启后由 `takeUnfinishedInstall()` 收尾。

### 其他流程关联

- F02 中会话与用量的持久化写入数据目录（D08 提供目录/存储基础）。
- F08 内核插件安装将插件写入数据目录（D08 数据目录布局）。
