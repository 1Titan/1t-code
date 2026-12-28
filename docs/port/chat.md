# BaoCode 对话/聊天/输入/Stash/Markdown 架构侦察（bc-recon-chat）

> 只读侦察。源：`D:\31702\baocode`（v2.0.19+52，Dart sdk ^3.13.4，Flutter >=3.44.0）。
> 范围：`lib/chat/**`、`lib/stash/**`、`packages/bao_markdown/**`、`lib/images/**`、`lib/tips/**`、`lib/base/**`、`lib/models/**`（对话相关），以及被聊天直接依赖的 `lib/kernel/{kernel_event,transcript,agent_kernel,kernel_registry,kernel_types}.dart` 接口面。
> 所有行数为 `wc -l` 实测。

## 0. 规模摘要

| 区域 | 行数 | 说明 |
| --- | --- | --- |
| `lib/chat/**`（约 120 文件） | ≈80,800 | 聊天核心；其中 `widgets/` 26,346、`composer/` 12,439、`chat_history_view.dart` 6,451、`chat_screen.dart` 2,894、`composer/composer.dart` 2,819、`chat_session.dart` 2,467 |
| `lib/stash/**`（21 文件 + 4 stub/io） | 17,567 | 草稿/便签（独立浮动面板 + Markdown 编辑器） |
| `packages/bao_markdown/**`（lib 10,802 + test 2,962） | 13,764 | 自研所见即所得 Markdown 编辑器（也被 composer 复用为纯文本编辑器内核） |
| `lib/kernel/**`（43,143） | 接口面 ~2,500 | 事件/Transcript/描述符；各 kernel 适配器（claude_code/acp/antigravity/codex/plugins）另由 agent 侦察 |
| `lib/images/**`（4 文件） | 1,612 | 图片生成工具（ImageStep 等）供聊天步骤卡展示 |
| `lib/tips/**`（6 文件） | 1,887 | 新功能提示气泡（含聊天提示） |
| `lib/base/**`（10 文件） | 1,887 | 平滑滚动 `smooth_scroll.dart`、`step_clock.dart`、`give_way_row.dart`、`quiet_view.dart` 等聊天复用基础件 |

## 1. 文件清单表

### 1.1 聊天核心 `lib/chat/`

| 路径 | 行数 | 职责 | 关键类 |
| --- | --- | --- | --- |
| `chat_models.dart` | 975 | UI 视图模型（ sealed ChatItem 及子类） | `ChatItem`、`UserMessageItem`、`AssistantTextItem`、`ThinkingItem`、`ToolCallItem`、`AgentItem`、`PlanItem`、`NoticeItem`、`KernelSwitchItem`、`TerminalItem`、`CodeDiffItem`、`LiveStatusItem`、`TurnUsage`、`MusingCue`、`ImageAttachment`、`FileChange` |
| `chat_feed.dart` | 167 | 历史视图的数据抽象；子代理会话只读适配 | `ChatFeed`、`SubagentFeed` |
| `chat_session.dart` | 2,467 | 单会话控制器：订阅内核事件流→Transcript；草稿、队列（含 held 待定）、编辑/重发/回退、模型/模式/权限/内核切换、Orchestrator 绑定、变更评审 | `ChatSession implements ChatFeed`、`ComposerMessage`、`KernelChoice`、`ModelSettingChoice`、`UserPlace` |
| `mock_conversation.dart` | 113 | 欢迎演示对话（assets/welcome/demo.*.json） | `MockConversation` |
| `chat_history_view.dart` | 6,451 | 虚拟化可选中历史列表：`SuperListView.builder`、粘底滚动、步骤折叠、搜索条、minimap、复制文本投影、动画（`_HeightMotion`、`_Appear`、`_StickyFollower`） | `ChatHistoryView` |
| `chat_screen.dart` | 2,894 | 对话整屏布局：标题栏、历史+实时轮、面板栈、composer、子代理层、Swarm worker composer、编排器面板挂载 | `ChatScreen`、`SwarmWorkerComposer` |
| `agent_view.dart` | 219 | 子代理内层会话视图与面包屑返回 | `ConversationLayer`、`SubagentHeader` |
| `chat_column.dart` | 334 | 内容列居中 + 避让浮动侧栏/微缩图的渲染对象 | `ChatColumn`、`RenderChatColumn`、`ChatColumnInset` |
| `chat_find.dart` | 639 | 会话内查找（高亮由 `RenderMarks` 绘制） | `ChatFind`、`ChatFindBar`、`ChatFindMarks` |
| `chat_message_marks.dart` | 279 | 未读/时间分隔等标记 | — |
| `chat_keys.dart` | 268 | 聊天快捷键作用域与命令目标 | `ChatKeyTarget`、`ChatKeyScope` |
| `step_folds.dart` | 584 | 轮内步骤折叠（steps/work） | `StepFold`、`StepFoldKind` |
| `selection/chat_selection.dart` | 1,656 | 跨 item 的全局选中模型（独立于 Flutter 文本选区），复制/引用/“By the Way” | `ChatTextPos` |
| `selection/selected_link.dart` | 109 | 选中链接的打开 | — |
| `chat_width.dart` | 62 | 内容最大宽度常量 | — |
| `chat_word_wrap.dart` | 78 | 换行处理 | — |
| `reply_suggestions.dart` | 1,073 | 从回复末尾解析建议下一条（`ReplySuggestions.strip/of`） | `ReplySuggestions` |
| `reply_scroll.dart` / `steadiness.dart` | 33 / 91 | 滚动锚定；实时步骤防闪烁节流（300ms/700ms） | `Steadiness` |
| `completeness`：`compaction_text.dart` 31、`edit_detail.dart` 31、`message_times.dart` 94、`user_message_style.dart` 34、`marked_message_hue.dart` 47、`session_links.dart` 152、`stop_confirmation.dart` 53、`todo_board.dart` 202、`open_editor.dart` 100、`resume_after_reset.dart` 299、`rewind_files_prompt.dart` 80、`rewind_files_setting.dart` 25、`auto_keep_changes_setting.dart` 22 | — | 消息时间、会话互链、停顿确认、待办面板模型、重置后续接等 | — |

### 1.2 聊天 UI 组件 `lib/chat/widgets/`（26,346 行，61 文件）

| 路径 | 行数 | 职责 | 关键类 |
| --- | --- | --- | --- |
| `chat_item_view.dart` | 359 | **ChatItem → Widget 总分发** + 纯文本投影 `chatItemPlainText`/`chatItemCopyText`/`isStep` | `ChatItemView` |
| `user_message_bubble.dart` | 1,413 | 用户消息气泡（文本、图片、编辑态） | `UserMessageBubble` |
| `agent_message_block.dart` | 736 | 代理间消息块（`<agent-message>`，方向、头像、内核徽标） | `AgentMessageBlock`、`ChatKernelScope` |
| `agent_message_card.dart` | 119 | 子代理/跨会话发来的消息卡 | `AgentMessageCard` |
| `assistant_text.dart` | 37 | 助手正文（委托 `MarkdownView`） | `AssistantText` |
| `thinking_section.dart` / `thinking_spark.dart` | 300 / 259 | 思考块（折叠、实时计时、token） | `ThinkingSection` |
| `tool_call_row.dart` | 1,104 | 通用工具调用行（16 种 ToolKind 的标题/图标/折叠输出） | `ToolCallRow` |
| `tool_call_row` 系列步骤卡：`edit_step.dart` 474、`command_step.dart` 204、`terminal_output.dart` 407、`agent_step.dart` 622、`plan_card.dart` 377、`plan_start.dart` 88、`session_step.dart` 106、`kernel_switch_block.dart` 352、`notice_row.dart` 123、`activity_row.dart` 622、`step_header.dart` 444、`turn_footer.dart` 505 | — | 编辑 diff、终端命令、子代理、计划卡、会话工具步骤、内核切换、系统通知、实时状态行（whimsical musing）、轮尾（用时/token/费用/复制/重试）、步骤标题 | 分别对应 `EditStep`、`CommandStep`、`TerminalOutput`、`AgentStep`、`PlanCard`、`SessionStep`、`KernelSwitchBlock`、`NoticeRow`、`ActivityRow`、`StepHeader`、`TurnFooter` |
| `markdown_view.dart` | 1,753 | GFM 渲染器（BlockSyntax/InlineSyntax 扩展、分段惰性解析、表格/列表/引用/代码/公式/mermaid/tag 折叠节） | `MarkdownView`、`MarkdownBlocks`、`MarkdownOptions` |
| `markdown_math.dart` / `markdown_html.dart` / `markdown_tags.dart` / `markdown_cjk.dart` | 272 / 135 / 219 / 120 | TeX 块与行内（flutter_math_fork）、内联 HTML 白名单、`<analysis>`/`<details>` tag 节、中文强调符解析 | `MathBlockSyntax`、`MathView`、`InlineHtmlElementSyntax`、`TagBlockSyntax`、`TagSection`、`CjkEmphasisSyntax` |
| `mermaid_code_block.dart` / `mermaid_theme.dart` | 771 / 195 | mermaid 渲染（`mermaid_core` + `mermaid_flutter`），缓存、主题映射、复制的 code view | `MermaidCodeBlock` |
| `code_citation.dart` | 1,350 | 代码引用 fence ```` ```path:start-end ```` 卡片 + `MarkdownCodeBlock`（行号、折叠、TextMate 配色回调、快照、复制/换行按钮） | `CodeCitation`、`CodeCitationScope`、`CodeCitationCard`、`MarkdownCodeBlock` |
| `inline_code.dart` / `shell_highlight.dart` / `code_citation.dart(CodeBlockIconButton)` | 400 / 117 / — | 行内代码背景、shell 简易高亮 | `InlineCodeText` |
| `content_image.dart` / `image_thumbnails.dart` / `reply_image.dart` | 1,353 / 575 / 622 | 消息图片、图廊预览、工具返回截图 | `ContentImage`、`ChatImages`、`ImageMenu` |
| `live_selectable_text.dart` / `selectable_token.dart` / `table_selection.dart` / `own_selection.dart` / `finite_selection_edges.dart` | 1,002 / 212 / 244 / 25 / 99 | 自绘选区文本叶、选择 token、表格选择 | `ChatTextLeafSource` |
| `chat_minimap.dart` | 2,774 | 对话微缩导航图（右侧/左侧窄栏，点击跳转） | `ChatMinimap` |
| `lazy_segment.dart` | 228 | 长 Markdown 段落按距视口懒构建 | `LazySegment` |
| `scroll_edge_fade.dart` / `edge_fade_mask.dart` / `hover_scrollbar.dart` / `fold_line.dart` / `undo_toast.dart` / `pixel_loader.dart` / `shimmer_text.dart` / `rolling_text.dart` / `flip_switcher.dart` / `fade_curve.dart` / `wheel_latch.dart` / `hover_builder.dart` / `hover_scroll_text.dart` / `message_time.dart` / `context_meter.dart` / `bao_wordmark.dart` / `file_label.dart` / `text_preview.dart` / `copy_button.dart` / `inline_rename_field.dart` / `todo_step_icons.dart` / `web_step_icons.dart` / `will_change_paint.dart` | 共 4,000+ | 滚动渐隐、悬停滚动条、折叠线、撤销 toast、像素加载器、流光文字、翻牌切换、上下文用量环、复制按钮、内联重命名等 | — |

### 1.3 输入区 `lib/chat/composer/`（12,439 行，21 文件）

| 路径 | 行数 | 职责 | 关键类 |
| --- | --- | --- | --- |
| `composer.dart` | 2,819 | 输入区主组件：触发 `/` 与 `@` 菜单、粘贴/拖放、图片、发送/停止、队列、Polish（AI 润色）按钮、快捷键映射 | `ChatComposer`、`ChatComposerState`、`_Trigger` |
| `composer_controller.dart` | 57 | 继承 `bao_markdown` 的 `MarkdownController(plain: true)`，嵌入对象编译为单字符 U+FFFC 原子 | `ComposerController` |
| `composer_draft.dart` | 123 | 跨窗口共享草稿：文本、光标、图片、待插入文件/代码/引用、`/btw` | `ComposerDraft` |
| `composer_embeds.dart` | 2,096 | 6 类嵌入原子 + 词表/渲染 | `ComposerEmbed`、`ComposerTokenEmbed`（文件/文件夹/命令/会话/成员/stash）、`ComposerCodeEmbed`、`ComposerPastedTextEmbed`、`ComposerStashEmbed`、`ComposerGhostEmbed`、`ComposerImageEmbed`、`ComposerVocabulary` |
| `composer_files.dart` | 578 | 文件/代码/粘贴/stash 引用数据模型（JSON 序列化） | `ComposerFile`、`CodeReference`、`PastedText`、`StashReference`、`FileDragData`、`StashDragData` |
| `composer_picker.dart` | 3,046 | 通用下拉药丸菜单（模式/权限/模型设置，原生菜单式按压拖选、键盘导航、搜索行、左轨） | `ComposerPicker`、`ComposerPickerRailItem/Section` |
| `session_model_picker.dart` | 751 | 模型选择药丸 + 多内核/插件左轨 + 空模型引导 | `SessionModelPicker`、`ModelPickerRailOrderSetting` |
| `plugin_account_picker.dart` | 233 | 插件账号切换 | `PluginAccountPicker` |
| `suggestion_menu.dart` | 695 | `/`、`@` 补全菜单（模糊匹配高亮） | `SuggestionMenu`、`SuggestionMatch` |
| `file_mentions.dart` | 407 | `@` 文件索引（`IdeFileIndex` + 绝对路径 + 内核建议，限 50） | `FileMentions` |
| `paste_store.dart` / `_io` / `_stub` | 140 / 99 / 15 | 超长粘贴落盘 `<data>/pastes/`（>40000 字符或 >1000 行），图片另存 `<data>/pastes/` 供 agent 读 | `PasteStore` |
| `composer_polish.dart` | 272 | “Enhance prompt”：调辅助模型（Claude Haiku）润色文字，嵌入物用 `⟦n⟧` 占位保真 | `ComposerPolishText`、`ComposerPolishSetting` |
| `composer_images.dart` / `file_drag.dart` / `file_drop.dart` / `remote_drops.dart` | 97 / 203 / 239 / 79 | 图片附件、外部拖入、IDE 拖放、远程项目拖放 | `FileDropRegion` |
| `command_details.dart` / `kernel_option_text.dart` / `pickers_row.dart` / `composer_caret.dart` / `composer_mock_data.dart` | 149 / 46 / 147 / 44 / 104 | 斜杠命令详情、选项文案、药丸行布局、光标、建议类型枚举 | `SuggestionKind` |

> 无语音输入功能（全仓未发现语音/听写依赖）。↑ 键回溯历史消息由 `ChatCommandIds.showPreviousPrompt` 实现。

### 1.4 面板 `lib/chat/panels/`（7,515）、侧栏 `lib/chat/side_panel/`（7,775）、其余

| 路径 | 行数 | 职责 |
| --- | --- | --- |
| `panels/interaction_panel.dart` | 1,133 | 权限确认（`ApprovalRequest`：Command/Diff/Text 预览、allowOnce/allowAlways/deny）与提问（`QuestionRequest`：单选/多选/Other/跳过） |
| `panels/queue_panel.dart` | 558 | 发送队列：重排、待定(held)、取消、即时发送、编辑 |
| `panels/todo_panel.dart` / `activity_strip.dart` / `goal_panel.dart` | 680 / 1,259 / 691 | Todo 停靠板、活动条、会话 Goal（条件/状态/清除） |
| `panels/context_usage_panel.dart` / `limit_reset_panel.dart` / `reset_credits_hint.dart` | 1,009 / 107 / 197 | 上下文用量环详情、限额重置倒计时、重置提示 |
| `panels/change_tree.dart` | 434 | 本轮/全部文件变更树（保留/撤销） |
| `panels/health_banner.dart` / `mcp_servers_panel.dart` / `reply_suggestion_bar.dart` / `swarm_stall_banner.dart` / `panel_card.dart` / `plugin_slot_bar.dart` | 228 / 315 / 287 / 258 / 135 / 224 | 内核健康横幅、MCP 开关、回复建议条、Swarm 停滞告警、面板卡片壳、插件槽位条 |
| `side_panel/side_panel_view.dart` / `side_panel_controller.dart` | 2,421 / 976 | 侧栏：文件(changes/files路)、终端预览、usage、plan、ports 分区 + 预览标签页（`SidePanelSection`） |
| `side_panel/file_preview.dart` / `file_edit.dart` / `file_open.dart` / `terminal_preview.dart` / `file_link.dart` / `file_link_menu.dart` / `git_changes.dart` / `shown_files*.dart` / `chat_layout_picker.dart` / `line_diff.dart` | 1,842 / 141 / 812 / 379 / 311 / 251 / 41 / ~190 / 397 / 11 | 复用 `bao_editor` 做文件预览/编辑/高亮；终端预览用 `bao_xterm`；聊天链接打开规则与菜单；聊天/侧栏/面板布局选择（`ChatLayout`） |
| `review/change_review.dart` / `review_store*.dart` / `unpatch.dart` | 1,001 / 37+40+12 / 83 | 变更评审与 checkpoint 存储（`<data>/checkpoints/`）、unified diff 反向应用撤销 |
| `floating/floating_layer.dart` / `floating_placement.dart` / `floating_registry.dart` / `hover_tooltip.dart` | 411 / 123 / 84 / 164 | 浮动层（composer 菜单、tooltip）统一定位注册 |

### 1.5 Markdown 编辑器包 `packages/bao_markdown/`

| 路径 | 行数 | 职责 | 关键类 |
| --- | --- | --- | --- |
| `lib/src/md_blocks.dart` / `md_inline.dart` / `md_lines.dart` | 737 / 669 / 141 | Markdown 块/行内/行解析（保留原文、仅标记范围） | `MdBlock`、`MdInline` |
| `lib/src/md_controller.dart` / `md_edits.dart` / `md_format.dart` | 724 / 465 / 486 | 文本编辑控制器（支持 `plain` 模式与原子 `MdAtoms`，供 composer 继承）、编辑操作、格式化命令 | `MarkdownController`、`MdAtoms` |
| `lib/src/editor/md_editor.dart` | 3,372 | 所见即所得行编辑组件：仅构建可见行，选区按行绘制 | `MarkdownEditor` |
| `lib/src/editor/md_table.dart` | 2,374 | 表格内编辑（Tab 导航、对齐、增删行列） | `MdTable` |
| `lib/src/editor/md_display.dart` / `md_style.dart` / `md_text.dart` / `md_offsets.dart` / `md_embeds.dart` / `md_clipboard.dart` | 469 / 355 / 485 / 153 / 292 / 80 | 行内显示构建、样式、命中偏移、嵌入回调（图片/公式）、剪贴板 | — |
| `test/`（7 文件） | 2,962 | `md_blocks_test`、`md_editor_test`、`md_table_test`、`md_inline/atoms` 等 | — |
| `pubspec.yaml` | 24 | 依赖 `characters ^1.4.0`、`super_sliver_list ^0.4.1`；sdk ^3.13.4 / flutter >=3.44.0 | — |

### 1.6 Stash `lib/stash/`（17,567 行，21 文件）

| 路径 | 行数 | 职责 | 关键类 |
| --- | --- | --- | --- |
| `stash_note.dart` | 714 | Stash 数据模型（状态 collected→requirement→implementing→done；news；links） | `StashNote`、`StashStatus`、`StashNews` |
| `stash_store.dart` | 524 | 文件即真相：`~/BaoCode/Stash/<id>.md` + `<id>/` 附件 + `.stash.json` 元数据（编号、合并重定向、忽略 issue），外部改动热重读 | `StashStore` |
| `stash_disk.dart` / `stash_disk_io.dart` / `stash_disk_stub.dart` | 172 / 310 / 6 | 磁盘抽象（锁、读写、列表、删除），web 无实现 | `StashDisk`、`FileStashDisk` |
| `stash_controller.dart` | 797 | 全局快捷键、面板显隐、截图文字识别、标题/项目建议、AI 澄清 | `StashController` |
| `stash_view.dart` / `stash_panel_view.dart` | 3,219 / 2,612 | 主面板（列表 + 分组 + 详情 + 编辑器）与浮动面板视图 | — |
| `stash_editor.dart` | 2,204 | 基于 `bao_markdown` 的 stash 编辑器（颜色/下划线/图片宽度用内联 HTML，`$…$`/`$$…$$` 公式） | — |
| `stash_markdown.dart` / `stash_html.dart` | 138 / 372 | 卡片链接 `"card"`、文件链接、粘贴网页转 Markdown（`html` + `csslib`） | `StashCard` |
| `stash_note_editor.dart` / `stash_search_palette.dart` / `stash_welcome.dart` / `stash_issue_view.dart` / `stash_thread_view.dart` | 248 / 510 / 589 / 539 / 374 | 快速捕获编辑、搜索面板、欢迎页、Issue/会话关联视图 | — |
| `stash_threads.dart` / `stash_actions.dart` / `stash_ai.dart` / `stash_skill.dart` / `stash_settings.dart` | 276 / 212 / 451 / 118 / 113 | `[Stash #12]` 引用解析与 PR 提取、发送到会话（`StashReference`）、AI（标题/项目/澄清，Claude Haiku）、自动写入 Claude skill `baocode-stash`、`stash.*` 设置 | `StashSkill`、`StashSettings` |
| `stash_forge.dart` / `stash_forge_view.dart` | 1,270 / 1,543 | GitHub/GitLab Issue/PR 同步、合并、评论、关闭等 | `StashForge` |
| `stash_io.dart` / `stash_io_stub.dart` / `stash_host.dart` | 159 / 21 / 76 | 平台 IO 与原生 `baocode/stash` 通道（全局热键、截图 OCR） | `StashHost`、`StashCapture` |

### 1.7 其余范围

| 路径 | 行数 | 说明 |
| --- | --- | --- |
| `lib/images/image_steps.dart` / `image_tools.dart` / `image_picks.dart` / `jpeg_images.dart` | 715 / 663 / 142 / 92 | 图片生成工具与 `ImageStep`（在 `ChatItemView` 中展示 `ToolKind.image`） |
| `lib/tips/builtin_tips.dart` / `feature_tip.dart` / `feature_tips_controller.dart` / `feature_tips_view.dart` / `star_prompt.dart` / `welcome_dialog.dart` | 108 / 123 / 512 / 554 / 189 / 401 | 一次性功能提示气泡（`FeatureTip`）、欢迎对话框；与聊天共享 `floating` 层与主题 |
| `lib/base/smooth_scroll.dart` / `step_clock.dart` / `give_way_row.dart` / `quiet_view.dart` / `shown_when_ready.dart` / `cancellation.dart` / `mouse_navigation.dart` / `safe_selection_indexes.dart` / `tooltip_scroll.dart` / `uri.dart` | 341 / 205 / 377 / 113 / 144 / 48 / 40 / 77 / 108 / 434 | 聊天列表使用 `SmoothScrollController`、步骤时钟、让位动画 |
| `lib/models/` | 21,213（全） | 仅 `model_provider.dart`（`parseModelRef`）、`model_welcome.dart`、`model_icons.dart`、`plugin_model_ref` 与聊天相关；其余为代理上游/账号/代理服务，由其它侦察覆盖 |

## 2. 聊天架构

### 2.1 数据流（单向事件溯源）

```
AgentKernel(适配器) --KernelEvent(带 seq)--> ChatSession._apply
   --> Transcript.apply (幂等、按 id 替换、TextDelta 按 offset 写入)
   --> UI 读取 ChatFeed.itemCount/itemAt(i) 投影 (ChatItem)
ChatSession.send(ComposerMessage) --> KernelTurn --> Kernel.send(turn)
```

- **会话模型** `ChatSession`（`lib/chat/chat_session.dart:143`）：单一 `ChangeNotifier`，持有 `Transcript`（内核报告原文）、`KernelContext`、`ChangeReview`、`ComposerDraft`、队列状态；其余（状态行、任务、待定变更、待答交互、当前模型）均由 Transcript 或内核 facet 投影。
- **ChatItem 视图模型**（`lib/chat/chat_models.dart`）：11 个封口子类 —— `UserMessageItem`、`AssistantTextItem`、`ThinkingItem`、`ToolCallItem`（`ToolKind` 16 种：read/grep/listDir/search/edit/command/web/agent/mcp/todo/message/question/goal/browser/image/other；`ToolStatus` 4 种）、`AgentItem`（递归 `children` 子代理会话）、`PlanItem`（`PlanStatus` drafting/awaiting/approved/sentBack）、`NoticeItem`（`NoticeKind` compaction/retry/error/info/warning/command）、`KernelSwitchItem`、`TerminalItem`（`CommandStatus`）、`CodeDiffItem`（`DiffLine` added/removed/context）、`LiveStatusItem`（实时状态行 + `TurnOutput` + `MusingCue`）。辅助：`TurnUsage`、`ImageAttachment`（`[Image #N]` 编号）、`FileChange`/`FileOriginal`。
- **事件来源接口面**（`lib/kernel/kernel_event.dart`，23 种事件）：`TurnStarted`、`ActivityReported`、`TurnEnded`、`ItemUpserted(streaming)`、`HistoryPrepended`、`TextDelta(id,offset,text,tokens)`、`ItemCompleted`、`ItemRemoved(hold)`、`QueueReordered`、`QueuedReplaced`、`InteractionRequested/Resolved`、`FileEdited`、`PlanWritten`、`SessionRenamed`、`ChangesReverted`、`Rewound`、`OutputReported`、`UsageReported`、`TasksReported`、`GoalReported`、`SwarmReported`、`StatsReported`、`KernelInfoChanged`。
- **Kernel 注册/切换**（`lib/kernel/kernel_registry.dart`）：`KernelRegistry.all`，默认 `claude-code`；`AgentKernel` facet 接口（`SelectsModel/SelectsMode/SelectsPermission/SelectsEffort/SelectsContext/SelectsFast`、`QueuesMessages`、`RewindsConversation`、`RenamesSession`、`LoadsHistory`、`AcceptsImages`、`WatchesEdits`、`ForksSession`、`ReportsModelFallback` 等，`lib/kernel/agent_kernel.dart`）。内核对话开始后不可切换（`kernelLocked`）；切换条件为 0 条消息且无 resume。
- **流式更新**：`ItemUpserted(streaming:true)` + 多次 `TextDelta`（offset 幂等）+ `ItemCompleted`；`OutputReported` 提供 token/s 速率；`quietAfterText`（5s）在助手文字后隐藏状态行避免闪烁。
- **发送队列**：`canQueue = kernel is QueuesMessages`；忙时发送入队（`UserMessageItem.queued=true`），支持 `held`（待定，不自动发送）、`cancelQueued`、`editQueued`、`sendQueuedNow`、`moveQueued`；`queuedInPlace` 决定入队消息是否原地显示；超长粘贴 `PasteStore.offload` 落盘并以路径告知（远程项目内联）；图片另存文件并在 system-reminder 提示路径。
- **消息编辑/回退**：`editMessage`（`RewindsConversation`）、`rewindPlanAt`、`fork`、`ResumeAfterReset`；`beforeEdit/afterEdit` 供外部编辑介入评审。
- **UserPlace**（phone/computer）以 system-reminder 注入回复风格提示（不污染 system prompt）。

### 2.2 子代理 / 多会话 / 模式

- **子代理**：`AgentItem.children` 递归；`SubagentFeed`（`chat_feed.dart:43`）把某个子代理转成只读 ChatFeed（提示词→用户消息、children、result→助手文本、运行中→LiveStatusItem）；`ChatScreen` 用 `openAgents` 路径栈 + `ConversationLayer`/`SubagentHeader` 进入内层。
- **多会话**：`Workspace`（`lib/workspace/workspace.dart`）管理 `Project` 与 `Thread`（每个对话一个 `ChatSession`）；`Workbench`（`lib/workbench.dart`）管窗口、分屏网格（`chat_grid.dart`）、标签（`pane_tabs.dart`）、侧栏、多窗口。`ComposerDraft` 挂在 session 上，同一 agent 双窗共享输入内容。
- **Agent 模式 vs IDE 模式**：`enum WorkspaceLayout { chat, ide }`（`lib/workspace/workspace.dart:43`）。chat 模式 = 侧栏 + 对话 + 侧栏面板（`ChatLayout` 可换位，`side_panel/chat_layout_picker.dart`）；ide 模式 = 完整 workbench（标签编辑器、终端、源码管理），聊天作为 IDE 内嵌会话（`ChatScreen.embedded`、`_showsIde`，`lib/workbench.dart:469/2332`）。两者共用同一个 `ChatScreen`/`ChatSession`，差异只在布局容器与外层 chrome。
- **Orchestrator 模式**：`ChatSession.orchestrator/enterOrchestratorMode/exitOrchestratorMode` 挂接 `OrchestratorRuntime`（`lib/orchestrator/`，另由侦察覆盖）；进入时强制内核处于 `Agent` 模式。Swarm 原生模式经 `SwarmReported`/`SwarmSnapshot`（`lib/swarm/swarm_model.dart`）。

## 3. 对话 UI 组成

- **布局**（`ChatScreen` 顶部注释）：历史+实时轮（虚拟列表，可让出高度）→ 反馈/模态/指示面板栈 → composer。面板按序挂载：`HealthBanner`、`SwarmStallBanner`、`InteractionPanel`、`TodoDock`、`GoalPanel`、`QueuePanel`、`LimitResetPanel`、`ReplySuggestionBar`、`PluginSlotBar`、`ContextUsagePanel`、`OrchestratorBoardDock`、`BaoBash` 等。
- **虚拟滚动**：`super_sliver_list ^0.4.1` 的 `SuperListView.builder`（`chat_history_view.dart:5417`）；自研 `_BottomAnchoredScrollController`/`_BottomAnchoredScrollPosition` 粘底、`_StickyFollower`、`_HeightMotion`。离开时以 `Expando<_LeftAt>` 记住位置、展开态、折叠态；每会话 `Expando<bool> _longFeeds` 记忆是否显示 minimap。
- **块类型全清单**（`lib/chat/widgets/chat_item_view.dart` 的 `ChatItemView._build` 分发）：
  1. `UserMessageItem(fromAgent)` → `AgentMessageCard`（代理/跨会话消息）
  2. `UserMessageItem` → `UserMessageBubble`（含 `images`）
  3. `AssistantTextItem` → `AssistantText` → `MarkdownView`
  4. `ToolCallItem(kind:browser)` → `BrowserStep`（`lib/browser/browser_steps.dart`）
  5. `ToolCallItem(kind:image)` → `ImageStep`（`lib/images/image_steps.dart`）
  6. `ToolCallItem(kind:other && isSessionTool(tool))` → `SessionStep`（session 工具）
  7. `ThinkingItem` → `ThinkingSection`
  8. 其余 `ToolCallItem` → `ToolCallRow`（read/grep/listDir/search/edit/command/web/agent/mcp/todo/message/question/goal/other；含结果列表、输出折叠、图片缩略图）
  9. `AgentItem` → `AgentStep`（子代理卡）
  10. `NoticeItem` → `NoticeRow`
  11. `KernelSwitchItem` → `KernelSwitchBlock`
  12. `PlanItem` → `PlanCard`
  13. `TerminalItem` → `CommandStep`（+ `TerminalOutput` 解析 ANSI）
  14. `CodeDiffItem` → `EditStep`
  15. `LiveStatusItem` → `ActivityRow`
  另：Markdown 内代码块→ `CodeCitationCard`/`MermaidCodeBlock`/`MarkdownCodeBlock`；轮尾 `TurnFooter`；折叠线 `fold_line.dart`；未读/时间 `message_time.dart`/`chat_message_marks.dart`；`UndoToast`；minimap `ChatMinimap`；查找 `ChatFindBar`。
- **交互确认**：`InteractionPanel` 处理 `ApprovalRequest`（工具名、原因、`ApprovalPreview`：CommandPreview/DiffPreview/TextPreview、alwaysAllowLabel）与 `QuestionRequest`（`Question`/`QuestionOption`，多选/Other/跳过/预览图），回答经 `ChatSession.answer(InteractionAnswer)`（`QuestionAnswer`/`ApprovalDecision` allowOnce/allowAlways/deny），定义在 `lib/kernel/kernel_types.dart:704-830`。
- **选区与复制**：不依赖 Flutter 选区，`ChatSelection` 以 `(item, 文本叶, offset)` 记录两点，绘制高亮并投影复制文本（`chatItemPlainText`）；支持 Quote、By the Way (`/btw`)、打开链接。
- **变更评审**：`ChatSession.keepAllChanges/keepChanges/undoAllChanges/undoChanges` + `ChangeReview`（逐文件 checkpoint，`review/change_review.dart`）；`AutoKeepChangesSetting` 自动保留。

## 4. 输入区（`ChatComposer`，`lib/chat/composer/composer.dart`）

- **编辑器**：基于自研 `packages/bao_markdown` 的 `MarkdownController(plain: true)`（`composer_controller.dart:14`），文本为纯文本，嵌入对象（tag/图片引用/粘贴/代码/stash）在文本中作为单字符 U+FFFC 原子，光标一次跳过、Backspace 整块删除；对 IME 提供 `MdAtoms.shown` 映射。渲染层为 `ComposerChips extends MarkdownEmbeds`。
- **嵌入类型（6）**：`ComposerTokenEmbed`（文件/文件夹/`/命令`/会话/成员/stash tag）、`ComposerCodeEmbed`（IDE 复制代码行引用）、`ComposerPastedTextEmbed`（长粘贴）、`ComposerStashEmbed`、`ComposerGhostEmbed`（拖入文件）、`ComposerImageEmbed`（图片编号）。
- **附件/图片**：`composer_images.dart`、`ImageAttachment`（png/jpeg/gif/webp），`ComposerDraft.images`；仅内核 `AcceptsImages` 时发送；图片同时落盘供 agent 以文件访问。
- **粘贴**：`PasteStore` 判定 >40,000 字符或 >1,000 行落盘 `<data>/pastes/<hash>`，消息内以 `PastedText` 标记；`ChatCommandIds.pasteRaw` 原样粘贴；网页粘贴经 `quill_native_bridge` + `stash_html.dart` 转 Markdown。
- **拖放**：外部文件（`file_drop.dart`）、IDE 文件/选区（`file_drag.dart`）、远程（`remote_drops.dart`）。
- **`@` 提及与 `/` 命令**：`_Trigger` 识别词首 `@`/`/`，`SuggestionMenu` 模糊排序（`ide_fuzzy.dart`）；`@` 来源 `FileMentions`（`IdeFileIndex`、绝对路径、内核建议）、会话、stash、成员；`/` 来源 `session.commands`（`KernelCommand`）+ `command_details.dart` 详情。
- **选择器药丸**：`SessionModelPicker`（模型 + effort/context/fast + 插件左轨 `@plugin:<id>/<model>` + provider 模型 `@provider/...`）、`ComposerPicker`（模式/权限/内核选择）、`PluginAccountPicker`、`PluginSlotBar`；`PickersRow` 自定义布局，键盘 →/← 进入子设置。
- **Polish**：`ComposerPolishSetting`（`chat.composer.polish`，默认开）调用辅助模型（`ClaudeHaiku`）润色文字，嵌入物以 `⟦n⟧` 占位回填。
- **发送/停止**：`_SendButton`（流式时停止，有 `stop_confirmation`）；Enter 发送、Shift+Enter 换行（`keybindings/chat_keybindings.dart` 的 `ChatCommandIds`：submit、cancelEdit、showPreviousPrompt/Next、acceptPromptSuggestion、openModePicker、openModelPicker、attachContext、selectNext/PrevSuggestion、acceptSelectedSuggestion、pasteRaw 等）。
- **编辑已发消息**：同一 `ChatComposer` 以 `onSubmit` 模式复用（`initialText` 重解析为 tag）。
- **草稿**：`ComposerDraft` 随 session 保存内容、选区、图片与 pending files/code/quotes；退出时 `Workspace.keepQueued()` 把排队/待定消息退回草稿防丢。

## 5. Markdown 渲染

- **两套实现**：
  1. **预览渲染** `lib/chat/widgets/markdown_view.dart`：基于 `markdown ^7.4.0`（GFM 扩展，去掉 `StrikethroughSyntax` 后自定义），产出纯 Widget（便于外层 `SelectionArea`/自研选区）。语法：标题、段落、有序/无序/任务列表、引用（保留源文）、表格（`_Table` 横向滚动）、水平线、围栏代码、行内 strong/em/del/code/link/image。
  2. **编辑器** `packages/bao_markdown`：源码即 Markdown，逐行所见即所得（光标所在行显示标记），仅构建可见行，选区按行绘制不重建；被 stash 编辑器与 composer 共用。
- **扩展语法**：
  - `CodeCitationFenceSyntax`（```` ```path:start-end ```` → `CodeCitationCard`，点击打开文件定位）
  - `MathBlockSyntax`（`$$…$$` / `\[…\]`）与 `InlineMathSyntax`（`$…$`）→ `MathView`，用 `flutter_math_fork ^0.7.4`（含 `MacroDefinition`）
  - `MermaidCodeBlock`：`mermaid_core 0.3.0` + `mermaid_flutter 0.3.0`，`mermaid_theme.dart` 做主题映射，带缓存与“源码/预览”切换
  - `InlineHtmlElementSyntax`：白名单内联 HTML（kbd/sub/sup/mark/b/i/u/s/code 等）
  - `TagBlockSyntax`：独占一行的 `<analysis>…</analysis>`、`<details><summary>` 折叠节（未闭合流式时至文末）
  - `CjkEmphasisSyntax`：中文强调符兼容
  - `_SpacedLocalImageSyntax`/`_SpacedLocalLinkSyntax`：含空格本地路径与本地图片（经 `FileOpenScope` 打开/图廊）
- **代码高亮**：`CodeCitationScope` 注入 `CodeColorizer`/`CodeBlockColorizer` 与 `TextMateSyntax Function()`（`package:bao_editor/textmate/textmate_syntax.dart`），异步着色并缓存；未提供时纯文本。`shell_highlight.dart` 另做 shell 命令简易着色；`terminal_output.dart` 解析 ANSI 终端输出。
- **流式渲染策略**：`MarkdownView` 缓存已构建 Widget 与分段（`_segments`，按 `_segmentLength = 2000` 在顶层块边界切分；`markdownSegmentsGrown` 只重切最后一段）；旧段用 `LazySegment` 距视口远则跳过构建；`endsInOpenFence` 把未闭合代码块标记 `data-writing`（mermaid 以此区分书写中）；`copyText` 提供未构建块的纯文本复制投影。

## 6. Stash（草稿/便签）

- **功能**：全局快捷键（默认未设，建议 `ctrl+shift+space`，`stash_settings.dart`）在任意 app 唤出浮动面板（`StashPanelView` / 主 `StashView`）；捕获内容（含 `StashCapture` 项目/分支/会话来源与截图 OCR）；支持项目/日期/状态/手动分组与排序、合并、搜索（`StashSearchPalette`）、置顶、AI 建议标题/项目/澄清（`stash_ai.dart`，走 Claude Haiku）。
- **持久化**：`StashDisk` 抽象（`stash_disk.dart`），`FileStashDisk`：`<root>/<id>.md`（每条是纯 Markdown 文件，逐字节保留）+ `<root>/<id>/`（图片与附件，≤200MB 复制，超出仅链接）+ `<root>/.stash.json`（下一编号、合并重定向）。默认 `~/BaoCode/Stash`，可通过 `stash.directory` 配置；web 无实现。外部写入自动重读；带锁文件防并发。
- **状态机**：`collected → requirement`（写入“需求”节）`→ implementing`（会话消息中出现 `[Stash #id]`）→ `done`（agent 或用户完成），由 `StashThreads` 从对话事件（`ChatItem`）推断关联并提取 PR 链接。
- **与聊天耦合**：`StashReference` 经 `ComposerStashEmbed` 作为 tag 插入 composer；`stashReferenceOf` 生成 `[Stash #N]` + 正文 + 附件绝对路径；`StashSkill` 自动写入 Claude skill `<config>/skills/baocode-stash/`（无自带工具，agent 直接读写文件）；`StashForge` 同步 GitHub/GitLab Issue/PR；docs 见 `docs/stash.md`。
- **编辑器**：`stash_editor.dart` 基于 `bao_markdown`，用内联 HTML 扩展 Markdown（`<span style>` 颜色/背景、`<u>` 下划线、`<img width>` 宽度）、`$…$` 公式、`[title](url "card")` 卡片、占位文件链接。

## 7. 外部依赖与其它模块耦合点

| 方向 | 依赖 | 位置 |
| --- | --- | --- |
| 内核层 | `AgentKernel`、`KernelEvent`、`Transcript`、`KernelDescriptor`、facets、`PendingInteraction` | `lib/chat/chat_session.dart`、`lib/kernel/` |
| 主题 | `AppColors`、`AppFonts`、`WorkbenchThemeScope`、`themeColors`、`codicons`、`material_file_icons`、`svg_icons`、`PixelSnappedTextScaler` | `lib/theme/*` |
| 国际化 | `AppLocalizations`（en/zh/vi，`app_en.arb` 10,301 行、`app_zh.arb` 4,439 行、`app_vi.arb`），`l10n.dart`、`command_titles.dart` | `lib/l10n/` |
| 键位 | `ChatCommandIds`、`KeyChord`、`KeybindingService` | `lib/keybindings/` |
| IDE | `IdeFileService`、`IdeFileIndex`、`IdeFileIcons`、`ide_fuzzy`、`ide_hover`、`ide_menu`、`ide_find_widget`、`ide_quick_open`、`ide_notifications`、`selection_bubble` | `lib/chat/composer/*`、`markdown_view.dart`、`side_panel/*` |
| 编辑器/终端 | `package:bao_editor`（TextMate 高亮、文件预览、diff）、`package:bao_xterm`（终端预览） | `code_citation.dart`、`side_panel/` |
| 远程 | `RemoteLocation`（远程项目粘贴内联、图片不落盘）、`RemotePluginSetupCard`、`SshHostBanner`、`bao_remote` | `chat_session.dart`、`chat_screen.dart` |
| 工作区/窗口 | `Workspace`、`Thread`、`Workbench`、`WindowControls`、`editor_launcher`、`islands`、`title_bar_double_click` | `chat_screen.dart`、`workbench.dart` |
| 编排/群组 | `OrchestratorRuntime`、`OrchestratorBoardStore`、`canonicalOrchestratorAgentId`、`SwarmSnapshot`、`swarm_model.dart` | `chat_session.dart`、`chat_screen.dart`、`chat_history_view.dart` |
| 其他 | `lib/usage/`（用量与价格面板）、`lib/settings/`（`settings.json` 键 `chat.*`、`stash.*`）、`lib/notifications/`、`lib/telemetry/`、`lib/diagnostics/`（`frame_watch`、`input_lag`）、`lib/models/`（模型名/图标/欢迎）、`lib/orchestrator/`、`lib/browser/`、`lib/images/` | 各处 |
| 原生通道 | `MethodChannel('baocode/stash')`（热键、OCR）；`shown_files_io`/`paste_store_io`/`stash_disk_io` 均为 `dart:io` 条件导入，web 走 stub | `stash_host.dart`、`*_io.dart` |

## 8. 移植要点

1. **目录原样搬运**：`lib/chat/`（含 composer/widgets/panels/side_panel/floating/selection/review）、`lib/stash/`、`packages/bao_markdown/`、`lib/images/`、`lib/tips/`、`lib/base/`，以及强依赖的 `lib/kernel/{kernel_event,transcript,agent_kernel,kernel_registry,kernel_types,queued_messages,prompt_suggestions,output_meter,extension_switches}.dart`、`lib/theme/`、`lib/l10n/`、`lib/keybindings/chat_keybindings.dart`、`lib/ide/` 相关文件。不建议拆分重写：聊天 UI 与主题/IDE/内核 facet 深度交织。
2. **pubspec 新增依赖**：`markdown ^7.4.0`、`flutter_math_fork ^0.7.4`、`mermaid_core 0.3.0`、`mermaid_flutter 0.3.0`、`super_sliver_list ^0.4.1`、`flutter_svg ^2.3.0`、`html ^0.15.0`、`csslib ^1.0.2`、`characters ^1.4.0`、`quill_native_bridge ^11.0.0`、`path ^1.9.1`、`image ^4.13.1`、`xml ^7.0.1`、`intl`、本地包 `bao_markdown`、`bao_editor`（TextMate 高亮 API `TextMateSyntax`）、`bao_xterm`、`bao_remote`；workspace 需加入 `packages/bao_markdown`。
3. **工具链版本**：源要求 `sdk: ^3.13.4`、`flutter: ">=3.44.0"`（目标 1t-code 现为 `sdk: ^3.14.4`，Flutter 3.50.4，满足）；使用的较新 API：`withValues(alpha:)`、`WidgetState`/`MediaQuery.textScalerOf`、sealed classes/pattern matching、records、`dart:ui` 图层 API、`MultiChildRenderObjectWidget` 自定义渲染（`PickersRow`、`ChatColumn`、`_LineNumbers` 等）、`TextInputFormatter`、Flutter 3.44 的 `TextScaler` 相关。若降级 Flutter 版本需逐文件排查。
4. **assets**：`assets/icons/`（32 个 SVG，含 `mcp.svg`、lucide/ph/`chat-3-line.svg` 等，聊天控件引用）、`assets/welcome/demo.{en,zh}.json`（欢迎演示）、`assets/sound`/`branding` 间接；`assets/codicons/codicon.ttf` 字体（`codicons` 图标）。另需 `assets/material_icons/`（文件图标）、`assets/model_icons/`、`assets/provider_logos/`、`assets/branding/` 若保留聊天 UI。
5. **本地化**：`lib/l10n/*.arb` + `l10n.yaml`（`generate: true`）是聊天全部文案来源；移植需带上 `l10n.yaml` 与生成配置（`app_en/zh/vi.arb` 与 `app_localizations*.dart`）。
6. **可裁剪项**：若目标不需要 Stash 的 Forge 同步/全局热键/OCR，可先保留 `stash_store/disk/note/editor/view` 与 `composer_embeds` 的 `StashEmbed`，去掉 `stash_forge*`、`stash_host` 原生通道和 IO 实现（但 `StashStore`/`StashDisk` 被 `workspace.dart`、`workbench.dart` 直接引用，需同步处理）；`Orchestrator`/`Swarm`/远程/浏览器/图片生成面板为强耦合分支，第一阶段建议连同依赖一起带入而非删除。
7. **平台 IO 条件导入**：`paste_store_io`、`shown_files_io`、`stash_disk_io`、`review_store_io`、`stash_io` 在非 `dart:io` 平台走 stub，桌面端保持 io 实现；`RemoteLocation`、`NativePath` 等平台模块需一并移植。
8. **风险点**：`chat_history_view.dart`（6,451 行）与 `chat_screen.dart` 为单体大文件，含大量渲染对象与动画，迁移时须原样保留否则行为回退；`bao_markdown` 依赖 `super_sliver_list` 的精确行高估算 API，升级该包需验证 `md_*_test`；代码高亮通过 `bao_editor` 的 TextMate worker（Isolate/原生资源）异步提供，缺失时优雅降级为纯文本，但 `code_citation.dart` 仍需 `bao_editor` 编译；`mermaid_flutter 0.3.0` 需 WebView/Canvas 运行时资源，需确认与目标 Flutter 版本兼容；`ChatSession` 与 `Orchestrator`/`Swarm`/`Kernel` 的事件契约（23 种 KernelEvent）是移植后联调的最大接口面。
