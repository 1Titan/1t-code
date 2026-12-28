# Step: IDE / workspace / search 品牌改造 → 1t-code

范围：`lib/ide/**`、`lib/workspace/**`、`lib/search/**` 中用户可见的品牌名、外链与默认配置；import、类名、文件名、l10n key、命令 ID、通道名等内部标识一律保留。

## 改动清单

- `lib/workspace/window_header/about_dialog.dart`：About 对话框产品名 `BaoCode` → `1t-code`。
- `lib/ide/lsp/lsp_client.dart`：LSP `initialize` 的 `clientInfo.name` `BaoCode` → `1t-code`（对语言服务器可见）。
- `lib/ide/lsp/packs/lsp_settings_template.dart`：新建 `lsp.json` 模板注释 `BaoCode` → `1t-code`；文档外链 `github.com/baocode-dev/baocode/...` → `github.com/1Titan/1t-code/blob/main/lib/ide/lsp/packs/README.md`。
- `lib/workspace/welcome.dart`：新用户默认工作目录 `~/BaoCode` → `~/1t-code`（文档注释同步）；`welcomeHealth` 文档注释 BaoCode → 1t-code。
- `lib/workspace/session_tools.dart`：对 Agent/用户可见的工具说明中产品名 `BaoCode` → `1t-code`（`_orchestratorInstructions`、`session_list`、`session_rename` 描述）。
- `lib/workspace/workspace.dart`：`Workspace.mock()` 示例项目 `Project('baocode', '~/code/baocode')` → `Project('1t-code', '~/code/1t-code')`。

## 保留项及理由

- 命令 ID / 设置键：`baocode.explorer.undo|redo`、`baocode.git.*`、`baocode.diff.*`、`baocode.ide.*`、`baocode.workspace.create`、`baocode.remote.*`、`baocode.project.addFolder`、`baocode.localHistory.show`、`baocode/window` MethodChannel、`baocode-lsp` 虚拟 URI scheme：内部协议/配置键，改则破坏兼容。
- `BAOCODE_NATIVE_EDITOR` 环境变量 / dart-define：内部开关名。
- `lib/ide/file_service_io.dart` 临时文件前缀 `.baocode-download-`、`lib/ide/git/git_service.dart` 临时索引 `baocode-commit-index`：内部临时命名。
- `lib/workspace/welcome.dart`：`WelcomeDemo.folder = '/BAOCODE_WELCOME'` 与 `sessionId = 'baocode-welcome-demo'`：占位符需与 `assets/welcome/demo.*.json` 一致，id 为内部标识，非可见文案。
- `lib/workspace/window_controls.dart` 等文件中的 `baocode/window` 通道名：与原生端一致。
- 代码注释中的 “BaoCode's own …” 说明（`explorer_excludes.dart`、`git_repository.dart`、`ide_git_*_dialog.dart`、`ide_debug_host.dart`、`ide_modal.dart`、`editor_launcher.dart`、`workspace.dart` 等）：非用户可见，未改。
- `showAboutBaoCode` / `_AboutBaoCodeDialog` / `l10n.menuAboutBaoCode` 等标识符与 l10n key：按约定保留。

## 需后续同步（不在本 slice）

- 测试断言旧文案：`test/workspace/orchestrator_session_bridge_test.dart`（含 `BaoCode Orchestrator Mode is active`）、`test/workspace/session_tools_test.dart`（`isNot(contains('BaoCode Orchestrator Mode is active'))` 仍能过，但可同步）。
- `assets/welcome/demo.*.json` 若含 BaoCode 文案需由资源/演示归属方处理（本次 grep 命中未含）。
