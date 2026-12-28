# 步骤：1t-code 桌面版自动启动与截图

日期：2026-12-28（晚）
分支：`port/baocode`

## 脚本

- 路径：`scripts/port-shots/capture.ps1`（PowerShell 5.1 / 7 兼容，纯 ASCII，无外部依赖）
- 功能：
  1. 等待 `build/windows/x64/runner/Release/1t-code.exe`（默认最多 20 分钟，每 2 分钟打印一次进度，内部每 5 秒探测一次）。可用 `-NoWait` 立即检查。
  2. 用环境变量 `ONE_T_DATA_DIR` 把数据目录隔离到全新临时目录（`%TEMP%\1t-code-shots-data-<pid>`），并清掉 `BAOCODE_DATA_DIR` 旧名；运行前后对 `%USERPROFILE%\.1t-code` 与 `%APPDATA%\1t-code` 顶层条目做快照比对。
  3. 启动 `1t-code.exe`（工作目录为 Release 目录），按 PID + 标题包含 `1t-code` 用 `EnumWindows` 定位主窗口（最多等 120 秒；进程提前退出会重试最多 3 次，规避构建拷贝竞态 / 单实例锁）。
  4. 把窗口尺寸固定为 1536×1140（`SetWindowPos`）使相对点击坐标可复现，并激活到前台。
  5. 截图：`PrintWindow(hwnd, hdc, PW_RENDERFULLCONTENT=2)` 输出 PNG；若结果空白/失败回退 `Graphics.CopyFromScreen`。
  6. 用 `SendInput`（键盘/鼠标事件）+ 少量定点点击执行交互并截图；最后关闭应用、写日志。
- 主要参数：`-WaitMinutes 20`、`-PollMinutes 2`、`-NoWait`、`-ExeName 1t-code.exe`、`-WindowTitle 1t-code`、`-WindowW 1536`、`-WindowH 1140`、`-DataDir`、`-OutDir`、`-RepoRoot`、`-KeepRunning`。
- 退出码：`0` 成功截图；`2` 未找到 exe（已打印构建提示）；`3` 启动/窗口/截图失败。
- 运行日志：`docs/port/shots-app/capture-log.txt`。

示例：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/port-shots/capture.ps1            # 等 20 分钟并截图
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/port-shots/capture.ps1 -NoWait    # 不等待，exe 缺失直接退出 2
```

## exe 与构建产物

- 名称来源：`windows/CMakeLists.txt:7` `set(BINARY_NAME "1t-code")`；`windows/runner/main.cpp:137` 原生窗口标题 `1t-code`。
- 首次检查（23:45）时 Release 目录只有旧的 `baocode.exe`，脚本返回退出码 2。
- 后台运行 `-WaitMinutes 20`：23:51:44 检测到 `1t-code.exe` 出现（由 t2-build-run 构建）。
- 竞态记录：首次出现瞬间启动（23:51:44）进程以退出码 1 立刻退出——当时 CMake 仍在拷贝 `data/` 等文件。稍后（23:52:13）重跑即正常启动；脚本已加 3 次重试。
- 另一个并发实例运行时（23:52:48）新进程以退出码 0 立刻退出（应用单实例转发）；对方退出后重跑成功。

## 数据目录隔离

- 机制（源码确认）：
  - `packages/bao_remote/lib/src/platform/app_paths.dart:28-41`：默认数据目录改为 `%USERPROFILE%\.1t-code`（三平台统一 `~/.1t-code`），仅无 home 时 Windows 退回 `%APPDATA%\1t-code`。
  - `lib/platform/data_dir.dart:10,186`：`ONE_T_DATA_DIR` 环境变量优先（`BAOCODE_DATA_DIR` 为旧名兼容回退）；指针文件 `~/.1t-code/config-dir.json` 记录用户移动后的目录。
- 实测：以 `ONE_T_DATA_DIR=%TEMP%\1t-code-shots-data-44376` 启动后，应用在隔离目录内生成了 `bots, cache, claude, kernels, logs, state, User`；运行前后 `%USERPROFILE%\.1t-code`（`1t.md, config.json, credentials.json, logs, orchestrator, projects, session, settings.json`）与 `%APPDATA%\1t-code`（不存在）均无变化。隔离有效。

## 截图清单

全部位于 `docs/port/shots-app/`，尺寸 1536×1140，`PrintWindow(PW_RENDERFULLCONTENT)` 直接抓取窗口（含标题栏），已用 Read 逐张查看确认渲染正常：

| 文件 | 触发方式 | 画面内容 |
|---|---|---|
| `01-launch.png` | 启动后、关闭启动提示弹窗 | 主窗口「新对话」首屏（见下） |
| `02-mode-switch.png` | 点击输入框（坐标 0.572,0.49）+ `SendInput` Shift+Tab | 输入框工具栏模式从 `Agent` 切换为 `Ask`，输入框空态占位灰显 |
| `03-mode-picker.png` | 点击输入框左下模式胶囊（`Ask`） | 弹出模式菜单：Agent / Ask（已勾选）/ Plan / Orchestrator，各带一行说明 |
| `04-command-palette.png` | `SendInput` Ctrl+Shift+P | 居中命令面板：搜索框、分类（全部/智能体/文件/操作/设置）、最近智能体列表、操作（新对话 Ctrl+N、插件、技能、打开设置 Ctrl+,、打开键盘快捷方式 Ctrl+K Ctrl+S） |
| `05-settings.png` | 点击侧栏左下角齿轮「设置」 | 设置页「通用」：左侧分类（通用/外观/模型/内置内核/调用统计/网络/SSH 服务器/手机/浏览器/通知/Stash/Git 账号/自定义/区域和语言/键盘快捷方式/更新/关于/数据目录），右侧推荐功能、启动时打开、提交署名（`Co-Authored-By: 1t-code <noreply@1t-code.dev>`）、工作中发送的消息、修改历史消息、永久接受文件更改、发送消息等 |

`capture-log.txt` 记录了每次抓取的窗口句柄、标题、尺寸、抓取方式、像素指纹与数据目录快照。

## 首屏内容描述（01-launch.png）

- 顶部菜单栏：`文件 编辑 查看 帮助`，右侧有搜索框（`Ctrl P` 提示）、`Fast Idle` 下拉、窗口最小化/最大化/关闭按钮。
- 左侧边栏：`新对话` 按钮；`插件`、`技能`、`Stash` 入口；`智能体 / 优先关注 / 按项目` 分组；下面是项目分组与最近会话列表（`1t-code`、`noeday-skills`、`实训`、`exoplus`、`逆向`、`kc-ide` 等，来自 Claude Code 会话索引）；左下角齿轮 `设置`。
- 主区域：标题「新对话」；居中输入框上方路径条 `1t-code ▾` + `从文件资源管理器打开`；输入框占位「规划、搜索、构建任何内容 · 拖入或粘贴文件 / 命令」；工具栏 `Agent ▾`（模式）、`逐项批准 ▾`（权限）、`Default · 1M · High ▾`（模型/思考强度）、右侧附加与发送按钮。
- 底部状态栏：左侧分支 `port/baocode*`，右侧 `12.2K / 1M` 上下文用量指示。
- 品牌可见文案已是 `1t-code`（窗口标题 `1t-code`、模式菜单、设置页、署名均为 1t-code）。

## 启动提示弹窗（已自动处理）

- 本机环境变量存在 `ANTHROPIC_AUTH_TOKEN / ANTHROPIC_BASE_URL / ANTHROPIC_CUSTOM_HEADERS / ANTHROPIC_DEFAULT_HAIKU_MODEL / ANTHROPIC_DEFAULT_OPUS_MODEL`，应用启动时弹出模态提示「检测到 Claude Code 配置被修改」，列出被覆盖项，按钮为「暂不处理」「前往模型设置」，并提示「改在 1t-code 的『设置 → 模型』中添加和切换自定义上游」。
- 脚本在截图前先 `Esc` 再点击「暂不处理」（窗口尺寸固定后按相对坐标 0.6016, 0.7333），弹窗关闭后继续；该弹窗是环境相关而非界面缺陷。

## 失败项 / 未验证项

- 直接在主窗口按 `Ctrl+,` 未被验证：第一次尝试时被启动提示弹窗挡住；后续改用点击侧栏齿轮打开设置（命令面板内可见「打开设置 Ctrl+,」绑定存在）。
- 输入框内 `Ctrl+.` 打开模式选择器的快捷键未生效（截图与 02 相同），改用点击模式胶囊打开（03 成功）。
- 未发送聊天消息（需要真实模型网络调用，不在截图范围）。
- 沙箱/桌面环境依赖：若本机没有可交互桌面（无前景窗口）或屏幕小于 1536×1140，尺寸会被脚本按屏幕裁剪，坐标点击可能偏移；`CopyFromScreen` 也要求窗口未被遮挡。

## 范围

仅新增/修改：`scripts/port-shots/capture.ps1`、`docs/port/shots-app/**`、`docs/port/step-shots.md`。未 git commit。
