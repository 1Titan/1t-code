# Composer 输入区设计（输入框 · 斜杠命令面板 · 思考强度选择器）

范围：聊天页底部输入区。语义对齐 TUI（`lib/src/tui/app.dart` `_handleBuiltin` / `_submit`）与引擎
（`Engine.submit(text, {images})`、`cancel()`、`setMode(PermissionMode)`、`setModel(String)`、
`setThinkingLevel(ThinkingLevel)`、`compact()`）。所有文案走 i18n key（`gui.cmd.*` / `gui.composer.*`）。

## 1. Composer 组件

结构：`Column[ SlashPalette(条件显示) , _ComposerRow[ _ThinkingSelector, 输入框, 发送/停止按钮 ] , _HintBar ]`。
输入框为 `TextField(controller, focusNode, maxLines: 8, minLines: 1)`，随内容 1–8 行自适应高度，超出后内部滚动；
`textInputAction: TextInputAction.newline`，`keyboardType: TextInputType.multiline`。

- 占位：`gui.composer.placeholder`（默认模式）/ `gui.composer.placeholder.orchestrator`（Orchestrator 愿望模式）。
- 发送按钮（`variant=primary`, `size=md`, ≥ 36×36，点击区 ≥ 44×44）：
  - 空闲：图标发送，`enabled` 仅当 `controller.text.trim().isNotEmpty && !disabled`；空内容时按钮禁用，且按 Enter/点击不发送、不报错（仅无操作）。
  - 运行中（`chatController.isRunning`）：切换为停止按钮（`variant=danger`），**直接停止**调用 `chatController.cancel()` → `engine.cancel()`，不做二次确认。理由：取消只中止当前 turn，不丢失会话/草稿/历史，二次确认反而拖慢打断；按下后立即回到空闲态并显示 `gui.composer.stopped` 状态提示。草稿保留，可重新发送。
  - 发送中防重复：`isRunning` 时 Enter 不提交（排队语义由按钮态明确）；提交瞬间清空输入框并保存 `_lastDraft`，`submit` 立即失败时回填草稿并内联显示错误。
- 字符计数（可选）：默认隐藏；超过 8000 字符时在右下角显示 `n / ∞` 仅作提示，不阻断。
- 禁用态：`disabled`（未配置 provider/apiKey 或处于引导/初始化中），输入框与按钮 `enabled=false`，占位改为 `gui.composer.disabled.hint`，上方显示「去配置」链接。
- 错误提示（紧邻输入框，`gui.composer.error.*`）：空消息不发送且不报错；斜杠参数非法（如 `/mode foo`、`/thinking xx`）在输入框下方内联错误并保留原文；`/compact` 过短时捕获 `ContextOverflowError` 显示 `gui.composer.error.compactTooShort`；`submit` 异常显示 `gui.composer.error.submitFailed` 并提供重试。

## 2. 键盘与焦点

| 键 | 行为 |
|---|---|
| Enter | 发送（当 `!isRunning && 非 disabled && 非空`）；`SlashPalette` 打开时改为**确认选中项** |
| Ctrl+Enter / Meta+Enter | 始终发送（Palette 打开时也确认选中项），不换行 |
| Shift+Enter | 换行 |
| ↑ / ↓ | `SlashPalette` 打开时在候选项中移动高亮（不移动光标）；面板关闭时保持 TextField 默认光标移动 |
| Tab | `SlashPalette` 打开时确认选中项并补全；关闭时移动焦点（留给焦点遍历） |
| Esc | `SlashPalette` 打开→关闭面板；否则若运行中→无操作（不误触停止）；若存在候选弹层（@文件/模型）→先关最上层；最后释放焦点? 否：Esc 仅在面板打开时消费 |
| Ctrl+K | 打开命令面板（SlashPalette 全量列表，输入框获得焦点并置为 `/`） |
| Ctrl+L | 清空输入框（可选，仅当焦点在输入框） |

- 输入法 composing：`TextEditingValue.composing.isValid` 期间（`composing.start >= 0 && composing.end >= 0`），Enter/Ctrl+Enter/↑↓/Tab 均交给 IME，不发送、不选候选项；仅 Esc 可关闭面板。实现：`onKeyEvent` 中先判断 `_isComposing(controller.value)` 则 `KeyEventResult.ignored`。
- 焦点可见：输入框聚焦时外框 `focus-ring`（2px 主色描边 + 2px offset），`:focus-visible` 令牌；焦点顺序 Palette→输入框→发送按钮；Palette 打开时不抢焦点（焦点留在输入框），关闭后焦点回到输入框。
- 动效：面板出现/高度变化只用 `opacity` + 150ms `ease-out`，遵守 `prefers-reduced-motion`（Flutter 读 `MediaQuery.disableAnimations`）。

## 3. 斜杠命令表（GUI 内置）

解析：`text.startsWith('/')` 且尚未输入空格时视为命令名段；空格后为参数。表字段：id · 参数 · 弹层 · controller 方法 · 描述 key。

| id | 参数 | 弹层 | controller / 行为 | 描述 key |
|---|---|---|---|---|
| `/help` | 无 | 帮助弹层（命令、模式、快捷键） | `chatController.openHelp()` | `gui.cmd.help` |
| `/clear` | 无 | 次要确认（仅当有消息时，按钮写「清空 N 条消息」） | `chatController.clearTranscript()` | `gui.cmd.clear` |
| `/new` | 无 | 无 | `chatController.newSession()`（新建会话，清空并重置 session） | `gui.cmd.new` |
| `/mode` | `[名称]` | 无参数→模式菜单弹层；有参数直接切换 | 校验 `PermissionMode.tryParse`，`setMode(mode)`；`orchestrator`→`setOrchestrator(true)` | `gui.cmd.mode` |
| `/model` | `[名称]` | 无参数→模型选择弹层；有参数直接切换 | `chatController.setModel(name)` | `gui.cmd.model` |
| `/thinking` | `[挡位]` | 无参数→聚焦/打开 ThinkingSelector 叠加层（Enter 确认） | 有参数：`ThinkingLevel.tryParse` 后 `setThinkingLevel` | `gui.cmd.thinking` |
| `/resume` | `[关键词]` | 会话选择弹层 | `chatController.openSessionPicker(query)` | `gui.cmd.resume` |
| `/compact` | 无 | 无（运行中显示 loading 球） | `engine.compact()` | `gui.cmd.compact` |
| `/stats` | 无 | 统计弹层（token/轮数/工具调用） | `chatController.openStats()` | `gui.cmd.stats` |
| `/context` | 无 | 上下文占用弹层（条/分段） | `chatController.openContext()` | `gui.cmd.context` |
| `/cost` | 无 | 用量弹层（输入/缓存/输出/合计/费用） | `chatController.openCost()` | `gui.cmd.cost` |
| `/todos` | 无 | 待办列表弹层（engine 当前 todos） | `chatController.openTodos()` | `gui.cmd.todos` |
| `/skills` | 无 | 列表弹层 | `chatController.openSkills()` | `gui.cmd.skills` |
| `/agents` | 无 | 列表弹层 | `chatController.openAgents()` | `gui.cmd.agents` |
| `/mcp` | 无 | MCP 状态弹层 | `chatController.openMcp()` | `gui.cmd.mcp` |
| `/doctor` | 无 | 诊断弹层（配置/网络/工具/环境） | `chatController.openDoctor()` | `gui.cmd.doctor` |
| `/orchestrator` | `<愿望>` 必填 | 无 | 有愿望：`chatController.startOrchestrator(wish)`；无参数→内联提示 `gui.composer.error.orchestratorNeedsWish` 或切换开关弹层 | `gui.cmd.orchestrator` |
| `/exit` | 无 | 确认弹窗（按钮「退出应用」） | `chatController.quit()` | `gui.cmd.exit` |

说明：
- 未知 `/xxx`：先查 `bundle.commands.findCommand(name)`（自定义命令），命中则 `custom.expand(args)` 后**作为普通消息发送**（走 `chatController.send(expanded)`，若为空则不发送）；再查 skill 命令（`/skill名 args` 以 `/skill` 前缀或 skill 名命中，`composeMessage(args)` 后发送）；都不命中显示内联错误 `gui.composer.error.unknownCommand`（附 `/help` 提示），不发送。
- `/exit` 与 `SlashPalette` 的移除/破坏性命令（`/clear` 有内容时、`/exit`）遵循 ui-design 5.5 二次确认，确认按钮写明动作。
- 运行中允许只读命令（`/help /stats /context /cost /todos /mode /model /thinking`），`/compact /clear /new /resume` 在运行中禁用（点击提示 `gui.composer.error.busy`）或先 `cancel()` 再执行；本设计采用：`/new /resume /clear` 运行中禁用并禁用态说明，`/compact` 运行中禁用。

## 4. SlashPalette 组件

触发：输入框内容以 `/` 开头（且未含空格，或第一个 token 后正在匹配名字）。过滤：对命令名做不区分大小写的前缀匹配，其次子串匹配；排序：内置 → 自定义（`bundle.commands.commands`）→ Skill（`bundle.skills.all`）。支持 `/skill` 前缀：输入 `/skill ` 后列出全部 skill 名作为二级候选；输入 `/<skill名>` 时若名字唯一命中 skill，也可直接显示 skill 描述。
每项显示：命令名（等宽）、参数提示（如 `[名称]`）、本地化描述、来源徽标（内置/自定义 user·project·plugin/技能）。
交互：↑↓ 移动高亮并自动滚动到可见；Enter/Tab 或鼠标点击确认——无参数命令直接执行，有参数命令把 `/cmd ` 填入输入框并关闭面板等待用户输入（带 `[名称]` 的可选参数：若当前已输入空格后的文本则直接执行）；鼠标 hover 同步高亮。Esc 关闭。
空结果：显示 `gui.slash.empty` 一枚，同时允许原样发送（未知命令错误在发送时提示）。
位置：输入框上方浮层，最大高度 320px，内部滚动；阴影 `elevation-2`；`Semantics(role: menu)`，高亮项 `aria-activedescendant` 等价语义（`Semantics(selected: true)`）。

## 5. ThinkingSelector 组件

数据源：`ThinkingLevel.values`（off / low / medium / high / max），标签用 `displayName`（关闭/低/中/高/最高），tooltip 用 `description` + `jsonPreview`。
形态：行内 `SegmentedButton<ThinkingLevel>`（紧凑尺寸，放 Composer 行左侧/上方工具条）；窄宽（<720px）折叠为当前挡位的 `MenuAnchor` 下拉。替代方案：`/thinking` 打开全部挡位的多列对比（预算/effort/说明），Enter 确认。
切换：`onSelectionChanged` → `chatController.setThinkingLevel(level)` → `engine.setThinkingLevel(level)`；成功后在状态栏短暂 Toast `gui.composer.thinkingChanged`（如「思考强度：中 · medium」），2 秒消失；失败回滚并状态栏显示 `gui.composer.error.thinkingFailed`。磁吸感：档位切换用 150ms 滑块/选中高亮过渡，禁用动画时直接跳变。
禁用：运行中允许切换（引擎注明下一轮请求生效），仅 `disabled`（未配置）时禁用。
状态：默认=未选中档位中性描边；focus-visible=外环；hover=浅底；active=按下态；disabled=降透明度；loading=切换请求中显示小 loading 且禁止连点；error=红描边 + 状态栏错误；empty=不适用（枚举固定）。

## 6. 组件状态矩阵

| 状态 | 输入框 / 发送按钮 | SlashPalette | ThinkingSelector |
|---|---|---|---|
| default | 边框 `border-subtle`，发送按钮按内容启用/禁用 | 隐藏 | 当前档位高亮 |
| hover | TextField 边框过渡到 `border-strong` | 项 hover 浅底 | 项 hover 浅底 |
| focus | 2px `focus-ring` | 高亮项可见 | 外环 |
| active | 发送按钮按下缩放 0.98 | 点击项执行 | 选中态 |
| disabled | 灰化 + 禁用占位/提示 | 不适用（不弹出） | 灰化 |
| loading | 发送按钮→停止按钮；提交瞬间按钮显示 spinner（>300ms 才显示） | 异步命令（/compact）显示行内 loading | 切换中 spinner |
| error | 输入框下方内联错误，原文保留 | 空结果占位 | 红描边 + 状态栏 |
| empty | 占位提示（placeholder） | `gui.slash.empty` | 不适用 |

## 7. 文案 key 清单

- `gui.composer.placeholder`、`gui.composer.placeholder.orchestrator`、`gui.composer.disabled.hint`、`gui.composer.send`、`gui.composer.stop`、`gui.composer.stopped`、`gui.composer.thinkingChanged`、`gui.composer.error.submitFailed`、`gui.composer.error.compactTooShort`、`gui.composer.error.unknownCommand`、`gui.composer.error.orchestratorNeedsWish`、`gui.composer.error.busy`、`gui.composer.error.thinkingFailed`、`gui.composer.shortcut.send`、`gui.composer.shortcut.newline`、`gui.composer.shortcut.palette`、`gui.composer.confirm.clear`（含 {count}）、`gui.composer.confirm.exit`
- `gui.cmd.help` `gui.cmd.clear` `gui.cmd.new` `gui.cmd.mode` `gui.cmd.model` `gui.cmd.thinking` `gui.cmd.resume` `gui.cmd.compact` `gui.cmd.stats` `gui.cmd.context` `gui.cmd.cost` `gui.cmd.todos` `gui.cmd.skills` `gui.cmd.agents` `gui.cmd.mcp` `gui.cmd.doctor` `gui.cmd.orchestrator` `gui.cmd.exit`
- `gui.slash.empty`、`gui.slash.source.builtin`、`gui.slash.source.custom`、`gui.slash.source.skill`、`gui.thinking.label`（zh/en 两套）
