# GUI 可访问性与键盘操作功能测试报告

测试目录：`gui/test/functional_a11y/`（纯 widget 测试，基于 `FakeEngineGateway` 与 `pumpApp`，不依赖真实窗口管理器/引擎 I/O）。
测试日期：2026-12-28。Flutter 3.50（`package:material_ui`），基线 WCAG 2.2 AA，设计依据：`docs/design/a11y-i18n.md`、`docs/design/shell.md` §3、`docs/design/dialogs.md`。

## 1. 验收结果

| 命令 | 结果 |
| --- | --- |
| `flutter analyze test/functional_a11y` | 0 issues |
| `flutter test test/functional_a11y` | 43 passed / 0 failed |
| `dart format --set-exit-if-changed test/functional_a11y` | 通过 |

文件分布：

| 文件 | 用例数 | 覆盖 |
| --- | --- | --- |
| `harness.dart` | — | 共用夹具：`pumpShell`（AppShell + FakeEngineGateway）、`pumpStandalone`、`pressCtrl`、`pressTab`、焦点描述、短文案翻译器 |
| `keyboard_flow_test.dart` | 15 | 发送/换行、Esc、全局快捷键、三档布局、Skip 链接、Tab 顺序、已知缺陷记录 |
| `dialog_focus_test.dart` | 9 | ConfirmDialog / PermissionDialog / QuestionDialog / ModelPickerDialog 焦点约束与归还 |
| `semantics_test.dart` | 9 | 发送/停止、会话项、模型徽章、权限按钮/风险、提问选项、ToolCard 组件、已知缺陷记录 |
| `scaling_motion_test.dart` | 4 | 200% 缩放 + 960×640（主界面/设置页/四类对话框，亮暗）、disableAnimations 稳定性 |
| `contrast_test.dart` | 6 | Orchestrator 面板 / 模型选择器 / 命令面板 × 亮暗主题，`textContrastGuideline` + `labeledTapTargetGuideline` |

> 说明：测试使用「短文案翻译器」（未覆盖 key 取末段，如 `gui.composer.send` → `send`），模拟真实本地化长度，避免恒等 key 造成的假性溢出。语义测试中带「已知缺陷」的用例记录当前实际行为并指向下方缺陷清单，使整套用例保持可回归的绿灯。

## 2. 检查项矩阵

### 2.1 键盘主流程（需求 1）

| # | 检查项 | 结果 | 证据 |
| --- | --- | --- | --- |
| 1 | Enter 发送消息并清空输入 | 通过 | `keyboard_flow_test.dart`「Enter 发送消息」 |
| 2 | Shift+Enter 插入换行且不发送 | 通过 | 「Shift+Enter 插入换行且不发送」 |
| 3 | Esc 关闭斜杠面板并保留草稿 | 通过 | 「Esc 关闭斜杠面板且保留草稿」 |
| 4 | Esc 关闭确认对话框（不触发确认） | 通过 | 「Esc 关闭确认对话框」 |
| 5 | Ctrl+K 打开命令面板、Esc 关闭 | 通过（需先有焦点） | 「Ctrl+K 打开命令面板、Esc 关闭」 |
| 6 | Ctrl+B 折叠/展开侧栏（expanded） | 通过（需先有焦点） | 「Ctrl+B 折叠/展开侧栏…」 |
| 7 | Ctrl+Shift+B 折叠/展开 inspector（expanded） | 通过（需先有焦点） | 同上 |
| 8 | compact/medium 下 Ctrl+B / Ctrl+Shift+B 打开抽屉 | 通过 | compact/medium 快捷用途例 |
| 9 | Skip to main content 为首个可聚焦元素 | 通过 | 「…是首个可聚焦元素」 |
| 10 | Skip to main content 可激活（Enter / Space） | 通过 | Enter 用例 + Space 用例；激活后焦点到 `main-content` |
| 11 | Skip to main content 带 button 语义 | **失败**（缺陷 D-09） | 只有 tap/focus，无 `isButton` |
| 12 | Tab 焦点顺序与视觉/设计顺序一致 | **失败**（缺陷 D-04、D-05） | 见 §3 实际顺序 |
| 13 | 启动后未聚焦任何控件时全局快捷键可用 | **失败**（缺陷 D-03） | 需先按一次 Tab/点击 |
| 14 | 抽屉（会话/检查器）打开后焦点移入、Tab 不逃逸、Esc 关闭 | **失败**（缺陷 D-02） | compact/medium 已知缺陷用例 |

### 2.2 对话框焦点约束（需求 2）

| 对话框 | 打开后焦点在对话框内 | 初始焦点 | Tab/Shift+Tab 循环不逃逸 | Esc 关闭 | 关闭后焦点回触发/前一元素 |
| --- | --- | --- | --- | --- | --- |
| ConfirmDialog（停止确认） | 通过 | 取消按钮（`isEnabled`、动词确认） | 通过（取消 ⇄ 确认） | 通过（不取消运行） | 通过（回到 `stop-btn`） |
| PermissionDialog（中风险） | 通过 | 允许一次 | 通过（拒绝 → 始终允许 → 允许一次） | 通过（视为拒绝） | 通过（有前置焦点时回 composer） |
| PermissionDialog（高风险） | 通过 | 拒绝；数字键 1 允许一次 | 通过 | 通过 | 通过 |
| QuestionDialog | 通过 | 首个选项 Alpha | 通过（Alpha → Beta → 其他 → 取消） | 通过（答案 null） | 通过（有前置焦点时回 composer） |
| ModelPickerDialog | 通过 | 搜索框 `model-search` | 通过（搜索 → 选项 → 取消 → 使用） | 通过 | 通过（回到 `badge-model`） |
| 所有 dialog | — | — | — | — | **失败**：无前置焦点时 Permission/Question 关闭后落回根 `_ModalScopeState` 而非 composer（缺陷 D-06） |

补充：
- QuestionDialog 中 Enter 被 `_onKey` 吞掉，聚焦选项无法用 Enter 选中（空格可选中），属键盘缺陷 D-07。
- ConfirmDialog 默认焦点在「取消」、PermissionDialog 高风险默认在「拒绝」，符合 `a11y-i18n.md` 第 9 条。
- `showAppDialog`（ConfirmDialog / ModelPickerDialog）归还触发元素正常（键盘激活触发按钮场景）。

### 2.3 语义树抽查（需求 3）

| 控件 | label | button | 状态语义（selected/expanded/enabled） | 非颜色编码 | 结果 |
| --- | --- | --- | --- | --- | --- |
| 发送/停止按钮（`composer-send`） | 通过（`gui.composer.send` / `gui.composer.stop`） | 通过 | 通过（空输入 disabled 无 tap；有文本/运行中 enabled+tap） | 图标+文字 | 通过 |
| 顶部停止按钮（`stop-btn`） | 通过（`gui.shell.stop`） | 通过 | 通过 | 图标+文字 | 通过 |
| 会话列表项 | 通过（标题+模型）但标题重复两次（D-08） | 通过 | **失败**：`isSelected` 落在无 label 的父节点，按钮节点本身无 `isSelected`（D-08） | 勾选图标 + 左侧色条 | 部分通过 |
| 模型徽章（`badge-model`） | 通过（模型名） | 通过 | enabled+tap | 图标+文字 | 通过 |
| 权限操作按钮（允许一次/始终允许/拒绝） | 通过 | 通过 | 通过（enabled+tap） | — | 通过 |
| 权限风险徽章 + 队列 | 通过（图标+文字+语义 label；1/N 队列 label） | 不适用 | — | 图标+文字 | 通过 |
| 提问选项 | 通过 | —（`isInMutuallyExclusiveGroup` + tap） | 通过（空格选中后 `isSelected: true`） | 单选图标 | 通过 |
| 工具卡片 ToolCard（组件级） | 通过但头部 label 重复（D-10） | 通过 | 通过（`hasExpandedState`，展开后 `isExpanded: true`） | 五状态均有图标+文字+label | 组件通过；**ChatView 中不可达**（D-01） |
| Skip to main content | 通过 | **失败**（D-09） | 仅 focusable+tap | — | 部分通过 |

### 2.4 缩放与动效（需求 4）

| 检查项 | 结果 |
| --- | --- |
| `textScaler: 2.0` + 960×640 主界面（空态/消息态，亮/暗）无 RenderFlex overflow | 通过 |
| `textScaler: 2.0` + 960×640 设置页（初始 + 滚动至底部，亮/暗）无 overflow | 通过 |
| `textScaler: 2.0` + 960×640 Confirm/Permission/Question/ModelPicker（亮/暗）无 overflow | 通过 |
| `disableAnimations: true` 下主界面/斜杠面板/命令面板/权限弹窗 `pumpAndSettle` 5s 内完成且帧数 < 200 | 通过 |
| reduce-motion 下斜杠面板条目 `AnimatedContainer.duration == Duration.zero` | 通过 |

### 2.5 对比度与可点标签（需求 5）

| 界面 | 亮主题 textContrast | 亮主题 labeledTapTarget | 暗主题 textContrast | 暗主题 labeledTapTarget |
| --- | --- | --- | --- | --- |
| Orchestrator 面板（working/done/error 子代理，含 inspector） | 通过 | 通过 | 通过 | 通过 |
| 模型选择器（ModelPickerDialog） | 通过 | 通过 | 通过 | 通过 |
| 命令面板（CommandPaletteOverlay） | 通过 | 通过 | 通过 | 通过 |

### 2.6 未覆盖项

- 真实 Windows 窗口管理器/桌面窗口焦点与标题栏快捷键（纯 widget 测试不启动窗口）。
- Narrator 实际播报走查（仅验证语义节点与 `SemanticsService` 相关结构，不验证屏幕阅读器朗读）。
- Windows 高对比主题（`highContrastTheme`）的视觉对比度与边框 2px 截图；现有测试仅在 200% 缩放下默认主题运行。
- 真实中文字体/英文长文案下的 200% 缩放（测试使用短文案翻译器）。
- IME composing 期间 Enter 不发送的行为（`composer_bar.dart` `_isComposing` 分支未覆盖）。
- 鼠标 hover/active 视觉反馈与 Tooltip 悬停可关闭（1.4.13）。
- 拖拽替代路径、真实应用退出确认（`quitConfirm`）。
- 因 D-01，`ToolCard` 无法通过真实 ChatView 端到端覆盖，仅做组件级语义测试。

## 3. Tab 焦点顺序实测记录

环境：expanded 1400×900，空会话（4 个示例提示词 chip），短文案翻译器。每按一次 Tab 取当前主焦点标识：

| 序号 | 焦点标识 | 区域 |
| --- | --- | --- |
| 0 | `skip-to-main` | 跳过导航 |
| 1 | `new-session-btn` | 侧栏 |
| 2 | `session-item-session-1` | 侧栏 |
| 3 | `session-item-session-2` | 侧栏 |
| 4 | `nav-todos` | 侧栏 |
| 5 | `nav-stats` | 侧栏 |
| 6 | `nav-settings` | 侧栏 |
| 7 | `theme-toggle` | 侧栏 |
| 8 | `connection-status` | 侧栏 |
| 9 | `all-sessions-btn` | 侧栏 |
| 10 | `main-content` | 主容器（额外停留点，无焦点环） |
| 11 | `sidebar-toggle` | 顶栏 |
| 12 | `inspector-toggle` | 顶栏 |
| 13 | `badge-model` | 顶栏 |
| 14 | `badge-mode` | 顶栏 |
| 15 | `badge-thinking` | 顶栏 |
| 16 | `ChatView`（transcript 根焦点） | transcript |
| 17 | `inspector-tab-agents` | **inspector**（提前出现） |
| 18 | `inspector-tab-todos` | **inspector** |
| 19 | `inspector-tab-stats` | **inspector** |
| 20–23 | 4 个示例提示词 chip（祖先 key 回退为 `chat-view-focus`） | transcript |
| 24 | `thinking-dropdown` | composer |
| 25 | `composer-input` | composer |
| 26 | 回到 `skip-to-main`（循环） | — |

有消息时（user + assistant）：`skip-to-main` → 侧栏 → `main-content` → 顶栏（含运行中 `stop-btn`）→ `ChatView` → `SelectableRegion` → `user-*` / `assistant-*` 消息内按钮 → inspector 页签插在 transcript 项之间 → `composer-input` → `thinking-dropdown` → 回到 `skip-to-main`。

与 `shell.md` §3 设计顺序「跳过链接 → 侧栏 → 顶栏 → transcript → composer → inspector」的差异：
1. inspector 页签出现在 transcript 内容（chips / 消息项）与 composer 之前（D-04）。
2. `main-content` 容器自身成为无可见焦点环的 Tab 停留点（D-05）。
3. 启动后未聚焦任何控件时，全局快捷键（Ctrl+K/B/Shift+B）无响应（D-03）。

## 4. 发现的缺陷列表

> 以下缺陷均未修改 `lib/` 源码，仅在本测试目录以「已知缺陷」用例锁定当前行为，供后续修复与回归。

| 编号 | 级别 | 位置 | 复现步骤 | 期望 | 实际 |
| --- | --- | --- | --- | --- | --- |
| D-01 | P0 | `lib/src/ui/features/chat/message_tile.dart:318-326`；`lib/src/ui/features/chat/chat_view.dart:183-194` | 在 AppShell 注入 `turn_started` → `tool_call` → `tool_result` 事件并等待渲染 | transcript 渲染 `ToolCard`，展示工具名/摘要/状态徽标/可展开输出 | `ToolItem` 进入 `MessageTile._content` 后落入兜底 `SizedBox.shrink`，ChatView 中找不到任何 `ToolCard`，工具调用完全不可见 |
| D-02 | P1 | `lib/src/ui/features/shell/shell_overlays.dart:92-110` | compact/medium 宽度先 Tab 聚焦任意控件，按 Ctrl+B（或 Ctrl+Shift+B）打开抽屉；观察焦点、按 Tab、按 Esc | 焦点移入抽屉并在抽屉内循环（Tab 不逃逸），Esc 关闭抽屉 | 焦点留在背景（如 `skip-to-main`/`sidebar-toggle`），Tab 继续遍历背景控件，Esc 不关闭抽屉（`Focus(autofocus:true)` 位于 `CallbackShortcuts` 外层，且已有焦点时 autofocus 不生效；无 closedLoop 约束） |
| D-03 | P1 | `lib/src/ui/features/shell/app_shell.dart:337-382` | 启动进入 AppShell 后不点击/不按 Tab，直接按 Ctrl+K（或 Ctrl+B、Ctrl+Shift+B） | 全局快捷键立即响应打开命令面板/折叠面板 | 无响应；必须先让某个控件获得焦点（如按一次 Tab）后快捷键才生效 |
| D-04 | P2 | `lib/src/ui/features/shell/app_shell.dart:295-314`（未使用 `OrderedTraversalPolicy`/`FocusTraversalOrder`） | expanded 档空会话从 `skip-to-main` 连续按 Tab | 顺序符合 shell.md §3：侧栏 → 顶栏 → transcript → composer → inspector | inspector 三个页签出现在 transcript 内容之前，且早于 `composer-input`（见 §3 序号 17-25） |
| D-05 | P2 | `lib/src/ui/features/shell/app_shell.dart:204-206` | expanded 档按 Tab 至侧栏最后一项后再按一次 Tab | 焦点直接进入顶栏第一个控件 | 焦点停在 `main-content` 容器（可聚焦但无可见焦点环、无交互），多出一站 |
| D-06 | P2 | `lib/src/ui/features/shell/app_shell_actions.dart:265-288` | 启动后不聚焦任何控件，注入 `permission_requested`，按 Esc 关闭；再通过 `askUser` 打开 QuestionDialog 后按 Esc | 弹窗关闭后焦点回退到 composer（无触发元素时的兜底） | 焦点落回根 `_ModalScopeState` FocusScope，不在 composer；若有前置焦点则由焦点历史自动回退 |
| D-07 | P1 | `lib/src/ui/features/dialogs/question_dialog.dart:209-227` | 打开 QuestionDialog，初始焦点在首个选项，按 Enter | 选中该选项（或提交可用选项） | `_onKey` 无条件拦截 Enter 并返回 handled，`_value` 为空时 `_submit()` 空操作，选项未被选中、弹窗也不提交；只能改用空格选中 |
| D-08 | P2 | `lib/src/ui/features/sessions/session_drawer.dart:79-88`；`lib/src/ui/shared/focus_ring.dart:80-102` | 读取当前会话项 `session-item-session-1` 的语义节点 | 按钮节点同时带 `label`、`isButton`、`isSelected`；label 不重复 | `Semantics(selected:)` 包在 `container:true` 的 `FocusableAction` 外层，`isSelected` 落在无 label 的父节点；按钮节点 label 为「标题\n标题\n时间 · 模型」（标题重复，且未排除子 Text 语义） |
| D-09 | P2 | `lib/src/ui/features/shell/shell_overlays.dart:42-59` | 聚焦 `skip-to-main` 后读取语义节点 | 带 `Semantics(button: true)`（a11y-i18n #7） | 节点只有 `isFocusable` + tap，无 `isButton` 按钮角色（裸 `InkWell` 未声明 semantic button） |
| D-10 | P2 | `lib/src/ui/shared/tool_card.dart:203-211`（`FocusableAction` 语义）与 `lib/src/ui/shared/focus_ring.dart:80-102` | 直接渲染 `ToolCard`，读取头部 `FocusableAction` 语义节点 | label 为 `Bash ls, success` | label 为 `Bash ls, success\nBash ls`（`semanticLabel` 与内部可见文本/Tooltip 重复合并） |
