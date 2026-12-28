# Step tool：tool/** 构建/打包/资产脚本品牌与下载地址改为 1t-code

依据：`windows/CMakeLists.txt` `BINARY_NAME=1t-code`（产物 `1t-code.exe`）、
`linux/CMakeLists.txt` `BINARY_NAME=1t-code` / `APPLICATION_ID=dev.onet.onet_code`、
`macos/Runner/Configs/AppInfo.xcconfig` `PRODUCT_NAME=1t-code` /
`PRODUCT_BUNDLE_IDENTIFIER=dev.onet.onet-code`（与 `docs/port/step-build-identity.md` 一致）。
只改产品名/可执行名/安装包名/展示文案/下载地址，未改脚本逻辑与文件路径（`tool/baocode.iss` 文件名保留）。

## 改动清单

| 文件 | 改动 |
| --- | --- |
| `tool/baocode.iss` | 展示名 `BaoCode` → `1t-code`（AppName/AppPublisher/AppVerName/DefaultDirName/DefaultGroupName/UninstallDisplayName/图标快捷方式/PATH 任务/上下文菜单显示文本/LaunchProgram/URL 协议显示名/中文注释）；`baocode.exe` → `1t-code.exe`；`OutputBaseFilename=1t-code-<ver>-setup…`；`BaoCode.lnk` → `1t-code.lnk`；`{code:MenuLabel|1t-code}`。保留 AppId GUID、注册表键 `…\shell\BaoCode(FastIde)`、`baocode` URL scheme、`--baocode-*` 参数、`baocode-browser-host.exe`、`dev.baocode.browser`、`baocode_wer.dll`（见下）。 |
| `tool/build_windows.dart` | `_required` 首项 `baocode.exe` → `1t-code.exe`；安装包检测名 `1t-code-<ver>-setup…`；远端 server 发布提示 URL → `https://github.com/1Titan/1t-code/releases/tag/remote-<VERSION>`。 |
| `tool/build_macos.dart` | `BaoCode.app` → `1t-code.app`，`Contents/MacOS/BaoCode` → `1t-code`；dmg/zip 输出 `1t-code-<ver>-…`；卷名/图标名 `1t-code.app`；远端 server 提示 URL → GitHub Releases tag `remote-<VERSION>`；注释同步。`_browserHost` 保持 `baocode-browser-host`。 |
| `tool/package_linux_deb.sh` | 可执行 `bundle/1t-code`、`/opt/1t-code/1t-code`、`/usr/bin/1t-code`、`1t-code.desktop`（`Name=1t-code`、`Exec=1t-code`、`Icon=1t-code`、`StartupWMClass=dev.onet.onet_code`）、图标 `1t-code.png`；deb `Package: 1t-code`、`Maintainer: 1Titan <1Titan@users.noreply.github.com>`、`Homepage: https://github.com/1Titan/1t-code`、`Description: 1t-code desktop for Linux`；产物 `1t-code-<ver>-linux-<arch>…`。 |
| `tool/check_windows_runner.sh` | 链接产物 `BaoCode.exe` → `1t-code.exe`，临时目录前缀 `1t-code-windows-runner-`。 |
| `tool/build_remote_server.dart` | 下载基址 `dl.baocode.dev/releases/remote` → `https://github.com/1Titan/1t-code/releases/download/remote-`（servers.json 的 `url` = `<base><VERSION>/<file>`，GitHub tag `remote-<VERSION>`）；注释 `~/.baocode-server` → `~/.1t-code-server`。二进制名 `baocode-server-<platform>` 与 `-Dbaocode.version` 保留。 |
| `tool/fetch_remote_server.dart` | 同上基址；`latest` 由 `dl.baocode.dev/releases/remote/latest.json` 改为 GitHub API `repos/1Titan/1t-code/releases/latest` 取 `tag_name`（须为 `remote-<VERSION>`）；`servers.json` 取 `<base><VERSION>/servers.json`；文件头注释同步。 |
| `tool/release_manifest.dart` | `_releasesBase` → `https://github.com/1Titan/1t-code/releases/download/v`（链接 `<base><version>/<file>?sha256=…`，GitHub tag `v<version>`）；用法示例与文案 `BaoCode` → `1t-code`。 |
| `tool/pack_browser_extension.sh` | 产物 `1t-code-browser-<ver>.zip` / `-store.zip`；注释同步。保留 `~/.baocode-signing/`（已有签名密钥路径）与 `BAOCODE_EXTENSION_KEY`。 |
| `tool/dmg_background.swift` | DMG 背景文案 `BaoCode` → `1t-code`（中/英两行）。 |
| `tool/make_brand_assets.py` | 输出文件 `1t-code-mark-*.webp` / `1t-code-icon-*.png`，清理前缀 `1t-code-`；注释同步。绘制逻辑未动（仍为上游标记矩形，见下）。 |
| `tool/make_dev_icons.py` | 仅注释 `BaoCode` → `1t-code`；生成逻辑与 `BAOCODE_DEV_ICON` 保留。 |
| `tool/draft_release_notes.dart` | stdout 提示文案 `BaoCode` → `1t-code`。 |
| `tool/publish_plugins.dart` | 头部注释/Usage 的 `dl.baocode.dev/plugins` 示例改为自建源说明（默认值取 `lib/.../plugin_registry.dart` 的 `defaultPluginRegistryBaseUrl`，已为空）。 |
| `tool/windows_close_smoke.dart` | 临时目录前缀 `1t-code-window-smoke-`；MethodChannel `baocode/window.*`、`BaoCodeApp` 保留。 |
| `tool/core_parity.py` | docstring `BaoCode` → `1t-code`。 |
| `tool/perf/run.dart`、`tool/showcase/run.dart`、`tool/e2e/README.md` | macOS profile/debug 应用路径 `BaoCode.app/Contents/MacOS/BaoCode` → `1t-code.app/Contents/MacOS/1t-code`；perf 报告标题 `1t-code perf`。 |
| `tool/e2e/ssh_windows_app.dart` | 原生消息清单 `description` `BaoCode` → `1t-code`（`BrowserBridge.hostName`/extensionIds 保留）。 |

校验：`dart analyze` 以上编辑的 Dart 脚本 0 issue；`sh -n` 三个 shell 脚本通过；
`grep -rn "dl\.baocode\.dev\|stats\.baocode\.dev" tool` 仅剩 `make_download_qr.dart` 一处注释。
`flutter test test/tool` 因本地 Rust/native assets 钩子环境未配置未能运行（与本次改动无关）。

## 保留项（不可改/不在本 slice）

- 远端 server 产物名 `baocode-server` / `baocode-server-<platform>`、`-Dbaocode.version`：`docs/port/step-datadir.md` 明确保留，`packages/bao_remote` 的 `server_builds.dart`/`ssh_launcher.dart` 按此名查找。
- `baocode-browser-host.exe`、`dev.baocode.browser(.json)`、`baocode_wer.dll`、`baocode-vdd-helper.exe`：原生目标/Dart 硬编码，见 `step-build-identity.md`。
- `--baocode-agent` / `--baocode-cli` / `--baocode-link`、URL scheme `baocode`：Dart `code_args.dart` 与协议。
- 注册表上下文菜单键 `Software\Classes\…\shell\BaoCode` / `BaoCodeFastIde`：与 `lib/platform/context_menu_io.dart` 共享的内部标识；若后续把该 Dart 文件也改为 `1t-code` 键，需同步改 `tool/baocode.iss` [Registry] 与 [InstallDelete]。AppId GUID 保持升级身份。
- 环境变量/常量：`BAOCODE_CHANNEL`、`BAOCODE_PLUGIN_BASELINE`、`BAOCODE_UPDATE_SIGNING_KEY`、`BAOCODE_MACOS_SIGN_IDENTITY`、`BAOCODE_NOTARY_*`、`BAOCODE_EXTENSION_KEY`、`BAOCODE_DEV_ICON`、`BAOCODE_FIRST_PARTY_API`、`BAOCODE_SSH_E2E*`、`BAOCODE_REMOTE_PLUGIN_E2E*`。
- `@baocode/kernel-sdk` / `@baocode/kernel-acp`、`package:baocode`、`package.json` 的 `baocode` 字段：真实包名/清单键，`tool/bundle_kernel_host.dart` 与 `assets/kernel_host` 加载路径依赖，未动。
- `tool/build_changelog.dart`：输出写入 `site/changelog.html`、`site/zh/changelog.html`，`test/tool/build_changelog_test.dart` 断言生成器与 `site/` 现有快照逐字节一致；`site/**` 不在本 slice 所有者范围，改动会破坏测试，故保留 BaoCode 标题/文案/`baocode.dev` 链接待 site 侧统一处理。
- `tool/make_download_qr.dart`：仅注释提及 `dl.baocode.dev`，行为依赖 `lib/link/phone_downloads.dart`（他 slice 处理）。
- `tool/score_contributors.mjs` / `score_contributors.test.mjs`：上游 `baocode-dev/baocode` 社区评分工具，仓库/组织名是数据而非本产品品牌。
- `tool/test_bash_exe.ps1`：「BaoCode Bash」是外部 `baocode-dev/bash-exe` 产物自身标识（`lib/bash_exe` 同源）。
- `tool/testflight.mjs`：`dev.baocode.mobile` 为未移植的移动端 App bundle id。
- `tool/remote_plugin_e2e.sh`、`tool/ssh_e2e.sh`、`tool/test_remote_server*.{sh,ps1}`：容器/镜像/临时目录前缀 `baocode-*` 与 env 名（内部测试标识），引用的 `baocode-server-*` 产物名保留。
- `tool/make_brand_assets.py` 绘制内容仍为上游 BaoCode 标记矩形；1t-code 图标已由 `step-build-identity` 替换到 `assets/branding/app_icon.png`、`windows/runner/resources/` 与 macOS `Assets.xcassets`，若需重新生成 `site/brand/` 标记应另取 1t 图形。
- `tool/e2e`、`tool/perf`、`tool/showcase`、`tool/preview`、`tool/welcome_demo` 中 `import 'package:baocode/...'`、`BaoCodeApp` 类名及示例数据字符串保留（包名未改）。
- `tool/engine/**`、`tool/engine/README.md` 未重写（引擎补丁与版本哈希与上游 Flutter 3.47.5 绑定）。

## 后续依赖（已记录，不在本 slice）

- `lib/update/update_manifest.dart` 域名白名单仍为 `baocode.dev`，`release_manifest.dart` 生成的 GitHub Releases 链接需在 update 侧放宽/改白名单与 `defaultManifestUrl`。
- `lib/platform/context_menu_io.dart` 的 `BaoCode` 注册表键、`extensionId` 尚未改名（见上）。
- `tool/baocode.iss` 注释仍提及 `baocode.dev/import`、`activate`（仅注释，描述上游导入/通道协议）。
