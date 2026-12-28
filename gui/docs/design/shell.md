# 应用外壳与信息架构（design-shell）

范围：`lib/src/ui/features/shell/{app_shell,sidebar_nav,top_bar,inspector_panel}.dart` 及其数据来源 `lib/src/application/*_controller.dart`。
基线：Material 3 Expressive（`package:material_ui`），全部取值来自 `gui/design/tokens.json`（`AppTokens` 语义令牌），明暗双主题自动适配；禁止硬编码色值/像素。风格：内容优先、克制留白、单一冷青主色 + 中性色阶，无渐变横幅、无等宽卡片模板。

## 1. 窗口尺寸类（R4.1）

| 档位 | 宽度 | 左侧导航 | 主区 | 右侧 inspector | 栅格 |
| --- | --- | --- | --- | --- | --- |
| compact | `< 600`（断点 `breakpoint-sm`） | 底部 `NavigationBar` 3 项：会话 / 对话 / 检查器；会话列表为全屏抽屉（`SessionDrawer`），顶部栏保留汉堡按钮 | 全宽；transcript 单列，正文最大行宽 `72ch` | 隐藏；内容并入底部导航「检查器」页（Tab 切换子代理/待办/用量） | 4 列，边距 `space-4` |
| medium | `600–1199` | 左侧 `NavigationRail` 72px（图标+短标签：品牌、新建、会话、待办、设置、主题），点「会话」滑出 260px 覆盖式抽屉 | 剩余全宽；左右 padding `space-6` | 默认收起；顶部栏按钮打开为覆盖式抽屉 320px | 8 列，槽 `space-4` |
| expanded | `≥ 1200`（断点 `breakpoint-lg`） | 常驻侧栏 `clamp(260, 22vw, 280)` | `flex-1`，最小 560px；transcript 居中限宽 `72ch` | 常驻 `clamp(300, 26vw, 340)`，可折叠（Ctrl+Shift+B 或顶部栏按钮）；收起后按钮带未读子代理数点标 | 12 列，槽 `space-4`，外距 `space-6` |

判定只用 `LayoutBuilder` 的 `constraints.maxWidth` 与断点令牌，禁止按设备型号/平台判档。窗口高度一律 `double.infinity` 撑满；主区为唯一纵向滚动容器之一，外壳本身不滚动。

## 2. 布局线框图（expanded）

```
┌──────────────┬───────────────────────────────────────────┬──────────────────┐
│ SidebarNav   │ TopBar                                    │ InspectorPanel   │
│ 260–280      │ [☰][标题 24ch 截断] 模型● 权限● 思考● 子代理N  │ [子代理|待办|用量]│
│ ──────────── │───────────────────────────────────────────│──────────────────│
│ 1t-code 品牌 │                                           │ Orchestrator     │
│ [+ 新建会话]  │            ChatView (transcript)          │  主会话卡片       │
│ 会话 ▸       │            max 72ch 居中                    │  子代理卡片 ×N    │
│ 待办 (3/7)   │            空/加载/错误/部分失败态           │  ───────────     │
│ 任务统计     │                                           │  Todos 摘要       │
│ ──────────── │───────────────────────────────────────────│  上下文 ▓▓▓░ 62%  │
│ ⚙ 设置       │ ComposerBar                               │  用量/费用        │
│ ◐ 主题切换    │ [多行输入 1–8 行][Thinking][发送/停止]      │                  │
│ ● 连接状态    │                                           │                  │
└──────────────┴───────────────────────────────────────────┴──────────────────┘
```

**SidebarNav**（`SidebarNav`，宽版为纵列、rail 版仅图标+短标签、compact 为底部栏）
- 品牌：文字字标「1t-code」+ 当前工作目录短路径（tooltip 显示全路径）。
- 主操作：`AppButton.primary`「新建会话」(Ctrl+N)，整行宽。
- 会话列表入口：当前会话标题 + 最近 5 条置顶，底部「全部会话…」打开 `SessionDrawer`；运行中显示 spinner 点。
- 待办：`3/7` 摘要，点击切换 inspector 到「待办」Tab。
- 统计：本次会话 token/费用一行（`space-3` 弱化文本，tooltip 展开）。
- 底部固定区：设置、主题切换（跟随系统/亮/暗 循环，图标+文字 tooltip）、连接状态（`● 已连接 / ● 重连中 / ● 未配置`，图标+文字，不仅靠颜色，点击打开诊断信息弹窗）。
- 运行中禁用/弱化切换类入口时给出原因 tooltip，不静默失效。

**TopBar**（`TopBar`）
- 左：侧栏开关（compact 为抽屉按钮）+ 会话标题（最多 1 行，`TextOverflow.ellipsis`，tooltip 全名）+ 运行中 inline 状态（「思考中…/执行工具…」+ 停止按钮，替代 Esc 直接停止）。
- 右：徽章组 `StatusBadge`（均可点开对应选择器）：模型（provider/model 短名）、权限模式（`default/acceptEdits/auto/plan/bypassPermissions` 中文名，高风险模式加 warning 图标）、思考挡位（off…max）。Orchestrator 激活时追加子代理标签行/组（`Agent #1 ● #2 ◐ #3 ✓`，点击或 Ctrl+G 循环选中，medium/compact 下为可横向滚动标签条）。
- 高度 56（`space` 令牌刻度），底部分隔线 `border`。

**主区**：`ChatView`（transcript，虚拟滚动见 `chat.md`）+ `ComposerBar`（见 `composer.md`），之间用 `space-4` 间距，无卡片阴影包裹。

**InspectorPanel**（`InspectorPanel`）
- 顶部 `TabBar`/`SegmentedButton` 三页：**子代理**（`OrchestratorPanel`，见 `orchestrator.md`）、**待办**（`TodosPanel`）、**用量**（`StatsPanel`：上下文占比条、token/费用、压缩次数、会话 ID/路径）。
- 切换只改变可见 Tab，不丢滚动位置（`IndexedStack`）；每个 Tab 自带独立空/加载/错误/部分失败态。
- 状态源：`OrchestratorController`（子代理卡片、选中 id、活动）、`ChatController`（todos、usage、运行状态、连接状态）、`SessionController`、`AppController`（主题、导航、inspector 展开与 Tab）。

## 3. 交互与快捷键

| 快捷键 | 行为 | 冲突处理 |
| --- | --- | --- |
| `Ctrl+K` | 打开命令面板（`CommandPaletteOverlay`）：命令、会话、模型混合搜索 | 输入框聚焦时优先面板；弹层已开则忽略 |
| `Ctrl+B` | 折叠/展开左侧栏（compact 打开会话抽屉） | — |
| `Ctrl+Shift+B` | expanded 折叠/展开 inspector | medium/compact 打开 inspector 抽屉 |
| `Ctrl+N` | 新建会话 | 当前会话有消息或运行中 → 走 §5 确认 |
| `Ctrl+,` | 打开设置页 | — |
| `Ctrl+G` | 循环选中 Orchestrator 子代理 | 无子代理时不响应 |
| `Esc` | 逐层：先关最上层弹层/面板/抽屉；无弹层且运行中 → 只聚焦显示顶部停止按钮（不直接取消） | 停止必须点「停止」(或 Ctrl+.)，避免误杀长任务 |
| `Enter` / `Shift+Enter` | 发送 / 换行（输入法 composing 期间不发送） | 见 `composer.md` |
| `Tab` / `Shift+Tab` | 顺序：跳转链接 → 侧栏 → 顶栏 → transcript → composer → inspector → 弹层 | `FocusTraversalGroup` 按视觉顺序 |

- **跳过到主内容**：`AppShell` 内首个可聚焦元素，`Semantics(button)`「跳到主内容」，回车/点击后将焦点移到 `ChatView` 的 `FocusNode`；默认视觉隐藏，获得焦点时滑出（仅 transform/opacity）。
- **focus-visible**：所有可聚焦控件使用统一 `FocusRing` 装饰（2px 描边，`focusRing` 令牌，与 surface 对比度 ≥ 3:1，亮暗各校准），仅键盘聚焦（`FocusManager.highlightMode == traditional`）显示，鼠标点击不显示。
- 目标尺寸：所有可点区域 ≥ 44×44（图标按钮 48 命中区），列表项高 40/48 两档密度。
- 动态播报：运行状态变化、子代理完成、连接状态变化用 `SemanticsService.announce`（liveRegion）。

## 4. 六状态（外壳级）

| 状态 | 触发 | 表现 |
| --- | --- | --- |
| 加载 | 启动 bootstrap / 会话恢复 / 模型列表 | **300ms 内不显示任何指示**；超时后主区显示布局同构骨架屏（侧栏 3 条占位、顶栏标题条、transcript 3 段气泡+工具卡轮廓、composer 输入框轮廓），用 `opacity` 脉冲 1.2s 呼吸（reduce-motion 时静态），`Semantics(label: '正在加载会话')` |
| 空 | 无会话或新会话无消息 | 欢迎页：标题「开始和 1t-code 对话」、一句说明、主操作「开始对话」(聚焦 composer) + 次操作「选择工作目录」；最近会话 3 条可点；示例提示词 chips（见 `chat.md`） |
| 错误 | 启动/恢复失败、模型不可用 | 内联 `ErrorState`：发生了什么 + 原因（脱敏，无堆栈）+ 怎么做；行动按钮「重试」「打开设置」；保留侧栏与设置入口可用；错误用图标+文字+语义色，不仅靠颜色 |
| 禁用 | 未配置 provider、引导中、运行中切换会话按钮 | 控件 `disabled` 态降低对比但文字仍 ≥ 4.5:1（禁用文本令牌）、附 tooltip/说明「请先完成配置」；不隐藏只读信息 |
| 成功 | 会话保存、模型切换、复制、命令完成 | 轻量 `SnackBar`/状态徽章瞬时更新（200ms 淡入，3s 自动消失，可悬停暂停）；带图标+文字；不承载需要决策的信息 |
| 部分失败 | MCP 某服务连接失败、模型列表部分失败、子代理部分失败 | 顶栏下方可关闭 `Banner`（warning 弱背景）：汇总「2 个 MCP 服务未连接 · 查看详情」；inspector 对应卡片显示各子项成功/失败图标与原因；功能对可用部分照常工作；详情弹窗逐个可「重试」 |

## 5. 破坏性 / 风险操作

全部用统一 `ConfirmDialog`（焦点约束、Esc 取消、确认后焦点回触发元素、默认焦点在取消按钮）：

| 操作 | 触发条件 | 标题 / 说明 | 取消 | 确认（动词短语，danger 变体） |
| --- | --- | --- | --- | --- |
| 放弃并新建 | 当前会话有消息或正在运行 | 「放弃当前会话并新建？」说明：未完成内容不保存；运行中则先结束任务 | 保留当前会话 | **放弃并新建**（运行中：**结束任务并新建**） |
| 切换会话 | 当前会话运行中或输入框有未发送草稿 | 「切换到其他会话？」说明：运行中的任务将结束 / 草稿将保留为草稿 | 留在当前会话 | **结束任务并切换** |
| 结束当前任务 | 点击停止按钮 / Ctrl+. | 「结束当前任务？」说明：已生成的回复会保留，未完成的工具调用将中止 | 继续运行 | **结束当前任务** |
| 退出应用 | 窗口关闭且运行中 | 「仍有任务在运行，退出 1t-code？」 | 返回应用 | **结束任务并退出** |
| 切换权限模式到 bypassPermissions | 顶栏权限徽章 | 「启用绕过权限检查？」说明：工具将不再逐项确认 | 保持当前模式 | **启用绕过权限** |

非破坏性（切换会话且空闲无草稿、切换模型/思考挡位、折叠面板、打开弹层）不弹确认。

## 6. 动效

- 令牌 `duration-fast 150ms / base 200ms / slow 300ms`，缓动 `ease-standard`（面板/抽屉）与 `ease-emphasized`（弹层进入）。
- 只动画 `opacity` 与 `transform`（`FadeTransition` + `SlideTransition`，位移 8–16px）：抽屉/侧栏折叠（`AnimatedSize` 内部用 transform+opacity 的 `SizeTransition` 仅外部宽度变化），徽章切换交叉淡入，骨架脉冲，focus ring 淡入。
- 禁用宽高/top/left 动画，禁止装饰性循环动画（spinner 仅运行中显示）。
- `MediaQuery.disableAnimationsOf(context)` 为真时：时长归零/直接切换，抽屉瞬时显示，骨架静态，自动滚动瞬时跳转。

## 7. 组件映射表

| 区域 | 文件（`lib/src/ui/...`） | 关键 props / 数据源 |
| --- | --- | --- |
| 外壳与尺寸类 | `features/shell/app_shell.dart` `AppShell` | 监听 `AppController`：`themeMode`、`nav`、`sidebarCollapsed`、`inspectorCollapsed`、`inspectorTab`、`breakpoint`（由 LayoutBuilder 计算，枚举 `compact/medium/expanded`）；持有跳转按钮与全局 `Shortcuts`/`Actions` |
| 左侧栏 | `features/shell/sidebar_nav.dart` `SidebarNav` | `mode: expanded/rail/bar`、`sessions`（`SessionController.items` 取前 5）、`activeSessionId`、`isRunning`、`todoProgress`、`sessionStats`、`connection: connecting/connected/unconfigured`、`themeMode`；回调 `onNewSession`、`onOpenSessions`、`onOpenTodos`、`onOpenSettings`、`onCycleTheme`、`onOpenDiagnostics` |
| 顶部栏 | `features/shell/top_bar.dart` `TopBar` | `title`、`modelLabel`、`permissionMode`、`thinkingLevel`、`runState: idle/thinking/tool/running`、`agents: List<AgentChip>`（来自 `OrchestratorController`：`id/number/status`）、`selectedAgentId`；回调 `onToggleSidebar`、`onToggleInspector`、`onStop`、`onSelectModel`、`onSelectMode`、`onSelectThinking`、`onSelectAgent` |
| 右侧检查器 | `features/shell/inspector_panel.dart` `InspectorPanel` | `tab`、`agents`（`OrchestratorController` 视图模型列表）、`todos`（`ChatController.todos`）、`usage`（`ChatController.usage`：tokens/cost/contextPercent/compactions/sessionId/path）、`partialFailures`；内嵌 `OrchestratorPanel`/`TodosPanel`/`StatsPanel`；回调 `onTabChanged`、`onSelectAgent`、`onRetryService`、`onDismissBanner` |
| 抽屉（会话/检查器） | `features/sessions/session_drawer.dart` + 共享 `shared/` 抽屉容器 | medium/compact 复用同一 `SidebarNav`/`InspectorPanel` 内容，外包 `Drawer` 语义与焦点约束 |
| 确认对话框 | `features/dialogs/` `ConfirmDialog`（见 `dialogs.md`） | `title`、`message`、`confirmLabel`、`cancelLabel`、`tone: danger/primary`、`onConfirm` |
| 连接/部分失败横幅 | `ui/shared/` `StatusBanner`、`StateViews` | `tone: warning/error/info`、`icon`、`message`、`actionLabel`、`onAction`、`onDismiss` |
| 通用基元 | `ui/shared/` `AppButton`、`StatusBadge`、`SurfaceCard`、`StateViews` | 语义属性 `variant/size/tone/loading/disabled`，见 `a11y-i18n.md` 状态矩阵 |

**文案 key 约定**（由 `design-a11y` 登记到根包 `lib/src/i18n/i18n.dart`，zh/en 成对）：`gui.shell.brand`、`gui.shell.newSession`、`gui.shell.sessions`、`gui.shell.allSessions`、`gui.shell.todos`、`gui.shell.stats`、`gui.shell.settings`、`gui.shell.theme.*`、`gui.shell.connection.*`、`gui.shell.skipToMain`、`gui.shell.stop`、`gui.shell.sidebar.toggle`、`gui.shell.inspector.toggle`、`gui.shell.inspector.tabs.*`、`gui.shell.empty.*`、`gui.shell.loading.*`、`gui.shell.partialFailures.*`、`gui.confirm.newSession.*`、`gui.confirm.switchSession.*`、`gui.confirm.stopRun.*`、`gui.confirm.quitRunning.*`、`gui.confirm.bypassPermissions.*`。按钮一律动词短语，错误文案含「发生了什么 + 原因 + 下一步」，禁止堆栈/内部代号。
