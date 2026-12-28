# chat（对话区）

## 职责

渲染对话记录：820px 居中消息列、自动贴底与「跳到最新」、键盘滚动、hero 空状态与 2×2 示例卡片、消息条目（user/assistant/info/error）、工具调用卡片与可折叠思考过程面板。数据来自 `ChatController`（`items`、`isRunning`、`retry`），本目录不持有业务状态。

## 边界

- 可依赖：`material_ui`、`application/application.dart`、`domain/domain.dart`、`ui/theme/theme.dart`、`ui/shared/shared.dart`、`l10n.dart`、`flutter/services.dart`、`flutter/semantics.dart`。
- 不可依赖：`infrastructure/`、`package:one_t_code`、其他 feature 的私有符号。
- 颜色、间距、字号、圆角、动效全部取 `context.tokens`；文案全部经 `tr('gui.chat.*')`。
- 加载/错误/禁用/部分失败等外壳级状态由 `shell` 负责；`ChatView` 覆盖空/有内容/运行中三态。

## 公开接口

| 文件 | 符号 | 说明 |
| --- | --- | --- |
| `chat_view.dart` | `ChatView({required ChatController controller, ValueChanged<String>? onSuggestion, VoidCallback? onRetry})` | 对话区根组件；消息列 `Center → ConstrainedBox(maxWidth: 820)`，左右 padding 24；`_buildItem` 将 `ThinkingItem → ThinkingPanel`、`ToolItem → ToolCard`、其余 → `MessageTile`（修复 D-01）；上滚超过 48px 停止贴底并显示 `gui.chat.jumpToLatest`；Ctrl+Home/End、Home/End、PageUp/PageDown 滚动；`SelectionArea` 支持跨块选择；空状态 hero（heroSurface 圆底图标 + display 标题）与 2×2 示例卡片（Key `chat-suggestion-1..4`）经 `onSuggestion` 回填 composer，hover 抬升 + overlayHover |
| `message_tile.dart` | `MessageTile({required TranscriptItem item, bool isRunning, VoidCallback? onRetry})` | 渲染 `UserItem`（右对齐 `chatUserBubble` 气泡、圆角 16/4、meta 行时间/角色/附件/复制）/`AssistantItem`（28px 头像 + `1t-code` 名称 + `chatAssistantSurface` 卡片含 `MarkdownView`）/`InfoItem`/`ErrorItem`；复制按钮写入剪贴板并 `SemanticsService.sendAnnouncement(tr('gui.chat.copied'))`；`ThinkingItem` 委托 `ThinkingPanel`，`ToolItem` 防御性委托 `ToolCard` |
| `thinking_panel.dart` | `ThinkingPanel({required ThinkingItem item, bool? initiallyExpanded})` | r12 `surfaceRaised` 卡片：流式展开 + 弱化斜体 + spinner（减少动画时静态图标），完成后默认折叠并显示耗时 `formatDuration`；头部 `FocusableAction` 语义 `button + expanded`（`ExcludeSemantics` 避免重复朗读） |

无私有辅助文件。

## 运行与测试

```bash
cd gui && flutter analyze lib/src/ui/features/chat test/ui
flutter test test/ui/chat_test.dart
dart format --output=none --set-exit-if-changed lib/src/ui/features/chat test/ui
```
