# Step window-brand：通知/托盘/窗口标题/平台品牌文案 BaoCode → 1t-code

范围：`lib/notifications/**`、`lib/window/**`、`lib/platform/**`。只改显示文案与随 t1-build-identity 变更的 macOS bundle id；未改 import、类名、MethodChannel 名、命令行参数、URL scheme、注册表键。

## 改动清单（文件:改动）

- `lib/notifications/attention_service.dart:195-197`：托盘 tooltip `'BaoCode'` → `'1t-code'`；`'BaoCode · ${l10n.trayWaitingCount(...)}'` → `'1t-code · ...'`。
- `lib/notifications/system_sounds_io.dart:105`：Linux `notify-send --app-name=BaoCode` → `--app-name=1t-code`（桌面通知来源应用名）。
- `lib/window/app_windows.dart:155-158`：窗口标题后缀 ` — BaoCode` → ` — 1t-code`（如 `a — 1t-code`），同步注释。
- `lib/window/app_windows.dart:822`：远程 `code` 命令报错 `"BaoCode's code command only opens files and folders."` → `"1t-code's ..."`。
- `lib/window/app_windows.dart:1011`：标题注释同步为 `1t-code`。
- `lib/platform/error_log.dart:155`：错误日志文件头 `--- BaoCode <ver> · ...` → `--- 1t-code <ver> · ...`。
- `lib/platform/event_log.dart:155`：事件日志文件头 `--- BaoCode <ver> · ...` → `--- 1t-code <ver> · ...`（解析器按 `--- ` / `· pid N ---` 匹配，不依赖产品名，兼容旧日志）。
- `lib/platform/context_menu_io.dart:26`：macOS Finder 扩展 bundle id `dev.baocode.desktop.FinderExtension` → `dev.onet.onet-code.FinderExtension`（与 t1-build-identity 改后的 `macos/Runner.xcodeproj` 中 `PRODUCT_BUNDLE_IDENTIFIER = dev.onet.onet-code.FinderExtension` 一致）；注释 `BaoCode.app` → `1t-code.app`。
- `lib/platform/shell_command_io.dart:88`：`MacShellCommand.bundleId` `dev.baocode.desktop` → `dev.onet.onet-code`（与 macOS `PRODUCT_BUNDLE_IDENTIFIER = dev.onet.onet-code` 一致，`open -b` 才能找到 1t-code.app）。
- `lib/platform/shell_command_io.dart:126`：macOS `code` 脚本注释 `Opens files and folders in BaoCode (installed by BaoCode's ...)` → `1t-code`。
- `lib/platform/shell_command_io.dart:131`：macOS 脚本 `--version/--help` 报错 `BaoCode's code command ...` → `1t-code's ...`。
- `lib/platform/shell_command_io.dart:336`：Windows `code.cmd` 报错 `BaoCode's code command ...` → `1t-code's ...`。

## 保留的 BaoCode / baocode 引用及理由

- `MethodChannel('baocode/attention')`（attention_host.dart）、`baocode/windows`（window_host.dart）、`baocode/open`（open_requests.dart）：原生通道名，与 `windows/runner/*.cpp`、`macos/Runner/*.swift` 两端必须一致；未改。
- `lib/window/code_args.dart`：`--baocode-cli` / `--baocode-agent` / `--baocode-link` 参数、`.baocode-cli` 请求后缀、`baocode://` URL scheme：与 runner、FinderExtension、安装器/手机端协议共享；保留。
- `lib/platform/context_menu_io.dart:121,134,139`：Windows 上下文菜单注册表键 `Software\Classes\...\shell\BaoCode` / `BaoCodeFastIde`、探测键同名：与 `tool/baocode.iss` 写入的键一致（安装器未改名）；若后续改键需安装器与 Dart 同步，否则检测/卸载失配。
- `lib/platform/context_menu_io.dart`：PowerShell 环境变量名 `BAOCODE_MENU` / `BAOCODE_ICON`、`lib/platform/shell_command_io.dart`：`BAOCODE_USER_PATH`、`Add-Type -Namespace BaoCode`：进程内脚本变量/类型名，非用户可见。
- `lib/platform/shell_command_io.dart:42`：`shellCommandMarker = 'BaoCode shell command'`：已安装脚本的归属标记，改了会认不出旧安装脚本（无法刷新/覆盖/卸载）；保留。
- `lib/platform/shell_command_io.dart:135,206`：临时目录/文件名前缀 `baocode-XXXXXX`、`baocode-shell-command`：内部临时命名。
- `lib/platform/shell_command_io.dart:303`：Windows PATH 安装目录 `%LOCALAPPDATA%\BaoCode\bin`：旧安装的 PATH 条目兼容；属于路径常量（如改需同步迁移/清理旧 PATH 项）。
- `lib/notifications/system_sounds_io.dart:89`：临时音频目录 `baocode-sounds`：内部缓存路径。
- `lib/platform/data_dir.dart:188`：`legacyEnvironmentVariable = 'BAOCODE_DATA_DIR'`：旧环境变量兼容读取（默认目录已是 `~/.1t-code`、`ONE_T_DATA_DIR`，由 t1-datadir 完成）。
- 其余 `BaoCode` 出现处均为代码注释（如 “Open with BaoCode” 说明），非运行时文案，未逐一改写。
- `lib/platform/open_requests.dart`、`lib/platform/native_path.dart`、`lib/platform/app_binding.dart`：仅注释含 BaoCode/baocode，无运行时字符串。

## 待其他代理同步（测试，非本 slice 文件）

改动后以下测试的期望字符串仍是旧品牌，需由测试同步方更新（未运行全量）：

- `test/window/app_windows_test.dart`：标题断言 `'a — BaoCode'`、`'Welcome — BaoCode'` 等（:174, :214, :230, :236, :453, :569）。
- `test/window/multi_window_test.dart:109`：`'baocode — BaoCode'`。
- `test/remote/remote_code_command_test.dart:108`：`"BaoCode's code command only opens files and folders."`。
- `test/platform/error_log_test.dart:42`、`test/platform/event_log_test.dart:47,62,271`、`test/settings/data_dir_service_test.dart:42`：`--- BaoCode ...` 日志头。
- `test/platform/shell_command_test.dart:82,255`：`dev.baocode.desktop`（bundleId → `dev.onet.onet-code`）；:349 `BaoCode's code command`。
- `test/platform/shell_command_test.dart:59,80,342`：`# BaoCode shell command` 标记**未改**，无需调整。
- `test/platform/context_menu_test.dart:45-83`：`dev.baocode.desktop.FinderExtension`（extensionId → `dev.onet.onet-code.FinderExtension`）；注册表键未改，:146-187 无需调整。

## 验证

- `dart format`（Flutter 内置 Dart 3.14.4）：7 个改动文件 0 changed。
- `flutter analyze lib/notifications lib/window lib/platform`：No issues found。
- `flutter test test/notifications`：19/19 通过。
