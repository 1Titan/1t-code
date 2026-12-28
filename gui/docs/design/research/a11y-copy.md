# 可访问性与界面文案调研（desktop / Flutter）

适用 `gui/`（Flutter Windows 桌面，Material 3 Expressive）。基线：WCAG 2.2 AA + WAI-ARIA APG + Windows 可访问性 + Microsoft Writing Style Guide + W3C clreq。与 `../a11y-i18n.md` 配套；文案键以 `lib/src/i18n/gui_messages.dart` 为准（审计时 802 行，抽查约 70 条并与 `after/real` 截图逐项核对）。

## 1. 来源表

| # | 来源 | URL | 采信要点 |
|---|------|-----|----------|
| 1 | W3C WCAG 2.2 | https://www.w3.org/TR/WCAG22/ | 1.4.3 文本 4.5:1 / 大字（18pt 或 14pt 粗）3:1；1.4.11 非文本 3:1；2.4.7 焦点可见；2.4.11 焦点不被**整体**遮挡；2.4.3 焦点顺序；1.4.1 颜色非唯一手段；1.4.4 文本 200% 缩放；2.5.7 拖动需替代、4.1.3 状态消息均为 AA |
| 2 | WCAG 2.2 Understanding 2.5.8 | https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html | 目标最小 24×24 CSS px；例外：间距（以 24px 圆校验互不相交）、行内、UA 默认、必要、等效控件 |
| 3 | WCAG 2.2 Understanding 4.1.3 | https://www.w3.org/WAI/WCAG22/Understanding/status-messages.html | 状态消息 = 不改变上下文的内容变化（结果/等待/进度/错误）；须通过 role/properties 让 AT 无需移动焦点即可感知；`role=status`、`alert` 仅用于紧急、`log` 用于顺序更新 |
| 4 | APG Dialog (Modal) | https://www.w3.org/WAI/ARIA/apg/patterns/dialog-modal/ | 打开焦点移入；初始焦点首选最安全/最常用控件；Tab/Shift+Tab 循环；Esc 关闭；关闭后焦点回触发元素；`role=dialog aria-modal=true`，由可见标题命名 |
| 5 | APG Listbox | https://www.w3.org/WAI/ARIA/apg/patterns/listbox/ | focus 落到已选项或首项；↑↓ 移动，Home/End 建议支持（>5 项）；type-ahead；`option` + `aria-selected`；可用 aria-activedescendant 替代移动 DOM 焦点；动态集合报 setsize/posinset |
| 6 | APG Tabs | https://www.w3.org/WAI/ARIA/apg/patterns/tabs/ | Tab 进入 tablist 落在当前 tab，Tab 离开进入 tabpanel；←/→ 循环，Home/End 可选；自动/手动激活两种模型；`aria-selected` + `aria-controls`；无聚焦内容的 panel 自身可聚焦 |
| 7 | APG Combobox | https://www.w3.org/WAI/ARIA/apg/patterns/combobox/ | 输入框 `role=combobox` + `aria-expanded` + `aria-controls`；listbox 弹层用 `aria-activedescendant`（焦点留在输入框）；↓ 进入弹层、Enter 接受、Esc 关闭并还焦点；Tab 不进入弹层 |
| 8 | APG Toolbar | https://www.w3.org/WAI/ARIA/apg/patterns/toolbar/ | 整个 toolbar 一个 Tab 停靠点（roving tabindex）；←/→/Home/End 在内部移动；`role=toolbar` + 标签 + `aria-orientation` |
| 9 | Microsoft Learn：Accessibility overview | https://learn.microsoft.com/en-us/windows/apps/design/accessibility/accessibility-overview | 可访问名称是最重要信息；图标与颜色并用；不能阻止高对比主题覆盖（禁硬编码色）；按系统缩放适配文本；Narrator 支持 tab 遍历与整体朗读两种模式 |
| 10 | Microsoft Learn：Keyboard interactions | https://learn.microsoft.com/en-us/windows/apps/design/input/keyboard-interactions | Tab 顺序与视觉顺序一致；初始焦点放在最可能的主动作，**禁止**放在破坏性/负面结果控件；Space/Enter 激活；Esc 仅关闭临时 UI 并还原；F6 在区域间切换；快捷键（Ctrl+…）只在菜单/tooltip 中展示且全局一致 |
| 11 | Microsoft Learn：Contrast themes | https://learn.microsoft.com/en-us/windows/apps/design/accessibility/high-contrast-themes | 对比度主题典型 ≥7:1；四套内置主题（Aquatic/Desert/Dusk/Night sky）；弹层/对话框建议 2px 边框；禁止硬编码颜色，使用系统颜色语义；`GrayText` 只用于禁用，`Hotlight` 只用于链接 |
| 12 | Flutter 官方可访问性文档 | https://docs.flutter.dev/ui/accessibility-and-internationalization/accessibility | 对比度 ≥4.5:1（禁用态除外）；点击目标 ≥48dp（本桌面基线放宽到 24dp + 间距）；用 `Semantics(label/button/header/liveRegion)`、`SemanticsService.sendAnnouncement(View.of(context), msg, Directionality.of(context))`（旧版 `announce`）；`TextScaler`/`MediaQuery.textScalerOf`；`MediaQuery.disableAnimationsOf`；`highContrastTheme` |
| 13 | Apple HIG Accessibility | https://developer.apple.com/design/human-interface-guidelines/accessibility | 文本 4.5:1 / 大字 3:1 / 控件图形 3:1；颜色不得单独承载状态（颜色 + 图标 + 文字）；Reduce Motion 用淡入淡出替代位移/缩放；VoiceOver 标签动词化、不用「Button」；命中区不小于 44pt 且间距 ≥8pt |
| 14 | Microsoft Writing Style Guide | https://learn.microsoft.com/en-us/style-guide/welcome/ | 语气 warm/relaxed、crisp/clear、ready to lend a hand；简洁直白；bias-free；全球本地化（避免习语） |
| 15 | W3C clreq（中文排版需求） | https://www.w3.org/TR/clreq/ | 汉字与西文混排需可读间距（竖排 ≤1/4 字宽，横排由排版引擎处理）；全角标点占一汉字宽；省略号占两汉字宽（两个 U+2026）；禁止在正文中使用全角 ASCII 字母数字；破折号/省略号不可跨行拆开 |

## 2. 键盘与屏幕阅读器验收清单（针对本 GUI 的 15 条可测项）

1. 首个 Tab 停靠点是「跳到主内容」（视觉隐藏、聚焦显示），Enter 后焦点进入对话记录容器（`Semantics(header: true, label: gui.chat.transcriptLabel)`），再次 Tab 进入内容。
2. 仅用 Tab/Shift+Tab 走完 侧栏 → 顶栏（标题/模型/权限/思考/检查器开关）→ 对话记录 → 输入区 → 检查器 的顺序，与视觉顺序一致；无 `ExcludeFocus` 隐藏可见控件。
3. 每个可聚焦控件在浅色、深色、高对比三种主题下都有 2px `focusRing`（≥3:1）且不被父容器 `Clip` 裁切。
4. 焦点项不被吸底输入栏或顶栏整体遮挡（2.4.11）：会话列表、斜杠面板、待办列表聚焦滚入时使用 `Scrollable.ensureVisible` + 顶/底 `scrollPadding`。
5. 所有模态框：打开后焦点进入对话框内首个安全操作；Tab/Shift+Tab 循环不逃逸（`TraversalEdgeBehavior.closedLoop`）；Esc 关闭；关闭后焦点回触发元素（已销毁则回输入框）；背景可访问性节点被屏蔽。
6. 破坏性确认（放弃并新建、结束任务并退出、放弃更改）默认焦点在取消/继续编辑按钮，不在确认按钮。
7. 斜杠面板：输入 `/` 打开后焦点仍在输入框；↑↓ 移动高亮项并播报项名；Tab 补全；Enter 执行；Esc 关闭并回输入框；输入过滤后通过 live region 播报「匹配 N 条命令」；无匹配时播报空态文案。
8. 模型选择/恢复会话对话框：搜索框有 label；过滤结果数变更播报；Enter 选中高亮项；失败时内联错误（图标 + 三文字）以 live region 播报且保留输入与焦点。
9. 检查器 Tab（子代理/待办/用量）：Tab 进入落在当前 tab，←/→ 循环切换（或 Space/Enter 激活），Home/End 首尾；Tab 离开进入 tabpanel；每个 tab 暴露 `selected` 状态与可见文字标签。
10. 状态徽标（工具状态、子代理状态、连接状态、待办状态）在灰度截图下仍可区分：每态不同图标 + 文字；选中会话除色块与左条外还有勾选图标 + `selected: true`。
11. 文本对比度：正文/标签 ≥4.5:1（含 12px `textMeta` 的「全部会话…」「最近会话」等弱化文字）；非文本图标/边框/焦点环/状态色 ≥3:1。
12. 目标尺寸：所有 IconButton（发送、停止、检查器折叠 `»`、复制命令、权限关闭等）可点热区 ≥24×24（建议 40×40），相邻小于 24 的目标以 24px 圆校验不重叠；「跳过」等纯文字按钮保持 ≥24px 高。
13. 动态播报只发生在状态转换：任务开始、任务结束、权限请求到达、工具失败、复制成功各一次，内容与 `gui.shared.announce.*` 一致；流式 token 不逐字播报；`liveRegion` 与 `announce` 不同时对同一事件触发（避免重复朗读）。
14. 高对比模式（`MediaQuery.highContrastOf == true`）：边框 2px、焦点环 3px、无阴影层级、状态图标与文字可见；不依赖 `primaryWeak`/`surfaceRaised` 等低对比填充区分区域。
15. 减少动效 + 200% 文本：`disableAnimationsOf == true` 时无位移动画/骨架微光；`textScaler 2.0` 下 600 与 1200 宽无 overflow，按钮不省略号截断，标题副行（cwd/模型）截断时完整值在 tooltip 与 Semantics label 中可读；Ctrl+K/B/N/,/G 全局可用且单键不拦截中文输入法组合态。

## 3. 文案审查（key → 现文案 → 建议文案，zh / en 成对）

| key | 现行（zh / en） | 建议（zh / en） | 理由 |
|-----|----------------|----------------|------|
| `gui.chat.empty.body` | 输入问题或粘贴代码，Enter 发送，Shift+Enter 换行 / Ask a question or paste code. Enter to send, Shift+Enter for a new line | 输入问题或粘贴代码，或从下方选择示例 / Ask a question or paste code, or pick an example below | 快捷键提示已在输入栏底部常驻，空态重复且「Enter 发送」与「Shift+Enter 换行」缺「按」，中文逗号后多出空格 |
| `gui.composer.placeholder` | 输入消息，/ 查看命令 / Type a message, / for commands | 输入消息，输入 / 使用命令 / Type a message, or type / for commands | 现文案「，/ 」易读成「或」；补出动词「输入 /」与 en 对齐 |
| `gui.composer.placeholder.orchestrator` | 输入你的愿望，/ 查看命令 / Describe your wish, / for commands | 输入任务愿望，输入 / 使用命令 / Describe your wish, or type / for commands | 同上；同时统一「愿望」概念用法 |
| `gui.composer.shortcut.slash` | / 查看命令 / / for commands | 按 / 查看命令 / Press / for commands | 快捷键提示统一「按 + 键 + 动作」；en 统一 "to" 句式 |
| `gui.composer.shortcut.palette` | Ctrl+K 打开命令面板 / Ctrl+K to open the command palette | Ctrl+K 命令面板 / Ctrl+K for command palette | 与输入栏底部提示行同处展示时避免与「/ 查看命令」长句拥挤；快捷键串 `Ctrl+K` 无空格 |
| `gui.palette.hint.navigate/run/close` | ↑↓ 选择 / Enter 执行 / Esc 关闭；en: ↑↓ navigate / Enter run / Esc close | ↑↓ 选择 · Enter 执行 · Esc 关闭；en: ↑↓ to navigate · Enter to run · Esc to close | 截图 05 中三条提示无分隔符连在一起；en 缺介词且与 `shortcut.send` 的 "Enter to send" 不一致 |
| `gui.palette.group.builtin` | 内置命令 / Commands | 内置命令 / Built-in commands | 与 `Custom commands` 成对，en 缺 "Built-in" |
| `gui.slash.empty` | 没有匹配的命令 / No matching commands | 没有匹配的命令，按 Esc 关闭 / No matching commands. Press Esc to close. | 空状态需给出下一步操作；en 补句号 |
| `gui.thinking.shortLabel`（输入栏芯片） | 中 / Thinking（截图仅显示「中」） | 思考：中 / Thinking: Medium | 芯片只显示单字「中」语义不明；需带对象名，S2 播报为「思考：中，按钮」 |
| `gui.composer.thinkingChanged` | 思考强度：{level} · {name} / Thinking level: {level} · {name} | 思考强度：{name} / Thinking level: {name} | `{level}` 疑为数字挡位 id，用户与读屏无法理解；只播报可读名称 |
| `gui.thinking.off` | 关闭 / Off | 不思考 / Off | 「关闭」与关闭对话框/关闭面板冲突；「不思考」明确是强度档位 |
| `gui.cmd.thinking.usage` | [挡位] / [level] | [强度] / [level] | 与 `gui.thinking.label`「思考强度」、`gui.composer.thinkingChanged` 统一，去掉「挡位」行话 |
| `gui.stats.thinking_level` | 思考挡位 / Thinking level | 思考强度 / Thinking level | 同上；`gui.cmd.thinking`「调节思考强度」已用强度，三处需统一 |
| `gui.shell.stats.tokens` / `stats.tooltip` | {tokens} tokens；用量 {tokens} tokens · 费用 {cost} / Usage {tokens} tokens · cost {cost} | {tokens} Token；Token 用量：{tokens} · 费用：{cost} / {tokens} tokens; Usage: {tokens} tokens · Cost: {cost} | 与 `gui.stats.tokens`「Token 用量」及 `gui.stats.tokens.*` 统一大小写；tooltip 用冒号分隔标签与值；费用标注为估算（`估算费用`） |
| `gui.stats.context.value` | {used} / {window} tokens · {pct}% / 同左 | {used} / {window} Token · {pct}% / 同左 | 中文界面用「Token」；斜杠两侧保留空格仅用于计数并列 |
| `gui.stats.messages` | 消息 {messages} 条 · 工具调用 {tools} 次 · 事件 {events} 条 / {messages} messages · {tools} tool calls · {events} events | 消息 {messages} 条 · 工具调用 {tools} 次 · 事件 {events} 条 / Messages: {messages} · Tool calls: {tools} · Events: {events} | 标签与值用冒号更易扫读，且不与中文量词结构强绑定 |
| `gui.todos.progress` | {done}/{total} / 同左 | 视觉同左；Semantics：已完成 {done} 项，共 {total} 项 / {done} of {total} completed | 「2/5」读屏会读成「二斜杠五」；需独立语义标签 |
| `gui.dialog.permission.queue` | {current} / {total} / 同左 | 视觉同左；Semantics：权限请求 {current}，共 {total} 个 / Permission request {current} of {total} | 同上；斜杠计数统一两侧空格 |
| `gui.orch.badge.count` / `main.agent_count` | {count} 子代理 / {count} agents | {count} 个子代理 / .one: {count} agent，.other: {count} agents | 中文缺量词「个」；英文需单复数键（a11y-i18n §3 已规定 .one/.other） |
| `gui.orch.status.queued` | 排队等待派发 / Queued for dispatch | 排队中 / Queued | 徽标文案应 2–4 字，长句在卡片内换行破坏徽标对齐；详情进 tooltip |
| `gui.orch.status.done` | 已完成，等待主代理验收 / Done, awaiting main agent review | 已完成 / Done （tooltip：等待主代理验收 / Awaiting main agent review） | 同上；10 字徽标在窄检查器必然截断 |
| `gui.orch.status.waiting_permission` | 等待权限确认： / Awaiting permission: | 等待权限确认 / Awaiting permission | 徽标不应以冒号结尾；冒号属于拼接句式，违反禁止拼接片段的取词规则 |
| `gui.orch.empty.start` / `action.start` | 用 Orchestrator 开始 / Start with Orchestrator | 启动 Orchestrator / Start Orchestrator | 动词优先、更短；与 `gui.orch.exit`「退出多智能体模式」动作对仗 |
| `gui.orch.empty.enter_wish_hint` | 用 /orchestrator <愿望> 开始 / Start with /orchestrator <wish> | 输入 /orchestrator <愿望> 开始 / Type /orchestrator <wish> to start | 「用…开始」不带执行动词，改为与输入框动作一致 |
| `gui.onboarding.point1` | 多模型提供商，一键切换 / Multiple model providers, one-click switching | 多个模型提供商，随时切换 / Multiple model providers, switch anytime | 「一键」属营销黑话（a11y-i18n §3 禁用）；「随时」准确 |
| `gui.onboarding.tagline` | 在桌面上与你的 coding agent 协作 / Work with your coding agent on the desktop | 在桌面上与编码代理协作 / Work with your coding agent on the desktop | 中文界面夹小写英文词组且术语不统一（其余处用「子代理/助手」）；en 保持 |
| `gui.onboarding.point3` | 多智能体 Orchestrator 协作 / Multi-agent Orchestrator collaboration | 使用 Orchestrator 进行多智能体协作 / Collaborate with Orchestrator agents | 补齐动词使要点成句 |
| `gui.chat.error.title` | 出错了 / Something went wrong | 回复中断 / Reply interrupted | 「出错了」无对象无原因；错误三要素：发生了什么（回复中断）+ 为什么（`{error}` 可空时用连接失败）+ 怎么办（重试按钮） |
| `gui.chat.error.retry` | 重试 / Retry | 重新生成 / Regenerate | 明确重做的对象是回复而非发送动作时用动词+对象 |
| `gui.dialog.question.title` | 需要你的选择 / Your choice is needed | 请选择处理方式 / Choose how to proceed | 问句/祈使句更直接；en 去被动 |
| `gui.dialog.question.empty` | 没有可选项 / No options available | 没有可选项，请关闭后在输入框说明你的选择 / No options. Close this dialog and describe your choice in the message box. | 空态需「说明 + 下一步」；en 补句号 |
| `gui.dialog.model.empty` | 该提供方未返回模型 / This provider returned no models | 该提供方未返回模型，可在下方输入模型名 / No models returned. Enter a model name below. | 同上；与 `loadError` 的「可直接输入模型名」衔接 |
| `gui.dialog.common.errorPrefix` / `orch.status.error_prefix` | 出错： / Error: | 错误： / Error: | 与 `gui.chat.role.error`「错误」统一术语；「出错」口语化 |
| `gui.dialog.permission.allowAlwaysHint` | 将写入项目 .1t-code/settings.local.json / Saves to project .1t-code/settings.local.json | 选择后，此规则将保存到 .1t-code/settings.local.json / Saves this rule to .1t-code/settings.local.json | 现文案无主语，读屏单独朗读时不知指什么 |
| `gui.cmd.doctor` vs `info.title.doctor` | 环境与能力自检 / Environment and capability self-check；环境自检 / Diagnostics | 环境诊断 / Diagnostics（两处同文） | 同一功能三个叫法且 en 不一致；「诊断」比「自检」更常见 |
| `gui.cmd.skills` / `info.empty.skills` | 列出可用 skills；未发现 skills（…） / List available skills；No skills found (…) | 列出可用 Skills；未发现 Skills（…） / 同左 | 产品名词 Skills 大小写与 `gui.dialog.info.title.skills`「Skills」统一；`skill` 作为中文句中的专名首字母大写 |
| `gui.chat.selection.copyHint` | 可拖选文本后按 Ctrl+C 复制 / Drag to select text and press Ctrl+C to copy | 拖选文本，按 Ctrl+C 复制 / Drag to select text, then press Ctrl+C to copy | 「可…后按」多一层情态；与「按 + 键」句式统一 |
| `gui.orch.tab.label` / 检查器页签 | 子代理 / Agents | 子代理 / Agents（不变）；页签语义补数量：子代理，{count} 个 | 英文 tab 与「Agents」标题重复时靠 selected/count 语义区分 |
| `gui.shell.connection.disconnected` / `error` | 未连接 / Disconnected；连接出错 / Connection error | 未连接引擎 / Not connected；连接失败 / Connection failed | 两态仅靠颜色与一词区分，需更明确对象与动作结果；状态徽标各配不同图标 |
| `gui.settings.permissionMode` 选项（截图 04） | default · 每次确认 | 标准（每次确认） / Default (ask every time) | 界面直接显示配置 id `default`（顶栏徽章同样显示原始 id）；设置项需中英文档名键 |
| `gui.shell.partialFailures.mcp` / `models` | {count} 个 MCP 服务未连接 · 查看详情 / … · View details | 拆为徽标「{count} 个 MCP 服务未连接」+ 链接按钮「查看详情」 / "{count} MCP servers not connected" + "View details" | 链接不能藏在整句文本中；需独立可聚焦按钮与 `Semantics(button: true)` |
| `gui.orch.batch.summary` | {done} 完成 · {failed} 出错 · {cancelled} 取消 / {done} done · {failed} failed · {cancelled} cancelled | {done} 已完成 · {failed} 失败 · {cancelled} 已取消 / {done} done · {failed} failed · {cancelled} cancelled | 与 `status.*`（已完成/已取消）和 `tool.status.error`（失败）用词一致 |

截图核对备注：`after/real/06-chat-dark.png` 与 `02-chat-empty-light.png` 画面完全相同（未呈现深色主题）；`after/real/03-chat-reply-light.png` 捕获的是阿里云登录页浏览器窗口而非应用。建议 shotharness 复拍后再做视觉验收。另：截图 02 中侧栏工作目录副标题 `one_t_gui_shots_20261228_215724/work...` 与顶栏「cwd · 模型」副标题均被截断，需保证完整值在 tooltip / Semantics label 中可读；斜杠面板（截图 05）右侧「内置」徽标被滚动条压住、底部计数仅显示「23」缺单位（应为「23 条命令」）。

## 4. 标点与排版规则

1. **中文全角、英文半角**：中文句内使用全角 `，。；：？！（）「」`；英文摘要使用半角 `, . ; : ? ! ()` 且标点后一个空格。中英混排句子按语言主体选标点，不混用（禁止「输入消息,/ 查看命令」）。
2. **中英/数字间空格**：汉字与拉丁字母、数字、快捷键串之间加一个半角空格（「输入 3 个」「按 Enter 发送」「Ctrl+K 命令面板」）；全角标点两侧不再额外加空格（「发送，Shift+Enter」而非「发送， Shift+Enter」）；数字与量词/单位之间按语言习惯：中文量词紧贴（「3 条」中数字与「条」之间有空格，是上面的通用规则）、英文单位前空格（`12.3k tokens`、`24 px`），`%`、`$` 紧贴数字（`85%`、`$0.0123`）。
3. **省略号**：UI 统一单个 U+2026 `…`（「正在加载…」「全部会话…」），禁止 `...`；整词随省略号一同本地化，不保留 ASCII 点；按钮文案带 `…` 仅表示「将打开需进一步输入的对话框/选择器」，否则去掉（如「开始对话…」不适用）。
4. **快捷键写法**：修饰键+键无空格、首字母大写（`Ctrl+K`、`Shift+Enter`、`Ctrl+,`、`Ctrl+G`）；提示行格式「键 + 空格 + 动作」，多项以 ` · ` 分隔，中文动作前可加「按」；按钮内快捷键用末尾括号（「发送 (Enter)」）；不写 `Ctrl + K`、`ctrl+k`、`CMD+K`。
5. **引号与斜杠**：中文用「」或“”统一其一，不混用；命令 `/help` 与路径紧贴不插空格；并列计数 `2 / 5` 两侧空格；范围号用 en dash `–`（已有 `{min}–{max}`），不用 `-` 或 `~`。
6. **英文句法与大小写**：采用 sentence case；按钮与菜单项为动词短语、首字母大写（`Save changes`、`Discard and start new`）；专有名词保留大写（`API key` 按 Microsoft 风格小写 key，标题 `API Key` 与标签 `API Key 环境变量名` 统一为 `API key`/`API Key` 之一，建议标签用 `API key`）；完整句子加句号，片段标签不加句号；禁止全大写长文本与感叹号。
7. **数字与单位**：token 千分位 `,`，≥10000 用 `12.3k`；费用 `$` 不随语言变，<$1 四位小数、≥$1 两位；百分比无空格；时长 `1.2s` / `1 分 20 秒` 在 zh/en 同构。
8. **禁用/慎用词表**：一键、极速、智能、震撼、秒开、极致（营销黑话）；「确定/是」（无对象确认，改为动词+对象）；「出错了」（无原因）；「挡位」（行话，改「强度」）；原文暴露的配置 id（`default`、`auto`、`yolo` 等）在界面须映射为本地化名称；全大写 `ORCHESTRATOR`；「…」写成 `...`；中文句中未大写产品名词（`skills` → `Skills`、`coding agent` 中文语境改中文术语或统一为「编码代理 / Coding Agent」）。
9. **术语统一表**：session=会话，conversation=对话，sub-agent=子代理，orchestrator=Orchestrator（zh 可保留英文，须全界面一致），thinking level=思考强度（en Thinking level），permission mode=权限模式，usage=用量，cost=费用（估算），workspace=工作区，working directory=工作目录，transcript=对话记录。
10. **长度**：英文按中文 +35% 预留；状态徽标中文 ≤4 字（「已完成」「运行中」「排队中」「待授权」），英文 ≤14 字符（`Done`、`Running`、`Queued`）；按钮 ≥2 汉字+对象（`允许一次`、`始终允许`、`拒绝` 保持）。

## 5. 状态不仅靠颜色与 ARIA 模式的 Flutter 实现注意点

- **Dialog（APG modal）→ Flutter**：`showDialog`/`DialogRoute` 自带模态语义；为对话框根加 `Semantics(scopesRoute: true, explicitChildNodes: true, namesRoute: true, label: title)`，标题用 `Semantics(header: true)`；`barrierDismissible: false` 由 `PopScope(canPop:)` 控 Esc；首焦点用 `FocusNode(autofocus: true)` 指向最安全/最常用控件（破坏性确认聚焦「取消/继续编辑」）；`FocusTraversalGroup(policy: ReadingOrderTraversalPolicy())` + `TraversalEdgeBehavior.closedLoop` 保证 Tab 不逃逸；关闭时在 `then`/路由完成回调里恢复触发节点焦点（`triggerFocusNode?.requestFocus()`，销毁则回 composer）。背景自动被 `ModalBarrier` 的 `Semantics(blocksRoute: true)` 屏蔽，勿手写 `ExcludeSemantics`。
- **Listbox / Combobox（斜杠面板、模型/会话搜索）→ Flutter**：无 `aria-activedescendant`，二选一：(a) 焦点留输入框，高亮项通过 `Semantics(liveRegion: true)` 的隐藏状态节点播报「已选第 N 项，共 M 项：/help 显示帮助与快捷键」并在 300ms 去抖，关闭时移除节点；(b) 真实焦点移入弹层，弹层项用 `FocusNode` + `Semantics(selected: true, button: true, inMutuallyExclusiveGroup: true)`，Esc 用 `Shortcuts`+`DismissIntent` 关闭并回输入框。输入框加 `Semantics(label: '搜索命令、会话或模型', hint: ...)`，结果数变化用 `liveRegion`（不逐字播报每次按键）；空态文案同样需要可播报（`Semantics(liveRegion: true)` 包裹空态文本）。
- **Tabs（子代理/待办/用量）→ Flutter**：Material `TabBar` 已输出 `tab` 语义（selected/button）；若自绘页签，必须 `Semantics(button: true, selected: isSelected, label: '子代理，3 个')`，容器 `Semantics(container: true, explicitChildNodes: true, label: '工作台视图')`，panel `Semantics(container: true, label: tabLabel)`；←/→/Home/End 用 `Shortcuts(LogicalKeySet(...))` + `Actions`，焦点节点 `FocusNode` 列表或默认 `TabBar` 的 `FocusTraversalGroup`。切换后不自动把焦点移入 panel，保持 APG 语义。
- **Toolbar（顶栏模型/权限/思考/检查器 chips）→ Flutter**：整行一个 Tab 停靠点（roving tabindex / `FocusTraversalGroup` + 自定义 `FocusNode` 列表，←/→ 移动，Home/End 首尾），`Semantics(container: true, explicitChildNodes: true)`；每个芯片是按钮：`Semantics(button: true, label: '思考强度：中', hint: '按 Enter 打开选择')`，非按钮的纯展示徽章不要包 `button: true` 与 `InkWell`。
- **状态消息（4.1.3）→ Flutter**：一次性事件用 `SemanticsService.sendAnnouncement(View.of(context), msg, Directionality.of(context))`（Flutter 3.35+；旧 API `SemanticsService.announce` 已弃用），只在状态转换时调用：任务开始（`runningStarted`）、结束（`runningFinished`）、权限到达（`permissionArrived`）、工具失败（`toolFailed`）、复制成功（`copied`）；流式输出不播报，只在开始/完成/错误/取消各一次。持续可见状态（StatusBadge「运行中」、权限队列计数、更新后的待办进度）用 `Semantics(liveRegion: true, label: ...)`，但**不要**同时对该节点调用 `announce`（会双重朗读）；Toast/SnackBar 在 `disableAnimations` 下设 `duration` 足够长（或常驻带关闭按钮）。
- **状态不仅靠颜色**：每个状态 = 图标（形状各异：pending=时钟、running=进度环、success=对勾、error=感叹号、denied=禁行斜杠、cancelled=方框）+ 文字 + 语义；侧栏「已连接」现仅绿点+文字，四态（已连接/连接中/未连接/出错）需不同图标与形状（连接中再配 spinner）；会话选中 = 3px 左条 + `primaryWeak` 底 + 勾选图标（缺勾选图标时色盲用户仅靠位置难以确认）+ `Semantics(selected: true)`；风险等级低/中/高同时有文字标签与不同图标，不仅换色；斜杠面板来源徽章（内置/自定义/Skill）用不同图标或文字缩写，不只用色调差异。
- **对比度与高对比**：所有文本走语义令牌，12px `textMeta`（侧栏「全部会话…」「最近会话」）必须 ≥4.5:1，浅色主题下 `primary` 仅 4.24 时改用 `primaryActive`（已在 `sidebar_nav.dart` 修正）；`MediaQuery.highContrastOf(context)` 为真时切到 `highContrastTheme`：边框 2px、焦点环 3px、去阴影改描边、禁用态用独立 `disabledText`（勿复用次级文本色）；禁止硬编码颜色，否则覆盖 Windows 对比度主题。
- **焦点可见与不被遮挡**：自定义 `InkWell/GestureDetector`（会话行、斜杠项、工具卡头、分段按钮每段）用 `FocusableActionDetector` + `MaterialStateProperty` 自绘 2px `focusRing`（offset 2px），焦点环不随 `ClipRRect` 裁切（ring 画在裁切外层）；列表用 `Scrollable.ensureVisible` + `scrollPadding`（顶栏 64 / 输入栏 120+ 高度）满足 2.4.11；斜杠面板定位在输入框上方时不给面板加遮罩焦点陷阱，保证输入框焦点不被遮。
- **目标尺寸与密集控件**：IconButton 保持 40×40 热区（≥24×24 且 24px 圆不重叠）；「跳过」「全部会话…」「复制命令」等小号文字按钮高度 ≥24，必要时用 `ConstrainedBox(minHeight: 32)`；`MaterialTapTargetSize.padded` 统一设置，不做 `shrinkWrap` 缩热区。
- **减少动效**：统一读取 `MediaQuery.disableAnimationsOf(context)`：`AnimatedContainer/AnimatedSwitcher/PageTransition` 时长置 `Duration.zero`，骨架 shimmer 换静态色块，思考/分段滑块直接跳变，spinner 保留但配文字（「运行中」）；页面切换不依赖位移。Windows 关闭「动画效果」时 Flutter 会设置该标记，用 widget 测试注入 `disableAnimations: true` 覆盖。
- **200% 文本**：所有文本容器不设固定高度，标签用 `Flexible`/`Wrap`；关键按钮不禁 `ellipsis`；顶栏副标题（cwd · 模型）单行省略时必须提供 `Tooltip` + `Semantics(label: 完整 cwd)`；芯片（`mock-1`、`default`、`中`）高随文本缩放，防止在 600 宽溢出。
- **焦序与跳过**：「跳到主内容」用 `FocusNode(autofocus: false)` 放首位，视觉隐藏用 `Opacity/offstage` 仅在聚焦时显现（不要 `Visibility(visible:false)` 导致不可聚焦），激活后 `mainFocusNode.requestFocus()`；主内容容器 `Semantics(container: true, explicitChildNodes: true, label: gui.chat.transcriptLabel)` 并配 `Scrollable.ensureVisible`。
- **输入法兼容**：`CallbackShortcuts`/`Shortcuts` 拦截单键（`/`、`↑↓`、`Enter`）时先检查 `WidgetsBinding.instance.platformDispatcher` 或 `TextEditingValue.composing.isValid`（`FocusManager` + `Shortcuts` 默认不消费 composing 输入，自定义 `Actions` 需判断 `composing` 非空时放行），防止中文输入法组词时误触发发送或斜杠面板。
