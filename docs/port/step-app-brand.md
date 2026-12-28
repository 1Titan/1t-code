# Step: app shell & kernel brand strings (t2-app-brand)

Scope: `lib/main.dart`, `lib/workbench.dart`, `lib/kernel/**` (excluding
`lib/kernel/commit_attribution.dart` and `lib/kernel/plugins/plugin_registry.dart`).
Goal: user-visible product name `BaoCode` → `1t-code`. Import paths, class names,
command ids, URI schemes, MCP server names and other identifiers are left as-is.

## Changed (visible text / User-Agent)

| File | Line | Old | New |
| --- | --- | --- | --- |
| `lib/main.dart` | 1289 | window title `'BaoCode'` | `'1t-code'` |
| `lib/kernel/claude_code/claude_code_kernel.dart` | 4428 | `Claude Code is older than BaoCode needs.` | `Claude Code is older than 1t-code needs.` |
| `lib/kernel/claude_code/claude_core_setting.dart` | 40 | `No model to run on: BaoCode's own core runs on...` | `No model to run on: 1t-code's own core runs on...` |
| `lib/kernel/plugins/kernel_plugin_manager_io.dart` | 1168 | `A newer version of "..." requires BaoCode ...` | `... requires 1t-code ...` |
| `lib/kernel/plugins/plugin_installer.dart` | 257, 402 | `Plugin "..." requires BaoCode <version> or newer` | `... requires 1t-code <version> or newer` |
| `lib/kernel/plugins/plugin_installer.dart` | 553, 924 | User-Agent `baocode-ide` | `1t-code-ide` |
| `lib/kernel/plugins/plugin_skill.dart` | 16–330 (17 lines) | generated plugin skill prose/marker (`Written by BaoCode`, `Building BaoCode Plugins`, etc.) | `1t-code` |
| `lib/kernel/plugins/plugin_tools.dart` | 90–169 (8 descriptions) | tool descriptions `installed BaoCode plugin` etc. | `installed 1t-code plugin` etc. |

## Kept intentionally (identifiers / non-visible)

- `package:baocode/...` imports, `BaoCodeApp` / `_BaoCodeAppState` class names.
- `lib/workbench.dart`: command ids `baocode.chat.plugins`, `baocode.chat.customize`,
  `baocode.stash.show`; `baocode://activate`, `baocode://file/…` URI schemes;
  comments only otherwise.
- `lib/kernel/claude_code/claude_sdk_tools.dart`: MCP server name `'baocode'`
  (`mcp__baocode__*` tool namespace).
- `lib/kernel/plugins/plugin_skill.dart`: skill name `'baocode-plugins'`,
  `mcp__baocode__plugin_*` tool names, `~/baocode-plugins/<id>` example path,
  `baocode.*` package.json manifest keys, `@baocode/kernel-sdk` /
  `@baocode/kernel-acp` npm package names.
- `lib/kernel/plugins/plugin_manifest.dart`, `plugin_tools_io.dart`: manifest
  schema key names in validation errors (`baocode.cli.binary`, `baocode.type`, …)
  and default package name `@baocode/kernel-$id`.
- `lib/kernel/plugins/plugin_source.dart`: `baocode-dev/baocode` GitHub repo check.
- `lib/kernel/plugins/kernel_plugin_manager_io.dart` 496: legacy
  `github:baocode-dev/baocode` migration URL.
- `lib/kernel/claude_code/claude_code_kernel.dart`: hook names
  `baocode-before-edit` / `baocode-after-edit` and request ids `baocode-<n>`.
- `lib/kernel/claude_code/control_channel.dart` & `plugin_claude_transport.dart`:
  `baocode-<n>` request-id prefix and its `startsWith('baocode-')` check.
- `lib/kernel/claude_code/claude_onboarding_io.dart`: temp dir prefix
  `.baocode-onboarding-`.
- `lib/kernel/codex/codex_kernel.dart`: `clientInfo.name = 'baocode'` protocol
  client identifier.
- `lib/kernel/plugins/bun_runtime.dart`, `plugin_runtime_assets.dart`,
  `plugin_mcp_config.dart`: env var names `BAOCODE_BUN_PATH`,
  `BAOCODE_KERNEL_HOST_DIR`, `BAOCODE_PLUGIN_ROOT`.
- `lib/kernel/plugins/plugin_installer.dart` / others: `commit_attribution.dart`
  and `plugin_registry.dart` excluded (owned by other workers).
- All doc comments mentioning BaoCode left untouched (not user-visible).
