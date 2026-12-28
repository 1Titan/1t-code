# AI 对话 / Coding Agent 对话界面设计调研

> 调研人：research-chat-ai　日期：2026-12-28　范围：聊天区消息布局、思考/工具/代码/diff 渲染、composer、空状态、审批
> 现状基线：`before/real/03-chat-reply-light.png`（右侧气泡 + “用户消息/助手消息”标签 + 填充式输入框 + 5 段思考条）、`after/real/02-chat-empty-light.png`（2×2 四张卡片 + 双层边框 composer）、`after/real/05-palette.png`（命令面板右侧“内置”标签被裁切）；代码侧 `message_tile.dart` 中助手消息被包进 `_assistantCard`（圆角 14 的卡片）、`_maxBubbleWidth = 560`。

## 1) 来源表

| # | 标题 | URL | 核实级别 | 要点 |
|---|---|---|---|---|
| 1 | NN/g — Empty-State Interface Design | https://www.nngroup.com/articles/empty-state-interface-design/ | 已抓取全文摘要 | 空状态三原则：说明状态、教学提示、给出直达路径；保持简短不堆砌；示例提示可作直达路径 |
| 2 | Baymard — Line Length Readability | https://baymard.com/blog/line-length-readability | 已抓取全文摘要 | 正文最优行宽 **50–75 字符**（含空格），过宽费眼、过窄节奏乱；超 100 字符用户易疲劳；WCAG 1.4.8 要求 ≤80 字符，**CJK ≤40 字** |
| 3 | Shape of AI — AI UX Pattern Library | https://www.shapeof.ai/ | 已抓取全文列表 | 关键模式：Stream of Thought（披露逻辑/工具/决策）、Action plan、Controls（流式中暂停/调整）、Verification（执行前确认）、Suggestions、Initial CTA、Model management、Follow up、Citations |
| 4 | Claude Code Docs — Interactive mode | https://code.claude.com/docs/en/interactive-mode | 已抓取全文 | `Ctrl+C` 中断/清空；`Esc` 中断回合；工作中 `Enter` 排队而非打断；`Alt+T` 开关思考；权限对话框用左右键切 tab、`Tab` 在 Yes/No 上追加评论；斜杠命令自动补全 |
| 5 | Claude Code Docs — Permissions | https://code.claude.com/docs/en/permissions.md | 已抓取全文 | 权限提示先展示“将做什么”（标题+描述+命令原文），再给选项：Yes / 本次不再询问（带匹配模式）/ 切换到 auto 模式 / No；底部显示按键；支持在回答上附理由，拒绝理由会回传给模型 |
| 6 | Anthropic Platform — Adaptive thinking | https://platform.claude.com/docs/en/build-with-claude/thinking/adaptive | 已抓取全文 | 思考按请求自适应，可能**不产生思考块**；强度用 effort 五档 low/medium/high/xhigh/max；用量字段 `thinking_tokens`；客户端必须同时处理有/无思考块 |
| 7 | Anthropic Platform — Extended thinking（旧） | https://platform.claude.com/docs/en/build-with-claude/extended-thinking | 已抓取全文 | 固定预算已弃用，迁移到 adaptive；思考块出现在每轮助手回合开头；预算≠上限 |
| 8 | Devin/Windsurf Docs — Cascade | https://docs.devin.ai/desktop/cascade/cascade | 已抓取全文摘要 | 模型选择器位于**输入框下方**；工作中输入回车排队；输入框右下角是 worktree 开关；Todo 列表直接嵌在对话流里；悬停原提示出现回退箭头；代码提议点 Accept 插入 |
| 9 | GitHub Docs — Copilot Chat cheat sheet | https://docs.github.com/en/copilot/reference/chat-cheat-sheet | 已抓取全文摘要 | 输入框内 `/` 命令、`@` 参与者、`#` 上下文变量三种触发；`/explain /fix /tests /clear /compact` 等斜杠命令 |
| 10 | OpenAI — ChatGPT Learn (/docs) | https://learn.chatgpt.com/docs | 已抓取（仅页面 mockup） | 侧栏分组 Pinned / Projects / Recents；composer 标题“What should we build?”+ 建议动作、项目选择、分支、模型选择器（紧凑胶囊）、麦克风与上箭头发送钮 |
| 11 | Cursor Blog — Cursor 2.0 | https://cursor.com/blog/2-0 | 已抓取（高层描述） | 界面“以 agent 为中心而非以文件为中心”；并行 agent；“快速审阅 agent 改了什么” |
| 12 | NN/g — The New Siri's Biggest Strength Is Not Intelligence | https://www.nngroup.com/articles/ai-assistant-context/ | 已抓取全文摘要 | 稀疏克制风格有帮助；建议只给助手真能做到的事；代价高/不可逆动作必须确认；进度步骤要让用户看得懂，不能只有活动标签 |
| 13 | NN/g — When Should You Disclose AI Use? (PACED) | https://www.nngroup.com/articles/disclose-ai-paced/ | 已抓取全文摘要 | AI 披露可为胶囊、图标、卡片或行内文字，需人类可读且可被读屏识别 |
| — | Cursor Docs（`/docs`、`/docs/chat/overview`） | https://cursor.com/docs/chat/overview → 308 到 docs.grok.com（子页 404） | 重定向未核实 | 未取到正文，不作论据 |
| — | NN/g — Streaming AI / Chatbot UX | https://www.nngroup.com/articles/streaming-ai/ 、`/articles/chatbot-ux/` | 404 未核实 | slug 不存在，不作论据 |
| — | NN/g — Line length | https://www.nngroup.com/articles/line-length/ | 404 未核实 | 行宽数据改用来源 #2 |

> WebSearch 本次返回大量低质/泛化结果（多为门户首页），故核心数据全部来自 WebFetch 直抓；以上 URL 为实际请求地址。ChatGPT / Claude 网页端为登录态，未能实测 DOM，界面结论以公开文档与 mockup 为准。

## 2) 消息与行宽规范

**行宽（实测/引用）**
- 正文行宽 50–75 字符（Baymard；Emil Ruder 50–60）；WCAG 1.4.8：拉丁 ≤80 字符、CJK ≤40 字。
- 换算到 Flutter 桌面：14sp 正文、1.6 行高，拉丁平均字宽 ≈0.52em ⇒ 70ch ≈ 510px；CJK 字宽 1em ⇒ 36 字 ≈ 504px。取 **聊天内容列 `maxWidth = 720°`（正文块 640–680）** 可同时满足“有代码块时够宽”和“正文不超限”。当前 `_maxBubbleWidth = 560` 对用户气泡合适，但**不应作为助手正文上限**（代码/表格会被挤窄）。
- 内容列在聊天区**水平居中**，两侧留 ≥24px 呼吸；不随窗口拉满。composer 与内容列同宽同轴（见 §5）。

**用户 vs 助手区分（去卡片化核心）**

| 维度 | 用户消息 | 助手消息 |
|---|---|---|
| 容器 | 可有气泡：填充色 `surfaceContainerHigh`，圆角 16（右下角 4），**无边框**，宽度 ≤ min(0.72×可用宽, 520) | **无容器**：直接铺在画布上，无背景、无边框、无阴影（删掉 `_assistantCard`） |
| 对齐 | 右对齐（或左对齐 + 缩进 0 亦可，二选一，全应用统一） | 左对齐，与内容列左缘齐平 |
| 头像 | 不放头像（桌面端用户知道“我”） | 24–28px 圆形/圆角头像或品牌 sparkle 图标，固定在首行 |
| 名称 | 不显示名称；时间戳放悬停/元数据行 | 首行 12sp 加粗“1t-code / 模型名”，紧邻头像；**不用“助手消息”“用户消息”这种说明书式标签** |
| 时间戳 | 仅悬停时出现在气泡右上，或相对时间（刚刚 / 12:03）12sp muted，省略则至少可在复制菜单里看到 | 同上；流式期间用“生成中 · 12s”，完成后隐藏或降到 11sp muted |
| 操作 | 悬停浮出复制/编辑（右上角，图标 16px，无底色） | 悬停/完成后在消息底部一行小图标：复制、重试、朗读（可选），默认低对比 |

**分段手段（替代卡片）**：消息之间留白 **24–28px**；助手消息左侧可加 2px 竖向细线（`outlineVariant`，仅在有工具调用/思考块的长回合出现）或干脆只靠留白；不要每条消息都画线，否则仍是变相卡片。

## 3) 助手回复「去卡片化」方案

1. **画布即容器**：助手文本直接渲染在聊天背景上（当前 before 截图就是这个形态，是对的）；删掉 `_assistantCard` 的背景/边框/圆角。
2. **身份靠首行而非外框**：`头像 24px + 模型名 13sp semibold + 时间 12sp muted` 一行，之后正文缩进与名称左缘对齐（或与头像右侧对齐，二选一）。
3. **一条模型回合 = 一个块**：思考折叠条 → 工具调用行（若干）→ 正文文本 → 末尾操作条，全部共享同一左缘，不再各自套卡。
4. **长内容用排版层级而非盒子**：标题 18/16sp、正文 14sp、行高 1.6；段落间距 12px；列表缩进 20px；引用左侧 3px 竖线；表格用细线。Shape of AI 的 Stream of Thought 强调“披露过程”，过程项应是轻量行，不是卡片堆。
5. **保持“稀疏克制”**（NN/g #12）：背景无纹理、无渐变，同一屏只有代码块/内联权限框/错误条这三种“有框元素”。

## 4) 思考 / 工具 / 代码 / 错误 / 审批

**思考块（thinking / reasoning）**
- 位置：助手回合最上方，**默认折叠**；参与流式的过程可见但不能抢正文。
- 折叠条样式（单行，无边框）：`◈ 已思考 12s  ▾`，12–13sp muted，高度 32px，点击展开；展开后为 13sp、行高 1.55、`onSurfaceVariant`，左侧 2px 细线 + 左内边距 12px，背景**不加卡片**，可加 2% 着色。
- 进行中：`◈ 正在思考… 3s`，文字微弱 shimmer 或末尾三点动画；思考完成自动折叠并改标题为“已思考 · 用时”；再次展开保留用户选择。若模型未返回思考块（adaptive thinking 可能为空，来源 #6），**不显示占位条**。
- 强度控制不要放在折叠条上；放到 composer（见 §5）。思考正文不进入复制/导出正文，复制回答只复制最终文本。

**工具调用（inline tool row）**
- 单行：`[状态图标 16px] [工具图标] 动词 + 目标（等宽路径）  ……  [耗时/结果摘要] [chevron]`，高 32–36px，整行 hover 背景 `surfaceContainerLow`，圆角 8，无边框。示例：`✓ Read  gui/lib/src/ui/features/chat/message_tile.dart   0.2s`。
- 状态：排队 ○ muted / 运行中 转圈或脉冲点 accent / 成功 ✓ 绿 / 失败 ✕ 错误色（行文字同步变错误色，并在行尾给“重试”文字按钮）。
- 点击展开输出：等宽 12.5–13sp，最大高度 280px 内滚动，长输出截断并给“显示全部”和“复制”。默认只展开失败项。
- 终端命令：标题行 `$ npm test`（等宽），下方输出默认折叠；运行中在行尾显示 spinner + 已运行时间。
- **文件 diff**：不套外层卡片，直接做“全宽代码块”式渲染 —— 顶部 40px 头栏：`▾ path/to/file.dart   +12 −4  [打开] [接受] [拒绝]`；主体等宽 13sp，`+` 行底色 green @ 12% 透明度、`−` 行 red @ 12%，行号列 2.5em muted；默认最多显示 20 行变更，超出“展开全部”，大 diff 摘要优先（增删行数 + 文件列表）。

**代码块**
- 圆角 10–12px，背景 `surfaceContainerLow`（深色 `surfaceContainerHigh` 的 3% 提亮），**无投影无边框**或 1px `outlineVariant@40%`。
- 头栏：语言标签 11sp 大写 muted 在左，复制按钮在右（始终可见或 hover 出现，带 2s“已复制”反馈）。字号 12.5–13sp 等宽，行高 1.5，水平滚动不折行；行内代码用 0.85em 等宽 + 浅底色 + 3px 圆角。
- 流式输出时给代码块底部一条 2px 进度/光标线，不要整块闪烁。

**错误与重试**
- 不用红色整卡。用行内条：左侧 3px 错误色竖线 + 16px 警示图标 + 一行人类可读原因（可展开技术细节）+ 右侧文字按钮 `重试` `复制错误`。
- 保留用户输入草稿与已完成的工具结果，重试只重发失败步骤（对 tool 错误）或整轮（对模型错误）；限流/网络错误显示“将在 X 秒后自动重试（取消）”（来源 #4 的取消语义）。

**权限确认（approval）**
- 低风险工具走**对话内联审批块**（插在对应工具行位置，非模态）：标题 `将运行命令`，下方等宽命令原文/文件路径 + 变更摘要，底部一排动作：`允许一次 (Enter)` `本次会话允许` `始终允许…` `拒绝 (Esc)`，其中“始终允许”显示将被记住的匹配模式（如 `npm test *`），`拒绝` 可附一句理由回传给模型（来源 #5）。
- 高风险（删除、写工作区外、网络上传、批量修改 >N 文件）才用模态确认，并要求滚动看完整命令。
- 审批期间 composer 保留只读草稿；批准后内联块收成一行 `✓ 已允许 npm test`。

## 5) Composer 最佳实践

- **形态**：桌面端用**贴合底部的内容列**（不漂浮在杂散位置、不左右通栏）：与消息列同宽（≤720px）水平居中，距底部 16–20px；单个圆角容器 radius 20–24，背景 `surfaceContainerLowest/High`，仅**一层** 1px 边框（聚焦时换 accent 或加 2px 外发光），柔和阴影 1 级。**当前 after 截图里“外容器 + 内层带边框 TextField”是双层框，必须去掉内部框**（`InputDecoration` 去 border，统一由容器画）。
- **内部布局（两行）**：第一行多行文本域（min 1 行、max 约 6 行，auto-grow，placeholder 写“输入消息或 / 命令”）；第二行工具条：左侧 `[模型选择器胶囊] [思考强度按钮]`，右侧 `[附件/上下文 @ # 图标] [快捷键提示（可选）] [发送/停止圆形按钮 36px]`。
- **模型选择器**：放在输入框工具条左侧（参考 Cascade“模型选择器在输入框下方”、ChatGPT mockup 的紧凑胶囊），显示模型短名 + chevron，点击弹列表；不要放顶部栏重复出现。思考强度同位置紧邻：`思考 · 中 ▾` 文字按钮，点开才显示五档或 slider（low/medium/high/xhigh/max 可映射为 关/低/中/高/最高），**不要像 before 截图那样把 5 段一直摊在输入框下面**。
- **发送 / 停止**：空闲时发送钮在输入非空时高亮（accent 填充 + 上箭头）；流式中变为**停止方块**（同位置），悬停提示“停止生成 (Esc)”。工作期间按 Enter 排队消息（在输入框上方以小 chip 显示“排队 1 条”，类似 Claude Code / Cascade），不要弹窗打断。
- **快捷键提示**：只保留 1 条、放输入框右下外侧 11sp muted，如 `Enter 发送 · Shift+Enter 换行`；`Ctrl+K 命令面板` 与 `/ 命令` 放空状态或帮助里，不挤在 composer 底栏双行。斜杠触发 `/` 时弹出命令面板，面板右侧 tag 列固定宽、不裁切（修复 05-palette 中“内置”被切）。
- **附件条**：已选文件/图片以 28px 高 chip 行显示在文本域上方，带 × 移除，不占卡片。
- 输入框不显示“大标题 + 卡片”外壳；无障碍：容器整体可聚焦，标签明确，焦点环可见。

## 6) 空状态 / 欢迎页（除了卡片还能怎么做）

现状问题：02 截图是 2×2 四张同尺寸卡片 + 圆形图标底盘，信息密度低、占位大、像落地页。替代方案（推荐 A 为主）：
- **A. 示例提示行列表**：居中标题 20–24sp“今天想改点什么？”+ 一行副标题；下方 4–6 条**单列提示行**（maxWidth 560）：`› 解释代码库结构`、`› 修复当前失败的测试`… 每行高 44px、仅底部 1px 分隔线、无图标底盘（左侧用 16px 线性图标或直接 `›`）、hover 整行 `surfaceContainerLow`、右端显示 ↵ 提示。点击即填入输入框（可在输入后编辑）或直接发送。
- **B. 分组快捷动作**：按任务分组（理解 / 修改 / 测试 / 审查），每组一行 12sp muted 小标题 + 2–3 个纯文字链接式动作（`/explain` `/fix` `/tests` `/review`），不做成按钮卡片。对应 Shape of AI 的 Suggestions / Templates 与 NN/g 空状态“直达路径”。
- **C. 最近会话**：空状态下方直接列 3 条最近会话（标题 + 相对时间 + 路径），可一键继续，取代左栏已完成功能重复展示。
- **D. 轻量边框列表**（若一定要有边界感）：用一个整体圆角 12 的**单一列表容器**装所有提示行，内部只用分隔线分项，而不是 N 张独立卡片。
- **E. 首次/空仓库特例**：单行引导 + `/orchestrator` 之类的真实能力提示（只推荐助手真能做的事，NN/g #12）；空仓库可显示“配置向导”一个文字链接，不铺开。
- 保持上方留白充足（垂直居中偏上 40%），整体视觉不超过“标题 + 一行说明 + 一组行”。

## 7) 对 1t-code 的 10 条可执行建议

| # | 优先级 | 建议 | 落点/参数 |
|---|---|---|---|
| 1 | P0 | 删除助手消息卡片：去掉 `_assistantCard` 的背景/边框/圆角，助手正文直接铺画布 | `gui/lib/src/ui/features/chat/message_tile.dart`：删除 `_assistantCard` 包裹，保留头像行 |
| 2 | P0 | 引入正文内容列：`maxWidth 720` 居中；助手正文块 `maxWidth 660`；用户气泡 `min(0.72×宽, 520)`、圆角 16/4、无边框 | `chat_view.dart` 列表项外包 `Align + ConstrainedBox`；正文行高 1.6 |
| 3 | P0 | 消息头重做：头像 24–28 + 模型名 13sp semibold + 相对时间 12sp muted；删掉“用户消息/助手消息”字样，时间戳不常驻右侧大标签 | `message_tile.dart` 的 role 标签与 copy 按钮改到悬停/末尾操作条 |
| 4 | P0 | Composer 去双层框：只保留外层圆角容器（radius 22、1px 边框、focus 时 accent），内部 TextField 无边框；容器与内容列同宽居中贴底 16px | `composer_bar.dart` 与 `_composer_views.dart` 的 `InputDecoration` |
| 5 | P0 | 思考强度从常驻大控件改为工具条上的紧凑 `思考·中 ▾` 文字按钮，点开弹五档；模型选择器胶囊放工具条左端，顶部栏不再重复显示 | `thinking_selector.dart` 改为 popup；`top_bar.dart` 去重 |
| 6 | P0 | 流式中发送钮替换为停止钮；工作期间 Enter 排队显示“排队 N 条”chip，Esc 中断；快捷键提示只留一行 `Enter 发送 · Shift+Enter 换行` | `composer_bar.dart` 键盘逻辑：`isStreaming` 分支 |
| 7 | P0 | 空状态去四卡片：改为“标题 + 一行说明 + 4–6 条单列提示行（分隔线、hover 高亮、右端 ↵）”，下方可选 3 条最近会话 | `chat_view.dart` 空状态组件；移除圆形图标底盘 |
| 8 | P1 | 思考块默认折叠单行 `◈ 已思考 12s ▾`，展开为左侧 2px 细线 + 13sp muted 文本（无卡片）；模型无思考块时不占位 | `thinking_panel.dart` |
| 9 | P1 | 工具调用改单行 inline row（图标+动词+等宽路径+耗时+状态），失败默认展开并带重试行尾操作；diff 用头栏 `path +n −m [接受][拒绝]` + 绿色/红色行底色全宽代码块 | `message_tile.dart` 中 `ToolCard` 重写；新增 _ToolRow/_DiffBlock |
| 10 | P1 | 低风险权限确认改为对话内联审批块（展示命令原文 + 允许一次/会话内允许/始终允许（显示匹配模式）/拒绝+理由），仅高风险走模态；错误用 3px 左侧竖线的行内错误条 + 重试/复制 | `permission_dialog.dart` 拆出内联变体；新增 error banner 组件；`ChatView` 在工具行位置插入 |

**附：另外两个小修**（非清单内）— 命令面板右侧 tag 列设固定宽 + 右内边距，修 05-palette 裁切；空状态里“输入问题或粘贴代码…”与 composer placeholder 重复，保留一处即可。
