# wm-recon-update：远程更新改回 GitHub Releases（只读侦察）

结论：更新链路本身完整，底座只把 `defaultManifestUrl`、`UpdateUrlPolicy.domain`、`updatePublicKey` 清空。恢复只需（1）默认清单指向 GitHub Releases 最新资产、（2）策略允许 `github.com`（重定向域名无需放行）、（3）生成密钥对并写入公钥、（4）补 `.github/workflows/release.yml`、（5）同步 2 处测试。不改安装器协议。

## 1. 更新协议（现状）

- 清单 URL：`lib/update/update_manifest.dart:11` `defaultManifestUrl = ''`；环境变量 `ONE_T_UPDATE_URL`（`:14`），兼容旧名 `BAOCODE_UPDATE_URL`（`:18`）；仅 `installer_io.dart:19-29` 读取，空则 `defaultManifestUrl`，host 空返回 null（不建服务）。
- Schema（`UpdateManifest` `update_manifest.dart:101-273`，解析 `fromJson:159-215`）：
  - `version`（必填，`AppVersion` 支持 `x.y.z+build`/预发布/前导 v，`version.dart:27-46`）；`pubDate`（ISO）;`notes`（String 或 `{en,zh}` Map）;`minimumVersion`（可选，低于即强制更新，写错整单拒绝）;`platforms`（必填 Map）。
  - `platforms.<key>`（`windows-x64`/`windows-arm64`/`macos-arm64`/`macos-x64`/`linux-x64`/`linux-arm64`，channel 版加 `-channel` 后缀，`installer_io.dart:82-83`）→ `UpdateAsset`（`:68-97`）：`url`（须过 `UpdateUrlPolicy.allows`，`:223-234`）、`size` 正整数、`sha256` 64 hex（小写化）、`signature` base64 解码 64 字节。单平台错误只影响该平台。
  - 额外 `downloads` 字段（下载页用，客户端忽略，`tool/release_manifest.dart:262-265`）。
- URL 策略 `UpdateUrlPolicy`（`update_manifest.dart:35-65`）：`domain`（`:47`，现 `''`）允许 `https://domain` 及其子域、无端口、无 userinfo；`extraOrigins`（`:49`）由 `forManifest()`（`:40-44`）在「非默认 manifest URL」时加入 manifest 的 origin（含 http，供本地测试）。注意：当 `manifestUrl == defaultManifestUrl` 时 `forManifest` 返回无 extraOrigins 的 `const UpdateUrlPolicy()`，所以默认 GitHub URL 必须靠 `domain` 放行。`allows()` **只校验清单里的初始 URL**；`update_io.dart:52/152` 用 `HttpClient.getUrl` 默认自动跟随 302（最多 5 跳），下载/清单重定向后的最终 URL 不再校验（下载内容靠 size+sha256+Ed25519 保证）。
- 签名（`update_signature.dart`）：payload = `"baocode-update-v1\n<version>\n<platform>\n<size>\n<sha256小写>\n"`（`:20-27`）；Ed25519 用 `pinenacl ^0.6.0`（`pubspec.yaml:92`）；`verify` 空公钥直接 false（`:36`）；`sign/publicKeyOf/generateSeed`（`:50-62`）。公钥常量 `updatePublicKey = ''` 在 `:10`，被 `IoUpdateBackend`（`update_io.dart:24`）和插件注册表/安装器（`kernel_plugin_manager_io.dart:83`、`plugin_installer.dart:198,242`、`publish_plugins.dart:96`）复用为默认值；插件注册表默认地址为空，不受影响。
- 下载与校验 `IoUpdateBackend`（`update_io.dart:19-230`）：`fetchManifest`（`:49-70`，1MB 上限，`Accept: application/json`）；`download`（`:85-109`）写 `<data>/updates/<version>/<file>.part`，`_fetch` 支持 Range 续传（`:138-190`）；`verify`（`:112-134`）依次 size→SHA-256→签名，失败删除并抛 `UpdateVerificationException('The download is not signed by BaoCode')`；完成后 rename。
- 安装（`installer_io.dart`，**没有 `--apply` 参数**）：`WindowsUpdateInstaller.prepare`（`:206-222`）要求可执行文件旁有 `unins000.exe`（否则 `ManualUpdateRequired`），`installedPerMachine()` 查 HKLM/HKCU 注册表（`:185-203`），然后 `startDetached` 新安装包并带 `windowsInstallerArguments`（`:254-270`）：`/SILENT /SUPPRESSMSGBOXES /NORESTART /CLOSEAPPLICATIONS /RELAUNCH /MERGETASKS=!desktopicon /ALLUSERS|/CURRENTUSER /DIR=<app目录> /WAITPID=<pid> /LOG=<updatesDir>\install.log`。`tool/baocode.iss` 处理 `/WAITPID`（:316）、`/RELAUNCH`（:287,391）。应用退出时 `UpdateService.launchArmed()`（`update_service.dart:553-576`）启动安装并把版本写 `update.installingVersion`；下次启动 `_lookAtLastInstall`（`:350-356`）检测未完成安装并提示。`UpdateController.restartToUpdate`（`update_controller.dart:82-103`）下载→prepare→arm→quit。
- 检查时机与设置：`UpdateMode`（`update_settings.dart`）`update.mode` = `default`(automatic，默认)/`manual`/`none`；`UpdateService.start()`（`update_service.dart:320-333`）在 `configured` 时启动，`firstCheckDelay` 默认 10s 后首检、`checkInterval` 默认 5min（`:211-212`）；automatic 下发现新版自动下载并 `offers` 通知；`manual` 仅手动 Check for Updates；`none` 全禁。`configured => manifestUrl.host.isNotEmpty`（`:244`），未配置时 `check()` 返回 `UpdatesDisabled`（`:386`）。`store` 持久化 `update.skippedVersion/lastChecked/installingVersion`（`update_store.dart:16-18`）。设置页 `lib/settings/pages/updates_page.dart` 在 `updates == null`（仅 debug 构建或平台不支持）时显示不支持并禁用按钮；debug 构建 `installer_io.dart:25` 无环境变量时返回 null，release 则启用。默认清单非空后 release 构建自动生效，无需改 main.dart。

## 2. GitHub Releases 方案

- 默认清单：`defaultManifestUrl = 'https://github.com/1Titan/1t-code/releases/latest/download/update-manifest.json'`。GitHub 对 `/releases/latest/download/<asset>` 返回 302 到 `release-assets.githubusercontent.com`（或旧路径 `objects.githubusercontent.com`），`HttpClient` 跟随；`/releases/latest` 只认非 draft、非 prerelease 的最新 release（按创建时间，不按 semver）。
- 资产 URL：沿用 `tool/release_manifest.dart:56-62` `_releasesBase = 'https://github.com/1Titan/1t-code/releases/download/v'`，即 `https://github.com/1Titan/1t-code/releases/download/v2.0.20/1t-code-2.0.20-setup.exe?sha256=<前16位>`。
- 策略改动：`UpdateUrlPolicy.domain = 'github.com'`（`update_manifest.dart:47`，代码注释同步）。`allows()` 对 `https://github.com/...`、无端口、无 userinfo 通过；302 后的 `release-assets.githubusercontent.com` / `objects.githubusercontent.com` 无需放行（不校验最终 URL）；`extraOrigins` 仍用于 `ONE_T_UPDATE_URL` 本地/自建源。可选加固：`allows()` 在 domain 命中时再要求 path 以 `/1Titan/1t-code/releases/` 开头（签名仍是信任根，非必须）。
- 注意 `latest/download` 取最新 release 的资产名必须固定为 `update-manifest.json`；manifest 内平台 key 用 `windows-x64`（`release_manifest.dart --windows` 自动生成）。仓库 `origin` 已是 `https://github.com/1Titan/1t-code.git`，必须公开（匿名 302 下载）；不用 GitHub API，不触及匿名 API 60 次/小时限流（仅可能遇到 GitHub 边缘限流/网络问题，`check()` 已静默降级为 `UpdateCheckFailed`）。

## 3. 签名密钥与发布工具

- 生成（已有现成命令，无需新写工具；底层是 `UpdateSignature.generateSeed/publicKeyOf`）：
  1. `dart run tool/release_manifest.dart --generate-key %USERPROFILE%\.1t-code\signing.key`（已存在不覆盖；打印公钥 base64）。
  2. 把公钥填入 `lib/update/update_signature.dart:10` `const updatePublicKey = '<公钥>';`。
  3. 校验：`BAOCODE_UPDATE_SIGNING_KEY=%USERPROFILE%\.1t-code\signing.key dart run tool/release_manifest.dart --public-key` 应与常量一致；`release_manifest.dart:114-121` 签名前强制比对，不一致直接失败。
- 私钥不进仓库：本地文件 `%USERPROFILE%\.1t-code\signing.key`（一行 base64 的 32 字节 seed）；CI 放 GitHub Actions secret（如 `ONE_T_SIGNING_KEY`）。`release_manifest.dart:83` 现读 `BAOCODE_UPDATE_SIGNING_KEY`（文件路径），建议同时接受 `ONE_T_SIGNING_KEY`（路径或直接 base64 seed），未设时回退 `%USERPROFILE%\.1t-code\signing.key`。
- `tool/release_manifest.dart` 改造点小：默认输出文件名可由 `build/installers/latest.json` 改 `build/installers/update-manifest.json`（或 CI 传 `--manifest build/installers/update-manifest.json`，推荐后者，不改默认）；`_generateKey/_readKey` 已可用；其它无需改（URL 已指向 GitHub）。
- `tool/build_windows.dart`：产物 `build/installers/1t-code-<marketing>-setup.exe`（arm64 为 `-setup-arm64.exe`，`:282-285`），依赖 Flutter `3.47.5` 与 Inno Setup 6（`_findIscc`，`:447-464`）；版本取自 pubspec（现 `2.0.19+52`，与 `version.dart:110` 一致）。旁产物 `build/installers/remote/<ver>/*.gz` 是远程 server，发到 `remote-<ver>` 标签，与更新清单无关。
- `.github/workflows/release.yml`（已被删，现存仅 `checks.yml`、`bao_iroh.yml`）：`on: push: tags: ['v*']` + `workflow_dispatch`。
  - `check`：pubspec version == `version.dart` 的 `appVersionString`；tag == `v<marketing>`。
  - `build-windows`（`windows-latest`）：`subosito/flutter-action@v2`（3.47.5）→ 安装 Inno Setup 6 → `flutter pub get` → `dart run tool/build_windows.dart`（可视情况 `--remote-release` 或 `--patched-engine`）→ 把 secret 写入临时 key 文件并设 `BAOCODE_UPDATE_SIGNING_KEY` → `dart run tool/release_manifest.dart --windows build/installers/1t-code-<ver>-setup.exe --notes-en ... --notes-zh ... --manifest build/installers/update-manifest.json` → `gh release create v<ver> ...` 或 `softprops/action-gh-release`，**先传 setup.exe，最后传 update-manifest.json**（保证清单出现时安装包已在）。
  - 可选：从 git `v0.1.0` 等历史 tag 看旧 `release.yml` 若需要，但仓库当前树里没有；按上述最小版即可。

## 4. 需同步的测试与风险

- 必改测试：
  - `test/update/update_manifest_test.dart:197` `expect(defaultManifestUrl, isEmpty)` → 断言 GitHub 清单 URL；`:225-226` 默认清单 `forManifest(...).extraOrigins` 仍为 `isEmpty`（可保留，改注释）；补充 `UpdateUrlPolicy` 对 GitHub 下载 URL 通过、非 https/相似域名（`github.com.evil.example`、`notgithub.com`）拒绝、带端口拒绝的用例。现有 `_manifest` 用 `updates.1t-code.test` 走 `forManifest`，不受 domain 改动影响（`evil.example` 等仍拒绝）。
  - `test/update/update_signature_test.dart:91` `expect(updatePublicKey, isEmpty)` → 断言非空且为合法 base64 32 字节（不写死或写死生成的公钥）；`:92-99` 空公钥不验签的用例改为显式传 `publicKey: ''`。
  - `test/update/update_controller_test.dart:131-133`（downloadPage 为空、无按钮）不涉及本次改动，保留；`update_fakes.dart` 的 origin 仍可用。
  - 回归：`flutter test test/update`（约 10 个文件，按 CLAUDE.md 只跑相关测试）。
- 风险：
  - 版本比较：必须 `2.0.19+52 < 2.0.20+53` 且 pubspec 与 `appVersionString`、tag 三者一致；只改 marketing 不加 build 会被判不是新版。
  - Release 资产：`update-manifest.json` 名字固定；发布顺序安装包先、清单后；不要发 prerelease 承载清单（`latest` 跳过）；已有 v0.1.0 等 release 不含该资产，首个可用版本需新发 tag。
  - 公钥复用：`updatePublicKey` 同时是插件注册表签名默认公钥，若将来启用插件注册表需用同一密钥或解耦。
  - 私有仓库/网络：私有仓库匿名下载 404/302 登录页，客户端会解析失败；GitHub 不可达时每 5 分钟静默重试（仅 debugPrint）。
  - Windows 自更新：仅 Inno 安装版（有 `unins000.exe`）可自更新；按机器安装触发 UAC（在应用退出前弹出）；安装器等 `/WAITPID` 后覆盖文件并 `/RELAUNCH`；拒绝 UAC 时下次启动提示 `unfinishedInstall`。
  - 文档 `docs/auto-update.md` 已过时（旧公钥 `iBSg...`、baocode.dev、release.yml 流程），实现后需同步更新；`ManualUpdateRequired.downloadPage`、`changelogUrl` 仍为空，可选配 `--dart-define=ONE_T_DOWNLOAD_PAGE=https://github.com/1Titan/1t-code/releases`。

## 5. 实现改动清单（优先级从高到低）

1. `lib/update/update_manifest.dart`：`defaultManifestUrl` 改为 GitHub latest/download 清单 URL；`UpdateUrlPolicy.domain` 改为 `'github.com'`；更新 `:7-10,:31-47` 注释与 `:230-233` 报错文案（提到仓库地址可选）。
2. `lib/update/update_signature.dart`：填入新公钥 `updatePublicKey`（先运行 `--generate-key` 生成密钥）。
3. `tool/release_manifest.dart`：`_keyVariable` 支持 `ONE_T_SIGNING_KEY` 回退（并可接受 base64 seed），默认 manifest 路径/文档注释更新为 `update-manifest.json`；顶部注释同步。
4. `.github/workflows/release.yml`：新增 tag/手动触发的 check + Windows 构建 + 签名 + `gh release` 上传（安装包先、manifest 后）。
5. 测试：`test/update/update_manifest_test.dart`（默认 URL、GitHub 策略用例）、`test/update/update_signature_test.dart`（非空公钥）。
6. 文档：`docs/auto-update.md`（密钥、域名、发版流程）、`docs/release.md`（GitHub 替代 dl.baocode.dev）、`docs/port/*` 中已完成的更新项。
