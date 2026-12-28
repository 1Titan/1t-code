# BaoCode → 1t-code 移植侦察：编辑器 / IDE / 工作区 / 终端 / 搜索 / 扩展 / LSP

源仓库：`D:\31702\baocode`（只读侦察）。所有路径相对源仓库根。

## 1. 文件清单

| 模块 | 文件数 | 行数 | 职责 | 关键入口 |
|---|---|---|---|---|
| `packages/bao_editor`（含测试/资源/native） | 1082（lib Dart 179） | 207,642（lib 85,179） | Monaco v0.57.0 / VS Code `6a598d4a` 的 Dart 移植：piece-tree 文档模型、Monarch+TextMate 高亮（Oniguruma native）、主题、按键、补全/提示/诊断/折叠/多光标/diff 模型、Flutter 自绘 `EditorSurface`/`DiffEditor`/minimap | `lib/monaco/flutter/editor_surface.dart`、`editor_document_model.dart`、`diff_editor.dart`、`lib/textmate/textmate_syntax.dart`、`hook/build.dart` |
| `packages/bao_markdown` | 25（lib 15） | 13,781（lib 10,819） | 所见即所得（源码即文本）Markdown 编辑器，仅按需构建行；供 stash、Markdown 预览页、聊天输入使用 | `lib/bao_markdown.dart` → `src/editor/md_editor.dart`（`MarkdownEditor`）、`md_controller.dart`、`md_blocks/inline/table` |
| `packages/bao_xterm` | 144（lib 84） | 50,070（lib 25,180） | xterm.js `c58ea36`（6.1.0-beta.304）无界面内核纯 Dart 移植：parser、InputHandler、Buffer/CircularList/reflow、unicode11/graphemes、search addon、webgl addon 的自绘字形表；无 Flutter 依赖 | `lib/common/`、`lib/headless/`、`lib/addons/{addon_search,addon_unicode11,addon_unicode_graphemes,addon_webgl}` |
| `packages/bao_pty` | 11（lib 5） | 1,227（lib 516） | 伪终端进程：macOS/Linux `forkpty`（C + build hook）；Windows 委托 `bao_conpty` | `lib/bao_pty.dart`、`lib/src/pty_io.dart`、`native/bao_pty.c`、`hook/build.dart` |
| `packages/bao_conpty` | 6（lib 3） | 1,278（lib 1,048） | Windows ConPTY，纯 `dart:ffi` 调 kernel32（无原生库、无 hook），独立成包供远程服务端复用 | `lib/bao_conpty.dart` → `lib/src/windows_pty.dart`、`pty_types.dart` |
| `lib/ide` | 301 Dart | 121,655 | 应用层 IDE：编辑器接入、Explorer、标签/面包屑/状态栏/命令面板/快速打开、查找、diff、Git 全部 UI+服务、终端 UI、LSP 客户端与管理器、Markdown 预览、workbench 贡献注册 | `ide_workspace.dart`、`ide_editor.dart`、`ide_code_editor.dart`、`ide_code_diff.dart`、`ide_explorer.dart`、`terminal/`、`lsp/`、`lsp_ui/`、`git/` |
| `lib/workspace` | 46 | 22,253 | 多聊天/多项目窗口工作区（聊天网格、侧栏、会话工具、编辑器启动器、多根项目） | `workspace.dart`、`project_workspace.dart`、`editor_launcher.dart`、`session_tools.dart` |
| `lib/search` | 5 | 1,294 | 会话/Claude 历史搜索（非代码搜索）；代码搜索在 `lib/ide/search` | `conversation_search.dart`、`search_palette.dart` |
| `lib/extensions` | 23 | 7,237 | VS Code 扩展管理：安装/卸载/更新 VSIX、Open VSX 画廊、manifest 解析、能力分析（仅主题）、**无扩展宿主/不执行扩展代码** | `ui/extensions_view.dart`、`gallery/extension_management_backend.dart`、`vsix/extension_manifest.dart`、`capabilities/capability_analysis.dart` |
| `lib/customize` | 18 | 12,024 | Claude Code 定制：skills/subagents/commands/rules/CLAUDE.md/memory/MCP/hooks/plugins 的读写与 UI | `customization_store.dart`、`customizations.dart`、`customize_view.dart`、`agent_plugins_pane.dart` |
| `lib/bash_exe` | 4 | 913 | Windows 专用：下载/更新 “BaoCode Bash”（GitHub `baocode-dev/bash-exe`）作为 agent 的命令行 shell | `bao_bash.dart`、`bao_bash_io.dart`、`bao_bash_view.dart` |
| `assets/lsp` | 4 | 0 代码（192 KB 数据） | LSP 目录与安装源 | `languages.json`（Helix `languages.toml` @ `ba40e54`）、`mason-registry.json`（mason `2026-09-29-glass-hat`）、两份 LICENSE |
| `lib/language*` | — | — | 无此目录；LSP 全在 `lib/ide/lsp`、`lib/ide/lsp_ui`，远程实现 `packages/bao_remote/lib/src/{server/lsp*,lsp/install}` |

相关远程层（虽不在文件所有权内，但 IDE 透明依赖）：`packages/bao_remote`（headless 服务端 `dart compile exe`，经单条 SSH 提供文件/Git/搜索/终端/LSP/Claude，`lib/src/server/remote_server.dart`）与 `lib/remote/remote_services.dart`（`RemoteIdeFileService implements IdeHostFiles, IdeRangeFiles, IdeEncodedFiles`）。

## 2. 编辑器能力

### 2.1 渲染方式
- **自绘 `EditorSurface`**：`bao_editor/lib/monaco/flutter/editor_surface.dart` 实现 `TextInputClient`（`TextInput.attach`，不是 Flutter `TextField`），键盘/IME 走 `TextInputWindow`（围绕光标开窗）；绘制由 `viewport_layout.dart` + `editor_view_painters.dart` 用 `TextPainter` 精确度量 + `CustomPaint`，固定行高虚拟化（不换行时）；换行模式全量布局。`--dart-define=BAOCODE_NATIVE_EDITOR=false` 可回退 Flutter `TextField`（`lib/ide/ide_editor.dart`、`nativeEditorEnabled`）。
- **文档模型**：`editor_document_model.dart` 包装 piece-tree，保留 BOM、混合 EOL、UTF-16 偏移与独立 undo 历史；`IdeWorkspace` 以它作为每文档的真实文本/保存基线（`ide_workspace.dart:48 IdeDocument`）。PER `PORTING.md` 尚未对接上游 `TextModel`/`EditStack`，自绘层 undo 有偏差。
- **高亮**：双引擎——Monarch（`assets/monaco/languages/`：86 个 grammar 变体、89 项注册，按扩展名/文件名/首行识别；`flutter/monaco_syntax.dart` 时间片+前缀/收敛后缀复用）；TextMate（`assets/textmate/grammars/*` 约 40+ 语言 + 主题，`lib/textmate/textmate_syntax.dart` 后台 worker isolate，Oniguruma 正则经 FFI native asset `bao_onig`）。语义 token 叠加来自 LSP（`lsp_ui/semantic_tokens.dart`）。
- **主题**：Monaco 四套内置 + VS Code 主题 plist/json 解析（`lib/monaco/vs/workbench/services/themes/`、`lib/ide/ide_color_theme_picker.dart`）；应用主题服务经 `TextMateThemeSource` 注入。
- **Minimap**：`flutter/editor_minimap.dart`（`EditorMinimapPainter`，块式 minimap，按行缓存 chunk），开关 `lib/ide/editor_minimap_setting.dart`。
- **多光标/列选择**：Monaco `contrib/multicursor`、`cursorColumnSelection` 移植；已知偏差：多光标重叠编辑丢弃后者、IME 组字跨副光标不支持、字符串/注释上下文用行扫描（PARITY.md）。
- **查找/替换**：编辑器内 `ide_find_widget.dart`/`ide_code_find.dart`（大小写、全词、正则、上下个、单/全部替换，999 匹配上限）；文档内搜索 `piece_tree_search.dart`。终端/面板各有 find。
- **Diff 视图**：`flutter/diff_editor.dart` + `diff_editor_model.dart` + `lib/monaco/vs/editor/common/diff/`；应用层 `lib/ide/ide_code_diff.dart`（并排/内联、hunk 导航、agent 修改/暂存 hunk `ide_agent_edits.dart`、Git 行变更 `git/git_line_changes.dart`、blame `git/git_blame.dart`）。
- **只读/预览**：`EditorPreview`（预览标签 `workbench.editor.enablePreview`）、图片预览 `ide_image_preview.dart`、`FileView` 插件式视图 `file_views.dart`（stash 等），二进制/超大文件保护（`IdeBinaryFileException`/`IdeFileTooLargeException` + force Open Anyway）。
- **LSP 编辑器功能**（`lsp_ui/editor_language_session.dart` + `lib/ide/ide_editor_features.dart`）：补全（suggest widget、snippet parser/session、resolve、commit chars）、hover（markdown）、跳转定义/类型/实现/引用（面板非 peek）、签名帮助、重命名（未打开文件开为 dirty tab）、格式化（最小编辑一步 undo）、code actions（lightbulb/⌘.）、inlay hints、CodeLens、inline completion ghost text、诊断波浪线 + Problems 面板 + F8 跳转、文档符号/大纲/面包屑、语义 token。
- **明确未做**（PARITY.md）：sticky scroll、glyph widgets、peek、source actions/colors/links 来自服务器、服务端折叠、word-distance 排序、嵌套 snippet、完整增量 viewport（仍遍历所有行算 row 坐标）。

### 2.2 工作台（VS Code 式）
- 布局：`ide_columns.dart`/`ide_panes.dart`/`ide_layout.dart`（侧栏/编辑器/聊天辅助栏/下方面板 splitview 及 snap 规则）；`ide_tab_bar.dart`、`tab_reorder.dart`、`tab_strip_scroll.dart`、`ide_breadcrumbs.dart`、`ide_status_bar.dart`、`ide_command_center.dart`、`ide_quick_open.dart`（⌘P `path:line` + 文件索引 `file_index_store.dart` 后台 isolate）、`ide_quick_input.dart`（⌘⇧P 命令面板）、`ide_menu.dart`、`ide_notifications.dart`、`ide_welcome.dart`、`ide_hover.dart`。
- 新架构 glue：`lib/ide/workbench/`（`contributions/` 按领域注册命令/菜单/按键/上下文键，`parts/` activity bar/side bar/panel/grid/sash/status bar/title bar，`services.dart`、`workspace_binding.dart`）与 `lib/ide/services/`（editors/explorer/layout/language/problems/terminal_view/search_view/scm_service/markdown_preview/debug_view/history…）。
- 文件树：`ide_explorer.dart`（3273 行，多根、折叠、图标、拖放、重命名/新建/删除、紧凑文件夹 `explorer_compact_folders.dart`、排除 `explorer_excludes.dart`、历史 `explorer_history.dart`、键盘导航）。
- 标签页：`ide_tab_bar.dart` + `IdeDocument`（dirty、预览、固定、diff/媒体/虚拟文档、未命名文件、编码/EOL、tail 跟踪）；`ide_workspace.dart` 管理打开/保存并发（expectedText 冲突检测）、自动保存（`services/auto_save.dart`）、本地历史（`ide_local_history.dart`）、崩溃恢复。
- 编码：`file_encoding.dart`（UTF-8/BOM/UTF-16/GBK/GB18030/Shift-JIS/Big5 等自动探测，表由 `tool/generate_encoding_tables.py` 生成）。

### 2.3 Git 集成
- **系统 `git` CLI**（非 libgit2）：`lib/ide/git/git_service.dart`（status/add/restore/checkout/commit/log/show/blame/fetch/pull/push/refs，`GIT_TERMINAL_PROMPT=0` 无凭据弹窗），执行器 `packages/bao_remote/lib/src/git/git_runner.dart`（`Process.run('git')`）。注意注释称“no stash”，但 UI 有 `ide_git_stash_view.dart`（部分实现）。
- 模型与 UI：`git_model.dart`、`git_repository.dart`、`repository_scan.dart`、`services/scm_service.dart` + `services/git_changes.dart`、`ide_scm_view.dart`（4196 行）、`ide_git_commit_panel.dart`（3091 行）、`ide_git_log_view.dart`（5337 行，需 `git log --graph` + `git_log` 解析，含 graph painter）、分支弹窗、clone/merge/rebase/push/remotes/stash/timeline 视图、`git_partial.dart`（hunk 暂存）、changelists、annotations、`scm_host.dart`（本地/远程抽象）。

### 2.4 文件监听
- 本地：`watchDirectory`（`bao_remote/lib/src/files/recursive_watch.dart`：mac/Linux/Windows 用 `Directory.watch(recursive:)`，Linux 逐目录 inotify 并上报上限）；项目文件枚举 `local_files.dart` + `git_ignore.dart`（honor `.gitignore`）。
- IDE：`IdeWorkspace` 订阅 `watchFolder`（`ide_workspace.dart:375`，远程走 `IdeHostFiles.watchDirectory`），外部变更刷新树/未修改文档；未保存文档冲突检测；`ide_local_history.dart`。

## 3. 终端

- **仿真内核** `packages/bao_xterm`：纯 Dart 无 Flutter，xterm.js 6.1.0-beta 无界面移植：parser、InputHandler、Buffer/BufferLine/CircularList/reflow、Charsets、Marker、键盘、headless `Terminal` 公开 API、unicode11、unicode-graphemes、search addon；`addon_webgl/custom_glyphs` 仅取 box-drawing/powerline 字形表。测试移植 1543 个。
- **PTY 后端**：
  - macOS/Linux：`packages/bao_pty/native/bao_pty.c`（forkpty/ioctl/signal，约 1 个 C 文件），`hook/build.dart` 用 `code_assets`+`hooks`+`native_toolchain_c` 编为 native asset `src/pty_native.dart`（`bao_pty.framework` / `libbao_pty.so`）；`lib/src/pty_io.dart` 起输出/等待 isolate，主 isolate 读；输出流控（暂停标志，VS Code 水位 100000/5000 字节）。
  - Windows：`packages/bao_conpty/lib/src/windows_pty.dart` 纯 `dart:ffi` 调 kernel32 `CreatePseudoConsole`/`PeekNamedPipe` 等；输出/退出由 `ConsolePoll` 在 UI isolate 轮询（规避 Dart VM 采样分析器在 Windows 的崩溃），`ClosePseudoConsole` 交给 `CreateThread` 系统线程；写输入保留一个 isolate。`hook` 不编译 Windows。
  - Web：`ptySupported=false`，抛 `PtyException`。
  - 应用层：`lib/ide/terminal/pty*.dart`（子进程登记 `reapPtyProcesses`/`stopPtyProcesses`，主入口 `lib/main.dart` 调用）、`terminal_shell.dart`/`terminal_profiles.dart`（shell 探测、默认 shell、环境变量 `TERM_PROGRAM=baocode`）、`shell_integration/`（VS Code zsh/bash/fish/pwsh 注入脚本打包为 Dart 常量 `tool/generate_shell_integration_scripts.dart`，解析 OSC 633/133/7/1337，命令成功/失败装饰、可重跑/复制，nonce 防伪）。
- **渲染/交互**（`lib/ide/terminal/`，Flutter 自绘）：`terminal_renderer.dart`（1966 行，仿 webgl renderer 逐行模型 + 缓存图片 + 自绘字形/宽字符/emoji，`TextPainter`）、`terminal_render_*`（blink/metrics/source/theme/adapter）、`terminal_view/widget`、`terminal_keyboard.dart`（832 行）、`terminal_mouse.dart`、`terminal_selection.dart`、`terminal_clipboard.dart`（括号粘贴/多行警告）、`terminal_find.dart`、`terminal_panel.dart`/`terminal_tabs.dart`（面板多标签、重命名、退出状态、⌃\`）、`terminal_instance.dart`（每实例独立内核，后台继续解析）、`terminal_custom_glyphs.dart`、`links/`（VS Code 四类链接检测器，`路径:行:列` 打开编辑器）、`terminal_hosts.dart`（本地/远程）、`terminal_tasks.dart`（agent 后台命令共用面板）。
- **尚未完成**：sticky scroll、终端补全、设置项入口（固定 VS Code 默认值）；Windows ConPTY 真实进程测试未在 Windows 实机跑通（HANDOFF 声明）；macOS 最低版本 native assets 需 13。
- **bash_exe 作用**：仅 Windows、仅 agent 命令行（Claude Code 需 bash 语义的命令）。`lib/bash_exe/bao_bash.dart` 枚举 `WindowsShell {baoBash, gitBash, cmd, powershell, custom}`（settings `commandLine.shell`/`commandLine.shellPath`）；`bao_bash_io.dart` 从 `https://github.com/baocode-dev/bash-exe` 下载发布包到 `<dataDir>/tools/bash-exe/<version>/bash.exe`（`installed.json` 记录、带 sha/HTTP 代理、按版本分目录避免覆盖运行中版本），`bao_bash_view.dart` 为 Settings 的 Command Line 面板。远程服务端对应 `bao_remote/lib/src/server/bash_exe.dart`。与集成终端 PTY 无关。

## 4. 工作区模型

- **文件读写抽象**：`lib/ide/file_service.dart`
  - `IdeFileService`：`list/read/write(expectedText 冲突检测)/create/rename/copy/delete/writeBytes`；`IdeEncodedFiles`（编码读写）；`IdeHostFiles`（远程宿主机扩展：`readBytes/watchDirectory/listProject/searchText`）；`IdeRangeFiles`（大文件分片，上传追加）。
  - 本地实现 `LocalIdeFileService extends LocalFiles`（`file_service_io.dart`，逻辑在 `bao_remote/lib/src/files/local_files.dart`）；远程实现 `RemoteIdeFileService`（`lib/remote/remote_services.dart:110`，RPC 调服务端），远程 Git/搜索/终端 PTY/LSP 进程同样由 `remote_services.dart` 代理。**IDE 透明访问远程**靠这些接口 + `host_paths.dart`（按宿主机路径风格）与 `scm_host.dart`。
  - 远程连接：`packages/bao_remote` 服务端（`dart compile exe` 产物，`tool/build_remote_server.dart`/`fetch_remote_server.dart`）经 SSH（`ssh_launcher.dart`、WSL `wsl.dart`、可恢复 RPC `rpc/resumable_channel.dart`），`lib/remote/` 负责主机选择、端口转发、认证。
- **项目/文件夹**：单文件夹项目 + 多根 `ProjectWorkspace`（`lib/workspace/project_workspace.dart`，仿 VS Code multi-root，数据目录 `workspaces/<id>`）；`lib/workspace/workspace.dart`（5919 行）管多聊天/多项目岛式布局；`editor_launcher.dart` 可外开 VS Code/Cursor/Zed/Finder/Terminal 或内置 Fast IDE（即内嵌 IDE）。
- **IDE 工作区**：`IdeWorkspace extends ChangeNotifier`（`ide_workspace.dart:346`）持有 documents、文件夹、活动文件、搜索/diff/面板状态、watch 订阅、本地历史、LSP 同步；`IdeWorkbench`（`ide_workbench.dart`）组合各部件，`main.dart` 根据模式/项目进入聊天或 IDE。

## 5. 搜索与 LSP

### 搜索
- **自研，不用 ripgrep**：`lib/ide/search/text_search.dart` 转出 `bao_remote`；本地 `packages/bao_remote/lib/src/search/local_search.dart` 在后台 `Isolate` 遍历目录（尊重每层 `.gitignore`，`files/git_ignore.dart`），解析 `text_query.dart`（572 行，查询/替换语法），流式返回 `IdeFileMatches`/`IdeTextSearchComplete`；取消即 kill isolate。远程由服务端同代码执行。
- UI：`lib/ide/search/ide_search_view.dart`（2571 行，查找/替换、包含/排除 glob、大小写/全词/正则、结果树 `search_tree.dart`、`services/search_view.dart`）；快速打开的文件名搜索用 `file_index_store.dart` + `ide_fuzzy.dart`。

### LSP
- **目录**：`assets/lsp/languages.json`（48 KB，由 `tool/generate_lsp_languages.mjs` 从 Helix `languages.toml` 生成：语言、扩展、shebang、根标记、服务器、`only/except-features` 派生 server id）；`mason-registry.json`（143 KB，`tool/generate_mason_registry.mjs`）。加载 `lib/ide/lsp/catalog/bundled_lsp_catalog.dart`，叠加语言包（`lsp/packs/language_packs.dart`）与用户 `AppPaths.dataDir/lsp.json`；`catalog/file_matching.dart`、`standard_lsp.dart`。
- **进程管理**：`lib/ide/lsp/lsp_process_io.dart`（`Process.start` + 子进程登记 `child_process_registry` + `stopProcessTree` 安全终止，JSON-RPC 经 stdin/stdout）；`lsp_process.dart` 抽象，远程为 `bao_remote` 服务端 `server_lsp.dart`/`remote_lsp_registry.dart` 代理。`json_rpc.dart`（Content-Length、请求匹配、`$/cancelRequest`），`lsp_client.dart`（能力协商、动态注册、`workspace/configuration`、progress、applyEdit），`lsp_manager.dart`（2792 行：文档同步、多服务器、语言特性统一入口，实现 `LanguageFeatures`/`LanguageDocumentSync`），`lsp_workspace_resolver.dart`（1750 行：根标记、`workspace/configuration`、多根）。
- **安装**：`MasonServerProvider`（`bao_remote/lib/src/lsp/install/mason_server_provider.dart`，本地与远程共用）从 GitHub release / npm / pypi(venv) / golang / cargo 安装到 `AppPaths.dataDir/servers/`（先暂存再改名；opam/nuget/luarocks/composer/gem/openvsx/源码构建不支持；zip/tar/tar.gz 纯 Dart 解压，xz/bz2/zst 调系统 `tar`）；也识别 PATH 上的系统服务器（`standard_lsp_io.dart`）。Extensions 视图（`lib/ide/extensions/ide_extensions_view.dart`、`ide_extensions.dart`）实际列的是“语言服务器扩展”。
- **协议**：`lsp_protocol.dart`（808 行类型/能力子集）、`lsp/language_features.dart`；未声明 pull diagnostics、semantic token range/delta、resource operations、showDocument。
- 特殊适配：`jdt_language_tools.dart`、`vue_language_tools.dart`、`lsp_glob.dart`（Java/Vue 特殊启动逻辑）。

## 6. 扩展 / 技能 / 命令 / 自定义

- **VS Code 扩展（`lib/extensions`）**：只能安装/管理 VSIX（`vsix/vsix_reader.dart`、`zip_reader.dart`、`extension_manifest.dart` 解析 `package.json`+nls、`engine_version.dart`、`target_platform*`）与 Open VSX（`gallery/open_vsx_client.dart`、`gallery_http.dart`、`extension_management_backend.dart`）；**只支持颜色主题与文件图标主题**，`capabilities/capability_analysis.dart` 明确“不运行任何扩展代码”，其余 `contributes`/`main` 被标为不支持；`adapters/theme_extension_adapter.dart` 把主题接入工作台。无 Extension Host、无 LSP 通过扩展、无 webview。
- **Claude Code 定制（`lib/customize`）**：`CustomizationKind {plugins, mcps, skills, subagents, rules, memory, commands, hooks}`；来源为用户级（`~/.claude`、`~/.claude.json`）与项目级（`<project>/.claude`、`CLAUDE.md`、`.mcp.json`）；`customization_store.dart` 读写（本地/远程 `CustomizationDisk`），`customize_view.dart`/`agent_plugins_pane.dart`/`plugins_view.dart` UI，`mcp_probe*.dart` 探测 MCP，`plugin_ui_slots.dart`（插件 UI 插槽，HTTP/FS 代理）。
- **应用插件/技能**：插件内核在 `lib/kernel/plugins/`（KernelPluginManager 等，超出本切片范围），远程有 `bao_remote/lib/src/server/server_plugins.dart`；本切片只看到 customize 视图和磁盘。
- **命令**：`lib/ide/ide_commands.dart`（键位描述）+ `lib/ide/workbench/contributions/*`（VS Code 式命令/菜单/快捷键贡献点，按编辑器/资源管理器/搜索/SCM/终端/语言/Markdown 拆分）+ 应用 `lib/keybindings/`。

## 7. Native 构建需求

| 项 | 需求 |
|---|---|
| 机制 | Dart **native assets build hooks**（`hook/build.dart` + `code_assets ^1.2.1` + `hooks ^2.0.2` + `native_toolchain_c ^0.19.2`）；应用根 `pubspec.yaml` 不直接声明三者，由包传递；Flutter 构建/`flutter test` 自动执行 hook。 |
| `bao_editor` | 编译 **Oniguruma**（`native/oniguruma/` 63 文件，2.2 MB，含 `bao_onig.c` 包装，~40 个 `.c`），目标 macOS/Linux/Windows/iOS/Android（Web 关闭 TextMate），输出 asset `textmate/oniguruma/onig_native.dart`，定义 `ONIG_STATIC`；非 Windows 用 `-std=gnu11`（GCC 15 默认 C23 不接受 K&R 声明）。Windows 上 `hook/windows_vswhere.dart` 自行用 `vswhere` 找 VS 安装、取最新 MSVC，**绕过 `native_toolchain_c` vswhere 的 ANSI 代码页 JSON 解码 bug**，注入 `c_compiler`（cl.exe/lib.exe/link.exe + vcvars64.bat）。 |
| `bao_pty` | 编译 `native/bao_pty.c` → asset `src/pty_native.dart`，仅 macOS/Linux（Windows/Web 跳过）。 |
| `bao_conpty` | 无构建步骤，纯 FFI 调 kernel32（无需 native_toolchain）。 |
| `bao_xterm` / `bao_markdown` | 纯 Dart，无 hook。 |
| 工具链 | Windows 需 **MSVC（VS Build Tools）**；macOS 需 Xcode clang（native assets 要求 macOS ≥ 13）；Linux 需 gcc（gnu11）。**不需要 Rust、不需要 CMake**（包内）；应用自身 Windows runner 用 CMake/VS 生成器属 Flutter 桌面常规。 |
| 资源 | `bao_editor/assets` 7.7 MB（textmate grammars/themes/variants、monaco languages 86 json、themes.json）打包为 Flutter assets（键前缀 `packages/bao_editor/assets/...`）；应用另有 `assets/lsp/*.json` 与 `assets/codicons/codicon.ttf`。 |
| 注意 | 若要整体复刻，需把 5 个本地包加入 pub workspace 并接受 C 编译；若不要 native，可退化：TextMate 关闭（Monaco 仍可用）、Windows 终端仍可用（ConPTY FFI）、macOS/Linux 终端不可用。 |

## 8. 移植要点与风险

1. **体量巨大**：仅 5 个包 lib 就有 12.8 万行 Dart + 15 万行测试；`lib/ide` 再 12 万行。100% 复刻必须先确定优先级：编辑器核心（Surface/DocumentModel/TextMate/Find/Diff/LSP UI）> 终端 > Git > Explorer/QuickOpen > Extensions 主题 > 远程工作区。
2. **版权/许可**：从 VS Code/Monaco/xterm.js/Helix 派生的源码带 MIT/MPL 头与 LICENSE 文件，移植必须保留声明与许可文本（`bao_editor/lib/monaco/LICENSE.txt`、`assets/monaco/LICENSE.txt`、`assets/textmate/LICENSE.txt`、`bao_xterm/lib/LICENSE.txt`、`assets/lsp/LICENSE-*`）。包本身为独立 MIT，应用是 GPL-3.0-only（`bao_xterm/HANDOFF.md`）。
3. **双编辑器歧义**：`ide_code_editor.dart` 用新自绘 Surface，`ide_editor.dart`（3438 行）同时含自绘和旧 `TextField` 路径（`BAOCODE_NATIVE_EDITOR` 开关）；移植需决定是否保留回退与 IME 处理（`TextInputWindow`、`text_input_window.dart`）。
4. **已知缺陷/偏差会一并复制**：未完成项（PARITY.md）包括 viewport 非真正增量、自绘 undo 不完整、多光标重叠丢编辑、IME 组合态限制、semantic token 非增量；Windows ConPTY 未实机验收、Windows 输入法中文组字有已知引擎 bug 的绕过；Linux 子进程回收可能读错退出码。
5. **UI 强耦合应用主题/本地化/键位**：`lib/ide` 大量引用 `theme/workbench_theme.dart`、`l10n/l10n.dart`、`keybindings/keybinding_service.dart`、`platform/`；移植需先具备这些基础层（见其他侦察文档），且 `bao_editor` 通过 `TextMateThemeSource`/`MonacoLanguagePacks` 反向注入，不能直接引用应用。
6. **远程透明访问是横切架构**：IDE 文件/Git/搜索/终端/LSP 全部经 `IdeHostFiles`/`scm_host`/`RemoteIdeFileService`/`bao_remote` 的 RPC 抽象；若不移植远程层，本地实现可独立工作，但 `bao_remote` 同时承载 `local_search`/`local_files`/`git_runner`/`terminal_shell`/LSP 目录与 mason 安装，**它是 IDE 的实质底座**，不能只当“远程附加功能”忽略。
7. **系统依赖**：需要用户机器上有 `git`（Git 功能全部调 CLI）、`tar`（部分 LSP 包解压）；搜索是自研 isolate 遍历，不依赖 ripgrep；LSP 服务器不在仓库内，需 mason 安装（npm/pypi/go/cargo/GitHub，随平台下载）或系统 PATH。
8. **`images`/SVG/Mermaid/markdown 渲染**：Markdown 预览复用 `bao_markdown` 编辑器（所见即所得），并依赖应用 `flutter_svg`、`flutter_math_fork`、`mermaid_flutter`、`markdown` 包（聊天输出用）。
9. **bash_exe 仅 Windows agent 用途**，与 IDE 终端无耦合，可后置；它依赖外部 GitHub 仓库发布物与网络，复刻需同样发布通道或改为探测 Git Bash。
10. **验证基准**：`bao_editor` 测试含 upstream parity fixtures（Node 工具生成，`tool/generate_*.mjs` 依赖检出 VS Code/Monaco 源码）；`bao_xterm` 1543 上游测试。移植后应保留这些 fixture 测试作为行为回归。
