# Step: build identity → 1t-code

把构建/应用身份从 BaoCode 改为 1t-code（仅构建元数据、可执行名、窗口标题、图标、平台元数据；未改 Dart 源码与 pubspec name）。

## 改名清单（文件:改动）

- `windows/CMakeLists.txt`: `project(baocode …)` → `project(1t-code …)`；`BINARY_NAME` `"baocode"` → `"1t-code"`（产物 `1t-code.exe`）。保留 `baocode-browser-host` / `baocode_wer` 目标名（Dart 侧硬编码，见下）。
- `windows/runner/Runner.rc`: CompanyName/FileDescription/ProductName → `1t-code`；InternalName → `1t-code`；OriginalFilename → `1t-code.exe`；LegalCopyright → `Copyright (C) 2026 1Titan; BaoCode contributors (GPL-3.0)`（保留 BaoCode 版权归属，GPL 合规）。
- `windows/runner/main.cpp`: 单实例 Mutex `Local\BaoCode.SingleInstance` → `Local\1t-code.SingleInstance`；窗口标题 `L"BaoCode"` → `L"1t-code"`。
- `windows/runner/app_windows.cpp`: 新建窗口默认标题 → `1t-code`。
- `windows/runner/attention.cpp`: 托盘默认 tooltip → `1t-code`。
- `windows/runner/crash_report.cpp`: 挂起报告头 `BaoCode %s` → `1t-code %s`。
- `linux/CMakeLists.txt`: `BINARY_NAME` → `"1t-code"`；`APPLICATION_ID` `dev.baocode.desktop` → `dev.onet.onet_code`（D-Bus 名不能含连字符/数字开头）。
- `linux/runner/my_application.cc`: `gtk_window_set_title` `"BaoCode"` → `"1t-code"`。
- `macos/Runner/Configs/AppInfo.xcconfig`: `PRODUCT_NAME` → `1t-code`；`PRODUCT_BUNDLE_IDENTIFIER` → `dev.onet.onet-code`；版权同上。
- `macos/Runner.xcodeproj/project.pbxproj`: `BaoCode.app` → `1t-code.app`；TEST_HOST 可执行名同步；RunnerTests / FinderExtension bundle id → `dev.onet.onet-code.*`。
- `macos/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme`: BuildableName → `1t-code.app`。
- `macos/Runner/Info.plist`: `CFBundleURLName` → `$(PRODUCT_BUNDLE_IDENTIFIER)`；3 处权限用途文案 BaoCode → 1t-code。URL scheme `baocode` 保留（FinderSync.swift/AppDelegate.swift 协议）。
- `macos/Runner/AppWindows.swift`: 默认窗口标题 → `1t-code`。
- `macos/FinderExtension/Info.plist`: CFBundleDisplayName → `1t-code`，版权同上。
- `macos/FinderExtension/FinderSync.swift`: 工具栏名/提示/“Open with”文案 → `1t-code`。

## 图标替换（来源 git tag `legacy/pre-baocode:assets/icon/`）

- `windows/runner/resources/app_icon.ico`、`app_icon_dev.ico` ← `1t-icon.ico`（Debug 也暂用同一图标，无 DEV 角标）。
- `assets/branding/app_icon.png` ← `1t-icon.png`（256×256；About 对话框与 linux 打包使用）。
- `macos/Runner/Assets.xcassets/AppIcon.appiconset` 与 `AppIcon-Dev.appiconset` 的 16/32/64/128/256/512/1024 png 由 256px 1t 图标放大重采样生成。

## 保留的 baocode 引用及理由

- 通道名 `baocode/window|drop|open|logs|…`、`baocode-frame`：与 Dart 侧 MethodChannel 协议一一对应，改则断开。
- `baocode-browser-host` 可执行名、`dev.baocode.browser` 清单名、`baocode-browser.port/.sock`、注册表 `Software\BaoCode`、`%APPDATA%\baocode`、`BaoCode-Login`、`BaoCode Markdown` 剪贴板格式：与 Dart（browser_bridge.dart、log_folder 等）共享的命名/数据路径，保持兼容。
- 参数 `--baocode-cli/-agent/-link`：Dart `code_args.dart` 与安装脚本使用。
- macOS URL scheme `baocode://`、Bonjour `_baocode._tcp`、`baocode/stash` 快捷键 id：协议/与手机端配对。
- `BAOCODE_DEV_ICON`、`BAOCODE_*` 环境变量：内部宏/环境键名。

## 需后续 Dart/脚本侧同步（不在本 slice）

- `lib/diagnostics/crash_reports.dart`：`AppCrash_baocode.exe_` 与 `BaoCode-*.ips` 正则需要接受 `1t-code.exe` / `1t-code-`。
- `lib/platform/shell_command_io.dart` bundleId、`context_menu_io.dart` extensionId 需改为 `dev.onet.onet-code`；`lib/update/installer_io.dart` 注释。
- `tool/baocode.iss`、`tool/package_linux_deb.sh`、`tool/check_windows_runner.sh`：exe 名 `baocode.exe` → `1t-code.exe`、desktop/图标名同步。
- `assets/branding/logo.svg` 仍为 BaoCode 标记（UI 单色 tint 用），由 UI/品牌 owner 决定替换。
