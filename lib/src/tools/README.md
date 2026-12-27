# tools

内置工具实现与工具注册表。

- `tool.dart`：`Tool`/`BaseTool`/`ToolContext`/`ToolRegistry`、JSON Schema 子集校验与进度回调 `onProgress`。
- `file_tools.dart`：`Read`（支持 `include_hash`）、`Write`（逐行写入并回调进度）、`Edit`、`MultiEdit`、`NotebookEdit`、`Glob`、`Grep`。
- `precise_edit.dart`：精准编辑子系统——`LineIndex` 行号到字节偏移缓存、`PreciseEditEngine.editRange` 按行号 + 可选 sha256 校验直接替换，`PreciseEditTool` 作为 `PreciseEdit` 工具注册。
- `comment_lint.dart`：垃圾注释检测（装饰性分隔注释、复述代码注释、被注释掉的代码），Write / Edit / MultiEdit / PreciseEdit 写入前统一校验并在违规时拒绝写入。
- `shell_tool.dart` / `background.dart`：`Bash`（含后台运行）、`BashOutput`、`KillShell`。
- `web_tools.dart` / `misc_tools.dart` / `builtin.dart`：`WebFetch`、`WebSearch`、`TodoWrite`、`Task`、`Skill`、`AskUserQuestion` 与 `buildBuiltinRegistry()`。
