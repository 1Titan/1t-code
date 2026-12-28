# Step: Windows Release 构建 + 冒烟验证

标志文件 `step-build-identity.md` / `step-datadir.md` / `step-l10n.md` / `step-engine.md` 均就绪后（23:44）执行。

## 1. 静态分析

`flutter pub get` 成功（Got dependencies!）。
`flutter analyze`：**0 error**（669 issues，均为既有 `info`/`deprecation`，如 `package:flutter/material.dart` 弃用提示；无 warning）。耗时 131s，退出码 1（因 info）。

## 2. 构建

| 尝试 | 命令 | 退出码 | 耗时 | 结果 |
|---|---|---|---|---|
| 1 | `flutter build windows --release` | 1 | 11s | CMake 生成失败：`$<TARGET_FILE_DIR:baocode>` 无目标 `baocode` |
| 2 | `rm -rf build/windows` 后重跑 | **0** | **289s**（Flutter 报 280.8s） | `√ Built build\windows\x64\runner\Release\1t-code.exe` |

- 根因（尝试 1）：`build/windows/x64/CMakeCache.txt` 等为改造前旧 `baocode` 目标遗留缓存；`windows/CMakeLists.txt` 已将项目/目标改为 `1t-code`，源码本身无错。清理 `build/windows` 后构建通过。未修改任何源码。

## 3. 产物（`build/windows/x64/runner/Release`）

- 可执行名：**`1t-code.exe`**（452,096 B）
- 顶层文件：`1t-code.exe`、`baocode-browser-host.exe`、`baocode-vdd-helper.exe`、`baocode_wer.dll`、`bao_iroh.dll`、`bao_onig.dll`、`bao_sampler.dll`、`bao_screen_plugin.dll`、`bonsoir_windows_plugin.dll`、`file_selector_windows_plugin.dll`、`flutter_windows.dll`、`concrt140.dll`、`msvcp140*.dll`（4 个）、`vcruntime140*.dll`（2 个）、`dev.baocode.browser.json`、`native_assets.json`、`data/`（app.so、flutter_assets、icudtl.dat，1582 文件，58M）
- 目录总大小：**92M**（顶层 28 文件 + data/ 共 1610 文件）

## 4. 冒烟（隔离环境）

隔离方式：`ONE_T_DATA_DIR=C:\Users\31702\AppData\Local\Temp\1t-smoke-data`（`lib/platform/data_dir.dart` 支持；空目录起跑）。

成功一次（PID 40056，运行 15s 后检查）：
- 存活：ALIVE=True；Responding=True
- MainWindowTitle：**`1t-code`**
- 窗口矩形：`459,0,1483,760` → 1024×760
- 截图：`docs/port/shots/build-launch.png`（已用 Read 查看：非空白，深色主题界面；顶部菜单 文件/编辑/查看/帮助 + 搜索框；左侧栏 新对话/插件/技能/Stash，工作区 `1t-code` 及会话列表；首屏弹出「检测到 Claude Code 配置被修改」对话框，列出 ANTHROPIC_AUTH_TOKEN/ANTHROPIC_BASE_URL 等环境变量条目与“本机/系统环境变量”按钮；说明文案已显示 1t-code 品牌。启动日志 `1t-code 2.0.19+52 · windows`，主题 `Bao Dark`）
- 结束：Stop-Process -Force，STOPPED=True，无残留 1t-code 进程。

未解决的问题（如实记录）：共启动 5 次，两次（首次及一次重试）进程在 ~1s 内退出且未写 events.log（无窗口），发生在刚强制结束上一实例/其他代理并行期间，推断为单实例互斥量 `Local\1t-code.SingleInstance` 冲突（未实测确认，非源码错误）。随后重跑稳定存活 15s。

## 5. 数据目录

- 隔离目录 `1t-smoke-data` 运行后新建 **17 个文件**：`logs/events.log`、`logs/hangs/`、`state/{state,storage,windows,claude-processes,mobile}.json`、`cache/{claude-sessions.json,emoji/...}`、`bots/{WORLD.md,assistant/}`、`kernels/.runtime/`、`User/` 等。
- 真实 `~/.1t-code`：运行前后均 57 文件，无新增/修改（未被隔离运行触碰）。
- `%APPDATA%\baocode`：运行窗口内出现 61 个文件变更，但当前机器有正在运行的 `baocode.exe`（Orchestrator 宿主，监听 `%APPDATA%\baocode`）与并行测试进程，不属于本隔离实例；`%LOCALAPPDATA%\BaoCode` 无变化。

## 6. 遗留

- 辅助二进制仍保留 baocode 名（`baocode-browser-host.exe`、`baocode_wer.dll`、`baocode-vdd-helper.exe`、`dev.baocode.browser.json`），与 Dart 协议耦合，见 step-build-identity.md。
- 首屏主题名仍显示 `Bao Dark`（主题品牌未改，不属本 slice）。
- 机器存在并发进程时，单实例互斥可能使新启动副本立即退出；自动化冒烟前需确认无 1t-code.exe 在运行。
- 仅验证启动与首屏渲染，未做交互/功能测试。
