# wm-l10n：工作模式与 GitHub 更新 l10n 文案

结论：在 `lib/l10n/app_{en,zh,vi}.arb` 成对新增 6 个 key（工作模式 5 个 + 更新来源 1 个），改写 3 条更新相关文案指向 GitHub Releases；`flutter gen-l10n` 退出码 0，生成 `app_localizations*.dart`；三语 key 数量一致（各 4433 个，无缺失）。

## 新增 key（三语）

| key | en | zh | vi |
|---|---|---|---|
| `workModeName` | Work | 工作模式 | Làm việc |
| `workModeDescription` | Optimized for PPT decks: inspect, edit, then render and check the layout. | 针对 PPT 演示文稿优化：先看再改，渲染核对版式。 | Tối ưu cho bộ trình chiếu PPT: xem trước, chỉnh sửa rồi kết xuất và kiểm tra bố cục. |
| `workModePptToolHint` | In work mode, inspect the deck first, edit it, then render and check each slide. | 工作模式下先检查演示文稿，再修改，最后渲染核对每一页。 | Trong chế độ làm việc, hãy kiểm tra bộ trình chiếu trước, chỉnh sửa rồi kết xuất và kiểm tra từng trang. |
| `workModeSwitchedTo` | Switched to Work mode (PPT) | 已切换到工作模式（PPT） | Đã chuyển sang chế độ làm việc (PPT) |
| `workModeSwitchedBack` | Switched back to Coding mode | 已切回编程模式 | Đã chuyển lại chế độ lập trình |
| `updateGitHubSource` | Updates come from GitHub Releases. | 更新来自 GitHub Releases。 | Bản cập nhật đến từ GitHub Releases. |

说明：`workModeSwitchedTo`/`workModeSwitchedBack` 为状态栏短提示，chat 层当前未引用（保留备用）；`workModePptToolHint` 为可选提示，未引用不影响。`cmdChatOpenModePicker` 等既有命令 key 未修改。

## 修改的既有 key

| key | en | zh | vi |
|---|---|---|---|
| `updatesSettingsDescription` | 1t-code checks for new versions on GitHub Releases (github.com/1Titan/1t-code). | 1t-code 会从 GitHub Releases（github.com/1Titan/1t-code）检查新版本。 | 1t-code kiểm tra phiên bản mới trên GitHub Releases (github.com/1Titan/1t-code). |
| `updateManual` | 1t-code can't update itself here ({reason}). Download the new version from GitHub Releases: github.com/1Titan/1t-code/releases. | 1t-code 无法在当前位置自动更新（{reason}），请从 GitHub Releases 下载新版本：github.com/1Titan/1t-code/releases。 | Không thể tự cập nhật 1t-code ở đây ({reason}). Hãy tải phiên bản mới từ GitHub Releases: github.com/1Titan/1t-code/releases. |
| `updateUnfinished` | 1t-code {version} wasn't installed: this is still {current}. Try again from Settings > Updates, or download it from GitHub Releases: github.com/1Titan/1t-code/releases. | 1t-code {version} 没有装上，当前仍是 {current}。可以在“设置 → 更新”里重试，或者从 GitHub Releases 下载安装：github.com/1Titan/1t-code/releases。 | Chưa cài đặt 1t-code {version}; phiên bản hiện tại vẫn là {current}. Hãy thử lại tại Cài đặt > Cập nhật hoặc tải từ GitHub Releases: github.com/1Titan/1t-code/releases. |

占位符保持不变（`{reason}` / `{version}` / `{current}`），仅改写措辞并明确 GitHub Releases 来源。en 模板为新增 key 补充了 `@` 描述元数据。

## 验证

- `node` 校验三份 arb 为合法 JSON，顶层非 `@` key 各 4433 个，双向无差集。
- `flutter gen-l10n` 退出码 0；生成的 `app_localizations.dart` 及 `_en/_zh/_vi.dart` 包含全部 6 个新 getter 与改写后的文案。
- `flutter analyze lib/l10n`：0 error（仅 1 条既有 `GlobalMaterialLocalizations` deprecation info，位于生成的 app_localizations.dart:90）。
- `flutter test test/l10n`：3/3 通过；`flutter test test/l10n_test.dart`：23/23 通过（含 ARB key 一致、翻译非空、模式不翻译等）。
- 未改 `lib/chat/**`、`lib/kernel/**` 等代码；`command_titles.dart` 无需改动。
