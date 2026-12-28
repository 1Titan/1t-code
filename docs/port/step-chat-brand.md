# step-chat-brand — 对话界面层品牌/外链/文案改造

范围：`lib/chat/**`（仅用户可见品牌/文案；界面结构、主题、类名、文件名、l10n key、`package:baocode/` 均未改动）。

## 改动清单

| 文件:行 | 旧 | 新 |
| --- | --- | --- |
| `lib/chat/widgets/bao_wordmark.dart:3` | 注释 `BaoCode's mark...` | `1t-code's mark...` |
| `lib/chat/widgets/bao_wordmark.dart:17` | Semantics `label: 'BaoCode'` | `label: '1t-code'` |
| `lib/chat/widgets/bao_wordmark.dart:44-52` | 字形表 `B/A/O/C/D/E`，`_word = 'BAOCODE'` | 字形表 `1/T/-/C/O/D/E`，`_word = '1T-CODE'`（仍 7 字符，布局尺寸不变） |
| `lib/chat/widgets/reply_image.dart:500` | 注释 `Subtle BaoCode mark...` | `Subtle 1t-code mark...` |
| `lib/chat/widgets/reply_image.dart:515` | 复制回复图片右下角水印文字 `'BaoCode'` | `'1t-code'` |
| `lib/chat/chat_session.dart:65` | 手机端系统提醒 `...from the BaoCode app...` | `...from the 1t-code app...` |
| `lib/chat/chat_session.dart:74` | 桌面端系统提醒 `...in the BaoCode desktop app...` | `...in the 1t-code desktop app...` |
| `lib/chat/chat_session.dart:1745-1747` | 仅匹配 note 中的 `BaoCode Orchestrator` | 兼容匹配 `BaoCode Orchestrator` 或 `1t-code Orchestrator`（避免编排层改名后重复注入提醒） |
| `lib/chat/reply_suggestions.dart:29` | 提示词 `...turned them on in BaoCode.` | `...in 1t-code.` |
| `lib/chat/reply_suggestions.dart:72` | 提示词 `...turned them off in BaoCode.` | `...in 1t-code.` |

## 保留项

- 类名/文件名：`BaoWordmark`、`BaoCodeLogo`（`lib/icons/brand_logos.dart` 引用）、`_WordmarkPainter`、`bao_wordmark.dart`、`reply_image.dart` 未改名。
- 内部协议/路径常量：`lib/chat/composer/file_drop.dart` 的 `MethodChannel('baocode/drop')`、`baocode/drop.$viewId`；`lib/chat/composer/remote_drops.dart` 的 `/tmp/baocode-drops`、`AppData/Local/Temp/baocode-drops`（与原生端/跨端约定一致，不可单方面改）。
- 调试标签：`lib/chat/chat_find.dart:63` `'BaoCode chat find'`、`lib/chat/chat_history_view.dart:248` `'BaoCode chat selection'`（`debugLabel`，非用户可见）。
- 内部代码注释中提及 BaoCode 的位置（`chat_screen.dart:1360/1862`、`chat_session.dart:56`、`composer/*.dart`、`selection/chat_selection.dart`、`side_panel/file_open.dart`、`widgets/agent_message_block.dart`、`widgets/selectable_token.dart`）未改。
- 用户可见文案来自 l10n arb 的条目（欢迎语、帮助/反馈/关于等）未在 `lib/chat` 中硬编码，由 l10n arb 代理负责；`lib/chat` 中未发现硬编码的 baocode.dev / 帮助反馈外链。
- 测试引用（`test/chat/reply_image_test.dart` 仅测试名含 BaoCode；`test/chat/orchestrator_mode_picker_test.dart` 断言编排层 note 文本，属 `lib/orchestrator` 范围）未改动。

## 校验

`dart analyze lib/chat/widgets/bao_wordmark.dart lib/chat/widgets/reply_image.dart lib/chat/chat_session.dart lib/chat/reply_suggestions.dart`：仅 2 条既有的 `flutter/material.dart` 弃用 info，无错误/警告。
