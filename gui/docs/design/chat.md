# 对话区设计（Transcript / 消息 / 思考 / 工具卡片 / Markdown）

范围：`gui/lib/src/domain/transcript_item.dart`、`transcript_model.dart`、`gui/lib/src/ui/features/chat/`、`gui/lib/src/ui/shared/markdown_view.dart`、`code_block.dart`、`tool_card.dart`。
语义真源：`lib/src/tui/transcript.dart`（`TranscriptModel.apply` / `seedFromMessages`）。GUI 投影与 TUI 对同一事件流产出**相同的条目序列与状态**；差异仅在表现层（TUI `InfoItem(isError)` → GUI `ErrorItem`；TUI 内联 thinking → GUI 独立 `ThinkingItem`）。禁止 WebView / HTML 渲染，Markdown 全部自研。

## 1. 领域模型（纯 Dart，`domain/` 不 import Flutter）

```dart
sealed class TranscriptItem { String get key; }          // key 稳定，供 ListView keyed 复用
class UserItem      extends TranscriptItem { String text; List<ChatImage> images; DateTime at; }
class AssistantItem extends TranscriptItem { String text; bool isStreaming; String? thinking; /* 关联 ThinkingItem 的文本快照，供复制/导出，不单独渲染 */ }
class ThinkingItem  extends TranscriptItem { String text; bool isStreaming; Duration? duration; }
class ToolItem      extends TranscriptItem { String id; String name; String summary; Map<String,dynamic> input;
  ToolStatus status; String output; int durationMs; ToolDiff? diff; int? progressLine; int? progressTotal;
  String rawInput; int? streamIndex; bool get hasDiff; }
enum ToolStatus { pending, running, success, error, denied } // pending=参数流式中 / 等待权限；running=已执行
class ToolDiff { String oldText; String newText; bool isNewFile; }
class InfoItem      extends TranscriptItem { String text; InfoTone tone; } // neutral | info | success | warning
class ErrorItem     extends TranscriptItem { String message; bool canRetry; }
```

`TranscriptModel`（ChangeNotifier，controller 持有）：`List<TranscriptItem> items`、`bool running`、`int revision`；`apply(AgentEvent)`、`seedFromMessages(List<Message>)`、`clear()`。控制器另有非条目状态：`pendingPermissionIds`、`todos`、`mode`、`model`、`thinkingLevel`、`usage/cost`。`ChatImage{mediaType, dataBase64, name?}` 取自 `data['images']` 的 `toJson()`。
工具摘要/部分 JSON 提取复用 TUI 规则（`toolSummary`、`partialToolSummary`、`extractPartialJsonString`，纯 Dart 移植到 `domain/tool_summary.dart` 并以单元测试对照 TUI 行为）。

## 2. 事件 → 状态迁移表

所有事件递增 `revision`。`_openAssistant()`：取末尾仍 `isStreaming` 的 `AssistantItem`，否则创建新条目（与 TUI `_currentAssistant` 同义）；`_openThinking()` 对 `ThinkingItem` 同理，且首个 `thinking_delta` 记录 `startedAt=e.at`。

| 事件 | data 字段 | transcript / 状态变化 |
| --- | --- | --- |
| `session_started` | — | 无条目；控制器绑定会话。resume/fork 后用 `seedFromMessages` 重建（压缩摘要消息→`InfoItem`；assistant text/thinking→`AssistantItem`；tool_uses→`ToolItem`；tool 结果回填 `success/error`+`output`） |
| `user_message` | `text`, `images?` | append `UserItem(text, images, at: e.at)`；`running=true` |
| `turn_started` | — | 无条目；`running=true`；记录回合起始时间 |
| `assistant_delta` | `text` | `_openAssistant().text += text`；若紧邻未完成 `ThinkingItem` 则先定稿它（`isStreaming=false`，`duration=e.at-startedAt`） |
| `thinking_delta` | `text` | `_openThinking().text += text`（`isStreaming=true`） |
| `assistant_message` | `blocks[]` | 从末尾向前找未定稿 `AssistantItem`（遇 `UserItem` 停止）。找到：仅当 `text` 为空时以 `blocks` 中 text 补齐，关闭流式；未找到：新建 `AssistantItem(text, thinking, isStreaming=false)`。`blocks` 中 thinking 同理补齐 `ThinkingItem`/`AssistantItem.thinking`；所有未关闭 `ThinkingItem` 定稿并计耗时 |
| `tool_call` | `id`, `name`, `input`, `diff?{old,new,new_file}` | 反向查找未定稿 `ToolItem`（同 id，或首个 `pending` 且同名/名为 `…` 的流式占位）：找到则回填 `id/name/summary/input/diff` 并置 `running`；否则 append `ToolItem(status: running, summary: toolSummary(name,input))`。流式占位为 `pending`，`id='stream-$index'` |
| `tool_input_delta` | `id?`, `name`, `delta`, `index?` | 按 id 或 streamIndex 找 `pending` 占位，否则 append `ToolItem(status: pending, id: id 或 stream-$index, name: name 或 '…')`；`rawInput += delta`；`summary = partialToolSummary(name, rawInput)` |
| `tool_progress` | `id`, 其余透传（`line`, `total` 等） | 查找 `running` 且同 id 的 `ToolItem`：`progressLine=line`, `progressTotal=total`（Write/Edit 逐行进度） |
| `permission_requested` | `id`, `tool`, `target`, `reason`, `input`, `risk`, `modelNote?` | 不产生条目；加入 `pendingPermissionIds` 队列并弹出权限对话框（见 dialogs.md）。若匹配的 `ToolItem` 仍为 `pending`，保持徽标「等待授权」 |
| `permission_decided` | `id`, `allow`, `by`, `reason` | 从队列移除并关闭对话框；`allow=false` 时把匹配 `ToolItem` 置 `denied`（终态：后续 `tool_result` 只写 `output`，不改状态）；`allow=true` 不改条目（随后 `tool_result` 定稿） |
| `tool_result` | `id`, `content`, `isError`, `durationMs?` | 查找 `running` 且同 id 的最后一个 `ToolItem`：`output=content`、`durationMs`、状态 `isError ? error : success`（`denied` 不覆盖） |
| `context_compacted` | `summary`, `removed?`, `keepFrom?` | append `InfoItem('guichat.compacted' 文案)`（TUI：`上下文已压缩：移除 N 条历史消息，保留摘要`） |
| `checkpoint` | 快照元数据 | 无条目；不进入对话区（会话存储/回退使用） |
| `mode_changed` | `mode` | 无条目；控制器 `mode=PermissionMode.parse`，顶部栏徽章刷新 |
| `model_changed` | `model` | 无条目；控制器 `model` 更新 |
| `thinking_level_changed` | `level` | 无条目；控制器 `thinkingLevel` 更新 |
| `todo_updated` | `todos[]` | 无条目；控制器 `todos` 更新（inspector 待办面板） |
| `error` | `message` | append `ErrorItem(message, canRetry: 存在前置 UserItem && !running)`；`running=false`；所有 `isStreaming` 的 `AssistantItem`/`ThinkingItem` 定稿 |
| `cancelled` | — | `running=false`；append `InfoItem(文案 '已取消当前任务', tone: warning)`；未完成流式条目定稿 |
| `turn_completed` | `usage?`, `cost?` | `running=false`；反向找最近未定稿 `AssistantItem`（遇 `UserItem` 停止）置 `isStreaming=false`；定稿 `ThinkingItem` 并累计耗时；更新 usage/cost |
| `info` | `message` | append `InfoItem(message, tone: neutral)` |
| `task_started` | `id`, `command` | append `InfoItem('后台任务 {id} 已启动：{command}', tone: info)` |
| `task_completed` | `id`, `exitCode`, `killed?` | append `InfoItem('后台任务 {id} 已结束（退出码 {code}{，已终止}）', tone: exitCode==0 ? success : warning)` |
| `session_forked` / `rewound` | — | 无条目（同 TUI）；由会话切换流程重建 transcript |

## 3. 组件与规格

文件映射（与 architecture.md 冻结结构一致）：`ui/features/chat/chat_view.dart`、`message_tile.dart`、`thinking_panel.dart`；通用件 `ui/shared/markdown_view.dart`、`code_block.dart`、`tool_card.dart`、`status_badge.dart`。
全部颜色/间距/字号/圆角/动效取主题语义令牌（`AppTokens`），禁止字面色值与魔法像素；正文行宽约束在 60–75ch（`ConstrainedBox(maxWidth)`），暗色单独校准。

### 3.1 ChatView
- 结构：`SelectionArea`（包裹整列，允许跨块选择）→ `ListView.builder(reverse: false, controller, itemCount)`，item 用 `ValueKey(item.key)`；底部内边距 `space-6`，顶部 `space-4`，内容列居中限宽。
- **自动贴底**：监听 `ScrollController`。距底部 ≤ 48px 视为「贴底」；仅处于贴底态且 `revision` 变化（且用户未在拖拽/选择文本）时 `animateTo(maxScrollExtent)`（减少动画时 `jumpTo`）。用户向上滚动超过阈值后进入「离开底部」态，停止自动滚动并显示浮动按钮「跳到最新」（`scrollToBottom`，带 `↓` 图标与未读新内容计数可选）；滚回底部或点击按钮后恢复。
- 新内容不在底部时，不强行打断阅读；流式更新只在贴底态自动滚动。
- 键盘滚动：`Focus`+`Shortcuts`/`Actions` 映射 PageUp/PageDown（滚动一屏）、Home/End（顶/底，End 回贴底态）、Ctrl+Home/Ctrl+End；焦点圈 ≥3:1。
- 空态见第 4 节。`Semantics(container: true, label: gui.chat.transcriptLabel)`，列表使用 `ListView` 原生语义滚动。

### 3.2 MessageTile（variant 受控：`MessageVariant.user | assistant | info | error`）
- **user**：右对齐/浅主色弱底气泡（`surfaceRaised` + `border`），正文可选中；附件显示缩略图或「N 个附件」徽标；上方弱化时间（本地化格式化，`format.dart`）。
- **assistant**：全宽无气泡（内容优先），左侧细竖线或头像圆标区分角色；正文 `MarkdownView`；流式时末尾显示闪烁/静态块状光标（`MediaQuery.disableAnimations` 时不闪）；若该消息关联 `ThinkingItem`，由列表在其上方渲染 `ThinkingPanel`。底部 hover/focus 显示操作条：复制（纯文本）、重试可选（仅最后一条）。
- **info**：弱化文字行，左侧 `info` 图标 + `InfoTone` 图标（success/warning 配图标 + 文案，不仅靠色）；居中或左对齐小号 `text-sm` `textMuted`。
- **error**：`ErrorItem`，`danger` 弱背景 + 左侧 `error` 图标 + 标题「出错了」+ 三要素文案（发生了什么/为什么/下一步）；`canRetry` 时内联按钮「重试」（调用 `chatController.retry()`，重发最近一条 user 消息；运行中禁用并显示 loading）。不让用户依赖颜色：图标 + 文字 + 背景三重编码。
- 状态覆盖：default、hover、focus-visible、active（操作按钮）、disabled（重试禁用）、loading（重试中）、error、empty（不适用：空消息不产生 tile）。

### 3.3 ThinkingPanel（`ThinkingItem`）
- 可折叠卡片（`SurfaceCard` 弱样式）：头部 = chevron + 图标 + 「思考过程」+ 状态（流式：spinner + 文案「思考中…」；完成：耗时 `formatDuration(duration)` 如 `2.3s`）；点击头部或 Enter/Space 切换展开；默认：流式时展开、完成后折叠（用户手动展开后记住该条目状态）。
- 正文：流式期间斜体 + `textMuted` 弱化，随 `thinking_delta` 增长；完成后恢复正常行高可读、可选中复制（`SelectableText`）；超长内容内部限高（如 320px）并滚动。
- 耗时在首个 `thinking_delta` 到定稿事件（首个 `assistant_delta`/`assistant_message`/`error`/`cancelled`/`turn_completed`）间按 `AgentEvent.at` 计算。
- 语义：头部为 `Semantics(button: true, expanded: ...)`，标签含状态与耗时。

### 3.4 ToolCard（`ToolItem`）
- 头部行：工具图标 + 工具名（等宽）+ 目标摘要 `summary`（单行省略，tooltip 显示全文，可复制）+ `StatusBadge` + 耗时（>0 时显示）。点击整卡（或头部）展开/折叠详情；hover/focus 出现「复制」按钮（复制含输入的摘要或详情文本，`Clipboard.setData` + 短 toast）。
- **状态徽标（颜色 + 图标 + 文字，三者并存）**：`pending` 等待中（时钟图标、muted；参数流式时显示 `rawInput` 解析出的部分摘要并带 spinner；匹配权限请求时文案切为「等待授权」）；`running` 运行中（spinner + 主色）；`success` 已完成（对勾 + success）；`error` 失败（错误图标 + danger 红 + 文字「失败」）；`denied` 已拒绝（禁止图标 + warning/danger + 文字「已拒绝」）。错误态卡片边框/danger 弱底，且图标与文字始终存在。
- 展开内容：输入摘要（`input` 键值列表；敏感键 `api_key/key/token/secret/password` 打码为 `••••`）；输出区（等宽文本，长输出限高内部滚动，可复制；空输出显示「无输出」）；错误输出用 danger 弱底 + 图标。
- **diff 与逐行进度**：`diff != null`（Write/Edit/MultiEdit/PreciseEdit）时展示 `DiffView`：逐行 diff（复用 TUI `lineDiff` 算法移植为纯 Dart：`DiffLine{kind: add|del|context, text}`），新增行以 `+` 前缀 + success 弱底，删除行以 `-` 前缀 + danger 弱底，左侧行号；不仅靠色：前缀符号 + 底色。`isNewFile` 显示「新文件」。运行中且 `progressLine/progressTotal != null` 时显示确定性进度条 `progressLine/total` + 文案「已写入 {line}/{total} 行」（>300ms 才显示，符合加载指示规则）。流式 `pending` 阶段展示 `rawInput` 中 `content` 的末尾实时预览（可选，弱化斜体）。
- 默认折叠；error/denied 自动展开输出以便定位问题。
- 可访问性：卡片语义合并，标签形如「工具 Bash，命令 git status，失败，耗时 1.2 秒」；头部可聚焦 Enter/Space 展开。

### 3.5 MarkdownView（自研解析，纯 Dart 解析 + Flutter widget 渲染）
- 解析器 `domain/markdown.dart`：把文本解析为块列表 `MdBlock`（heading(level, text)、paragraph(inline)、codeBlock(lang, code, closed)、list(ordered, items[inline])、quote(blocks/inline)、table(rows)→降级、hr），行内解析 `MdInline`（bold、italic、inlineCode、link(text,url)）。
- 支持语法：ATX 标题 `#`–`######`（层级映射主题 `text-2xl..text-sm`，视觉层级不越界）；粗体 `**`/`__`；斜体 `*`/`_`；行内代码 `` ` ``；围栏代码块 ```` ```lang ````（含 `~~~`），带语言标签 + 复制按钮；无序列表 `- * +`、有序列表 `1.`；引用 `>`；链接 `[text](url)`；水平线 `---`；GFM 表格 → **降级为等宽文本**（保留 `|` 分隔与对齐，放进代码块样式，不做网格布局）。嵌套仅支持一层（列表内含行内、引用内含段落/列表）。
- **流式健壮性**：未闭合的围栏代码块（只有开栅栏、无结尾 ```` ``` ````）仍渲染为 `codeBlock(closed:false)` 并持续追加代码；未闭合的 `**`/`` ` `` 按字面文本渲染，直到闭合后重排；每次增量只重解析当前未定稿的 `AssistantItem`，已完成条目按 `key` 缓存解析结果。
- 链接：**不新增 `url_launcher` 依赖**（无第三方依赖约束），不做点击打开；渲染为带下划线的 `primary` 文本（图标可选），可选中复制 URL。禁止 WebView/HTML。
- 行内代码：等宽字体 + `surfaceRaised` 圆角底（`radius-sm`），不换行拆断语义。
- 代码块（`CodeBlock`）：`surfaceRaised` 底 + `border` + `radius-md`；顶栏左侧语言标签（无语言显示「文本」），右侧「复制」`IconButton`（≥24×24，tooltip 与语义标签）；代码等宽 `font-mono` `text-sm`，不自动换行但可横向滚动（桌面），可选中；复制成功用 `SnackBar`/短 toast（约 1.5s，不承载决策信息）。
- 性能：流式解析节流（每帧或 ≥50ms 批量刷新一次），超长消息按块 `RepaintBoundary` 隔离。

## 4. 空状态与流式

- **空对话**：居中列（内容优先、非模板落地页）；图标 + 标题「开始新的对话」+ 一句说明 + 3–4 个示例提示词 `ActionChip`（点击仅填入 composer，不自动发送）；主操作为聚焦 composer（由 shell 控制）。说明与 chips 文案 key：`gui.chat.empty.*`。
- **流式**：运行中 `running=true`；`AssistantItem` 末尾流式光标（2px 竖条或块状，opacity 动画，减少动画时静态）；`ThinkingPanel` 头部 spinner；工具卡片 `pending/running` spinner/状态徽标。停止按钮在 composer 区（见 composer.md），触发 `chatController.cancel()`；`cancelled` 后光标消失并出现 `InfoItem`「已取消当前任务」。
- **错误内联重试**：`error` 事件生成 `ErrorItem(canRetry)`；`retry()` 由 `chatController` 提供（无 regenerate API：以最近 `UserItem.text` 重新 `submit`，保留历史并追加新条目；运行中或找不到 user 消息时 `canRetry=false`）。重试中按钮 loading 且禁用，失败保留原错误信息。
- **加载/部分失败**：恢复会话 seed 期间显示骨架/进度；`info` 级工具/MCP 警告作为 `InfoItem(warning)` 呈现，不阻塞对话。

## 5. 可访问性

- 每条 `MessageTile` 根节点 `Semantics(label: gui.chat.role.<user|assistant|info|error>, container: true)`，使屏幕阅读器可识别角色；流式新内容完成一轮后经 `SemanticsService.announce` 播报「助手回复完成」，错误/取消立即播报（`liveRegion: true`）。
- 所有可点击区域（折叠头、复制、重试、跳到最新）≥ 24×24 逻辑像素（优先 44×44），`FocusableActionDetector`/`InkWell` 带可见焦点环（对比度 ≥3:1）；Tab 顺序与视觉顺序一致；装饰图标 `ExcludeSemantics`。
- 键盘：PageUp/PageDown/Home/End 滚动；Enter/Space 展开折叠与按钮；Ctrl+C 复制选区由 `SelectionArea` 提供。
- 200% 文本缩放：不设固定高度，全部 Column/Flexible 自动换行；代码块横向滚动不溢出。减少动画（`MediaQuery.disableAnimations`）：光标不闪、跳过滚动动画。
- 状态不单靠颜色：所有徽标/错误/diff 均配图标、前缀符号或文字。

## 6. 文本选择与复制

- `ChatView` 外层 `SelectionArea`：助手消息、思考正文、工具输出、代码块均可跨块拖选 + Ctrl+C 复制；`SelectableText` 仅用于需独立选择区（如代码块内部横向滚动容器）。
- 助手消息操作条「复制」复制该条 Markdown 原文（或纯文本？——统一复制原始 Markdown 文本，保留代码块栅栏）；代码块复制仅代码正文；工具卡片复制详情文本。
- 复制反馈：`SnackBar` 短暂提示「已复制」（约 1.5s，`duration-fast/base` 动效），不干扰焦点，不承载需要决策的信息；`SemanticsService.announce` 同步播报。

## 7. 文案 key 清单（`gui.chat.*`，zh/en 成对，由 i18n worker 加入根包 `lib/src/i18n/i18n.dart`）

| key | 中文示例 |
| --- | --- |
| `gui.chat.transcriptLabel` | 对话记录 |
| `gui.chat.role.user` / `.assistant` / `.info` / `.error` | 用户消息 / 助手消息 / 提示 / 错误 |
| `gui.chat.empty.title` / `.body` | 开始新的对话 / 输入问题或粘贴代码，Enter 发送，Shift+Enter 换行 |
| `gui.chat.empty.chip1` … `.chip4` | 示例提示词（解释代码库结构 / 修复测试失败 / 总结最近改动 / 写单元测试） |
| `gui.chat.jumpToLatest` | 跳到最新 |
| `gui.chat.stop` | 停止生成 |
| `gui.chat.streaming` | 正在生成… |
| `gui.chat.thinking.title` | 思考过程 |
| `gui.chat.thinking.active` | 思考中… |
| `gui.chat.thinking.duration` | 用时 {duration} |
| `gui.chat.thinking.expand` / `.collapse` | 展开思考过程 / 折叠思考过程 |
| `gui.chat.copy` / `gui.chat.copied` / `gui.chat.copyMessage` / `gui.chat.copyCode` / `gui.chat.copyTool` | 复制 / 已复制 / 复制消息 / 复制代码 / 复制工具详情 |
| `gui.chat.code.language` | 文本 |
| `gui.chat.tool.status.pending` / `.running` / `.success` / `.error` / `.denied` | 等待中 / 运行中 / 已完成 / 失败 / 已拒绝 |
| `gui.chat.tool.awaitingPermission` | 等待授权 |
| `gui.chat.tool.input` / `.output` / `.emptyOutput` / `.duration` / `.errorOutput` | 输入 / 输出 / 无输出 / 耗时 {duration} / 错误输出 |
| `gui.chat.tool.progress` | 已写入 {line}/{total} 行 |
| `gui.chat.tool.newFile` | 新文件 |
| `gui.chat.tool.diff.added` / `.removed` | 新增 / 删除 |
| `gui.chat.error.title` | 出错了 |
| `gui.chat.error.retry` | 重试 |
| `gui.chat.error.retrying` | 正在重试… |
| `gui.chat.cancelled` | 已取消当前任务 |
| `gui.chat.compacted` | 上下文已压缩：移除 {removed} 条历史消息，保留摘要 |
| `gui.chat.task.started` / `.completed` / `.completedKilled` | 后台任务 {id} 已启动：{command} / 后台任务 {id} 已结束（退出码 {code}） / 后台任务 {id} 已结束（退出码 {code}，已终止） |
| `gui.chat.attachmentCount` | {count} 个附件 |
| `gui.chat.assistantDone` | 助手回复完成 |
| `gui.chat.selection.copyHint` | 可拖选文本后按 Ctrl+C 复制 |

错误文案遵循三要素（如「回复中断：网络连接失败，请检查网络后重试」），不暴露堆栈；按钮为动词短语。
