# Step analyze-fix：编译守卫与错误修复

范围：并行改造期间持续运行 `flutter pub get && flutter analyze`，修复由并行改动引入的真实编译错误与 warning；上游原有的 `deprecated_member_use` info 不处理。

## 轮次与结果

| 轮次 | 错误 | 警告 | 非弃用 info | 弃用 info（`flutter/material.dart` 等） | 说明 |
| --- | --- | --- | --- | --- | --- |
| 1 | 0 | 0 | 0 | 669 | 初始全量扫描，无编译错误 |
| 2 | 0 | 1 | 0 | 670 | `lib/update/update_controller.dart:182` 出现 `unnecessary_non_null_assertion` |
| 3 | 1 | 1 | 1 | 669 | `lib/channel/channel_setup.dart:326` 出现 const 求值错误；`update_controller.dart:179` 出现 `unnecessary_null_comparison`；`update_controller.dart:43` 出现 `unnecessary_brace_in_string_interps` |
| 4 | 0 | 0 | 1 | 669 | 修复后复查，仅剩 `update_controller.dart:43` info |
| 5（终） | 0 | 0 | 0 | 669 | 最终复查通过：0 error / 0 warning，仅剩上游 `deprecated_member_use` info |

## 修复清单

- `lib/update/update_controller.dart:182`（第二轮）：`openUrl(notesUrl!)` → `openUrl(notesUrl)`。`hasNotes` 已保证 `notesUrl != null`，Dart 流分析已将其提升为非空，`!` 多余。
- `lib/update/update_controller.dart:179`（第三轮）：并行改动追加的 `if (hasNotes && notesUrl != null)` 中 `notesUrl != null` 恒真（同上提升），改回 `if (hasNotes)`。
- `lib/update/update_controller.dart:43`（第三轮）：`'${root}${...}'` → `'$root${...}'`，去掉多余花括号。
- `lib/channel/channel_setup.dart:326`（第三轮）：`static const configured = pageUrl.isNotEmpty && zhPageUrl.isNotEmpty && lookUpBase.isNotEmpty;` → `pageUrl != '' && zhPageUrl != '' && lookUpBase != ''`。Dart const 表达式不能调用 `String.isNotEmpty`，改为 const 可求值的等值比较，语义不变（三个 URL 均为空字符串常量，`configured` 仍为 `false`）。

## 剩余项

- 0 error、0 warning。
- 669 条 info 均为 Flutter 3.47+ 的 `deprecated_member_use`（`package:flutter/material.dart` / `GlobalMaterialLocalizations` / `GlobalCupertinoLocalizations` 弃用提示），属上游既有提示，按约定不处理。
