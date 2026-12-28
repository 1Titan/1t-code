# BaoCode 平台 / 远程 / 浏览器桥 / 原生 Runner 侦察（源：D:\31702\baocode）

> 只读侦察，所有路径均相对源仓库根；行数为 `wc -l` 实测（含测试与配置）。目标仓库 1t-code 移植参考。

## 1. 文件清单表

| 模块 | 文件数 | 行数 | 职责 | 关键入口 | native 需求 |
|---|---:|---:|---|---|---|
| `packages/bao_remote` | 104 | 41,563 | 无 Flutter 的远程主机：SSH 启动的 `baocode-server`、JSON-RPC、文件/Git/搜索/LSP/Claude/PTY/插件/工具/ACP-MCP/Swarm | `bin/baocode_server.dart`、`lib/src/server/remote_server.dart`、`lib/src/client/ssh_launcher.dart`、`lib/src/client/remote_client.dart`、`lib/src/rpc/rpc_peer.dart`、`lib/src/rpc/resumable_channel.dart` | 无（纯 Dart；依赖 `bao_agent`、`bao_conpty`、`bao_pty`、`crypto/path/meta`） |
| `packages/bao_link` | 20 | 6,328 | 手机互联协议：二维码配对、iroh 连接、会话镜像、Bot/群组、LAN 发现 | `lib/src/peer.dart`、`lib/src/protocol.dart`、`lib/src/iroh_link.dart`、`lib/src/pairing.dart`、`lib/src/identity.dart` | 经 `bao_iroh`；`pinenacl` 做 Ed25519 |
| `packages/bao_iroh` | 16 | 2,836（Rust 源码约 1.9k） | iroh 1.x QUIC（直连打洞 / 中继）FFI 传输；native assets hook 编译 Rust | `lib/src/ffi.dart`、`lib/src/iroh.dart`、`hook/build.dart`、`rust/src/lib.rs`、`rust/src/frame.rs`、`rust/src/dns.rs` | Rust 1.97.1、`native_toolchain_rust`、`hooks`/`code_assets`、`ffi` |
| `packages/bao_sampler` | 7 | 1,575 | Windows/Linux UI 线程栈采样 + Linux 崩溃处理器 | `lib/bao_sampler.dart`、`hook/build.dart`、`native/bao_sampler.c`、`native/bao_crash.c` | `native_toolchain_c`，MSVC（vswhere），Linux pthread/dl |
| `packages/bao_screen` | 59 | 14,810 | 跨平台屏幕采集 + 硬件 H.264 编解码 + 输入注入 + 低延迟流协议（Windows/Linux/macOS 宿主；Android/iOS 仅解码观看 + PiP） | `lib/src/host_bridge.dart`、`viewer_bridge.dart`、`protocol.dart`、`windows/bao_screen_plugin.cpp`、`linux/bao_screen_plugin.cc`、`macos/.../BaoScreenPlugin.swift`、`android/.../BaoScreenPlugin.kt`、`ios/.../BaoScreenPlugin.swift` | DXGI Desktop Duplication + Media Foundation + 虚拟显示驱动 helper（Win）；X11/Wayland portal + OpenH264 构建（Linux）；ScreenCaptureKit/CoreGraphics/VideoToolbox/AVFoundation（macOS） |
| `packages/bao_websearch` | 12 | 1,726 | 无 API Key 的网页搜索：23 个引擎并发抓取 + RRF 融合 + 本地模拟 Anthropic `web_search` 工具 | `lib/src/engine.dart`、`catalog.dart`、`federation.dart`、`anthropic.dart`、`native_support.dart` | 无（`html` 包解析，HTTP 直连公网引擎） |
| `lib/remote` | 31 | 16,780 | 应用侧 SSH 项目管理、连接对话框、端口转发、远程文件浏览器、插件宿主/MCP/OAuth 桥、本地工具 | `ssh_host.dart`、`remote_host_dialog.dart`、`remote_binaries.dart`、`port_forwards.dart`、`remote_plugin_host.dart`、`remote_mcp_server.dart`、`remote_oauth_bridge.dart`、`local_tools.dart` | 无（调用 `bao_remote` 与系统 ssh） |
| `lib/update` | 11 | 2,214 | 自更新：manifest 验签、SHA-256、断点下载、三平台安装器 | `update_service.dart`、`update_manifest.dart`、`update_signature.dart`、`update_io.dart`、`installer_io.dart`、`update_controller.dart` | 无（`Process` 调 Inno Setup/ditto/bash+pkexec） |
| `lib/notifications` | 6 | 794 | 注意力/通知：系统通知、托盘、任务栏徽标/闪烁、声音 | `attention_service.dart`、`attention_host.dart`、`attention_settings.dart`、`system_sounds_io.dart` | 经 `baocode/attention` MethodChannel（平台 runner 实现） |
| `lib/platform` | 30 | 3,450 | 数据目录、路径、`code` 命令安装、右键菜单、剪贴板 Markdown、系统打开请求、shell 执行、SVG、日志 | `data_dir.dart`、`shell_command_io.dart`、`context_menu_io.dart`、`native_md_clipboard.dart`、`open_requests.dart`、`app_binding.dart`、`app_platform.dart`、`event_log.dart` | 少量 FFI/`Platform` 调用；Win 注册表、macOS `pluginkit` |
| `lib/browser` | 19 | 14,480 | 浏览器扩展桥（Socket/回环 TCP）、CDP 工具、元素/网络/源码检查、请求拦截、历史记录、扩展商店 | `browser_bridge.dart`、`browser_tools.dart`、`browser_actions.dart`、`browser_debug_tools.dart`、`browser_inspect.dart`、`browser_sources.dart`、`browser_intercept.dart`、`browser_history.dart`、`extension_store.dart` | `windows_local_app_data_ffi.dart`（SHGetKnownFolderPath FFI）；socket/TCP |
| `lib/link` | 13 | 8,126 | 桌面端手机联动：LinkHost、配对 UI、屏幕共享宿主、虚拟显示管理、工作区桥接、推送、配额 | `link_host.dart`、`workspace_bridge.dart`、`screen_host_service.dart`、`link_platform_io.dart`、`virtual_display_manager.dart`、`phone_push.dart`、`qr_view.dart` | `bonsoir` mDNS；`bao_iroh`；`bao_screen` |
| `lib/telemetry` | 5 | 371 | 每日匿名使用统计（installId/版本/OS/架构/渠道/链路路径计数） | `telemetry_service.dart`、`telemetry_io.dart` | 无（HTTP POST） |
| `browser_extension` | 9 | 784（JS 739） | Chrome MV3 扩展：`background.js` 单 service worker，透传 CDP 与 tabs API，维护 "BaoCode" 标签组 | `manifest.json`、`background.js`、`_locales/{en,vi,zh_CN}`、`icons/` | Chrome ≥125，`nativeMessaging`/`debugger`/`activeTab`/`tabs`/`tabGroups`/`alarms` |
| `windows` | 56 | 11,533 | Win32 原生 runner + 浏览器 native host + WER 模块 + WebView2 登录窗 + CMake | `windows/CMakeLists.txt`、`windows/runner/`、`windows/BrowserBridge/host.cpp`、`windows/wer/wer_module.cpp` | VS/MSVC、CMake、WebView2 SDK、OLE/WIC/WinRT OCR |
| `linux` | 15 | 1,681 | GTK3 runner、剪贴板快照、登录窗（可选 WebKitGTK）、浏览器 host（复用 `macos/BrowserBridge/host.c`） | `linux/CMakeLists.txt`、`linux/runner/my_application.cc`、`clipboard.cc`、`login_window.cc`、`BrowserBridge/CMakeLists.txt` | GTK3、X11、fontconfig、webkit2gtk-4.1（仅 channel 版） |
| `macos` | 49 | Swift 源码 3,891（另 xcodeproj/资源/plist/pod） | Cocoa runner：多窗口、通知/托盘、挂起看门狗、登录窗、Stash 面板、Finder 扩展、浏览器 host | `macos/Runner/*.swift`、`macos/BrowserBridge/host.c`、`macos/FinderExtension/FinderSync.swift`、`macos/Runner/Configs/AppInfo.xcconfig` | Xcode、Developer ID/Notary（发布）、WebKit、Vision、Carbon 热键 |
| `.github/workflows` | 11 | 2,680 | CI/构建/发布/扩展/插件/远程端/移动端/Bash | `release.yml`、`remote.yml`、`bao_iroh.yml`、`extension.yml`、`plugins.yml`、`bash-exe.yml`、`mobile.yml`、`checks.yml`、`pr_gate.yml`、`release-retry.yml`、`contributor_score.yml` | 见 §5 |

## 2. 远程 / SSH / 手机互联

### 2.1 bao_remote（SSH 项目）
- 运行模型：应用用系统 `ssh` 在远端执行 `baocode-server`（`packages/bao_remote/bin/baocode_server.dart`），双方在 stdin/stdout 上传输**按行 JSON-RPC 2.0**（`lib/src/rpc/rpc_peer.dart`）。`RemoteProtocol.version = 15`（`lib/src/protocol.dart`），版本不符时应用会重新上传自身 server。
- 方法族：`initialize/shutdown`、`fs/*`（list/read/write/readEncoded/writeEncoded/readBytes/readRange/size/writeBytes/appendBytes/walk/watch/stat/entries/realPath/roots/browse/create/rename/copy/delete）、`search/text`、`git/run|watch`、`process/start|run|write|closeStdin|kill/output|exit`、`claude/*`、`tool/read|edit|write|bash|taskStop|taskUpdate|ensureBash|installBash`、`plugin.*`（上传/启动/通信/brief）、`tcpListen/tcpConnect/tcpData/tcpClose` 等。
- 断线续传：`ResumableChannel`（`lib/src/rpc/resumable_channel.dart`）用 `H<n>`/`A<n>` 序号确认与心跳，链路断后重连不丢不重；服务端支持 `--session <id> [--resume] [--grace]` 长驻 daemon（`ServerSession`），可用 `ssh -W`（stdio 桥）或 `BAOCODE-TCP <port> <token>` + `ssh -D 127.0.0.1:<socks>` SOCKS5 回环 TCP；`BAOCODE-REBORN <id>` 处理 daemon 重启；背压水位 8MB/4MB（`server_tcp.dart`）。
- SSH 细节（`lib/src/client/ssh_launcher.dart` 3634 行）：支持 `~/.ssh/config` 别名、`user@host:port`、`ProxyJump`、`ControlMaster` 失效清理、`WSL` 发行版（`wsl+Ubuntu` 走 `wsl.exe`）；Windows 在系统 OpenSSH <8.4 或缺失时使用随包 `openssh\`（Win32-OpenSSH 10.0.0.0p2-Preview，来自 `tool/build_windows.dart`）；密码/口令通过 `SshAskpass` 脚本 + `lib/remote/ssh_passwords.dart` 存系统钥匙串（`SecretStore`）。
- 服务端二进制分发：`tool/build_remote_server.dart` 用 `dart compile exe` 产出 7 个平台（linux x64/arm64/riscv64、darwin x64/arm64、windows x64/arm64），生成 `VERSION` 与 `servers.json`（URL 基址 `https://dl.baocode.dev/releases/remote/<VERSION>/<file>.gz` + size + sha256）；安装包只带 `remote/VERSION` 与 `servers.json`，首次连接时下载校验（`lib/remote/remote_binaries.dart`），放到 `~/.baocode-server/<VERSION>/` 并上传到远端。
- 应用侧扩展：端口转发（`lib/remote/port_forwards.dart`，经 server `tcpListen/tcpConnect` 实现 local/remote）；远程文件选择器（`remote_browser.dart`）；OAuth 回环桥（`remote_oauth_bridge.dart`）；远程插件宿主与 MCP server（`remote_plugin_host.dart`、`remote_mcp_server.dart`）；`local_tools.dart` 提供 `local_run/local_push/local_pull/port_forward`；设置存 `data/state`（`remote_host_settings.dart`、`ssh_servers.dart`）。

### 2.2 bao_link + bao_iroh + lib/link（手机互联）
- 身份：Ed25519 密钥对（`packages/bao_link/lib/src/identity.dart`，`pinenacl`）；公钥 hex 即 iroh EndpointId；指纹为 SHA-256 前 16 字节按 4 位十六进制分组；安全码 `safetyCode` = SHA-256(`"baocode-safety-v2"` + 桌面公钥 + 手机公钥) 取 4 组三位数字。
- 传输：`bao_iroh` 封装 iroh `=1.4.1`（`rust/Cargo.toml` 用 fork `github.com/baocode-dev/iroh` rev `6be1cc2...`，features `tls-ring,portmapper`，无 n0 默认 features）；crate 输出 `staticlib+cdylib`（`libbao_iroh.so/.dylib`/`bao_iroh.dll`）；ALPN `baocode/link/2`；消息帧：4 字节大端长度 + 1 字节 flags(bit0=deflate) + payload，最大 32MB（`rust/src/frame.rs`）；Dart 侧全异步回调 `bi_init`，C 接口见 `lib/src/ffi.dart`（endpoint_bind/info/watch/accept/connect/network_change/close，connection_*, stream_*）。
- 中继与网络：默认中继 `https://relay-hk1.baocode.dev`；已退役 `relay-us1/relay-jp1` 会在有活跃中继时过滤（`lib/src/relays.dart`）；支持用户自定义中继；桌面默认 UDP 端口 `47100`（`lib/link/link_host.dart`，可改，非严格模式占用则换端口），可选 UPnP/NAT-PMP/PCP 端口映射，可选公网地址/DDNS（`public_address.dart`）；LAN 发现用 DNS-SD `_baocode._tcp`（`discovery.dart`，TXT `v=2,k=<key>,p=<1配对中>`），桌面用 `bonsoir` 广播（`lib/link/link_platform_io.dart`），Android 侧 DNS 用 `rust/src/dns.rs` 系统解析兜底。
- 配对：桌面 `beginPairing()` 生成 `PairingOffer`（`baocode://pair?d=<base64url JSON {v,n,k,t,expires,relays,addrs,direct}>`，一次性 token，二维码由 `lib/link/qr_view.dart` + `qr` 包绘制）；手机 `hello` 携 token 或 `request:true` 请求配对（需桌面用户批准），双方比对安全码后 `confirm`；`unpair` 解除。配对记录与私钥存 `data/state/mobile.json`（Unix `chmod 600`）。
- 协议：`packages/bao_link/lib/src/protocol.dart` 定义 83 个 `LinkMethods`，涵盖会话流（open/earlier/close/state/session/ack）、消息发送与编辑（send/edit/rewindPlan/stop/queued 系列/answer/startPlan/choose/quota）、会话管理（rename/pin/pinProject/archive/delete/hideProject/keep/undo/stopTask/output/watchOutput）、文件（files/folder/read/image/download/upload/uploadPieces）、Bot/群组（saveBot/botAvatar/deleteBot/clearBotChat/botMemory/setBotSelf/saveGroup/openGroup/sendGroup…）、设置（setMe/icon/push/away/extensions/draft/polishPrompt）、屏幕共享（screenStream/screenStatus/screenClipboardRead|Write/screenListModes/screenSetResolution）。
- 推送：桌面 → `https://push.baocode.dev/v1/push`（`lib/link/phone_push.dart`），保存 APNs token（hex），按 kinds 模板（needsInput/done/bots/notices）发送。
- 手机 App 在外部仓库 `baocode-dev/mobile`（`.github/workflows/mobile.yml` 检出），复用本仓库 `bao_link`/`bao_editor`。
- 屏幕共享宿主：`lib/link/screen_host_service.dart` 包装 `bao_screen` 的 `BaoScreenHost`，单会话、`maxInFlight=1` 背压、速率/路径自适应、隐私开关 `allowView/allowControl`、权限检查与引导；`lib/link/virtual_display_manager.dart` 在 Windows 无头会话按需下载并安装 Virtual-Display-Driver `25.7.23`（`https://dl.baocode.dev/deps/vdd/25.7.23/VirtualDisplayDriver-{x86,ARM64}.Driver.Only.zip` + GitHub 备用，附 SHA-256），调用 `baocode-vdd-helper.exe --install`（Windows 服务 `BaoCodeVdd`，命名管道 `\\.\pipe\BaoCodeVddControl`）。
- 工作区桥接：`lib/link/workspace_bridge.dart` 把桌面 `Workspace`/会话/Bot/群组/文件/屏幕/配额映射到 LinkMethods，并做会话增量裁剪（`session_mirror.dart`：`partial` 字段与 `append` 文本增量）。

## 3. 采样器 / 屏幕 / 浏览器桥 / 搜索

### 3.1 bao_sampler
- `hook/build.dart` 用 `native_toolchain_c` 的 `CBuilder.library` 为 Windows/Linux 编译 `native/bao_sampler.c`（Linux 另加 `native/bao_crash.c`，链接 pthread/dl）；Windows 通过 `hook/windows_vswhere.dart` 手动定位 MSVC 规避 native_toolchain_c 的 ANSI 解码问题。
- 采样：独立线程按间隔（默认 20ms，持续 3s）暂停/信号捕获 UI 线程寄存器与栈顶，沿帧指针（必要时扫栈找 Dart 帧）回溯，输出 `module+0x…` 文本报告（Windows `app.so+0x…`，Linux `libapp.so+0x…`），由发布符号 `app.windows-*.symbols` 符号化；Linux `bao_crash.c` 安装信号处理器写 `crash-<time>-<pid>.txt` 与事件日志；macOS 用系统 `/usr/bin/sample`。

### 3.2 bao_screen
- Dart 侧通道：`dev.baocode.bao_screen/control`（MethodChannel）、`/encoded_frames`、`/decode_frame`（BasicMessageChannel）。二进制 `LinkChannel` 包类型：`0x01` videoFrame、`0x02` statusJson、`0x03` audio(预留)、`0x10` inputEvent、`0x11` streamConfigJson、`0x12` frameAck（`lib/src/protocol.dart`）；输入种类 pointerMoveAbs/Rel/Button/Scroll、keyCode、unicodeText、shortcut。
- Windows（`packages/bao_screen/windows/`）：`dxgi_capture.cpp`（DXGI Desktop Duplication）、`mf_h264_encoder.cpp`/`mf_h264_decoder.cpp`（Media Foundation MFT）、`win_input.cpp`（SendInput + LLKHF 注入过滤与本地输入让位检测）、`vdd_client.cpp`、`vdd_helper.cpp`（单独构建为 `baocode-vdd-helper.exe`，驱动安装/服务/管道控制）、`bao_screen_plugin.cpp`（通道与消息窗）。
- Linux（`linux/`）：`x11_capture.cc`（XDamage/XShm/XGetImage）、`wayland_portal.cc`（xdg-desktop-portal ScreenCast/PipeWire）、`h264_codec.cc` 通过 `dlopen` 加载随包 `libopenh264.so`；CMake 自动下载 Cisco OpenH264 2.6.0 源码（GitHub tag tarball，SHA-256 校验）并 `make` 构建（需 make/编译器，约数千行）；X11 依赖 `x11 xext xdamage xtst xrandr xfixes`。
- macOS（`macos/`）：`ScreenCaptureManager.swift`、`H264Encoder.swift`、`H264VideoDecoder.swift`、`InputInjector.swift`（CGEvent）、权限（Screen Recording/Accessibility）。
- Android/iOS：仅作为观看端，`H264SurfaceDecoder.kt`（MediaCodec）与 `H264VideoDecoder.swift`（VideoToolbox）+ iOS PiP。
- `lib/link/screen_host_service.dart` 在桌面端使用 `BaoScreenHost`，并通过 `ScreenPacketType`/`ScreenInputKind` 与手机交互。

### 3.3 浏览器桥（lib/browser + browser_extension + native host）
- 扩展：`browser_extension/manifest.json` MV3，`key` 固定扩展 ID `jfjagocghaaheooicmdnhcholmgdkngk`，`background.service_worker=background.js`；`connectNative('dev.baocode.browser')`。
- 消息协议：4 字节本机字节序长度 + JSON（最大 64MB）；BaoCode 发 `{id,method,params}`，回 `{id,result|error}`；事件 `{type:"event",event,…}`；扩展额外 `hello` 含 protocol/capabilities/protocolVersion `1.3`/BRIDGE `1`/browser/engine/version/fileAccess/profileToken。扩展仅做标签组边界与浏览器 API 透传（`cdp`、`call`、`subscribe`、`configure`），业务在 Dart 侧（`lib/browser/browser_tools.dart` 等）。
- host：`windows/BrowserBridge/host.cpp`（Win32 socket，读 `%LOCALAPPDATA%\BaoCode\baocode-browser.port` 中 `<port> <token>`，经 `SHGetKnownFolderPath` 定位）编译为 `baocode-browser-host.exe`，旁置 `dev.baocode.browser.json`（allowed_origins 为扩展 ID）；macOS 用 `macos/BrowserBridge/host.c`（Unix socket，Xcode build phase `build_host.sh` 编译并签名）；Linux 同 `host.c` 编译（socket 在 `$XDG_RUNTIME_DIR`，`SO_PEERCRED` 校验）。
- 应用侧 `lib/browser/browser_bridge.dart`：Windows 监听 `127.0.0.1`（端口+token 写 `baocode-browser.port` 并加锁）；macOS/Linux 监听 `baocode-browser.sock`；向各浏览器目录写 `NativeMessagingHosts/dev.baocode.browser.json`；Windows 的注册表项由安装器写 `HKCU\Software\Google\Chrome|Microsoft\Edge|Chromium\NativeMessagingHosts\dev.baocode.browser`（`tool/baocode.iss`）。
- 能力模块：`browser_actions.dart`（点击/输入/等待）、`browser_page.dart`、`browser_keys.dart`、`browser_watch.dart`（用户操作录制）、`browser_history.dart`（按天落盘记录）、`browser_inspect.dart`（Elements/Application/cookies/storage）、`browser_sources.dart`（Debugger/断点/单步）、`browser_intercept.dart`（Fetch 拦截/改写）、`browser_records.dart`、`browser_debug_tools.dart`、`browser_analysis.dart`、`browser_welcome.dart`；`extension_store.dart` 从 `https://dl.baocode.dev/releases/extension/latest.json` 取商店地址，zip 入口 `https://baocode.dev/dl/browser-extension`。

### 3.4 bao_websearch
- `catalog.dart` 内置 23 个引擎：google/bing/brave/duckduckgo/startpage/yahoo/mojeek/qwant/ecosia/yandex/baidu/sogou/so360/naver/seznam/wikipedia/github/stackoverflow/crates_io/npm/pypi/arxiv/crossref（HTML 选择器或 JSON 引擎）。
- `federation.dart` 并发抓取、12s 总超时、3s 收敛等待、maxResults 15、RRF k=60、最大响应 5MB，在独立 isolate 解析；UA `Mozilla/5.0 (compatible; BaoCode/1.0; +https://baocode.dev)`。
- `anthropic.dart` 识别 Anthropic Messages 的 `web_search_*` 工具请求并本地回答为 `web_search_result`；`native_support.dart` 缓存各 provider/protocol/model 是否原生支持（5h TTL，默认路径由调用方给）。

## 4. 平台集成

### 4.1 Windows runner 全部源文件（`windows/runner/CMakeLists.txt` 列出的 20 个 cpp + 19 个 .h）
| 文件 | 职责 |
|---|---|
| `main.cpp` | `wWinMain`；释放版单实例互斥量 `Local\BaoCode.SingleInstance`（Debug 与 `BAOCODE_PERF_SCENARIOS` 跳过），重复实例经 `ForwardToRunningWindow` 交接路径退出；`OleInitialize`；`DartProject(L"data")`，默认禁用 Impeller（`BAOCODE_IMPELLER=1` 开启）；窗口 1024×760、最小 400×540；`hang_watchdog::Start` + `InstallCrashHandler` |
| `flutter_window.cpp/.h` | 主窗口，持有 `FlutterViewController` 与引擎；`RegisterPlugins`；依次注册 `baocode/logs`、`OpenRequests`、`AppWindows`、`Attention`、`StashChannel`、`LoginWindow`、`baocode/window`、`baocode/drop`；首帧显示/隐藏逻辑；`WM_ENDSESSION`/关闭/`WM_COPYDATA` |
| `view_window.cpp/.h` | 托管引擎视图的窗口基类：自定义标题栏命中测试、修饰键状态同步（`ReleaseModifiersLetGoElsewhere`）、`RegisterDragDrop`、`WM_GETOBJECT` 无障碍、窗口观察者回调 |
| `win32_window.cpp/.h` | Win32 窗口基类：无标题栏 `WS_OVERLAPPEDWINDOW & ~WS_CAPTION`、DWM 圆角/标题色/边框色/系统背景（Win11）、暗色外观、窗口模糊、全屏、最小尺寸、`RequestResync` 重绘恢复 |
| `app_windows.cpp/.h` | 多窗口管理：同一引擎的多个 view 各开一个 `IdeWindow`（`FlutterDesktopEngineCreateViewController`），通道 `baocode/windows`（start/create/close/focus/hide/minimize/setTitle/frame/screens/setWindowList/setMainShownAtLaunch/quit/createStash/showStash/hideStash）与 `baocode/window.<id>`、`baocode/drop.<id>`；窗口置位持久化 |
| `attention.cpp/.h` | 通道 `baocode/attention`：托盘图标与菜单、气泡/Toast 通知、`playSound`（路径或 WAV 字节）、任务栏闪烁、任务栏徽标计数、`setTray`/`ensureTray`/`pickSound`/`quit`，点击回调 `open` |
| `caption_areas.cpp/.h` | 记录 Flutter 绘制的标题栏按钮与拖拽区域（逻辑像素→物理像素按 DPI 命中测试），系统负责最小化/最大化/关闭动画与 Snap Layouts |
| `clipboard_images.cpp/.h` | 剪贴板内容检测、图像（WIC 解码/PNG 编码）、`CF_HDROP` 文件读写、`ImageAtPath`、`DroppedFilePaths` |
| `context_menu.cpp/.h` | `ShowContextMenu` 原生菜单项（分隔/标签/快捷键/禁用）返回所选 id |
| `crash_report.cpp/.h` | 从任意进程写目标进程的崩溃/挂起报告（文本栈 + minidump）到 `logs\hangs\*`，保留最近 10 个，追加 `[exit]` 事件日志 |
| `drag_source.cpp/.h` | 用 OLE `IDataObject`（CF_HDROP/IDL/拖拽图像）把文件拖出窗口到 Explorer |
| `drop_target.cpp/.h` | `IDropTarget` 接管外部拖入文件，经 `baocode/drop` 发 `dragUpdate`/`dragExit`/`drop` |
| `hang_watchdog.cpp/.h` | 独立线程每秒 `PostMessage` 探测 UI 线程；挂起超时写栈报告 + minidump；注册崩溃筛选器与 WER 模块 |
| `log_folder.cpp/.h` | 通道 `baocode/logs`（`setFolder`、`presentStall`），把日志目录记入 `HKCU\Software\BaoCode\LogsFolder` |
| `login_window.cpp/.h` | channel 版登录窗：WebView2 InPrivate，通道 `baocode/login_window`（open/evaluate/cookies/close 与 `closed` 回调）；WebView2 SDK 由 CMake 从 NuGet 下载并静态链接 `WebView2LoaderStatic.lib` |
| `open_requests.cpp/.h` | 通道 `baocode/open`（takePending/stop/open）；解析命令行路径与 `code` 请求标记；`WM_COPYDATA` 向已运行窗口转发；`MarkOpenRequestWindow` |
| `stash_channel.cpp/.h` | 通道 `baocode/stash`：全局热键 `RegisterHotKey`/`WM_HOTKEY`（`setHotkey`）与 `recognizeText`（调 `stash_ocr`） |
| `stash_ocr.cpp/.h` | Windows.Media.Ocr 识别图片文字（按用户语言），需 COM 线程 |
| `utils.cpp/.h` | 控制台附加、UTF-8/UTF-16 转换、命令行参数解析 |
| `Runner.rc` / `resource.h` / `resources/app_icon*.ico` | 版本资源、图标（Debug 用 `BAOCODE_DEV_ICON` DEV 图标）、清单嵌入 |
| `runner.exe.manifest` | `PerMonitorV2` DPI 感知、Win10/11 `supportedOS` |
| `windows/wer/wer_module.cpp` | `baocode_wer.dll`（WER runtime exception module），捕获 fast fail（0xC0000409/abort）写同格式崩溃报告，静态链接 CRT |
| `windows/BrowserBridge/host.cpp` | native messaging host（见 §3.3） |
| `windows/flutter/generated_plugin_registrant.cc` | 注册插件：`bao_screen`、`bonsoir_windows`、`file_selector_windows` |

关键 CMake 选项（`windows/CMakeLists.txt`、`windows/runner/CMakeLists.txt`、`windows/BrowserBridge/CMakeLists.txt`、`windows/wer/CMakeLists.txt`、`packages/bao_screen/windows/CMakeLists.txt`）：
- `BINARY_NAME=baocode`；C++17；`/W4 /WX /wd4100 /EHsc`、`_HAS_EXCEPTIONS=0`、`_DISABLE_CONSTEXPR_MUTEX_CONSTRUCTOR`（兼容旧 `msvcp140.dll`）、`/utf-8`、`NOMINMAX`。
- 三个独立目标：`baocode`（runner）、`baocode-browser-host`（C++，链接 ws2_32/shell32/ole32）、`baocode_wer`（DLL，静态 CRT `/MT`）。
- `install(TARGETS ...)` 将 runner、browser host、`dev.baocode.browser.json`、`baocode_wer.dll`、ICU、`flutter_windows.dll`、插件 DLL、VC++ 运行时（`InstallRequiredSystemLibraries`）、`native_assets/windows/`、`data/flutter_assets`、Release/Profile `app.so` 安装到 bundle；`PLUGIN_BUNDLED_LIBRARIES` 带入 `baocode-vdd-helper.exe`。
- WebView2：`WEBVIEW2_VERSION=1.0.4191.47`、`WEBVIEW2_SHA256=f492bbf5...`，首次构建 `file(DOWNLOAD https://www.nuget.org/api/v2/package/Microsoft.Web.WebView2/...)` 解压到 build 目录；按平台选 x64/arm64 的 `WebView2LoaderStatic.lib`。
- 链接库：`dwmapi ole32 shell32 uuid windowscodecs winmm dbghelp runtimeobject wer wtsapi32 version shlwapi`（+ WebView2）。
- `bao_screen` 插件 Windows 端另链接 `cfgmgr32 d3d11 dxgi mfplat mfuuid mf setupapi wmcodecdspuuid strmiids ole32 oleaut32 gdi32 user32 shell32 wtsapi32`，并生成 `baocode-vdd-helper`（链接 `advapi32 cfgmgr32 crypt32 newdev setupapi wintrust wtsapi32`，入口 `wmainCRTStartup`）。

### 4.2 Linux
- `linux/runner/main.cc`：提升 `RLIMIT_NOFILE` 到 10240 后启动 `GtkApplication`（`dev.baocode.desktop`）。
- `my_application.cc`（861 行）：GTK3 窗口 1024×760、最小 400×540；通道 `baocode/window`（文件选择/保存对话框、剪贴板文本/文件/图像、图片读取、`open` 走 `xdg-open`、圆角、最大化通知）；GNOME 风格圆角 CSS；`login_window.cc` 仅 `BAOCODE_CHANNEL=true` 时依赖 `webkit2gtk-4.1>=2.40` 编译（`HAVE_WEBKIT`）。
- `clipboard.cc`：粘贴手势时给文本/文件/PNG 做 2 秒快照（Wayland 约束）。
- 打包（`tool/package_linux_deb.sh`）：`/opt/baocode`、`/usr/bin/baocode` 包装脚本、`/usr/share/applications/baocode.desktop`、图标；计算并声明所需最低 `libc6`；channel 版额外依赖 `libwebkit2gtk-4.1-0`；`lib/libopenh264.so` 与 `libbao_iroh.so` 须存在（CI 检查）；另出 `.tar.gz` 便携包。
- 插件：`bao_screen`、`file_selector_linux`（`linux/flutter/generated_plugins.cmake`）。

### 4.3 macOS
- `AppDelegate.swift`：提高 `RLIMIT_NOFILE` 至 `OPEN_MAX`；`baocode/open` 通道与 `baocode://` URL scheme、文件打开；Dock 菜单/重开；退出前确认；Debug 图标；`Info.plist`：文档类型 `public.item/public.folder`、URL scheme `baocode`、`FLTEnableImpeller=false`、`LSEnvironment MallocLargeCache=0`、AppleEvents 说明。
- `MainFlutterWindow.swift`（1477 行）：`BaoWindow`（透明标题栏、`fullSizeContentView`、vibrancy 材质、`isMovable=false` 由 Flutter 拖动、禁用系统 tab）；`baocode/window`（与 Windows 同一套方法）、`baocode/drop`、文件拖出、剪贴板 Markdown 格式读写、选区/文件对话框、原生菜单、`baocode/window.<viewId>`。
- `AppWindows.swift`：多窗口 `baocode/windows`；`Attention.swift`：`baocode/attention`（UNUserNotificationCenter、Dock 跳动、徽标、状态栏托盘）；`HangWatchdog.swift`：`baocode/logs`，挂起时 `/usr/bin/sample`；`LoginWindow.swift`：`baocode/login_window`（WKWebView 非持久数据存储）；`FocusWatch.swift`；`StashPanel.swift`：Carbon `RegisterEventHotKey` 全局热键 + Vision `VNRecognizeTextRequest` OCR + `baocode/stash`。
- `FinderExtension/FinderSync.swift`：Finder 右键菜单（Open with BaoCode / Fast Ide），通过 `baocode://` 交回主程序；由 `lib/platform/context_menu_io.dart` 用 `pluginkit` 启停。
- 浏览器 host：`macos/BrowserBridge/build_host.sh` 在 Xcode build phase 调 `xcrun clang` 编译 `host.c` 到 `Contents/MacOS/baocode-browser-host`，并按主程序身份 `codesign`（hardened runtime 时加 `--options runtime`）。应用侧写入各浏览器 `~/Library/Application Support/<browser>/NativeMessagingHosts/`。
- Entitlements：sandbox 关闭（需子进程读取 `~/.claude`），hardened runtime 允许 Apple Events；Debug 允许 JIT 与网络服务。Bundle ID `dev.baocode.desktop`，`COPYRIGHT` 2026 BaoCode。
- 插件：`bao_screen`、`bonsoir_darwin`、`quill_native_bridge_macos`（`GeneratedPluginRegistrant.swift`）。

### 4.4 通知 / 单实例 / 声音
- `lib/notifications/attention_host.dart` 统一封装 `MethodChannel('baocode/attention')`，方法 `notify/playSound/requestAttention/setBadge/setTray/ensureTray/pickSound/quit`，平台回推 `open`。`attention_service.dart` 在 Agent 需要输入/完成时发通知、声音、任务栏闪烁，并汇总托盘/徽标。系统提示音目录：macOS `/System/Library/Sounds` + `~/Library/Sounds`、Windows `%SystemRoot%\Media`（仅 `.wav`）、Linux `/usr/share/sounds/freedesktop/stereo`；Linux 播放器按序尝试 PipeWire/PulseAudio/ALSA 工具。
- 单实例：Windows 互斥量 + `WM_COPYDATA` 转发路径；Linux `GtkApplication` 以 application id 保证单实例；macOS 依赖系统应用单实例与 `applicationShouldHandleReopen`。

### 4.5 自更新（`lib/update/`）
- Manifest：`https://dl.baocode.dev/releases/latest.json`（`BAOCODE_UPDATE_URL` 可覆盖，策略 `UpdateUrlPolicy` 只允许 https 且主机为 `baocode.dev` 或其子域，以及自定义 manifest 同源）；字段 `version`（`x.y.z+build`，需与 `lib/update/version.dart` 的 `appVersionString` 一致，CI 校验）、`pubDate`、`notes.{en,zh}`、`minimumVersion`、`platforms.<key>{url,size,sha256,signature}`、`downloads.<平台>.channel`（channel 版）。
- 平台键：`windows-x64[ -channel ]`、`windows-arm64`、`macos-arm64`、`macos-x64`、`linux-x64`、`linux-arm64`。
- 签名：Ed25519（`update_signature.dart`，公钥 `iBSgPUxNeT4jvgaua22aN/jCDwG+ry8rGc17kMcU4II=`，私钥为发布环境 secret `UPDATE_SIGNING_KEY`）；payload 为 `"baocode-update-v1\n<version>\n<platform>\n<size>\n<sha256>\n"`；下载同时校验 size、SHA-256、签名。
- 下载：`update_io.dart` 存 `data/updates/<version>/<file>`，先写 `.part` 支持 Range 续传，仅保留最新版本。
- 安装：`installer_io.dart` —— Windows 调 Inno Setup：`/SILENT /SUPPRESSMSGBOXES /NORESTART /CLOSEAPPLICATIONS /RELAUNCH /MERGETASKS=!desktopicon` + `/ALLUSERS|/CURRENTUSER /DIR=<当前目录> /WAITPID=<pid> /LOG=install.log`（要求存在 `unins000.exe`，否则 `ManualUpdateRequired`；卸载键 `...\{6fdd732b-95c6-4c37-af6f-ff574358deb5}_is1`）；macOS 用 `ditto -x -k` 解包、校验 bundle id 与签名、写 `install.sh` 在退出后替换 `.app`、去 quarantine 并 `open`；Linux 仅 `/opt/baocode` 且被 dpkg 安装时用 `pkexec dpkg -i` 安装新 `.deb`。更新失败提示页 `https://baocode.dev/download`。

### 4.6 Telemetry（`lib/telemetry/`）
- `TelemetryService`：仅 release 构建默认启用（`BAOCODE_TELEMETRY_URL` 可覆盖/在 debug 启用）；UTC 日期变化且应用在前台时上报一次：随机 `installId`、`version`、`os`、`arch`、edition（channel/standard）、attribution、链路路径计数；离线保留最近若干天；POST `https://stats.baocode.dev/v1/ping`，schema=1，超时 15s。

## 5. 构建与发布

- 工具链：Flutter `3.47.5`（Dart SDK `^3.13.4`，支持 native assets/hooks）、Rustup + **Rust 1.97.1**（`packages/bao_iroh/rust/rust-toolchain.toml`，含 12 个 target）、Bun `1.4.2`（kernels 打包与测试）、Node（`tool/generate_*.mjs` 资源生成脚本）、CMake ≥3.14、Visual Studio（MSVC C++ 工作负载）、Inno Setup（CI 装 6.7.3，`_findIscc()` 定位）、WebView2 NuGet 自动下载、`jq/zip/openssl`（扩展打包）、`create-dmg`/Xcode（macOS）、Linux 构建依赖 `build-essential clang cmake ninja-build pkg-config libgtk-3-dev libx11-dev libxext-dev libxdamage-dev libxfixes-dev libxtst-dev libxrandr-dev liblzma-dev python3 xvfb xauth dbus-x11 zstd`（channel 另需 `libwebkit2gtk-4.1-dev libstdc++-12-dev`）。
- Workflows：`release.yml`（tag `v*`/`test-*`：Linux/macOS/Windows x64+arm64、standard+channel 双版本；产出 macOS `.dmg`+`.zip`、Windows `-setup[-arm64][-channel].exe`、Linux `.deb`+`.tar.gz`；上传 Cloudflare R2 `dl.baocode.dev`，`tool/release_manifest.dart` 签名 `latest.json`，创建 GitHub Release，最后调用 `plugins.yml`）；`remote.yml`（`server-*` tag 或 release 调用，编译并在 Docker/本机运行 7 平台 server 冒烟，发布 `/releases/remote/<VERSION>/` 与 `latest.json`）；`bao_iroh.yml`（main 变更/定时/手动编译 Rust 预编译库到 `packages/bao_iroh/build/prebuilt/<triple>/` 并缓存，`bao-iroh-prebuilt` action 恢复，hook 优先取预编译）；`extension.yml`（tag `extension-v*`/PR 打包扩展，校验 manifest `key` 对应扩展 ID 与 `browser_bridge.dart` 白名单一致，发布 zip 与商店 API 上传需 OAuth secrets）；`plugins.yml`（构建官方插件 tar.gz + 签名 `index.json` 到 `dl.baocode.dev/plugins/api-<host_api>/`）；`bash-exe.yml`（外部仓库 `baocode-dev/bash-exe` 编 Win `bash.exe` 发布到 `/tools/bash-exe/`）；`mobile.yml`（外部 `baocode-dev/mobile`：Android APK + iOS TestFlight，用部署密钥访问 `baocode-dev/mobile`）；`checks.yml`（`flutter analyze --fatal-infos`、改动 Dart 格式化、Bun kernel 测试、`bundle_kernel_host.dart --check`、插件冒烟、夜间分片全量测试并维护 issue）；`pr_gate.yml`、`release-retry.yml`（macOS 失败自动重跑一次）、`contributor_score.yml`。
- CMake 结构：`windows/CMakeLists.txt`（`baocode` + `BrowserBridge` + `wer` + `flutter/generated_plugins.cmake` + 安装规则）、`linux/CMakeLists.txt`（GTK runner + BrowserBridge + 插件 + OpenH264 由 `bao_screen` 插件 CMake 构建）、`macos/Runner.xcodeproj`（含 FinderExtension target、BrowserBridge build phase、Flutter、插件 pod）。
- Kernels：`kernels/{host,sdk,acp,plugins}` TypeScript（Bun 1.4.2 测试），`tool/bundle_kernel_host.dart` 生成 `assets/kernel_host/{runner.js,sdk.js,acp.js,bundled.tar.gz,catalog.json,VERSION}`；`tool/publish_plugins.dart` 打包/签名官方插件。
- Bash：Windows 端 `lib/bash_exe/` 从 `dl.baocode.dev/tools/bash-exe/latest.json` 下载 gz 版 `bash.exe`（`bao_bash_io.dart`）；发布流程在 `bash-exe.yml`。
- Channel 版：`--dart-define=BAOCODE_CHANNEL=true` / `BAOCODE_CHANNEL=true`，加登录窗（Win WebView2、Mac WKWebView、Linux WebKitGTK）与 `-channel` 安装包后缀，独立更新通道。

## 6. 第三方包与 native 声明

| 包/机制 | 版本 | 用途与位置 |
|---|---|---|
| `bonsoir` | ^7.1.5 | mDNS/DNS-SD 广播，`lib/link/link_platform_io.dart`；平台插件 `bonsoir_windows`/`bonsoir_darwin` |
| `quill_native_bridge` | ^11.0.0 | macOS 粘贴板 HTML 读取（`WindowControls.readPasteboardHtml`，编辑器/聊天粘网页） |
| `pinenacl` | ^0.6.0 | Ed25519（`bao_link/identity.dart` 身份与 `lib/update/update_signature.dart` 发布验签） |
| `qr` | ^4.0.0 | `lib/link/qr_view.dart` 配对二维码绘制 |
| `crypto` | ^3.0.6 | SHA-256（指纹/安全码/server 校验/更新/浏览器）及扩展 profile 标识 |
| `html` | ^0.15.0 | `bao_websearch` 页面解析；粘贴 HTML 转 Markdown |
| `path` / `meta` / `clock` / `intl` | — | 跨平台路径、注解、时间、国际化 |
| `flutter_svg` / `xml` / `image` / `flutter_math_fork` / `mermaid_core` / `mermaid_flutter` / `super_sliver_list` | — | UI 渲染、SVG、图片、公式、Mermaid、长列表 |
| `ffi` / `hooks` / `code_assets` / `native_toolchain_rust` / `native_toolchain_c` | — | 三个 native assets 包：`bao_iroh`（Rust）、`bao_sampler`（C）；另 `bao_editor`、`bao_pty` 等其余包亦有各自 hook |
| `bao_conpty` / `bao_pty` | workspace | `bao_remote` 终端 PTY：Windows ConPTY、POSIX pty（`src/pty/posix_pty.dart`） |
| 平台插件声明 | — | `packages/bao_screen/pubspec.yaml`：macos/ios `BaoScreenPlugin`、android `dev.baocode.bao_screen`、windows `BaoScreenPluginCApi`、linux `BaoScreenPlugin` |
| 系统/外部服务 | — | `dl.baocode.dev`（R2：安装包/更新/远程 server/扩展/插件/VDD/bash-exe）、`baocode.dev`（站点、下载页、扩展 zip 跳转）、`relay-hk1.baocode.dev`（iroh 中继）、`push.baocode.dev`（APNs 推送）、`stats.baocode.dev`（遥测）、`chromewebstore.googleapis.com`（商店发布）、NuGet WebView2、GitHub OpenH264、GitHub iroh fork、GitHub bash-exe/mobile 仓库、Win32-OpenSSH 发布、Virtual-Display-Driver 发布 |

## 7. 移植到 1t-code 的可行性分类

**A. 可直接复制（纯 Dart/无原生或仅 dart:io）**
- `packages/bao_websearch`（需 `html`）；`packages/bao_remote`（需 `bao_agent`、`bao_conpty`、`bao_pty`、`crypto/path/meta`；纯 Dart 编译 `dart compile exe`）；`packages/bao_link` 的 Dart 部分（需 `pinenacl`，但运行时依赖 `bao_iroh`）。
- `lib/update` 核心（`update_service/manifest/signature/version/update_io/update_controller`，`installer_io.dart` 引用 `channel/channel_setup.dart` 需一并处理或裁剪）；`lib/telemetry`；`lib/notifications`（需平台 runner 实现通道）；`lib/platform` 大部分（`data_dir/app_paths/app_platform/shell_command_io/context_menu_io/native_md_clipboard/open_requests/event_log/error_log/held_keys/shell_command/svg_*`）；`lib/browser` 可运行部分；`lib/remote` 与 `lib/link` 的 Dart 逻辑；`lib/bash_exe`（纯 Dart 下载）。

**B. 需改路径 / 标识 / 签名（复制后必须替换）**
- 品牌与 ID：`BaoCode` 产品名、`baocode` 可执行名、bundle/application ID `dev.baocode.desktop`、Inno Setup `AppId={6fdd732b-95c6-4c37-af6f-ff574358deb5}`、卸载键、`HKCU\Software\BaoCode`、互斥量 `Local\BaoCode.SingleInstance`、数据目录 `~/.baocode` / `~/.baocode-server` / `config-dir.json`、URL scheme `baocode://`、扩展 ID 与 manifest `key`（`jfjagocghaaheooicmdnhcholmgdkngk`）、native host 名 `dev.baocode.browser`、GUID/通道前缀 `dev.baocode.bao_screen/*`、bash/desktop 文件。
- 所有网络地址：`dl.baocode.dev`、`baocode.dev`、`relay-hk1.baocode.dev`、`push.baocode.dev`、`stats.baocode.dev`、`chromewebstore`、`baocode-dev/*` GitHub 仓库。
- 更新公钥 `updatePublicKey` 与发布签名密钥需生成新对；`lib/update/version.dart` 版本号与 `pubspec.yaml` 同步；channel 版相关分支。

**C. 依赖外部服务或本地难构建（标注风险）**
- `packages/bao_iroh`：需 Rust 1.97.1 完整工具链 + 能访问 crates.io 与 `github.com/baocode-dev/iroh` fork（Cargo.lock 精确锁定，离线/镜像可能失败）；无预编译则每次 hook 编译数分钟；手机互联还依赖自有 relay（`relay-hk1`）与手机 App 仓库。
- `packages/bao_screen`：Windows DXGI/Media Foundation/VDD 驱动与服务（驱动安装需管理员+签名驱动，虚拟显示驱动需从 dl.baocode.dev/GitHub 下载）、Linux 需下载并编译 OpenH264 + Wayland portal/X11 开发库；macOS 需 Xcode + Screen Recording/Accessibility 权限；Android/iOS 需各自工具链。
- Windows runner：WebView2 SDK 首次 CMake 从 NuGet 下载；`baocode_wer.dll`、OLE 拖放、WinRT OCR（`Windows.Media.Ocr`）、`shobjidl` 剪贴板与 `DwmSetWindowAttribute` 需较新 Windows 10/11 SDK；`bao_screen` 与 `bonsoir_windows`/`file_selector_windows` 插件也必须生成。
- 远程端：7 平台 `baocode-server` 需在对应 OS 上 `dart compile exe`（macOS 构建只能在 Mac；Windows 只能在 Windows），本地只构建当前平台时其他远端主机会报“无 server”；发布依赖 R2/Cloudflare 凭据、`UPDATE_SIGNING_KEY`、macOS Developer ID/Notary、Chrome Web Store OAuth 等 secrets。
- Kernels：需要 Bun 1.4.2 生成 `assets/kernel_host`；`tool/publish_plugins.dart` 签名需发布密钥；`checks.yml` 依赖 Bun。
- 扩展：需 Chrome Web Store 开发者账号与固定 key（换 ID 要同步改 `browser_bridge.dart` `extensionIds`、`dev.baocode.browser.json`、Linux/macOS manifest 写入及发布流程校验）。
- Bash：Windows 需 `baocode-dev/bash-exe`（Rust，GPL 源码标志）或自备 bash；`tool/build_windows.dart` 还下载 Win32-OpenSSH 10.0.0.0p2-Preview（校验 SHA-256）并随包携带。
- 平台细节：Linux 标准版用 Ubuntu 20.04 容器构建以保证 glibc 兼容；macOS `create-dmg`/codesign/notary；Windows 安装器本身未签名（Inno Setup），SmartScreen 会提示。
