# wm-build-smoke：Windows Release 构建与冒烟验证

日期：2026-12-29，分支 `port/baocode`，工作目录 `D:\31702\1t-code`。

## 1. Analyze

`flutter analyze`：680 issues，全部为 info/warning（主要是既有 `package:flutter/material.dart` deprecated info），**0 error、0 warning（除 info 外无 error 类条目）**。未修改任何源码文件。

## 2. Release 构建

- 命令：`flutter build windows --release`
- 退出码：**0**，耗时 **134 s**（Flutter 自报 130.9 s）
- 产物：`build/windows/x64/runner/Release/1t-code.exe`（452,096 字节）
- Release 目录总大小：**93 MB**
- 无编译错误、无警告需处理。

## 3. 冒烟运行（隔离数据目录）

一次性脚本（置于 `%TEMP%\wm-smoke\smoke.ps1`，未入库）：设置 `ONE_T_DATA_DIR` 指向临时目录（并移除 `BAOCODE_DATA_DIR`），启动 Release exe，等待 13 s，按 `scripts/port-shots/capture.ps1` 方案激活窗口、调整 1536×1140、Esc + 点击弹窗「暂不处理」坐标关闭启动弹窗（本次未出现弹窗），PrintWindow(2) 截图。

| 项 | 结果 |
|---|---|
| 进程存活（13 s 后） | 是（两次启动均正常，无 early exit） |
| 主窗口标题 | `1t-code`（包含） |
| 隔离数据目录生成 | `bots, cache, kernels, logs, state, User` |
| 结束方式 | 脚本 `Kill()`，无残留（每次启动新 PID） |

### 隔离性快照

- `%USERPROFILE%\.1t-code`：两次运行前后**未变化**（内容与时间戳一致）。
- `%APPDATA%\1t-code`：不存在 → 不存在（未新增）。
- `%LOCALAPPDATA%\BaoCode`：未变化。
- `%APPDATA%\BaoCode`：`cache`/`state` 目录时间戳变化（00:54 → 00:55）。原因：本机当前正有 1t-code 编排会话等进程在运行并持续写入该目录，属于既有真实数据目录而非本次冒烟产生（冒烟进程数据全部写入 `ONE_T_DATA_DIR` 隔离目录）。

## 4. 截图与界面验证

截图目录：`docs/features/work-mode/shots/`（均为 1536×1140，PrintWindow 捕获）。

### build-launch.png（首屏）

- 整体为 1t-code 桌面新界面深色主题：顶栏「文件 编辑 查看 帮助」+ 侧栏切换按钮 + 搜索框（Ctrl P）+ 右上「Fast Ide」下拉与窗口按钮。
- 左侧栏：新对话按钮，插件 / 技能 / Stash 入口，智能体分组，「1t-code / Release / noeday-skills / build」工作区会话历史，左下「设置」。
- 主区：新对话，「设置 1t-code 0/2」引导卡片（code 命令、颜色主题），下方工作区选择行，输入框占位「规划、搜索、构建任何内容 · 拖入或粘贴文件 / 命令」。
- 输入框底部工具栏：`Claude Code` 模型/内核下拉、**模式胶囊 `Agent`**、`逐项批准`、`Default · 1M · High`、发送按钮。状态栏 `port/baocode*`、`12.2K / 1M`。

### mode-picker.png（模式选择器）

- 点击模式胶囊后弹出菜单，自上而下：
  1. `Agent` — Plan, edit and run code（当前选中，✓）
  2. **`工作模式`** — 「针对 PPT 演示文稿优化：先看再改…」（带工作包图标）
  3. `Ask` — Talk it through, suggest changes
  4. `Plan` — Research and plan, then build
  5. `Orchestrator` — 多智能体协作编排，直接描述目标启…
- 顺序符合预期：Agent → **工作模式** → Ask → Plan → Orchestrator。**模式选择器已出现工作模式**。

### work-mode-selected.png（Shift+Tab 切到工作模式）

- 点击输入框聚焦后按 Shift+Tab：模式胶囊从 `Agent` 变为 **`工作模式`**（图标 + 文案），胶囊带 accent 高亮边框/底色，确认徽标显示「工作模式」且 Shift+Tab 顺序为 Agent → Work。

### 备注

- 冒烟脚本第一次尝试用 `Ctrl+.` 打开模式选择器未弹出（模拟按键未生效或焦点条件未满足），改为点击模式胶囊坐标后成功；快捷键绑定本身未做人工键盘验证。

## 5. 未验证项

- 未在真实键盘下验证 `Ctrl+.` 打开模式选择器（仅鼠标点击路径已证）。
- 未发送消息验证工作模式提示词注入（属测试/引擎层，见 impl-chat-mode / tests-modes）。
- 未验证工作模式下的 PPT 工具可用性与端到端生成（wm e2e 另行负责）。
- 未测试深色/浅色之外主题、多语言（英文界面 Work 文案）的实际渲染。
- `%APPDATA%\BaoCode` 被其他并发进程写入，未做完全隔离 APPDATA 的验证。
