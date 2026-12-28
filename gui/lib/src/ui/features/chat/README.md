# chat（对话区）

## 职责

渲染对话记录：720px 居中消息列（助手正文 660px）、自动贴底与「跳到最新」、键盘滚动、行式空状态建议、消息条目（user/assistant/info/error）、行式工具调用与可折叠思考过程。数据来自 `ChatController`（`items`、`isRunning`、`retry`），本目录不持有业务状态。

## 边界

- 可依赖：`material_ui`、`application/application.dart`、`domain/domain.dart`、`ui/theme/theme.dart`、`ui/shared/shared.dart`、`l10n.dart`、`flutter/services.dart`、`flutter/semantics.dart`。
- 不可依赖：`infrastructure/`、`package:one_t_code`、其他 feature 的私有符号。
- 颜色、间距、字号、圆角、动效全部取 `context.tokens`；文案全部经 `tr('gui.chat.*')`。
- 加载/错误/禁用/部分失败等外壳级状态由 `shell` 负责；`ChatView` 覆盖空/有内容/运行中三态。
- v3：助手消息不套卡片（无 `chatAssistantSurface`/边框/阴影）；工具与思考改用行式条目；空状态为单列建议行，无 2×2 卡片。

## 公开接口

| 文件 | 符号 | 说明 |
| --- | --- | --- |
| `chat_view.dart` | `ChatView({required ChatController controller, ValueChanged<String>? onSuggestion, VoidCallback? onRetry})` | 对话区根组件；消息列 `Center → ConstrainedBox(maxWidth: 720)`，padding 24，消息间留白 28；`_buildItem` 将 `ThinkingItem → ThinkingPanel`、`ToolItem → ToolCard`、其余 → `MessageTile`（D-01）；上滚超过 48px 停止贴底并显示 `gui.chat.jumpToLatest`；Ctrl+Home/End、Home/End、PageUp/PageDown 滚动；`SelectionArea` 支持跨块选择；空状态居中偏上（28 字标 + 24 w600 标题 + 单列建议行，行高 40、hairline 分隔，Key `chat-suggestion-1..4`，点击经 `onSuggestion` 回填 composer） |
| `message_tile.dart` | `MessageTile({required TranscriptItem item, bool isRunning, VoidCallback? onRetry})` | 渲染 `UserItem`（右对齐 `chatUserBubble` 气泡、圆角 14/4、无描边无阴影、12 muted meta 行）/`AssistantItem`（24 圆角字标头像 + `1t-code` meta + 直接铺画布的 `MarkdownView`，正文列 maxWidth 660）/`InfoItem`（居中 meta 行）/`ErrorItem`（左侧 3px `danger` 竖线 + 警示图标 + 标题/原因 + 重试按钮，无红卡）；复制写入剪贴板并 `SemanticsService.sendAnnouncement(tr('gui.chat.copied'))`；`ThinkingItem`/`ToolItem` 防御性委托共享组件 |
| `thinking_panel.dart` | `ThinkingPanel({required ThinkingItem item, bool? initiallyExpanded})` | 单行 32 高 meta 行（图标 + 标题 + 状态/耗时 tabular + chevron），可展开；流式展开 + 斜体 + spinner（减少动画时静态图标），完成后默认折叠并显示耗时；展开为左侧 2px 竖线 + 13 muted 文本；行 `FocusableAction` 语义 `button + expanded`，无卡片/阴影 |

共享组件：`shared/tool_card.dart` 重写为行式 `ToolCard`（单行 36 高、五状态徽标图标+文字、错误/拒绝展开为 2px 竖线 + `codeBackground` 输入/输出/diff、`tool-copy` Key、D-10 单语义 label）；`shared/code_block.dart` 为 `codeBackground` + `borderSubtle` + `radiusMd` 代码块（32 高头、复制 2s 已复制反馈、行内 `InlineCode`）；`shared/markdown_view.dart` 使用 v3 字阶（h1 18 / h2 16 / h3 15 w600）、正文 14/22、块间距 12、行内代码 `codeInlineBg`。

无私有辅助文件。

## 运行与测试

```bash
cd gui && flutter analyze lib/src/ui/features/chat lib/src/ui/shared/tool_card.dart lib/src/ui/shared/markdown_view.dart lib/src/ui/shared/code_block.dart
flutter test test/ui/chat_test.dart test/ui/chat_view_test.dart test/ui/thinking_panel_test.dart test/shared/tool_card_test.dart test/shared/markdown_view_test.dart test/shared/code_block_test.dart
dart format --set-exit-if-changed lib/src/ui/features/chat lib/src/ui/shared/tool_card.dart lib/src/ui/shared/markdown_view.dart lib/src/ui/shared/code_block.dart
```
