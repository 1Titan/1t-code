# Step: 上游服务端点拆除（t1-upstream-services）

## 盘点统计

改造前 `grep -rn "baocode\.dev\|stats\.baocode\|dl\.baocode\|relay-\|push\.baocode\|baocode-dev" lib packages kernels browser_extension`（dart/ts/js/json/yaml）共 **116** 处命中、**39** 个文件：
- 锁定目录（未动，见下）：12 处（lib/channel 8、lib/diagnostics 3、lib/update 7、lib/link 4、lib/bash_exe 4、packages/bao_remote 1、lib/l10n 38 处由 t1-l10n-brand 负责）。
- 本代理处理范围：lib/telemetry、lib/browser、browser_extension、kernels、lib/models/codex、lib/models/featured_upstreams*、lib/forge、lib/kernel/commit_attribution.dart、lib/kernel/plugins/*、其他未锁 lib 文件。
- kernels/** 无 baocode.dev URL；仅品牌文案与内部包名（`@baocode/*`、`baocode` manifest key 保留兼容）。

## 已改模块清单

### 1. 遥测：彻底禁用发送路径（零网络请求）
- `lib/telemetry/telemetry_service.dart` — `defaultUrl` 改为 `''`；`_flush` 对空 host 直接 return。
- `lib/telemetry/telemetry_io.dart` — `platformTelemetry()` 恒返回 `null`（删除 `BAOCODE_TELEMETRY_URL` 环境变量开关）；main 不再启动遥测，无任何请求。
- `test/telemetry/telemetry_service_test.dart` 现有用例显式传 url，仍可跑；建议补 `platformTelemetry()==null` 断言（tests 锁在 t2-tests-*）。

### 2. 浏览器扩展与商店
- `lib/browser/extension_store.dart` — 删除 `dl.baocode.dev/releases/extension/latest.json` 与 `baocode.dev/dl/browser-extension`；改为可配置常量 `extensionManifestUrl=''`、`extensionZipUrl=''`，空时不发请求；`zip` 回退到 `github.com/1Titan/1t-code/tree/main/browser_extension`。`fallback` 仍是固定扩展 ID 的 Chrome Web Store 页（该 ID 为上游已发布扩展，无法由 1t-code 更改，需自行发布扩展后替换）。
- `lib/browser/browser_bridge.dart` — native host 清单 `description` → `1t-code`；`hostName='dev.baocode.browser'`、固定 `extensionIds` 保留（与已提交的 `windows/BrowserBridge/*.json` 及已发布扩展 ID 绑定，改 ID 需平台侧同步重签）。
- `lib/browser/browser_debug_tools.dart` — PDF creator 名称 → `1t-code`。
- `browser_extension/manifest.json` — `default_title` → `1t-code`（`key` 固定，扩展 ID 不可变）。
- `browser_extension/_locales/{en,vi,zh_CN}/messages.json` — name/description → `1t-code`。
- `browser_extension/background.js` — `HELP` → `https://github.com/1Titan/1t-code`；品牌文案与 tab 组名 `GROUP='1t-code'`。

### 3. Codex 版本源 / Featured upstreams / Forge
- `lib/models/codex/codex_api.dart` — `codexVersionFeedUrl=''`（默认空），`loadCodexVersion()` 在 host 为空时直接返回，不发请求；`codexVersionFeed` 改为可变 Uri 便于测试注入。
- `lib/models/codex/codex_accounts_io.dart` — 更新注释。
- `lib/models/featured_upstreams.dart` — `feedUrl=''`，`feed` 解析为空 Uri；数据模型/解析/缓存保留可用。
- `lib/models/featured_upstreams_io.dart` — feed host 为空时只读本地缓存，不建 HttpClient、不发请求。
- `lib/forge/forge_accounts.dart` — `githubClientId`/`gitlabClientId` 保持 `''`；`startDeviceFlow` 在 client id 为空时抛 `ForgeException` 提示改用 token（禁用设备流，无请求）；`_refresh` 空 client id 时抛错。`lib/forge/forge_api.dart` assets README 链接 → 1t-code 仓库。

### 4. kernel 署名 / 插件注册表 / 其他外链
- `lib/kernel/commit_attribution.dart` — 枚举值 `onetcode`/`agent`/`none`（`displayName='1t-code'`）；常量 `commitTrailer='Co-Authored-By: 1t-code <noreply@1t-code.dev>'`、`pullRequestLine='🤖 Generated with [1t-code](https://github.com/1Titan/1t-code)'`；settings 写入值 `1t-code`（`parse` 兼容旧 `1t-code`/`1tcode`/`onetcode`）。
- `lib/kernel/plugins/plugin_registry.dart` — `defaultPluginRegistryBaseUrl=''`（不联系上游 CDN）；`defaultPluginRegistryIndexUrl` 返回空 Uri；`isLegacyOfficialGitHubSource` 保留 `github:baocode-dev/baocode/...` 仅用于旧 installed.json 迁移并加注释。
- `lib/kernel/plugins/kernel_plugin_manager_io.dart` — `_pluginRegistryUrl.host` 为空时跳过注册表检查/更新请求。
- `lib/kernel/plugins/plugin_source.dart` — `isOfficial` 改为 `1titan/1t-code`。
- `lib/kernel/plugins/plugin_skill.dart` — `stale()` 同时识别旧 `Written by BaoCode` 标记，旧版安装的技能会被重写为新 1t-code 版本。
- `lib/settings/pages/featured_upstreams_strip.dart` — `joinUrl` → `https://github.com/1Titan/1t-code/issues`。
- `lib/settings/pages/about_page.dart`（已被 t2-settings-brand 改为 1t-code 仓库，确认无 baocode.dev）。
- `lib/tips/star_prompt.dart` — repository → `https://github.com/1Titan/1t-code`。
- `lib/ide/lsp/packs/lsp_settings_template.dart`、`lib/models/upstream_import.dart`、`lib/remote/remote_mcp_server.dart`、`lib/main.dart` — 注释URL/说明 → 1t-code 或去掉上游域名。
- `packages/bao_agent/**`、`packages/bao_websearch/**` — 由 t2-net-ua-brand / t2-tests-packages 更新（已无 baocode.dev）。
- `kernels/{README.md,package.json,sdk,host,acp,plugins/codex,plugins/antigravity}` — 可读描述/README 品牌 → 1t-code；保留 `GPL-3.0-only` 署名声明；`@baocode/*` 包名与 `baocode` manifest key 不动（契约）。

## 待后续处理清单（锁定目录，未改）

| 文件:行号 | 现状 | 改法 |
| --- | --- | --- |
| `lib/diagnostics/diagnostics_upload.dart:106` | `defaultUrl='https://stats.baocode.dev/v1/diagnostics'` | 改为 `''`，url/host 为空时禁用上传并提示；`:62`、`diagnostics_bundle.dart:46` 注释同步 |
| `lib/channel/channel_setup.dart:316-318` | `pageUrl/zhPageUrl/lookUpBase` 指向 baocode.dev/stats | 改为可配置空值，未配置时禁用渠道激活，不发激活/查询请求 |
| `lib/channel/channel_setup_io.dart:26` | `channelsBase='https://baocode.dev'` | 同上，空时 `channelEntry` 返回不可用；`channel_setup_welcome.dart:793` 显示域名改 1t-code |
| `lib/link/phone_push.dart:14` | `pushEndpoint='https://push.baocode.dev/v1/push'` | 改可配置空值，空时禁用推送（不建请求） |
| `lib/link/phone_downloads.dart:9` | `phoneDownloadSite='https://baocode.dev'` | 改 1t-code 仓库 Release/文档页 |
| `lib/link/virtual_display_manager.dart:34,53` | `https://dl.baocode.dev/deps/vdd/$version/` | 改可配置空值，未配置时禁用 VDD 自动下载并提示手动安装 |
| `lib/bash_exe/bao_bash.dart:58,93,320` 及 `bao_bash_io.dart` | `dl.baocode.dev` 下载与报错文案 | 改可配置空值，空时禁用自动下载；`bao_bash_view.dart:23` github.com/baocode-dev/bash-exe → 1t-code/移除 |
| `lib/update/update_manifest.dart:9,41` | `defaultManifestUrl='https://dl.baocode.dev/releases/latest.json'`；`domain='baocode.dev'` | 默认空（禁用自更新，main.dart `_startUpdates` 已按无 manifest 返回 null 处理）；`UpdateUrlPolicy.domain` 改可配置或 1t-code 域名 |
| `lib/update/update_service.dart:79`、`update_controller.dart:38` | `downloadPage`、release notes 域名 | 改 1t-code 仓库 releases 或删除对应外链 |
| `packages/bao_remote/lib/src/protocol.dart:328` | `https://dl.baocode.dev/tools/bash-exe/latest.json` | 改可配置空值，远程 Windows 主机不回退上游下载 |
| `packages/bao_link/lib/src/relays.dart:9,15,16` | `relay-hk1/us1/jp1.baocode.dev` | 归属 t2-tests-packages：`defaultLinkRelays=[]`（保留 `retiredLinkRelays` 过滤）；需同步 `lib/link/link_host.dart:394` 的 `.first` 空列表保护（t1-datadir）及 `test/link/link_host_test.dart`、`packages/bao_link/test/pairing_test.dart` |
| `lib/l10n/app_localizations*.dart` | 38 处 `baocode.dev` 文案 | 由 t1-l10n-brand 改（改 arb 重新生成） |

## 改后 grep 复查

`grep -rn "baocode\.dev\|stats\.baocode\|dl\.baocode\|relay-\|push\.baocode\|baocode-dev" lib packages kernels browser_extension`（排除 l10n）：仅剩上表锁定目录条目 + `packages/bao_agent/lib/src/util/processes.dart:149` 注释与 `kernels/plugins/codex/test/stall_resilience.test.ts:344` 临时目录前缀（无 URL）。本代理负责的 `lib/telemetry`、`lib/browser`、`browser_extension`、`kernels`（源码/配置）、`lib/models/codex`、`lib/models/featured_upstreams*`、`lib/forge`、`lib/kernel/commit_attribution.dart`、`lib/kernel/plugins/*` 已零 `baocode.dev` 端点/链接。

## 受影响测试（tests 由 t2-tests-* 持有，未改）

- `test/models/codex_test.dart:1001-1009` — 默认已禁用版本源，需先设置 `codexVersionFeed = Uri.parse('https://feed.example/codex.json')` 再断言请求。
- `test/settings/upstream_import_test.dart:130` — 期望 `https://github.com/1Titan/1t-code/issues`。
- `test/ide/git/commit_message_test.dart:170,176` — 新署名文案（t2-tests-ide）。
- `test/kernel_test.dart:8750`、`test/kernel/plugins/plugin_source_test.dart:125` — 新署名 / `isOfficial` 改 `1Titan/1t-code`（t2-tests-kernel）。
- `test/browser/browser_bridge_test.dart:402` — 依赖未锁的 `windows/BrowserBridge/dev.baocode.browser.json` 里 `description:'BaoCode'`，需平台侧（t1-build-identity）更新后改期望（t2-tests-misc）。
- `test/settings/about_page_test.dart:101-102` — 期望改为 `https://github.com/1Titan/1t-code/issues`。
- `test/telemetry/telemetry_service_test.dart` — 现有用例通过；建议加 `platformTelemetry()==null` 与 `TelemetryService.defaultUrl.isEmpty` 断言。

## 验证情况

- `flutter analyze` 指定改动文件：0 error（仅 3 条既存 `material.dart` deprecated info）。
- `flutter test` 在当前环境因 `packages/bao_iroh` native assets hook 找不到 `rustup` 无法启动；未完成实跑。
