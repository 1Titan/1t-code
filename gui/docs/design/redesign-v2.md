# 1t-code GUI 视觉改版说明 v2 — Studio Ink（墨蓝工作室）

- 日期：2026-12-28
- 角色：redesign-design（只写 `gui/design/tokens.json`、`gui/docs/design/tokens.md`、`gui/docs/design/redesign-v2.md`）
- 关联文档：[tokens.md](tokens.md)（v2 令牌表 + 对比度实测）、[tokens.json](../../design/tokens.json)、[real-automation.md](../../test-parts/real-automation.md)
- 改版前证据：`gui/docs/screenshots/before/real/*.png`（11 张真实窗口截图）与 `gui/docs/screenshots/before/golden/*.png`（14 张 golden）
- 约束：保持 Material 3 Expressive 单一基线；WCAG AA（正文 ≥4.5:1、非文本/边框/焦点 ≥3:1）；无紫蓝渐变模板感；不引入硬编码色值（实现只走令牌字段）；不新增依赖

---

## 1. 现状问题诊断（基于改版前真实截图）

### 1.1 逐条对照 shot-real 的 8 条观察

| # | shot-real 观察 | 截图证据 | 根因定位 | v2 处理 |
| --- | --- | --- | --- | --- |
| 1 | 命令面板占位文案错用为「搜索模型」 | `05-palette.png` | `features/shell/command_palette.dart:330` 复用了模型弹窗的 i18n key | 文案改为「搜索命令、会话或模型…」；同时修正 key 语义（i18n 新增 `gui.palette.search`） |
| 2 | 命令面板默认列表底部硬截断（`/stats` 半行） | `05-palette.png` | 列表容器高度固定、无渐隐提示 | 列表区加底部 24px 渐隐（surfaceRaised → 透明）+ 首尾滚动留白 space.3；面板最大高度随窗口约束（`min(560, 可用高度-96)`），条目更紧凑（meta 副标题），默认完整露出 9–10 项 |
| 3 | 全局快捷键依赖焦点（启动后 Ctrl+K / Ctrl+, 无响应） | `04a-ctrl-comma-probe.png` | Shell 根无 autofocus FocusScope | 非视觉但同属改版：Shell 根 `Focus(autofocus: true)` + `Shortcuts/Actions`，保证窗口激活即可用；不改变外观 |
| 4 | 设置页通过 Ctrl+, 打开时滚动位置停在中段 | `04-settings.png` 对应探索记录 | 共享 ScrollController / 初始偏移 | `settings_page.dart` 使用独立 `ScrollController` 并在进入时 `jumpTo(0)`（或 `PageStorageKey` 隔离） |
| 5 | 检查器标题显示 tooltip 文案「折叠或展开检查器」 | `02/03/06` 右上角 | `inspector_panel.dart` 把顶栏开关 tooltip key 当面板标题 | 面板标题改为名词「检查器」+ 收起图标按钮（icon-only，tooltip 保留「折叠或展开检查器」）；或直接去掉重复标题，仅保留页签行 |
| 6 | 助手消息缺少容器，裸文本铺在浅灰底上 | `03-chat-reply-light.png` | `message_tile.dart` `_buildAssistant` 无 decoration | 助手消息改为 `chatAssistantSurface` 圆角卡片（radius.lg 20）+ `borderHairline` 1px 描边 + padding space.4；用户气泡保持右对齐 `chatUserBubble` |
| 7 | 会话标题不随内容更新、多条同名 `20261228` 难以区分 | `03/04` | 会话标题生成逻辑（非视觉） | 非视觉：首条用户消息截断作为标题；视觉上会话项副标题改为「刚刚 · mock-1」两段弱化 meta，并增加重叠分隔间距 |
| 8 | 用量摘要 `60 · $0.0000` 无标签易误解 | `03` | `sidebar_nav.dart` 用量行右对齐裸数字 | 改为 meta 排版 `60 tok · ¥0.0000`（token 单位、费用弱化；空值显示 `—`），加 tooltip 说明 |

### 1.2 我看截图补充的视觉问题

1. **重复标题与信息冗余**：左上品牌「1t-code」+ 顶栏又一个大号「1t-code」+ 打开的文件目录；顶栏标题 16–17px 粗体过于抢眼，且第二行右侧三枚胶囊（`mock-1` / `default · 每次确认` / `中`）与左侧标题之间大片空白，窄屏会挤压。
2. **满屏粗黑大标题**：空态「开始新的对话」、检查器「尚未开启多智能体模式」、引导页「欢迎使用 1t-code」、设置页「设置」均为 20–31px w700 纯黑，视觉重量过大；页面出现多个同权重标题，层级扁平。
3. **空态空白过多、构图松散**：对话空态内容集中在顶部 1/3，下方 50% 是空白；四个建议芯片只是描边胶囊，缺少视觉锚点；检查器空态图标 + 大标题 + 两行说明 + 命令 + 徽章垂直堆叠，间距随意。
4. **默认 Material 观感**：输入框 `OutlineInputBorder` 直角感 + 40px 高灰底 Material 胶囊按钮「+ 新建会话」；分段控件「关闭/低/中/高/最高」用描边方盒 + 四角圆角外框，像早期 Material 表单；勾选图标、Radio 圆点、`OutlinedButton` 都是框架默认样式，缺乏精修。
5. **检查器页签像 Material TabBar 默认实现**：蓝色整宽下划线 + 粗体选中标签；顶部标题是 tooltip 文案。
6. **侧栏层次单一**：与主区几乎同色（仅 1 个色阶差），会话选中项是整块浅青大圆角 + 右侧圆勾；底部「设置」「浅色」与「已连接」浅绿胶囊挤在一起；工作目录路径被直接省略号截断且无 tooltip；「会话 / 全部会话…」分组行右对齐文字链接观感廉价。
7. **输入区拥挤**：输入框 + 发送按钮一行；下方思考强度分段控件占满整行宽度；再下方三组快捷键提示堆叠；三层内容挤在底栏，占掉约 130px 高度，且主输入框和分段控件视觉权重相同。
8. **设置页表单纯堆叠**：主题、语言用 MateriaI 描边选择片（OutlinedButton + 勾）；提供方/模型名用浮动标签的 Material `InputDecoration`（标签骑在边框上、断线样式），Base URL / API Key 又变成普通占位符样式，三种输入风格混用；卡片圆角 20px 但内部控件仍是 4–6px 圆角；底部操作栏主按钮带 Material 默认图标 + 文字，与次按钮高度不齐。
9. **深色主题平淡**：背景接近纯黑（`#0c1013`），侧栏与主区几乎无分层；卡片没有 1px 高光描边，全部平面化；「新建会话」按钮是刺眼的亮青实底 + 深色字；输入框与分段控件描边暗灰对比弱。
10. **命令面板**：白底大圆角 + 每项左侧通用终端图标 + 右侧「内置」文字，信息层级弱；选中项浅青底 + 极淡边框，无左侧指示条；图标全部一样，难以扫读。
11. **引导页**：居中列但内容视觉中心偏上；步骤条三个胶囊中当前项为描边 + 浅青；选项卡片为 Radio 列表，行高 56px、圆角 14px 但选中态是整行青色描边 + 浅青；「跳过」在标题行右侧显得孤立；整体缺少品牌主色锚点。
12. **任务/多智能体面板（golden `orchestrator_panel_light.png`）**：检查器内卡片层层嵌套描边、状态徽章颜色杂乱（黄/绿/红/紫蓝同时出现）、主会话大卡片青色描边 + 浅青底与子代理卡片无层次区分；状态栏与标题行信息密度高。

---

## 2. 新视觉方向原则 — Studio Ink（墨蓝工作室）

1. **内容优先、工具感克制**：参考 Linear / Zed / Raycast 的冷静高级感——大面积留白、细描边、低饱和表面、少量高辨识度主色；不是营销落地页，不使用渐变、玻璃拟态、装饰性图形。
2. **三层表面叙事**：`canvas`（画布）→ `sidebar`（冷蓝灰侧栏）→ `surface`（白色/深蓝卡片）→ `surfaceRaised`（浮层）。亮色靠底色差 + `borderHairline`（#dfe5ee）分区；暗色靠更深的层级差 + 1px 高光描边，而不是靠阴影堆叠。
3. **主色明快但克制**：青蓝品牌保留（H≈207–225）。亮色 `#0891b2` 用于焦点环/选中指示条/图形强调，实体主按钮用 `#0b7d99`；暗色 `#22d3ee` 配深色前景 `#04222b`。一屏内主色出现面积 < 5%。
4. **排版更轻、层级清晰**：正文 14/22、元信息 12/17、小节 15/22 w600、页面标题 20/28 w600、仅引导页/欢迎用 30/38 w700。取消满屏粗黑大标题；标题与正文之间靠字号 + 字重 + 颜色（text / textMuted）三层对比，不靠放大。
5. **形状语言**：圆角统一 8 / 14 / 20 / full（v1 为 6/12/20）；按钮、输入框、列表项 14；卡片、消息、对话框、输入区容器 20；标签/代码 8；胶囊用 full。描边统一 1px `borderHairline`（装饰）与 `border`（交互控件 ≥3:1）；键盘焦点统一 2px `focusRing` + 2px 偏移。
6. **hover 统一语义**：所有列表项、图标按钮、次按钮 hover 使用 `overlayHover` 叠加蒙层，按下用 `overlayActive`，不再各自定义灰色。
7. **字体系统化**：Windows 优先 `Segoe UI Variable Display` → `Segoe UI` → `Microsoft YaHei UI`；等宽 `Cascadia Code` → `Consolas`。不加载网络字体、不引入 `google_fonts`。
8. **状态色克制成组**：success / warning / danger / info 只在语义需要时出现；`subtle` 弱背景一律配 `*Text`，实心徽章只用于关键状态；禁止彩色描边堆满卡片。
9. **动效轻**：150–300ms 颜色/透明度过渡；不动画布局位移；尊重 `MediaQuery.disableAnimations`。
10. **无障碍是硬约束**：所有正文 ≥4.5:1（暗色主要文本 ≥7:1），边框/焦点/图标 ≥3:1；状态必须同时有图标或文字；避免仅凭颜色区分选中（加左侧指示条或勾）。

---

## 3. 令牌变更摘要（v2 相对 v1）

| 类别 | v1 | v2 | 影响文件 |
| --- | --- | --- | --- |
| 亮色画布/表面 | bg `#f0f3f5`、surface `#f8fafc`、无侧栏色 | canvas `#f4f6f9`、sidebar `#eef2f6`、surface `#ffffff`、surfaceRaised `#ffffff` | `app_tokens_themes.dart` |
| 亮色文本/边框 | text `#151a1e`、textMuted `#626a70`、border `#7a8187`、borderSubtle `#e2e7ea` | text `#0f172a`、textMuted `#5b6779`、border `#7c8ba0`、borderHairline `#dfe5ee`、borderSubtle `#ebeff5` | 同上 |
| 亮色主色 | primary `#197587`、focusRing `#278ea4` | primary `#0b7d99`（hover `#0e7490`、active `#155e75`）、focusRing `#0891b2`（品牌亮青）、primarySubtle `#e0f4fa` | 同上 |
| 亮色状态色 | 自算的暗青绿/棕琥珀/砖红 | success `#15803d`、warning `#cc6d05`、danger `#dc2626`、info `#2563eb`（均含 6 件套） | 同上 |
| 暗色画布/表面 | bg `#0c1013`、surface `#151a1e`、surfaceRaised `#20262b` | canvas `#0a0e13`、sidebar `#0d1219`、surface `#121922`、surfaceRaised `#18212c` | 同上 |
| 暗色文本/边框 | text `#fdfeff`、textMuted `#abb2b7`、border `#626a70`、borderSubtle `#2a3137` | text `#e7eef7`、textMuted `#9fb0c4`、border `#5b6b80`、borderHairline `#263242`、borderSubtle `#1c2634` | 同上 |
| 暗色主色/状态 | primary `#4dbcd4`、success `#60bb83` 等 | primary `#22d3ee`（hover `#67e8f9`、active `#06b6d4`、on `#04222b`、subtle `#093240`）、success `#4ade80`、warning `#fbbf24`、danger `#f87171`、info `#60a5fa` | 同上 |
| 新增语义令牌（16） | — | `canvas`、`sidebar`、`sidebarText`、`sidebarTextMuted`、`sidebarActive`、`borderHairline`、`overlayHover`、`overlayActive`、`selection`、`chatUserBubble`、`chatUserText`、`chatAssistantSurface`、`codeBackground`、`codeBorder`、`heroSurface`、`stepInactive` | `app_tokens.dart`（构造函数/copyWith/lerp + 新字段） |
| 圆角 | 6 / 12 / 20 / full | **8 / 14 / 20 / full** | `app_tokens.dart` getters + 所有组件 |
| 字体族 | Inter 优先 | `Segoe UI Variable Display, Segoe UI, Microsoft YaHei UI`；mono `Cascadia Code, Consolas, Microsoft YaHei UI` | `app_theme.dart`（TextTheme / fontFamily） |
| 字阶 | 12/14/16/20/25/31/39；标题 20 w600、display 31 w700 | meta 12/17 w500、code 13/20、body 14/22 w400、bodyStrong 14/22 w600、section 15/22 w600、title 20/28 w600、display 30/38 w700 ls −0.02em；label 14/20 w600 | `app_tokens.dart` getters、`app_theme.dart` Typography |
| 阴影 | 3 层黑灰 | 亮色低透明蓝灰（0.08/0.12/0.18，blur 3/16/32），暗色更深（0.45/0.55/0.68，blur 3/16/40） | `app_tokens_themes.dart` |
| 组件层 | 6 组 | 保留并更新引用 + 新增 `focus / button.ghost / sidebar / topbar / chat / codeBlock / inspector / palette / onboarding / emptyState / settings / composer` | 实现时按组件层字段逐项落地 |

完整 hex、对比度表与 `app_tokens.dart` 字段映射见 [tokens.md](tokens.md) §2–§5。

---

## 4. 各界面改版要点

> 尺寸均为逻辑 px；颜色、圆角、排版全部引用对应 `component.*` / `color.semantic.*` 令牌。

### 4.1 首次引导页（`features/dialogs/onboarding_screen.dart`、`_onboarding_parts.dart`）
- 背景 `canvas`，内容列居中，`maxWidth: 560`；上下留白 space.10；顶部不做应用栏。
- 标题行：左「欢迎使用 1t-code」用 `typography.display`（30/38 w700），下方一行 `textMuted` body 说明（新增副标题，如「连接你的模型提供方，几分钟即可开始」）；「跳过」改为右上角 ghost 文字按钮（textMuted，hover text）。
- 步骤条：三枚胶囊（radius.full，高度 28，meta w500，间距 space.2）；激活项 `primarySubtle` 底 + `text` 字 + 1px `primary` 描边 + 序号前缀；未激活 `stepInactive` 底 + `textMuted` 字、无描边；步骤之间用 16px 细线 `borderHairline` 连接。
- 提供方卡片：`surface` 底 + `borderHairline`、radius.lg、padding space.4、卡片间距 space.2；每项左侧自绘单选指示（18px 圆环，选中 `primary` 实心环 + 内点 `primaryOn`，未选 `border` 环），中间标题 `bodyStrong`，右侧仅选中时显示 `primary` 对勾；选中态改用 `primarySubtle` 底 + 1.5px `primary` 描边（替代当前 2px 描边 + 浅青整行）。
- 底部操作行：右侧 `primary` 主按钮「下一步」（radius.md 14，高 40，paddingX space.5）；左侧可选「上一步」ghost 文字按钮；不要在同一行放「跳过」。
- 整体不再使用 `heroSurface` 铺满；仅在内容列顶部图标/品牌标记使用 `heroSurface` 圆角 20 衬底（48×48，内含 24px `primary` 图标）。

### 4.2 外壳三栏（`features/shell/app_shell.dart`、`shell_overlays.dart`）
- 断点 ≥1200（expanded/large）：侧栏 280 + 主列自适应 + 检查器 320（可拖拽到 280–420）；三栏之间不画粗分割，仅 1px `borderSubtle` 竖线。
- 侧栏背景 `sidebar`，主列 `canvas`（空态/对话），检查器 `surface`；顶栏与主列同底 `surface`（或透明叠在 canvas 上，底部 1px `borderSubtle`）。
- 输入区固定在主列底部，顶部 1px `borderSubtle`；主列内容区 `Expanded` 内可滚动，空态/消息居中限宽 `maxWidth: 760`。
- 焦点链：根 `Focus(autofocus: true)` 承载 `Shortcuts`（Ctrl+K/Ctrl+,/Ctrl+B/Ctrl+.）；修正 shot-real 问题 3。
- 过渡：侧栏/检查器展开收起 200ms `easeStandard`，禁用动画时无过渡。

### 4.3 顶栏（`features/shell/top_bar.dart`）
- 高 48（`size.control.lg`），paddingX space.4，背景 `surface`，底部 1px `borderSubtle`。
- 左侧：菜单/侧栏折叠 iconButton（32×32，ghost，hover `overlayHover`，icon `textMuted`）。紧接着**只显示会话标题**（`typography.section` 15/22 w600，`text`，单行省略），不再出现第二个「1t-code」品牌字样；无会话时显示「新会话」。
- 右侧：把三枚状态胶囊压缩为一行弱化 meta：`mock-1`（provider · model，meta 12 `textMuted`，前面 6px 圆点 `success` 表示连接）、`default · 每次确认`（权限模式，hover 显示完整说明）、思考强度（仅图标 + 等级字，或点击弹出菜单）。三枚之间用 space.3，不再是描边胶囊+图标的重量组合；连接状态不在顶栏重复展示「已连接」。
- 最右：检查器开关 iconButton（选中态 `primarySubtle` 底 + `primary` 图标）。
- 取消当前顶栏第二行（徽章另起一行导致顶栏实际高 ~140px）；所有元信息与标题同一行垂直居中；窄屏（<900）隐藏权限文字只留图标 + tooltip。

### 4.4 侧栏（`features/shell/sidebar_bar.dart`、`sidebar_nav.dart`、`sidebar_common.dart`、`sidebar_rail.dart`）
- 背景 `sidebar`，右 1px `borderSubtle`，padding space.3；宽度 280。
- 顶部品牌区（高 56，paddingX space.2）：左侧 24px 品牌标记（`primary` 图标），右侧「1t-code」`bodyStrong`（14 w600，`sidebarText`）；下一行工作目录 `sidebarTextMuted` meta，单行省略 + Tooltip 完整路径，前面小文件夹图标 14px（图标可省略以减噪）。
- 「新建会话」：改为全宽次按钮风格（`surface` 底、`borderHairline`、radius.md 14、高 36、`text` w600，左侧 `+` 图标，hover `overlayHover`），**不再使用主色实底大按钮**（主色只留给真正的提交动作；暗色主题下也避免亮青大块）。
- 分组标题「会话」：meta 12 w500 `sidebarTextMuted`，右侧「全部会话…」改为 icon+文字 ghost 小按钮（`textMuted`，hover `primary` 或 text）。
- 会话项：高 56，radius.md 14，padding space.3；标题 `bodyStrong` 单行省略，副标题 meta `sidebarTextMuted`（`刚刚 · mock-1`）；当前项底色 `sidebarActive`，无描边，左侧 3px×16px `primary` 圆角指示条，去掉右侧大圆勾（或仅 hover 显示更多菜单）；hover 非当前项用 `overlayHover`；项间距 space.1。
- 中部分隔线 `borderSubtle`（1px，左右缩进 space.3）；「待办」「用量」入口高 36，radius.md，左侧 18px 图标 `textMuted`；用量右侧改 meta 文本 `60 tok · $0.0000`，`sidebarTextMuted`，带 tooltip「本次会话输入 20 / 输出 40 tokens」。
- 底部区：上方 1px `borderSubtle`；「设置」行与主题切换行合并为同规格 36 高 hover 行；主题按钮显示图标 + 当前模式名（「浅色」/「深色」/「跟随系统」），hover 显示下一个模式可快速切换；「已连接」改为弱化状态行：8px `success` 圆点 + meta `sidebarTextMuted` 文字，**去掉整条浅绿胶囊底**，与上方条目拉开 space.2 间距。
- 折叠态（medium 视窗）：`sidebar_rail.dart` 宽 64，仅图标 + 新建 `+`，背景 `sidebar`，选中图标 `primarySubtle` 底 + `primary` 图标。

### 4.5 对话区（`features/chat/chat_view.dart`、`message_tile.dart`、`thinking_panel.dart`）
- 背景 `canvas`；消息流限宽 760 居中，上/下 padding space.6，消息间距 space.5。
- 用户消息：整体右对齐，气泡最大宽度 72%；背景 `chatUserBubble`，文本 `chatUserText`，radius 20（右下角可 6 形成指向，或统一 20），padding space.3 × space.4；头像去除，名字行仅 meta「你 · 21:11」（`textMuted` 12/17）；复制 iconButton 16px，hover 才显示（键盘聚焦常显）。
- 助手消息：**新增卡片容器**：`chatAssistantSurface` 底 + 1px `borderHairline` 描边 + radius.lg 20 + padding space.4；卡片宽度 100%（限宽 760 内）；头部行：左侧 16px sparkle 图标 `primary` + 「助手」meta（`textMuted`）+ 模型名/时间，右侧复制/重新生成 iconButton 32×32；正文 `typography.body`（14/22 w400），段落间距 space.3；不再显示「助手消息」黑字粗标签。
- 行内代码：`codeBackground` 底 + `codeBorder` 1px 描边（或仅底色）+ radius.sm 8 + padding 2×6 + `typography.code`（13/20），与正文基线对齐（`height: 1.54`，`baseline` 对齐或 `TextStyle.fontSize` 13）。
- 代码块：`component.codeBlock`，`codeBackground` 底 + `codeBorder` 描边 + radius.sm 8 + padding space.3，顶部可选语言标签 meta；复制按钮 hover 显示。
- 工具调用卡片（`shared/tool_card.dart`）：`surface` 底 + `borderHairline` + radius.md 14，头部单行（图标 + 工具名 bodyStrong + 状态点 + 耗时 meta），展开后内容 `codeBackground`；避免彩色左边框滥用，仅在失败时左侧 2px `danger`。
- 思考面板（`thinking_panel.dart`）：收敛为助手卡片内折叠行（`heroSurface` 或 `codeBackground` 轻底 + radius.md），标题 meta，不使用默认 ExpansionTile 分隔线。
- 滚动：新消息到达自动滚底；顶部/底部可用 `heroSurface` 10% 渐隐提示滚动（可选 P1）。
- 长内容与错误：错误卡片用 `dangerSubtle` 底 + `dangerText` 文字 + 1px `danger` 左/全描边 + 重试次按钮。

### 4.6 空状态（`features/chat/chat_view.dart` `_intro`、`shared/state_views.dart`）
- 对话空态：垂直居中（利用 `Expanded` + `Center`，不再贴顶）；顶部 56×56 `heroSurface` 圆角 20 衬底 + 24px `primary` 消息图标；标题「开始新的对话」`typography.title`（20/28 w600，`text`）；副标题「输入问题或粘贴代码，Enter 发送，Shift+Enter 换行」`body` `textMuted`，居中；间距 space.4。
- 建议芯片：改为 `surface` 底 + `borderHairline` + radius.full，高 34，paddingX space.4，text 14 w500；hover `overlayHover` + 边框变 `border`；每项前加 16px 线性图标（如 解释代码库结构 → book、修复测试失败 → bug、总结最近改动 → history、写单元测试 → flask），2×2 或自适应换行，间距 space.2；不再用 5 项描边胶囊堆一行。
- 空态下方留白自然分布，不再出现 50% 大面积空屏（居中后视觉平衡）。
- 其他空态（检查器空态、列表空态）：`heroSurface` 圆形/圆角衬底 + 图标 `textMuted`（所选页签为活跃主功能时用 `primary`）；标题用 `bodyStrong`（14 w600）而非大号 title；说明 `meta` 或 `body` `textMuted`；操作提示（如 `/orchestrator <愿望>`）用 `codeBackground` 行内 code 样式，不再裸文字 + 胶囊徽章堆叠。

### 4.7 输入区（`features/composer/composer_bar.dart`、`_composer_views.dart`、`thinking_selector.dart`、`slash_palette.dart`）
- 外部底栏：背景 `surface`，顶部 1px `borderSubtle`，padding space.3 × space.4；内容限宽 760 居中。
- 输入容器：把「输入框 + 发送按钮 + 思考强度 + 提示」收进一个 `surface` 圆角 20 容器（`borderHairline`，聚焦时 2px `focusRing` + `borderFocus`），内部 padding space.2 × space.3；内部布局两行：
  - 主行：左侧多行 TextField（无边框、无填充、`typography.body` 14/22，min 24 max ~160，placeholder `textMuted`「输入消息，/ 查看命令」）；右侧 32×32 发送圆形/圆角按钮（可用时 `primary` 底 + `primaryOn` 图标，禁用时透明 + `textDisabled` 图标），旁边可选停止按钮 32×32 `danger` 底。
  - 次行（高 28）：左侧思考强度改为紧凑下拉触发器（图标 + 「思考 · 中」meta，点击弹菜单，不再占满整行 5 段描边；如果必须保留分段，改为无描边胶囊组：容器 `bgDisabled`/`stepInactive` 圆角 full，选中片 `surface` + 1px `border` + `primary` 文字，高度 24，整体宽 auto）；右侧 meta 快捷键提示「Enter 发送 · Shift+Enter 换行 · / 命令 · Ctrl+K 搜索」，`textMuted`，窄屏时仅保留「Enter 发送 · / 命令」或隐藏（tooltip）。
- 输入容器下方去掉第三行独立提示，总占用从 ~130px 降到 ~104px。
- 斜杠面板（`slash_palette.dart`）：`surfaceRaised` 底 + `borderHairline` + radius.lg + `shadow.md`；选中项 `primarySubtle` + 左侧 2px `primary` 指示条 + radius.md；每项 meta 说明副标题；底部渐隐。
- 暗色：容器 `surface`（#121922）叠在 canvas（#0a0e13）上，borderHairline #263242 区分；聚焦环 `#22d3ee`。

### 4.8 检查器（`features/shell/inspector_panel.dart`、`features/orchestrator/*`）
- 背景 `surface`，左侧 1px `borderSubtle`；宽度 320；头部高 48：左侧标题「检查器」（`typography.section` 15/22 w600），右侧 28×28 ghost 收起 iconButton（tooltip「折叠或展开检查器」）。**修复 shot-real 问题 5**。
- 页签行（子代理 / 待办 / 用量）：不是全宽 Material TabBar；改为紧凑分段式文字页签（meta/bodyStrong 14，高 36，间距 space.4），未选中 `textMuted`，选中 `text` + 底部 2px `primary` 短指示条（宽度 = 文字宽，radius.full）；整行底部 1px `borderSubtle`。
- 子代理页：顶部工具行：「Orchestrator」section 标题 + `primarySubtle` 胶囊计数（`primary`? 用 text + `n 个子代理`）；右侧开关 iconButton。空态按 §4.6。
- 子代理卡片（`_agent_card.dart`）：`surface` 或 `surfaceRaised` 底 + `borderHairline` + radius.md 14 + padding space.3；头部 #序号 + 角色名 bodyStrong + 右侧状态（圆点/图标 + 文案 meta，颜色仅 success/warning/danger/info 之一）；元信息行 label（`textMuted` meta 宽 48）+ 值 body；文件路径用 `codeBackground` 行内 code。
- 主会话卡片：选中用 `primarySubtle` 底 + 1px `primary` 描边内嵌（替代 2px 青色粗描边），其余卡片 hover `overlayHover`。
- 待办页（`_todos_view.dart`）：列表项高 36，左侧自绘复选框（18px，选中 `primary` 底 + `primaryOn` 勾，未选 `border` 环），文字 body；完成项 `textMuted` + 删除线。
- 用量页（`_stats_view.dart`）：指标卡片 2 列，`surfaceRaised`? 亮色下与 surface 同色 → 用 `heroSurface`? 保持 `surface` + `borderHairline`；数值 `title` 20 w600 tabular figures（`FontFeature.tabularFigures()`），标签 meta `textMuted`。

### 4.9 设置页（`features/settings/settings_page.dart`、`_settings_cards.dart`、`_settings_widgets.dart`、`_settings_actions.dart`、`_settings_support.dart`）
- 背景 `canvas`；顶部栏 48：返回 iconButton（32×32 ghost）+ 标题「设置」`typography.title`（20/28 w600，不再是 30 粗黑）；底部 1px `borderSubtle`。
- 内容列限宽 680 居中，padding space.6 space.4；卡片间距 space.4；每张卡片：`surface` 底 + 1px `borderHairline` + radius.lg 20 + padding space.5；卡片内使用分隔行（label 左 / 控件右，行高 48，行间 1px `borderSubtle`），**不再把 5 个字段做成 5 个不同风格的输入框**：
  - 「主题」「语言」：分段选择（SegmentedButton 样式改自绘：容器 `stepInactive` 圆角 full 高 32 padding 2，选中片 `surface` + 1px `border` + `primary` 文字或勾；未选文字 `textMuted`），放在同一张「外观」卡片内，左侧为行标签，右侧为分段控件。
  - 「提供方」「模型名」「Base URL」「API Key 环境变量名」：统一使用 `component.input`（`surface` 底、1px `border` 14 radius、高 40），标签改**上方静态 label**（`bodyStrong` 14 w600 `text`，下方 `textMuted` meta 可选说明），不再用 Material 浮动标签骑边框；四个字段两列栅格（窄屏单列），字段间距 space.4；占位符用 `textMuted`。
  - 「权限模式」：改为单选列表或分段卡片（每个模式一行：自绘单选 + 名称 bodyStrong + 一行 meta 说明），选中行 `primarySubtle` 底 + 1px `primary` 描边 + radius.md 14；不再是一排挤在一起的描边按钮 + 底部一段说明。
  - 底部说明文字 meta `textMuted`，与控件间距 space.2。
- 底部操作栏：固定 `surface` 底 + 上 1px `borderSubtle`，高 64，内容限宽 680 居中，按钮右对齐：次按钮「放弃更改」（`secondary`，高 40，radius.md）与主按钮「保存更改」（`primary`，高 40，无 Material 默认保存图标或换 16px 线性图标），间距 space.2；禁用态 `bgDisabled`/`textDisabled`。
- 初始滚动位置强制顶部（问题 4）。

### 4.10 对话框（`features/dialogs/*`、`features/shell/shell_dialogs.dart`、`shared/app_dialog.dart`）
- 统一外框：`surfaceRaised` 底 + 1px `borderHairline` + radius.lg 20 + `shadow.lg` + padding space.6；遮罩 `overlay`；最大宽度：确认类 480、模型/恢复类 560、信息类 640；标题 `typography.title`（20/28 w600，最左），右上关闭 iconButton（可选），标题与正文间距 space.3。
- 按钮区：右下对齐，次要按钮在左、主按钮在右，间距 space.2；破坏性主按钮用 `danger`（白字），取消为 `secondary`。禁止 12px 小圆角按钮与 20px 对话框不一致。
- 权限确认（`permission_dialog.dart`）：标题「允许执行此操作？」title；风险等级用徽章（`warningSubtle` 底 + `warningText` 文字 + 图标，meta 12）；命令展示 `codeBackground` + `codeBorder` + radius.sm + `typography.code`；「原因」标题用 meta `textMuted`，正文 body；「查看参数」改用 ghost 行（不再 Material ExpansionTile 边框）；底部三按钮按上面的规范（拒绝 secondary / 始终允许 secondary / 允许一次 primary）；Esc 提示用 kbd 样式（`stepInactive` 底 + radius.sm 6 + meta）。
- 模型选择/恢复会话（`model_picker_dialog.dart`、`resume_picker_dialog.dart`）：列表项高 48–56，radius.md 14，hover `overlayHover`，选中 `primarySubtle` + 左侧 2px `primary`；搜索框使用 `component.input`；空态/加载/错误走 `state_views.dart` 统一样式。
- 命令面板（`command_palette.dart`）：见 §4.11 与问题 1、2；宽 640，最大高 `min(560, 视口-96)`；搜索区高 56 底部 1px `borderSubtle`；列表项高 48，左侧图标区分类型（命令 terminal / 会话 chat / 模型 chip，`textMuted`），主标题 bodyStrong + 副标题 meta；右侧标签改为 meta 文本（内置 / 自定义 / 会话），不再描边小胶囊；选中项 `primarySubtle` + 左侧 2px `primary` 指示条 + radius.md；底部 4px 渐隐遮罩 + 列表上下 space.2 留白；面板 `surfaceRaised` + `borderHairline` + radius.lg + `shadow.lg`。
- 信息对话框（`info_dialog.dart`）：分区标题 `section` 15/22 w600，分区间距 space.5，复制行 hover 显式。

### 4.11 暗色主题专项要点
- 底色 `canvas #0a0e13`，侧栏 `#0d1219`，surface `#121922`，surfaceRaised `#18212c`；卡片/助手消息/输入容器/检查器卡片一律 1px `borderHairline #263242` 高光描边。
- 文本主色 `#e7eef7`（非纯白），辅助 `#9fb0c4`；禁止使用 opacity 叠白制造灰色（走 `textMuted`）。
- 主按钮 `primary #22d3ee` 配深色前景 `#04222b`（对比 9.16:1）；hover `#67e8f9`、active `#06b6d4`。侧栏「新建会话」用 `surface` 底而非亮青实底，避免刺眼。
- 选中态：`sidebarActive #0e3442` / `primarySubtle #093240` + 左侧 `primary #22d3ee` 指示条。
- 代码块 `#0b1118`、代码描边 `#1c2634`；用户气泡 `#0f3442`。
- 阴影更深更实（lg alpha 0.68），但层级主要靠表面色阶与描边；暗色下禁止大面积纯黑阴影糊成一片。

---

## 5. 给实现 worker 的文件级改造清单

> 所有 worker 均需先读 [tokens.md](tokens.md) §3 字段映射；颜色只能通过 `context.tokens.*`（`AppTokens`）或 `Theme.of(context).colorScheme`（由 `app_theme.dart` 从令牌派生）获取，新增色值一律先加令牌再引用，禁止 `Color(0x...)` 字面量。i18n 文案新增/修正走 `lib/src/i18n/gui_messages.dart` 并补 `test/i18n_gui_test.dart`（由 impl-i18n 统一处理 key，其他 worker 只引用 key）。

### P0（必须做：直接修复用户可见的「丑」与 shot-real 问题）

| 优先级 | 文件 | 改造内容 |
| --- | --- | --- |
| P0 | `lib/src/ui/theme/app_tokens.dart`、`app_tokens_themes.dart` | 按 tokens.md §3 全面替换亮/暗/高对比度颜色值；保留 44 旧字段名 + 新增 16 字段；同步 `copyWith`/`lerp`；圆角 getter 8/14/20；新增新字号/行高/焦点 getter；别名 `surfaceHover→overlayHover`、`surfaceActive→overlayActive` |
| P0 | `lib/src/ui/theme/app_theme.dart`、`app_theme_buttons.dart`、`app_theme_controls.dart`、`app_theme_surfaces.dart` | 用 v2 令牌重建 `ThemeData` 亮/暗：`fontFamily` 设为 Segoe UI Variable Display 栈；TextTheme 映射 display/title/section/body/bodyStrong/label/meta/code；`FilledButton`/`OutlinedButton`/`TextButton`/`IconButton` 高度 40/32、radius 14、无 Material 默认阴影、hover 用 overlayHover；`InputDecorationTheme` 去浮动标签路由（改为外部 label 组件）、border 用 `border`、focusedBorder 2px `focusRing`、filled `surface`、radius 14；`SegmentedButton`/`TabBar`/`DialogTheme`/`TooltipTheme` 同步；`SnackBar`(Toast) surfaceRaised + borderHairline；`scrollbarTheme` 细 6px `border` |
| P0 | `lib/src/ui/features/shell/sidebar_bar.dart`、`sidebar_nav.dart`、`sidebar_common.dart` | 侧栏改 `sidebar` 底 + `sidebarText*`；新建会话改次按钮；会话项 `sidebarActive` + 左侧 3px `primary` 指示条；去右侧圆勾；用量加 `tok` 单位与 tooltip（问题 8）；底部「已连接」去胶囊改状态点 + meta；工作目录加 Tooltip 全路径 |
| P0 | `lib/src/ui/features/shell/top_bar.dart` | 顶栏压成单行 48 高：标题 `section` 不重复「1t-code」；右侧元信息改弱化 meta 行；修掉第二行徽章；检查器开关 iconButton 选中态 `primarySubtle` |
| P0 | `lib/src/ui/features/shell/inspector_panel.dart` | 标题改「检查器」+ 收起按钮（修问题 5）；页签改紧凑文字页签 + 2px `primary` 短指示条；背景 `surface`、左边线 `borderSubtle` |
| P0 | `lib/src/ui/features/chat/message_tile.dart` | 助手消息加 `chatAssistantSurface` 卡片 + `borderHairline` + radius 20 + padding 16（修问题 6）；头部改 meta 行 + iconButton；行内代码/代码块走 `codeBackground`/`codeBorder`/`typography.code`（radius 8）；用户气泡 `chatUserBubble` radius 20；复制按钮 hover/focus 显示 |
| P0 | `lib/src/ui/features/chat/chat_view.dart` | 对话区 `canvas` 底、限宽 760 居中；空态垂直居中、`heroSurface` 图标衬底、title 20/28 w600、建议芯片改 surface + borderHairline + icon + radius.full |
| P0 | `lib/src/ui/features/composer/composer_bar.dart`、`_composer_views.dart`、`thinking_selector.dart` | 输入区改单一 `surface` radius 20 容器（borderHairline → 聚焦 focusRing）；主行输入 + 32px 发送按钮；次行思考强度紧凑下拉/无描边分段 + 右侧 meta 快捷键提示；去掉第三行提示；容器限宽 760 |
| P0 | `lib/src/ui/features/shell/command_palette.dart` | 占位文案改「搜索命令、会话或模型…」（修问题 1，i18n 新 key）；面板 `surfaceRaised` + `borderHairline` + radius 20 + `shadow.lg`；列表加渐隐与内边距、默认高度控到完整显示 9–10 项（修问题 2）；选中项 `primarySubtle` + 左侧 2px `primary` 指示条；类型图标区分；右侧标签改 meta 文本 |
| P0 | `lib/src/ui/features/settings/settings_page.dart`、`_settings_cards.dart`、`_settings_widgets.dart`、`_settings_actions.dart` | 设置页 `canvas` 底 + 限宽 680；顶部 title 20/28；卡片 `surface` + `borderHairline` + space.5；表单纯堆叠改分组行（外观分段、提供方/模型/URL/Key 统一静态 label + 输入框、权限模式单选行）；底栏按钮统一高度 40/radius 14；进入时滚动到顶（问题 4） |
| P0 | `lib/src/ui/features/dialogs/onboarding_screen.dart`、`_onboarding_parts.dart` | 引导页按 §4.1：display 标题 + 副标题 + 右上 ghost 跳过；步骤胶囊 primarySubtle/stepInactive；提供方卡片自绘单选框 + 选中 primarySubtle/primary；主按钮 40 高 |
| P0 | `lib/src/ui/features/shell/app_shell.dart` | 根 `Focus(autofocus: true)` + 全局 `Shortcuts`（问题 3）；三栏背景 canvas/sidebar/surface 与 1px 分隔；检查器宽度 320 |
| P0 | `lib/src/ui/shared/app_button.dart`、`app_dialog.dart`、`surface_card.dart`、`status_badge.dart`、`code_block.dart`、`focus_ring.dart`、`markdown_view.dart`、`state_views.dart`、`tool_card.dart` | 基础组件统一到 v2 令牌：按钮高度/圆角/文字用 `component.button.*`；对话框用 `component.dialog`；卡片 `borderHairline`；徽章 meta 12 + pill；焦点环 2px + 2px 偏移 `focusRing`；行内 code/代码块样式；空态/错误态组件统一 |
| P0 | `lib/src/i18n/gui_messages.dart`（impl-i18n） | 新增/修正 key：检查器标题「检查器」、面板占位「搜索命令、会话或模型…」、用量单位说明、引导页副标题、顶栏无会话标题「新会话」、设置分组标题（外观 / 模型提供方 / 权限）等；中英文齐全并补测试 |

### P1（尽量做：完成度与细节）

| 优先级 | 文件 | 改造内容 |
| --- | --- | --- |
| P1 | `lib/src/ui/features/dialogs/permission_dialog.dart`、`model_picker_dialog.dart`、`resume_picker_dialog.dart`、`info_dialog.dart`、`question_dialog.dart`、`_dialog_common.dart`、`_model_parts.dart`、`_resume_parts.dart`、`_onboarding_model.dart` | 统一对话框外框/按钮规格；风险徽章、命令 code 块、参数 ghost 行、kbd 样式；列表项选中指示条；空/加载/错误态统一 |
| P1 | `lib/src/ui/features/shell/sidebar_rail.dart`、`session_drawer.dart`、`shell_overlays.dart`、`app_shell_actions.dart`、`shell_dialogs.dart` | 折叠 rail 与抽屉用 v2 令牌与 hover 叠加；浮层阴影/描边统一 |
| P1 | `lib/src/ui/features/composer/slash_palette.dart` | 斜杠面板与命令面板同一视觉语言（surfaceRaised、borderHairline、选中指示条、meta 副标题、底部渐隐） |
| P1 | `lib/src/ui/features/chat/thinking_panel.dart` | 思考面板收敛为卡片内折叠行（codeBackground/heroSurface + radius.md），去默认分隔线 |
| P1 | `lib/src/ui/features/orchestrator/orchestrator_panel.dart`、`_agent_card.dart`、`_orch_common.dart`、`_orch_content.dart`、`_selectable_card.dart`、`_stats_view.dart`、`_status_indicator.dart`、`_todos_view.dart` | 检查器内卡片统一 `borderHairline` + radius 14；主会话选中改 `primarySubtle` + 1px `primary`；状态徽章色彩收敛（仅 success/warning/danger/info + 图标）；待办自绘复选框；用量数值 tabular figures；空态按 §4.6 |
| P1 | `lib/src/ui/features/settings/_settings_support.dart` | 设置页辅助行/键盘提示/校验错误样式与 `component.input` 对齐；错误紧邻控件并用 `dangerText` + 图标 |
| P1 | `lib/src/ui/theme/app_theme.dart` | `ScrollbarTheme` 6px 圆角、`TooltipTheme`（深色反色 tooltip 用 `textInverse` 对应底色）、`ExpansionTileTheme` 去默认边框、`DividerTheme` 1px `borderSubtle`、`IconTheme` 默认 `textMuted`；`MediaQuery.disableAnimations` 下页面过渡时长置零 |
| P1 | `lib/src/ui/features/shell/sidebar_common.dart` | 主题切换按钮 hover 提示下一模式；会话长按/右键菜单样式（如已有） |
| P1 | `test/**`、golden | 更新主题/令牌与 widget 测试断言（新 hex、圆角、字号）；重拍 after 截图放入 `gui/docs/screenshots/after/` 对照 before |

### 验收核对（实现完成后由 verify / shot 系列 worker 复测）

- 对比度：`color.semantic` 全部关键配对通过 tokens.md §5 表（脚本复算）。
- 令牌纪律：扫描 `lib/src/ui` 无新增 `Color(0x...)`、无 `Colors.white/black/grey` 直接引用（测试文件除外）；字号/圆角/间距无离群字面量。
- 无紫蓝渐变：搜索 `LinearGradient`/`RadialGradient` 仅允许品牌/空态极轻单色透明度过渡（推荐 0 处）。
- shot-real 8 条：1、2、4、5、6、8 在改版后截图复验已修复；3 在自动化中复验 Ctrl+K / Ctrl+, 窗口激活即生效；7 由会话逻辑修复。
- 真实截图（浅/深/引导/设置/面板）与 before 对照，记录到 `gui/docs/test-parts/`。
