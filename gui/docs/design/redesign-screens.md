# 界面改版逐屏详细规格（Studio Ink · 墨蓝工作室）

- 作者：redesign-spec-screens（只写本文件，不改代码）；日期：2026-12-28
- 依据：`docs/screenshots/before/real/*.png`（02/03/04/05/06/01 与 03a/04a/04b/05b/06a）、`docs/screenshots/before/golden/*.png`（permission_dialog_light / orchestrator_panel_light / model_picker_light 等）、`docs/test-parts/real-automation.md` §4 问题 1–8、`docs/design/{shell,chat,composer,dialogs,orchestrator,architecture}.md`、冻结文件树 `architecture.md §4`、以及现有实现 `gui/lib/src/ui/**`。
- 角色：供实现 worker 直接照做；与 `redesign-v2.md`（令牌/原则）、`tokens.md` v2（色值/对比度）配套。**本文件中的布局/尺寸/交互优先于旧设计稿**（旧 `shell.md` 等仅保留数据流、Key、六状态与可访问性契约）。
- 视觉方向：Studio Ink——内容优先、克制的开发者工具美学（Linear / Zed / Raycast）。轻标题（w600/700 而非满屏粗黑）、清晰层级、大量留白但有结构；禁止紫蓝渐变、禁止 2019 模板感、禁止纯黑 `#000`。

## 0. 通用约定（实现前必读）

### 0.1 令牌引用（颜色 / 圆角 / 字阶 / 阴影 / 字体）

所有组件**只读令牌**，禁止字面量色值与散落魔法数。令牌命名以 `redesign-design` 的 `tokens.json` v2 与 `impl-theme` 的 `AppTokens` 为准；下表左列为本文写作名，右列为 v2 未落地时的回退映射（实现时若字段已存在直接使用，不存在则按回退并在 `app_tokens.dart` 增补同名 getter）。

| 本文写作名 | 语义 | 亮色参考 | 深色参考 | 旧字段回退 |
| --- | --- | --- | --- | --- |
| `t.canvas` | 主区/页面底 | `#f4f6f9` | `#0a0e13` | `t.bg` |
| `t.sidebar` | 侧栏底 | `#eef2f6` | `#0d1219` | `t.bg` |
| `t.sidebarText` / `t.sidebarTextMuted` / `t.sidebarActive` | 侧栏前景/弱文本/选中底 | `#0f172a` / `#5b6779` / `#e0f4fa` | `#e7eef7` / `#9fb0c4` / `#093240` | `t.text` / `t.textMuted` / `t.primarySubtle` |
| `t.surface` / `t.surfaceRaised` | 卡片 / 浮层 | `#ffffff` / `#ffffff` | `#121922` / `#18212c` | 同名 |
| `t.overlayHover` / `t.overlayActive` | 行悬停 / 按下底色 | 蓝灰 6% / 10% | 白 6% / 10% | `t.surfaceHover` / `t.surfaceActive` |
| `t.selection` | 文本选区 | primary 18% | primary 28% | `t.primarySubtle` |
| `t.border` / `t.borderSubtle` | 控件边框 / 装饰细线 | `#dfe5ee` / `#ebeff5` | `#263242` / `#1c2634` | 同名 |
| `t.text` / `t.textMuted` / `t.textDisabled` | 正文 / 弱文本 / 禁用 | `#0f172a` / `#5b6779` / `#94a3b8` | `#e7eef7` / `#9fb0c4` / `#64748b` | 同名 |
| `t.primary` / `…hover` / `…active` / `…on` / `…subtle` | 主色 | `#0891b2` / `#0e7490` / `#155e75` / `#ffffff` / `#e0f4fa` | `#22d3ee` / `#67e8f9` / `#06b6d4` / `#04222b` / `#093240` | 同名（除 `on` 外） |
| `t.success*` `t.warning*` `t.danger*` `t.info*` | 状态成组（实体/`…Subtle`/`…Text`/`…On`） | success `#16a34a` warning `#d97706` danger `#dc2626` info `#2563eb` | 相应提亮 | 同名 |
| `t.chatUserBubble` / `t.chatUserText` | 用户气泡底/字 | `#e0f4fa` / `#0f172a` | `#093240` / `#e7eef7` | `t.primarySubtle` / `t.text` |
| `t.chatAssistantSurface` | 助手正文底（透明即 canvas） | 透明 | 透明 | 不设底 |
| `t.codeBackground` / `t.codeBorder` | 代码块底/边 | `#f1f5f9` / `#e2e8f0` | `#0d141c` / `#1c2634` | `t.surfaceRaised` / `t.borderSubtle` |
| `t.heroSurface` | 引导页/空态 hero 淡底 | `#e0f4fa` | `#132a36` | `t.primarySubtle` |
| `t.stepInactive` | 未完成步骤/占位 | `#cbd5e1` | `#334155` | `t.borderSubtle` |
| `t.focusRing` / `t.overlay` | 焦点环 / 模态遮罩 | 按 v2 | 按 v2 | 同名 |
| `t.shadowSm` / `t.shadowMd` / `t.shadowLg` | 轻/中/大阴影（高对比主题返回 null） | v2 | v2 | 同名 |

几何与字阶（在 `ui/theme/` 集中提供，组件引用语义名；若 `AppTokens` 只暴露基础圆角 8/14/20/full，则在 `component.*` 层补下列别名）：
- 圆角：`rControl=10`（按钮/输入/列表项/药丸）、`rTool=12`（工具卡/思考块/代码块/主按钮）、`rCard=14`（卡片/建议卡/对话框内卡片）、`rSurface=16`（设置卡片/用户气泡顶角）、`rComposer=18`、`rDialog=20`、`rSm=8`、`rFull=9999`；用户气泡四角 `16/16/16/4`。
- 字阶：`display` 30/38 w700 ls-0.4；`title` 20/28 w600（视觉 650，可用 `FontWeight.lerp(w600,w700,.5)`）；`section` 15/22 w600；`body` 14/22 w400；`bodyStrong` 14/22 w600；`meta` 12/17 w500；`code` 13/20 mono；小按钮标签 13/20 w500。
- 字体：sans = `'Segoe UI Variable Display'`，fallback `['Segoe UI','Microsoft YaHei UI','PingFang SC']`；mono = `'Cascadia Code'`，fallback `['Consolas','Microsoft YaHei UI']`。**替换全部 `fontFamily: 'monospace'` 与 `_mono='monospace'`**（`tool_card.dart`、`code_block.dart`、`markdown_view.dart`、`slash_palette.dart`、`command_palette.dart`、`permission_dialog.dart`、`onboarding*`、`_agent_card.dart`、`_stats_view.dart`、`_resume_parts.dart`）。

### 0.2 全局实现规则

1. **保留现有 Key**（测试与自动化依赖）：`new-session-btn`、`all-sessions-btn`、`nav-todos`、`nav-stats`、`nav-settings`、`theme-toggle`、`connection-status`、`sidebar-brand`、`session-item-<id>`、`top-bar-title`、`top-bar-run-state`、`badge-model`、`badge-mode`、`badge-thinking`、`stop-btn`、`inspector-toggle`、`inspector-close`、`inspector-tab-*`、`chat-list`、`chat-jump-to-latest`、`chat-error-retry`、`composer-input`、`composer-send`、`slash-palette`、`thinking-menu`、`command-palette`、`command-palette-input`、`palette-item-*`、`permission-*`、`model-*`、`resume-*`、`settings-*`、`onboarding-*`、`orch-*` 等；新增元素用本文给出的新 Key。golden/widget 测试随样式更新（如不再有 `thinking-segmented`）。
2. **数据流/控制器/事件语义零改动**；只改 `ui/**` 与 `ui/theme/**`；不新增依赖；不新增文件（除主题/测试需要的 helper 外，保持冻结文件树）。
3. 可访问性不降级：颜色不单独承载状态（图标+文字+色）；焦点环统一 `FocusRing` 2px `t.focusRing`（鼠标点击不显示）；可点目标视觉 ≥36px、命中区 ≥44px；`MediaQuery.disableAnimationsOf(context)` 为真时过渡时长归零；200% 文本缩放不溢出（不用固定高度装文本）；弹层保持 `Semantics(scopesRoute/namesRoute)` 与 `FocusTraversalGroup`。
4. 动效只用 `AnimatedContainer/AnimatedOpacity/AnimatedSlide/AnimatedScale`，150ms `easeStandard`；禁止装饰性循环动画（仅运行中 spinner / 骨架脉冲）。
5. 所有新文案走 `gui.*` key（§10），zh/en 成对，不得硬编码中文。
6. 截图/自动化验收以 §11 为准；改版后需重新生成 `before` 对照截图（由 shot 类 worker 执行）。

### 0.3 P0 改造项总览（共 23 项）

| 编号 | 改造 | 主要文件 |
| --- | --- | --- |
| P0-01 | 外壳根 `Focus(autofocus)` 修复启动无焦点导致 Ctrl+K/Ctrl+, 失效 | `shell/app_shell.dart` |
| P0-02 | 顶栏去重：expanded 删汉堡与重复标题，56px，标题+副标题，右侧紧凑药丸 | `shell/top_bar.dart`、`shell/app_shell.dart` |
| P0-03 | 会话标题：首条用户消息派生 + 发送后刷新列表 + 「新对话」回退，侧栏/顶栏同步 | `shell/app_shell.dart`、`sessions/session_drawer.dart`、`application/*`（仅调用 refresh） |
| P0-04 | 侧栏 272px 重构：品牌行/新建/搜索/最近会话新行/底部入口/三态主题/圆点连接 | `shell/sidebar_nav.dart`、`sidebar_common.dart`、`sidebar_rail.dart`、`sidebar_bar.dart`、`sessions/session_drawer.dart` |
| P0-05 | 检查器 320px：标题「工作台」+ 折叠按钮（修 bug）、segmented pill、空态代码药丸 | `shell/inspector_panel.dart`、`orchestrator/orchestrator_panel.dart` |
| P0-06 | 对话区：820 列宽、用户气泡、助手头像+无框正文、hero 空态 + 2×2 示例卡 | `chat/chat_view.dart`、`chat/message_tile.dart` |
| P0-07 | 路由 `ToolItem → ToolCard`（当前工具调用不可见） | `chat/chat_view.dart` |
| P0-08 | 思考块/工具卡/代码块统一 r12 raised + 细边 + `codeBackground` + mono 字体 | `chat/thinking_panel.dart`、`shared/tool_card.dart`、`shared/code_block.dart`、`shared/markdown_view.dart` |
| P0-09 | 输入区改底部悬浮卡片（r18/工具栏/36 圆按钮/提示文案修复） | `composer/composer_bar.dart`、`composer/_composer_views.dart` |
| P0-10 | 斜杠面板浮层 + `itemExtent 44` + 最多 8 项 + 滚动条（修 /stats 半行裁切） | `composer/slash_palette.dart`、`composer/composer_bar.dart` |
| P0-11 | ThinkingSelector 改「思考：中」药丸 + 菜单（移除 5 格常驻分段） | `composer/thinking_selector.dart` |
| P0-12 | AppDialog 统一 raised/r20/shadowLg/头部图标/底部右对齐按钮 | `shared/app_dialog.dart` |
| P0-13 | PermissionDialog 风险彩色横条 + 头部图标 + 布局重排 | `dialogs/permission_dialog.dart` |
| P0-14 | ModelPicker 顶部吸附搜索 + 44px 行 + 当前徽标 | `dialogs/model_picker_dialog.dart`、`_model_parts.dart` |
| P0-15 | ResumePicker 顶部吸附搜索 + 行样式 + 空态 | `dialogs/resume_picker_dialog.dart`、`_resume_parts.dart` |
| P0-16 | 命令面板 640 / 新占位 / 分组 / 行高 44 / 可滚动不裁切 / 底部快捷键条 | `shell/command_palette.dart` |
| P0-17 | 设置页两栏导航 + 卡片行布局 + sticky 操作栏 + 初始滚动归零 | `settings/settings_page.dart`、`_settings_*.dart` |
| P0-18 | 引导页左右分栏 hero + 圆点步骤 + 2×2 provider 卡片 | `dialogs/onboarding_screen.dart`、`_onboarding_parts.dart` |
| P0-19 | Orchestrator 卡片 r14 + 选中左竖条 + 状态药丸 | `orchestrator/*.dart` |
| P0-20 | 统计页 2 列 key-value 网格卡片 + mono 数值 | `orchestrator/_stats_view.dart`、`_todos_view.dart` |
| P0-21 | 共享基元：AppButton（r10/32/40/44）、StatusBadge、SurfaceCard、StateViews | `shared/app_button.dart`、`status_badge.dart`、`surface_card.dart`、`state_views.dart` |
| P0-22 | 令牌接入：新语义色/几何/字阶/字体/阴影全部走 AppTokens（无硬编码色值） | `ui/theme/*` + 全部 `ui/**` |
| P0-23 | 侧栏用量单位化：`60 tokens` + tooltip 费用，去除裸 `60 · $0.0000` | `shell/sidebar_common.dart`、`shell/sidebar_nav.dart` |

---

## 1. 外壳与三栏（shell）

**文件**：`shell/app_shell.dart`、`app_shell_actions.dart`、`sidebar_nav.dart`、`sidebar_common.dart`、`sidebar_rail.dart`、`sidebar_bar.dart`、`sessions/session_drawer.dart`、`top_bar.dart`、`inspector_panel.dart`、`shell_overlays.dart`。
**布局**（expanded，`width ≥ t.breakpointLg`）：`Row[ SizedBox(width:272, SidebarNav) | Expanded(_mainColumn) | if !collapsed SizedBox(width:320, InspectorPanel) ]`；主列底 `t.canvas`，侧栏底 `t.sidebar`，检查器底 `t.canvas`；三个区域边界各 1px `t.borderSubtle`，无阴影、无渐变。compact（`<600`）与 medium（`600–1199`）规则保持：rail 72 / bottom bar / 抽屉（`ShellDrawerOverlay` 内容改用新样式侧栏/检查器），背景改用 `t.sidebar`。
**AppShell / 焦点（P0-01）**：在 `Shortcuts` 内、`LayoutBuilder` 外包一层 `Focus(autofocus: true, debugLabel: 'shell-root', child: …)`，并在 `initState` post-frame 若 `primaryFocus == null` 则 `_mainFocus.requestFocus()`；保留 `SkipToMainLink` 为首个 Tab 焦点。修复启动后 Ctrl+K / Ctrl+, / Ctrl+B 无响应。
**侧栏（expanded，272px，padding `h16 t16 b12`）**：
1. 品牌行：32×32 圆角方形（r8，底 `t.primary`，内「1t」mono 13 w700 `t.primaryOn`）+ 10 间距 + Column[「1t-code」section 15/22 w600 `t.sidebarText`；`v${appVersion}` meta 12 `t.sidebarTextMuted`（`package:one_t_code/one_t_code.dart` 的 `appVersion`，当前 `0.3.0`）]；整行 `sidebar-brand`，tooltip 显示 cwd；下一行 12px 文件夹图标 + `sidebarShortPath(cwd)`（`t.sidebarTextMuted`，单行省略，tooltip 全路径）。
2. 「新建会话」：`AppButton(primary, medium, icon: add, label: gui.shell.newSession)` 全宽、高 40、r12（P0-04）；Key `new-session-btn`。
3. 搜索框（仅 `sessions.items.isNotEmpty || query.isNotEmpty` 时显示）：高 36、r10、底 `t.surface`、边 `t.borderSubtle`、前缀 search 16、占位 `gui.shell.sessionSearch`（新 key），onChanged → `controller.sessions.setQuery(value)`（200ms 防抖由控制器处理）；Key `sidebar-session-search`。
4. 小节标题：`最近会话`（`gui.shell.recentSessions`，新 key）meta 12/17 w600 `t.sidebarTextMuted`；右侧 `全部会话…` 12 w500 `t.primary`（Key `all-sessions-btn`，命中区 ≥32）。
5. `SessionList` 行（`sessions/session_drawer.dart`）：高 ≥52、padding `h10 v8`、r10、`margin bottom 2`；默认透明底；悬停 `t.overlayHover`；选中 `t.sidebarActive` + 左侧 3px `t.primary` 竖条（`Stack` + 左侧内缩 6 的圆头竖条，不再用 `Border(left)`）+ 圆角 10。标题 `bodyStrong` 14/22 w600 `t.sidebarText`（未选中 w500），单行省略；副行 `meta` 12 `相对时间 · model`（`t.sidebarTextMuted`）；**删除右侧 `check_circle_outline`**。标题规则：`session.title` 非空用之；否则 `tr('gui.session.untitled')` + ` · MM-DD`（新 key，避免同名日期）。运行中会话可在标题右侧加 6px primary 脉冲点（reduce-motion 静态）。
6. 底部区（顶部分隔线 1px `t.borderSubtle`，与滚动区分离）：三个紧凑入口行（高 36、r10、padding `h10`、hover `overlayHover`，icon 18 `t.sidebarTextMuted` + 标签 14 w500 `t.sidebarText`）：`待办`（右侧小徽章 `done/total`，仅非空时）、`用量`（右侧 `{tokens} tokens`，`formatTokens(usage.total)`，tooltip `用量 {tokens} tokens · 费用 {cost}`，P0-23；`usage.total<=0` 不显示 trailing，**禁止再出现裸 `60 · $0.0000`**）、`设置`。Key 保留 `nav-todos/nav-stats/nav-settings`。
7. 主题三态小控件（Key `theme-toggle`）：左 `主题` meta `t.sidebarTextMuted`，右 3 段（跟随系统/浅色/深色，各 28×28 圆形/圆角 8，选中底 `t.primarySubtle` + 图标 `t.primary`，未选中图标 `t.sidebarTextMuted`，轨道底 `t.overlayHover` rFull，padding 2）；点击 → `controller.setThemeMode(mode)`，tooltip 用 `gui.shell.theme.*`；段 Key `theme-option-system/light/dark`。
8. 连接状态（Key `connection-status`）：行高 28，左侧 8px 圆点（connected `t.success` / connecting `t.info` / mcpWarning `t.warning` / error `t.danger`）+ 8 间距 + meta 12 `t.sidebarTextMuted` `gui.shell.connection.*`；点击 `actions.onOpenDiagnostics`，hover `overlayHover`；**删除大绿底 StatusBadge 胶囊**。图标/圆点颜色仅为辅助，文案始终可见。
**顶栏（主区，`top_bar.dart` + `app_shell.dart`，P0-02/P0-03）**：
- 高 56（固定），padding `h24`，底 `t.canvas`，下边 1px `t.borderSubtle`（或滚动时显示，首版常显）。
- expanded：**删除左侧汉堡 `sidebar-toggle`**；左侧直接为标题块：标题 `bodyStrong` 15/22 w600 `t.text`（单行省略，tooltip 全文；Key `top-bar-title`）+ 副标题 meta 12 `t.textMuted`：`{sidebarShortPath(cwd)} · {provider}`；运行中副标题后追加 `· 思考中…/执行工具…/正在生成…`（`top-bar-run-state`，`t.primary` w500，可选 10px spinner）。标题来源：先取会话首条 `UserItem.text`（压缩空白、截 40 字），再取 `sessions.items` 的 title，都没有则 `tr('gui.shell.untitledChat')`「新对话」（**不再回退 `gui.app.title`「1t-code」**）。
- medium/compact：保留 `sidebar-toggle` 汉堡（36×36 圆、icon menu），其余同上；medium 不显示 inspector 按钮在顶栏？保留右侧 `inspector-toggle`（打开检查器抽屉）。
- 右侧药丸组（gap 6，垂直居中）：`model`（icon memory 16 + `modelLabel` 12 w500）、`mode`（icon shield；`bypassPermissions`→`warning_amber` + `dangerSubtle/dangerText`，`plan`→`infoSubtle/infoText`，`auto`→`successSubtle/successText`，其余 neutral `t.surfaceRaised` + `t.text`）、`thinking`（icon psychology + `gui.thinking.<level>`）。药丸规格：高 30、rControl=10、padding `h10`、1px `t.borderSubtle`、默认底 `t.surfaceRaised`、hover `t.overlayHover`、active `t.overlayActive`；Key 保留 `badge-model/badge-mode/badge-thinking`。运行中在药丸左侧加紧凑 danger 按钮 `停止`（高 30，icon stop，Key `stop-btn`）。最右 `inspector-toggle`：36 圆图标按钮（icon `dock_to_right`/`tune`，tooltip `gui.shell.inspector.toggle`，expanded 且 inspector 展开时按钮仍可见，折叠后高亮 `t.primary`）。
- Orch 激活时 agent chips：高 26 药丸，状态图标 + `#n`，选中 `primarySubtle` + `t.primary` 边框；宽度不足时该组横向滚动。
- 窄宽（`maxWidth < 720*scale`）：两行：行 1 标题（+汉堡/停止），行 2 药丸组放进 `SingleChildScrollView(scrollDirection: horizontal)` 右对齐，不再挤压标题。
**检查器（320px，`inspector_panel.dart`，P0-05）**：底 `t.canvas`，左边 1px `t.borderSubtle`。标题行 padding `fromLTRB(16,14,8,6)`：标题 `工作台`（**新 key `gui.shell.inspector.title`**，section 15/22 w600 `t.text`，修复显示 tooltip 文案 bug）+ 右侧 32 圆图标按钮（`onClose` 时 close，expanded 时 `onCollapse` → `AppShell` 传 `_toggleInspector`，icon `keyboard_double_arrow_right`，tooltip 保留 `gui.shell.inspector.toggle`）。页签：`segmented pill`（外轨道高 36、r10、底 `t.surface`、1px `t.borderSubtle`、padding 3；3 段等宽，选中底 `t.surfaceRaised` + `t.shadowSm` + 文字 `t.primary` w600，未选中 `t.textMuted` w500；Key `inspector-tab-agents/todos/stats`）。内容 `Expanded(IndexedStack)`，各面板内 padding 16。空态（`OrchestratorPanel._emptyState`）：56 圆底 `t.primarySubtle` + `Icons.hub_outlined` 26 `t.primary`；标题 `gui.orch.empty.title` title 20/28 w600；说明 `gui.orch.empty.body` body 14/22 `t.textMuted` 居中；下方代码药丸按钮 `/orchestrator <愿望>`（mono 13 `t.text`，底 `t.codeBackground`，边 `t.codeBorder`，r8，padding `h10 v6`，icon copy 14 右侧，点击 `Clipboard.setData` + toast `gui.shared.copied`，Key `orch-empty-command`）；底部 meta 权限模式 `StatusBadge neutral`。删除原「用 Orchestrator 开始」大按钮（`onStartWish` 保留但不再渲染，避免空态堆按钮；若需保留可放药丸下方 ghost 文本按钮 P1）。
**要删除/替换**：主区顶栏汉堡与「1t-code」标题（expanded）；顶栏原 `StatusBadge` 默认胶囊样式；侧栏绿色「已连接」大胶囊、`Icons.terminal` 品牌图标、`Icons.check_circle_outline` 选中勾；检查器标题 `tr('gui.shell.inspector.toggle')` 作为标题的写法；检查器下划线 Tab；侧栏 `fontSize: t.textLg` 粗体品牌。

---

## 2. 对话区

**文件**：`chat/chat_view.dart`（`ChatView`、`_EmptyState`）、`chat/message_tile.dart`（`MessageTile`）、`chat/thinking_panel.dart`（`ThinkingPanel`）、`shared/markdown_view.dart`（`MarkdownView`）、`shared/code_block.dart`（`CodeBlock`）、`shared/tool_card.dart`（`ToolCard`）。
**消息列**：`_maxContentWidth` 720 → **820**；`ListView.builder` padding `fromLTRB(24, 24, 24, 24)`，每条 `Center → ConstrainedBox(maxWidth: 820)`，条目间距：user/assistant 24，tool/thinking 12，info 10。保留 `_followThreshold=48` 自动贴底、`chat-jump-to-latest`（改 secondary 药丸 rFull 高 32 + `shadowMd`，底部居中 16）、PageUp/Down/Home/End 快捷键与 `chat-list` Key。外层 `SelectionArea` 保持。
**路由（P0-07）**：`_buildItem`：`ThinkingItem → ThinkingPanel`；**`ToolItem → ToolCard(item: item)`**（当前 `MessageTile` 对 `ToolItem` 返回空 `SizedBox`，工具调用在对话中不可见——修复）；其余 → `MessageTile`。`MessageTile` 内保留 `ThinkingItem/ToolItem` 防御分支。
**用户消息（`message_tile.dart` 重写 `_buildUser`）**：右对齐（`Column(crossAxisAlignment: end)`），整体最大宽 72%（≥560 封顶）；气泡底 `t.chatUserBubble`，文字 `t.chatUserText` body 14/22（长文可读），圆角 `BorderRadius.only(topLeft:16, topRight:16, bottomLeft:16, bottomRight:4)`，padding `h14 v10`；无边框；用户省略头像。meta 行置于气泡上方 6：仅 `12/17 t.textMuted` 时间（`formatAbsoluteTime`）+ hover/focus 才出现的 28 复制图标按钮（`t.textMuted`），**删除「用户消息」角色文案与 `person_outline` 图标**（角色由语义标签承担）；附件用 meta 行小徽章 `paperclip + N 个附件`。
**助手消息（重写 `_buildAssistant`）**：`Row(crossAxisAlignment: start)`：28×28 圆形头像（底 `t.primarySubtle`，`Icons.auto_awesome` 15 `t.primary`）+ 10 + `Expanded(Column)`。头部行高 24：名称「1t-code」meta 12/17 w500 `t.textMuted` + 流式时 `正在生成…`（12 `t.primary` w500）+ Spacer + hover/focus 复制按钮 28（`gui.chat.copyMessage`）。正文 `MarkdownView` 直接铺 `t.canvas`（`t.chatAssistantSurface` 透明），**无卡片、无边框、无竖线**；`body` 14/22。流式光标：2×16 `t.primary` 块，1s 呼吸（reduce-motion 静态）。复制按钮复制原始 Markdown。
**Info / Error**：`InfoItem` 居中行：icon 14 + meta 12/17 色按 tone（neutral `t.textMuted`、info `t.infoText`、success `t.successText`、warning `t.warningText`），上下 padding 2；`ErrorItem`：卡片 r12、底 `t.dangerSubtle`、边 1px `t.danger`、padding 12，icon `error_outline` 18 `t.dangerText` + 标题 `gui.chat.error.title` bodyStrong `t.dangerText` + 正文 `body` + `AppButton(secondary, small)` 重试（Key `chat-error-retry`，运行中 loading 禁用），保留 `liveRegion`。
**ThinkingPanel（P0-08）**：容器 rTool=12、底 `t.surfaceRaised`、边 1px `t.borderSubtle`、`clipBehavior: antiAlias`；头部高 ≥40、padding `h12 v8`：chevron 16 `t.textMuted` + psychology 16 `t.textMuted` + 标题 `思考过程` bodyStrong 14 w600 `t.text` + 状态药丸（流式：spinner 12 + `思考中…` 12 `t.primary`；完成：meta 12 `t.textMuted` `用时 2.3s`）；展开体 padding `fromLTRB(12,0,12,12)`，maxHeight 320 内部滚动，`code`/13/20 文本 `t.textMuted`（完成后 `t.text`，流式斜体），保留 `SelectableText` 与 `Semantics(button, expanded)`。
**ToolCard（P0-08）**：容器 rTool=12、底 `t.surfaceRaised`、边 1px `t.borderSubtle`（含 `t.shadowSm` 可选；error 边 `t.danger`，denied 边 `t.warning`）；头部高 44、padding `h12`：chevron（150ms 旋转）+ 工具 icon 16 `t.textMuted` + 工具名 mono 13 w600 `t.text` + `summary` mono 13 `t.textMuted` 单行省略（tooltip 全文）+ 耗时 meta 12 + `StatusBadge`（icon+文字药丸，见 §8）+ 复制按钮 28（hover/focus 显示；Key `tool-copy`）。展开体 padding `fromLTRB(12,0,12,12)`：小节标题 meta 12 w600 `t.textMuted`；输入/输出代码框 r8、底 `t.surface`（错误 `t.dangerSubtle`）、边 `t.codeBorder`、padding 10、mono 13/20、maxHeight 288 内部滚动；diff 行保持 ± 前缀与 success/danger 弱底；进度条高 4 rFull。
**Markdown / CodeBlock（P0-08）**：块间距 10；标题 h1 20/28 w600、h2 18/26 w600、h3 16/24 w600；段落 body 14/22 `t.text`；列表缩进 20、行高 22；引用左侧 2px `t.border` + padding `l12` + `t.textMuted`；行内代码 r6、底 `t.codeBackground`、边 1px `t.codeBorder`、mono 13 `t.text`、padding `h4 v1`；链接 `t.primary` 下划线（不可点，可选中）。`CodeBlock`：rTool=12、底 `t.codeBackground`、边 1px `t.codeBorder`、`clipBehavior: antiAlias`；顶栏高 34、padding `h12`、左侧语言标签（无语言 `gui.chat.code.language`）mono 12 `t.textMuted`、右侧复制按钮 28（icon copy 14 + tooltip `gui.chat.copyCode`）；分隔线 1px `t.codeBorder`；代码区 padding 12–14、mono 13/20、`SelectableText` 横向滚动不换行（`t.text`）。
**空状态（`_EmptyState` 重构，P0-06）**：去掉 `ActionChip`。结构：`LayoutBuilder → SingleChildScrollView → ConstrainedBox(minHeight: constraints.maxHeight) → Align(alignment: Alignment(0, -0.4))`（约 30% 偏上，避免大面积空白压顶）→ `Column` 居中（maxWidth 620）：① 72×72 圆底 `t.heroSurface`，icon `chat_bubble_outline` 32 `t.primary`；② 16 间距；标题 `gui.chat.empty.title` **display 30/38 w700** `t.text`；③ 8 间距；一行说明 `gui.chat.empty.body` body 14/22 `t.textMuted`；④ 28 间距；示例卡片 2 列（宽 ≥520 用 `Wrap` spacing 12 runSpacing 12，卡片宽 `(min(620,w)-12)/2`；窄于一列）：高 ≥64、rCard=14、底 `t.surface`、边 1px `t.borderSubtle`、padding `h14 v12`、`shadowSm`；行内：32 圆底 `t.primarySubtle` + 16 图标 `t.primary`（依次 `account_tree_outlined` / `bug_report_outlined` / `history_edu_outlined` / `science_outlined`）+ 10 + 文案 `gui.chat.empty.chip1..4` bodyStrong w500 `t.text`；hover：`AnimatedContainer` 上移 2px + `shadowMd` + 边 `t.primary`（150ms）；点击 → `onSuggestion(label)` 回填 composer；Key `chat-suggestion-1..4`。保留 `Semantics(container, label: 标题)`。

---

## 3. 输入区（composer）

**文件**：`composer/composer_bar.dart`（`ComposerBar`、`_ComposerViews`）、`composer/slash_palette.dart`（`SlashPalette`、`SlashPaletteItem`）、`composer/thinking_selector.dart`（`ThinkingSelector`）。
**整体（P0-09）**：根节点不再是 `Material(color: surface)` + 顶边线；改为透明容器：`Padding(fromLTRB(24, 8, 24, 12)) → Center → ConstrainedBox(maxWidth: 820)`。聊天区 `Expanded` 与输入区之间无分割线，输入卡片"悬浮"在 `t.canvas` 上。
**悬浮卡片**（Key `composer-card`）：`AnimatedContainer` 底 `t.surfaceRaised`、rComposer=18、边 1px `t.border`（聚焦时 `t.focusRing` 1.5px + 外圈 `boxShadow: [BoxShadow(color: t.focusRing @ 22%, spreadRadius: 3)]` 模拟 2px focus ring，150ms）、`t.shadowMd`（高对比主题无阴影）、padding `fromLTRB(14, 12, 12, 10)`、`clipBehavior: antiAlias`。内部 `Column`：
1. 内联错误条（若有 `chat.lastCommandError`）：放输入区上方或下方，底 `t.dangerSubtle`、r8、边 1px `t.danger`、padding `h10 v6`、icon 14 + 12/17 `t.dangerText` + 28 关闭按钮（Key `composer-error` / `composer-error-dismiss` 保留）。
2. 无边框 `TextField`（Key `composer-input`，保留 `_controller/_focusNode/minLines:1/maxLines:8`、`TextInputAction.newline`、IME composing 保护、Ctrl+K/Ctrl+L、Enter/Shift+Enter/↑↓/Tab/Esc 逻辑不变）：`InputDecoration.collapsed(hintText: …)` 或 `border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.zero, filled: false`；文字 body 14/22 `t.text`、占位 `t.textMuted`；`disabled` 时 `t.textDisabled` + 占位 `gui.composer.disabled.hint`；**去掉 `FocusRing` 包裹**（焦点环在卡片上）。
3. 底部工具栏（高 36，top 8，`Row` 垂直居中）：左 = 思考药丸（见下）；右 = `Spacer` + 提示文本 `Enter 发送 · Shift+Enter 换行`（meta 12 `t.textMuted`，组合自 `gui.composer.shortcut.send/newline`，卡片宽 <520 时隐藏）+ 8 间距 + **圆形发送按钮 36×36**（Key `composer-send`；idle 可用：底 `t.primary`、icon `arrow_upward` 18 `t.primaryOn`、rFull、hover `t.primaryHover`、active `t.primaryActive`；空内容禁用：底 `t.overlayHover`、icon `t.textDisabled`；运行中：底 `t.danger`、icon `stop_rounded` 16 `t.dangerOn`、hover `t.dangerHover`，点击仍直接 `chat.cancel()`；按钮外层 padding 4 使命中区 ≥44；tooltip `gui.composer.send/stop` 保留）。
**ThinkingSelector 重构（P0-11）**：移除常驻 `SegmentedButton`（不再在输入区占一行）；`ThinkingSelector` 改为紧凑药丸 + `MenuAnchor`：药丸高 28、rFull、底 `t.overlayHover`、padding `h10`、hover `overlayActive`、行内 icon `psychology_outlined` 15 `t.textMuted` + 文本 `思考：中`（拼接 `gui.thinking.label` 简写「思考」+ `tr('gui.thinking.<level>')`；若保留完整标签 `gui.thinking.label` 则显示 `思考强度：中`，宽度不足时仅图标+挡位；推荐新 key `gui.thinking.shortLabel`「思考」）+ `expand_more` 14 `t.textMuted`，tooltip `thinking.desc.<level>`。点击打开 `MenuAnchor`（菜单底 `t.surfaceRaised`、rCard=14、边 `t.borderSubtle`、`shadowMd`、padding 6）：5 项 `off/low/medium/high/max`，每项高 36、r8、icon 15（选中 `check` `t.primary`，未选中留空/圆点）+ 12/14 标签 + 右侧 desc meta 12；选中项底 `t.primarySubtle`；hover `overlayHover`；点击 → `widget.chat.setThinkingLevel(option)`（保留 loading/disabled 处理）。保留 Key `thinking-menu`、`thinking-dropdown`；删除 `thinking-segmented`。`/thinking` 无参弹层继续复用该控件（弹层中可用分段变体，P1）。
**斜杠面板浮层（P0-10，`slash_palette.dart` + `composer_bar.dart`）**：面板以浮层形式出现在卡片**上方 8px**且不改变聊天列表视口：在 `_buildSurface` 用 `Stack(clipBehavior: Clip.none)`，底部为卡片，面板用 `Positioned(left: 0, right: 0, bottom: 卡片高度 + 8)`（以 `GlobalKey`/`LayoutBuilder` 测得；若实现成本高，退化为 `Column[palette, SizedBox(8), card]` 并接受列表轻微上移，但必须保留 `shadowMd` 与圆角）。面板：底 `t.surfaceRaised`、rCard=14、边 1px `t.borderSubtle`、`t.shadowMd`、`clipBehavior: antiAlias`、padding 6；**高度约束**：`maxHeight = 8 * 44 + 12`（356），`ListView.separated` 使用 `itemExtent: 44`（或每项固定 `SizedBox(height: 44)`）+ 显式 `ScrollController` + `Scrollbar(thumbVisibility: true, interactive: true)`（仅 `items.length > 8` 时显示），**保证任何时刻不出现半行裁切（修复 /stats 只露半行）**；最多同时可见 8 项，其余滚动。行规格：高 44、r10、padding `h10`、leading icon 16（选中 `terminal` `t.primary`，未选中 `t.textMuted`）+ 8 + 命令名 `/id` mono 13 w600 `t.text` + 参数 `usage` mono 12 `t.textMuted` + 描述 12/17 `t.textMuted` 单行省略 + 右侧来源小徽章（`gui.slash.source.*`，12px `t.textMuted`，底 `t.overlayHover`、rFull、padding `h6 v2`）；选中态：底 `t.primarySubtle` + 左侧 3px `t.primary` 竖条（内缩 6 圆头）+ 无边框；悬停 `t.overlayHover` 并同步 `onHighlightChanged`；空结果沿用 `gui.slash.empty`。打开自动滚到高亮项（保留 `_revealSelected`）。面板出现用 `AnimatedOpacity/Slide` 150ms（reduce-motion 直接显示）。
**卡片下方提示**：卡片下 8 间距一行 meta 12 `t.textMuted`：左侧 `Ctrl+K 打开命令面板`（**修复 `gui.composer.shortcut.palette` 文案**：zh 改为 `Ctrl+K 打开命令面板`，en `Ctrl+K to open the command palette`；点击可触发 `onOpenPalette`）；右侧 `输入 / 查看命令`（新 key `gui.composer.shortcut.slash`「/ 查看命令」）。删除旧 `_buildHints` 三连文本中的错误 `/ 打开命令面板`，Enter/Shift+Enter 提示已移入卡片工具栏。
**保留行为**：发送后清空并保存草稿、失败回填、`_restoreDraft`、发送中防重复、禁用态、`/compact` loading 文案位置（`app_shell.dart` 的 `_compactingStatus` 改 meta 12 `t.textMuted`，padding `h24 b4`）。

---

## 4. 对话框与弹层（dialogs）

**文件**：`shared/app_dialog.dart`（`AppDialog`、`ConfirmDialog`、`showAppDialog`）、`dialogs/_dialog_common.dart`、`permission_dialog.dart`、`question_dialog.dart`、`info_dialog.dart`、`model_picker_dialog.dart`（+`_model_parts.dart`）、`resume_picker_dialog.dart`（+`_resume_parts.dart`）、`shell/command_palette.dart`。
**通用外壳 `AppDialog`（P0-12）**：卡片底 `t.surfaceRaised`、rDialog=20、边 1px `t.borderSubtle`（高对比 2px）、`t.shadowLg`（高对比无）；padding 24；宽度：默认 560、Picker 520、Info 680、`ConfirmDialog` 440；`maxHeight: 屏幕高 * 0.8`；结构 `Column[ header, if(child) SizedBox(20) + Flexible(SingleChildScrollView), if(actions) SizedBox(20) + footer ]`。头部新 props：`IconData? icon` + `BadgeTone iconTone = BadgeTone.neutral` → 左侧 40 圆底（`<tone>Subtle` 底 + `<tone>Text` 图标 20）+ 12 + `Column[title（title 20/28 w600 `t.text`）, message（body 14/22 `t.textMuted`，≤2 行）]`；队列/徽章可用 `trailing` 槽放在标题行右侧。底部 actions：`Row(mainAxisAlignment: end, gap 8)` 或 `Wrap(alignment: end, spacing 8, runSpacing 8)`，按钮 `AppButton` 按内容宽度（禁止 `Expanded`/整行拉伸）；主按钮放最右、次按钮在左、危险按钮用 `danger`；保留 Esc、`FocusTraversalGroup`、`closedLoop`、`Semantics(namesRoute)`、关闭回焦。
**ConfirmDialog**：传 `icon`（danger → `warning_amber_rounded` + `danger`；primary → `help_outline` + `info`）；按钮顺序：取消 secondary（autofocus）/ 确认 danger 或 primary；其余不变。
**PermissionDialog（P0-13）**：`icon` 按风险（low `verified_user_outlined` success / medium `warning_amber_rounded` warning / high `error_outline` danger），title `gui.dialog.permission.title`；队列 `1 / N` 作为头部 trailing `StatusBadge neutral`（Key `permission-queue`）。主体自上而下：① **风险横条**（全宽、rControl=10、padding `h12 v8`、底 `<tone>Subtle`、边 1px `<tone>` 30%、icon 16 + `gui.dialog.permission.risk.<low|medium|high>` 13/20 w600 `<tone>Text`）；② 工具行：`tool` mono 13 w600 药丸（底 `t.overlayHover`、r8、padding `h8 v4`、边 `t.borderSubtle`）+ 8 + target 14/22 `t.text`（≤2 行省略，tooltip 全文）；③ 原因：label `gui.dialog.permission.reason` meta 12 `t.textMuted` + 正文 14/22；④ `modelNote` meta 12 italic `t.textMuted`；⑤ 参数折叠（Key `permission-expansion`）：保持 `ExpansionTile` 语义换为自绘 `FocusableAction` 行（高 40，rControl=10，底 `t.overlayHover`，chevron + `gui.dialog.permission.inputSummary` 13 w500），展开体为 `t.codeBackground` + `t.codeBorder` r8 代码框（脱敏与 2KB 截断逻辑保留）；⑥ 错误条复用 `DialogErrorBanner`（r8、底 `t.dangerSubtle`、边 `t.danger`）。底部：左 `Esc 拒绝` meta 12 `t.textMuted`（可用 Row 左侧放 hint，按钮仍右对齐）→ 按钮 `拒绝` secondary（Key `permission-deny`，high 风险 autofocus）→ `始终允许` secondary（Key `permission-allow-always`，tooltip `allowAlwaysHint`）→ `允许一次` primary（Key `permission-allow-once`）。快捷键 1/2/3/Esc 与 loading 防重复保留。
**QuestionDialog**：`icon` `help_outline` + info；选项卡片改为 rControl=10、minHeight 44、padding `h12 v10`、底 `t.surface`、边 1px `t.borderSubtle`、选中底 `t.primarySubtle` + 边 `t.primary` 1.5 + 右侧 check 16 `t.primary`；推荐徽章 `StatusBadge info`；自定义输入 r10 高 44；底部 取消 secondary + 提交 primary（保留 Keys）。
**InfoDialog**：`icon` `info_outline` + info；头部右侧复制按钮 32（Key `info-copy`）；主体分组：分组标题 meta 12 w600 `t.textMuted` letterSpacing 0.04 + 行（label 12 `t.textMuted` 左、value 14 `t.text` 右/换行，mono 字段用 `t.fontMono`）；空态沿用 §8 空态。
**ModelPickerDialog（P0-14）**：`AppDialog(title: gui.dialog.model.title, icon: memory, iconTone: info)`，maxWidth 520；主体改为固定高度体验：顶部**吸附**搜索框（不在滚动区内）：高 40、rControl=10、底 `t.surface`、边 `t.borderSubtle`、聚焦边 `t.focusRing` 1.5、前缀 search 16、占位 `gui.dialog.model.search`（「搜索模型…」，可加省略号）、autofocus（保留 Key `model-search`）；其下 8 间距为列表 `ConstrainedBox(maxHeight: 360)` + `ListView` + `Scrollbar(thumbVisibility: true)`；行（`_model_parts.dart` 的 `_ModelRow`）：高 44、rControl=10、padding `h12`、无边框；label 14/22 `t.text` w500；当前项右侧 `StatusBadge(info, check, 当前)`（保留文案 `gui.shared.current`）+ 行底 `t.primarySubtle` 轻底（非高亮时），高亮（键盘/悬停）底 `t.primarySubtle` + 左 3px `t.primary` 竖条 + 字 w600；行间 gap 2；加载骨架 6 行高 44 r10 `t.overlayHover` 脉冲；错误/空态给 r8 `DialogErrorBanner`/空态 + 手动输入框（Key `model-manual-input`，高 44、r10、占位 `gui.dialog.model.manualPlaceholder`）与重试（Key `model-retry`）；当前模型行（`_currentLine`）并入搜索框下 meta 行或移除（信息已在列表行）。底部：取消 secondary（Key `model-cancel`）+ 使用此模型 primary（Key `model-use`）。
**ResumePickerDialog（P0-15）**：`AppDialog(title: gui.dialog.resume.title, icon: history, iconTone: info)`，maxWidth 520；顶部吸附搜索框（高 40、r10、占位 `gui.dialog.resume.search`「搜索会话」，Key `resume-search`）；列表 `ConstrainedBox(maxHeight: 380)` + `ListView` + `Scrollbar`；行（`_resume_parts.dart` 的 `_SessionRow`）：minHeight 56、rControl=10、padding `h12 v10`、底透明 / 当前 `t.primarySubtle` + 左 3px 竖条；标题 bodyStrong 14/22 w600（≤2 行省略）；meta 行 12/17 `t.textMuted`：`相对时间 · model · provider · N 条事件`（相对时间 tooltip 绝对时间）；右侧当前 `StatusBadge(info, check)` 或 fork 图标按钮 28（hover 显示，Key `session-fork-<id>`）；空态：56 圆 `t.primarySubtle` + icon forum + 标题 `gui.session.empty` + 主按钮 新建会话（Key `resume-new`）；加载 4 行骨架；错误条 + 重试（Key `resume-retry`）；底部 关闭 secondary（Key `resume-cancel`）。
**命令面板 `CommandPaletteOverlay`（P0-16，B2/B3）**：面板宽 **640**、`maxHeight = 屏幕高 * 0.72`、底 `t.surfaceRaised`、rDialog=20、边 1px `t.borderSubtle`、`t.shadowLg`、`clipBehavior: antiAlias`、padding 0；结构 `Column[ 搜索区, Divider, Expanded(ListView), 快捷键条 ]`（固定头尾、列表占剩余高度，**不再 `shrinkWrap` + `Flexible` 混用导致底部硬裁切**）。顶部搜索区高 52、padding `h16`：icon search 18 `t.textMuted` + 10 + `TextField`（Key `command-palette-input`，无边框、autofocus、14/22，占位改为**新 key `gui.palette.search`**「搜索命令、会话或模型…」），加载中右侧 14 spinner。列表：`Scrollbar(thumbVisibility: entries.length > 6, controller)`，padding `v6 h6`；分组：内置命令 / 自定义 / 会话 / 模型（分组标题 meta 12 w600 `t.textMuted` padding `h10 t10 b4`，新 keys `gui.palette.group.builtin/custom/sessions/models`，仅非空分组显示）；行高 **44**、rControl=10、padding `h10`：icon 16 + 8 + 主标签 14（斜杠命令 mono 13 w600）+ 8 + 副标题 12 `t.textMuted` 单行省略 + Spacer + 类别 12 `t.textMuted`（选中项可显示 `↵`）；选中态底 `t.primarySubtle` + 左 3px `t.primary` 竖条，hover 同步高亮；上下键移动自动 `ensureVisible`；空结果 `gui.slash.empty` 居中 + 高 120。底部快捷键条：高 36、顶边 1px `t.borderSubtle`、底 `t.canvas`、padding `h16`、Row meta 12 `t.textMuted`：`↑↓ 选择` `Enter 执行` `Esc 关闭`（新 key `gui.palette.footer` 或三个 key `gui.palette.hint.*`），左侧可显示当前结果数。整面板语义保留 `Semantics(container, scopesRoute, namesRoute)`。

---

## 5. 设置页（settings）

**文件**：`settings/settings_page.dart` + parts `_settings_cards.dart`、`_settings_widgets.dart`、`_settings_support.dart`、`_settings_actions.dart`；入口 `app.dart`（`OneTApp._home`）。
**整体**：`Scaffold(backgroundColor: t.canvas)`；顶部 header 高 64、padding `h32`、底 1px `t.borderSubtle`：左 36 圆图标按钮（`arrow_back` 18 `t.text`，Key `settings-back`，tooltip `gui.settings.back`）+ 12 + Column[`设置`（title 20/28 w600 `t.text`，Key `settings-title`）, `配置模型、外观与权限行为`（meta 12/17 `t.textMuted`，**新 key `gui.settings.subtitle`**）]；右侧留白（可放版本号 meta 12 `v0.3.0`）。
**两栏主体（P0-17）**：`LayoutBuilder`：宽 ≥900 → `Row[ 左侧导航 200px, Expanded(右侧滚动区) ]`；<900 → `Column[ 顶部横向 chip 导航（高 52、水平滚动，chip 高 32 rFull，选中 `t.primarySubtle` + `t.primary` 文字 w600，未选中 `t.surface` + `t.borderSubtle`）, Expanded(右侧滚动区) ]`。右侧滚动区：`SingleChildScrollView(controller: _scroll, primary: false, key: Key('settings-scroll'), padding: fromLTRB(32, 24, 32, 96)) → Center → ConstrainedBox(maxWidth: 760)`；每个分组一个 `GlobalKey` 锚点用于导航定位。
**左侧导航**：6 项（图标 16 + 标签 14 w500 `t.text`）：外观（`palette_outlined`，`gui.settings.group.appearance`）、模型（`memory`，`gui.settings.group.model`）、行为（`tune`，`gui.settings.group.behavior`）、更新（`system_update_alt`，`gui.settings.group.update`）、高级（`settings_suggest`，`gui.settings.group.advanced`）、关于（`info_outline`，**新 key `gui.settings.group.about`**「关于」）；行高 36、rControl=10、padding `h10`、gap 2、顶部 sticky；选中态：底 `t.primarySubtle` + 左 3px `t.primary` 竖条 + 图标 `t.primary` + 字 w600；hover `t.overlayHover`；点击设置选中项并 `Scrollable.ensureVisible(anchor, duration 200ms)`；选中初始为「外观」。
**右侧分组卡片**：分组间 28；分组头：标题 section 15/22 w600 `t.text` + 说明 meta 12/17 `t.textMuted`（如外观「主题与界面语言」），下 10；卡片：底 `t.surface`、rSurface=16、边 1px `t.borderSubtle`、padding `v4 h20`、`clipBehavior: antiAlias`。行：minHeight 56、padding `v10`，行间 1px `t.borderSubtle`；`Row[ Expanded(Column[label 14/22 w500 `t.text` + 可选 hint meta 12 `t.textMuted`]), SizedBox(24), 控件（固定宽 360；窄宽时改用 Column 上下排）]`。输入框：高 44、rControl=10、底 `t.surfaceRaised`、边 1px `t.borderSubtle`、聚焦 `t.focusRing` 1.5、内容 14/22、padding `h12`；**不使用浮动 label**（label 在左侧行），错误显示在控件下方（`t.dangerText` 12 + 错误 icon，保留 `settings-error-<field>`）；多行 `allowedDirs` minLines 2 maxLines 4。**分组内容与现有字段/Key 一一对应**：外观 = 主题（3 段 pill：跟随系统/浅色/深色，Key `settings-theme-*`）+ 语言（3 段：跟随系统/中文/English，Key `settings-language-*`）；模型 = provider/model/baseUrl/apiKeyEnv（`settings-field-*`）；行为 = 权限模式（5 项垂直单选卡片：单选圆点 + 名称 14 w500 + 描述 meta 12，r10 高 44，选中 `t.primarySubtle` + `t.primary` 边框；选 bypass 时行下方 danger 横条 `gui.dialog.permission.risk.high`；Key `settings-permission-*`）+ maxTurns + autoCompact 开关 + compactThreshold（关时禁用）+ sandbox 开关 + allowPrivateFetch 开关 + allowedDirs；更新 = updateUrl；高级 = outputStyle/`searchUrl`（去掉折叠交互，直接显示，减少点击；`settings-advanced-toggle` 可删除并更新测试）；关于 = 只读 `loadedFrom` 路径（mono 12 可复制）+ `1t-code v0.3.0`；切换控件统一 `Switch` 尺寸按 Material 默认但缩放到 40 高行内。保存错误横幅 `settings-save-error` 在内容顶部（r10、dangerSubtle）。
**底部 sticky 操作栏**：高 64、底 `t.surface`、顶边 1px `t.borderSubtle`、padding `h32`（窄屏 `h16`）；`Row[ 左侧 if(_dirty) meta 12 「有未保存的更改」（新 key `gui.settings.unsaved`）, Spacer, AppButton(secondary,「放弃更改」, Key `settings-discard`), 8, AppButton(primary,「保存更改」, Key `settings-save`, loading: _saving) ]`；按钮不拉伸；内容与 `maxWidth: 760` 右对齐（用 `Center → ConstrainedBox(760) → Row` 与内容列对齐）。
**行为修复（B9）**：State 持有 `final ScrollController _scroll = ScrollController()`，`dispose` 释放；`_buildForm` 的 `SingleChildScrollView` 使用 `controller: _scroll, primary: false`；`initState` 与每次 `didUpdateWidget`/挂载后 `addPostFrameCallback` 执行 `if (_scroll.hasClients) _scroll.jumpTo(0)`（并在 `AppController.setNav(AppNav.settings)` 进入时重建 SettingsPage：`OneTApp._home` 以 `ValueKey('settings')` 挂载或 SettingsPage 不保留 PageStorage），确保从侧栏、Ctrl+,、错误页入口打开都停在顶部「外观」。保留所有字段校验、键盘顺序、`settings-scroll` Key。

---

## 6. 引导页（onboarding）

**文件**：`dialogs/onboarding_screen.dart` + parts `_onboarding_parts.dart`、`_onboarding_model.dart`；校验/提交/凭据探测逻辑零改动。
**整体（P0-18）**：`Scaffold(backgroundColor: t.canvas)`；`LayoutBuilder`：宽 ≥1000 → `Row[ SizedBox(width: 宽*0.38, _HeroPanel), Expanded(_FormArea) ]`；<1000 → `Column[ _HeroPanel(compact: true), Expanded(_FormArea) ]`（hero 高约 180，内容精简：字标 + 标题 + 定位）。
**左侧 hero 面板**：外层 `Padding(16)`（或满高贴边，圆角 24 在内部容器）→ `Container(rDialog=24, 底 t.heroSurface, 边 1px t.borderSubtle, clipBehavior: antiAlias)`（无渐变）；内容 padding 40、`Column(crossAxisAlignment: start)`：① 56×56 圆角方形（rCard=14，底 `t.primary`，内「1t」mono 24 w700 `t.primaryOn`）；② 24 间距；标题 `欢迎使用 1t-code`（`gui.onboarding.title`，**display 30/38 w700** `t.text`）；③ 10；定位句 `在桌面上与你的 coding agent 协作`（**新 key `gui.onboarding.tagline`**，body 14/22 `t.textMuted`）；④ 28；3 条要点（`t.primarySubtle` 圆底 24 + check 14 `t.primary` + 文字 14/22 `t.text`，间距 12；新 keys `gui.onboarding.point1`「多模型提供商，一键切换」/ `point2`「本地工作区与会话持久化」/ `point3`「多智能体 Orchestrator 协作」）；⑤ `Spacer`；版本 `v0.3.0`（meta 12 `t.textMuted`）。
**右侧表单区**：`SingleChildScrollView(padding: fromLTRB(40, 32, 40, 32)) → Center → ConstrainedBox(maxWidth: 460)`，`Column(crossAxisAlignment: stretch)`：顶部行（高 32）：步骤指示 `_OnboardingStepper` + Spacer + `跳过`（`AppButton(ghost, small)`，Key `onboarding-skip`，保留）。步骤指示 = 数字圆点连线：3 个 28px 圆点 + 2 段 2px 连线（宽 28–40，已完成 `t.primary`，未完成 `t.stepInactive`）；当前圆点：底 `t.primary` + 数字 `t.primaryOn` w600；已完成：底 `t.primarySubtle` + `check` 16 `t.primary`；未完成：底 `t.surface` + 边 1px `t.borderSubtle` + 数字 `t.textMuted`；圆点下方/右侧 12 标签 `gui.onboarding.step.*`（当前 `t.text` w600，其余 `t.textMuted` w500）；保留语义 `selected`/序号。24 间距后为当前步内容卡片（可选：无卡片直接铺 canvas；推荐直接铺，标题 section/title）：
- 第 1 步：标题 `title 20/28 w600`「选择提供方」（`gui.onboarding.step.provider`）+ 说明 meta；Provider 卡片 **2×2 网格**（宽 <420 时单列；`GridView.count`/`Wrap`，每卡宽 `(460-12)/2`，minHeight 92、rCard=14、底 `t.surface`、边 1px `t.borderSubtle`、padding 14、`shadowSm`）：左上 32 圆底 `t.primarySubtle` + icon 16 `t.primary`（anthropic `auto_awesome`、openai `memory`、compatible `hub`、mock `science`）+ 8 + 名称 14 w600；下方一行描述 meta 12 `t.textMuted`（新 keys `gui.onboarding.provider.<x>.desc`：Anthropic「Claude Sonnet / Opus」、OpenAI「GPT · Codex」、OpenAI 兼容「DeepSeek · Qwen · Ollama」、Mock 演示「无需 API Key」）；选中：底 `t.primarySubtle`、边 `t.primary` 1.5、右上 `check_circle` 16 `t.primary`；hover `t.overlayHover`；Key `onboarding-provider-<name>`（若旧 Key 不同则保留旧 Key 并加此）。
- 第 2 步：字段组：模型名 +（仅 compatible）Base URL；每个字段 = label 14 w500（`gui.settings.model` 语义或沿用现有标签）+ 6 + 输入框（高 44、rControl=10、底 `t.surface`、边 `t.borderSubtle`、聚焦 `t.focusRing` 1.5、padding `h12`）+ 错误 meta 12 `t.dangerText`（icon + 文案，保留 `baseUrlInvalid/modelRequired`）。
- 第 3 步：API Key：环境变量名 `mono 13` 药丸显示；已检测到 → success 横条（r10、底 `t.successSubtle`、icon check + 13 `t.successText`，文案保留 `keyDetectedEnv/Local`）；否则密码框（高 44、r10，`obscureText` + 尾部 32 显示切换按钮，tooltip `keyShow/keyHide`）+ `keySkipHint` meta 12；保留 `CredentialStatus` 检查与 `_credLoading` 小 spinner。
底部操作行（top 28）：`Row[ 跳过 ghost（Key `onboarding-skip` 可保留在顶部，底部则 step 0 显示「跳过」ghost）, Spacer, if step>0 `上一步` secondary（Key `onboarding-back`）, 8, `下一步`/`完成` primary（Key `onboarding-next/onboarding-finish`，loading: submitting）]`；保存错误 `_submitError` 用 r10 danger 横条在按钮上方。**删除满屏居中大黑标题**（旧 `_OnboardingHeader` 的居中标题与整页居中卡片），改为分栏后表单标题左对齐。保留全部校验、`_draft`、`onSubmit/onSkip/checkCredential` 与 Keys。

---

## 7. Orchestrator / 待办 / 统计（orchestrator）

**文件**：`orchestrator/orchestrator_panel.dart`（`OrchestratorPanel`/`TodosPanel`/`StatsPanel`）、`_orch_content.dart`（`OrchContent`、`MainSessionCard`）、`_agent_card.dart`（`AgentCardTile`）、`_selectable_card.dart`（`OrchSelectableCard`）、`_status_indicator.dart`（`AgentStatusIndicator`）、`_todos_view.dart`（`TodosContent`）、`_stats_view.dart`（`StatsContent`）、`_orch_common.dart`（`OrchLabeledRow`、`OrchBusyGlyph`）。
**卡片基座 `OrchSelectableCard`（P0-19）**：`rCard=14`；底 `t.surfaceRaised`（亮色可 `t.surface`）、边 1px `t.borderSubtle`、`shadowSm`（高对比无）；选中：底 `t.primarySubtle`、边 1px `t.primary`、左侧 3px `t.primary` 圆头竖条（内缩 8 上下）；hover `t.overlayHover` 叠加；`InkWell` + `FocusRing` r14；padding 12（内缩避免压竖条：竖条内缩后内容用 padding `l12` 即可）。
**OrchestratorPanel**：`SingleChildScrollView(padding: 16)`；标题行：`Orchestrator`（meta 13/20 w600 `t.textMuted` letterSpacing 0.4）+ 数量徽章 `StatusBadge(info, hub_outlined, N 子代理)`（保留 `gui.orch.badge.count`）+ Spacer + 退出按钮 32 圆（Key `orch-exit-btn`，icon `power_settings_new` 16 `t.textMuted`，hover `t.dangerSubtle/t.dangerText`）。卡片间距 8；`MainSessionCard`（选中同上）：标题行 `gui.orch.main.title`（14 w600 `t.text`）+ 右侧当前 `StatusBadge`（选中 `primarySubtle`/`t.primary`，未选中 `overlayHover`/`t.textMuted`）；`OrchLabeledRow`（`_orch_common.dart`）标签列宽 56、meta 12 `t.textMuted`，内容 12/17 `t.text`；愿望单行省略、权限药丸 + `· N 子代理`。`AgentCardTile`：头部行：`#index name` 14/22 w600 `t.text`（单行省略）+ Spacer + 状态药丸（`_status_indicator.dart` 输出 `StatusBadge` 风格：icon 12 + 文案 12 w500，tone 按映射：queued neutral/schedule、working info（spinner 12 代替 icon，reduce-motion 用 autorenew）、waitingPermission warning/lock_clock、done success/check_circle_outline、error danger/error_outline、cancelled neutral/cancel_outlined）+ 耗时 meta 12 `t.textMuted` `· 42.0s` 附在药丸后；角色行与活动行用 `OrchLabeledRow`（标签 `角色`/`状态`，内容 12/17，活动色按状态：working/waiting→`t.warningText` 或 `t.infoText`，done→`t.successText`，error→`t.dangerText`，其余 `t.textMuted`）；文件 chips：mono 12、r8、底 `t.overlayHover`、边 1px `t.borderSubtle`、padding `h6 v3`、最多 3 + `+N`；error 卡整体边 `t.danger` 30%。
**部分失败汇总条**：`gui.orch.batch.summary` 行：r10、底 `t.warningSubtle`、边 1px `t.warning` 30%、padding `h10 v6`、icon warning 14 + 12 `t.warningText`。等待派发占位：56 圆 `t.primarySubtle` + spinner/icon + 文案（`gui.orch.waiting_dispatch`）居中。空/加载/错误由 `EmptyState/LoadingState/ErrorState`（§8）统一外观。
**TodosPanel（`_todos_view.dart`）**：padding 16（外层由 Inspector 内容容器提供）；标题行：`待办` section 15/22 w600 + `进度 done/total` `StatusBadge(info, checklist_outlined)`；进度条顶 10、高 4、rFull、轨道 `t.overlayHover`、填充 `t.primary`；列表 top 12，项：minHeight 36、padding `v8`、`Row[ 状态 icon 16（○ `t.textMuted` / spinner `t.primary` / ✓ `t.success`）, 8, Expanded(文本 14/22；in_progress 用 activeForm ?? content 且 w600 `t.text`；pending `t.text` w400；completed `t.textMuted` 删除线) ]`，项间分隔 1px `t.borderSubtle`（可选）；空态用 §8 统一空态（56 圆 + 标题 `gui.todos.empty.title` + body）。
**StatsPanel（P0-20，`_stats_view.dart`）**：padding 16；分组标题 meta 12 w600 `t.textMuted` letterSpacing 0.04（`模型与权限` / `Token 用量` / `费用` / `会话`，复用既有 key `gui.stats.*` + 新 key `gui.stats.group.identity/session`）。分组卡片：rCard=14、底 `t.surfaceRaised`、边 1px `t.borderSubtle`、padding 14、分组间 12：
- 模型与权限：行式 key-value（label 12 `t.textMuted` 左 96、value 13 `t.text` 右，行高 28；思考挡位带 desc meta 12）。
- Token 用量：**2 列网格**（`Row` 两张卡，gap 8；卡片 rControl=10、底 `t.surface`、边 `t.borderSubtle`、padding 10：label meta 12 `t.textMuted` + 值 mono 14 w600 `t.text`，数值右对齐/等宽数字 `FontFeature.tabularFigures`）：输入、输出、缓存读、缓存写；合计独占整行（label + mono 16 w600）。数值 `formatTokens`。
- 费用：大号 mono 数值 20/28 w600 `t.text`（`formatCost`，4 位小数）+ 说明 meta 12 `t.textMuted`（`gui.stats.cost`）；压缩次数 `gui.stats.compactions` 作为 meta 行。
- 会话：`会话 ID` / `工作目录` / `会话路径` 行：label meta 12 `t.textMuted` 上、值 mono 12 `t.text` 可换行 + 右侧 24 复制图标按钮（`t.textMuted` hover `t.text`，Key `stats-copy-<field>`；保留 `gui.stats.copied` toast）；`cwd` 等长路径 `softWrap`。
- 空/错误：§8 空态/错误态（56 圆图标 `bar_chart_outlined` + `gui.stats.empty.title`，错误带重试）。**删除旧 `_StatsRow` 纯文字对列堆叠**（信息层保留，表现改网格卡片）；所有数字统一 mono 字体（`t.fontMono`）。

---

## 8. 共享基元（shared，P0-21）

**文件**：`shared/app_button.dart`、`shared/status_badge.dart`、`shared/surface_card.dart`、`shared/state_views.dart`、`shared/focus_ring.dart`；`shared/code_block.dart`/`tool_card.dart`/`markdown_view.dart` 见 §2。
**AppButton**：尺寸：`small` 高 32 / `medium` 40 / `large` 44；圆角 `rControl=10`（`Sidebar` 新建按钮可 `radius: 12` 参数或包裹，默认 10）；padding `h10/14/18`；字号 small 13/20、其余 14/22，w500（primary w600）；icon 16/18；`primary`：底 `t.primary`、hover `t.primaryHover`、active `t.primaryActive`、前景 `t.primaryOn`、disabled 底 `t.overlayHover`/`t.bgDisabled` 前景 `t.textDisabled`；`secondary`：底 `t.surfaceRaised`、边 1px `t.borderSubtle`（hover 边 `t.border`、底 `t.overlayHover`）、前景 `t.text`；`ghost`：透明底、前景 `t.primary`、hover `t.primarySubtle`；`danger`：底 `t.danger`、hover `t.dangerHover`、active `t.dangerActive`、前景 `t.dangerOn`；focus-visible `FocusRing` 2px offset 2；按压缩放 0.98（reduce-motion 无）；loading 保留原宽显示 14 spinner。**新增 `AppIconButton`（可放 `app_button.dart` 或私有 helper，保持文件冻结）：36×36 圆形 rFull，icon 18，hover `overlayHover`、active `overlayActive`、禁用 `textDisabled`，命中区 ≥44，tooltip 必填。** 所有 `IconButton`（顶栏/检查器/卡片复制/对话框关闭）统一尺寸 36（视觉）/44（命中），不再出现 40+ 的默认 Material 大按钮。
**StatusBadge**：rFull、高 22（padding `h8 v2`，小号 `h6 v1` 用于卡片内）；icon 12 + 4 + 文案 meta 12/17 w500；neutral：底 `t.overlayHover`、字 `t.text`（或 `t.textMuted` 当仅元信息）、边 1px `t.borderSubtle`；info/success/warning/danger：底 `<tone>Subtle`、字 `<tone>Text`、边 1px `<tone>` 25%（暗色同）；`onTap` 时 hover 底混 8% `<tone>`；文字不可缺省（状态必须 icon+text，色仅辅助）；语义 `Semantics(label)` 保留。
**SurfaceCard**：默认 rCard=14、底 `t.surfaceRaised`、边 1px `t.borderSubtle`、padding 16、**默认不加阴影**（新增 `elevated: bool = false` 开启 `t.shadowSm`）；`selected`：底 `t.primarySubtle`、边 `t.primary` 1px（不再 2px 粗边）；高对比主题边 2px；保留 `Semantics(selected)`。`_SettingsCard`/设置/思考块/引导页等使用处按各自规格传 r 或改直接容器（思考块 r12 可传参数 `radius`）。
**StateViews**：`LoadingState`：骨架条高 12、r8、底 `t.overlayHover`、脉冲 opacity 0.45↔1 1200ms（`t.easeStandard`，reduce-motion 静态），默认 300ms 延迟不变；`EmptyState`：居中 Column：56 圆底 `t.primarySubtle`（icon 26 `t.primary`，无 icon 则不显示）+ 12 + 标题 title 20/28 w600 `t.text`（居中）+ 6 + body body 14/22 `t.textMuted`（居中，≤2 行）+ 16 + `Wrap(spacing 8, runSpacing 8, alignment center)` 放 `primaryAction`/`secondaryAction`；外层 padding 24、maxWidth 340。`ErrorState`：56 圆底 `t.dangerSubtle` + icon `error_outline` 26 `t.dangerText` + 标题 title 20/28 w600 + message body 14/22 `t.textMuted` + 主按钮 重试 secondary + 次操作；`PartialFailureBanner`：rControl=10、底 `t.warningSubtle`、边 1px `t.warning` 30%、padding `h12 v8`、icon warning 16 `t.warningText` + 文案 13/20 `t.warningText` + 右侧文字按钮 重试/关闭（`t.warningText` w600）；保留全部文案 key 与语义（liveRegion）。
**FocusRing**：2px `t.focusRing` outline + 2px offset，圆角跟随子组件（传入或继承 10/14），仅键盘聚焦显示（保留既有 `FocusManager.highlightMode` 逻辑）；`highContrast` 时 3px。
**主题层（依赖 `impl-theme`，P0-22）**：`app_theme.dart` 的 `ColorScheme` 映射 v2（`surface: t.canvas`/primary `t.primary`/onPrimary `t.primaryOn`/error `t.danger` 等），`Scaffold` 默认 `t.canvas`；`textTheme` 使用 sans 字体与 §0.1 字阶（`displayLarge/Medium` → display、`titleLarge` → title、`titleMedium` → section、`bodyMedium` → body、`bodySmall` → meta、`labelLarge` → bodyStrong、`labelSmall` → meta）；`InputDecorationTheme`：filled `t.surfaceRaised`、r10、边框 `t.borderSubtle`、聚焦 `t.focusRing` 1.5、error `t.danger`、contentPadding `h12 v10`、hint `t.textMuted`；`MenuTheme`/`DialogTheme`/`SnackBarTheme`（底 `t.surfaceRaised`、r12、`t.shadowMd`、文字 `t.text`、padding `h14 v10`）；`ScrollbarTheme`（`thumbColor: t.textMuted` 35%，rFull，宽 8，hover 55%）；`DividerTheme`（`t.borderSubtle`，space 1）；`TooltipTheme`（底 `t.text` / 亮色深墨字 `t.canvas`，r8，padding `h8 v4`，12/17）。

---

## 9. 行为 bug 修复清单（对照 `real-automation.md` §4）

| 编号 | 现象 | 位置 | 修复建议（与上文对应） | 级别 |
| --- | --- | --- | --- | --- |
| BUG-01 | 启动后无任何焦点，全局快捷键 Ctrl+K / Ctrl+, / Ctrl+B 不响应 | `shell/app_shell.dart` `build`（`Shortcuts` 子树无 autofocus 焦点节点）；`real-automation.md` §4.3 | `Shortcuts` 内包 `Focus(autofocus: true, debugLabel: 'shell-root')`；`initState` post-frame 若 `primaryFocus == null` 请求 `_mainFocus`；确认 Settings/Onboarding 返回后重新获得焦点（P0-01） | P0 |
| BUG-02 | 检查器标题显示「折叠或展开检查器」（按钮 tooltip 文案被当标题） | `shell/inspector_panel.dart:66` 使用 `tr('gui.shell.inspector.toggle')` | 标题改 `tr('gui.shell.inspector.title')`「工作台」；tooltip key 只留给折叠按钮；新增 `onCollapse` 回调（P0-05） | P0 |
| BUG-03 | 命令面板搜索占位显示「搜索模型」，实际混搜命令/会话/模型 | `shell/command_palette.dart:330` `tr('gui.dialog.model.search')` | 新增 `gui.palette.search`「搜索命令、会话或模型…」；保留 `gui.dialog.model.search` 给模型弹窗（P0-16） | P0 |
| BUG-04 | 命令面板默认列表底部 `/stats` 只露半行、无滚动提示、后续条目不可见 | `shell/command_palette.dart:359-379`（`ConstrainedBox maxHeight 72vh` + `Column mainAxisSize.min` + `shrinkWrap` ListView） | 重排为固定头/尾 + `Expanded(ListView)`；行高固定 44、分组标题；`Scrollbar(thumbVisibility: true)`；`clipBehavior: antiAlias`；小高度下也整行不裁（P0-16） | P0 |
| BUG-05 | 会话标题固定为日期 `20261228`、发送后不更新、多条同名 | `sessions/session_drawer.dart:32-37`（空标题回退 sessionId 前 8 位即日期）；`shell/app_shell.dart:162-172`（未取首条消息）；GUI 发送后未刷新 `SessionController`（store 已在 `lib/src/sessions/store.dart:285` 从首条 user_message 写 title） | ① 标题派生：优先首个 `UserItem.text`（压缩空白、截 40 字），其次 `session.title`，否则 `gui.shell.untitledChat`/`gui.session.untitled` + `MM-DD`；② `AppShell` 监听 chat：首次出现 `UserItem` 或 `isRunning` 结束（200ms 防抖）调用 `_app.sessions.refresh()`；③ 顶栏与侧栏共用同一函数（P0-03） | P0 |
| BUG-06 | 侧栏「用量 60 · $0.0000」无单位、易误解 | `shell/sidebar_common.dart:103-107` `sidebarStatsSummary` | 移除裸 `60 · $0.0000`；trailing 显示 `60 tokens`（`formatTokens(total)` + ` tokens`）放 `StatusBadge neutral` 或 meta 文本带底；tooltip/语义 `用量 {tokens} tokens · 费用 {cost}`（新 key `gui.shell.stats.tooltip`）；无用量不显示（P0-23） | P0 |
| BUG-07 | 主区顶栏重复「1t-code」标题与汉堡（expanded 侧栏已有品牌，且标题回退 `gui.app.title`=1t-code） | `shell/app_shell.dart:171`、`shell/top_bar.dart:185-205` | expanded 隐藏 `sidebar-toggle`；标题回退改「新对话」；TopBar 增加 `subtitle`（`cwd 短名 · provider`）；56px 单行（P0-02） | P0 |
| BUG-08 | 底部提示「/ 打开命令面板」与实际行为不符（`/` 打开斜杠面板，Ctrl+K 才是命令面板） | `lib/src/i18n/gui_messages.dart:230-233` + `composer/_composer_views.dart:100-118` | 修改 key 值 zh `Ctrl+K 打开命令面板` / en `Ctrl+K to open the command palette`；提示移入卡片下方细字区；另加 `/ 查看命令` 新 key；Enter/Shift+Enter 提示进卡片工具栏（P0-09） | P0 |
| BUG-09 | 设置页入口不同导致初始滚动位置不一致（Ctrl+, 停在中段，侧栏点击在顶部） | `settings/settings_page.dart:96-120, 4-12`（`SingleChildScrollView key:'settings-scroll'` 无显式 controller，继承 PrimaryScrollController/焦点滚动） | State 持有 `ScrollController _scroll`；`SingleChildScrollView(controller: _scroll, primary: false)`；`initState`/挂载后 `jumpTo(0)`；进入设置时重建页面（`OneTApp._home` 用 `ValueKey('settings')`）；左侧导航初始「外观」并滚到顶（P0-17） | P0 |
| BUG-10 | 顶栏高度/留白不规范（`padding v8` + 内容行高不定，窄宽双行挤压） | `shell/top_bar.dart:300-334` | 固定 56 高、`h24` padding、单行 expanded；窄宽两行且药丸组横向滚动（P0-02） | P1 |
| BUG-11 | 工具调用条目在对话中不可见（`ToolCard` 定义了但从未使用） | `chat/chat_view.dart:183-194`（`_buildItem` 只处理 ThinkingItem/MessageTile）；`chat/message_tile.dart:318-326`（`ToolItem` 落到 `SizedBox.shrink`） | `_buildItem` 增加 `if (item is ToolItem) return ToolCard(item: item);`；保留 `MessageTile` 防御分支（P0-07） | P0 |
| BUG-12 | 思考强度 5 格分段按钮常驻一行，占用输入区高度且窄屏拥挤 | `composer/thinking_selector.dart:108-140` + `composer/_composer_views.dart:392-450` | 改为卡片工具栏左侧「思考：中」药丸 + `MenuAnchor` 菜单；删除常驻分段按钮与宽/窄布局分支（P0-11） | P0 |
| BUG-13 | 助手消息无容器、与用户气泡层级不对称；行内代码与正文基线跳变 | `chat/message_tile.dart:202-215`、`shared/markdown_view.dart` 行内代码样式 | 助手改为 28px 头像 + 名称 + 无框正文直接铺 canvas；行内代码 r6 `codeBackground` + mono 13 + `height` 与正文一致；用户气泡改 `chatUserBubble`（P0-06） | P1 |
| BUG-14 | `sidebar_common.dart` 的 `sidebarThemeKey/Icon`、`cycleSidebarTheme` 与新三态控件并存导致行为分叉 | `shell/sidebar_nav.dart:273-279`、`sidebar_common.dart:47-69` | 三态控件直接调用 `controller.setThemeMode(mode)`；`sidebarNextTheme/cycleSidebarTheme` 移除或仅保留给旧测试；`sidebarThemeKey/Icon` 复用为各段 tooltip/icon | P1 |
| BUG-15 | 设置页「高级」折叠交互隐藏字段，且旧 `ChoiceGroup` 整行大描边按钮视觉杂乱 | `settings/_settings_cards.dart:142-155`、`_settings_widgets.dart:103+` | 高级分组直接展示字段；ChoiceGroup 改分段 pill / 单选卡片；删除 `_ExpandToggle` 与 `settings-advanced-toggle` Key（同步测试）（P0-17） | P1 |
| BUG-16 | 检查器页签为 2px 下划线 + 深色下边线与背景同色，选中辨识弱 | `shell/inspector_panel.dart:26-57` | 改 segmented pill（选中 raised 底 + primary 文字）（P0-05） | P1 |
| BUG-17 | 会话标题 List 的 `maxItems: 5` 截断后无「查看全部」入口指示（仅有标题行链接）；搜索过滤与列表不同步 | `shell/sidebar_nav.dart:238`、`sessions/session_drawer.dart:199-225` | 侧栏列表 maxItems 保持 5 但标题行固定显示 `全部会话…`；搜索时列表显示全部匹配（`maxItems` 传 null）并显示结果计数；空结果文案 `gui.session.empty`（P0-04） | P1 |
| BUG-18 | 禁用/错误态对比度依赖颜色（如 StatusBadge neutral 白底无边与背景融在一起） | `shared/status_badge.dart:32-60` | 按 §8 统一底色/边框/图标/文字；error/denied 卡边与横条均带图标+文字（P0-21） | P1 |

---

## 10. 需新增 / 修改的 i18n key（根包 `lib/src/i18n/gui_messages.dart`，zh/en 成对）

**新增（必选 29 个 + 可选 11 个；可选项已在行内标注）**：
- `gui.shell.sessionSearch`：搜索会话 / Search sessions
- `gui.shell.recentSessions`：最近会话 / Recent chats
- `gui.shell.inspector.title`：工作台 / Workspace
- `gui.shell.untitledChat`：新对话 / New chat
- `gui.shell.stats.tokens`：{tokens} tokens / {tokens} tokens
- `gui.shell.stats.tooltip`：用量 {tokens} tokens · 费用 {cost} / Usage {tokens} tokens · cost {cost}
- `gui.shell.theme.label`：主题 / Theme
- `gui.session.untitled`：新对话 / New chat
- `gui.thinking.shortLabel`：思考 / Thinking
- `gui.composer.shortcut.slash`：/ 查看命令 / / for commands
- `gui.palette.search`：搜索命令、会话或模型… / Search commands, sessions, or models…
- `gui.palette.group.builtin` / `.custom` / `.sessions` / `.models`：内置命令 / 自定义命令 / 会话 / 模型（Commands / Custom commands / Sessions / Models）
- `gui.palette.hint`：↑↓ 选择 · Enter 执行 · Esc 关闭 / ↑↓ navigate · Enter run · Esc close（或拆为 `.hint.navigate`/`.hint.run`/`.hint.close`，二选一，实现者取拆分为佳）
- `gui.dialog.permission.risk.low.hint` / `.medium.hint` / `.high.hint`（可选，风险横条第二行说明：低风险：只读操作 / 中风险：写入或执行命令 / 高风险：可能修改系统或绕过确认；若只显示等级文案可不加）
- `gui.settings.subtitle`：配置模型、外观与权限行为 / Configure models, appearance, and permissions
- `gui.settings.group.about`：关于 / About
- `gui.settings.unsaved`：有未保存的更改 / Unsaved changes
- `gui.settings.group.model.desc` / `behavior.desc` / `update.desc` / `advanced.desc` / `about.desc`（分组说明，可选；建议加 5 个）
- `gui.onboarding.tagline`：在桌面上与你的 coding agent 协作 / Work with your coding agent on the desktop
- `gui.onboarding.point1` / `point2` / `point3`：多模型提供商，一键切换 / 本地工作区与会话持久化 / 多智能体 Orchestrator 协作
- `gui.onboarding.provider.anthropic.desc` / `openai.desc` / `compatible.desc` / `mock.desc`（四张卡片一行描述，见 §6）
- `gui.orch.empty.copyCommand`：复制命令 / Copy command（若复用 `gui.shared.copy` 可省）
- `gui.stats.group.identity` / `.session`：模型与权限 / 会话信息（Token 用量、费用复用 `gui.stats.tokens`、`gui.stats.cost`）

**修改既有 key 的值（不是新增）**：
- `gui.composer.shortcut.palette`：zh `/ 打开命令面板` → `Ctrl+K 打开命令面板`；en `Ctrl+K to open the command palette`
- `gui.shell.sessions`：保留（抽屉/搜索/全量列表标题用「会话」），侧栏分组标题改用新 key `gui.shell.recentSessions`
- `gui.settings.group.model` 等保持现值；`gui.onboarding.title` 值不变（「欢迎使用 1t-code」），新定位句走 `gui.onboarding.tagline`

**实现注意**：新 key 同步加入 `gui_messages.dart` 的 zh/en 表与 `test/i18n_gui_test.dart` 校验；不得重命名既有 key。

---

## 11. 验收清单（改版后逐项核对）

1. 启动即按 `Ctrl+K`、`Ctrl+,`、`Ctrl+B`、`Ctrl+Shift+B` 均有响应（无需先点输入框）。
2. expanded 1280×860 浅/深色：侧栏 272、检查器 320、顶栏 56；主区无重复「1t-code」与汉堡；检查器标题为「工作台」且右侧按钮 tooltip 为折叠/展开。
3. 空态：hero 垂直约 30% 偏上、2×2 示例卡片 hover 抬升、点击回填输入框不自动发送；无 `ActionChip`。
4. 发送「你好，介绍一下你自己」后：右对齐主色气泡、助手 28 头像 + 无框正文；侧栏与顶栏标题变为该消息摘要；`用量` 行显示 `60 tokens` 且 tooltip 含费用；刷新页面列表出现同名新会话不再撞名。
5. 输入区：单张悬浮卡片 r18；左「思考：中」药丸可开菜单切换 5 档；右圆形发送/停止按钮 36；下方细字为 `Ctrl+K 打开命令面板` + `/ 查看命令`，无错误提示。
6. 输入 `/` 斜杠面板悬浮于卡片上方，最多 8 项整行可见、有滚动条，`/stats` 不出现半行裁切。
7. 命令面板 Ctrl+K：宽 640，占位「搜索命令、会话或模型…」，分组清晰，行高 44，滚动条可见，底部快捷键条固定，`/orchestrator` 可达。
8. 对话框：Permission 风险横条（低/中/高三色 + 图标 + 文字）、ModelPicker/ResumePicker 搜索框吸附、行高 44/最小 56、当前徽标；按钮右对齐且不拉伸。
9. 设置页：侧栏/`Ctrl+,`/错误页进入均停在顶部「外观」；六分组导航可跳转；窄 <900 变顶部 chip；底部操作栏 sticky；表单校验与保存/放弃流程不变。
10. 引导页 ≥1000 左 38% hero 分栏，<1000 堆叠；步骤为数字圆点连线；Provider 2×2 卡片；三步校验/跳过/完成落盘行为不变。
11. Orchestrator 激活：主会话/子代理卡片 r14，选中左竖条 + primarySubtle；状态药丸图标+文字；统计页 Token 网格 + 费用大号 mono + 会话复制行。
12. 浅/深/高对比 × 200% 文本缩放无溢出；键盘 Tab 顺序与视觉一致；焦点环 2px 可见；`reduce-motion` 下无脉冲/位移；所有新文案 zh/en 完整；`flutter analyze && flutter test` 通过（更新受影响的 golden/widget 测试）。
