# redesign-v3 — Studio Ink v3「Linear 式紧凑工作台」

> 方向：批评报告推荐的 **B（Linear 式紧凑工作台）+ A 的排版纪律**。依据 `docs/design/critique-v3.md`、`docs/design/research/*.md` 与 `docs/screenshots/{after,before}/real/*.png`。实现 worker 直接照本文改代码；旧文档（redesign-v2 §4.5「助手消息加卡片」等）凡与本文件冲突以本文为准。尺寸单位均为逻辑像素。

## 1. 设计原则（必须体现在代码评审里）

1. **Structure should be felt, not seen**：层级用「表面色阶（canvas → sidebar → surface → surfaceRaised）> 1px hairline > 留白」表达，**不用容器分组**。
2. **卡片预算**：每屏可见卡片 0–1 个。只有浮层（Dialog / 命令面板 / 下拉 / 输入区）允许圆角容器 + shadow；同构列表（会话、设置行、命令、建议、提供方、子代理、待办、指标）一律「无边行 + hover `overlayHover` + hairline 分隔」。
3. **border 与 shadow 不叠加**：内嵌分组只 hairline 零阴影；浮层只阴影（或仅 hairline）二选一；高对比主题一律零阴影、2px 边框。
4. **主色克制度**：实心 `primary` 面积 ≤1.5%，每屏实心主按钮 ≤1 个且不常驻侧栏；其余主色只做 2px 指示条、单色图标、文字链；hover/focus/选中用 overlay / tonal 底。
5. **圆角三档**：容器 16（浮层/输入区）/ 12（稍小浮层、代码块、卡片型容器）/ 行 8（列表行、按钮、输入框）/ 药丸 `radiusFull` 仅纯文本标签。删除 14/20 圆角（`radiusMd` 14 改语义为「行 8」，新增 `radiusContainer 16`，见 §2）。
6. **高信息密度 + 清晰字阶**：线性/IDE 密度，行高 32–44；层级靠字号/颜色/字重（w600 封顶，中文避免 w500 表达层级），不靠超大黑体；正文 14、meta 12、section 15、页题 20–24。
7. **动效克制**：hover/focus/选中 150ms `easeStandard`，不做位移缩放；`disableAnimations` 全为 0。

## 2. 全局参数与令牌

- **三栏**：侧栏宽 264（min 220 / max 300，可拖拽）；检查器宽 `min(窗口×0.30, 320)`，折叠保留 44 图标轨或完全隐藏，折叠态持久化；主区居中列 `maxWidth 720`、正文块 `maxWidth 660`（CJK ≈ 40 字）；主区左右留 ≥24。
- **底色**：主区 `canvas`；侧栏 `sidebar`（浅色比 canvas 略深，深色比 canvas 略浅一档）+ 右侧 1px `borderHairline`；顶栏 52 高，底 1px `borderHairline`，背景 `canvas`（不透明、不模糊）。禁止 `BackdropFilter` 于常驻区。
- **圆角/尺寸**：容器 16，稍小 12，行 8，药丸 9999；控件高 small 32 / medium 36 / large 40/44（按钮 40，输入 36–40，图标按钮视觉 36 命中 44）；图标 16/18/20，单色 `textMuted`，选中才 `primary`，**装饰性圆形图标底全部删除**。
- **字体**（修 P0）：`AppTokens.fontSans` 拆为 `fontSansText = ['Segoe UI Variable Text','Segoe UI','Microsoft YaHei UI']`、`fontSansDisplay = ['Segoe UI Variable Display',...同上]`、`fontSansSmall = ['Segoe UI Variable Small',...]`；`app_theme.dart` 的 `_style`：size ≤12 用 Small，≤16 用 Text，≥20 用 Display；等宽统一 `fontMono.first` + `fontFamilyFallback: fontMono.skip(1)`（删除所有 `fontMono.join(',')` 与 `'monospace'` 字面量：`_onboarding_hero.dart:25`、`_onboarding_steps.dart:182,250`、`_permission_parts.dart:89`、`info_dialog.dart:124`、`model_picker_dialog.dart:190`、`permission_dialog.dart:185,310`、`slash_palette.dart:330,348`）。所有数字（时间/耗时/计数/token/费用）样式加 `FontFeature.tabularFigures()`，在 `app_theme.dart` 的数字 text style 或共享 `AppTokens.monoStyle` 中统一。
- **字阶**：meta 12/17 w400 muted；body 14/22 w400；strong 14/20 w600；section 15/22 w600；title 20/28 w600；display 24/32 w600（仅空态/引导/页题各 1 处）。全屏竞争性 w700 ≤1，且不用 w700（最大 w600）。
- **间距**：4 基元；组内 8、行内 12、同组行间 0（hairline 分隔）、组间 32、页面级 48。
- **新增/调整令牌**（`app_tokens.dart`）：`radiusContainer => 16`、`radiusRow => 8`（保留 `radiusSm 8 / radiusFull 9999`，把 `radiusMd` 改为 8、`radiusLg` 改为 16 以免漏改）；不新增颜色令牌。深色校准（`app_tokens_themes.dart` `_darkTokens`）：`canvas #0A0E13`、`sidebar #0D1219`、`surface #121922`、`surfaceRaised #18212C`、`borderHairline #263242`、`borderSubtle #1C2634` 保持；`primary` 实心面积小故保留 `#22D3EE`，但 `primaryOn` 用 `#04222B`，禁止大面积 `primarySubtle`；`chatUserBubble #0F3442` 可降到 `#12303C` 低饱和；`overlayHover 0x12E7EEF7`、`overlayActive 0x1AE7EEF7` 保留。**主题切换重建缺陷**：确认 `MaterialApp` theme 由控制器状态驱动并 `AnimatedTheme` 或直接换 `ThemeData`，添加色盲可区分的状态图标（见 a11y）。
- 三态齐全：每可点行/按钮有 hover(`overlayHover`)、active(`overlayActive`)、focus(`FocusRing` 2px offset 2) 与 selected（`sidebarActive`/`primarySubtle` + 2px 左侧条）；禁用用 `textDisabled/bgDisabled`。

## 3. 逐屏规格（每屏写「删除/改为什么」）

### 3.1 外壳 / 侧栏（`sidebar_nav.dart`、`sidebar_bar.dart`、`sidebar_common.dart`）
- 删除：实心主色「+ 新建会话」大按钮、白底搜索框卡片、`heroSurface` 类容器、侧栏底部三段主题控件、`.join(',')` 字标字体。
- 品牌行：36px 高，24px 圆角方块 `primary` 底 + `1t` 白字（mono、w600、13）+ 名称 14 w600；无气泡、无阴影；下方 1 行 cwd meta 12 muted 单行省略（tooltip 完整值）。
- 新建会话：36 高、全宽、无描边 tonal 行（`overlayHover` 悬停，圆角 8，左侧 16 线性 `add` 图标 + 13 w500 文本，主色文字或 `text`）；不常驻实心主色。
- 搜索：32 高细线输入行（无框底，底 1px `borderHairline`，左 16 搜索图标 + 13 muted 占位「搜索会话」），聚焦显示 2px `focusRing` 底线/底；或仅图标触发展开。
- 分组标题「最近会话」12 w500 `sidebarTextMuted`，右侧「全部会话…」改为 28×28 图标按钮（`Icons.unfold_more`/`search`，tooltip「管理会话」）或删除；保留 Key `session-empty-new`、`session-list-retry`。
- 会话行（`session_drawer.dart` `_SessionRow`）：高 38–40，padding 水平 12、左内缩 4，无卡片/无描边/无阴影；hover `overlayHover`；选中 `sidebarActive` 整行底（圆角 6 内缩）+ 左侧 2px `primary` 竖条 + 勾选 14 图标（不只是颜色）；标题 13/14 w500 单行省略，副标题（时间 · 模型）12 muted；保留 `Key('session-item-…')`、`session-running-dot`。
- 底部区：上方 1px `borderHairline`；扁平 32 高图标行：待办、用量、设置（图标 18 + 文本 13，hover overlay）；主题为单个图标按钮循环切换（三态图标：system/light/dark，tooltip 当前态）；最底连接状态 = 状态图标（形状区分）+ 弱色文字 12（已连接/连接中/未连接引擎/连接失败），不只绿点。

### 3.2 顶栏（`top_bar.dart`）
- 删除：4 个描边胶囊（mock-1 / default / 中 / 设置）与重复的「default」。
- 结构：高 52，左：标题 15 w600 单行省略 + 副标题 12 muted（`cwd · 模型` 或相对时间，tooltip 完整）；右：3 个扁平按钮（`模型名` icon 16 + 文本 13、`权限模式本地化名` icon 16 + 文本 13、`思考：中` icon 16 + 文本 13），高 32，圆角 8，无描边无底，hover `overlayHover`，间距 4；检查器折叠 `»` 用 36×36 `AppIconButton` 带 tooltip/aria。状态仅用弱色文字/点，不做花哨徽章；当前模式显示本地化名称（如「标准」）而非配置 id `default`。保 Key：顶栏按钮测试若有按文本查找，保持中文可见文本（模式/模型/思考）不变。

### 3.3 对话区空态（`chat_view.dart` `_EmptyState`、`_SuggestionCard` 重写为 `_SuggestionRow`）
- 删除：4 张 2×2 白卡（`_SuggestionCard` 的 Container/阴影/圆底图标）、48px 圆底图标、30px w700 大标题、重复的「Enter 发送」副标。
- 居中标题 24 w600「开始新的对话」（或「今天想改点什么？」）；副标题 14 muted 一行（`gui.chat.empty.body` 新文案）；整体垂直位置约 22–28%（用 `Align(alignment: Alignment(0,-0.45))` 或 padding 比例），窄高屏可滚动。
- 建议：单列 4–6 条行，maxWidth 560，行高 40；左 16 线性图标 `textMuted` + 文本 14 + 右侧 `↵` 12 muted（hover 显）；行间 1px `borderSubtle` 左右内缩 12；hover `overlayHover`；点击直接填入/发送不变。保留 `Key('chat-suggestion-1..4')`。
- 空态图标：删除 60 圆底；顶部可放 16 线框图标或 28 字标小标记；底部不重复快捷键行（已合并到输入区下方一条）。
- 无会话文案：副标题下 12 muted「按 Ctrl+N 新建会话」仅在无历史时出现一次。

### 3.4 对话消息（`chat_view.dart`、`message_tile.dart`、`thinking_panel.dart`、`tool_card.dart`、`code_block.dart`、`markdown_view.dart`）
- 删除：`_assistantCard`（`chatAssistantSurface` 背景/边框/阴影/圆角）、「用户消息/助手消息」说明书标签、`_maxBubbleWidth=560` 作助手上限、工具卡外层 12 圆角卡片与阴影。
- 列表项外包 `Align + ConstrainedBox(maxWidth: 720)`；助手正文 `MaxWidth 660`，直接铺 `canvas`，行高 1.6，段间距 12，标题 18/16（非 20 w700），代码块/表格可占满 660。
- 助手消息首行：24px 圆角方块 `primarySubtle` 底 + `1t` mono 12 `primary`，或 18 线性图标；名称「1t-code」13 w600 `text`；副 meta 12 muted（模型名 · 时间，时间默认极弱或 hover 显）；末尾 hover 操作条：复制/重新生成 16 图标，低对比。用户消息：右对齐气泡 `chatUserBubble` 底、圆角 14（右下 4）、padding 10/14、无描边无阴影、宽 `min(0.72×可用, 520)`、文本用 `chatUserText`；时间仅在 hover 气泡上方 12 muted；复制图标 hover 显。
- 消息间：28px 留白；仅在有工具/思考的长回合左侧可加 2px `borderHairline` 竖线，不每条画线。
- 思考块（`thinking_panel.dart`）：单行 32 高无边框行「◈ 已思考 4.2s ▾」12–13 muted（进行中「正在思考… 3s」+ 三点动画）；展开为左侧 2px `borderHairline` 竖线 + 13/1.55 `textMuted` 文本，背景不套卡（可 2% 着色）；无思考块不占位。
- 工具调用（`tool_card.dart` 重写为行式 `_ToolRow`，保留 `ToolCard` 公开构造与语义）：折叠单行 32–36 高：状态图标 16 + 工具名 mono 13 + 摘要 mono/body 单行省略 + 右侧状态文字/耗时 12 muted（tabular）+ chevron；hover `overlayHover` 圆角 8；失败左侧 2px `danger` 竖线 + 文字 `dangerText` 且**默认展开**；展开区：顶部 1px `borderHairline`，输出/diff 用 `codeBackground` 底（无圆角大卡，可底部 8 圆角或全宽），最大高 280 内滚动 + 复制/重试。**保持 D-01/D-10 修复**：`MessageTile` 仍渲染 `ToolItem` 分支；头部单一 `FocusableAction` 语义 `label: '<名称> <摘要>, <状态>'`，排除子语义；保注释中的工具状态五态图标+文字（灰度可辨）与 `tool-copy` Key；组件测试 `tool_card_test.dart` 的 D-10 断言须继续通过。
- 错误（`MessageTile` error / 流式中断）：行内条——左侧 3px `danger` 竖线 + 16 警示图标 + 标题「回复中断」14 w500 + 原因 13 `dangerText` + 右侧文字按钮「重新生成」(`Key('chat-error-retry')`) / 复制错误；不用红卡。info 消息：居中 12 muted 行（时间 · 提示）。
- 代码块（`code_block.dart`）：`codeBackground` 底、圆角 8（可 12）、1px `borderSubtle` hairline、**无阴影无厚外框**；头栏 36 高：语言标签 11 大写 muted 左、复制按钮 28 右（带 2s「已复制」）；等宽 12.5–13/1.5，不折行，横向滚动。行内代码 0.85em mono + `codeBackground` + 3 圆角。

### 3.5 输入区（`composer_bar.dart`、`_composer_views.dart`、`slash_palette.dart`、`thinking_selector.dart`）
- 删除：外层圆角 20 + shadowMd + 内层带描边 `TextField` 的双层框、描边「思考：中」药丸、两行分散快捷键提示（`composer-palette-hint`/`composer-slash-hint` 合并）。
- 容器：与内容列同宽（maxWidth 720）水平居中贴底，外边距 16–20；`surface` 底 + 1px `borderHairline` + 圆角 16 + 仅 `shadowSm`（或仅 border 无阴影）；聚焦只用 2px `focusRing`；**高度随内容 auto-grow**（min 1 行，max 6 行）；保 `Key('composer-card')`。
- 文本域：`InputDecoration` 全去 border/filled（`border: InputBorder.none`、`filled: false`），padding 12/14，placeholder 13–14 muted（新文案）；保 `Key('composer-input')`。
- 工具条（容器内底部一行，高 36–40）：左：`＋ 命令` 扁平按钮或思考 `思考 · 中 ▾` 扁平文字按钮（无描边，hover 底，圆角 8；保 `Key('thinking-dropdown')`、`thinking-menu`、`thinking-option-*`）；可选模型短名按钮（仅检查器/顶栏重复时可不放）。右：快捷键提示弱化 12 muted（窄宽 <840 隐藏）+ 发送/停止圆形 36（空闲文本非空时 `primary` 实心，空时 disabled 弱底；流式中变停止方块，tooltip「停止生成 (Esc)」）；保 `Key('composer-send')`。
- 下方 1 行合并 meta（12 muted，居中或容器左对齐）：`Enter 发送 · Shift+Enter 换行 · Ctrl+K 命令面板 · / 斜杠命令`（zh/en 由 i18n 提供），合并替代原两行；保 `composer-palette-hint` 或新 Key `composer-hints`（测试若查找旧 Key 则保留一个 `composer-palette-hint` 挂在合并行）。
- 附件/排队 chip：28 高行内 chip（`codeBackground`/`overlay`，无重描边）+ ×；排队显示「排队 N 条」chip 在文本域上方。
- 斜杠面板（`slash_palette.dart`）：浮层 `surfaceRaised` + `shadowLg` + 圆角 12 + 1px `borderHairline`（浮层允许阴影，但不同于命令面板可只选其一：此处仅阴影 + 细边 OK）；行高 40，选中行 `primarySubtle` + 左 2px `primary`，内缩 8、圆角 8；`/help` 等名用 `fontMono.first` fallback；保 `Key('slash-palette')`、`slash-tile-*`。
- 错误条（`composer-error`）：行内 danger 文本 + 竖线 + 关闭 `composer-error-dismiss`。

### 3.6 命令面板（`command_palette.dart` `CommandPaletteOverlay`）
- 删除：780 宽、2px 青描边搜索框、选中行出血到边、每行相同终端图标、「内置」裁切标签。
- 面板：宽 `min(窗口×0.62, 600)`（min 560），距顶 15%，最大高 ≤ 60% 视口；`surfaceRaised` + `shadowLg` + 圆角 16 + 1px `borderHairline`（浮层唯一容器）；遮罩 `overlay`。
- 搜索行：高 48，无框，底 1px `borderHairline`，左 18 搜索图标 + 文本 14（focus 由整行光标表达，不加描边）；占位「搜索命令、会话或模型…」。
- 列表：左右 padding 8（滚动条不压文字），行高 44，圆角 8，行间距 0；行 = 左侧 16 图标按类型区分（命令 `/` mono 文本、会话线性图标、模型图标）或删除图标仅用 mono 命令名；名称列固定 120 mono 13；描述列 13 muted 单行省略；右侧来源标签列固定宽 56 + 右 padding 12：**内置命令不显示标签**，仅 Custom/Skill 显示 11–12 muted 文本（或 11 药丸）；选中行 `primarySubtle` + 左 2px `primary`（内缩在 8 padding 内）；hover `overlayHover`；快捷键若有显示 kbd 键帽（4–6 圆角、1px 低对比边、12）。
- 分组：标题 11–12 muted w500（内置命令/自定义命令/会话），组间距 8–12；空查询分组「最近使用 → 命令 → 会话 → 模型」；无结果文案 + 两个动作。保 Key/测试查找的文本（`/help` 等）。
- 底部提示条：高 36，上 1px `borderHairline`；左「N 条命令 · M 个会话」（12 muted），右 `↑↓ 选择 · Enter 执行 · Esc 关闭`（12 muted，带 ` · ` 分隔）。

### 3.7 检查器「工作台」（`inspector_panel.dart`、`orchestrator_panel.dart`、`_orch_*.dart`、`_agent_card.dart`、`_todos_view.dart`、`_stats_view.dart`、`_stats_cards.dart`）
- 删除：分段控件白卡外描边+阴影、空态圆底图标 + 20 粗标题 + 描边命令胶囊 + default 胶囊、子代理卡、4 张统计卡（`_MetricCard`/`_GroupCard`/`_TotalMetric` 改为定义列表）。
- 顶栏：高 44，左标题「工作台」12 w500 muted（meta 风格）；分段切换 `子代理 / 待办 / 用量` 扁平：无外框，选中 2px 下划线 `primary` + 文本 `text` w600，未选 muted w500，高 32；分隔用底 1px `borderHairline`；保留 Tab 语义（selected、←/→/Home/End、liveRegion）。
- 空态：左对齐（与列表左缘 16 对齐）；18–20 线性图标 `primary`/muted（无圆底）；标题 15 w600「尚未开启多智能体模式」；说明 13 muted ≤2 行；单行命令 chip：`codeBackground` 底 + 圆角 8 + mono 12.5 `/orchestrator <愿望>` + 28×28 复制按钮（`Key('orch-empty-copy')`、`orch-empty-command`）；删除 default 胶囊（顶栏或输入区已有）。
- 子代理：列表行 44–52，hairline 分隔，选中行 `primarySubtle` + 左 2px `primary`；状态 = 图标形状 + 文字 12（已完成/运行中/排队中/待授权/失败，短词 2–4 字）而非大 card；保留 `ValueKey('orch-agent-…')`、`orch-main-card`、`orch-exit-btn`。
- 统计：两列定义列表（label 12 muted 左、value mono/tabular 13 右，行高 32，行间 1px `borderSubtle`），token/费用/耗时用 tabular；保 `Key('stats-copy-…')`。
- 待办：行列表 32–36 高，状态图标 16（形状区分）+ 文本 13，完成项 muted 删除线；进度语义「已完成 N 项，共 M 项」。

### 3.8 设置页（`settings_page.dart`、`_settings_cards.dart`、`_settings_fields.dart`、`_settings_widgets.dart`、`_settings_nav.dart`、`_settings_support.dart`、`_settings_actions.dart`）
- 删除：每组白卡外框/阴影（`_SettingsSection` 的 SurfaceCard 包裹）、卡内描边输入套卡、左侧导航垂直居中、页头版本号、`default · 每次确认` 原始 id、常驻保存栏、权限模式整块描边卡。
- 结构：顶栏 52（返回图标按钮 36 + 标题 20 w600「设置」+ 副标题 13 muted），底 1px `borderHairline`，不显示版本号（移至「关于」）。
- 左导航：宽 200，顶部对齐内容首组标题（距顶 24），项高 36、圆角 8，选中 `sidebarActive` 或透明底 + 左 2px `primary` 竖条 + 文本 `text` w600，未选 muted w500；hover `overlayHover`；保 `Key('settings-nav-${group.id}')`。
- 右内容：单列 `maxWidth 720`，padding 24/32；分区 = 标题 15 w600 + 说明 12–13 muted + 下留 8；行式表单 label 左（14 w500，可选 12 muted 说明）/ 控件右（固定宽列，如 320 输入框，右对齐一致）；行高 min 48–56，行间 1px `borderSubtle` 左右内缩 0 或 12；组间 32。
- 控件：输入框 320 宽（窄屏 `Flexible`）、高 36–40、圆角 8、`surface` 底 + 1px `borderHairline`（hover `border`，focus 2px `focusRing`），无阴影；保 `Key('settings-field-$field')`、`settings-error-$field`、`settings-switch-*`、`settings-theme-*`、`settings-language-*`、`settings-permission-*`、`settings-scroll`、`settings-save-error`。分段控件：无外轨描边（或仅底 hairline + 选中 2px 下划线/`primarySubtle` 圆角 8 内块），高 32；开关不改语义。权限模式：单选行列表（每行 44–52：radio + 本地化名称 w500 + 一行说明 12 muted），选中 `primarySubtle` + 左 2px `primary`，无整行描边。
- 保存语义：主题/语言/外观即时生效不写「保存」；其余字段保留草稿模型但底部保存栏**仅 dirty 时出现且 sticky**（`surface` 底 + 上 1px `borderHairline`，零阴影）：左「● 有未保存更改」12 `warningText`，右「放弃」文字按钮 + 「保存更改」唯一实心主按钮；切分组/返回时若 dirty 弹确认（默认焦点在继续编辑/取消）。

### 3.9 引导页（`dialogs/onboarding_screen.dart`、`_onboarding_hero.dart`、`_onboarding_steps.dart`、`_onboarding_parts.dart`）
- 删除：左侧 `heroSurface` 546 宽大卡（圆角+描边）、右下 2×2 白卡+阴影+圆底图标、连线穿过圆点的 stepper、角落版本号大块。
- 整页 `canvas` 布局：顶部左上字标 24 方块 + 「1t-code」13 w600 + 右侧「稍后设置」ghost 按钮（`Key('onboarding-skip')`，保证可跳过进入主界面）；底部左下版本号 12 muted。
- 中间单列 `maxWidth 560` 水平居中、垂直偏上（约 18vh 顶距，可滚动）：步骤条 = 3 段「01 选择提供方 — 02 模型与端点 — 03 API Key」，数字小圆点 20（当前 `primary` 实心/或 `primary` 描边白底，已完成 `primary` + 对勾，未来 `stepInactive`），连线 1px 仅在节点之间，文字 12（当前 `text` w600，其余 muted）；标题 24 w600；副标题 13–14 muted。
- 提供方：单列单选行列表（替代 2×2 卡）：每行高 52，radio + 名称 14 w600/500 + 一行 desc 12 muted（右侧或名称下方），行间 1px `borderHairline`（内缩 12），选中行 `primarySubtle` 底 + 左 2px `primary` 竖条（无整行描边），hover `overlayHover`；保 `ValueKey('onboarding-provider-…')` 与 ↑↓ 键盘导航。
- 输入框：高 40、圆角 8、`surface` 底 + 1px `borderHairline`（focus `focusRing`），`Key('onboarding-model')`、`onboarding-base-url`、`onboarding-api-key`、`onboarding-key-toggle`；`fontMono` 修为 first+fallback。
- 底部按钮：左「上一步」ghost（`onboarding-back`，首步隐藏）+ 右主按钮 `primary` 唯一实心（`onboarding-next` / `onboarding-finish`，强动词：如「继续：模型与端点」/「完成设置」）；步内留白组间 24。
- 窄屏（<720）：左右 padding 24，步骤条标签缩短/仅数字，列表与输入自适应全宽。

### 3.10 弹层（`dialogs/*`、`shared/app_dialog.dart`）
- 允许有阴影与圆角的地方：Dialog（`surfaceRaised` + `shadowLg` + 圆角 16 + 1px hairline，宽 ≤560）、命令面板、模型选择、恢复会话、权限、提问、信息。遮罩 `overlay`。
- 内部同样行式列表：选项/模型/会话/问题行 44–48 高，hairline 分隔，选中 `primarySubtle` + 左 2px `primary`（无嵌套卡、无描边 pill）；搜索行无框底 hairline。
- 头部简洁：标题 16–18 w600 + 一行 13 muted 说明；去掉大号圆底图标（需要时 20 线性内联）；保 `_dialog_shell.dart` 的 APG 语义（首焦点最安全操作、Tab 闭环、Esc、焦点归还、`scopesRoute`）。
- 按钮：扁平 ghost/secondary + 唯一主按钮；危险操作 `danger` 变体；保持 `permission-*`（allow-once/allow-always/deny/queue/risk-banner/expansion）、`question-*`、`model-*`、`resume-*`、`info-copy/info-close` Keys。权限风险条 = 左 3px 竖线 + 图标 + 文本，不用整卡。

## 4. 共享基元（`shared/`、`theme/`）
- `SurfaceCard`：保留公开参数；默认无阴影；新增 `bordered = true`；`elevated` 仅浮层用，且 `bordered=false` 时才允许阴影（内部断言不叠加）；`radius` 默认 `radiusContainer` 16；`selected` 仍 `primarySubtle` + `primary` 1px（高对比 2px）。规格：行/面板/设置区不再使用 SurfaceCard。
- `StatusBadge`：更轻——删除描边，仅弱底（`*Subtle`）或纯文本 + 状态图标 + 文本 12（2–4 字）；保留语义与五态图标/文字。
- `AppButton`：圆角 8（不是 14）；尺寸高 small 32 / medium 36–40 / large 44；primary 实心仅每屏 ≤1；secondary 无描边或 `borderSubtle` 1px，hover `overlayHover`；ghost 无底 hover overlay；danger 实心仅破坏性确认。`AppIconButton`：视觉 36 / 命中 44，圆角 8/圆形均可，保持 tooltip 必填。`FocusRing` 2px（高对比 3px，偏移 2，画在 clip 外层）。`state_views.dart` 加载骨架：行式骨架块（圆角 4–8，无卡感），错误/空态行式 + 重试按钮。

## 5. 修复清单（来自调研 + 缺陷；P0 必须本轮完成）

| 级别 | 项 | 位置 / 做法 |
| --- | --- | --- |
| P0-1 | `fontMono.join(',')` 无效 | 8 处改 `fontFamily: AppTokens.fontMono.first, fontFamilyFallback: AppTokens.fontMono.skip(1).toList()`；`slash_palette.dart` 的 `'monospace'` 同改；`fontSans` 三档（Text/Small/Display）按 size 选族 |
| P0-2 | 数字 tabular | 全项目耗时/时间/计数/token/费用/进度加 `FontFeature.tabularFigures()` |
| P0-3 | 去卡片与去 border+shadow 叠加 | 按 §3 逐屏删容器；验收：同时有 border 与 boxShadow 的可见容器 = 0（浮层仅阴影+可选 hairline 视为阴影容器，不叠加同组阴影+粗边） |
| P0-4 | 命令面板裁切 | 宽 `min(0.62w, 600)`、行高 44、右侧标签列固定 56 + padding 12、内置不标标签；滚动条不压文字；底部计数带单位 |
| P0-5 | 工具行式改造保 D-01/D-10 | `tool_card.dart` 重写渲染但保持 `ToolCard` 类/构造、`MessageTile` ToolItem 分支、头部单语义 label、五态图标+文字、`tool-copy` Key；跑 `test/shared/tool_card_test.dart`、`test/ui/chat_test.dart`、`test/ui/chat_view_test.dart`、`test/functional_a11y/semantics_test.dart` |
| P0-6 | 深色主题校准 | 主题切换真实生效（`_darkTokens` canvas/sidebar/surface 分层、hairline 可见、primary 不大面积），截图亮度 < 0.25；重拍 `06-chat-dark`、`03-chat-reply-light`（注入 mock 回复+工具+代码块） |
| P0-7 | 输入区双层框 | `_composer_views.dart` 内 `TextField` 去 border/filled，外容器唯一；保所有 `composer-*` Key |
| P0-8 | 三态与焦点 | 所有行/按钮 hover/active/focus/selected 齐全，`FocusRing` 不被 clip 裁切；高对比 2px 边、零阴影；200% 文本无 overflow（禁用固定高度） |
| P1-9 | 文案改进 Top 10（i18n worker 执行，zh/en 成对；详见 `research/a11y-copy.md` §3） | ① `gui.chat.empty.body` → 输入问题或粘贴代码，或从下方选择示例 / Ask a question or paste code, or pick an example below ② `gui.composer.placeholder` → 输入消息，输入 / 使用命令 ③ `gui.composer.placeholder.orchestrator` → 输入任务愿望，输入 / 使用命令 ④ `gui.composer.shortcut.palette` → Ctrl+K 命令面板 ⑤ `gui.palette.hint.*` → 合并为 `↑↓ 选择 · Enter 执行 · Esc 关闭`（en `↑↓ to navigate · Enter to run · Esc to close`） ⑥ `gui.palette.group.builtin` en → Built-in commands ⑦ `gui.slash.empty` → 没有匹配的命令，按 Esc 关闭 ⑧ `gui.thinking.shortLabel` → 思考：中 / Thinking: Medium；`gui.thinking.off` → 不思考；`gui.stats.thinking_level`/`gui.cmd.thinking.usage` → 思考强度 ⑨ `gui.chat.error.title` → 回复中断；`gui.chat.error.retry` → 重新生成；`gui.dialog.permission.allowAlwaysHint` → 选择后，此规则将保存到 .1t-code/settings.local.json ⑩ `gui.orch.status.queued/done/waiting_permission` → 排队中 / 已完成 / 等待权限确认；`gui.orch.badge.count` → {count} 个子代理；`gui.shell.connection.disconnected/error` → 未连接引擎 / 连接失败；`gui.settings.permissionMode` 选项显示本地化名称（如 标准（每次确认）/ Default (ask every time)），不再暴露 `default` id；`gui.onboarding.point1` → 多个模型提供商，随时切换。文案规则：数字/英文与汉字间空格、`…` 单字符、快捷键 ` · ` 分隔、状态徽标 2–4 字 |

## 6. 实现分工（7 worker，文件所有权互斥；跨文件改动只通过 §4 基元）

| worker | 拥有文件 | 必保公开构造/Key |
| --- | --- | --- |
| W1 theme/shared | `theme/app_tokens.dart`、`app_tokens_themes.dart`、`app_theme.dart`、`app_theme_*.dart`、`shared/surface_card.dart`、`app_button.dart`、`status_badge.dart`、`focus_ring.dart`、`state_views.dart`、`code_block.dart`、`app_dialog.dart` | `SurfaceCard/SurfaceCard(selected,elevated,radius)`、`AppButton(variant,size,icon,loading,autofocus)`、`AppIconButton`、`StatusBadge`、`FocusRing`；新增 `radiusContainer/radiusRow`、`fontSansText/Small/Display` |
| W2 shell/sessions | `features/shell/{app_shell,top_bar,sidebar_nav,sidebar_bar,sidebar_common,sidebar_rail,inspector_panel,shell_overlays,shell_dialogs,app_shell_actions}.dart`、`features/sessions/session_drawer.dart` | `SidebarNav/SidebarBar/SessionList/SessionDrawer` 构造不变；`session-item-*`、`session-empty-new`、`session-list-retry`、`session-running-dot`、`session-drawer-*` |
| W3 chat/tool/markdown | `features/chat/{chat_view,message_tile,thinking_panel}.dart`、`shared/tool_card.dart`、`shared/markdown_view.dart` | `ChatView/MessageTile/ThinkingPanel/ToolCard` 构造与回调；`chat-list`、`chat-suggestion-1..4`、`chat-error-retry`、`chat-jump-to-latest`、`chat-view-focus`、`tool-copy`、D-01/D-10 语义 |
| W4 composer/palette | `features/composer/{composer_bar,_composer_views,slash_palette,thinking_selector}.dart`、`features/shell/command_palette.dart` | `ComposerBar`、`SlashPalette(item 构造)`、`SlashPaletteItem`、`ThinkingSelector`、`CommandPaletteOverlay`；`composer-card/input/send/error/error-dismiss/palette-hint`、`thinking-dropdown/menu/option-*`、`slash-palette/slash-tile-*` |
| W5 dialogs/onboarding | `features/dialogs/*`（含 `_onboarding_*`、`onboarding_screen.dart`、`model_picker_dialog.dart`、`resume_picker_dialog.dart`、`permission_dialog.dart`、`question_dialog.dart`、`info_dialog.dart`、`_dialog_*`、`_permission_parts.dart`、`_resume_parts.dart`、`_model_parts.dart`） | `OnboardingScreen`、各 Dialog 构造/回调；`onboarding-provider-*`、`onboarding-model/base-url/api-key/key-toggle/back/next/finish/skip`、`model-*`、`resume-*`、`permission-*`、`question-*`、`info-copy/info-close` |
| W6 settings | `features/settings/{settings_page,_settings_support,_settings_cards,_settings_fields,_settings_widgets,_settings_nav,_settings_actions}.dart` | `SettingsPage` 构造；`settings-scroll/save-error/nav-*/field-*/error-*/switch-*/theme-*/language-*/permission-*` |
| W7 orchestrator + i18n 文案 | `features/orchestrator/*`、`lib/src/i18n/gui_messages.dart`（仅 §5 P1-9 十条 zh/en） | `OrchestratorPanel/TodosPanel/StatsPanel/StatsContent/TodosContent/OrchContent`；`orch-exit-btn`、`orch-main-card`、`orch-agent-*`、`orch-empty-copy/command`、`stats-copy-*`；i18n 只改文案值不改键名 |

> 公共约定：不删除任何现有 Key 名称；需要新 Key 用 `v3-` 前缀并同时在测试中引用；不使用第三方包；字体只用 `AppTokens` 常量；颜色只用 `context.tokens`。

## 7. 验收清单（改版后截图逐项核对）

1. **卡片预算**：引导页 0；设置页 0；工作台 0；主界面空态 1（仅输入区浮起容器）；命令面板 1（面板本身）；对话回复态 1（输入区；代码块/工具输出为内凹 tonal 块不计卡）。
2. **border + shadow 叠加** = 0；列表/面板/设置区/侧栏/助手消息零阴影。
3. **主色实心面积** ≤1.5%（浅色 `#0B7D99` 像素统计），每屏实心主按钮 ≤1 且不在侧栏常驻。
4. **层级**：每屏 w700 元素 ≤1（预期 0）；最大字号 ≤24（引导可 30）；存在 15–16 中间档；无 30px 粗黑空态标题。
5. **圆角**：可见圆角档 ≤3（8/12/16，药丸仅文本标签）；同一语义（如当前模式）一屏仅出现 1 次。
6. **留白**：空态视觉重心 22–42% 视口高；无 60% 空置大容器；间距使用 ≥3 种不同值（8/12/16/24/32）。
7. **图标**：100% 单色线性；装饰性圆底 = 0（条目头像/字标除外）；每屏图标 ≤ 合理数量且同类同风格。
8. **文案**：同一操作提示一屏 ≤1 次；无 `default` 等原始 id；无 `...`（用 `…`）；状态词 ≤4 字。
9. **截图真实性**：`06-chat-dark.png` 平均亮度 < 0.25 且与浅色不同；`03-chat-reply-light.png` 为应用内回复态（含工具行 + 代码块）；无浏览器界面。
10. **a11y 不退化**：`flutter test` 全绿（含 `functional_a11y/semantics_test.dart`、对比度/键盘流测试）；正文对比度 ≥4.5:1、控件边框/焦点环 ≥3:1、焦点环 2px 可见不被裁切；高对比 2px 边零阴影；200% 文本 600/1200 宽无 overflow；减少动效无位移动画。
11. **三测**：`flutter analyze` 无新增告警；`test/shared/tool_card_test.dart`、`test/ui/chat*_test.dart` 通过；重抓 `after/real` 全量截图并与 `before/real` 做前后对比存档于 `docs/screenshots/after/v3/`。
