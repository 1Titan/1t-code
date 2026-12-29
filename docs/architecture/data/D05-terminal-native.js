window.ARCH_DOMAINS = window.ARCH_DOMAINS || [];
window.ARCH_DOMAINS.push({
  id: "D05",
  slug: "D05-terminal-native",
  name: "终端与原生",
  layer: "native",
  summary: "终端与原生能力层：xterm.js 的纯 Dart 移植（解析器、缓冲区、无界面终端与 search/unicode 插件）、跨平台伪终端进程（macOS/Linux forkpty 与 Windows ConPTY）、Windows 命令行 shell 选择与 BaoCode Bash 安装器、UI 线程栈采样/Linux 崩溃处理，以及远程屏幕捕获与 H.264 低延迟串流原生插件。",
  paths: [
    "packages/bao_xterm",
    "packages/bao_pty",
    "packages/bao_conpty",
    "lib/bash_exe",
    "packages/bao_sampler",
    "packages/bao_screen"
  ],
  responsibilities: [
    "提供无 Flutter 依赖的 xterm.js 内核移植（VT 解析、环形缓冲区、无界面 Terminal、搜索/Unicode 11/字素簇插件），供 IDE 终端渲染与聊天命令输出着色复用",
    "以 Pty/PtyLaunch/PtySignal/PtyException 抽象在 macOS/Linux（forkpty C 扩展 + native assets build hook）和 Windows（dart:ffi 直调 ConPTY）上启动并读写伪终端进程，Web 端安全降级",
    "在 Windows 上实现 Settings → General → Command Line 的 shell 选择（BaoCode Bash / Git Bash / cmd / PowerShell / 自定义），下载、校验、安装与更新 tools/bash-exe，并把选中 shell 注入 Claude Code 与内置内核的环境变量",
    "以 FFI 原生采样 UI 线程栈（Windows/Linux，bao_sampler.c）并在 Linux 安装信号崩溃处理器（bao_crash.c），落盘供卡顿分析与 diagnostics 包上传",
    "提供跨平台远程屏幕捕获、硬件 H.264 编解码、输入注入与低延迟串流协议（bao_screen Flutter 插件 + Windows/Linux/macOS/iOS/Android 原生实现），支撑手机配对后的屏幕查看与远程控制"
  ],
  keyFiles: [
    { path: "packages/bao_xterm/lib/common/core_terminal.dart", role: "CoreTerminal 核心：组合 buffer/parser/input/services 服务并注册 CSI/OSC/DCS 处理器，是 xterm.js c58ea36 的 Dart 移植" },
    { path: "packages/bao_xterm/lib/headless/public/terminal.dart", role: "无界面 Terminal 公共 API（@xterm/headless 风格），供 IDE 终端与聊天 terminal_output 在无渲染环境解析 ANSI 输出" },
    { path: "packages/bao_xterm/lib/addons/addon_search/search_engine.dart", role: "SearchEngine 搜索插件：保留 JS 字符串/RegExp 语义的缓冲区查找，驱动终端查找与高亮" },
    { path: "packages/bao_pty/lib/src/pty.dart", role: "bao_pty 入口：ptySupported 与 spawnPty，按 dart.library.io 切换 pty_io/pty_stub 并导出 Pty 类型" },
    { path: "packages/bao_pty/lib/src/pty_io.dart", role: "平台 PTY 实现：Windows 转 WindowsPty；macOS/Linux 用 FFI 调 native/bao_pty.c 的 forkpty 并配辅助 isolate 读写与退出码回收" },
    { path: "packages/bao_conpty/lib/src/windows_pty.dart", role: "WindowsPty / ConsolePoll：dart:ffi 直接调用 kernel32 ConPTY API 启动进程、匿名管道读写与静默后关闭伪控制台" },
    { path: "lib/bash_exe/bao_bash.dart", role: "WindowsShell 枚举、BaoBashHost 接口、ShellSettings 与 BaoBash 状态机：shell 选择、BaoCode Bash 安装/更新/卸载及 coreEnvironment/cliEnvironment 环境注入" },
    { path: "lib/bash_exe/bao_bash_io.dart", role: "IoBaoBashHost：在数据目录 tools/bash-exe/<版本>/bash.exe 安装、校验版本并下载 latest.json，经 NetworkProxy 走网络代理" },
    { path: "lib/bash_exe/bao_bash_view.dart", role: "CommandLineSettings / BaoBashHint 设置页与输入框提示 UI，跨层引用 D01/D02 主题、设置与面板组件（D01↔D05 环的来源）" },
    { path: "packages/bao_sampler/lib/bao_sampler.dart", role: "StackSampler 与 CrashHandler 公共 API：启动 UI 线程栈采样、安装 Linux 崩溃处理器并写事件日志" },
    { path: "packages/bao_sampler/lib/src/sampler_native.dart", role: "bao_sampler/bao_crash 的 FFI 绑定（@Native 符号 samplerInit/samplerStart/crashInstall）" },
    { path: "packages/bao_screen/lib/src/protocol.dart", role: "串流二进制协议：ScreenPacketType/ScreenInputKind 与 ScreenProtocol.encode/decode（视频帧、状态 JSON、输入事件、帧确认）" },
    { path: "packages/bao_screen/lib/src/host_bridge.dart", role: "BaoScreenHost 与 MethodChannel 桥（dev.baocode.bao_screen/control|encoded_frames|decode_frame）：捕获、编码、输入注入与权限" },
    { path: "packages/bao_screen/lib/src/viewer_bridge.dart", role: "BaoScreenViewer 查看端桥与 PiP 生命周期状态（BaoScreenPipState），供手机/配对端显示与交互" }
  ],
  dependencies: ["D01", "D03", "D06"],
  components: [
    { name: "bao_xterm 终端内核", desc: "xterm.js parser/buffer/services/input 的纯 Dart 移植，含 headless Terminal 与 search、unicode11、unicode-graphemes、custom glyphs 插件" },
    { name: "bao_pty 伪终端", desc: "统一 Pty 抽象：macOS/Linux forkpty C 扩展（build hook 编译）+ Windows ConPTY；Web 端 ptySupported=false 抛 PtyException" },
    { name: "bao_conpty Windows 伪控制台", desc: "仅用 dart:ffi 调用 kernel32（无 build hook、无原生库），可被远程服务端 dart compile exe 复用" },
    { name: "bash_exe 共享库", desc: "Windows 命令行 shell 选择与 BaoCode Bash 下载安装，向 Claude Code 内核与内置引擎注入 shell 环境变量" },
    { name: "bao_sampler 原生采样器", desc: "FFI 原生线程每 20ms 采样 UI 线程栈并汇总为文本报告，Linux 附加信号崩溃处理器" },
    { name: "bao_screen 远程屏幕插件", desc: "DXGI/X11/Wayland Portal 捕获、MF/平台 H.264 编解码、HID 输入注入、指针合并与 AIMD 码率控制" }
  ],
  stats: { files: 106, lines: 31037 }
});
