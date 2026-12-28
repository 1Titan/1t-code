# wm-shots：工作模式自动截图报告

日期：2026-12-29（UTC+8），分支 `port/baocode`，仓库 `D:\31702\1t-code`。

## 1. 脚本与运行方式

- 脚本：`scripts/workmode-shots/capture.ps1`（PowerShell 5.1 / 7 兼容；已用 PS 5.1 Parser 做语法校验）。
- 日志：`scripts/workmode-shots/capture-log.txt`（最后一次运行，退出码 0）。
- 运行命令：

  ```powershell
  powershell -NoProfile -ExecutionPolicy Bypass -File scripts\workmode-shots\capture.ps1
  # 可选参数：-WaitMinutes 25 -PollMinutes 2（默认每 2 分钟轮询）、-NoWait（跳过等待）
  ```

- 等待策略：启动时若 `docs/features/work-mode/impl-build.md` 不存在且 `build/windows/x64/runner/Release/1t-code.exe` 的 mtime 不晚于脚本开始时间，则每 2 分钟检查一次，最多 25 分钟。
  本次在 00:53:16 开始等待，00:55:36 检测到 `impl-build.md` 出现后进入截图流程。
- 说明：Flutter Windows Release 的 runner 壳 `1t-code.exe` mtime 仍是 23:51:40（stub 未变），Dart 代码在 `data/app.so`（mtime 00:54，即新构建产物）；`impl-build.md` 记录构建于 00:54 完成（退出码 0，134 s）。四张截图均为该新构建运行所得。
- 隔离：每次运行创建 `%TEMP%\1t-code-wm-shots-<PID>\data` 作为 `ONE_T_DATA_DIR`（并清除 `BAOCODE_DATA_DIR`），`%TEMP%\1t-code-wm-shots-<PID>\appdata` 作为 `APPDATA`，launch 子进程继承；结束后恢复环境变量并 `CloseMainWindow`/`Kill` 关闭应用。
- 输入与捕获：全部鼠标/键盘输入通过 Win32 `SendInput`（含 `SetCursorPos` + 鼠标点击、`Shift+Tab` 组合键）；画面用 `PrintWindow(PW_RENDERFULLCONTENT)` 捕获，若为空白/失败则回退 `CopyFromScreen`（本次四张均为 PrintWindow）；窗口固定为 1536×1140 以保证相对坐标稳定。
- 启动弹窗：启动后按 Esc 并在旧版「Claude Code 配置被修改」弹窗「暂不处理」位置点击一次再按 Esc（本次隔离环境下该弹窗未出现，此步骤无副作用）。

## 2. 截图清单与获取方式

目录：`docs/features/work-mode/shots/`，均为 1536×1140 PNG。

| 文件 | 获取方式（脚本内动作） | Read 目视验证结论 |
|---|---|---|
| `wm-01-launch.png` | 启动完成、窗口激活并定为 1536×1140、启动弹窗处理后直接捕获（无交互）。 | 正常：1t-code 深色主界面首屏（顶栏 文件/编辑/查看/帮助 + 搜索 Ctrl P + Fast Ide；左栏 新对话/插件/技能/Stash/工作区会话；主区新对话「设置 1t-code 0/2」引导卡、输入框占位「规划、搜索、构建任何内容…」）。工具栏依次为 `Claude Code` 内核胶囊、**`Agent` 模式胶囊**、`逐项批准`、`Default · 1M · High`。非空白、非桌面/浏览器。 |
| `wm-02-mode-picker.png` | 用鼠标点击模式胶囊（窗口相对坐标 0.422, 0.563，对应窗口内 648,641），等待 1.1 s 后捕获。 | 正常：模式选择器弹出，自上而下为 **Agent**（✓，Plan, edit and run code）、**工作模式**（工作包图标，描述「针对 PPT 演示文稿优化：先看再改…」）、Ask、Plan、Orchestrator。菜单顺序与 `impl-chat-mode.md` 一致，**已显示工作模式**。 |
| `wm-03-work-mode.png` | 在已打开的选择器菜单中点击「工作模式」行（窗口相对坐标 0.5104, 0.3526，对应 784,402；来自 wm-02 中该行区域 x 605..970 / y 373..430），等待 1.3 s 后捕获。 | 正常：菜单关闭，模式胶囊变为 **`工作模式`**（工作包图标，带 accent 高亮边框，胶囊变宽）；内核胶囊仍为 Claude Code，其余工具项不变，输入框可正常聚焦（可见光标）。切换无误、界面未跳走。 |
| `wm-04-back-agent.png` | 点击输入框文本区（相对 0.39, 0.494）聚焦后发送 4 次 `Shift+Tab`（工作模式 → Ask → Plan → Orchestrator → Agent；停靠栏顺序），把鼠标移到空白处（相对 0.8, 0.85）避免悬停高亮，约 0.8 s 后捕获。 | 正常：模式胶囊回到 **`Agent`**（无 accent 高亮），输入框占位与首屏一致，说明工作模式 → 编程模式无缝切回；与 wm-01 指纹相同（fp=1536x1140/37），即画面恢复初始状态（符合预期）。 |

## 3. 过程中发现并修正的问题（脚本层面，未改源码）

1. 首版沿用 `scripts/port-shots` 的胶囊坐标 0.316：新构建工具栏在模式胶囊左侧多了内核选择器 `Claude Code`，点击落在内核胶囊上，打开的是 Claude Code / 1t-code 内核菜单。改为从 wm-01 截图量取的 0.422 后命中 `Agent` 模式胶囊。
2. 用 `ArrowDown` + `Enter` 选择「工作模式」在真实应用中无效（菜单高亮未移动，仍为 Agent；可能鼠标点击胶囊后键盘焦点不在 composer 输入框，弹出菜单未收到方向键）。改为直接鼠标点击菜单中的「工作模式」行，稳定生效。
3. 日志中中文因 PS5.1 无 BOM 解析成乱码：脚本内日志文案改为英文。
4. wm-04 初始版本因鼠标停在顶栏「帮助」附近出现菜单悬停高亮：捕获前将指针移到空白处，最终 wm-04 无该瑕疵。

结论：`Shift+Tab` 在点击输入框聚焦后按键可靠（首轮试拍中从 Agent 连按 4 次得到 Orchestrator，符合 Agent→Work→Ask→Plan→Orchestrator 顺序）；从工作模式连按 4 次回到 Agent 同样可靠。

## 4. 隔离性验证（最后一次运行前/后快照）

- `%USERPROFILE%\.1t-code`：运行前后内容一致（`1t.md, config.json, credentials.json, logs, orchestrator, projects, session, settings.json, signing.key`），**未变化**。
- `%APPDATA%\1t-code`：运行前后均为 `<missing>`（真实 APPDATA 未被写入）；被隔离的临时 APPDATA 目录运行后为空（应用未在其中创建文件）。
- 隔离数据目录内容：`bots, cache, kernels, logs, state, User`（新应用的全部写入都落在隔离目录）。
- 进程：脚本结束前已关闭（`CloseMainWindow`，2 s 后未退出则 `Kill`）；日志记录 `App closed.`。

## 5. 失败项 / 未覆盖项

- 失败项：无。最终运行退出码 0，四张截图均经 Read 逐张确认内容正确（均为 1t-code 应用界面，非空白/桌面/浏览器）。
- 未由本脚本覆盖（另一代理的 `build-launch.png` / `mode-picker.png` / `work-mode-selected.png` 负责）：
  - 选择器菜单中用方向键/Enter 键盘选择（真实应用下观察无效，仅鼠标点击验证；widget 测试 `test/composer_test.dart` 覆盖键盘路径）。
  - Shift+Tab 从 Agent 直接进入工作模式（本脚本用菜单点击进入工作模式、Shift+Tab 返回 Agent）。
  - 重启后工作模式持久化、进入工作模式后发送消息注入提示词/PPT 工具调用（需模型 API，不在截图范围）。
  - 英文/越南语界面下的 `Work` 标签（本机语言为中文，截图中为「工作模式」；`Work` 文案由 l10n 单测覆盖）。
