# D10 构建与发布（D10-build-release）

层：**infra** ｜ 依赖：D01、D02、D03、D04、D05、D06、D07、D08、D09 ｜ 被依赖：D08、D09

## 1. 概述与职责

D10 是 1t-code 的「构建、打包、发布与官网」基础设施领域，位于分层架构的最底层 infra 层。它不参与应用运行时的业务逻辑，但决定了应用如何被编译成各平台产物、如何被签名发布、如何被已安装客户端更新，以及官网下载页如何列出这些产物。

主要职责：

- **应用清单与本地化配置**：`pubspec.yaml` 定义应用名 `baocode`、版本号（当前 `2.0.19+52`）、Flutter workspace 下的 13 个自有包、全部依赖、打包资源与字体；`l10n.yaml` 驱动 `flutter gen-l10n` 从 `lib/l10n/*.arb` 生成 `app_localizations*.dart`。
- **各平台原生 Runner**：维护 `windows/`、`linux/`、`macos/`、`web/` 四个平台壳工程（CMake / Xcode / Swift / Web 启动页），包括浏览器原生消息宿主（BrowserBridge）、Windows 错误报告模块（`windows/wer`）、macOS Finder 扩展（`macos/FinderExtension`）等原生组件。
- **构建与打包工具链**：`tool/` 下的 Dart/Shell/PowerShell 脚本负责 Windows 安装包（Inno Setup）、macOS 通用二进制拆分与 DMG/ZIP、Linux .deb 与便携 tar.gz、远程服务端 `baocode-server` 交叉编译、版本号递增、发布说明草稿、站点 changelog 生成、图标/表情/语言资源生成、内核宿主资源打包等。
- **发布签名与更新清单**：`tool/release_manifest.dart` 计算产物 SHA-256 并用 Ed25519（`lib/update/update_signature.dart` 公钥）签名，写出 `update-manifest.json`。
- **持续集成与发布流水线**：`.github/workflows/` 下 `release.yml`（tag 触发构建签名发布）、`checks.yml`（PR 静态分析与夜间测试）、`bao_iroh.yml`（Rust iroh 预编译缓存），以及 `.github/actions/` 共享复合动作。
- **官网与下载页**：`site/` 为 Cloudflare 直接托管的静态站点（`site/README.md` 说明其构建约定），`site/download.js` 与 `site/index.html` 展示由更新清单 `downloads` 字段驱动的下载链接。
- **内核宿主资源打包**：`tool/bundle_kernel_host.dart` 用固定版本 Bun 1.4.2 将 `kernels/` 编译为 `assets/kernel_host/`（`runner.js`、`sdk.js`、`acp.js`、`bundled.tar.gz`、`catalog.json`、`VERSION`），供 D09 引擎与内核宿主域运行时使用。

## 2. 范围（目录 / 文件 / 包清单表）

| 路径 | 类型 | 说明 |
| --- | --- | --- |
| `pubspec.yaml` | 文件 | Flutter 应用清单：版本 `2.0.19+52`、workspace 包列表、依赖、`flutter.assets`/`fonts`、`generate: true` |
| `pubspec.lock` | 文件 | 依赖锁定文件 |
| `l10n.yaml` | 文件 | gen-l10n 配置：`arb-dir: lib/l10n`、模板 `app_en.arb`、输出类 `AppLocalizations` |
| `analysis_options.yaml` | 文件 | 静态分析规则（CI `flutter analyze` 使用） |
| `dart_test.yaml` | 文件 | 测试配置 |
| `devtools_options.yaml` | 文件 | DevTools 配置 |
| `windows/` | 目录（103 文件） | Windows 原生工程：`windows/CMakeLists.txt` 根构建、`windows/runner/` C++ 窗口与引擎宿主、`windows/BrowserBridge/` 原生消息宿主、`windows/wer/` 崩溃报告模块 |
| `linux/` | 目录（15 文件） | Linux GTK 原生工程：`linux/CMakeLists.txt`、`linux/runner/my_application.cc`、`linux/BrowserBridge/` |
| `macos/` | 目录（55 文件） | macOS 原生工程：`macos/Runner/`（`AppDelegate.swift`、`MainFlutterWindow.swift`）、`macos/BrowserBridge/host.c`、`macos/FinderExtension/FinderSync.swift`、`macos/packaging/`、Xcode 工程 |
| `web/` | 目录（7 文件） | Web 平台模板：`web/index.html`、`web/manifest.json`、`web/favicon.png`、`web/icons/` |
| `tool/` | 目录（78 文件） | 构建/发布/生成脚本：`tool/build_windows.dart`、`tool/build_macos.dart`、`tool/build_remote_server.dart`、`tool/fetch_remote_server.dart`、`tool/bundle_kernel_host.dart`、`tool/release_manifest.dart`、`tool/bump_version.dart`、`tool/build_changelog.dart`、`tool/draft_release_notes.dart`、`tool/publish_plugins.dart`、`tool/baocode.iss`、`tool/package_linux_deb.sh`、`tool/engine/`、`tool/generate_*.mjs` 等 |
| `scripts/` | 目录（1 文件） | `scripts/port-shots/capture.ps1`：隔离数据目录启动应用并截取窗口证据图的 PowerShell 脚本 |
| `assets/` | 目录（1239 文件） | 随应用打包的静态资源：`assets/kernel_host/`（由 `tool/bundle_kernel_host.dart` 生成）、`assets/lsp/`、`assets/material_icons/`、`assets/codicons/`、`assets/icons/`、`assets/model_icons/`、`assets/provider_logos/`、`assets/branding/`、`assets/keymaps/`、`assets/sounds/`、`assets/emoji/`、`assets/network/`、`assets/welcome/` |
| `.github/` | 目录（9 文件） | CI：`.github/workflows/release.yml`、`.github/workflows/checks.yml`、`.github/workflows/bao_iroh.yml`；共享动作 `.github/actions/bao-iroh-prebuilt`、`.github/actions/setup-rust`、`.github/actions/wait-for-artifact`；issue/PR 模板 |
| `site/` | 目录（185 文件） | 官网静态资源：`site/index.html`、`site/download.html`、`site/download.js`、`site/changelog.html`、`site/zh/`、`site/mocks/`、`site/shots/`、`site/README.md` 等 |
| `release-notes/` | 目录 | 每个版本中英文发布说明 `release-notes/<marketing>.en.md` / `.zh.md`，由 `tool/bump_version.dart` 起草、`tool/build_changelog.dart` 汇总进官网 |
| `browser_extension/` | 目录 | 浏览器扩展源码，其原生消息宿主由 `windows/BrowserBridge/host.cpp`、`macos/BrowserBridge/host.c` 构建 |

> 范围统计：D10 目录共约 1694 个文件（`windows` 103、`linux` 15、`macos` 55、`web` 7、`tool` 78、`scripts` 1、`assets` 1239、`.github` 9、`site` 185，加根清单 `pubspec.yaml`、`l10n.yaml`）。

### 2.1 版本与发布相关工具清单（均在 `tool/`，全部真实存在）

| 工具文件 | 作用 |
| --- | --- |
| `tool/build_windows.dart` | 构建 Windows Release bundle，校验必需文件（exe、DLL、BrowserBridge、wer、vdd、iroh、data），调用 Inno Setup（`tool/baocode.iss`）生成 `-setup.exe` / `-setup-arm64.exe` / `-setup-channel.exe` |
| `tool/build_macos.dart` | 构建 macOS 通用包，按架构瘦身（arm64/x64），生成 `.dmg` 与更新用 `.zip`，可选 Developer ID 签名与公证 |
| `tool/build_remote_server.dart` | 用 `dart compile exe` 编译 `baocode-server`（Linux x64/arm64/riscv64、macOS x64/arm64、Windows x64/arm64），输出 `.gz` 与 `servers.json` |
| `tool/fetch_remote_server.dart` | 从 GitHub Release（tag `remote-<VERSION>`）获取已发布的远程服务端构建 |
| `tool/release_manifest.dart` | 签名产物并写出 `update-manifest.json`，支持标准版与 `-channel` 渠道版、`downloads` 字段、密钥生成与公钥打印 |
| `tool/bump_version.dart` | 同步递增 `pubspec.yaml` 与 `lib/update/version.dart`，并起草发布说明 |
| `tool/build_changelog.dart` | 从 `release-notes/` 生成 `site/changelog.html` 与 `site/zh/changelog.html` |
| `tool/draft_release_notes.dart` | 起草某版本的发布说明草稿 |
| `tool/bundle_kernel_host.dart` | 用 Bun 1.4.2 构建 `assets/kernel_host/` 六个产物并计算 `VERSION`（前 16 位 SHA-256） |
| `tool/publish_plugins.dart` | 打包官方插件并生成签名的插件注册表索引（默认注册表地址为空） |
| `tool/package_linux_deb.sh` | 在 Ubuntu 上把 `flutter build linux --release` 产物打成 `.deb` 与便携 tarball，支持 `--channel` |
| `tool/baocode.iss` | Inno Setup 安装脚本模板，接收 `BundleDir`/`AppVersion`/`OutDir`/`Arch`/`Edition` 定义 |
| `tool/engine/` | Windows 文本渲染引擎补丁（`windows_text.patch`、`flutter_windows.dll`、`build_windows_engine.ps1`） |

## 3. 关键文件

- `pubspec.yaml` — 应用清单：版本 `2.0.19+52`、13 个 workspace 包、依赖、资源目录与 codicon 字体、`generate: true` 触发 gen-l10n。
- `l10n.yaml` — `flutter gen-l10n` 配置，把 `lib/l10n/app_en.arb` 及翻译生成 `AppLocalizations`。
- `windows/CMakeLists.txt` — Windows 根 CMake：装配 `runner`、`BrowserBridge`、`wer`、VC++ 运行库、`native_assets`、`flutter_assets` 与 `app.so` 安装规则。
- `windows/runner/main.cpp` — Win32 入口 `wWinMain`：单实例互斥量 `1t-code.SingleInstance`、命令行路径转交、窗口尺寸与 DPI 放置。
- `windows/BrowserBridge/host.cpp` — Windows 浏览器原生消息宿主 `baocode-browser-host.exe`：读写 `baocode-browser.port` 与 token，经本机回环端口桥接扩展与 D07 浏览器桥。
- `linux/CMakeLists.txt` — Linux GTK Runner 的 CMake 配置：可执行名 `1t-code`、应用 ID `dev.onet.onet_code`、`$ORIGIN/lib` rpath。
- `macos/Runner/MainFlutterWindow.swift` — macOS 多窗口宿主 `BaoWindow`：透明标题栏、拖放、窗口通道 `baocode/window`、多视图引擎共用。
- `macos/FinderExtension/FinderSync.swift` — macOS Finder 扩展（`FinderExtension.appex`），由设置页开启后在右键菜单提供入口。
- `web/index.html` — Flutter Web 启动模板：`manifest.json`、图标与 `flutter_bootstrap.js`。
- `tool/build_windows.dart` — Windows 分发构建与打包：校验必需文件、OpenSSH 下载校验、符号保存、调用 ISCC 生成安装包并整理 `build/installers`。
- `tool/build_macos.dart` — macOS 分发构建与打包：通用包按架构瘦身、DMG 背景、Developer ID 签名/公证、生成 `.dmg` 与 `.zip`。
- `tool/release_manifest.dart` — 生成 `update-manifest.json`：SHA-256、Ed25519 签名、平台/架构/渠道条目、`?sha256=` 缓存规避链接、`downloads` 字段。
- `tool/bundle_kernel_host.dart` — 把 `kernels/` 打包到 `assets/kernel_host/`：`--check` 校验、Bun 版本锁定、确定性 tar.gz 与 `VERSION` 哈希。
- `.github/workflows/release.yml` — tag `v*` 触发的发布流水线：版本校验、Windows 构建、清单签名、先传安装包后传清单的 GitHub Release 发布。
- `site/README.md` — 官网 `site/` 的托管约定、页面结构、双语与生成流程说明。

## 4. 核心组件与数据流

### 4.1 组件划分

1. **清单与本地化（Manifest & L10n）**：`pubspec.yaml` + `l10n.yaml`。`flutter pub get` 时自动运行 gen-l10n，从 `lib/l10n/*.arb` 生成 `lib/l10n/app_localizations*.dart`；`version:` 必须与 `lib/update/version.dart` 的 `appVersionString` 一致（`release.yml` 的 `check` 作业与测试校验）。
2. **桌面 Runner 层**：
   - Windows：`windows/CMakeLists.txt` → `windows/runner/main.cpp`（`wWinMain`）→ `windows/runner/flutter_window.cpp`（引擎、通道、`log_folder`、`hang_watchdog`）→ `windows/BrowserBridge/host.cpp`（`baocode-browser-host.exe`）+ `windows/BrowserBridge/dev.baocode.browser.json`；`windows/wer/` 输出 `baocode_wer.dll`。
   - Linux：`linux/CMakeLists.txt` → `linux/runner/my_application.cc`（GTK 窗口与文件对话框通道）→ `linux/BrowserBridge/`（复用 `macos/BrowserBridge/host.c` 源码，经 Unix socket + `SO_PEERCRED`）。
   - macOS：`macos/Runner/AppDelegate.swift` 与 `macos/Runner/MainFlutterWindow.swift`（多窗口）、`macos/BrowserBridge/host.c`（`baocode-browser-host`）、`macos/FinderExtension/`（.appex）、`macos/packaging/`（DMG 背景）。
   - Web：`web/index.html`、`web/manifest.json`、`web/icons/`。
3. **构建工具链（`tool/`）**：
   - Windows 打包：`tool/build_windows.dart` 运行 `flutter build windows --release`（可带 `--channel`、`--arch arm64`、`--patched-engine`），下载并校验 OpenSSH for Windows（`10.0.0.0p2-Preview`），收集远程服务端清单，保存 `build/symbols/app.windows-*.symbols`，最后以 `/DBundleDir /DAppVersion /DOutDir /DArch /DEdition` 调用 `ISCC.exe tool/baocode.iss` 输出 `build/installers/1t-code-<marketing>-setup*.exe`。
   - macOS 打包：`tool/build_macos.dart` 把 Flutter 通用构建用 `ditto --arch` 拆成 arm64/x64，嵌入远程服务端 `VERSION`/`servers.json` 与 Finder 扩展，生成 DMG（`macos/packaging/dmg-background.tiff`）和更新用 zip；按环境变量 `BAOCODE_MACOS_SIGN_IDENTITY` / `BAOCODE_NOTARY_KEY*` 做签名与公证。
   - Linux 打包：`tool/package_linux_deb.sh` 把 `build/linux/<arch>/release/bundle` 放入 `/opt/1t-code`，生成 `.desktop`、wrapper 脚本和 `.deb`（`--channel` 额外依赖 `libwebkit2gtk-4.1-0`）。
   - 远程服务端：`tool/build_remote_server.dart` 编译 `packages/bao_remote/bin/baocode_server.dart` 为 7 个平台产物，输出 `baocode-server-<platform>`、`.gz`、`VERSION`、`servers.json`（下载源 `remote-<VERSION>` tag）；`tool/fetch_remote_server.dart` 供非本机架构复用已发布产物。
   - 内核宿主：`tool/bundle_kernel_host.dart` 以 Bun 构建 `kernels/host`、`kernels/sdk`、`kernels/acp` 与官方插件，写出 `assets/kernel_host/{runner.js,sdk.js,acp.js,bundled.tar.gz,catalog.json,VERSION}`；`--check` 供 CI 验证资源未过期。
   - 辅助生成器：`tool/generate_codicons.mjs`、`tool/generate_emoji.mjs`、`tool/generate_material_icons.mjs`、`tool/generate_mason_registry.mjs`、`tool/generate_lsp_languages.mjs`、`tool/generate_shell_integration_scripts.dart`、`tool/generate_encoding_tables.py`、`tool/make_download_qr.dart`、`tool/make_brand_assets.py`、`tool/make_mock_icons.py` 等生成 `assets/` 与 `site/` 下的受控资源。
4. **发布与签名组件**：`tool/release_manifest.dart`。读取 `ONE_T_SIGNING_KEY`（或旧名 `BAOCODE_UPDATE_SIGNING_KEY`，或 `~/.1t-code/signing.key`）；先校验派生公钥等于 `lib/update/update_signature.dart` 的 `updatePublicKey`；对每个平台产物计算 size 与 SHA-256，构造签名载荷（`baocode-update-v1` / version / platform / size / sha256）做 Ed25519 签名；输出 `update-manifest.json`（`version`、`pubDate`、`notes`、`minimumVersion`、`platforms`、`downloads`），并强制回读校验 `UpdateManifest.parse`。
5. **CI 工作流**：
   - `.github/workflows/release.yml`：`on.push.tags: ['v*']` 或 `workflow_dispatch`；`check` 作业校验 `pubspec.yaml` 版本与 `lib/update/version.dart` 一致、格式为 `x.y.z+build`、tag 等于 `v<marketing>`；`windows` 作业克隆 Flutter 3.47.5、安装 Inno Setup、Bun 1.4.2、通过 `.github/actions/bao-iroh-prebuilt` + `.github/actions/setup-rust` 准备 Rust，执行 `dart run tool/build_windows.dart`，用 `ONE_T_SIGNING_KEY` 运行 `tool/release_manifest.dart`，上传 artifact，tag 场景下 `gh release create` 先传安装包再 `gh release upload` 清单。
   - `.github/workflows/checks.yml`：PR/push 到 main 时运行 `flutter analyze --fatal-infos` 与变更 Dart 文件 `dart format --output=none --set-exit-if-changed`；`kernels` 作业在 `kernels/`、`assets/kernel_host`、`tool/bundle_kernel_host.dart` 等变更时用 Bun 1.4.2 运行 `bun test` 并校验 `assets/kernel_host/`；夜间定时运行 app 分片测试与各包测试，失败时自动开 issue。
   - `.github/workflows/bao_iroh.yml`：在 main 上预编译 `packages/bao_iroh/rust` 产出的 iroh 原生库并写入缓存，供 `release.yml` 等通过 `.github/actions/bao-iroh-prebuilt` 复用。
6. **官网站点**：`site/` 由 Cloudflare 原样托管（无构建步骤），`site/index.html`、`site/download.html`、`site/download.js`、`site/changelog.html`、`site/zh/`、`site/mocks/`、`site/shots/`、`site/activate.html`、`site/channels.json` 等；`changelog.html` 由 `tool/build_changelog.dart` 从 `release-notes/` 生成；下载页读取更新清单中的 `downloads` 字段（`tool/release_manifest.dart` 写入）。

### 4.2 发布数据流（概要）

```
tool/bump_version.dart
  ├─ 更新 pubspec.yaml version 与 lib/update/version.dart appVersionString
  └─ tool/draft_release_notes.dart → release-notes/<marketing>.{en,zh}.md
        ↓ git tag v<marketing> && git push
.github/workflows/release.yml
  ├─ check: pubspec.yaml == lib/update/version.dart，tag == v<marketing>
  └─ windows: tool/build_windows.dart → build/installers/1t-code-<marketing>-setup.exe
        ↓ ONE_T_SIGNING_KEY
     tool/release_manifest.dart → build/installers/update-manifest.json
        ↓ gh release create（先 setup.exe）→ gh release upload（后 manifest）
GitHub Releases: v<marketing>/1t-code-<marketing>-setup.exe + update-manifest.json
        ↓ 客户端（D08 更新服务）读取 latest/download/update-manifest.json
D08 UpdateService → 下载/校验 SHA-256 + Ed25519 → UpdateInstaller 静默安装并重启
```

`tool/build_changelog.dart` 再把 `release-notes/` 渲染为 `site/changelog.html` 与 `site/zh/changelog.html`，与 `tool/release_manifest.dart` 写出的 `downloads` 一同服务官网下载页。

## 5. 依赖关系

按固定依赖表：

- **D10 依赖**：D01、D02、D03、D04、D05、D06、D07、D08、D09（全部领域）。原因：构建与发布需要打包 `lib/`（D01–D08 的 Dart 代码）、工作区包 `packages/`（D05/D06/D09 的原生与引擎代码）、`kernels/`（D09 内核源码）以及 `lib/update/`（D08 更新服务消费的清单格式）。
- **依赖 D10 的领域**：D08、D09（固定依赖表中 D08→[D02,D03,D06,D10]、D09→[D06,D07,D08,D10]）。D08 的平台/更新领域消费 `tool/release_manifest.dart` 产出的 `update-manifest.json`，D09 的引擎与内核宿主领域消费 `tool/bundle_kernel_host.dart` 产出的 `assets/kernel_host/`。
- **跨域协作（不在依赖表中但真实存在）**：D07 浏览器调试域依赖 `windows/BrowserBridge/host.cpp`、`macos/BrowserBridge/host.c` 与 `.json` 清单提供的原生消息宿主；D06 远程网络域依赖 `tool/build_remote_server.dart` 产出的 `baocode-server`；D01 外壳域通过 `pubspec.yaml` 的 `flutter.assets`、`fonts` 读取打包资源。

## 6. 扩展点与风险 / 已知环

### 扩展点

- **新增平台/架构**：在 `tool/build_windows.dart`（`_architectures`、`_required`）、`tool/build_macos.dart`（`_architectures`、`_required`）、`tool/package_linux_deb.sh`（`uname -m` 分支）、`tool/release_manifest.dart`（`_windowsArchitectures`/`_macArchitectures`/`_linuxArchitectures`）四处同步扩展。
- **渠道版构建**：`tool/build_windows.dart --channel`、`tool/build_macos.dart --channel`、`tool/package_linux_deb.sh --channel` 与 `tool/release_manifest.dart` 的 `-channel` 选项，生成独立签名的渠道产物并写入 `downloads.<os>.channel`。
- **新资源目录**：先在 `pubspec.yaml` 的 `flutter.assets` 登记，再由 `tool/generate_*.mjs` 等脚本生成，避免手工维护大体积资源。
- **内核宿主更新**：修改 `kernels/` 后运行 `dart run tool/bundle_kernel_host.dart`，CI `checks.yml` 的 `kernels` 作业与 `--check` 保证 `assets/kernel_host/VERSION` 一致。
- **发布说明**：在 `release-notes/<marketing>.en.md`/`.zh.md` 写入，再运行 `dart run tool/build_changelog.dart` 更新官网。
- **CI 复合动作**：`.github/actions/` 下的 `bao-iroh-prebuilt`、`setup-rust`、`wait-for-artifact` 可被多个 workflow 复用。

### 风险与已知问题

- **发布流程未全量实跑**：`docs/auto-update.md` 第 7 节明确指出真实 GitHub Release 端到端、workflow 的 Inno Setup/Bun/Rust/OpenSSH 环境未在 Actions 上验证；macOS/Linux 资产未纳入 `release.yml`（当前仅 Windows x64 构建发布），而 `tool/build_macos.dart`、`tool/package_linux_deb.sh`、`tool/release_manifest.dart` 已支持多平台，存在文档与 CI 实现不同步的风险。
- **版本双写**：`pubspec.yaml` 与 `lib/update/version.dart` 必须一致，只能通过 `tool/bump_version.dart` 修改，手工改动会被 `release.yml` 的 `check` 作业与测试拦截。
- **签名密钥单点**：`updatePublicKey` 同时被插件注册表/安装器与 `tool/publish_plugins.dart` 复用；私钥泄露可签发被所有客户端接受的更新，当前 `ONE_T_SIGNING_KEY` 为 GitHub Actions secret。
- **原生工程分散**：同一概念需在 Windows/Linux/macOS 三套工程重复维护（例如 BrowserBridge 的 Windows `host.cpp` 与 macOS/Linux `host.c`；`_required` 清单在 `build_windows.dart` 与 `build_macos.dart` 各一份），遗漏会导致构建成功但运行期缺文件。
- **生成文件体量**：`l10n.yaml` 触发的 `lib/l10n/app_localizations*.dart` 由 ARB 自动生成（约 7.6 万行），不应手工编辑；`assets/` 下 `material_icons`、`emoji`、`lsp` 等目录合计超千个文件，需由生成脚本维护。
- **子目录文档过时**：`docs/release.md` 描述了旧的多作业流程（remote/macos/windows/linux/publish 上传 R2），与当前 `.github/workflows/release.yml`（仅 Windows 作业 + GitHub Releases）存在差异，以代码与 `docs/auto-update.md` 为准。
- **本领域内部无依赖环**：D10 不依赖业务领域，也不被业务领域通过代码反向依赖（只通过固定依赖表被 D08、D09 声明依赖），因此不形成数据层依赖环。

## 7. 交互流程

- **F06 自动更新与发布**：D10 处于流程起点——`.github/workflows/release.yml` 触发 `tool/build_windows.dart` 构建安装包，再由 `tool/release_manifest.dart` 用 Ed25519 签名并写出 `update-manifest.json`，先上传安装包后上传清单到 GitHub Release；随后由 D08 的 `UpdateService` 拉取清单、校验 SHA-256/Ed25519，D01 设置/通知触发 `UpdateController`，最终 D08 `UpdateInstaller` 安装并重启。
- **F04 SSH 远程主机项目**：D10 通过 `tool/build_remote_server.dart` 预构建 `baocode-server` 七个平台产物与 `servers.json`，随安装包只携带 `VERSION`/`servers.json`，D06 的远程主机连接时按清单下载对应构建并放到 `~/.1t-code-server/<VERSION>/`。
- **F07 浏览器扩展桥与网页自动化**：D10 提供原生消息宿主——Windows 的 `windows/BrowserBridge/host.cpp` 与安装清单 `windows/BrowserBridge/dev.baocode.browser.json`、macOS/Linux 的 `macos/BrowserBridge/host.c`，以及 `tool/baocode.iss` 中写入浏览器的注册表键，使扩展消息能桥接到 D07 的 `lib/browser/browser_bridge.dart`。
- **F08 内核插件安装与 Bun 宿主**：D10 通过 `tool/bundle_kernel_host.dart` 以固定 Bun 1.4.2 打包 `assets/kernel_host/runner.js`、`sdk.js`、`acp.js`、`bundled.tar.gz`、`catalog.json`、`VERSION`，安装包随 `pubspec.yaml` 资源声明携带，供 D09 的 `kernels/host/src/runner.ts` 与 D03 的插件代理会话使用。
- **F01 应用启动与数据目录解析**：D10 的原生 Runner（`windows/runner/main.cpp`、`linux/runner/my_application.cc`、`macos/Runner/MainFlutterWindow.swift`）负责窗口/引擎创建与命令行/单实例处理，随后进入 Dart 侧 `lib/main.dart`（D01/D08）。
