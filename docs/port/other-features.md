# other-features — 其余 lib 子模块与仓库资源侦察（bc-recon-features）

源仓库：`D:\31702\baocode`（BaoCode v2.0.19）。只读侦察，目标仓库 `D:\31702\1t-code`。
统计口径：`find lib -name '*.dart'` 与 `cat | wc -l`（2026-12-28 实测）。`lib/` 共 **1120 个 Dart 文件、580,923 行**（含 `flutter gen-l10n` 生成的 4 个文件 75,121 行；扣除后手写约 505,802 行）。

## 1. lib 顶层目录全量清单（36 目录 + 2 文件，100% 覆盖）

“归属”指负责详细侦察的文档（见同目录其他侦察产出）；本文件对 usage、diagnostics 为唯一归属，并对其余模块做交叉核实。

| 目录/文件 | dart 文件 | 行数 | 职责 | 归属文档 |
|---|---|---|---|---|
| `lib/usage/` | 27 | 18,537 | 用量账本、价格、计量、配额、用量 UI | **本文件**（唯一） |
| `lib/diagnostics/` | 10 | 2,172 | 卡顿/输入延迟/事件日志/崩溃报告/诊断上传 | **本文件**（唯一） |
| `lib/forge/` | 7 | 2,942 | GitHub/GitLab/Gitee/GitCode 客户端与 OAuth 设备流账号 | 本文件（agent-core 亦有索引） |
| `lib/debug/` | 34 | 14,849 | VS Code 兼容 DAP 调试服务/会话/模型/UI（移植版） | 本文件 + agent-core / editor-ide |
| `lib/images/` | 4 | 1,612 | `generate_image` 工具、图片步骤 UI、JPEG 压缩 | 本文件 + chat |
| `lib/icons/` | 17 | 3,828 | 项目图标（emoji/codicon/品牌/上传/站点图标）与选择器 | 本文件 + shell-ui |
| `lib/l10n/` | 6(+3 arb) | 75,800（含生成 75,121） | 多语言 ARB（en/zh/vi）与生成类、命令标题本地化 | 本文件 + shell-ui |
| `lib/tips/` | 6 | 1,887 | 首次设置清单/功能提示/欢迎弹窗/GitHub star 提示 | 本文件 + shell-ui / chat |
| `lib/telemetry/` | 5 | 371 | 按日匿名使用报告（安装 id + 版本/系统） | 本文件 + platform-native |
| `lib/notifications/` | 6 | 794 | Agent 需输入/结束通知、声音、托盘/弹跳、设置项 | 本文件 + shell-ui / platform-native |
| `lib/base/` | 10 | 1,887 | 通用小件：CancellationToken、VsUri、平滑滚动、mouse null 等 | chat（部分）/ editor-ide |
| `lib/bash_exe/` | 4 | 913 | Bash 可执行解析与启动（Windows Git Bash 等） | editor-ide |
| `lib/bots/` | 14 | 6,236 | Bot/群组/Orchestrator 监视与工具 | agent-core |
| `lib/browser/` | 19 | 14,480 | 内置浏览器桥、动作/拦截/工具 | platform-native |
| `lib/channel/` | 14 | 3,418 | 发布渠道/账号/引流来源（setup、account site、edition） | agent-core |
| `lib/chat/` | 158 | 75,784 | 对话/编辑器/输入区/附件/Markdown 视图/侧栏面板 | chat |
| `lib/customize/` | 18 | 12,024 | 外观/界面自定义 | shell-ui / editor-ide |
| `lib/extensions/` | 23 | 7,237 | VS Code 扩展（VSIX）清单/宿主适配/OpenVSX | editor-ide |
| `lib/ide/` | 300 | 121,655 | IDE 模式：workbench、编辑器、LSP、终端、调试宿主、面板 | editor-ide |
| `lib/kernel/` | 104 | 43,143 | Kernel 插件运行时/Claude Code/Codex 等 agent 内核接入 | agent-core |
| `lib/keybindings/` | 13 | 6,593 | 快捷键服务、默认键位、chat/window 键位 | shell-ui |
| `lib/link/` | 13 | 8,126 | 手机互联（Link）配对/中继/协议 | platform-native |
| `lib/models/` | 62 | 21,102 | 模型 provider 抽象、本地代理、图片 API、密钥存储 | agent-core |
| `lib/network/` | 8 | 1,709 | 网络代理覆盖/Http 客户端 | agent-core |
| `lib/orchestrator/` | 13 | 14,619 | 多 agent 编排面板与协议 | agent-core |
| `lib/platform/` | 30 | 3,450 | 平台判定、DataDirectory、EventLog、原生通道 | platform-native / shell-ui |
| `lib/remote/` | 31 | 16,780 | SSH/远程工作区、远程服务 | platform-native |
| `lib/search/` | 5 | 1,294 | 全局搜索/快速打开后端 | editor-ide |
| `lib/settings/` | 40 | 21,753 | 设置数据模型、设置对话框与各设置页 | shell-ui |
| `lib/sidebar/` | 4 | 8,106 | 侧栏（项目/会话/Stash/Forge 条目/托盘状态） | shell-ui |
| `lib/stash/` | 26 | 17,567 | Stash 便签/草稿、issue 关联、forge 视图 | chat |
| `lib/swarm/` | 1 | 25 | 仅 `export` `bao_remote` 的 Swarm 类型 | agent-core |
| `lib/theme/` | 24 | 14,735 | 主题、codicon/svg 图标、配色与光学样式 | shell-ui |
| `lib/update/` | 11 | 2,214 | 版本比较、自更新、版本号 | platform-native |
| `lib/window/` | 5 | 2,848 | 窗口 host、标题栏/element | shell-ui |
| `lib/workspace/` | 46 | 22,253 | 工作区/项目、偏好存储、会话工具、窗口控件 | shell-ui / editor-ide |
| `lib/main.dart` | 1 | 1,400 | 应用入口与全局初始化（UsageLedger/Telemetry/Diagnostics 等） | shell-ui / overview |
| `lib/workbench.dart` | 1 | 6,780 | 主工作台（聊天/IDE 双模式、服务注册、面板） | shell-ui / overview |

顶层无 `lib/commands/` 目录（命令在 `lib/ide/ide_commands.dart`、`lib/keybindings/`、`lib/l10n/command_titles.dart`）。

## 2. 本文件负责模块详解

### 2.1 usage（`lib/usage/`，27 文件 18,537 行；数据核心 + 3 个 UI 页面）
- **职责**：记录每次模型调用（模型、upstream、tokens、缓存、成本、TTFT、耗时、请求类别、agent/子代理、配额快照），按日存储，供侧栏“用量”页、设置“用量”页、turn footer 与 agent 工具查询。
- **核心文件**：
  - `usage_record.dart`(981)：`UsageCall`、`UsageClass`、tokens/成本字段。
  - `usage_ledger.dart`(1420)：`UsageLedger` 单例（`current`）；设置键 `usage.enabled`、`usage.detailed`、`usage.retentionDays`（默认与可选 `[7,30,90,180,365,0]`）、`usage.trace`、`usage.traceDefaultOnMigrated`；过期裁剪 `prune()`；把 storage 适配到 `files.settings/storage`。
  - `usage_storage_io.dart`(1298)：`UsageFiles` 实现 `UsageStorage`/`SessionUsageStorage`。磁盘布局 `<DataDirectory>/usage/`：`<yyyy-MM-dd>.jsonl` 每日追加（文件锁）、`index.json`（会话→日期索引）、`sessions/<hash>.{meta,jsonl,cost}` 分片缓存。另有 `usage_storage_stub.dart`（web）。
  - `usage_capture.dart`(934)：`UsageHeaders`（Claude Code 请求头 `x-claude-code-request-class` 等）、`UsageScope`、`UsageRequestInfo`、`UsageMeter`（对本地模型代理流量计量）。
  - `usage_prices.dart`(1162)：`UsagePrices.current`，`ModelPrice` 支持 tier/时间段（峰谷）/service tier/地域/工具调用附加费/日期版本；设置键 `usage.prices`（`{"<upstream>/<model>": {...}}`）及 `usage.upstreamRates`；成本计算。
  - `usage_query.dart`(627)：`UsageFilter`、`UsageRange`、按时间/上游/模型/请求类/会话/agent 聚合。
  - `claude_usage_meter.dart`(854)：从 Claude Code CLI 输出（assistant/stream_event/result/modelUsage）读流量外调用，记录 TTFT、配额读数。
  - `agy_usage_meter.dart`(311)：Antigravity 等 `claude-stream`/events 型 ACP 内核插件按轮计量。
  - `usage_quota.dart`(121)：`UsageQuotaWindow`/`UsageQuota` 计算 Claude plan 5h/周限额占比。
  - `usage_trace.dart`(298)：请求链路跟踪（方法/URL/头/请求体/SSE 事件），仅 `usage.trace` 开启时保存。
  - `usage_tools.dart`(769)：agent MCP 工具 `mcp__baocode__usage_report`、`mcp__baocode__model_prices`；`UsageTools.start()` 在 `workbench.dart:785` 调用。
  - `usage_skill.dart`(72)：写出用户技能 `<config>/skills/baocode-usage/`（带 marker，可被用户修改/删除）。
  - UI `ui/`：`conversation_usage_view.dart`(580) 侧栏会话用量页（`SidePanelSection.usage`，见 `lib/chat/side_panel/side_panel_view.dart:724`）；`usage_dashboard.dart`(758) `UsageSettingsPage`（`SettingsSection.usage`，见 `lib/settings/app_settings.dart:201`）；其余 `usage_calls/charts/context/breakdown/sections/filters/styletrace_view/prices_card/quota_section/plugin_accounts_section`。
- **集成点**：`lib/main.dart:746-752` 初始化 `UsageLedger.current`（`<data>/usage`）与 `UsagePrices.current`；`lib/chat/chat_history_view.dart`、`lib/chat/widgets/turn_footer.dart`、`lib/chat/panels/context_usage_panel.dart`、`lib/settings/app_settings.dart`、`lib/workspace/session_tools.dart`、`lib/models/proxy/model_proxy.dart`、`lib/kernel/claude_code/*`。依赖 `l10n`、`theme`、`ide` UI 组件、`chat` 组件、`kernel/plugins`、`models/model_icons`。
- **测试**：`test/usage/` 13 文件（含 `usage_ledger_test.dart`、`usage_prices_test.dart`、`usage_pricing_rules_test.dart`、`usage_proxy_test.dart`、`claude_usage_meter_test.dart`、`agy_usage_meter_test.dart`、`usage_shots_test.dart`）+ 顶层 `test/usage_panel_test.dart`。

### 2.2 diagnostics（`lib/diagnostics/`，10 文件 2,172 行；纯观测，无 UI）
- **职责**：记录性能/输入/生命周期事件到 `logs/events.log`（`lib/platform/event_log.dart`，按 1MB 轮转为 `events.1.log`），采集系统崩溃报告，打包日志/minidump 上传到 `https://stats.baocode.dev/v1/diagnostics`。
- **文件**：
  - `frame_watch.dart`(611)：`FrameWatch` 记录慢帧（`slow` 阈值）、`JankWindow`、`PresentStallTracker`；`FrameWatch.start()`（`main.dart:210`），`counts[workspace]` 注入（`main.dart:342`）。
  - `key_watch.dart`(191)：`KeyWatch` 记录输入到文本字段前被应用阻塞的按键（`keys` 事件）；`start()`（`main.dart:211`）。
  - `app_event_watch.dart`(169)：`AppEventWatch` 记录前后台、视图增删/焦点、低内存、engine 未绘制视图；`start()`（`main.dart:209`）。
  - `input_lag.dart`(132)：`InputLag` 记录慢输入（`input` 事件，如搜索）。
  - `jank_sample.dart`(129)：`JankSampler` 平台采样（macOS `/usr/bin/sample`；Win/Linux 用 `package:bao_sampler` 每 20ms），符号化脚本 `tool/symbolize_jank_sample.dart`。
  - `crash_reports.dart`(276)：`CrashReport` 收集 macOS `.ips`/spindump `.hang/.spin`、Windows WER `Report.wer`（`AppCrash_baocode.exe_*`/`AppHang_*`）、Linux 无。
  - `exit_watch.dart`(75)：`watchExit(logsDir)`：SIGTERM/SIGHUP 等信号写退出原因，Linux `installCrashHandler`。
  - `hang_watch.dart`(74)：`baocode/logs` MethodChannel 与 Windows runner / macOS `HangWatchdog.swift` 共享 logs 目录（`shareLogsFolder`）。
  - `diagnostics_bundle.dart`(237)：`DiagnosticsLog`/`DiagnosticsBundle`，每文件一个 gzip member 的 tar 包 + 大小上限，含 minidump。
  - `diagnostics_upload.dart`(278)：`DiagnosticsUploader.platform()`（`main.dart:504`）、`defaultUrl`、失败枚举 `DiagnosticsFailure`、已上传 id。
- **UI 入口**：设置 → Updates → Upload…：`lib/settings/pages/diagnostics_dialog.dart`（`showDiagnosticsDialog`，`workbench.dart:1207-1214` 的错误页也可打开）。
- **依赖**：`platform/event_log.dart`、`platform/data_dir.dart`、`platform/app_platform.dart`、`keybindings`、`telemetry_io`(abiArch)、`update/version`、`package:bao_sampler`、`package:bao_markdown`。
- **测试**：`test/diagnostics/` 9 文件（1,624 行）。

### 2.3 forge（`lib/forge/`，7 文件 2,942 行）
- **职责**：Stash 与侧栏中的 Issue/PR 读取、评论、状态；账号登录与管理。
- **API**（`forge_api.dart` 1,378）：`ForgeApi` 抽象 + `GitHubApi`（api.github.com / GHE `/api/v3`）、`GitLabApi`（`/api/v4`）、`GiteeApi`（`/api/v5`）、`GitCodeApi`（`api.gitcode.com /api/v5`）；模型 `ForgeItem/ForgeLabel/ForgeComment/ForgeUser/ForgeState/ForgeChecks/ForgeReview/ForgeIssueFilter`、`ForgeResponse/ForgeException/ForgeCertificateException`。
- **账号**（`forge_accounts.dart` 573）：`ForgeAccounts.current`（`lib/main.dart:432`）；OAuth device flow（`githubClientId`/`gitlabClientId` 当前为空常量的公开 id）；token 存系统 keychain（`models/secret_store.dart`），账号元数据存全局 storage 键 `forge.accounts`。
- **其他**：`forge_io.dart`(507) `IoForgeHttp` 走应用代理，支持用户确认的自签证书 SHA-256 固定（`ForgeCertificateTrust`）；`forge_ref.dart`(312) URL→`ForgeRef/ForgeRepo/ForgeKind/ForgeItemKind`；`forge_view.dart`(123) `ForgeLogo/ForgeStateIcon/ForgeChecksIcon`（用 `assets/branding/gitee.svg|gitlab.svg` 等）；`forge_address.dart`(34)。
- **集成**：`lib/settings/pages/accounts_page.dart`、`lib/sidebar/sidebar.dart`（PR 状态着色 `forgeStateLook`）、`lib/stash/stash_forge.dart|stash_forge_view.dart|stash_issue_view.dart|stash_threads.dart|stash_controller.dart`。
- **测试**：`test/forge/` 3 测试 + TLS fixtures（`localhost.key/pem`）。

### 2.4 debug（`lib/debug/`，34 文件 14,849 行）
- **职责**：移植自 VS Code 的 DAP 调试引擎（`IDebugService`/`IDebugSession`/断点/变量/REPL/launch.json 配置解析/变量替换/UI 面板）。
- **分层**：`base/event.dart`（Disposable/Emitter/Scheduler）；`common/`（`debug_model.dart` 1,945：`Breakpoint/Variable/Scope/StackFrame/Thread/Expression`；`repl_model.dart`；`variable_resolver.dart` 782；`debug_storage.dart`；`debug_view_model.dart`；`debug_types.dart`/`debug_dto.dart`/`debug_utils.dart`/`debug_source.dart`）；`service/`（`debug_service.dart` 1,328；`debug_configuration_manager.dart` 881：`.vscode/launch.json`(JSONC) 读写/Provider；`debugger.dart` 493：`DebugTypeRegistry`/`registerDebugAdapterFactory`；`debug_host.dart` 234；`launch_file_store_io.dart`）；`session/`（`debug_session.dart` 1,385；`raw_debug_session.dart` 522；`debug_adapter.dart` 270；`stream_debug_adapter.dart` 174：stdio/socket 传输；`dap_framing.dart` 96）；`ui/`（`debug_view.dart`、`run_and_debug_view.dart`、`debug_console_view.dart`、`variables_view.dart`、`watch_view.dart`、`call_stack_view.dart`、`breakpoints_view.dart`、`loaded_scripts_view.dart`、`debug_toolbar.dart` 含 `FloatingDebugToolbar`、`debug_tree.dart`、`debug_ansi.dart`、`debug_strings.dart`、`debug_icons.dart`、`debug_widgets.dart`）。
- **IDE 接入**：`lib/ide/ide_debug_host.dart`(523) `IdeDebugHost extends DebugServiceHost`，每工作区持久化断点/状态到 `<userDirectory>/workspaceStorage/<md5(root)>/debug.json`；`lib/ide/services/debug_view.dart`、`lib/ide/workbench/contributions/debug.dart`（命令/状态栏）、`lib/ide/debug_editor_glue.dart`。
- **重要发现**：生产代码**未注册任何内置 `DebugAdapterFactory`**（全仓仅测试 `test/debug/support/fake_debug_adapter.dart`、`test/debug/real/support/real_adapter.dart` 注册；扩展宿主也无 `startDebugging` 桥）。因此调试 UI/服务/launch.json 齐全，但当前无可启动的真实调试器（仅 `test/debug/real/lldb_dap_real_test.dart` 用真实 lldb-dap 验证）。移植时可保留引擎，需决定是否补适配器。
- **依赖**：`ide` 组件、`base`、`settings/jsonc.dart`、`keybindings`；测试 7 文件 + fixtures/support。

### 2.5 images（`lib/images/`，4 文件 1,612 行）
- `image_tools.dart`(663)：agent MCP 工具 `mcp__baocode__generate_image`（`ImageTools`），参数 prompt/size/count/quality/background/参考图/保存路径；通过 `ImageHost` 在本机或远程主机（`remote_services`）保存，默认目录 `<data>/images`（`DataDirectory.imagesDir`）；`SavedImage`、`savedImageFiles` 回读。仅在配置了图片模型时经 `ClaudeSdkTools` 暴露。
- `image_steps.dart`(715)：聊天中的图片生成步骤/选图卡片 UI（依赖 chat 组件与 `models/image_api.dart`）。
- `image_picks.dart`(142)：`ImageRunSource`/`ImagePicks` 记录生成所用上游/模型/订阅账号。
- `jpeg_images.dart`(92)：不透明大 PNG 转 JPEG 以省 token。
- **关联**：`lib/models/image_api.dart`（OpenAI `/v1/images/generations|edits`、DALL-E/gpt-image 尺寸/字段）、`image_generation_io.dart`、`lib/chat/composer/composer_images.dart`。
- **测试**：`test/images/` 2 文件（1,234 行）。

### 2.6 icons（`lib/icons/`，17 文件 3,828 行）
- `project_icon.dart`(116)：`sealed ProjectIcon` = `EmojiIcon | CodiconIcon | LibraryIcon | BrandIcon`，JSON 存 `state/state.json` 的 `projectIcons`（`lib/workspace/workspace.dart:3193,3243`）。
- `project_icon_picker.dart`(1,651)：Notion 风格浮层选择器，4 tab：`emoji / icons(codicon+主题色) / brands(模型厂商 logo) / custom(上传/站点图标/项目目录图片扫描)`；`project_icon_scanner.dart`(214) 按文件名/目录打分找候选图片（如 favicon、icon.png、logo）。
- `icon_library.dart`(555)+`icon_storage_io.dart`(90)：用户上传图片库（png/jpeg/webp/gif/svg/ico），存 `<data>/icons/` + `index.json`（`DataDirectory.iconsDir`）；`icon_storage_stub.dart` 支持 web。
- `site_icons.dart`(104)+`site_icon_io.dart`(108)：上游站点 favicon，缓存 `<data>/cache/site-icons`（`main.dart:756-762`）；`site_icon.dart`(91)。
- `emoji_catalog.dart`(98)：解析 `assets/emoji/emoji.tsv`（Emojibase 中文/英文名）；`emoji_sheet.dart`(316)+`emoji_sheet_io.dart`(55)：按样式下载/缓存 emoji 图片 `<data>/cache/emoji/<version>`。
- `brand_logos.dart`(123)：`BrandLogos` 读 `assets/model_icons/*.svg`（供应商/模型单色 logo）、`ClaudeColorLogo` 用 `assets/provider_logos/claude.svg`、`BaoCodeLogo` 用 `assets/branding/logo.svg`。
- 其余 `icon_library` 上传错误枚举、stub。测试 `test/icons/` 5 文件 + 顶层 `material_file_icons_test.dart`。

### 2.7 l10n（`lib/l10n/`，6 Dart + 3 ARB，Dart 75,800 行）
- `l10n.yaml`：`arb-dir: lib/l10n`，模板 `app_en.arb`，输出 `app_localizations.dart`、类 `AppLocalizations`；由 `flutter pub get`/`flutter gen-l10n` 生成（pubspec `flutter: generate: true`）。
- 语言：`en`（模板 **6,971** 消息键）、`zh`（4,431）、`vi`（4,427）；`app_localizations*.dart` 为生成物（75,121 行，勿手改）。
- `l10n.dart`(45)：`context.l10n`（无 Localizations 时回退 `englishLocalizations`）；平台相关文件管理器文案 `fileManager/revealInFileManager/revealFailed`（依赖 `platform/app_platform.dart`）。
- `command_titles.dart`(634)：`localizedCommandLabel(l10n, id, english)`，448 个 `=> l10n.*` 分支覆盖 VS Code 风格命令 id（含 `_openEditorAtIndex` 动态），依赖 ide/keybindings/platform 的命令 id 常量。
- 测试：`test/l10n/` 1 文件（42 行）+ 顶层 `test/l10n_test.dart`（593 行）。

### 2.8 tips（`lib/tips/`，6 文件 1,887 行）
- `builtin_tips.dart`(108)：`FeatureTipIds` = `contextMenu / shellCommand / importKeybindings / colorTheme`，4 个内置提示（文案在 ARB）。
- `feature_tip.dart`(123)：`TipTrigger`/`TipScenarios`（首启清单、更新通告、场景触发通知）、`TipContext`、`FeatureTip`。
- `feature_tips_controller.dart`(512)：`FeatureTipsController`，状态存全局 storage 键 `featureTips`（`lib/settings/app_settings.dart:113`）；`TipsPresenter` 接口，开关设置项。
- `feature_tips_view.dart`(554)：`FeatureTipsCard`（新 agent 输入区上/空工作区）、`FeatureTipsEntry`、`FeatureTipsSettingsList`。
- `welcome_dialog.dart`(401)：`WelcomeFrame/Heading/Steps` 欢迎卡（Stash、浏览器、channel setup、模型欢迎复用）。
- `star_prompt.dart`(189)：`StarPrompt`，满足会话数后请求 GitHub star，偏好键 `starPrompt`；仓库地址也用于 About 页 issue 链接。
- 命令入口：`lib/keybindings/default_keybindings.dart:46,53`（Setup Guide / Star BaoCode on GitHub）。

### 2.9 telemetry（`lib/telemetry/`，5 文件 371 行）
- `telemetry_service.dart`(224)：`TelemetryService`，POST `https://stats.baocode.dev/v1/ping`，schema=1；每日 UTC 首次前台时上报：随机 `installId`、`lastActiveDay`、`pendingDays`（离线补发，最多 `maxPendingDays`）、版本、OS、arch、edition/channel attribution、link path counts；不采集用户内容。`TelemetrySender`/`TelemetryStore` 接口。
- `telemetry_io.dart`(80)：`PlatformTelemetry`（release 才启用；debug 可用环境变量 `BAOCODE_TELEMETRY_URL` 指向测试服务器）；`IoTelemetrySender`；`abiArch`。
- `telemetry_store.dart`(45)：`GlobalTelemetryStore`，存全局 storage（`state/storage.json`）。
- `telemetry_stub.dart`(19)：web 无遥测；`telemetry_platform.dart` 条件导出。
- 单独于 `usage/`：遥测是匿名活跃统计；用量账本在本地。测试 `test/telemetry/` 1 文件。

### 2.10 notifications（`lib/notifications/`，6 文件 794 行）
- `attention_service.dart`(290)：`AttentionService`（`workbench.dart:720` 初始化），监听 `AttentionEvent.needsInput / finished`，按 `NotifyWhen` 发系统通知/声音/任务栏/Dock 闪烁、图标未读计数、托盘菜单刷新。
- `attention_settings.dart`(125)：`AttentionSettings` 读 `settings.json`：`notifications.enabled`(true)、`notifications.sound`(默认 `microwave`)、`notifications.when`(`unfocused|always`)、`notifications.events`、`tray.enabled`(true)；`NotificationSoundValue` 支持 `none`、内置 `microwave/man-oh-yeah/gulp-gulp-gulp-gulp`、系统声音、自定义路径。
- `notification_sound.dart`(56)：播放内置 WAV（`assets/sounds/*.wav`）或系统声音/路径，经 `AttentionHost.playSound`。
- `system_sounds_io.dart`(112)：枚举 macOS 系统提示音/用户 `~/Library/Sounds`、Windows `Media` 目录；stub 支持 web。
- `attention_host.dart`(201)：`AttentionHost`/`TrayState`/`ChannelAttentionHost`（托盘/任务栏/Dock 原生通道，经 workspace/window_controls）。
- UI：`lib/settings/pages/notifications_page.dart`。测试 `test/notifications/` 2 文件（1,143 行）。

## 3. 资源目录清单（`assets/`，13 个子目录）

| 子目录 | 文件数 | 大小 | 用途 | 运行时必需 |
|---|---|---|---|---|
| `assets/material_icons/` | 1,130 | 2.9M | Material 文件图标 SVG + `manifest.json` + LICENSE | 是（文件树/文件图标） |
| `assets/kernel_host/` | 6 | 473K | `acp.js/runner.js/sdk.js/acp.js`、`bundled.tar.gz`、`catalog.json`、`VERSION`（Bun kernel host 与内置插件包，由 `tool/bundle_kernel_host.dart` 生成） | 是（agent 内核） |
| `assets/emoji/` | 2 | 192K | `emoji.tsv`（Emojibase）+ LICENSE | 是（图标选择器） |
| `assets/model_icons/` | 40 | 128K | 模型厂商/模型单色 SVG（品牌 logo） | 是 |
| `assets/lsp/` | 4 | 200K | `languages.json`、`mason-registry.json` + LICENSE（语言服务器目录） | 是（LSP 安装） |
| `assets/keymaps/` | 6 | 92K | 3 套内置键位（Sublime/Atom/IntelliJ）+ LICENSES | 是（快捷键迁移） |
| `assets/icons/` | 32 | 51K | 聊天/UI 自有 SVG（部分 Lucide 等，含来源许可说明） | 是 |
| `assets/provider_logos/` | 2 | 36K | Antigravity 彩色 PNG、Claude SVG | 是（模型品牌） |
| `assets/branding/` | 4 | 11K | `logo.svg`、`app_icon.png`（About）、`gitee.svg`、`gitlab.svg`（forge） | 是 |
| `assets/codicons/` | 2 | 172K | `codicon.ttf` 字体 + LICENSE（pubspec `fonts` 声明 `family: codicon`） | 是 |
| `assets/network/` | 6 | 12K | 聊天 web 步骤站点图标（anthropic/openai/google/baidu/youtube + LICENSE） | 是 |
| `assets/sounds/` | 3 | 884K | `microwave.wav`、`man-oh-yeah.wav`、`gulp-gulp-gulp-gulp.wav` | 是（通知声音） |
| `assets/welcome/` | 2 | 496K | `demo.en.json`、`demo.zh.json`（新用户欢迎示例会话，由 `tool/welcome_demo/export_test.dart` 生成） | 是（首启示例） |

pubspec 声明还提到 TextMate 语法/配色主题资产——实际位于 `packages/bao_editor` 等本地包内（由 `tool/generate_textmate_assets.mjs` 生成，见 editor-ide 文档）。无未声明资源目录。

## 4. 非 lib 顶层目录与移植范围判定

| 目录 | 文件数 | 规模 | 内容/职责 | 移植判定 |
|---|---|---|---|---|
| `packages/` | 1,590 | ~46.5 万行 | 12 个本地 Dart 包：`bao_agent/bao_conpty/bao_editor/bao_iroh/bao_link/bao_markdown/bao_pty/bao_remote/bao_sampler/bao_screen/bao_websearch/bao_xterm`（各自 pubspec） | **必须移植**（agent/editor/platform 文档） |
| `kernels/` | 89 | ~7.3 万行 | Node/TS kernel 运行时（`host/`、`sdk/`、`acp/`、`plugins/antigravity|codex/`、`catalog.json`、`package.json`、`tsconfig*.json`、`README.md`），构建后打包入 `assets/kernel_host/` | **必须移植**（agent-core） |
| `windows/` `linux/` `macos/` | — | — | 原生 Runner、BrowserBridge、CMake/Xcode 工程、`windows/wer`、`macos/FinderExtension` | **必须移植**（platform-native） |
| `browser_extension/` | 9 | 784 行 | 浏览器扩展（Manifest V3、`background.js`、icons、en/vi/zh_CN `_locales`），由 `tool/pack_browser_extension.sh` 打包 | 需移植（功能依赖） |
| `web/` | 7 | 81 行 | Flutter Web 占位壳（favicon/icons/`index.html`/`manifest.json`）；多处 `*_stub.dart` 支持 web | 非桌面必需，可排除（除非保留 web 目标） |
| `site/` | 185 | ~1.46 万行 | baocode.dev 官网/下载/渠道/隐私/更新日志静态站（HTML/JS/CSS/图片/`_headers`/`_redirects`） | **非运行时，可排除** |
| `site-redesign/` | 51 | ~0.7 万行 | 网站改版设计稿/构建脚本（`zcode-style.html`、`build.mjs`、`serve.mjs`、素材） | **非运行时，可排除** |
| `site-worker/` | 1 | 104 行 | Cloudflare Worker（`wrangler.jsonc`）：`/dl/*` 重定向到 `dl.baocode.dev` 发布清单 | **非运行时，可排除** |
| `tool/` | 78 | ~1.9 万行 | 构建/发布/代码生成/测试辅助脚本：`build_windows.dart`、`build_macos.dart`、`build_remote_server.dart`、`baocode.iss`(Inno Setup)、`bundle_kernel_host.dart`、`bump_version.dart`、`build_changelog.dart`、`draft_release_notes.dart`、`release_manifest.dart`、`generate_{codicons,emoji,lsp_languages,mason_registry,material_icons,shell_integration_scripts}.{mjs,dart}`、`make_brand_assets.py`、`make_*_icons.py`、`package_linux_deb.sh`、`pack_browser_extension.sh`、`fetch_remote_server.dart`、`engine/`(Flutter Windows 引擎补丁/构建)、`e2e/`、`perf/`、`showcase/`、`welcome_demo/`、`ssh_e2e.sh`、`windows_*_smoke.*` | 不随应用运行；**但构建/发布与资产再生成依赖它**——移植若需重打包/重新生成资产则保留对应子集，否则可排除（`tool/engine/` 仅 Windows 自定义引擎用） |
| `docs/` | 26 | 4,032 行 | 设计与流程文档：`auto-update.md|browser-extension-store/|contributor-scoring.md|extensions.md|git-idea-parity-goal.md|macos-edit-commands.md|markdown-preview-goal.md|mobile-link.md|release.md|ssh-remote*.md|stash.md|upstream-import.md|windows.md|workbench-architecture.md` | **非运行时，可排除**（可作为移植参考） |
| `release-notes/` | 98 | 2,311 行 | 49 个版本 × en/zh 更新日志（1.0.0…） | **非运行时，可排除** |
| `contributors/` | 1 | 12,267 行 | `ledger.json`：贡献者积分/等级账本（由 `tool/score_contributors.mjs` 生成） | **非运行时，可排除** |
| `README*.md` / `CONTRIBUTORS.md` / `LICENSE` / `CONTRIBUTING.md` / `CLAUDE.md` | — | — | 6 语言 README、贡献者名单、许可证、规范 | 文档类；`LICENSE` 与版权声明随移植保留 |
| `.github/` | 19 | 3,555 行 | 11 个 workflows（release/checks/plugins/browser/remote/mobile/bao_iroh/…）、3 个 actions、issue/PR 模板、`scripts/pr_gate.*` | 非运行时；CI 重建时可参考 |

顶层另有 `pubspec.yaml`/`pubspec.lock`、`analysis_options.yaml`、`l10n.yaml`、`dart_test.yaml`、`devtools_options.yaml`、`wrangler.jsonc`（仅 site-worker 用）。

## 5. 测试目录分布（`test/`：759 个 Dart 文件，726 个 `*_test.dart`，约 7,251 个 `test/testWidgets` 调用点）

- 辅助/非测试 Dart 文件：`flutter_test_config.dart`、`semantics_tree.dart`、`semantics_tree_test.dart`、`fixtures/`(76 文件，Claude JSONL、扩展 fixture、OpenVSX 响应等)、各目录 fakes/support。
- 分类：含 `testWidgets(` 的文件 385 个（widget/UI），仅 `test(` 的纯逻辑文件 341 个；`matchesGoldenFile` 仅 3 处提及（`test/ide/lsp_ui/semantic_tokens_test.dart`、`test/images/image_tools_test.dart`），**无独立 golden 图像套件**。
- E2E/需外部环境（`dart_test.yaml` 全部默认 skip，需 `--run-skipped -t <tag>`）：`e2e`(4 文件，真 Claude CLI)、`exthost`(2，真 VS Code server)、`lsp-smoke`(3，真 dart language-server)、`ssh-e2e`(2，sshd 容器)、`remote-plugin-e2e`(1)、`wsl-e2e`(1)；另有 `test/e2e_claude_real_test.dart`、`test/e2e_review_real_test.dart`、`test/storage_refactor_e2e_test.dart`；真实 lldb-dap 测试 `test/debug/real/lldb_dap_real_test.dart`；真实 ssh/浏览器/远程工具在 `tool/*_e2e.sh`。

| 目录 | 测试文件 | 目录 | 测试文件 | 目录 | 测试文件 |
|---|---|---|---|---|---|
| `test/top-level`(35 文件) | 35 | `test/chat/` | 124 | `test/ide/` | 224 |
| `test/base/` | 7 | `test/bash_exe/` | 1 | `test/bots/` | 6 |
| `test/browser/` | 11 | `test/channel/` | 3 | `test/customize/` | 10 |
| `test/debug/` | 7 | `test/diagnostics/` | 9 | `test/extensions/` | 11 |
| `test/forge/` | 3 | `test/icons/` | 5 | `test/images/` | 2 |
| `test/kernel/` | 40 | `test/keybindings/` | 11 | `test/l10n/` | 1 |
| `test/link/` | 7 | `test/models/` | 23 | `test/network/` | 4 |
| `test/notifications/` | 2 | `test/orchestrator/` | 6 | `test/platform/` | 14 |
| `test/remote/` | 35 | `test/search/` | 2 | `test/settings/` | 25 |
| `test/sidebar/` | 1 | `test/stash/` | 16 | `test/swarm/` | 3 |
| `test/telemetry/` | 1 | `test/theme/` | 18 | `test/tips/` | 2 |
| `test/tool/` | 2 | `test/update/` | 9 | `test/usage/` | 13 |
| `test/window/` | 4 | `test/workspace/` | 29 | | |

（`test/forge/` 3 个测试 + 2 个 TLS fixture；`test/debug/` 7 个测试 + 4 个 support/fixture 文件；`test/extensions/` 11 测试 + 4 支持；`test/channel/` 3+1；`test/network/` 4+3；`test/update/` 9+1；`test/window/` 4+1；`test/keybindings/` 11+1；`test/link/` 7+1；`test/remote/` 35+2；`test/kernel/` 40+1。）

## 6. 未覆盖目录 / 待确认项

- **无未覆盖的 `lib/` 顶层目录**：36 个目录 + `main.dart`/`workbench.dart` 均已映射到本文件或 1–6 号侦察文档；本文件深度补齐了此前仅被点名、未细化的 `usage`、`diagnostics`，并交叉核实 `forge/debug/images/icons/l10n/tips/telemetry/notifications`。
- 本文件未深入（归属其他文档）：`packages/` 12 包内部 API、`kernels/` TS 插件实现、`lib/ide/`、`lib/chat/`、`lib/kernel/`、`lib/models/`、`lib/remote/`、原生 Runner 细节。
- 需移植决策/注意：① `lib/l10n/*_localizations*.dart` 不可手改，必须保留 `flutter gen-l10n`（依赖 `intl` 与 `flutter_localizations`）；② `usage` 磁盘格式与 `state.json`/`settings.json` 键需与旧数据兼容策略；③ `debug` 当前无生产适配器；④ `telemetry`/`diagnostics` 硬编码 `stats.baocode.dev`（如需换域需改 `defaultUrl` 与 `DiagnosticsUploader.defaultUrl`）；⑤ `forge` OAuth client id 为空（需自行注册或仅支持 token 登录）。
