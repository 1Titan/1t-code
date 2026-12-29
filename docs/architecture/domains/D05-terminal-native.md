# D05 终端与原生（D05-terminal-native）

> 层：`native` ｜ 依赖：`D01`、`D03`、`D06` ｜ 被依赖：`D01`、`D02`、`D04`、`D10`
> 统计口径：6 个库目录下全部 `lib/**.dart`，共 106 个文件 / 31,037 行（不含 test、native 与 tool；另含约 52 个原生/插件源码文件、约 1.54 万行）。

## 1. 概述与职责

D05 是 1t-code 的「终端与原生」层，位于 `native` 层，承载所有需要贴近操作系统或自带原生内核的能力，向上被 IDE 终端、聊天输出渲染、设置页与远程链路调用。它由 6 个目录组成：`packages/bao_xterm`、`packages/bao_pty`、`packages/bao_conpty`、`lib/bash_exe`、`packages/bao_sampler`、`packages/bao_screen`。

职责边界：

- **终端模拟内核**：`packages/bao_xterm` 是 xterm.js（commit `c58ea36`）的纯 Dart 移植，提供 VT/ANSI 解析器、环形缓冲区与无界面 `Terminal`，以及 search、Unicode 11、字素簇、custom glyphs 等插件；不含 Flutter，Web 也可编译。
- **伪终端进程**：`packages/bao_pty` 以 `Pty` / `PtyLaunch` / `PtySignal` / `PtyException` 抽象启动带 PTY 的子进程：macOS/Linux 走 forkpty（C 扩展经 native assets build hook 编译），Windows 走 ConPTY；Web 上 `ptySupported` 为 false。`packages/bao_conpty` 是仅依赖 `dart:ffi` 的 Windows ConPTY 实现，可单独交给远程服务端使用。
- **Windows 命令行与 BaoCode Bash**：`lib/bash_exe` 提供 shell 选择（BaoCode Bash / Git Bash / cmd / PowerShell / 自定义）、BaoCode Bash 的下载/校验/安装/更新/卸载，以及向 Agent 内核注入 shell 环境变量。
- **原生诊断采样**：`packages/bao_sampler` 用 FFI 原生线程采样 UI 线程栈，并在 Linux 安装信号崩溃处理器。
- **远程屏幕串流**：`packages/bao_screen` 是跨平台屏幕捕获、硬件 H.264 编解码、输入注入与低延迟协议插件，支撑手机配对后的屏幕查看。

> 注意：`lib/ide/terminal/`（59 个 Dart 文件，终端面板、渲染器、shell 集成与链接检测）归属 **D04**，它消费 D05 的 `bao_xterm` 与 `bao_pty`；本域只说明接口耦合，不重复计入文件数。

## 2. 范围（目录/文件/包清单）

| 路径 | 类型 | 职责 | Dart 文件数 | 关键原生/配置 |
|---|---|---|---|---|
| `packages/bao_xterm` | 纯 Dart 包（无 Flutter） | xterm.js 内核移植：`common/`（parser、buffer、input、services）、`headless/`（无界面 Terminal）、`addons/`（search、unicode11、unicode_graphemes、webgl custom glyphs）、`browser/`（选择/输入/剪贴板模型）、`testing/` | 84 | `packages/bao_xterm/pubspec.yaml`、`packages/bao_xterm/HANDOFF.md`、`packages/bao_xterm/PORTING.md` |
| `packages/bao_pty` | 纯 Dart 包 + build hook | 跨平台伪终端：macOS/Linux forkpty、Windows 转 bao_conpty；Web stub 抛错 | 5 | `packages/bao_pty/native/bao_pty.c`、`packages/bao_pty/hook/build.dart`、`packages/bao_pty/pubspec.yaml` |
| `packages/bao_conpty` | 纯 Dart 包（仅 FFI） | Windows ConPTY（Windows 10 1809+），无原生库、无 build hook；共享 PTY 类型 | 3 | `packages/bao_conpty/lib/src/pty_types.dart`、`packages/bao_conpty/pubspec.yaml` |
| `lib/bash_exe` | 应用内模块 | Windows shell 选择、BaoCode Bash 安装器与设置页 UI，同时是跨层胶水 | 4 | `lib/bash_exe/bao_bash_stub.dart`（Web stub） |
| `packages/bao_sampler` | 纯 Dart 包 + build hook | UI 线程栈采样（`sampler_native.dart`）与 Linux 崩溃处理器 | 2 | `packages/bao_sampler/native/bao_sampler.c`、`packages/bao_sampler/native/bao_crash.c`、`packages/bao_sampler/hook/build.dart` |
| `packages/bao_screen` | Flutter 插件 | 屏幕捕获、H.264 编解码、输入注入、串流协议与查看端桥 | 8 | `packages/bao_screen/windows/dxgi_capture.cpp`、`packages/bao_screen/linux/x11_capture.cc`、`packages/bao_screen/windows/vdd_client.cpp` |

合计 106 个 Dart 文件（84+5+3+4+2+8）。包均为 `publish_to: none`、版本 `0.1.0`，通过 pub workspace path 依赖；`bao_pty`/`bao_xterm`/`bao_conpty`/`bao_sampler` 库代码不依赖 Flutter，`bao_screen` 是 Flutter 插件。

## 3. 关键文件

- `packages/bao_xterm/lib/common/core_terminal.dart` — CoreTerminal 核心：组合 buffer/parser/input/services 服务并注册 CSI/OSC/DCS 处理器，是 xterm.js c58ea36 的 Dart 移植
- `packages/bao_xterm/lib/headless/public/terminal.dart` — 无界面 Terminal 公共 API（@xterm/headless 风格），供 IDE 终端与聊天 terminal_output 在无渲染环境解析 ANSI 输出
- `packages/bao_xterm/lib/addons/addon_search/search_engine.dart` — SearchEngine 搜索插件：保留 JS 字符串/RegExp 语义的缓冲区查找，驱动终端查找与高亮
- `packages/bao_pty/lib/src/pty.dart` — bao_pty 入口：ptySupported 与 spawnPty，按 dart.library.io 切换 pty_io/pty_stub 并导出 Pty 类型
- `packages/bao_pty/lib/src/pty_io.dart` — 平台 PTY 实现：Windows 转 WindowsPty；macOS/Linux 用 FFI 调 native/bao_pty.c 的 forkpty 并配辅助 isolate 读写与退出码回收
- `packages/bao_conpty/lib/src/windows_pty.dart` — WindowsPty / ConsolePoll：dart:ffi 直接调用 kernel32 ConPTY API 启动进程、匿名管道读写与静默后关闭伪控制台
- `lib/bash_exe/bao_bash.dart` — WindowsShell 枚举、BaoBashHost 接口、ShellSettings 与 BaoBash 状态机：shell 选择、BaoCode Bash 安装/更新/卸载及 coreEnvironment/cliEnvironment 环境注入
- `lib/bash_exe/bao_bash_io.dart` — IoBaoBashHost：在数据目录 tools/bash-exe/<版本>/bash.exe 安装、校验版本并下载 latest.json，经 NetworkProxy 走网络代理
- `lib/bash_exe/bao_bash_view.dart` — CommandLineSettings / BaoBashHint 设置页与输入框提示 UI，跨层引用 D01/D02 主题、设置与面板组件（D01↔D05 环的来源）
- `packages/bao_sampler/lib/bao_sampler.dart` — StackSampler 与 CrashHandler 公共 API：启动 UI 线程栈采样、安装 Linux 崩溃处理器并写事件日志
- `packages/bao_sampler/lib/src/sampler_native.dart` — bao_sampler/bao_crash 的 FFI 绑定（@Native 符号 samplerInit/samplerStart/crashInstall）
- `packages/bao_screen/lib/src/protocol.dart` — 串流二进制协议：ScreenPacketType/ScreenInputKind 与 ScreenProtocol.encode/decode（视频帧、状态 JSON、输入事件、帧确认）
- `packages/bao_screen/lib/src/host_bridge.dart` — BaoScreenHost 与 MethodChannel 桥（dev.baocode.bao_screen/control|encoded_frames|decode_frame）：捕获、编码、输入注入与权限
- `packages/bao_screen/lib/src/viewer_bridge.dart` — BaoScreenViewer 查看端桥与 PiP 生命周期状态（BaoScreenPipState），供手机/配对端显示与交互

（共 14 条，与 `docs/architecture/data/D05-terminal-native.js` 的 `keyFiles` 完全一致。）

## 4. 核心组件与数据流

### 4.1 bao_xterm（终端内核，84 文件）

- **解析层**：`common/parser/` 把 PTY 字节流解析为 escape sequence / CSI / OSC / DCS / APC 事件；`common/input_handler.dart` 解释事件并更新缓冲区、模式与标题。
- **缓冲区与服务**：`common/buffer/` 实现环形缓冲区（`buffer.dart`、`buffer_line.dart`、`buffer_reflow.dart`、`marker.dart` 等），`common/services/` 提供 `buffer_service`、`core_service`、`options_service`、`unicode_service`、`decoration_service`、`osc_link_service` 等。
- **公共入口**：`headless/public/terminal.dart` 包装内部 `headless/terminal.dart`，对外暴露与 `@xterm/headless` 一致的 `Terminal` 接口；`common/public/` 提供 buffer/parser/unicode/addon API 视图；`typings/xterm.dart`、`typings/xterm_headless.dart` 是 xterm.js 类型声明的逐项移植。
- **插件**：`addons/addon_search/`（搜索与装饰）、`addons/addon_unicode11/`（Unicode 11 宽度）、`addons/addon_unicode_graphemes/`（字素簇与压缩属性表）、`addons/addon_webgl/custom_glyphs/`（自定义字形定义，供 IDE 渲染器绘制 Powerline 等）。
- **上层消费方**：D04 的 `lib/ide/terminal/terminal_xterm.dart` 继承 headless `Terminal` 并挂载 Unicode/搜索/装饰插件，渲染器在 `lib/ide/terminal/terminal_renderer.dart`；D02 的 `lib/chat/widgets/terminal_output.dart` 用无界面终端解析命令输出中的 ANSI 控制序列并着色。

### 4.2 bao_pty / bao_conpty（伪终端，5 + 3 文件）

- `bao_pty` 的 `pty.dart` 是唯一稳定入口：`spawnPty(PtyLaunch)`、`ptySupported`，并导出 `Pty`、`PtyLaunch`、`PtySignal`、`PtyException`。条件导入 `pty_io.dart` / `pty_stub.dart` 区分 Web。
- macOS/Linux：`pty_io.dart` 的 `_PosixPty` 通过 `pty_native.dart` 的 `@Native` 绑定调用 `packages/bao_pty/native/bao_pty.c`（`bao_pty_spawn` / `bao_pty_poll` 等）；辅助 isolate 等待终端可读与进程退出，输出经 `Stream<Uint8List>` 返回，退出码由 `Future<int>` 回收。
- Windows：`pty_io.dart` 直接委托 `bao_conpty` 的 `WindowsPty.start(...)`。`windows_pty.dart` 用 `dart:ffi` 加载 kernel32 的 `CreatePseudoConsole` 等 API，创建匿名管道与进程，使用 `ConsolePoll` 在 Dart isolate 上非阻塞轮询输出与退出状态（避免阻塞调用被 Dart 采样分析器遍历栈导致崩溃），并通过 `_Heap` 管理 FFI 内存；进程退出后输出静默约 1 秒再关闭伪控制台。
- 共享类型在 `packages/bao_conpty/lib/src/pty_types.dart`（`PtyLaunch`、`PtySignal`、`Pty` 抽象、`PtyException`）。
- 消费方：D04 的 `lib/ide/terminal/pty.dart`（`startPty`、进程登记与残留清理）与 `lib/ide/terminal/terminal_instance.dart` 驱动终端页；D06 的 `packages/bao_remote/lib/src/server/server_pty.dart` 直接依赖 `bao_conpty`，让远程服务端也能为 SSH 项目提供终端。

### 4.3 lib/bash_exe（Windows 命令行与 BaoCode Bash，4 文件）

- `bao_bash.dart`：`WindowsShell` 枚举（`baoBash` / `gitBash` / `cmd` / `powershell` / `custom`，设置键 `commandLine.shell` / `commandLine.shellPath`）、`BaoBashHost` 抽象、`ShellSettings` 接口与 `BaoBash`（`ChangeNotifier`）状态机。`BaoBash.current` 由 `lib/main.dart` 在启动时注入；`coreEnvironment()` 输出 `BAOCODE_SHELL` / `BAOCODE_BASH`，`cliEnvironment()` 输出 `CLAUDE_CODE_GIT_BASH_PATH`。
- `bao_bash_io.dart`：`IoBaoBashHost` 把每个版本装在 `<数据目录>/tools/bash-exe/<version>/bash.exe`，用 `installed.json` 记录当前版本，从配置清单（`ONE_T_BASH_EXE_URL` / `latest.json`）下载并用 crypto 校验；HTTP 客户端设置 `NetworkProxy.instance.findProxy`。
- `bao_bash_view.dart`：`CommandLineSettings`（Settings → General）与 `BaoBashHint`（聊天输入框上方推荐提示），引用 `lib/theme/`、`lib/settings/pages/`、`lib/chat/panels/`、`lib/ide/ide_button.dart`、`lib/l10n/` 等上层 UI。
- 消费方：`lib/main.dart` 初始化 `BaoBash.current`；D03 的 `lib/kernel/claude_code/dart_core_transport_io.dart` 与 `lib/kernel/claude_code/process_transport_io.dart` 通过 `BaoBash.coreEnvironment()` / `cliEnvironment()` 为 Agent 命令选择 shell；D01/D02 的 `lib/chat/chat_screen.dart`、`lib/settings/pages/general_page.dart` 使用提示与设置面板；D06 的 `lib/remote/remote_mcp_server.dart` 复用 `BaoBashRelease` 清单类型。

### 4.4 bao_sampler（原生采样，2 文件）

- `bao_sampler.dart` 暴露 `StackSampler`（`available`、`start(path, duration, interval)`，默认 3s / 20ms）与 `CrashHandler.install`。
- `sampler_native.dart` 用 `@DefaultAsset` 引用 build hook 编译出的原生资产，`@Native` 绑定 `bao_sampler_init`、`bao_sampler_start`、`bao_crash_install`；原生实现在 `packages/bao_sampler/native/bao_sampler.c` 与 `bao_crash.c`，构建入口为 `packages/bao_sampler/hook/build.dart`（Windows 用 `hook/windows_vswhere.dart` 定位工具链）。
- 数据流：D07 诊断侧的 `lib/diagnostics/jank_sample.dart` 调 `StackSampler.start` 采集卡顿栈到日志目录，`lib/diagnostics/exit_watch.dart` 调 `CrashHandler.install` 在 Linux 写 `crash-*.txt` 与事件日志；`tool/symbolize_jank_sample.dart` 用 CI 符号产物还原 `app.so+0x…` / `libapp.so+0x…` 帧。

### 4.5 bao_screen（远程屏幕插件，8 文件）

- Dart 侧：`protocol.dart` 定义二进制包类型（`videoFrame=0x01`、`statusJson=0x02`、`inputEvent=0x10`、`streamConfigJson`、`frameAck`）及编解码；`host_bridge.dart` 定义 `BaoScreenHost` 与三条 MethodChannel（`dev.baocode.bao_screen/control`、`encoded_frames`、`decode_frame`）及 `BaoScreenChannels`、`ScreenPermissionKind`；`viewer_bridge.dart` 定义查看端桥与 `BaoScreenPipState`；`models.dart` 定义 `ScreenDisplay`、`ScreenHostStatus`、输入/配置事件等模型；`hid_keys.dart` 提供 USB HID 键码与修饰位；`pointer_coalescer.dart` 合并高频指针移动（默认 12ms）；`rate_controller.dart` 实现帧发送决策（`send`/`dropBusy`/`dropAwaitingIdr`）与 AIMD 码率调整。
- 原生侧：Windows `packages/bao_screen/windows/dxgi_capture.cpp`、`packages/bao_screen/windows/mf_h264_encoder.cpp`、`packages/bao_screen/windows/mf_h264_decoder.cpp`、`packages/bao_screen/windows/win_input.cpp`，以及 `packages/bao_screen/windows/vdd_client.cpp`、`packages/bao_screen/windows/vdd_helper.cpp`（虚拟显示辅助，配合 `lib/link/virtual_display_manager.dart`）；Linux `packages/bao_screen/linux/x11_capture.cc`、`packages/bao_screen/linux/wayland_portal.cc`、`packages/bao_screen/linux/h264_codec.cc`、`packages/bao_screen/linux/linux_texture.cc`；另有 macOS、iOS、Android 实现与插件注册。
- 数据流：D06 的 `lib/link/screen_host_service.dart`（`ScreenHostService`）通过 `MethodChannelBaoScreenHost` 订阅权限/显示/帧，`ScreenProtocol.encode/decode` 在 `bao_link` 的 `LinkChannel` 上传输视频帧与输入事件，并把已配对手机接入屏幕会话；`lib/settings/pages/mobile_page.dart` 展示权限与虚拟显示状态。

## 5. 依赖关系

按固定注册表：

- **D05 依赖（出边）**：`D01`、`D03`、`D06`
  - `D01`：`lib/bash_exe/bao_bash_view.dart` 引用 `lib/theme/`、`lib/settings/pages/`、`lib/ide/ide_button.dart`、`lib/l10n/`，且 `lib/bash_exe` 由 `lib/main.dart`、`lib/settings/pages/general_page.dart` 装配；同时 D01 又经 `lib/main.dart` 等依赖 `bash_exe`，形成 **D01↔D05 已知环**。
  - `D03`：`lib/bash_exe/bao_bash.dart` 与 `lib/kernel/claude_code/dart_core_transport_io.dart`、`lib/kernel/claude_code/process_transport_io.dart` 通过 `BaoBash` 静态状态与 `Shell` 环境变量契约协作（内核的 Bash/命令工具选择 Windows shell），在注册表中记作 D05→D03 的接口耦合。
  - `D06`：`lib/bash_exe/bao_bash_io.dart` 使用 `lib/network/network_proxy_io.dart` 的代理，`bao_bash.dart` 复用 `package:bao_remote/protocol.dart` 的 `BaoBashInstall`/`BaoBashRelease`；`packages/bao_conpty` 被 `packages/bao_remote/lib/src/server/server_pty.dart` 使用；`packages/bao_screen` 与 `lib/link/screen_host_service.dart`、`bao_link` 串流协议对接。反向地，D06 被 D05 使用，但 D06 的注册表出边不含 D05。
- **被依赖（入边）**：`D01`、`D02`、`D04`、`D10`
  - `D01`：`lib/main.dart` 初始化 `BaoBash.current` 并打开设置页 `CommandLineSettings`；`lib/settings/pages/general_page.dart` 引用 `bao_bash.dart` / `bao_bash_view.dart`。
  - `D02`：`lib/chat/widgets/terminal_output.dart` 用 `bao_xterm` headless 终端解析命令输出；`lib/chat/chat_screen.dart` 显示 `BaoBashHint`。
  - `D04`：`lib/ide/terminal/pty.dart`、`lib/ide/terminal/terminal_instance.dart` 使用 `bao_pty`；`lib/ide/terminal/terminal_xterm.dart`、`lib/ide/terminal/terminal_find.dart`、`lib/ide/terminal/terminal_colors.dart`、`lib/ide/terminal/terminal_custom_glyphs.dart` 使用 `bao_xterm` 插件。
  - `D10`：`tool/build_windows.dart`、`tool/build_macos.dart` 打包 `bao_pty` 原生框架与 `bao_screen` 虚拟显示 helper；`pubspec.yaml`/workspace 配置声明这些 path 依赖。

## 6. 扩展点与风险 / 已知环

- **已知环 D01↔D05（由 `lib/bash_exe` 引起）**：`lib/bash_exe/bao_bash_view.dart` 直接 import 多个上层 UI 模块（`lib/theme/app_theme.dart`、`lib/chat/panels/interaction_panel.dart`、`lib/settings/pages/settings_widgets.dart`、`lib/ide/ide_menu.dart` 等），而 D01/D02 又 import `lib/bash_exe` 的类型与提示组件。拆分建议：把 `bao_bash_view.dart` 的 Flutter 设置/提示组件上移到 D01/D02，`lib/bash_exe` 只保留纯 Dart 的 `BaoBash`/`BaoBashHost` 与 IO 实现，即可打断 `D05→D01` 出边。
- **跨层越界**：`bao_bash_io.dart` 还直接引用 `lib/platform/data_dir.dart`（D08）与 `lib/network/network_proxy_io.dart`（D06），`bao_bash.dart` 引用 `package:bao_agent`（D09）的 `Shell` 常量；注册表已归并为 D01/D03/D06，但这些隐式依赖在重构时需一并审视。
- **发布与许可约束**：`packages/bao_xterm`、`packages/bao_pty`、`packages/bao_conpty`、`packages/bao_sampler` 均为 `publish_to: none`、版本 0.1.0，暂不发布到 pub.dev；`bao_xterm`/`bao_pty` 源码为 MIT，保留上游 xterm.js 的 `packages/bao_xterm/lib/LICENSE.txt` 与各插件 LICENSE；`packages/bao_xterm/HANDOFF.md` 记录了发布前待办（公开 API 收口、测试改用 `package:test` 等）。应用（GPL-3.0-only）代码不得反向搬入这些包，包需要应用能力时应定义接口由应用实现。
- **原生构建与平台差异**：`bao_pty`（`packages/bao_pty/hook/build.dart`）与 `bao_sampler`（`packages/bao_sampler/hook/build.dart`）依赖 Dart native assets build hook；`bao_conpty` 刻意不用 build hook（仅 `dart:ffi` 调 kernel32），以便 `packages/bao_remote/bin/baocode_server.dart` 可用 `dart compile exe` 编译；Web 端 `ptySupported=false`、`spawnPty` 抛 `PtyException`、`baoBashHost()` 返回 null（`lib/bash_exe/bao_bash_stub.dart`）。
- **Windows 终端稳定性**：`packages/bao_conpty/lib/src/windows_pty.dart` 的 `ConsolePoll` 非阻塞轮询与 `_Heap` 手动内存管理是高风险区；`packages/bao_pty/HANDOFF.md` 记录 Windows 上 Dart 分析器闪退的绕法与 Linux 退出码可能读为 0 的已知问题，且 ConPTY 真进程测试需在 Windows 实机运行。
- **bao_screen 平台碎片化**：`packages/bao_screen` 每个平台有独立原生捕获/编解码/输入注入实现（`windows/`、`linux/`、`macos/`、`ios/`、`android/`），并引入虚拟显示驱动（`vdd_client.cpp`/`vdd_helper.cpp`）与权限管理，主要测试集中在纯 Dart 侧（`protocol_test.dart`、`rate_controller_test.dart`、`pointer_coalescer_test.dart`、`bridges_test.dart`）。
- **xterm 移植体量与保真**：`bao_xterm` 84 个文件按 xterm.js 上游目录逐文件移植（含 `testing/` 测试辅助），`addons/addon_unicode_graphemes/third_party/` 内嵌 unicode 压缩表；改动需对照 `packages/bao_xterm/PORTING.md` / `PARITY.md` 并用 `packages/bao_xterm/tool/xterm_parser_benchmark.dart`、`packages/bao_xterm/tool/xterm_terminal_benchmark.dart` 回归性能。

## 7. 交互流程

- **F01 应用启动与数据目录解析**：`lib/main.dart` 在数据目录解析与 SettingsFiles 加载后把 `settings.bash` 赋给 `BaoBash.current`，使 Windows 命令行 shell 选择在首屏即可用；诊断侧 `lib/diagnostics/exit_watch.dart` 在启动时安装 `CrashHandler`（Linux）。D05 为 F01 提供启动期的 `BaoBash` 装配与原生崩溃处理。
- **F02 Agent 对话回合与工具调用**：D03 内核的 Claude Code 传输层在启动命令进程前调用 `BaoBash.coreEnvironment()` / `BaoBash.cliEnvironment()`（见 `lib/kernel/claude_code/dart_core_transport_io.dart`、`process_transport_io.dart`）决定命令运行在 BaoCode Bash / Git Bash / cmd / PowerShell；命令输出回到对话时，D02 的 `lib/chat/widgets/terminal_output.dart` 用 `bao_xterm` headless 终端还原 ANSI 着色与覆盖行。
- **F04 SSH 远程主机项目**：D06 的 `packages/bao_remote/lib/src/server/server_pty.dart` 直接基于 `packages/bao_conpty` 在远端启动 PTY，使远端项目终端与本地同样走 `Pty` 抽象；D04 终端面板通过 `lib/ide/terminal/pty.dart` 透明复用。
- **F05 手机配对与 Link/iroh**：`lib/link/screen_host_service.dart` 通过 `bao_screen` 的 `BaoScreenHost`/`ScreenProtocol` 把桌面屏幕帧经 `bao_link` 链路投送到已配对手机并接收 HID 输入，`lib/settings/pages/mobile_page.dart` 管理屏幕与输入权限。
- **跨层关系补充**：IDE 终端（D04）的完整交互链路为「用户输入 → `terminal_keyboard.dart` → `Pty.write`（D05）→ shell → `Pty.output` 字节流 → `bao_xterm` 解析/缓冲区 → `terminal_renderer.dart` 绘制」；该链路在本地与远程（F04）共享同一 `bao_xterm` + `bao_pty`/`bao_conpty` 组合。
