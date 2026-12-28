# composer 输入区

## 职责

聊天页底部输入区（Studio Ink v3 单层容器）：与消息列同宽（`maxWidth 720`）水平居中，
唯一一层边框（`surface` 底 + 1px `borderHairline`，聚焦切 2px `inputBorderFocus`，圆角
`radiusLg` 14，零阴影叠层）、1–8 行无框多行输入、工具栏（扁平「＋ /」命令触发、扁平思考按钮
`思考 · 中 ▾`、窄宽隐藏的快捷键提示、36px 圆形发送/停止按钮）、内联错误条与卡片下
单行合并快捷键提示。

斜杠命令浮层 `SlashPalette`：`surfaceRaised` + `shadowLg` + 圆角 14（普通主题无描边，高对比
主题零阴影 + `borderOverlay` 2px 边框），固定行高 40、最多可见 8 项（最大高 328）可滚动，
选中行 `rowSelected` + 左 2px `primary` 竖条；来源标签仅 Custom/Skill 显示。
`ThinkingSelector` 为无描边扁平按钮 + 菜单（`surfaceRaised` + `shadowMd`）。

## 文件

| 文件 | 内容 |
| --- | --- |
| `composer_bar.dart` | `ComposerBar` 状态、键盘/斜杠/提交逻辑；声明 parts |
| `_composer_views.dart` | 卡片、输入框、工具栏、错误条、底部合并提示 |
| `_composer_widgets.dart` | `_ToolbarTrigger` 扁平触发按钮、`_SendButton` 圆形发送/停止 |
| `slash_palette.dart` | `SlashPalette`、`SlashPaletteItem`、`SlashPaletteSource`、`buildBuiltinSlashItems`、`buildCustomSlashItems`、`buildSlashItems` |
| `_slash_tiles.dart` | 斜杠面板行、选中竖条、来源标签、空结果占位 |
| `thinking_selector.dart` | `ThinkingSelector` 扁平按钮 + 菜单 |

## 边界

- 可依赖：`material_ui`、`application/application.dart`（`ChatController`）、`domain/domain.dart`、
  `ui/theme/theme.dart`、`ui/shared/shared.dart`、`l10n.dart`、同 feature 文件。
- 不可依赖：`infrastructure/**`、`package:one_t_code`、其他 feature 的私有符号。
- 只读令牌：全部颜色、间距、字号、圆角、动效时长来自 `context.tokens`，无字面量色值。
- 不直接读写引擎：提交、停止、切换思考强度、清除错误全部经 `ChatController`。
- 工具栏「＋ /」触发按钮不进入 Tab 序列（保持既有焦点顺序：输入框 → 思考按钮 → 主区），
  键盘用户通过 `/` 或 Ctrl+K 打开命令；鼠标与读屏可通过语义 `onTap` 激活。

## 公开接口

| 文件 | 公开符号 |
| --- | --- |
| `composer_bar.dart` | `ComposerBar({ChatController chat, bool disabled = false, VoidCallback? onOpenPalette, VoidCallback? onDismissError, TextEditingController? textController})` |
| `slash_palette.dart` | `SlashPalette({List<SlashPaletteItem> items, int highlightedIndex, ValueChanged<SlashPaletteItem> onSelected, ValueChanged<int>? onHighlightChanged})`、`SlashPaletteItem`、`SlashPaletteSource`、`buildBuiltinSlashItems(String query)`、`buildCustomSlashItems`、`buildSlashItems` |
| `thinking_selector.dart` | `ThinkingSelector({ThinkingOption value, ValueChanged<ThinkingOption> onSelected, bool disabled = false, bool loading = false})` |

保留 Keys：`composer-card`、`composer-input`、`composer-send`、`composer-error`、
`composer-error-dismiss`、`composer-hints`、`composer-palette-hint`、`thinking-dropdown`、
`thinking-menu`、`thinking-option-*`、`slash-palette`、`slash-tile-*`、`slash-tile-bar-*`。

交互约定：Enter 发送、Shift+Enter 换行、Ctrl/Meta+Enter 发送、IME composing 期间不发送、Ctrl+K 走
`onOpenPalette`（为空时本地填入 `/`）、Ctrl+L 清空；斜杠面板打开时 ↑↓ 移动高亮、Enter/Tab 确认、Esc 关闭；
思考按钮聚焦后左右键循环切换挡位，点击打开菜单；停止按钮直接调用 `chat.cancel()`；错误关闭调用
`chat.clearCommandError()` 并触发 `onDismissError`。

## 运行与测试

```bash
cd gui && flutter analyze lib/src/ui/features/composer test/ui/composer_test.dart test/ui/composer_custom_command_test.dart test/ui/slash_palette_test.dart test/ui/thinking_selector_test.dart
cd gui && flutter test test/ui/composer_test.dart test/ui/composer_custom_command_test.dart test/ui/slash_palette_test.dart test/ui/thinking_selector_test.dart
cd gui && dart format --output=none --set-exit-if-changed lib/src/ui/features/composer test/ui/composer_test.dart test/ui/composer_custom_command_test.dart test/ui/slash_palette_test.dart test/ui/thinking_selector_test.dart
```
