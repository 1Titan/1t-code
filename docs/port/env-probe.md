# BaoCode 移植环境可行性实测（bc-env-probe）

探针日期：2026-12-28。源仓库 `D:\31702\baocode`（只读，全程未改动：探针结束 `git status --porcelain` 为 0 行）。
所有编译/测试/构建均在临时副本 `D:\31702\bc-probe-tmp\baocode`（`cp -r`，211 MB，7 s）中进行，探针结束后该目录已删除（释放 2.8 GB）。
唯一写入目标仓库的文件：本文件。副作用的系统环境变更见「环境副作用」一节。

## 0. 结论速览

| 步骤 | 命令 | 退出码 | 耗时 | 结果 |
| --- | --- | ---: | ---: | --- |
| 工具链探测 | 见 §1 | — | 数秒 | Flutter/VS2026/CMake/Node/git/curl 可用；rustc/cargo 在 `D:\.cargo\bin` 但 **不在 PATH**；`D:\.rustup` 只有 1.95 工具链 |
| 依赖解析 | `flutter pub get` | 0 | 30 s | 成功（联网经 `HTTPS_PROXY=http://127.0.0.1:7897`），lockfile 更新 5 个包 |
| 静态分析 | `flutter analyze` | 1 | 41 s（analyze 37 s） | **0 error / 0 warning / 669 info**（全部 `deprecated_member_use`：Flutter 3.50 弃用 `package:flutter/material.dart`） |
| 抽样测试（根工程） | `flutter test test/base` | 0 | 11 s（热缓存） | 7 个文件 26 用例全过 |
| 首次触发 native hooks | `flutter test test/base/step_clock_test.dart` | 0 | **236 s**（冷缓存） | 自动下载 rustup 工具链 1.97.1（13 targets，2.9 GB）+ cargo 编译 iroh + 编译 3 个 C 库，全部成功；5/5 通过 |
| 测试（link 含 iroh 运行时） | `flutter test test/link/link_host_test.dart` | 1 | 25 s | 32 过 / 3 败（Windows 路径分隔符语义，见 §3.4） |
| 测试（bots） | `flutter test test/bots/bots_test.dart` | 1 | 同批 26 s | 13 败（同上，`folders.files['…/BOT.md']` 路径假设 POSIX） |
| 测试（原生 Oniguruma 运行时） | `flutter test packages/bao_editor/test/textmate/oniguruma/onig_lib_test.dart` | 0 | 8 s | 44/44 通过，`bao_onig.dll` 加载成功 |
| 测试（原生 iroh 运行时） | `flutter test packages/bao_iroh/test` | 0 | 19 s | 16 过 1 跳过，`bao_iroh.dll` 实际工作（建端点/端口映射/relay 监听） |
| 纯 Dart 包测试 | `cd packages/bao_remote && dart test` | 0 | 6 s | 52 过 3 跳过 |
| 包测试（bao_agent） | `flutter test packages/bao_agent/test/api/model_catalog_test.dart` | 0 | 8 s | 通过；**不能用 `dart test`**，见 §3.2 |
| Windows Release 构建 | `flutter build windows --release` | 0 | **201 s**（热 hooks 缓存） | 成功，产物 `build\windows\x64\runner\Release\` **92 MB** |

**总判定：7 步全部可行，无阻塞项。** 唯一需要人工补齐的是环境前置：把 `D:\.cargo\bin` 加进 PATH（或安装 rustup 到默认 `%USERPROFILE%\.cargo\bin`），并允许 rustup 联网下载 1.97.1 工具链（约 2.9 GB）。首次从零构建预计 **约 8–10 分钟**（pub 0.5 + analyze 0.7 + hooks/rust 3.9 + release 构建 3.3 分钟），产物约 **92 MB**。

## 1. 工具链探测

命令与输出摘要（`PATH` 含 `/d/DevTool/flutter/bin`）：

| 工具 | 路径 | 版本 | 备注 |
| --- | --- | --- | --- |
| flutter | `D:\DevTool\flutter\bin\flutter` | 3.50.4 stable（2026-12-18） | `flutter doctor -v` exit 0，仅 Android toolchain（缺 cmdline-tools）与 Chrome 两项标 X，不影响 Windows 桌面 |
| dart | `D:\DevTool\flutter\bin\dart` | 3.14.4 | 与 Flutter 内置 Tools Dart 3.14.4 一致；另有 `D:\DevTool\dart-sdk\bin` 在 PATH，未使用 |
| Visual Studio | `D:\Microsoft Visual Studio\18\Community` | VS Community 2026 18.12.2，Windows SDK 10.0.26100.0 | doctor 标 √（Windows 桌面 C++ 工作负载已装） |
| MSVC cl/link | 不在全局 PATH，由 hooks 通过 vswhere 定位 | cl 19.52.37029 x64 | 两个 hook 自带 `windows_vswhere.dart` 规避 native_toolchain_c 的中文代码页 bug，**本机（zh-CN locale）实测正常工作** |
| cmake | `C:\Program Files\CMake\bin\cmake` | 4.4.2 | Flutter Windows 构建用 VS 自带 CMake/Ninja，不依赖此全局 cmake |
| ninja | 不在 PATH | — | 不阻塞（VS 2026 自带 ninja 由 Flutter 调用） |
| rustc/cargo/rustup | `D:\.cargo\bin\` | rustc/cargo 1.95.0；rustup 1.29.2 | **不在 PATH**；`RUSTUP_HOME=D:\.rustup` 已在环境变量中 |
| node/npm | `D:\NodeJS\` | node v24.18.0 / npm 11.16.0 | 构建阶段不使用（kernel_host 已预打包为 `assets/kernel_host/bundled.tar.gz` 274 KB） |
| git | `D:\Git\...` | 2.55.0.windows.3 | — |
| curl | mingw64 curl | 8.21.0 | 无 wget |
| 磁盘 | D: 653 GB / 82 GB 可用；C: 299 GB / 62 GB 可用 | — | 充足 |

网络（经 `HTTP(S)_PROXY=http://127.0.0.1:7897`）：

- `https://pub.dev/api/packages/hooks` → 200（0.94 s）
- `https://static.rust-lang.org/dist/channel-rust-1.97.1.toml` → 200（0.97 s）
- `https://index.crates.io/config.json` → 200（0.61 s）
- `https://github.com/baocode-dev/iroh.git` → 405 对 HEAD 正常（git 协议可达；cargo 实际拉取成功）
- `https://crates.io/api/v1/crates/iroh` → 403（仅 API 首页 HEAD 被拒，sparse index 可用）

pub 缓存：`C:\Users\31702\AppData\Local\Pub\Cache` 探针前 741 MB（242 个 pub.dev 包，已有 `code_assets`、`hooks`、`native_toolchain_c`、`flutter_svg` 等），探针后 838 MB。

### native hooks 与所需 native 工具链

根工程为 Dart workspace，`workspace:` 含 12 个子包；`lib/bots/*` → `package:bao_link` → `package:bao_iroh`，因此**根工程编译/测试/构建必然触发全部 hooks**：

| 包 | hook | 依赖 | Windows 实际动作 |
| --- | --- | --- | --- |
| `packages/bao_editor` | `native_toolchain_c ^0.19.2` | Oniguruma C 源码 | 编译 `bao_onig.dll`（657 KB） |
| `packages/bao_sampler` | `native_toolchain_c ^0.19.2` | `bao_sampler.c` | 编译 `bao_sampler.dll`（156 KB） |
| `packages/bao_pty` | `native_toolchain_c ^0.19.2` | macOS/Linux 专用 | Windows 跳过（ConPTY 在 kernel32） |
| `packages/bao_iroh` | `native_toolchain_rust ^1.0.6` | `rust/rust-toolchain.toml` 钉死 **1.97.1** 且列 13 个 targets；`Cargo.toml` patch `iroh` 到 `github.com/baocode-dev/iroh.git` rev `6be1cc2…`；`Cargo.lock` 已提交 | 下载/安装 1.97.1 全 targets；cargo 拉 crates + git；release 编译 `bao_iroh.dll`（9.8 MB） |

`native_toolchain_rust` 查找 rustup 的顺序：PATH 中的 `rustup` → `%USERPROFILE%\.cargo\bin\rustup`。本机 rustup 在 `D:\.cargo\bin`，两条都找不到：

```
RustProcessException: Failed to invoke rustup; is it installed? Tried "rustup", "C:\Users\31702\.cargo\bin\rustup"
```

**解决：`export PATH="/d/.cargo/bin:$PATH"`**（可加 `CARGO_HOME=/d/.cargo`，非必需但保持缓存一致）。此后 rustup 自动执行 `rustup toolchain install 1.97.1`（依据 rust-toolchain.toml，连带 13 个 target：Android×3、iOS×3、Windows×2、Linux×2、macOS×2 等），下载约 2.9 GB，耗时包含在首次 236 s 内。

## 2. pub get 与 analyze

### 2.1 `flutter pub get`（副本内）

- 退出码 0，耗时 30 s。
- 无版本冲突、无网络错误。
- 相对提交的 `pubspec.lock` 更新 5 个包（Flutter 3.50.4/Dart 3.14.4 解析结果）：
  `test 1.31.1 → 1.32.0`、`test_api 0.7.12 → 0.7.14`、`test_core 0.6.18 → 0.6.20`、`vector_math 2.4.0 → 2.4.4`、新增 `listen 1.0.1`。
- 41 个包有更新版本但被约束挡住（正常提示）。
- 结论：**可行**，仅需 pub.dev 网络；离线时因 pub cache 覆盖不全未必成功（未验证离线）。

### 2.2 `flutter analyze`（副本根目录）

- 退出码 1，耗时 41 s（analyze 37.0 s）。`.dart_tool` 生成约 97 MB（不含 hooks）。
- 输出：`669 issues found. (ran in 37.0s)`，构成：
  - error：**0**
  - warning：**0**
  - info：**669**，全部为 `deprecated_member_use`，绝大多数是 `'package:flutter/material.dart' is deprecated … Use package:material_ui/material_ui.dart instead. This feature was deprecated after v3.47.0-0.0.pre`（Flutter 3.50 的新弃用，源工程的锁版本/代码写于其前）。
- 结论：**可行（非 0 issues，但无真实错误）**。退出码 1 仅因 669 条 info 级弃用。移植到 1t-code 后若继续用 Flutter 3.50.4，应预期同样的 `material.dart` 弃用提示，或按官方迁移到 `material_ui`。

## 3. 测试抽样

### 3.1 根工程（Flutter 测试）

| 命令 | 退出码 | 耗时 | 结果 |
| --- | --- | ---: | --- |
| `flutter test test/base/step_clock_test.dart`（冷缓存，含 hooks） | 0 | 236 s | 5/5 通过；输出中 C 编译器（MSVC 19.52）编译了 3 个 C 库，rustup 安装 1.97.1，cargo 编译 `bao_iroh.dll` |
| `flutter test test/base`（热缓存） | 0 | 11 s | 7 文件 26 用例全过 |
| `flutter test test/link/link_host_test.dart` | 1 | 25 s | 32 过 3 败 |
| `flutter test test/bots/bots_test.dart`（与 link 同批跑） | 1 | （同批 26 s） | 13 败 |

冷缓存首次 `flutter test` 一次性完成了 native assets 构建：`.dart_tool/hooks_runner` 总计约 1.9 GB（含 Rust `target/release` 编译中间产物），产物 DLL 位于 `.dart_tool/hooks_runner/shared/{bao_editor,bao_iroh,bao_sampler}/build/…`。之后单文件测试 8–26 s。

**抽样失败分析（link / bots）**：失败均与依赖/网络/工具链无关，而是测试对 POSIX 路径语义的硬编码，在 Windows 上必然失败（源仓库在 Windows 上同样会失败）：

- `test/link/link_host_test.dart:451` 期望 `lib/chat/chat_history_view.dart`，实际 `~/code/baocode/lib/chat/chat_history_view.dart`（`~` 不展开 / 路径拼接差异）；
- `:587` 期望 `['README.md', 'assets/logo.png', …]`，实际 `['../baocode/README.md']`；
- `:765` 期望 `site/index.html`，实际 `site/../site/index.html`（未 normpath）；
- `test/bots/bots_test.dart:426` 等 13 处 `folders.files['${assistant.folder}/BOT.md']!` 为 null（Windows `assistant.folder` 用反斜杠，`/` 拼接失配）。

### 3.2 子包测试

- `dart test` 跑 `packages/bao_agent`：**不可行**。bao_agent 的 `dev_dependencies` 是 `flutter_test`（SDK），`dart test` 用纯 Dart VM 编译 `flutter_test` 报 `Dart library 'dart:ui' is not available on this platform`，24 个文件全部加载失败（exit 1，216 s 含编译尝试）。改用 `flutter test packages/bao_agent/test/api/model_catalog_test.dart` → exit 0，8 s，2/2 通过。**所有 12 个子包中 11 个依赖 `flutter_test`，一律用 `flutter test`**。
- `cd packages/bao_remote && dart test`：**可行**（唯一 dev_dep 为纯 `test: ^1.25.0`）。exit 0，6 s，52 过 3 跳过，且不触发 native hooks。
- 原生运行时实证：
  - `flutter test packages/bao_editor/test/textmate/oniguruma/onig_lib_test.dart` → exit 0，8 s，44/44 过（Oniguruma `bao_onig.dll` 经 NativeAssets 正常加载）。
  - `flutter test packages/bao_iroh/test` → exit 0，19 s，16 过 1 跳过（`BAO_IROH_RELAY` 未设置）；`bao_iroh.dll` 实际创建 iroh 端点、监听端口、端口映射，说明 Rust native 资产不仅编译通过而且运行时可用。

## 4. Windows Release 构建

命令：`flutter build windows --release`（副本根目录，PATH 含 `/d/.cargo/bin`，hooks 缓存已热）。

- 退出码 **0**，耗时 **201 s**（Flutter 自报 `Building Windows application... 197.7s`）。
- 输出：`√ Built build\windows\x64\runner\Release\baocode.exe`。
- 产物目录 `build\windows\x64\runner\Release\`，总计 **92 MB**：
  - `baocode.exe` 484 KB；`data/` 59 MB（AOT `app.so` 等 + assets）；
  - `flutter_windows.dll` 21.3 MB；
  - native assets：`bao_iroh.dll` 9.8 MB、`bao_onig.dll` 657 KB、`bao_sampler.dll` 156 KB；
  - 插件：`bao_screen_plugin.dll`、`bonsoir_windows_plugin.dll`、`file_selector_windows_plugin.dll`、`baocode-vdd-helper.exe`、`baocode-browser-host.exe`、`baocode_wer.dll`；
  - VC 运行库：`msvcp140*.dll`、`vcruntime140*.dll`、`concrt140.dll`。
- `build/windows` 树 247 MB（含中间产物）。
- 构建日志无 warning/error 级输出；未启动 GUI 做冒烟运行（避免后台弹窗/挂起）。

## 5. 环境副作用与清理

探针在以下系统位置留下了状态（非仓库）：

- `D:\.rustup\toolchains\1.97.1-x86_64-pc-windows-msvc`（2.9 GB）由 rustup 按 `bao_iroh/rust/rust-toolchain.toml` 自动安装（含 13 个 target 的 std）。**保留**可让后续构建免去下载；不需要可 `rustup toolchain uninstall 1.97.1`。
- `C:\Users\31702\AppData\Local\Pub\Cache` 741 MB → 838 MB（pub get 新增 5 个包）。
- `D:\.cargo\registry` 609 MB、`D:\.cargo\git` 505 MB（cargo 缓存，含此前已有内容）。
- 临时副本 `D:\31702\bc-probe-tmp`（2.8 GB）已删除。
- `D:\31702\baocode` 与 `D:\31702\1t-code` 其他文件未改动（`git -C D:/31702/baocode status --porcelain` 为空）。

## 6. 结论与建议

### 逐项判定

| 能力 | 判定 | 前置条件 |
| --- | --- | --- |
| `flutter pub get` | **可行** | 联网到 pub.dev（代理 `127.0.0.1:7897` 可用）；lockfile 会因 Flutter 3.50.4 更新 5 个测试/vector_math 包 |
| `flutter analyze` | **可行（exit 1）** | 无 error/warning；669 条 info 全部是 Flutter 3.50 对 `flutter/material.dart` 的弃用提示 |
| `flutter test`（根工程） | **可行** | 首次需 rustup（PATH 可见）并联网下载 Rust 1.97.1 + crates + git iroh；冷启动约 4 分钟，热后 8–26 s/批；Windows 上部分既有测试因 POSIX 路径假设失败 |
| 子包测试 | **可行** | 除 `bao_remote` 外都用 `flutter test`，不能用 `dart test` |
| `flutter build windows --release` | **可行** | 同上前置；热缓存 201 s，产物 92 MB |
| Windows 运行时 native 资产 | **可行** | Oniguruma 与 iroh 均已在测试中实际加载调用 |

### 需要的额外安装 / 环境配置

1. **PATH**：`D:\.cargo\bin` 必须在 PATH 中（否则 native_toolchain_rust 报 `Failed to invoke rustup`）。或把 rustup 安装到默认 `%USERPROFILE%\.cargo`。
2. **Rust 工具链 1.97.1**：由 rustup 自动下载（约 2.9 GB，13 targets）；首次构建需要访问 `static.rust-lang.org`、`index.crates.io`、github.com（代理可达）。已在本机安装完成。若要省磁盘且离线构建，可改装单一 target（但 `native_toolchain_rust` 会按 rust-toolchain.toml 拉全部 targets，精简需改源或预置 build/prebuilt）。
3. **VS 工作负载**：已具备（VS 2026 Community + Windows 10 SDK 10.0.26100.0 + MSVC x64 工具集）。
4. 无需安装 Node/Bun 来构建（kernel_host 已预打包）。
5. 磁盘：至少预留 D 盘 8–10 GB（toolchain 2.9 GB + cargo 缓存 1.1 GB + `.dart_tool` 1.9 GB + `build` 0.4 GB + 源码 0.2 GB）。

### 预计首次构建耗时（冷缓存，本机实测推算）

| 阶段 | 耗时 |
| --- | ---: |
| `flutter pub get` | ~30 s |
| `flutter analyze` | ~41 s |
| 首次测试/hooks（Rust 1.97.1 下载安装 + cargo 编译 iroh + C 库 + 测试） | ~236 s（含下载） |
| `flutter build windows --release` | ~201 s |
| **合计** | **~8.5 分钟**（网络快时；若 Rust 工具链或 crates 已缓存可降至 ~4 分钟） |

### 移植后推荐最小验证命令序列

```bash
export PATH="/d/.cargo/bin:/d/DevTool/flutter/bin:$PATH"
cd D:/31702/1t-code/gui   # 或未来 1t-code Flutter 工程根目录
flutter pub get                                     # 期望 exit 0，~30 s
flutter analyze                                     # 期望 0 error / 0 warning；info 可接受
flutter test test/base                              # 纯 Widget/逻辑冒烟，期望 exit 0，~11 s
flutter test packages/bao_editor/test/textmate/oniguruma/onig_lib_test.dart   # 验证 C native assets，~8 s
flutter build windows --release                     # 期望 exit 0，~3.5 min；产物 build/windows/x64/runner/Release
```
