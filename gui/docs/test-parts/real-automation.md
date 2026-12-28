# 真实桌面自动化截图与输入冒烟报告（shot-real）

- 日期：2026-12-28
- 角色：shot-real（只写 `gui/tool/screenshots/**`、`gui/docs/screenshots/before/real/**`、`gui/docs/test-parts/real-automation.md`，未改任何 Dart 源码）
- 被测对象：`gui/build/windows/x64/runner/Release/one_t_code_gui.exe`（改版前 release 构建，位于 21:03 改版实现开始之前；未重新构建，避免混入并行中的新 UI 代码）
- 运行环境：Windows 11 Pro for Workstations 10.0.26300；物理屏幕 2560×1600、系统缩放 150%（PowerShell 进程声明 Per-Monitor V2 DPI 感知后窗口外框为 1920×1290 物理像素，约 1280×860 逻辑像素；DWM 可见区域 1902×1281 @(24,15)；Flutter 客户区 1898×1234 物理像素 ≈ 1265×823 逻辑像素）
- 自动化脚本：[`gui/tool/screenshots/capture.ps1`](../../tool/screenshots/capture.ps1)（Windows PowerShell 5.1，UTF-8 BOM，STA）
- 原始日志：[`gui/docs/screenshots/before/real/capture-log.txt`](../screenshots/before/real/capture-log.txt)

## 1. 自动化方案

运行方式（在仓库根目录）：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File gui\tool\screenshots\capture.ps1
# 也可只跑部分场景：
powershell.exe -NoProfile -ExecutionPolicy Bypass -File gui\tool\screenshots\capture.ps1 -Scenes onboarding,chat-reply-light,chat-dark
```

脚本只做启动、输入与截图，不修改源码、不写真实 `~/.1t-code`：

| 环节 | 实现 |
|---|---|
| 环境隔离 | 每次运行创建 `%TEMP%\one_t_gui_shots_<yyyyMMdd_HHmmss>\`；每个场景独立的 `home_<scene>` 作为 `ONE_T_HOME`，`work_<scene>` 作为进程工作目录（项目级 `.1t-code` 也只落在沙箱）。`ONE_T_HOME` 由根包 `lib/src/context/context.dart` 的 `stateHome` 读取，GUI 经 `OneTEngineGateway` / `Settings` / `SessionStore` 全部走该目录。 |
| 跳过引导 | 写入 `home_<scene>/settings.json`：`{"provider":"mock","model":"mock-1","theme":"light"}`（`Settings.load` 命中 user 层即 `loadedFrom` 非空，`needsOnboarding=false`）。 |
| 引导页场景 | 空 `ONE_T_HOME`，并在子进程环境中临时移除 `ANTHROPIC_API_KEY` / `OPENAI_API_KEY` / `ONE_T_API_KEY`（本机 shell 存在 `ANTHROPIC_API_KEY`，不移除会跳过引导）。运行结束后脚本恢复环境变量。 |
| 启动与窗口定位 | `Start-Process` 启动 exe → `EnumWindows` 按 PID + 可见 + 标题 `1t-code` 找窗口；`ShowWindow` + `AttachThreadInput` + `SetForegroundWindow` 前置（失败时用 Alt 键兜底），并把窗口句柄写入日志。 |
| 裁剪截图 | `System.Drawing.Bitmap` + `Graphics.CopyFromScreen`，只截窗口区域；矩形用 `DwmGetWindowAttribute(DWMWA_EXTENDED_FRAME_BOUNDS)` 去掉 Win11 透明缩放边框（失败回退 `GetWindowRect`），并裁剪到主屏范围内，输出 PNG。 |
| 键盘输入 | `SendInput` + `MapVirtualKey` 扫描码（虚拟键 `KEYBDINPUT`）与 `KEYEVENTF_UNICODE` 逐字符键入（中文直接注入，不经输入法组合）；组合键 `Ctrl+K` 用扫描码虚拟键；`Ctrl+,` 用 `System.Windows.Forms.SendKeys`。 |
| 鼠标输入 | 逻辑坐标（相对客户区，按 `GetDpiForWindow` 的 144 DPI 换算 1.5 倍）→ `SetCursorPos` + `mouse_event` 左键单击，用于聚焦输入框、点击侧栏「设置」/主题按钮、返回箭头。 |
| 清理与隔离校验 | 每个场景 `Stop-Process -Force` 后确认退出；全部结束前后对 `~/.1t-code` 做递归（路径 + 大小 + mtime ticks）快照比对，日志输出「运行前后一致：True」。 |

## 2. 场景结果总览

所有场景均使用隔离沙箱，`~/.1t-code` 运行前后逐项一致（`True`）。最终产物 11 张 PNG + 1 份日志：

| 场景 | 截图文件 | 可达性 | 成功 | 自动化方式 |
|---|---|---|---|---|
| 首次引导页 | `01-onboarding.png` | 可达 | 成功 | 空 `ONE_T_HOME` + 移除 API Key 环境变量启动 |
| 对话空态（浅色） | `02-chat-empty-light.png` | 可达 | 成功 | `settings.json` = mock + light，跳过引导进入 AppShell |
| 对话草稿（真实键盘输入中文） | `03a-chat-draft-light.png` | 可达 | 成功 | 鼠标点击输入框 → `SendInput` Unicode 逐字符键入「你好，介绍一下你自己」 |
| 对话回复后（mock） | `03-chat-reply-light.png` | 可达 | 成功 | 草稿后按 Enter 提交，等待 3.5s 截图 |
| 命令面板 Ctrl+K | `05-palette.png` | 可达 | 成功 | 点击输入框聚焦 → `SendInput` Ctrl+K |
| 命令面板过滤 | `05b-palette-filter.png` | 可达 | 成功 | 命令面板内键入 `model`，仅剩 `/model` |
| 设置页 | `04-settings.png` | 可达 | 成功 | 鼠标点击侧栏「设置」行（顶部分类「主题/语言」可见） |
| Ctrl+, 探针 | `04a-ctrl-comma-probe.png` | 可达但快捷键无效 | 失败（未进入设置，停留在对话页） | 启动后直接 `SendKeys '^,'` |
| 返回箭头 | `04b-back-to-chat.png` | 可达 | 成功 | 设置页点击左上角返回箭头回到对话 |
| 切换主题后（深色） | `06-chat-dark.png` | 可达 | 成功 | 鼠标点击侧栏底部主题按钮（浅色 → 深色），落盘 `settings.json` 为 `"theme": "dark"` |
| 切换主题前 | `06a-before-theme-toggle.png` | 可达 | 成功 | 切换前留证（浅色对话页） |

> 说明：`03a`、`04a`、`04b`、`05b`、`06a` 是过程/证据截图；`04a` 实际为对话页，记录了 `Ctrl+,` 在自动化下未生效的事实，未做伪造或用其他图替代。

### 2.1 自动化能力：成功项

- 窗口级裁剪截图稳定可用：每张 1902×1281 PNG，仅含「1t-code」窗口（含标题栏），无桌面背景/其他窗口，无黑屏、无缩放模糊（DPI 感知）。
- `SendInput` 扫描码虚拟键 + `KEYEVENTF_UNICODE` 可在 Flutter 文本框中键入 ASCII 与中文（逐字符回放，不触发输入法候选窗）；`Enter`（虚拟键 0x0D）可提交消息。
- 鼠标点击在 150% DPI 下定位准确：输入框、侧栏「设置」、侧栏主题按钮、设置页返回箭头全部一次命中；主题切换落盘验证通过。
- `Ctrl+K`（先点击输入框聚焦）可打开全局命令面板，面板输入框自动聚焦，键入过滤词后实时过滤。
- 沙箱隔离有效：全部运行未写入真实 `~/.1t-code`；每个场景 `home_*` / `work_*` 独立，截图中的会话列表不串场。

### 2.2 自动化能力：失败 / 不稳定项

1. **`Ctrl+,` 打开设置不可靠（自动化失败）**：`04a-ctrl-comma-probe.png` 证明启动后直接发送 `Ctrl+,` 无任何反应；追加测试中「点击输入框聚焦后立即 SendKeys `^,`」曾成功 1 次再次证明可触发，但同参数在最终脚本运行中再次无效；带 500ms 延时后同样无效。结论：该快捷键在自动化键盘注入下不稳定，主路径改用鼠标点击侧栏「设置」。属于真实可达性风险：启动后无任何 FocusNode 聚焦时全局快捷键均不触发（见 §4 问题 3）；另外即使成功打开的那一次，设置页初始滚动位置停在中段（见 §4 问题 4）。
2. **`Ctrl+K` / `Ctrl+,` 依赖焦点链**：应用启动后未点击任何控件时发送组合键，Shell 的 `Shortcuts` 收不到事件；先点击输入框获得焦点后 `Ctrl+K` 才生效。
3. **`keybd_event`（扫描码 0）不被 Flutter 接收**：初版用 `keybd_event` + `SendInput`(scan=0) 发送 `Ctrl+V`/`Ctrl+K`，Flutter 侧无反应；改为 `SendInput` + `MapVirtualKey` 扫描码后虚拟键生效，字符输入改用 `KEYEVENTF_UNICODE`。剪贴板 Ctrl+V 方案未继续使用（脚本不污染用户剪贴板）。
4. **`SendKeys` 与中文/特殊键**：`SendKeys.SendWait("^,")` 曾在探索运行中生效一次，但不稳定；`SendKeys` 注入普通字母时触发了系统中文输入法候选窗（`diag2_wmchar` 探索截图可见候选条），因此文字输入不用 `SendKeys`。
5. **探索过程中的一次误写**：早期诊断脚本因 PowerShell 内置只读变量 `$HOME` 与变量名 `$home` 冲突，把 `ONE_T_HOME` 指向了用户目录根一次，产生了 `~/settings.json` 与 `~/session/`；已立即删除这两个路径并确认 `~/.1t-code` 未受影响；正式脚本改用 `$sceneHome`，并在每次运行时做 `~/.1t-code` 前后比对。

## 3. 截图说明与界面观察（改版前基线）

所有截图均为 150% DPI 下真实窗口像素（1902×1281），与逻辑布局差异仅来自系统缩放。

### 01-onboarding.png — 首次引导页
- 内容：居中「欢迎使用 1t-code」标题，右侧文字按钮「跳过」；三步步骤条（当前「1 选择提供方」青色描边）；提供方卡片单选列表 Anthropic（选中：青色描边 + 浅青底）/ OpenAI / OpenAI 兼容 / Mock 演示；右下「下一步」主按钮。整体浅色 Material 3，文字渲染正常、无乱码。
- 观察：引导页布局干净，卡片与按钮对齐良好；「跳过」为弱化文字链接，位于标题行右端，与标题基线基本齐平；整页无顶部应用栏，右上角直接是窗口标题栏按钮。

### 02-chat-empty-light.png — 浅色对话空态
- 布局：三栏 expanded（侧栏 280 逻辑 px / 主列 / 检查器约 333 逻辑 px）。
  - 左侧栏：「1t-code」品牌 + 工作目录短路径（`one_t_gui_shots_…\work_lig…` 被截断省略）；「+ 新建会话」主按钮；「会话 / 全部会话…」分组及当前会话条目（标题 `20261228`，副标题「刚刚 · mock-1」，右侧圆勾选中标记）；「待办」「用量」入口；底部「设置」「浅色」（主题）与绿色「已连接」徽章。
  - 顶部栏：菜单按钮、（会话标题 `1t-code`）、右侧徽章 `mock-1`、「default · 每次确认」、「中」，最右检查器开关图标。
  - 主区：空态插画 +「开始新的对话」+ 副标题「输入问题或粘贴代码，Enter 发送，Shift+Enter 换行」+ 4 个建议芯片（解释代码库结构 / 修复测试失败 / 总结最近改动 / 写单元测试）。
  - 底部输入区：输入框占位「输入消息，/ 查看命令」、灰色禁用「发送」按钮、思考强度分段控件（关闭 / 低 / 中✓ / 高 / 最高）、底部提示「Enter 发送  Shift+Enter 换行  / 打开命令面板」。
  - 右侧检查器：标题文字为「折叠或展开检查器」（见问题 5），页签「子代理 / 待办 / 用量」，内容「Orchestrator 0 子代理」、「尚未开启多智能体模式」、「用 /orchestrator <愿望> 开始」以及 `default` 徽章。

### 03a-chat-draft-light.png — 真实键入中文草稿
- 输入框获得焦点（青色 focus 环，光标在占位符前），文字「你好，介绍一下你自己」完整显示；「发送」按钮由灰色禁用变为青色可用。 
- 观察：输入框内字体大小与占位符一致；发送按钮即时启用，无延迟。

### 03-chat-reply-light.png — mock 回复后
- 顶部右侧显示用户消息行：「Dec 28, 2026 21:11  用户消息」+ 复制图标，下方右对齐圆角用户气泡「你好，介绍一下你自己」。
- 下方助手消息：「助手消息」标签 + 复制图标，正文两行（括号说明 + 第二段），行内代码 `1t doctor` 与 `~/.1t-code/settings.json` 以浅灰底圆角代码块渲染；整段文字未被截断（在 667 逻辑 px 主列内自动折行 3 行）。
- 侧栏：「用量」行右侧多出 `60 · $0.0000`；会话条目仍为 `20261228 / 刚刚 · mock-1`。
- 输入框回到空占位符状态，「发送」按钮恢复禁用。

### 04-settings.png / 04a-ctrl-comma-probe.png / 04b-back-to-chat.png — 设置页
- `04-settings.png`（点击侧栏进入）：顶部固定栏「← 设置」；表单卡片依次为「主题」（跟随系统 / 浅色✓ / 深色）、「语言」（跟随系统✓ / 中文 / English）、「提供方」(mock)、「模型名」(mock-1)、空「Base URL」、「API Key 环境变量名」、「权限模式」（default · 每次确认✓ / acceptEdits · 自动接受编辑 / auto · 低风险自动通过 / plan · 只读规划 / bypassPermissions · 全部放行）+ 说明「只读工具自动放行；写入、命令、联网与子代理都需确认」；底部固定操作栏，「放弃更改」禁用、「保存更改」主按钮。卡片圆角、内边距与文字对齐一致，无截断。
- `04a-ctrl-comma-probe.png`：与 02 相同的对话空态（`Ctrl+,` 未生效的证据）。
- `04b-back-to-chat.png`：点击返回箭头后回到对话页，输入框未聚焦（细灰边框），其余与 02 一致。

### 05-palette.png / 05b-palette-filter.png — 命令面板
- `05-palette.png`：全窗半透明深色遮罩（主界面变暗），中央白色圆角面板宽约 840 物理 px；顶部搜索框（放大镜图标 + 占位「搜索模型」+ 青色 focus 环）；下方命令列表，每项左侧终端图标、主标题 `/help`…`/stats`、副标题中文说明、右侧「内置」标签；首项浅青底高亮。
- `05b-palette-filter.png`：搜索框输入 `model` 后仅剩 `/model 切换模型 [内置]` 一项；面板随内容收缩为短卡片，高亮项浅青底；背景主界面透出空态文案（被遮罩压暗）。
- 观察：见问题 1、2。

### 06a-before-theme-toggle.png / 06-chat-dark.png — 主题切换
- `06a`：浅色对话空态（与 02 相同，单会话）。
- `06-chat-dark.png`：点击侧栏「浅色」行后整窗切换为深色：背景近黑、表面深灰、文字浅灰白、主色青色更亮；「+ 新建会话」按钮变为亮青色实底 + 深色文字；侧栏当前行（主题行，鼠标停留并成为当前模式「深色」）有深色高亮条；「已连接」徽章变为深绿底浅绿字；输入框边框/占位符、思考强度分段控件（选中「中」为青色描边 + 深青底）、建议芯片描边均随主题切换，无残留浅色块。
- 落盘验证：沙箱 `home_dark/settings.json` 写为 `{"provider":"mock","model":"mock-1","theme":"dark"}`（格式化输出，含两个空格缩进）。

## 4. 观察到的 UI / 交互问题（1–8）

1. **命令面板占位文案错用**（`05-palette.png`）：搜索框 placeholder 显示「搜索模型」，而面板实际混合列出内置斜杠命令、自定义命令、会话、模型；源码 `gui/lib/src/ui/features/shell/command_palette.dart:330` 复用 `tr('gui.dialog.model.search')`（模型选择弹窗的 key），语义不准确。
2. **命令面板默认列表被裁切**（`05-palette.png`）：面板默认高度下最后一个可见条目 `/stats` 只露出上半行（底部硬截断，无渐隐/滚动条提示）；`/orchestrator` 等后续条目需滚动才可见，用户可能误以为列表到此为止。
3. **全局快捷键依赖焦点**：启动后没有任何控件聚焦时 `Ctrl+K`、`Ctrl+,` 均无响应；`Ctrl+K` 需先点击输入框（或其它可聚焦控件）后才触发。`Ctrl+,` 在自动化中多次尝试仅 1 次成功，绝大多数失败。建议在 Shell 根 `FocusScope` 上 autofocus 或改用 `Shortcuts`+`Focus(autofocus)` 确保窗口激活即可用全局快捷键。
4. **设置页初始滚动位置不一致**：唯一一次通过 `Ctrl+,` 成功打开设置页时（探索运行），页面停在表单中段（顶部卡片被 header 裁掉一半，可见「最大轮数」「自动压缩上下文」等），而经侧栏点击打开时正常停在顶部「主题」卡片。疑似服务端/焦点滚动或共享 `ScrollController` 初始偏移问题，需在改版中确认。
5. **检查器标题文案奇怪**（`02`/`03`/`06`）：右侧面板顶部标题直接显示「折叠或展开检查器」——这是顶栏开关按钮的 tooltip 文案；作为面板标题不像名词（如「检查器」/「详情」），疑似复用了 `gui.shell.inspector.toggle` key。
6. **助手消息缺少容器**（`03-chat-reply-light.png`）：用户消息有右对齐气泡背景，助手回复直接以裸文本铺在对话区浅灰底上，无卡片/气泡或分隔，长回复时与背景对比和归属感弱；另外「助手消息」标签与正文间距紧凑，正文行内代码块 `1t doctor` 与普通文本基线有轻微跳变（可接受）。
7. **会话标题不随内容更新**（`03`/`04`）：发送消息后侧栏会话标题仍为日期 `20261228`、副标题「刚刚 · mock-1」；同一沙箱多次启动会累积多条同名 `20261228` 会话（探索运行中曾出现 2 条完全相同条目，难以区分）。
8. **用量摘要无标签且易误解**（`03`）：发送一条 mock 消息后侧栏「用量」行右侧出现 `60 · $0.0000`，数字紧贴行尾、没有单位/说明（应为 60 tokens），`$0.0000` 因 mock 模型无定价恒为 0，容易让用户误以为计费异常。

补充小问题（可选）：底部提示「/ 打开命令面板」与实际 `/` 打开的是输入框内斜杠面板、`Ctrl+K` 才是全局命令面板，文案易混淆（`02`）；顶部栏副标题区 `mock-1 / default · 每次确认 / 中` 三枚徽章紧贴右侧，与左侧标题间留白较大但在窄屏会挤占标题宽度（未测 medium/compact）；窗口客户区实际约 1265×823 逻辑像素而非 1280×860，三档断点判断仍走 expanded。

## 5. mock 对话行为记录（根包 `lib/src/providers/mock.dart`）

- `settings.json` 指定 `provider: "mock", model: "mock-1"` 时，`Settings.providerConfig` 回退为 `ProviderConfig(type: 'mock', defaultModel: 'mock-1')`，`createProvider` 在无注入脚本时使用 `EchoMockProvider`（无需 API Key，不触发引导）。
- `EchoMockProvider.stream(request)`：
  - 取最后一条 `Role.user` 消息的 `plainText.trim()`；
  - 固定回复模板：`（Mock 演示模式，未接入真实模型）收到：<用户文本>\n配置真实 provider 后可正常使用工具与多轮任务；运行 1t doctor 查看当前配置，编辑 ~/.1t-code/settings.json 或在无配置时重新启动进入配置向导。`；
  - 按 30 字符切块 `yield TextDelta`，**无任何延时/await**（`async*` 同步连发），随后 `UsageEvent(inputTokens: 20, outputTokens: 40)`、`DoneEvent('end_turn')`；
  - 不含 thinking、toolCalls 或错误事件。
- 真实桌面表现：Enter 提交后用户气泡与助手回复在同一帧附近全部出现（无打字机过程），3.5s 等待充足；助手完整回复 2 行渲染完成；用量统计显示 `60 · $0.0000`（20+40 tokens，mock 无定价）；会话已持久化到沙箱 `home_light/session/`，但侧栏标题保持 `20261228`；无错误横幅/权限弹窗/诊断报错。

## 6. 未覆盖场景

- 引导页后续两步（模型与端点、API Key）与「跳过」/「下一步」的真实点击及落盘流程。
- 设置页的编辑保存、表单校验错误、主题/语言即时切换中的「跟随系统 / 中文 / English」切换、放弃更改与恢复默认。
- 命令面板用键盘 ↑↓/Enter 实际执行 `/model`、`/orchestrator` 等命令，仅验证了打开与过滤；未验证自定义命令、会话跳转、模型分组。
- 模型选择弹窗、权限确认弹窗、提问弹窗、会话抽屉（Ctrl+B）、检查器页签切换、/resume 恢复历史会话、/new 新建会话确认弹窗、停止运行（Ctrl+.）。
- Orchestrator 多代理模式（`/orchestrator` 启动、子代理卡片、切换、统计面板）。
- 真实 provider 网络流式响应、工具调用、长文本滚动、代码块复制、Markdown 表格/列表；本次仅有 mock 即时回复。
- 窄屏/中屏布局（compact <600、medium 600–1199）：窗口固定桌面尺寸，未做窗口缩放自动化。
- 真实中文输入法组合输入（自动化用 Unicode 直注绕过 IME；探索中 `SendKeys` 曾弹出系统 IME 候选条，但未做组词上屏验证）。
- 英文界面、高对比度主题、键盘 Tab 焦点走查、屏幕阅读器。
- 多显示器 / 非 150% DPI / 窗口最大化与最小化后截图。

## 7. 复现产物清单

```
gui/tool/screenshots/capture.ps1
gui/docs/screenshots/before/real/01-onboarding.png
gui/docs/screenshots/before/real/02-chat-empty-light.png
gui/docs/screenshots/before/real/03a-chat-draft-light.png
gui/docs/screenshots/before/real/03-chat-reply-light.png
gui/docs/screenshots/before/real/04a-ctrl-comma-probe.png
gui/docs/screenshots/before/real/04-settings.png
gui/docs/screenshots/before/real/04b-back-to-chat.png
gui/docs/screenshots/before/real/05-palette.png
gui/docs/screenshots/before/real/05b-palette-filter.png
gui/docs/screenshots/before/real/06a-before-theme-toggle.png
gui/docs/screenshots/before/real/06-chat-dark.png
gui/docs/screenshots/before/real/capture-log.txt
gui/docs/test-parts/real-automation.md
```
