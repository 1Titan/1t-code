# 构建与冒烟验证报告（verify-build）

- 日期：2026-12-28
- 仓库：`D:\31702\1t-code`（HEAD `32523d6`，工作区含未提交的 GUI 与文档改动）
- 角色：verify-build（只写本报告与 `gui/docs/screenshot-launch.png`，未修改任何源码）

## 1. 环境

| 项 | 版本 / 路径 |
|---|---|
| OS | Windows 11 Pro for Workstations 10.0.26300 |
| Shell | Git Bash（MSYS） |
| Flutter | 3.50.4 stable，revision `fd84ba6db8`，`D:\DevTool\flutter\bin` |
| Flutter 自带 Dart | 3.14.4 |
| 系统 PATH 上的 Dart | 3.14.5 stable（win_x64），用于根包命令 |
| Visual Studio | Visual Studio Community 2026 18.12.12430.321，`D:\Microsoft Visual Studio\18\Community` |
| 屏幕分辨率（截图时） | 1707×1067（主屏，缩放后逻辑尺寸） |

## 2. 命令记录

### 2.1 GUI（`gui/`）

| 命令 | 退出码 | 耗时 | 结果 |
|---|---|---|---|
| `flutter pub get` | 0 | — | Got dependencies（3 个包有更新但与约束不兼容，正常） |
| `flutter analyze` | 0 | 1.4s | No issues found! |
| `flutter test` | 0 | 21s | **+458: All tests passed!** |
| `flutter build windows --release`（首次） | 1 | 49s | 失败，见 §2.3 |
| `CL=-utf-8 flutter build windows --release`（旁路验证） | 0 | 38s | 构建成功（当时 CMakeLists 已被修复，见 §2.3） |
| `flutter build windows --release`（清理 `gui/build/windows` 后全新构建） | 0 | 21s（构建步骤 18.7s） | **成功**：`Built build\windows\x64\runner\Release\one_t_code_gui.exe` |

产物（全新构建后）：

| 产物 | 大小 |
|---|---|
| `gui/build/windows/x64/runner/Release/one_t_code_gui.exe` | 90,624 字节（~88.5 KB；AOT 代码在 `data/app.so`，引擎在 `flutter_windows.dll`） |
| `gui/build/windows/x64/runner/Release/flutter_windows.dll` | 21,333,504 字节（~20.3 MB） |
| `gui/build/windows/x64/runner/Release/` 整个目录 | 30,313,034 字节（`du -sh` 显示 29M） |

Release 目录包含 `one_t_code_gui.exe`、`flutter_windows.dll`、`native_assets.json`、`data/`（`app.so`、`flutter_assets`、`icudtl.dat`）。

> 文档核对提示：`gui/README.md`（docs-writer 编写）中写的产物名是 `1t_code_gui.exe`，实际产物名为 `one_t_code_gui.exe`，建议文档 owner 更正。

### 2.2 根包（`D:\31702\1t-code`）

| 命令 | 退出码 | 耗时 | 结果 |
|---|---|---|---|
| `dart analyze` | 0 | 6s | No issues found! |
| `dart test` | 0 | 16s | **+273: All tests passed!**（另有 2 条预期的配置警告日志） |
| `dart compile exe bin/1t.dart -o build/1t.exe` | 0 | 7s | `Generated: d:\31702\1t-code\build\1t.exe`，8,933,888 字节（~8.5 MB） |

### 2.3 首次构建失败与修复经过

首次 `flutter build windows --release` 退出码 1，首条错误：

```
gui\windows\runner\main.cpp(1,1): error C2220: 以下警告被视为错误
gui\windows\runner\main.cpp(1,1): warning C4819: 该文件包含不能在当前代码页(936)中表示的字符...
gui\windows\runner\main.cpp(20,3): error C2059: 语法错误:“if”
```

根因：`gui/windows/runner/main.cpp` 为 UTF-8 **无 BOM** 且含中文注释，MSVC 默认按代码页 936 解码触发 C4819；`gui/windows/CMakeLists.txt` 原有 `/W4 /WX` 把警告升级为错误，乱码吞并换行后又产生级联语法错误。

处理：已向 `@指挥官` 报告，未改动源码。随后代码 owner 在 `gui/windows/CMakeLists.txt:44` 增加 `target_compile_options(${TARGET} PRIVATE /utf-8)`（文件修改时间 20:43:48）。清理 `gui/build/windows` 后以不带任何额外环境变量的干净环境重新构建，退出码 0（见 §2.1），因此 Windows release 构建现在可在默认命令下通过。

## 3. 冒烟运行（Windows release 可执行文件）

在全新构建产物上使用 PowerShell 脚本执行：

- 环境隔离：`$env:ONE_T_HOME = "$env:TEMP\one_t_gui_smoke"`；`Start-Process -WorkingDirectory $env:TEMP`（避免在仓库 cwd 下产生 `.1t-code`）。
- 等待 10 秒后检查进程。

结果：

| 检查项 | 结果 |
|---|---|
| 进程存活 | 是（`ALIVE=True`，PID 46048），`Responding=True` |
| 窗口标题 `MainWindowTitle` | `1t-code`（`MainWindowHandle=264704`，非 0） |
| 截图 | 成功，`gui/docs/screenshot-launch.png`（47,980 字节，1707×1067，`System.Windows.Forms.Screen.PrimaryScreen` + `Graphics.CopyFromScreen`） |
| 进程结束 | `Stop-Process -Force` 后确认已退出 |
| 用户配置隔离 | 运行前后 `~/.1t-code` 目录列表与 mtime 逐项 diff 完全一致；`%TEMP%\one_t_gui_smoke` 保持为空目录（首屏为引导页，未点击完成，故尚未落盘）；`%TEMP%\.1t-code` 不存在 |

数据隔离说明：GUI 经 `OneTEngineGateway` 调用根包 `one_t_code`，后者在 `lib/src/context/context.dart` 读取 `ONE_T_HOME` 重定向数据目录；本次运行设置该变量后未观察到向真实 `~/.1t-code` 写入。

### 首屏实际显示内容（人工查看截图）

窗口占据屏幕，左上角为应用标题栏「1t-code」，页面为首次启动引导页：

- 居中大标题「欢迎使用 1t-code」，右上角文字按钮「跳过」。
- 三步步骤条：「1 选择提供方」（当前选中，青色描边）→「2 模型与端点」→「3 API Key」。
- 卡片内单选列表：**Anthropic**（选中，青色边框 + 浅青底色）、OpenAI、OpenAI 兼容、Mock 演示。
- 右下角主按钮「下一步」（青色实底）。
- 整体为浅色主题、Material 3 风格，文字与控件渲染正常，无乱码、无空白、无崩溃/报错弹窗。

## 4. 失败项

- 无最终失败项。首次构建失败已由代码 owner 修复（`/utf-8`）并经干净重建验证。
- 文档偏差：`gui/README.md` 中可执行文件名 `1t_code_gui.exe` 与实际 `one_t_code_gui.exe` 不一致（未修改文档，仅记录）。

## 5. 未验证项

- 人工键盘走查（真实 Tab 焦点顺序、快捷键、输入法、屏幕阅读器）。
- 真实 API 网络调用（Anthropic / OpenAI / OpenAI 兼容端点、真实流式对话与工具调用）。
- 引导页后续步骤、设置页写盘、会话持久化、Orchestrator 多代理在真实桌面窗口中的端到端操作（仅通过 `flutter test` 的 458 项测试覆盖）。
- 其他平台构建（macOS、Linux）与 Windows 安装包（MSIX/Inno Setup）打包。
- 源代码未签名的 exe 在其他机器/无 VS 运行库机器上的分发验证（本机运行正常）。
- `dart format --output=none --set-exit-if-changed lib test`（属其他 worker 范围，本报告未执行）。

## 6. 最终重建记录（final-gate，2026-12-28）

所有实现与修复结束后的最终全量门禁复验（无其他 worker 并行）：

| 命令 | 退出码 | 结果 |
| --- | --- | --- |
| 根包 `dart analyze` | 0 | No issues found |
| 根包 `dart test` | 0 | 273 passed |
| 根包 `dart compile exe bin/1t.dart -o build/1t.exe` | 0 | `build/1t.exe` 8,933,888 字节 |
| `gui` `flutter pub get` | 0 | Got dependencies |
| `gui` `flutter analyze` | 0 | No issues found |
| `gui` `dart format --output=none --set-exit-if-changed lib test tool` | 0 | 136 files 0 changed |
| `gui` `flutter test` | 0 | **499 passed**（较上轮 458 增加 41 项） |
| `gui` `flutter test --coverage` + `dart run tool/check_coverage.dart` | 0 | 总体 8640/9265 = 93.3%；核心层 1521/1584 = 96.0% |
| `gui` `dart run tool/check_coverage.dart --self-test` | 0 | 4 项 self-test 全部 ok |
| `gui` `flutter build windows --release` | 0 | 28.1s，`Built build\windows\x64\runner\Release\one_t_code_gui.exe` |

- 产物：`gui/build/windows/x64/runner/Release/one_t_code_gui.exe` 90,624 字节；Release 目录合计 30,329,418 字节（约 29 MB）。
- 桌面冒烟：`ONE_T_HOME=%TEMP%\one_t_gui_smoke_final` 隔离启动，8 秒后 `Alive=True`、`Title=1t-code`、`Responding=True`，随后 `Stop-Process -Force` 正常结束；无残留进程。
- 文档核对：`gui/README.md` 覆盖率数字已更正为实测值（93.3%，499 passed，产物名 `one_t_code_gui.exe` 原已一致）；上节第 4/5 条中的 458 项与 `1t_code_gui.exe` 偏差为历史记录，最终状态以本节为准。
- 已知遗留（详见 `gui/docs/review-2026-12-28.md`「复核结果（final-gate）」）：根包 CI 架构边界检查仍为占位（`TD-234`）；`question_dialog.dart:156` 仍有中文字面量比较；桌面 E2E 与 CI 独立 a11y 扫描登记 `TD-238`；根包 `dart format` 未基线化。
