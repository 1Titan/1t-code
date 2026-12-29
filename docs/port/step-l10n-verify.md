# Step l10n-verify：l10n 一致性与残留品牌复核

快照时间：2026-12-28（分支 `port/baocode`，工作区有并行 t2 品牌代理在改文件；以下数字为复核瞬间值）。
只读复核，未修改任何源码（仅写本报告）。

## 1. lib/l10n ARB 残留 `baocode`（大小写不敏感）
- `app_en.arb`：12 行 / `app_zh.arb`：10 行 / `app_vi.arb`：12 行，共 34 处，分类：
  - `menuAboutBaoCode` key 名 ×3（各文件 1）：代码标识符，合理保留。
  - `baocode.dev` URL ×28（en 10 / zh 8 / vi 10）：更新/渠道设置/移动端文案中的站点 URL，合理保留。
  - `baocode-relay` 包名 ×3（`mobileRelayCustomDescription`）：程序包名，合理保留。
- 未发现「产品名应改未改」：所有可见文案中的产品名均为 `1t-code`（en 122 / zh 110 / vi 119 处，含 key 名外的全部显示文本）。
- 越南语旧写法 `BảoCode` 已清零。

## 2. 生成物一致性
- `flutter gen-l10n` 未重跑：`lib/l10n/` 由 t1-l10n-brand lock 持有，按任务要求保持只读。
- 静态逐行核对：生成的 `app_localizations_en/zh/vi.dart` 中 `baocode` 行数为 12/10/12，与三份 arb 1:1 对应；
  `app_localizations.dart` 的 13 处均为 `menuAboutBaoCode` 声明/文档及 en 文案镜像，无额外残留。
- 结论：生成物与 arb 一致，无需用 Edit 补改任何生成文件行。

## 3. assets/welcome 与 lib/tips
- `assets/welcome/demo.en.json`、`demo.zh.json`：无显示文本 `BaoCode`（0 处）；仅有内部演示 cwd 路径
  `/BAOCODE_WELCOME`（各 23 处，对应 `lib/workspace/welcome.dart` 的 `baocode-welcome-demo`）与 MCP 工具名
  `baocode__generate_image`（各 1 处）。属路径/工具标识，合理保留。
- `lib/tips/`：仅 `star_prompt.dart:10,14` 注释（Star BaoCode on GitHub）与 `:40` 上游仓库 URL
  `github.com/baocode-dev/baocode`。注释/上游链接，合理保留；`builtin_tips.dart` 已无 `BaoCode`。
- `lib/tips/builtin_tips.dart` 已由 t1-l10n-brand 改为 `contextMenuOpenWith('1t-code')`。

## 4. UI 中硬编码 `BaoCode`（lib/ 非 l10n .dart，排除注释与 `package:baocode` import）
当前快照：121 行 / 约 54 个文件（并行代理仍在缩减：复核期间 `main.dart:1289`、`app_windows.dart:158,822`、
`data_dir_startup.dart:58`、`attention_service.dart:196-197`、`general_page.dart:89,1020`、`about_page.dart:67`、
`reply_image.dart:515`、`bao_wordmark.dart:17` 等已改为 `1t-code`）。

### A. 应改未改（用户可见文案/标签，建议品牌代理或后续修复）
- `lib/remote/local_tools.dart:100` — 设置页错误提示 "BaoCode's Settings → SSH Servers"
- `lib/remote/remote_claude.dart:55,726` — 模型/SSH 错误与提示文案
- `lib/remote/ssh_host.dart:780` — "BaoCode cannot open files from here."
- `lib/link/link_platform_io.dart:81` — 设备名回退显示名
- `lib/link/phone_push.dart:243` — 推送通知标题回退
- `lib/models/codex/loopback_login_io.dart:123,133,144` — 本地 OAuth 登录网页标题/正文
- `lib/update/installer_io.dart:207,304,308,449,516`、`lib/update/update_io.dart:132` — 更新失败/未签名提示与脚本输出
- `lib/stash/stash_controller.dart:313` — Stash 捕获来源标签 "from BaoCode"
- `lib/forge/forge_api.dart:682,718,728,1326` — 上传到 Forge 的附件说明/文件名
- `lib/browser/browser_welcome.dart:381` — 欢迎插画中的 "BaoCode" 文字
- `lib/channel/channel_setup_welcome.dart:186` — 登录标题回退 "BaoCode"
- `lib/notifications/system_sounds_io.dart:105` — Linux `--app-name=BaoCode`
- `lib/diagnostics/exit_watch.dart:73` — 退出/崩溃对话框页眉
- `lib/debug/service/debug_host.dart:116` — `productName => 'BaoCode'`
- `lib/settings/pages/accounts_page.dart:165,169` — OAuth 应用描述/名称 "BaoCode"
- `lib/keybindings/default_keybindings.dart:185` — 命令面板标题 "Star BaoCode on GitHub"（URL 可保留）
- `lib/browser/browser_bridge.dart:680,1175`、`browser_sources.dart:124`、`browser_tools.dart:455,457,470,492,502,634,640-648`、`browser_debug_tools.dart:11,100,169,331` — 浏览器扩展描述与工具/错误文案

### B. 合理保留（标识符/路径/协议/提示词/第三方）
- 浏览器扩展数据目录与 socket/port/lock 文件名、`dev.baocode.browser`、`baocode-browser-host`：
  `browser_bridge.dart:150,526,667` 等。
- 命令/上下文菜单/按键绑定 ID（`baocode.*`、`baocode.chat.*`）：`chat_keybindings.dart`、`default_keybindings.dart`、
  `new_chat_folder_bar.dart`、`ide_welcome.dart`、`context_menu_io.dart:121,134,139`（Windows 注册表键）、
  `shell_command_io.dart:42,303,509,511`（已安装标记/目录/PowerShell 命名空间）。
- 日志/崩溃上报/遥测 UA、崩溃文件名正则、multipart boundary：`error_log.dart:155`、`event_log.dart:155`、
  `diagnostics_upload.dart:161,175`、`crash_reports.dart:77,83,256`、`telemetry_io.dart:30,55`、`upstream.dart:418`、
  `stash_io.dart:27`、`update_io.dart:23`、`installer_io.dart:66`、`gallery_http.dart:80`、`forge_io.dart:21`、
  `virtual_display_manager.dart:185`、账号/渠道 UA（`account_send_io.dart:21`、`channel_setup_io.dart:56`）。
- 密钥串/存储服务名：`secret_store_io.dart:121,293`（keyring 兼容）、`channel_account.dart:169`、`mcp_probe_io.dart:22`。
- 协议/渠道方案：`baocode://`、`--baocode-agent|--baocode-cli|--baocode-link`、`.baocode-cli`：`code_args.dart`、`channel_setup.dart`。
- 第三方工具名 "BaoCode Bash"：`bash_exe/bao_bash.dart:304`、`bao_bash_io.dart:187`、`bao_bash_view.dart:123`；
  `remote_mcp_server.dart:653` 提及。
- LLM 提示词/技能/工具说明（非 UI 显示文本）：`bots/bot_prompt.dart:127,217-223`、`bot_group_prompt.dart:247`、
  `chat/chat_session.dart:65,74,1745-1746`、`reply_suggestions.dart:29,72`、`plugins/plugin_skill.dart`、`plugin_tools.dart`、
  `stash_skill.dart`、`usage_skill.dart`、`orchestrator_skill.dart`、`orchestrator_host.dart:2040`、`orchestrator_runtime.dart:2280,2292`、
  `orchestrator_tools.dart:117,898`、`usage_tools.dart:92,130`、`plugin_tools_io.dart`。
- Git 提交署名：`kernel/commit_attribution.dart` — 已从旧 BaoCode 署名改为 `Co-Authored-By: 1t-code <noreply@1t-code.dev>`（枚举值 `onetcode`，归属标识）。
- debugLabel/类名/logo 类：`chat_find.dart:63`、`chat_history_view.dart:248`、`BaoCodeLogo` 引用、`main.dart` 的 `BaoCodeApp` 类名。
- 链接/图片描述内部字段与 `browser_inspect.dart` 的 `baocodeName` 字段名等。

## 5. 需修清单（按优先级）
1. §4-A 全部用户可见字面量（建议由当前品牌代理统一收口，注意与并行 t2-* 任务去重）。
2. 无 l10n 生成物需重生成；无 `assets/welcome`/`lib/tips` 需改项。
3. 复核尾部（窗口标题/托盘/设置页等）在复核期间已被并行代理修正，合并前请再跑一次
   `grep -rnE "BaoCode" lib --include=*.dart` 确认剩余仅为 §4-B。
