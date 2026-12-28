# 弹层与会话管理设计（dialogs）

适用：Flutter 桌面 GUI（`gui/`）。令牌名沿用 design-tokens 文档（`surfaceRaised`、`border`、`textMuted`、`primary`、`success`、`warning`、`danger`、`radiusMd`、`space4`…），禁止字面量色值。

## 0. 通用弹窗契约（所有 Dialog 共用 `AppDialog` 外壳）

| 项 | 规格 |
| --- | --- |
| 结构 | 遮罩（`surface` 60% 不透明）+ 居中卡片，`maxWidth 560`（InfoDialog 680，Picker 520），`maxHeight 80vh`，超出内部滚动 |
| 标题/说明 | 标题 `titleLarge`；说明 `bodySmall` + `textMuted`，≤2 行；Dialog 必须有可读标题（`Semantics(namesRoute: true, label: 标题)`） |
| 焦点 | 打开时焦点移入首个可交互元素或标题下的主操作；`FocusTraversalGroup` 包裹，`TraversalEdgeBehavior.closedLoop` + `PopScope`-等效 `Shortcuts` 拦截 Tab/Shift+Tab 循环不逃逸；关闭后 `FocusScope.of(prev).requestFocus(triggerKey)` 回到触发元素（若触发元素已销毁则回到 composer） |
| 键盘 | Esc 关闭/等价取消（权限确认 Esc = 拒绝须显式标注在对话框底部）；Enter = 主操作（输入框内 Enter 不触发主按钮，除非单行搜索框） |
| 动效 | 150–300ms `easeStandard`，仅 `opacity`/`scale`；`MediaQuery.disableAnimations` 时直接显示 |
| 触控 | 按钮最小高 36（桌面），可点击区域 ≥ 44 高；focus-visible 用 2px `primary` 外环且对比 ≥ 3:1 |
| 状态 | 每个弹窗覆盖 default/loading/error/empty（不适用的项在各节注明） |
| 破坏性 | 动词写明对象与结果，永不写「确定」；二次确认用于不可撤销操作 |

## 1. PermissionDialog（权限确认）

数据源：`Engine` 发出的 `permission_requested` 事件 `{id, tool, target, reason, input, risk}` + `PermissionAsk.modelNote`。回调 `chatController.answerPermission(id, allow, always)` → `Engine.answerPermission(allow, always: always, id: id)`。

| 区域 | 内容 |
| --- | --- |
| 头部 | 图标（按风险）+ 标题 `permission.title`「允许执行此操作？」；队列角标 `permission.queue`「1 / N」（`PermissionQueue` 中有多个 pending 时串行展示，先到先处理；当前处理完立即切下一个） |
| 工具行 | `tool`（等宽字体徽标）+ `target`（最多 2 行，超出省略 + 悬浮全文） |
| 原因 | `reason` 单行；`modelNote` 非空时以「模型说明：…」弱化行展示，并注明这是模型自述、非系统校验 |
| 风险 | 三档：`low`→✓ 低风险（`success`）、`medium`→▲ 中风险（`warning`）、`high`→! 高风险（`danger`）。**文字 + 图标 + 色**三者同时出现，禁止仅靠颜色；高风险时主按钮默认焦点落在「拒绝」 |
| 输入摘要 | `ExpansionTile` 默认折叠，显示「查看参数（N 项）」；展开为只读等宽 JSON，经 `redactSecrets()` 脱敏：键名匹配 `key|token|secret|password|authorization|cookie` 的值替换为 `••••••`；单个值 > 2KB 截断并提示 |
| 按钮 | 次：`拒绝`（Esc）；中：`始终允许`（1=本次会话，但持久化到项目 `.1t-code/settings.local.json`，通过 `Settings.persistRuleToProject`，需在文案或 tooltip 写明「写入项目 .1t-code/settings.local.json」）；主：`允许一次`（Enter） |
| 快捷键 | `1` 允许一次、`2` 始终允许、`3`/Esc 拒绝；仅在焦点不在文本框时生效（本弹窗无文本输入，始终生效）。按下后按钮进入 loading 并防重复提交 |
| 错误/空 | 无 loading/empty 数据态；若 `answerPermission` 抛错，弹窗保留并内联报错「未能提交决定：…，请重试」 |

## 2. QuestionDialog（askUser 提问）

数据源：工具 `ask_user` 的输入 `{question, options: [{label, description?, recommended?}], allowCustom?}`；返回值为 `String?`（null = 拒绝/取消，工具得到「用户取消」。

- 标题「需要你的选择」；问题文本正文最多 6 行，超出滚动。
- 选项列表：单选（RadioListTile）或 `multiselect` 时复选；每项 label + 可选 description（`bodySmall` `textMuted`）；带 `recommended` 的项显示「推荐」徽标（文字，不只颜色）。默认焦点 = 推荐项，否则第一项。
- 自定义输入：`allowCustom != false` 时列表末尾追加「其他…」，选中后展开单行/多行输入框；自定义内容为空时提交按钮禁用并就近提示。
- 按钮：「取消」（Esc，返回 null）与「提交选择」（Enter 在非输入框时提交；输入框内 Ctrl+Enter 提交）。
- 加载/错误态：不适用（纯本地交互）；空选项且不允许自定义时显示「没有问题选项」并只提供取消。

## 3. InfoDialog（信息弹窗）

统一展示 `/help /stats /context /cost /doctor /mcp /skills /agents /todos /permissions`（以及 `/mode /theme /style /plugin` 说明）。所有内容由控制器按 TUI 现有文本逻辑生成，GUI 只渲染：

- 顶部：标题（`cmd.help`、`stats.session` 等）+ 右侧「复制」图标按钮（`Semantics(label: copy)`，复制完整纯文本，成功 toast）。
- 主体：可滚动的分组区块 `InfoSection{heading?, rows: List<InfoRow>}`；`InfoRow{label, value, mono?, tone?}`，空值显示「—」；长文本自动换行，等宽路径可横向滚动。
- 字段映射：

| 命令 | 区块与字段 |
| --- | --- |
| /help | 分组：内置命令（key 12 列对齐）、自定义命令、Skills、权限模式说明（含 orchestrator） |
| /stats | 会话 ID+运行时长、Provider·模型、工作目录、权限模式、消息数/工具调用/事件数、上下文（约 tokens/窗口/百分比/压缩次数）、Token 用量（输入/缓存读/缓存写/输出/合计）、估算费用（$x.xxxx）；来源 `formatSessionStats` |
| /context | 约 tokens / contextWindow（xx.x%）、消息数、已压缩次数、压缩阈值（compactThreshold%） |
| /cost | 输入（缓存读/写）、输出、合计 tokens、估算费用 |
| /doctor | provider(type)、model、sandbox summary、terminal(cols×rows, tty, platform)、配置文件 loadedFrom、数据目录、skills/命令/子代理计数、MCP 连接数、会话存储路径 |
| /mcp | 每个服务器 `serverName · protocolVersion · 运行中/已停止`（状态用图标+文字）；errors 分组标红 `danger`；mcp__ 工具名列表 |
| /skills | 名称 [source] 描述；空态「未发现 skills（可放在 ~/.1t-code/skills、.1t-code/skills、.agent/skills、.claude/skills）」 |
| /agents | 名称 — 描述；空态「未发现子代理定义（.1t-code/agents/*.md）」 |
| /todos | 待办列表（状态图标+文字、内容、优先级）；空态「当前没有待办」 |
| /permissions | 权限模式 + 规则列表 `action tool(pattern) [source]`；空态「尚无权限规则」 |

- 只有「关闭」按钮（Esc/Enter）；无请求态（内容由本地快照生成，打开时即完成）。

## 4. ModelPickerDialog

- 打开即调用 `listModelsForProvider(provider)`（`ModelProvider` 来自当前 bundle；若 provider 不实现 `ModelLister` 则直接进入失败态）。
- 搜索框置顶（自动聚焦，按 `ModelInfo.id`/`displayName` 大小写不敏感过滤，输入防抖不作为阻断）。
- 列表项：`ModelInfo.label`（id + 可选 — displayName），当前模型（`settings.effectiveModel`/controller 当前 model）右侧「当前」徽标 + ✓，并有对应语义 label。
- 选中非当前项：调用 `chatController.setModel(id)` → 成功后关闭并 toast；失败就近显示错误并保留弹窗。
- 加载态：>300ms 显示 6 行骨架屏（不转圈）。失败态：显示 `ProviderError.userMessage()` +「重试」按钮 + 可直接输入模型名并「使用此模型」的手动输入框（当前模型保留并标为当前，可关闭不改变）。空态：列表为空时提示「该提供方未返回模型」+ 手动输入框。
- 按钮：主「使用此模型」（列表选择项）；次「取消」（Esc）。快捷键 ↑/↓ 移动、Enter 确认、Esc 关闭。

## 5. ResumePickerDialog（会话选择器）

- 打开调用 `SessionStore.listSessions(cwd: cwd)`，按 `updatedAt` 降序。列表项：`title`（空时显示 sessionId 前 8 位）、更新时间（相对时间 + 悬浮绝对时间）、`model`、`provider`、`eventCount`（「N 条事件」）；当前会话显示「当前」徽标并禁止重复选择（点击只关闭）。
- 搜索框（标题/sessionId/model 过滤）；加载态骨架屏；失败态错误说明 +「重试」；空态「当前目录暂无历史会话」+ 主操作「新建会话」（关闭选择器并调用 controller 新建）。
- 选择后：`chatController.switchSession(sessionId)` 重建 bundle（engine/store 重新加载），关闭弹窗并提示已切换；切换中按钮 loading，失败提示并保留列表。
- fork：仅当提供 `bundle.store.fork(...)` 入口时在条目菜单提供「从此会话分叉」（fork 当前会话）；删除：`SessionStore` 目前无删除 API，**不提供删除**，待引擎新增 API 后再加（并须二次确认「删除会话…？此操作不可撤销」）。
- 快捷键 ↑/↓/Enter/Esc；Esc 关闭。

## 6. OnboardingScreen（首次运行）

触发：`Settings.load` 后无用户配置且无环境变量密钥（对应 TUI 走 `runSetupWizard` 的条件）。全屏页面（非对话框），3 步 Stepper（允许返回上一步；顶部有「跳过」文字按钮，跳过 = 保留默认配置进入主界面）。

| 步骤 | 内容与校验 |
| --- | --- |
| 1 选择提供方 | 单选卡片：Anthropic（Claude Sonnet/Opus）、OpenAI（GPT/Codex）、OpenAI 兼容（DeepSeek/Qwen/Ollama）、Mock 演示（无需 API Key）。默认 Anthropic；单选组键盘可达 |
| 2 模型与端点 | 模型名（可编辑，预填 anthropic→`claude-sonnet-4-5`、openai→`gpt-5-codex`、兼容→空）；仅「OpenAI 兼容」显示 Base URL（必填，校验 http/https URL，错误就近显示：「请输入以 http:// 或 https:// 开头的地址」）；兼容端点模型名必填 |
| 3 API Key | 环境变量名映射 anthropic→`ANTHROPIC_API_KEY`、openai→`OPENAI_API_KEY`、兼容→`ONE_T_API_KEY`。先探测 `Platform.environment` 与 `CredentialStore.get(envName)`：已存在则显示「✓ 已检测到环境变量/本地凭据」，无需输入。否则显示密码框（`obscureText` + 显示切换图标按钮，`Semantics(label: showKey)`），可留空跳过（Mock 无需 Key）。输入非空时校验去空白，不打印完整密钥（仅显示 `abcd…wxyz` 尾注）。 |

- 「完成」：`Settings.saveUserSettings({'provider', 'model', 'providers': {provider: {type, baseUrl?, apiKeyEnv, defaultModel}}})`；密钥非空时 `CredentialStore(home: ...).save(envName, key)`；Mock 仅保存 `{provider:'mock', model:'mock-1'}`。提交按钮 loading 防重复；失败保留全部输入并内联报错（含原因 + 重试建议），不暴露堆栈。
- 步进校验：当前步未通过时「下一步」禁用或点击后就近报错；不逐字符阻塞校验，字段失焦校验格式。

## 7. SettingsPage（设置）

全屏/侧栏页（也可从弹窗打开），分为 设置页 Sections。仅展示并保存 `Settings` 真实字段；非 Settings 字段单独标注。

| 分组 | 字段 | 映射/校验 |
| --- | --- | --- |
| 外观 | 主题：跟随系统 / 亮 / 暗 | `theme`：`auto` / `light` / `dark`（当前引擎仅识别 dark/auto，保存时按值透传） |
| 外观 | 语言：跟随系统 / 中文 / English | **Settings 暂无 language 字段**；需由 shell/tokens 层决定（若保留，作为 GUI 偏好另存 `settings.json` 的 `gui.language`，未知字段会被引擎告警，须同步加入引擎 known 集合或独立文件） |
| 模型 | Provider、模型名、Base URL、API Key 环境变量名 | `provider`、`model`、`baseUrl`、`apiKeyEnv`；模型名必填；Base URL 出现时须为有效 URL |
| 会话 | 权限模式（`PermissionMode`：defaultMode/acceptEdits/plan/auto/bypassPermissions） | `permissionMode`（经 `PermissionMode.parse`/label）；bypassPermissions 等宽限模式需说明文字+高风险徽标 |
| 会话 | 最大轮数 | `maxTurns` 正整数（1–1000） |
| 上下文 | 自动压缩开关 + 压缩阈值（百分比 0.1–0.95） | `autoCompact`、`compactThreshold`；仅在 autoCompact 开启时阈值可编辑，越界就近报错 |
| 安全 | 沙箱开关、允许私有网络请求、附加允许目录 | `sandbox`、`allowPrivateFetch`、`allowedDirs`（每行一个绝对路径） |
| 更新 | 更新检查地址 | `updateUrl`（可空，出现时校验 URL）；无独立「检查更新开关」字段，不臆造 |
| 高级（折叠） | 输出风格、搜索地址 | `outputStyle`、`searchUrl` |

- 保存：「保存更改」→ 只写用户级 `Settings.saveUserSettings(patch)`（不改项目 settings）；成功后关闭/提示「已保存」，部分需重启的项（provider/model 切换由 controller 热更新）按 shell 约定提示。取消/Esc：若有未保存改动，弹出二次确认「放弃未保存的更改？」取消/放弃并关闭；无改动直接关闭。
- 校验错误显示在对应字段下方（`danger` 色 + 图标 + 文本），并在保存时滚动到首个错误；保存失败保留表单全部内容并内联显示错误（发生了什么 + 原因 + 下一步）。
- 表单键盘顺序与视觉顺序一致，`TextFormField` 标签显式关联；重置为默认值需二次确认。

## 8. i18n key 清单（`gui.dialog.*` / `gui.settings.*` / `gui.onboarding.*`）

- `gui.dialog.common.close`、`.cancel`、`.retry`、`.copy`、`.copied`、`.loading`、`.errorPrefix`、`.current`、`.optional`
- `gui.dialog.permission.title`、`.queue`、`.reason`、`.modelNote`、`.risk.low/medium/high`、`.inputSummary`、`.redacted`、`.allowOnce`、`.allowAlways`、`.allowAlwaysHint`、`.deny`、`.submitError`
- `gui.dialog.question.title`、`.recommended`、`.other`、`.customPlaceholder`、`.submit`、`.empty`
- `gui.dialog.info.title.help/stats/context/cost/doctor/mcp/skills/agents/todos/permissions`、`.empty.mcp/skills/agents/todos/permissions`
- `gui.dialog.model.title`、`.search`、`.useModel`、`.manualPlaceholder`、`.loadError`、`.empty`、`.switchFailed`
- `gui.dialog.resume.title`、`.search`、`.eventsCount`、`.newSession`、`.empty`、`.fork`、`.switchFailed`、`.updatedJustNow`
- `gui.onboarding.title`、`.skip`、`.step.provider`、`.step.model`、`.step.key`、`.provider.anthropic/openai/compatible/mock`、`.baseUrl`、`.baseUrlInvalid`、`.modelRequired`、`.keyDetectedEnv`、`.keyDetectedLocal`、`.keyPlaceholder`、`.keyShow`、`.keyHide`、`.keySkipHint`、`.finish`、`.back`、`.next`、`.saveFailed`
- `gui.settings.title`、`.save`、`.discard.title`、`.discard.confirm`、`.discard.keepEditing`、`.theme`、`.theme.auto/light/dark`、`.language`、`.language.auto/zh/en`、`.provider`、`.model`、`.baseUrl`、`.apiKeyEnv`、`.permissionMode`、`.maxTurns`、`.autoCompact`、`.compactThreshold`、`.sandbox`、`.allowPrivateFetch`、`.allowedDirs`、`.updateUrl`、`.outputStyle`、`.searchUrl`、`.advanced`、`.saved`、`.fieldRequired`、`.fieldUrl`、`.fieldIntRange`、`.fieldThresholdRange`、`.saveFailed`、`.reset.confirm`
