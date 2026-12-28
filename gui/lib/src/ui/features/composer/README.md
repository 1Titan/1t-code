# composer 输入区

## 职责

聊天页底部输入区（Studio Ink）：底部悬浮输入卡片（1–8 行自适应输入、思考药丸、圆角发送/停止按钮、内联错误）、
卡片上方的斜杠命令浮层（`SlashPalette`，固定行高 44、最多可见 8 项可滚动）、
紧凑思考药丸 + 菜单（`ThinkingSelector`），以及卡片下方的 Ctrl+K / `/` 提示。

## 边界

- 可依赖：`material_ui`、`application/application.dart`（`ChatController`）、`domain/domain.dart`、
  `ui/theme/theme.dart`、`ui/shared/shared.dart`、`l10n.dart`、同 feature 文件。
- 不可依赖：`infrastructure/**`、`package:one_t_code`、其他 feature 的私有符号。
- 只读令牌：全部颜色、间距、字号、动效时长来自 `context.tokens`，无字面量色值与像素魔法数。
- 不直接读写引擎：提交、停止、切换思考强度、清除错误全部经 `ChatController`。

## 公开接口

| 文件 | 公开符号 |
| --- | --- |
| `composer_bar.dart` | `ComposerBar({ChatController chat, bool disabled = false, VoidCallback? onOpenPalette, VoidCallback? onDismissError, TextEditingController? textController})` |
| `slash_palette.dart` | `SlashPalette({List<SlashPaletteItem> items, int highlightedIndex, ValueChanged<SlashPaletteItem> onSelected, ValueChanged<int>? onHighlightChanged})`、`SlashPaletteItem`、`SlashPaletteSource`、`buildBuiltinSlashItems(String query)`、`buildCustomSlashItems`、`buildSlashItems` |
| `thinking_selector.dart` | `ThinkingSelector({ThinkingOption value, ValueChanged<ThinkingOption> onSelected, bool disabled = false, bool loading = false})` |
| `_composer_views.dart` | `part of composer_bar.dart` 的私有视图扩展（卡片、输入框、圆形发送/停止按钮、错误条、底部提示） |

交互约定：Enter 发送、Shift+Enter 换行、Ctrl/Meta+Enter 发送、IME composing 期间不发送、Ctrl+K 走
`onOpenPalette`（为空时本地填入 `/`）、Ctrl+L 清空；斜杠面板打开时 ↑↓ 移动高亮、Enter/Tab 确认、Esc 关闭；
思考药丸聚焦后左右键循环切换挡位，点击打开菜单；停止按钮直接调用 `chat.cancel()`；错误关闭调用
`chat.clearCommandError()` 并触发 `onDismissError`。卡片聚焦时外圈 `focusRing` 2px（reduced motion 关闭过渡）。

## 运行与测试

```bash
cd gui && flutter analyze lib/src/ui/features/composer test/ui/composer_test.dart test/ui/composer_custom_command_test.dart test/ui/slash_palette_test.dart test/ui/thinking_selector_test.dart
cd gui && flutter test test/ui/composer_test.dart test/ui/composer_custom_command_test.dart test/ui/slash_palette_test.dart test/ui/thinking_selector_test.dart
cd gui && dart format --output=none --set-exit-if-changed lib/src/ui/features/composer test/ui/composer_test.dart test/ui/composer_custom_command_test.dart test/ui/slash_palette_test.dart test/ui/thinking_selector_test.dart
```
