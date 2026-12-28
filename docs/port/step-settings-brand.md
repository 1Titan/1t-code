# Step: settings brand, links & defaults (t2-settings-brand)

Scope: `lib/settings/**` only. Goal: user-visible product name, help/feedback/docs
links and visible default strings rebranded to `1t-code`; import paths, class
names, setting keys, on-disk file names and protocol/format identifiers left as-is.

## Changed (visible text / links / defaults)

| File | Line | Old | New |
| --- | --- | --- | --- |
| `lib/settings/pages/about_page.dart` | 26–30 | repo/website from `StarPrompt.repository` (`github.com/baocode-dev/baocode`) and `https://baocode.dev` | local `repository = https://github.com/1Titan/1t-code`, `issues = …/issues`, `changelog = …/releases`; `website` and its row removed (no 1t-code site) |
| `lib/settings/pages/about_page.dart` | 62 | product name `'BaoCode'` | `'1t-code'` |
| `lib/settings/data_dir_startup.dart` | 58 | recovery window title `'BaoCode'` | `'1t-code'` |
| `lib/settings/pages/general_page.dart` | 89 | commit attribution option label `'BaoCode'` | `'1t-code'` |
| `lib/settings/pages/general_page.dart` | 1020 | context-menu entry `Open with BaoCode` | `Open with 1t-code` (matches `lib/tips/builtin_tips.dart` and the l10n description already rebranded) |
| `lib/settings/pages/stash_page.dart` | 70 | fallback stash path `~/BaoCode/Stash` | `~/1t-code/Stash` (matches `lib/stash/stash_disk_io.dart`) |
| `lib/settings/pages/accounts_page.dart` | 161–170 | GitHub token description / GitLab token name `'BaoCode'` | `'1t-code'` |

`AboutSettingsPage.repository`, `.issues`, `.changelog` are public statics;
`.issues` is still referenced by `test/settings/about_page_test.dart`.

## Defaults

- Auto-update: no setting defined in `lib/settings/**`; the default lives in
  `UpdateMode.defaultMode` (`lib/update/**`, outside this slice). `updates_page.dart`
  only renders it and writes `null` for the default. Nothing changed.
- Telemetry: no telemetry toggle/default exists in `lib/settings/**`. Nothing changed.

## Kept intentionally (identifiers / non-visible)

- `lib/settings/settings_transfer.dart`: `kind = 'baocode-settings'` and
  `fileName = 'baocode-settings.json'` — transfer-format/file-name compatibility,
  not user-visible copy (the transfer UI shows l10n strings).
- `lib/settings/pages/featured_upstreams_strip.dart`: `'baocode.dev'` in the
  upstream logomark host allowlist — technical host match, not visible text.
- `lib/settings/data_dir_service.dart`: `DataDirectoryContents.baocodeData` enum
  name and internal comments — identifier only.
- All comments mentioning BaoCode, setting keys (`chat.*`, `claudeCode.path`, …),
  `package:baocode/...` imports, class names, `lib/kernel` / `lib/l10n` files
  (other workers' scope).
- `general_page.dart` commit-attribution detail still shows
  `CommitAttribution.baoCodeCommit` (`Co-Authored-By: BaoCode <noreply@baocode.dev>`)
  from `lib/kernel/commit_attribution.dart`, outside this slice.

## Follow-up outside this slice

- `test/settings/about_page_test.dart` expects `'BaoCode'`,
  `github.com/baocode-dev/baocode`, `baocode.dev`, `…/baocode/issues`.
- `test/settings/general_context_menu_test.dart` expects `Open with BaoCode`.
