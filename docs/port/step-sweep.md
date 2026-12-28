# 上游残留审计（t2-brand-sweep）

快照时间：2026-12-28 23:52（t1 全部完成，t2 品牌/URL/测试代理基本落盘；`t2-remaining-urls` 尚未 [done]，
其已改 `lib/channel`、`lib/link`、`lib/update`、`lib/telemetry`、`packages/bao_link`、`packages/bao_remote` 等；
`docs/port/step-urls2.md` 尚未生成，合并前请再 grep 一次收尾）。本报告只读审计，未改任何源码。

## 0. 汇总数字

- 上游 URL（`baocode.dev|stats|dl|relay-hk1|push`）：152 → **83 行**（`/tmp/sweep-urls.txt`）。其中 l10n 66 行
  （arb 28 + 生成 dart 38；en 10 / zh 8 / vi 10 处 `baocode.dev`，其余为 key 名/`baocode-relay`），非 l10n 17 行。
- 可见 `BaoCode` 残留（简报命令 2）：**124 行**，其中 `lib/l10n` 4 行（key 名/注释），非 l10n **120 行**；
  剔除标识符/类名/注释/legacy marker 后，**用户或模型可见且应改的约 70 行**，其余为可保留的内部名。
- 路径/文件名含 baocode：仅 `tool/baocode.iss`、`windows/BrowserBridge/dev.baocode.browser.json`、`site/brand/baocode-*`（22 个图）。
- 身份一致性：窗口标题/数据目录/可执行名/安装包/bundle id **已统一为 1t-code**（见 §4）。

## 1. 必须改（用户/模型可见，或与新身份冲突）

1. `lib/browser/**` 模型/用户可见文案仍写 BaoCode，且与浏览器扩展 `GROUP='1t-code'` 冲突：
   - `browser_tools.dart:455,457,470,492,502,634,640-644,648`（工具描述/错误，如 `"BaoCode" tab group` → `"1t-code"`）
   - `browser_debug_tools.dart:11,100,169,331`；`browser_bridge.dart:1175`；`browser_history.dart:579`；`browser_welcome.dart:381`
   - `browser_records.dart:524`（`..by = 'BaoCode'`）与 `browser_page.dart:357`（`dialog.by == 'BaoCode'`）**成对改**为 `'1t-code'`；
     `browser_sources.dart:124` `'Paused in debugger (BaoCode)'` 同步改。
2. 远程错误/进度文案（`lib/remote` + `packages/bao_remote`）：
   `lib/remote/remote_binaries.dart:200,207,379,411`、`local_tools.dart:100`、`remote_claude.dart:55,726`、`remote_mcp_server.dart:653`、
   `ssh_host.dart:780`；`packages/bao_remote/lib/src/client/remote_client.dart:408`、`ssh_launcher.dart:2705,2760,2836,2885,2964,2974`、
   `lib/src/server/server_cli.dart:100,102,111,117,142,144,176,203,204`、`lib/src/claude/claude_release.dart:279` → `1t-code`。
   `packages/bao_remote/lib/src/claude/claude_sessions.dart:1268-1270` 保留旧 `BaoCode ...` 识别并**新增** `1t-code ...` 匹配
   （与 `lib/chat/chat_session.dart:1746` 双写一致）。
3. `lib/models/codex/loopback_login_io.dart:123,133,144`：Codex 浏览器签入页 `<title>` 与提示 "go back to BaoCode" → `1t-code`。
4. `lib/platform/shell_command_io.dart:303`：`p.join(local, 'BaoCode', 'bin')` → `'1t-code'`（新安装 `code.cmd` 目录；
   旧路径可保留探测兼容）。注意与 `windows/runner/login_window.cpp:86` 的 `BaoCode-Login` 无关（后者可留）。
5. `lib/stash/**`：`stash_controller.dart:313`（Stash 来源标签 `'BaoCode'`）、`stash_io.dart:27` UA、
   `stash_skill.dart:18,34,51,57,87,88,89,90,114`（写入 agent 的 SKILL 文案）。marker 改为 `Written by 1t-code`，
   照 `usage_skill.dart` / `orchestrator_skill.dart` 加 `_legacyMarker` 兼容旧安装。
6. `lib/forge/forge_api.dart:682,728,1326`（发到 GitHub 的 issue 标题/图片名 "BaoCode Stash"）、`forge_io.dart:21` UA → `1t-code`。
7. `lib/update/**`：`installer_io.dart:71,212,309,313,454,521`、`update_io.dart:23,132`（用户可见错误、UA、"not signed by BaoCode"）
   → `1t-code`（更新默认已禁，但透传错误仍会显示）。
8. `lib/bash_exe/**`：`bao_bash_view.dart:123` 设置行 `label: 'BaoCode Bash'` → `'1t-code Bash'`；
   `bao_bash.dart:322` 错误文案 → `'1t-code Bash download is not configured...'`（305/io:206 为 debugPrint 可留）。
9. `lib/link/**`：`link_platform_io.dart:81` 设备广告名兜底、`phone_push.dart:246` 通知标题兜底、
   `virtual_display_manager.dart:177` UA → `1t-code`。
10. `lib/channel/**`：`account/account_send_io.dart:21`、`channel_setup_io.dart:69` UA `BaoCode/...` → `1t-code/...`；
    `channel_setup_welcome.dart:186` signIn 标题兜底 `'BaoCode'` → `'1t-code'`。
    `account/channel_account.dart:169` `keyName = 'BaoCode'` 为凭据存储键，保留兼容。
11. `lib/diagnostics/**`：`crash_reports.dart:77,83,256` 只匹配 `BaoCode[_-]`，与 `windows/runner/crash_report.cpp:300`
    新前缀 `1t-code` 不一致 → 正则同时接受 `1t-code`；`exit_watch.dart:73` header → `1t-code`；
    `diagnostics_upload.dart:175,189` boundary/UA → `1t-code`（上传默认已禁用）。
12. l10n 用户可见域名（28 处 `baocode.dev`）：`lib/l10n/app_en.arb` 5700/5782/5791/7098/8015/8135/8137/8143/8160/8163，
    `app_zh.arb` 2181/2201/2203/3088/3186/3192/3209/3212，`app_vi.arb` 2158/2178/2180/2598/3044/3140/3142/3148/3165/3168，
    及 `app_localizations{,_en,_zh,_vi}.dart` 同步行。更新类文案改 "GitHub Releases / 设置 → 更新"，
    渠道类改「未配置在线服务」或删除域名，改完重跑 `flutter gen-l10n`。
13. `windows/BrowserBridge/dev.baocode.browser.json:3` `"description": "BaoCode"` → `"1t-code"`
    （浏览器扩展管理页可见；`name`/`path` 与扩展 `HOST` 耦合，保留）。
14. `kernels/plugins/antigravity/src/release.ts:60`、`transport.ts:116` `clientInfo.title: "BaoCode"` → `"1t-code"`
    （`name: "baocode"` 协议 id 可留）；`transport.ts:4577,4593,4597` "Notes from BaoCode..." 提示词建议同改。
15. 低优先级：`lib/telemetry/telemetry_io.dart:34` UA → `1t-code`；`packages/bao_agent/test/units/utils_test.dart:701`
    夹具邮箱 `noreply@baocode.dev` → `noreply@1t-code.dev`（对齐 `commit_attribution.dart`）；
    `packages/bao_remote/test/bash_exe_test.dart:89,95` 与 `packages/bao_link/test/pairing_test.dart:121-132`
    测试夹具 URL 改 example 域名；`tool/build_changelog.dart:161-162` hreflang 见 §2。

## 2. 待确认（需协调者决定是否保留/迁移）

- Windows 上下文菜单注册表键：`lib/platform/context_menu_io.dart:121,134,139` 与 `tool/baocode.iss:168-205` 仍写
  `shell\BaoCode` / `BaoCodeFastIde`，但菜单**显示标签已是 1t-code**、命令已是 `1t-code.exe`；两处一致、功能正常，
  新安装是否迁到 `shell\1t-code` 需与旧安装兼容权衡（改则两端同步）。
- Windows 设置/日志注册表键 `Software\BaoCode`：`windows/runner/app_windows.cpp:54`、`log_folder.cpp:19`、`win32_window.cpp:168`
  （单实例互斥量已是 `Local\1t-code.SingleInstance`）。改 `Software\1t-code` 更干净，但放弃上游旧设置。
- `lib/platform/shell_command_io.dart:42` marker `'BaoCode shell command'`（识别旧 rc/脚本，保留合理）、`:509,511`
  PowerShell 命名空间 `BaoCode`（内部）；`windows/runner/clipboard_images.cpp:521` `'BaoCode Markdown'` 剪贴板格式；
  `macos/Runner/AppWindows.swift:21`、`MainFlutterWindow.swift:499-500,804`、`StashPanel.swift:27` 默认键/窗口名（内部标识）。
- `lib/theme/linux_code_fonts.dart:108,181` fontconfig 别名 `BaoCodeUiFallback`/`BaoCodeCodeFont`（内部）。
- `site/**`：仍是上游 baocode.dev 站点快照（33 个文件含 baocode.dev，`site/brand/baocode-*` 22 张图）；
  `tool/build_changelog.dart`（含 161-162 hreflang）、`tool/make_download_qr.dart:8`、`tool/showcase/showcase_app.dart:198`
  及 `test/tool/build_changelog_test.dart` 与其绑定（t2-tool-scripts 因逐字节断言未改）。若保留 site/ 作为上游快照
  则可留并在 NOTICE 说明；否则 tool + test + site 一起删除。
- `tool/baocode.iss` 文件名（内容已是 1t-code）、`pubspec.yaml:1` `name: baocode`（Dart 包名，全仓 1000+ import，保留）、
  `pubspec.yaml:2` `description: "A new Flutter project."` 模板残留（建议改 1t-code 简介）、`version: 2.0.19+52`
  是否另起版本号（如 2.1.0+53）。
- `CONTRIBUTING.md` 仍是上游 BaoCode 内容（第 13/71 行 `github.com/baocode-dev/baocode/issues`，第 102 行已删的
  contributors 评分流程），需按 1t-code 重写或删除。
- `lib/l10n` key 名 `menuAboutBaoCode`、`mobileRelayCustomDescription` 的 `baocode-relay` 文案（自建中继软件名，
  可留或改 "relay"）。
- `packages/bao_remote/lib/src/claude/claude_sessions.dart:1268-1270` 旧串兼容（必须保留旧串，见 §1.2）。

## 3. 可保留（合规署名 / 内部包名 / 协议常量 / 注释）

- 许可与署名：`windows/runner/Runner.rc:101`、`macos/Runner/Configs/AppInfo.xcconfig:14`
  （`BaoCode contributors (GPL-3.0)`）、`NOTICE`、`LICENSE`、`README.md` 上游致谢。
- Dart 包名/import `package:baocode`；类名 `BaoCodeApp`/`_BaoCodeAppState`（`lib/main.dart:994`）、
  `BaoCodeLogo`（`lib/icons/brand_logos.dart:98`，asset `assets/branding/logo.svg` 已换 1t 图标）、
  `showAboutBaoCode`/`_AboutBaoCodeDialog`（`about_dialog.dart`）、`BaoWordmark`；`lib/chat/**` debugLabel。
- 协议/兼容常量：MethodChannel `baocode/attention|windows|open|drop`、`--baocode-*` flags、`baocode://` scheme、
  `CLAUDE_CODE_ENTRYPOINT=baocode-dart`、`baocode-agent-1.0`、`baocode-server` 二进制名、`.baocode-mcp-oauth.json`、
  `baocode.*` 命令/清单键、`mcp__baocode__*`、skill 名 `baocode-usage|orchestrator|plugins`、`BAOCODE_*` 环境变量、
  `_legacyMarker`（`usage_skill.dart:19`、`orchestrator_skill.dart:24`）、`chat_session.dart:1746` 兼容判断、
  `dev.baocode.browser` 扩展 id / `baocode-browser-host.exe` / `browser_bridge.dart:150` `%LOCALAPPDATA%\BaoCode` socket 目录
  （与扩展 `HOST` 及 CMake 安装一致）、`keybindings/default_keybindings.dart:63` 命令 id、`kernels/host/runner.ts:2`
  注释、`kernels/plugins/antigravity/src/*.ts` 注释、`packages/bao_editor/*.md` 文档、`windows/runner/*.cpp` 注释。
- `assets/welcome/**`：仅内部路径 `/BAOCODE_WELCOME`、工具名 `baocode__generate_image`。
- `lib/tips/star_prompt.dart:10,14` 注释保留（显示文案已由 l10n 改为 1t-code）。

## 4. 旧 1t-code 与新身份一致性核对（通过项）

- 窗口标题：`windows/runner/main.cpp:137`、`app_windows.cpp:683`、`linux/runner/my_application.cc:767`、
  `macos/Runner/AppWindows.swift:105`、`lib/main.dart:1289`、`lib/settings/data_dir_startup.dart` → 全部 `1t-code`。
- 数据目录：`lib/platform/data_dir.dart:181,216,444` 与 `packages/bao_remote/lib/src/platform/app_paths.dart:29` →
  `~/.1t-code` / `%USERPROFILE%\.1t-code`、指针 `~/.1t-code/config-dir.json`、环境变量 `ONE_T_DATA_DIR`（兼容 `BAOCODE_DATA_DIR`）；
  远程 server 根 `~/.1t-code-server`（step-datadir.md）。
- 构建身份：`windows/CMakeLists.txt:3,7` BINARY_NAME=`1t-code`、`Runner.rc:97-103` 1t-code.exe、
  `tool/baocode.iss:51-59,136-138` AppName/安装包 `1t-code-<ver>-setup`、`linux/CMakeLists.txt:12`
  APPLICATION_ID=`dev.onet.onet_code`、`macos/Runner/Configs/AppInfo.xcconfig:8,11` `1t-code`/`dev.onet.onet-code`；
  `lib/platform/context_menu_io.dart:26` `dev.onet.onet-code.FinderExtension`、`shell_command_io.dart:88` bundleId 已对齐。
- 上游服务默认已断：`lib/update/update_manifest.dart:11,47`（默认 URL/域名空）、`lib/telemetry/telemetry_service.dart:80`、
  `lib/diagnostics/diagnostics_upload.dart:112`、`lib/channel/channel_setup.dart:322-394`、`lib/link/phone_downloads.dart:8`、
  `phone_push.dart:12`、`packages/bao_link/lib/src/relays.dart`（relay 列表空）、`lib/browser/extension_store.dart`。
- 文档：`README.md` / `NOTICE` / `CHANGELOG.md` 已是 1t-code 身份；`CONTRIBUTING.md` 未改（见 §2）。
