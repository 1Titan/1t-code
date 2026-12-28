# 桌面 AI 编程工具界面标杆调研（2026）

- 日期：2026-12-28 · 研究员：research-benchmark · 只读调研，未改任何代码
- 输入：`gui/docs/screenshots/after/real/*.png` 与 `before/real/*.png` 对照（02/03/04/05/06/01）；现行设计文档 [redesign-v2.md](../redesign-v2.md)、[tokens.md](../tokens.md)
- 约束：检索/抓取结果如实标注。WebSearch 返回质量很差（大量无关购物、百科、npm 结果），故以 WebFetch 直抓官方文章为主；抓取失败或页面无实质内容的条目在上表标注「未核实」，不编造。

## 1. 调研来源表

| # | 标题 | URL | 核实状态与要点 |
| --- | --- | --- | --- |
| S1 | How we redesigned the Linear UI | https://linear.app/now/how-we-redesigned-the-linear-ui | **已抓取核实**。「倒 L 形」全局 chrome；侧栏/标签/页头降低视觉噪音、对齐 LCH 提对比度；侧栏追求更高导航密度；主题只用 base/accent/contrast 三个输入在 LCH 空间生成；标题用 Inter Display |
| S2 | A calmer interface for a product in motion（Linear 最新设计刷新） | https://linear.app/now/behind-the-latest-design-refresh | **已抓取核实**。两条原则：“Don't compete for attention you haven't earned”、“Structure should be felt not seen”；侧栏调暗几档不再抢主内容；分隔线减少、圆角化、柔化；标签不再占满整宽；图标减少/缩小、去掉彩色底；中性灰从蓝灰走向更暖的低饱和灰 |
| S3 | Styling Linear for the future with StyleX | https://linear.app/now/styling-linear-for-the-future-stylex | **已抓取核实**。颜色/排版/阴影/动画/细边框全部令牌化；>100 个 LCH 变量由主题运行时生成；hover 统一 `highlightMixin`（指针设备 `:hover`）；lint 强制令牌 |
| S4 | Cards（NN/g 卡片组件指南） | https://www.nngroup.com/articles/cards-component/ | **已抓取核实**。卡片适合「浏览而非搜索」、异构内容、仪表盘、需整块可点；**不适合**同构列表（如文章/条目）、需要对比多个选项的场景、单纯把列表换成“更现代的卡片”；卡片比列表难扫读、占空间；卡片内可用水平分隔线分组 |
| S5 | Visual Hierarchy in UX | https://www.nngroup.com/articles/visual-hierarchy-ux-definition/ | **已抓取核实**。字号不超过 3 档；最重要元素最大；靠邻近留白分组（组内紧、组间松）；仅在留白不足时才考虑容器/边框（且会增乱） |
| S6 | A fresh look and feel（Raycast 博客） | https://www.raycast.com/blog/a-fresh-look-and-feel | **已抓取核实**。放大搜索栏强调核心；放大列表前导图标便于扫读；新增底部 action bar 统一收纳操作、toast、导航标题；Compact Mode 把周边元素融进极简外观；图标统一 outline + 更粗描边 + 统一圆角规则 |
| S7 | New in Raycast v2 | https://manual.raycast.com/new-in-v2 | **已抓取核实**。命令面板根搜索直接混排文件结果；设置独立搜索覆盖全部命令与设置；AI 侧栏按 projects 分组、自动归档；Quick AI 视觉与 AI Chat 统一；Compact 窗口只留 essentials |
| S8 | Raycast List API 文档 | https://developers.raycast.com/api-reference/user-interface/list | **已抓取核实**。行 = icon + title + subtitle + keywords，右侧 Accessories（tag/text/date/icon）；`List.Section` 分区标题；搜索栏右侧可挂 Dropdown 作为第二筛选维；右侧详情用 Detail 面板而非把信息堆在行尾；EmptyView 统一空态 |
| S9 | Out-of-your-face AI（Zed） | https://zed.dev/blog/out-of-your-face-ai | **已抓取核实**。AI 不抢注意：预测内联在缓冲区；subtle 模式下光标下只出小 popover，“not a single AI edit prediction will appear without you requesting it” |
| S10 | Zed Docs 首页 / Agentic 布局 | https://zed.dev/docs | **已抓取核实**。Agentic 布局把 Agent Panel 与 Threads Sidebar 并排放左侧，Classic 恢复编辑器布局；设置编辑器 `Ctrl+,` 支持全量搜索；command palette 是“所有动作的入口”；欢迎页只在空中央 pane 出现 |
| S11 | Zed Blog 索引 | https://zed.dev/blog | **已抓取核实（仅索引）**。相关文章标题：Out-of-your-face AI、How We Rebuilt Settings in Zed、Introducing Zed's new panel system、Introducing the assistant panel；正文未抓取 |
| S12 | Claude Code 产品页 | https://claude.com/product/claude-code | **已抓取核实（营销 mockup，非完整规范）**。左侧栏 New/Projects/Artifacts/Customize/More + Pinned/Scheduled/Recents 分组；细长 session 上下文条（repo · branch · CI）；助手过程是紧凑活动行「Read 3 files, searched…」「Ran 2 commands」；工具活动内联（Bash/Update，图标+标签）；文件编辑在原位展开为 diff；composer 内含 mode/model/上下文与排队消息；工作区可再分栏预览 |
| S13 | VS Code Copilot Chat 文档 | https://code.visualstudio.com/docs/copilot/chat/copilot-chat | **已抓取核实**。chat view / chat editor tabs / Agents window 多种容器；输入框上方是 working set（Keep/Undo 打开 diff）；多会话并发切换；工具调用默认 Compact 折叠已完成分组，另有 Verbose、Conversation 分组折叠模式；可调 Markdown/代码块排版、Sticky prompts、进度指示 |
| S14 | Cursor agent overview（308 重定向至 docs.grok.com） | https://docs.grok.com/build/agents-window/agent/overview | **已抓取核实**。`Ctrl+I` 侧边 Agent 面板紧邻文件；时间线含活动任务、排队消息、composer、可点击 checkpoint；改动在编辑器里着色审阅；工具结果内联并可附到下一条消息 |
| S15 | Warp 官网 / 博客 | https://www.warp.dev · https://www.warp.dev/blog | **已抓取，无 UI 规范**。只有“modern terminal for agentic coding”等营销描述；搜索结果提到 Warp 的 blocks/agent 概念，但未拿到可核实的设计文章，不引用细节 |
| S16 | GitHub Copilot Workspace（GitHub Next / GitHub Blog） | https://githubnext.com/projects/copilot-workspace | **抓取失败/无正文**（页面只有标题；blog 文章 404）。仅搜索结果摘要提到“技术预览/任务-计划-实现”流程，未核实视觉，不引用 |
| S17 | Claude Desktop 安装支持文档 | https://support.claude.com/en/articles/10065433-installing-claude-desktop | **已抓取，仅安装信息**（Settings > Desktop app、Quick Entry、消息框 Chat/Cowork 切换），无布局细节 |
| S18 | Linear Now 索引 | https://linear.app/now | **已抓取核实（仅索引）**。另有 “Output isn't design”、“Design is more than code” 等文章；part II 原文 URL 返回 404，未抓取 |
| S19 | 其他尝试 | linear.app/changelog/2025-03-20-ui-refresh、linear.app/now/how-we-redesigned-the-linear-ui-part-ii、zed.dev/blog/settings、zed.dev/blog/how-we-rebuilt-settings-in-zed、zed.dev/docs/settings、www.anthropic.com/news/claude-for-desktop、github.blog 原文 | **全部 404 / 无正文**，未采用 |
| S20 | Cursor 3 “Agent-First Interface” 报道、Reddit “Cursor layout and UI feedback” | 仅 WebSearch 摘要（Brave 跳转链接，未成功抓取） | **仅搜索结果摘要，未核实**，下文不依赖其结论 |

## 2. 标杆产品做法拆解

> 证据强度：S1–S14 已抓取；细分项中若原页面未写，明确标注「原文未述（基于抓取到的结构/截图信息的推断）」。数值均为推断的常见区间，不是官方令牌。

| 维度 | Linear | Zed | Raycast | Claude Code / Cursor / Copilot Chat |
| --- | --- | --- | --- | --- |
| 整体气质 | 冷静、信息密集但低噪；「结构被感知而非被看见」；暖灰中性色 | 编辑器本体优先，AI 不抢戏；agentic 布局也保留线程栏 | 键盘优先、紧凑、图标领航；单一焦点搜索框 | 会话为中心；活动/工具输出以紧凑行呈现，审阅在工作区原位发生 |
| 侧栏 | 调暗几档、比主区更灰；更高导航密度；小图标；选中靠阴影/底差+左侧条，无大块彩色圆角 | Agent Panel + Threads Sidebar 并排；可折叠进 rail | 按 projects 分组、自动归档；分区标题；紧凑行 | Claude Code：New/Projects/Artifacts… 顶部入口 + Pinned/Scheduled/Recents 分组；条目两行（repo/标题）；选中为弱底色，无描边 |
| 顶栏 | 页头只放标题+筛选项；倒 L 形 chrome 统一对齐；标签紧凑圆角、不占满整宽 | 极薄标题/标签行；工具栏图标化 | 搜索栏是顶栏本体；底部 action bar 替代分散按钮 | Claude Code 用一条细长上下文条（repo·branch·CI）；模式/模型控件沉到输入区而非顶栏堆徽章 |
| 对话区 | 列表视图行高紧凑、靠 hairline 分隔；详情进侧面板 | 助手面板是编辑器式 pane，内部用普通文本/代码，不套卡 | AI Chat 与 Quick AI 统一列表语言 | Claude Code：活动行「Read 3 files…」「Ran 2 commands」+ 内联工具行 + 原位 diff；VS Code：工具调用默认 Compact，已完成分组折叠；没有「每条消息一张卡」 |
| 输入区 | —（非对话产品） | — | 大搜索栏 + 底部 action bar + 右侧 accessory | 单一 tonal 容器：文本域无边框；下沿一行放 mode/model/上下文/发送；Claude Code 还承载排队消息；快捷键提示贴在控件旁或进 placeholder |
| 检查器/详情 | 侧面板展示 meta properties，与主列表用 1px 线分隔 | 面板系统（pane）间 1px 分隔 | Detail 面板承载右侧详情，行尾只放次要 accessory | Cursor：checkpoint 时间线可点；VS Code：working set / Changes 面板；全部是行列表而非嵌套卡片 |
| 设置 | — | 搜索驱动的设置编辑器 | 设置全文搜索；分组列表 | Claude Desktop：Settings > Desktop app 分组列表；无卡片墙 |
| 引导 | — | 空中央 pane 才显示欢迎页 | 首次启动直接进入搜索 | 引导/空态靠留白 + 少量中心元素；Claude Code 空态是输入框 + 建议行 |
| 命令面板 | Linear 的命令菜单（S1 未详述） | command palette 是全部动作入口 | 搜索框置顶、放大；Section 分组；行 = 图标+标题+副标题+右侧 accessory；选中弱色+指示条；底部 action bar 放快捷键 | VS Code Quick Open 同构：紧凑行高 ~28–36，无卡片、无行描边 |

**通用形状/层级原则（综合 S1–S5、S8、S12–S14）**
- 层级第一手段是表面色阶（canvas → sidebar → surface → raised）、第二是 1px hairline、第三是留白；阴影只给浮层（dialog/palette/dropdown/toast）。Linear 明确“边界柔化、导航调暗”，没有把内容都装进带阴影的卡。
- 圆角分级：交互控件 8–12、浮层 12–16；**不是所有内容块都 20**。列表行通常 6–10 且选中靠 tonal/指示条而非描边。
- 字号 ≤3 档最有效：标题 15–20 w600、正文 13–14、meta 12；页面内不出现多个同权重大标题。
- 密度：开发者工具行高 32–48 为主；导航/面板标题 12–13px，分区标题用 meta 大写字距而非 20px 粗体。
- 主色面积克制：Linear 减少蓝色 chrome；状态色只出现在状态点/文本，不做整行彩色描边。

## 3. 「卡片滥用」的行业替代手法

| 手法 | 做法 | 标杆出处 | 适用 |
| --- | --- | --- | --- |
| 细分隔线 hairline | 同级条目间 1px 低对比线（亮色约 #dfe5ee 级），首尾不加 | S2「separators reduced, rounded, softened」；S4 卡片内分隔线 | 设置分组内行、列表条目、工具行 |
| 无边列表 | 行只有 padding + 文字/图标，无底色无描边；hover 才出 overlayHover | S8 Raycast List.Item；S12 Claude Code Recents | 侧栏会话、命令面板、模型/会话选择器、建议列表 |
| 分区标题 | 12px meta、textMuted、可加字距，上方留 16–24px 空白；不配底色 | S8 List.Section；S10 Zed sidebar | 设置、侧栏分组、检查器 |
| 留白分组（proximity） | 组内间距 4–8、组间 24–32；能不用容器就不用 | S5「Let it breathe」「container only as fallback」 | 空态建议、设置分区、对话流 |
| 左侧强调条 | 选中/激活行左侧 2–3px 主色竖条 + 轻 tonal 或透明底，替代整块描边+填色 | S8/S14 选中态通用；S2 弱化描边 | 侧栏当前会话、面板选中项、单选行 |
| 内凹/tonal 面 | 用比画布略深/略浅的单一 tonal 块（无描边或仅 hairline）包裹“可交互复合体”：输入区、代码块、工具输出、终端 | Claude Code/VSCode composer；Linear elevated surfaces scoped by ThemeProvider（S3） | **只给少数真正的复合体**：composer、代码块、palette 浮层、对话框 |
| 行 hover 高亮 | 所有可点行 hover 用统一 overlay 蒙层（Linear `highlightMixin`，S3），焦点环 2px，不做 hover 位移/阴影 | S3；S8 | 侧栏、列表、建议项、icon button |
| inline tool row | 工具调用是一条紧凑行（图标 + 名称 + 状态点 + 耗时），展开后下方才出现 code 底块；成功态无需容器 | S12 Claude Code「Read 3 files / Ran 2 commands」；S13 VS Code Compact 折叠 | 对话区工具调用、思考折叠行 |
| 页签/分段为文字+短下划线 | 标签行不用全宽 TabBar 大底框，选中用 2px 短指示条 | S2 标签不占满整宽 | 检查器页签、设置分段 |
| 图标去容器 | 列表/空态/引导中图标直接线性 16–20px，不套彩色圆底；仅品牌/欢迎 hero 可用 1 个 tonal 衬底 | S2「unnecessary colored icon backgrounds removed」 | 会话项、建议项、引导左侧 |

**什么时候才该用卡片**（S4 归纳）：① 异构内容组成的浏览型集合（不同形状的摘要/预览）；② 仪表盘指标组/需要整块可点的大目标；③ 必须与周围内容在视觉上明显隔开的独立对象（用户消息气泡、权限确认、错误提示、对话框）；④ 叠加在画布上的浮层。**不该用**：同构重复条目（设置行、会话、命令、建议、提供方选项）、可对比的选项列表、仅仅为了“看起来现代”。

## 4. 当前界面诊断（after vs before 截图）

- `02-chat-empty-light.png`：三栏结构、侧栏新按钮、检查器标题比 before（顶栏有重复「1t-code」+ 大徽章、引导居中列）明显更干净；但空态 4 个建议变成 2×2 大圆角**卡片**（白色+描边+阴影+彩色圆底图标）过重；composer 外层大圆角卡里又嵌一个描边 TextField（**双层边框**）；侧栏「新建会话」仍是实底青色大按钮 + 白色搜索框卡，视觉上两个重块；顶栏仍有 3 枚描边胶囊（mock-1 / default / 中）。
- `04-settings.png`：左侧竖向导航 + 居中限宽列 + 底栏比 before 好很多；但整页仍是「每组设置一张卡」，卡内 4 个输入框又各自是描边卡（卡中卡），权限模式选中项是整块描边卡；层级主要靠边框而非留白/hairline。
- `05-palette.png`：选中行浅青 + 左侧指示条方向正确；但右侧「内置」标签被列表右边界裁切（只露半截），所有行图标相同（终端图标），行距偏松、右侧 meta 对齐不一致；滚动条压到右列文字。
- `01-onboarding.png`：from before 居中单列 → after 左大右小；但左栏是一张占满高度的 heroSurface 大圆角卡片，内部 60% 空白且无边框区分，右栏 4 个提供方又是 2×2 白卡片，整页两次“卡片”。
- `06-chat-dark.png`：与浅色图逐像素几乎一致，**深色主题未生效**（已知，抓图/主题切换缺陷）。
- `03-chat-reply-light.png`：抓到的是浏览器阿里云登录页（已知），对话回复态无有效视觉证据，无法评估助手消息容器实际效果。

## 5. 可执行建议（10 条）

### P0（直接影响“不要什么都用卡片”）

1. **助手消息去卡片化**：回复改为画布上的裸文本列（限宽 760），顶部一行 meta（sparkle 线性图标 + 模型 + 时间，右侧 hover 显示复制）；仅代码块、工具调用、思考块使用 tonal 内凹面（`codeBackground`+`codeBorder` 或 hairline）。理由：S12/S13 均无“消息卡片”，S2 “structure should be felt not seen”。同步修订 redesign-v2 §4.5“助手消息加卡片”条款。
2. **空态建议改为无边列表**：4 条建议改为 2 列无描边行（图标 16px 线性 `textMuted` + 14px 文本，高 40，hover `overlayHover`，可选极淡 hairline 分隔），去掉白色卡片、阴影与彩色圆底图标；空态主体只保留图标 + 标题 + 一行副标题。
3. **引导页去掉两处卡片**：左侧 heroSurface 大卡改为与右侧同一画布的 tonal 面板（或直接画布底色，仅用 1px hairline 竖分隔 + 品牌块 48px 衬底）；提供方 2×2 卡片改为单列单选行列表（每行：自绘单选 + 名称 bodyStrong + 副标题 meta，行间 hairline；选中 `primarySubtle` + 左侧 3px `primary` 条，不再整行描边）。
4. **设置页去“卡中卡”**：外观/模型/行为三组改为分区标题（meta 12 textMuted 或 section 15 w600）+ 分组内行列表（行高 48，行间 hairline，label 左 / 控件右）；输入框改无边框 tonal 字段（仅底部 1px hairline 或聚焦时描边）；权限模式改单选行不再整块描边卡；卡片仅保留给「关于/危险区」等独立对象。底部操作栏去阴影仅留上 hairline。
5. **修复 composer 双层边框**：外层单一 tonal 容器保留（这是少数该用卡的地方），内层 TextField 彻底去边框/去填充；次行左思考强度用无描边胶囊，右快捷键提示弱化为 meta；容器默认无阴影，聚焦仅 2px `focusRing`。
6. **顶栏与侧栏去重块**：顶栏 3 枚描边胶囊改为一行弱化 meta（状态点 + 文本 + `·` 分隔，如 `mock-1 · default · 中`），标题与 meta 同一行；侧栏「新建会话」改 tonal 行（surface/borderHairline 或无边框 hover 行，高 36），搜索改为无白底无边搜索行（图标+placeholder，hover 才显底）；「主题」三个图标合并为一个循环切换 icon button。
7. **修复命令面板裁切与视觉噪音**：右列「内置」被裁切必须修（给列表右侧 padding 或把 meta 移入行内副标题）；按类型区分图标（命令 `/`、会话、模型各自 16px 线性图标，`textMuted`）；行高降至 40–44，去掉宽松空白；选中行保留 `primarySubtle` + 左侧 2px 条；底部 kbd 单独成组；滚动条不与文字重叠。

### P1（质感与验收）

8. **阴影与圆角纪律**：阴影只允许出现在 dialog / palette / toast / dropdown；面板、设置、检查器、侧栏、助手消息一律 0 阴影、1px hairline；圆角收敛为控件 10–12、行 6–8、浮层 16（当前 20 用于几乎所有容器是“卡片感”来源之一）。
9. **检查器与工具行列表化**：子代理卡片、待办、用量指标改为行列表（hairline 分隔，状态=点+文字 meta，不彩色描边/不整行填色）；对话中工具调用改 inline tool row（折叠单行 32px，失败才在左侧 2px danger，展开后内凹 code 块）；用量数字用 tabular figures。
10. **补拍并验收视觉证据**：重拍 `after/real/06-chat-dark.png`（当前仍是浅色，需确认真实深色令牌：canvas/sidebar/surface 分层 + hairline）；重拍 `03-chat-reply-light.png`（当前抓到浏览器）并新增一张“注入 mock 回复 + 工具调用 + 代码块”的对话态截图，验证建议 1/9 的裸文本+内凹块效果；对照 before 复检对比度（正文 ≥4.5:1、边框 ≥3:1）与 hover/focus 态。
