# step-urls2：残余上游端点（t2-remaining-urls）

日期：2026-12-28 · 分支 `port/baocode` · 承接第一波未覆盖的 baocode.dev 端点。均用 Edit/Write 直接改，未 commit。
前置：已读 `docs/port/step-datadir.md`，未改数据目录路径常量；`step-services.md` 尚未出现（其范围 lib/telemetry 等由 t1-upstream-services 处理）。

## 处理清单（文件:行号 → 处理方式）

- `lib/diagnostics/diagnostics_upload.dart:112` `defaultUrl` 清空；`:169-174` `upload()` 仍生成 `packDiagnostics` 本地包，`url.host.isEmpty` 时不发请求直接返回 `DiagnosticsFailed(refused)`（错误 "online service is not configured"）。`diagnostics_bundle.dart:46` 仅改注释。
- `lib/update/update_manifest.dart:11` `defaultManifestUrl=''`；`:14,18` `manifestUrlVariable='ONE_T_UPDATE_URL'`，旧名 `BAOCODE_UPDATE_URL` 兼容回退；`:47` `UpdateUrlPolicy.domain=''`，不再信任 baocode.dev，仅信任自建 manifest 的 origin（`extraOrigins`）；`:245-249` 错误文案适配空 domain。
- `lib/update/update_signature.dart:10` `updatePublicKey=''`；`:36` 空公钥时 `verify()` 直接返回 false。
- `lib/update/update_service.dart:80` `downloadPage` 改 `--dart-define=ONE_T_DOWNLOAD_PAGE`（默认空）；`:244` 新增 `configured`；`:325` `start()` 未配置不排程/不联网；`:386` `check()` 未配置直接返回 `UpdatesDisabled`。
- `lib/update/update_controller.dart:38-46` `changelogUrl` 改可选 `--dart-define=ONE_T_CHANGELOG_BASE`，默认返回 null；`:130,:226` 下载页未配置时隐藏按钮；`:157-182` 无 changelog 隐藏 Release Notes。
- `lib/update/installer_io.dart:19-28` 读新/旧环境变量；未配置或 host 为空时 `platformUpdates` 返回 null（不创建更新服务、不联网）。
- `lib/link/phone_downloads.dart:11,18` `phoneDownloadSite=''`，`phoneDownloadUrl()` 返回空串。
- `lib/link/phone_push.dart:15` `pushEndpoint` 改 `--dart-define=ONE_T_PUSH_ENDPOINT`（默认空）；`lib/link/link_host.dart:611,643` 空 endpoint 不启动 PushWatcher、不 postJson。
- `lib/link/link_host.dart:392-408` pinned 模式在 `defaultLinkRelays` 为空时不越界：`relays` 返回空列表，`activeRelay` 空列表时返回 null。
- `lib/link/virtual_display_manager.dart:34,49` 删除 dl.baocode.dev 镜像，仅保留 GitHub 官方签名发布链接。
- `lib/channel/channel_setup.dart:325-331` `pageUrl/zhPageUrl/lookUpBase` 置空、`configured=false`；构造新增可选 `pageUrl/zhPageUrl/lookUpBase` 与 `isConfigured`（`:368`）；`:447,477` 未配置时 `openPage/_ask` 不发请求不开页并标记 `notConfigured`。
- `lib/channel/channel_setup_io.dart:23,31,45` `channelsBase=''`，`channelsUrlVariable='ONE_T_CHANNELS_URL'`（兼容旧名）；未配置 `channelEntry` 返回 null 不请求。
- `lib/channel/channel_setup_welcome.dart:284-295` 未配置显示「在线服务未配置 / Online service is not configured」，隐藏打开/粘贴/地址复制；`:802` 浏览器示意地址 `baocode.dev`→`1t-code`。
- `lib/bash_exe/bao_bash.dart:59,322` 文案提示未配置/不可达；`bao_bash_io.dart:75-93` 新 `_manifestUrl`：运行时 env `ONE_T_BASH_EXE_URL` 优先，默认取 `BaoBashRelease.latestUrl`，空则抛 "online service is not configured" 不发请求。
- `packages/bao_remote/lib/src/protocol.dart:327-332` `BaoBashRelease.latestUrl` 改 `--dart-define=ONE_T_BASH_EXE_URL`，默认空；`packages/bao_remote/lib/src/server/bash_exe.dart` 与 `lib/remote/remote_mcp_server.dart` 在 URL 为空时既有的 scheme/host 校验会拒绝请求。
- `packages/bao_link/lib/src/relays.dart:8,12` `defaultLinkRelays`、`retiredLinkRelays` 置空；`linkRelays(custom)` 仅用用户自定义 relay。
- `lib/stash/**`：grep 无 baocode.dev 链接，无需改动。
- 追加（#807 联动）：`lib/diagnostics/crash_reports.dart:77,83,95,256` 崩溃报告名同时匹配 `1t-code`/`1t_code` 与旧 `BaoCode`，WER 兼容 `1t-code.exe`/`baocode.exe`；`diagnostics_upload.dart:175,189` multipart boundary/UA 改 `1t-code`；`exit_watch.dart:73` 日志头改 `1t-code`；`packages/bao_remote/lib/src/claude/claude_sessions.dart:1268-1272` 内部 orchestrator 标记兼容 `BaoCode` 与 `1t-code` 两版。
- `packages/bao_remote/lib/src/server/server_builds.dart` 与 `ssh_launcher.dart`：实测无 baocode.dev/下载 URL（server_builds 只做 `.1t-code-server` 旧版本清理；远端 server 下载 URL 来自打包的 `servers.json`，在 `lib/remote/remote_binaries.dart`，不在本任务范围）；bao_remote 唯一 baocode.dev 为 protocol.dart `latestUrl`，已处理。

## 改后 grep 复查

- `grep -rn "baocode\.dev" lib/diagnostics lib/update lib/link lib/channel lib/bash_exe lib/stash packages/bao_remote/lib packages/bao_link/lib` → 无结果（仅剩注释/非 URL 品牌字样已同步清理）。
- `grep -rn "relay-hk1\|push\.baocode\|stats\.baocode\|dl\.baocode" lib packages/bao_remote/lib packages/bao_link/lib` → 无结果。
- 测试文件残余：`test/channel/channel_setup_test.dart:461`（isLink 反例，非请求）、`test/bash_exe/bao_bash_test.dart:104`（样例 JSON URL，仅解析）、`packages/bao_link/test/pairing_test.dart:121-132`（filterActiveRelays 语法用例，非默认值）。

## 受影响测试与同步

- 已同步（本任务直接改）：`test/update/update_fakes.dart`、`update_service_test.dart`、`update_manifest_test.dart`（改为自定义测试源 + 无默认信任域）、`update_controller_test.dart`（无 changelog/下载页）、`update_signature_test.dart`、`test/bash_exe/bao_bash_test.dart:237`。
- 已通知对应锁定 worker 同步，且已见其完成适配：`test/channel/channel_setup_test.dart`（t2-tests-misc，用 ChannelSetup 新构造参数注入自建源 + 未配置用例）、`test/link/link_host_test.dart`（pushEndpoint 空断言、自定义 relay）、`test/settings/mobile_page_test.dart`（phoneDownloadUrl 空断言）（t2-tests-misc）、`packages/bao_link/test/pairing_test.dart`（t2-tests-packages，空默认断言）。
- 静态分析：`dart analyze lib/diagnostics lib/update lib/channel lib/link lib/bash_exe packages/bao_remote/lib/src/protocol.dart packages/bao_link/lib/src/relays.dart test/update test/bash_exe/bao_bash_test.dart test/channel/channel_setup_test.dart` → 0 error/warning，仅 8 条既有 `deprecated_member_use` info（含 peer 已适配后的 channel_setup_test 可编译通过）。
- `flutter test`：并发 worker 占用 `build/native_assets/windows/bao_onig.dll`，多次重试被锁，未能跑完；待锁释放后由 verify/测试 worker 复跑上述用例。

## 待办 / 范围外

- `lib/settings/pages/mobile_page.dart:867` 仍对 `phoneDownloadUrl(os)` 生成 QR/点击打开：未配置时得到空串，建议后续加「在线服务未配置」提示并隐藏下载区（lib/settings 不属本任务）。
- #807 其余两项不在本任务范围：`lib/remote/remote_binaries.dart`/`ssh_host`/`remote_claude`/`local_tools` 可见错误文案仍含 "BaoCode"（lib/remote 属其他 worker）；`lib/browser/extension_store.dart`、`lib/models/codex/codex_api.dart`、`lib/models/featured_upstreams.dart`、`lib/forge/forge_api.dart`、`lib/kernel/plugins/plugin_registry.dart`、`lib/remote/remote_mcp_server.dart:255` 注释 等保留的 baocode.dev 端点由 t1-upstream-services / t2-misc-brand / t2-models-brand 处理。
- `lib/update/update_io.dart:132` 文案 "not signed by BaoCode"、`packages/bao_remote` 的 `servers.json` 下载源（`lib/remote/remote_binaries.dart`）未在本任务范围。
