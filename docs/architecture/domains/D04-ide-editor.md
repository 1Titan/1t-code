# D04 IDE 与编辑器架构

## 1. 概述与职责

D04 是 1t-code 桌面应用内嵌的 VS Code 式 IDE 与代码编辑器子系统，位于逻辑层（logic）。它由四块代码组成：应用层 IDE（`lib/ide`）、全局搜索面板与会话搜索（`lib/search`）、Monaco/TextMate 的 Flutter 移植包（`packages/bao_editor`）以及 Markdown 所见即所得编辑器包（`packages/bao_markdown`）。

核心职责：

- **IDE 工作台**：以 VS Code 的“服务容器 + 贡献点 + 界面分块”思路组织（见 `docs/workbench-architecture.md`）。`WorkbenchServices` 按类型注册服务，`WorkbenchContribution` 注册命令/按键/上下文键/状态栏项/编辑器面板/快速访问，部件（activity bar、side bar、panel、grid、status bar、title bar）只订阅自己用到的服务。
- **编辑器与文档模型**：`IdeWorkspace` 持有打开文档 `IdeDocument`、保存基线、编码与本地历史；`bao_editor` 提供自绘 `EditorSurface`、piece-tree 文档模型 `EditorDocumentModel`、Monarch 与 TextMate 高亮、Diff 编辑器与 Minimap。
- **文件与工作区**：`IdeFileService` / `IdeEncodedFiles` / `IdeHostFiles` 抽象本地与远程文件读写；`file_index_store` + `ide_fuzzy` 支撑快速打开；`ide_explorer.dart` 提供资源管理器。
- **Git / LSP / 终端 / 搜索 / Markdown**：Git 通过系统 `git` CLI 封装；LSP 通过 JSON-RPC 管理多语言服务器；终端面板 UI 渲染 xterm 内核（依赖 D05 的 `bao_xterm`/`bao_pty`/`bao_conpty`）；代码搜索由 `bao_remote` 的后台 Isolate 文本搜索驱动；Markdown 预览复用 `bao_markdown`。

## 2. 范围（目录/文件/包清单）

| 路径 | 类型 | 说明 |
|---|---|---|
| `lib/ide` | 目录 | 应用层 IDE（300 个 Dart 文件，约 12.2 万行） |
| `lib/ide/workbench` | 目录 | 服务容器、贡献、界面分块（42 文件，6599 行） |
| `lib/ide/services` | 目录 | 有状态服务：editors/explorer/layout/language/problems/scm/search_view/terminal_view 等（21 文件，5071 行） |
| `lib/ide/git` | 目录 | Git 命令、仓库模型、SCM/日志/提交/Blame/Timeline 视图（34 文件，26589 行） |
| `lib/ide/lsp` | 目录 | LSP 协议、客户端、管理器、工作区解析、目录/安装/语言包（34 文件，9401 行） |
| `lib/ide/lsp_ui` | 目录 | 编辑器语言会话、补全、诊断、语义 token、Problems 面板等（14 文件，6765 行） |
| `lib/ide/terminal` | 目录 | 终端面板、实例、渲染器、键盘/鼠标/选择、shell 集成与链接检测（59 文件，23347 行） |
| `lib/ide/markdown` | 目录 | Markdown 预览、格式栏、链接、表格菜单、粘贴与查找（9 文件，3687 行） |
| `lib/ide/search` | 目录 | 查找/替换视图、结果树与文本搜索桥（5 文件，3446 行） |
| `lib/ide/extensions` | 目录 | 语言服务器扩展的安装状态视图（4 文件，969 行） |
| `lib/search` | 目录 | 全局搜索面板与会话/Claude 历史搜索（5 文件，1294 行） |
| `packages/bao_editor/lib` | 目录 | Monaco + TextMate 的 Flutter 移植（179 个 Dart 文件，85179 行，含 vendored 代码） |
| `packages/bao_editor/assets/monaco` | 目录 | Monaco 语言 grammar 与 `themes.json` 资源 |
| `packages/bao_markdown/lib` | 目录 | 源码即文本的 Markdown 编辑器（15 个 Dart 文件，10819 行） |
| `assets/lsp` | 目录 | `languages.json`（Helix 目录生成）与 `mason-registry.json` 及许可文件 |
| `docs/workbench-architecture.md` | 文档 | IDE 工作台架构说明（服务 + 注册表 + 贡献 + 界面分块） |

**统计口径**：`stats.files = 499` 为上述四个 Dart 源码目录的 `.dart` 文件数之和：`lib/ide` 300 + `lib/search` 5 + `packages/bao_editor/lib` 179 + `packages/bao_markdown/lib` 15 = 499，共约 218,947 行。其中 `packages/bao_editor/lib` 179 个文件包含 **vendored（移植自上游）代码**：`packages/bao_editor/lib/monaco/vs/` 116 个（Monaco v0.57.0 源码移植，对应 VS Code commit `6a598d4a13031703d483d103c1d934a36ad27971`）、`packages/bao_editor/lib/monaco/flutter/` 33 个（Flutter 平台适配层）、`packages/bao_editor/lib/textmate/vscode_textmate/` 等 30 个（vscode-textmate 移植与 Oniguruma 绑定）。未计入 `packages/bao_editor` 的测试、资源、native 与构建工具（`hook/`、`native/oniguruma/`、`tool/`），也未计入 `lib/ide` 之外的调用方（如 `lib/workspace`、`lib/chat`）。

## 3. 关键文件

- `lib/ide/ide_workbench.dart` — IDE 工作台入口与装配：创建服务容器、绑定工作区、组合各界面分块（1028 行）
- `lib/ide/ide_workspace.dart` — IDE 工作区状态：打开文档 IdeDocument、文件夹、保存基线、文件监听、本地历史与 LSP 同步（2314 行）
- `lib/ide/ide_code_editor.dart` — Monaco 自绘 Surface 编辑器接入：TextMate 高亮、语言配置、补全/CodeLens/内联建议、LSP 格式（855 行）
- `lib/ide/file_service.dart` — 文件读写抽象 IdeFileService / IdeEncodedFiles，编码读写的统一接口与远程/本地分派（509 行）
- `lib/ide/ide_explorer.dart` — 资源管理器文件树：多根、折叠文件夹、拖放、重命名/新建/删除、排除规则与键盘导航（3273 行）
- `lib/ide/git/git_service.dart` — 系统 git CLI 封装：status/add/restore/commit/log/show/blame/fetch/pull/push/refs 等命令（1922 行）
- `lib/ide/git/git_repository.dart` — Git 仓库模型：分支、变更、log 图、blame、暂存 hunk 等状态聚合（1072 行）
- `lib/ide/lsp/lsp_manager.dart` — LSP 多服务器管理器：文档同步、语言特性统一入口、工作区根解析与服务器附着（2792 行）
- `lib/ide/lsp/lsp_client.dart` — LSP 客户端：JSON-RPC 传输、能力协商、动态注册、配置与 applyEdit（966 行）
- `lib/ide/terminal/terminal_panel.dart` — 面板终端标签页：活动终端、多终端标签与标题动作（560 行）
- `lib/ide/search/ide_search_view.dart` — 项目文本查找/替换视图：包含/排除 glob、大小写/全词/正则、结果树（2571 行）
- `lib/ide/markdown/markdown_preview.dart` — Markdown 所见即所得预览/编辑：复用 bao_markdown 编辑器并接入模型、链接、数学/Mermaid、格式栏（1038 行）
- `lib/search/search_palette.dart` — 全局搜索面板：在会话/文件/动作/设置中检索并跳转（1041 行）
- `packages/bao_editor/lib/monaco/flutter/editor_surface.dart` — bao_editor 自绘编辑器 Surface：TextInputClient 输入、滚动、选区、光标与语义（3364 行）
- `packages/bao_markdown/lib/src/editor/md_editor.dart` — bao_markdown 编辑器 MarkdownEditor：源码即文本的按行渲染与编辑（3372 行）

其他重要实现文件：`lib/ide/ide_editor.dart`（自绘/回退 TextField 编辑器与查找栏，3438 行）、`lib/ide/ide_code_diff.dart`（Diff 视图，1330 行）、`lib/ide/ide_find_widget.dart`、`lib/ide/ide_code_find.dart`、`lib/ide/ide_agent_edits.dart`、`lib/ide/ide_local_history.dart`、`lib/ide/file_index_store.dart`、`lib/ide/file_encoding.dart`、`lib/ide/file_views.dart`、`lib/ide/host_paths.dart`、`lib/ide/ide_quick_open.dart`、`lib/ide/ide_quick_input.dart`、`lib/ide/ide_command_center.dart`、`lib/ide/ide_breadcrumbs.dart`、`lib/ide/ide_tab_bar.dart`、`lib/ide/ide_status_bar.dart`、`lib/ide/ide_welcome.dart`、`lib/ide/ide_layout.dart`、`lib/ide/ide_panes.dart`、`lib/ide/ide_columns.dart`、`lib/ide/ide_notifications.dart`、`lib/ide/ide_fuzzy.dart`、`lib/ide/editor_preview.dart`、`lib/ide/ide_image_preview.dart`、`lib/ide/builtin_formatting.dart`。

`workbench/` 基础设施：`lib/ide/workbench/services.dart`、`lib/ide/workbench/contributions.dart`、`lib/ide/workbench/statusbar.dart`、`lib/ide/workbench/actions.dart`、`lib/ide/workbench/context_keys.dart`、`lib/ide/workbench/storage.dart`、`lib/ide/workbench/editor_panes.dart`、`lib/ide/workbench/quick_access.dart`、`lib/ide/workbench/workspace_binding.dart`、`lib/ide/workbench/parts/grid.dart`、`lib/ide/workbench/contributions/all.dart`。服务层：`lib/ide/services/editors.dart`、`lib/ide/services/explorer.dart`、`lib/ide/services/scm_service.dart`、`lib/ide/services/git_changes.dart`、`lib/ide/services/problems.dart`、`lib/ide/services/language.dart`、`lib/ide/services/search_view.dart`、`lib/ide/services/terminal_view.dart`、`lib/ide/services/auto_save.dart`、`lib/ide/services/layout.dart`、`lib/ide/services/configuration.dart`。

Git 其余文件：`lib/ide/git/git_model.dart`、`lib/ide/git/git_service_io.dart`、`lib/ide/git/git_service_stub.dart`、`lib/ide/git/git_graph_painter.dart`、`lib/ide/git/git_partial.dart`、`lib/ide/git/git_blame.dart`、`lib/ide/git/git_line_changes.dart`、`lib/ide/git/scm_host.dart`、`lib/ide/git/repository_scan.dart`、`lib/ide/git/ide_scm_view.dart`、`lib/ide/git/ide_git_log_view.dart`、`lib/ide/git/ide_git_commit_panel.dart`、`lib/ide/git/ide_timeline_view.dart`、`lib/ide/git/ide_git_stash_view.dart`。

LSP 其余文件：`lib/ide/lsp/json_rpc.dart`、`lib/ide/lsp/lsp_protocol.dart`、`lib/ide/lsp/lsp_process_io.dart`、`lib/ide/lsp/language_features.dart`、`lib/ide/lsp/lsp_workspace_resolver.dart`、`lib/ide/lsp/catalog/bundled_lsp_catalog.dart`、`lib/ide/lsp/install/mason_server_provider.dart`；UI 侧 `lib/ide/lsp_ui/editor_language_session.dart`、`lib/ide/lsp_ui/problems_panel.dart`、`lib/ide/lsp_ui/semantic_tokens.dart`、`lib/ide/lsp_ui/suggest_session.dart`、`lib/ide/lsp_ui/workspace_edit.dart`、`lib/ide/lsp_ui/diagnostics.dart`、`lib/ide/lsp_ui/document_symbols.dart`、`lib/ide/lsp_ui/hover_markdown.dart`、`lib/ide/lsp_ui/lsp_convert.dart`。

终端其余文件：`lib/ide/terminal/terminal_service.dart`、`lib/ide/terminal/terminal_instance.dart`、`lib/ide/terminal/terminal_renderer.dart`、`lib/ide/terminal/terminal_keyboard.dart`、`lib/ide/terminal/terminal_mouse.dart`、`lib/ide/terminal/terminal_selection.dart`、`lib/ide/terminal/terminal_profiles.dart`、`lib/ide/terminal/terminal_shell.dart`、`lib/ide/terminal/terminal_hosts.dart`、`lib/ide/terminal/terminal_tasks.dart`、`lib/ide/terminal/pty.dart`、`lib/ide/terminal/pty_io.dart`、`lib/ide/terminal/shell_integration`、`lib/ide/terminal/links`。

Markdown 与搜索：`lib/ide/markdown/markdown_format_bar.dart`、`lib/ide/markdown/markdown_links.dart`、`lib/ide/markdown/markdown_paste.dart`、`lib/ide/markdown/markdown_table_menu.dart`、`lib/ide/search/search_tree.dart`、`lib/ide/search/text_search.dart`、`lib/ide/search/text_search_io.dart`、`lib/search/conversation_search.dart`、`lib/search/claude_conversation_search.dart`。

包代码：`packages/bao_editor/lib/monaco/flutter/editor_document_model.dart`、`packages/bao_editor/lib/monaco/flutter/diff_editor.dart`、`packages/bao_editor/lib/monaco/flutter/editor_minimap.dart`、`packages/bao_editor/lib/monaco/flutter/editor_code_lens.dart`、`packages/bao_editor/lib/monaco/flutter/editor_inline_suggest.dart`、`packages/bao_editor/lib/monaco/flutter/editor_folding.dart`、`packages/bao_editor/lib/monaco/flutter/editor_decorations.dart`、`packages/bao_editor/lib/monaco/flutter/viewport_layout.dart`、`packages/bao_editor/lib/monaco/flutter/monaco_syntax.dart`、`packages/bao_editor/lib/monaco/flutter/theme_assets.dart`、`packages/bao_editor/lib/monaco/flutter/language_assets.dart`、`packages/bao_editor/lib/monaco/vs/editor/common/model/text_model.dart`、`packages/bao_editor/lib/textmate/textmate_syntax.dart`、`packages/bao_editor/lib/textmate/oniguruma/onig_native.dart`、`packages/bao_editor/lib/textmate/vscode_textmate/grammar/grammar.dart`、`packages/bao_editor/hook/build.dart`、`packages/bao_editor/assets/monaco/themes.json`、`packages/bao_editor/PORTING.md`、`packages/bao_editor/PARITY.md`、`packages/bao_editor/HANDOFF.md`；`packages/bao_markdown/lib/bao_markdown.dart`、`packages/bao_markdown/lib/src/md_controller.dart`、`packages/bao_markdown/lib/src/md_blocks.dart`、`packages/bao_markdown/lib/src/md_inline.dart`、`packages/bao_markdown/lib/src/md_format.dart`、`packages/bao_markdown/lib/src/editor/md_table.dart`、`packages/bao_markdown/lib/src/editor/md_clipboard.dart`、`packages/bao_markdown/README.md`。资源：`assets/lsp/languages.json`、`assets/lsp/mason-registry.json`。

## 4. 核心组件与数据流

**4.1 工作台服务与界面分块（workbench/ + services/）**

`IdeWorkbench`（`lib/ide/ide_workbench.dart`）在 `IdeWorkbenchState._createServices` 按依赖顺序显式构造服务并加入 `WorkbenchServices`，通过 `WorkbenchScope`（InheritedWidget）供界面读取；换工作区时由 `WorkspaceBinding` 调各服务的 `attach`/`detach` 并移除/重建工作区级服务。功能以 `WorkbenchContribution`（`lib/ide/workbench/contributions/` 按 editor/explorer/scm/search/terminal/language/markdown/debug 等拆分）注册动作、上下文键、状态栏项与快速访问项；界面分块（`lib/ide/workbench/parts/`）只监听所需服务。

典型数据流：用户按键/命令 → `ContextKeyService` 判定 when 条件 → `ActionRegistry` 分发 → 服务（如 `EditorService`、`ExplorerService`、`ScmService`、`LanguageService`）修改状态 → `ChangeNotifier` 通知对应分块重建。`IdeWorkbench` 的根部只保留极少数全局 `setState`。

**4.2 文档模型与编辑器（IdeWorkspace + bao_editor）**

- `IdeWorkspace` 管理 `IdeDocument`（基于 `EditorDocumentModel` 的 piece-tree 文本模型，保留 BOM、混合 CR/LF/CRLF、UTF-16 偏移与独立撤销历史）、保存基线（`write` 带 `expectedText` 冲突检测）、文件夹、本地历史、外部文件监听与 LSP 文档同步。
- 编辑器通过 `EditorSurfaceController` / `EditorSurface`（自绘 `TextInputClient`，`viewport_layout.dart` + `TextPainter` 度量，固定行高虚拟化）渲染与输入；`ide_editor.dart` 同时保留 Flutter `TextField` 回退（`BAOCODE_NATIVE_EDITOR=false`）。
- 高亮为双引擎：Monarch（`packages/bao_editor/assets/monaco/languages`，按路径/首行识别）与 TextMate（`packages/bao_editor/lib/textmate/textmate_syntax.dart`，在 worker isolate 中分词，Oniguruma 由 `hook/build.dart` 编译为 native asset `bao_onig`）；主题来自 Monaco 内置与 VS Code 主题资源，经 `TextMateThemeSource` 由应用注入，`lib/ide/ide_color_theme_picker.dart` 提供选择。
- 编辑能力：查找/替换（`ide_find_widget.dart`/`ide_code_find.dart` + `piece_tree_search.dart`）、多光标/列选择、折叠、括号匹配、缩进参考线、Minimap（`editor_minimap.dart`）、装饰（查找匹配/诊断）、Diff 视图（`packages/bao_editor/lib/monaco/flutter/diff_editor.dart` + `lib/ide/ide_code_diff.dart`，含 hunk 导航、agent 修改/暂存 hunk、Git 行变更与 blame）。预览标签、图片预览与插件式 `FileView` 由 `editor_preview.dart` / `ide_image_preview.dart` / `file_views.dart` 提供。

**4.3 文件服务与远程透明访问**

`IdeFileService`（`lib/ide/file_service.dart`）定义 `list/read/write/create/rename/copy/delete/writeBytes`；`IdeEncodedFiles` 扩展编码读写（UTF-8/BOM/UTF-16/GBK/GB18030/Shift-JIS/Big5，表由 `file_encoding.dart` 提供），`IdeHostFiles`/`IdeRangeFiles` 提供远程宿主机能力（`lib/ide/host_paths.dart` 处理路径风格）。本地实现为 `lib/ide/file_service_io.dart`（底层为 `bao_remote` 的 `LocalFiles`），远程实现为 `lib/remote/remote_services.dart` 的 `RemoteIdeFileService`，经 `bao_remote` RPC 代理到 SSH 服务端。IDE 的 Git、搜索、终端 PTY、LSP 进程同样经 `scm_host.dart` 与远程服务透明分派。

**4.4 Git、LSP、搜索、终端面板、Markdown 与全局搜索**

- Git：`git_service.dart` 运行系统 `git` CLI（禁用交互式凭据弹窗），`git_repository.dart` 聚合状态并由 `services/scm_service.dart`/`git_changes.dart` 驱动 `ide_scm_view.dart`、`ide_git_log_view.dart`（含 `git_graph_painter.dart`）、`ide_git_commit_panel.dart`、`git_partial.dart`、`ide_timeline_view.dart`、`ide_git_stash_view.dart` 等视图。
- LSP：`lsp_manager.dart` 根据 `catalog/bundled_lsp_catalog.dart`（`assets/lsp/languages.json` + 语言包 + 用户 `lsp.json`）匹配语言与服务器，经 `lsp_process_io.dart` 启动（或远程代理）并由 `lsp_client.dart`/`json_rpc.dart` 通信；`lsp_workspace_resolver.dart` 处理根标记与多根配置；`lsp_ui/` 将能力映射到编辑器（补全、hover、跳转、引用、重命名、格式化、code action、诊断、语义 token、文档符号）与 Problems 面板；`mason_server_provider.dart` 负责下载安装到数据目录 `servers/`。Extensions 视图（`lib/ide/extensions/ide_extensions.dart`、`ide_extensions_view.dart`）实际列出的是语言服务器扩展。
- 代码搜索：`lib/ide/search/text_search.dart` 转出 `bao_remote` 的文本搜索（本地在后台 Isolate 遍历目录、尊重 `.gitignore`、可取消），`ide_search_view.dart` + `search_tree.dart` + `services/search_view.dart` 呈现查找/替换结果树。
- 终端面板：`terminal_service.dart` 管理终端列表与活动终端，`terminal_instance.dart` 持有每个实例的 `bao_xterm` 内核与 PTY，`terminal_renderer.dart` 自绘渲染，`terminal_panel.dart`/`terminal_tabs.dart` 呈现面板标签，`shell_integration` 解析 OSC 633/133 等序列，`links` 检测路径/URL 链接并打开编辑器。
- Markdown：`lib/ide/markdown/markdown_preview.dart` 复用 `packages/bao_markdown` 的 `MarkdownEditor` 编辑同一文档模型，配合 `markdown_links.dart`、`markdown_format_bar.dart`、`markdown_table_menu.dart`、`markdown_paste.dart`、`markdown_find.dart` 与应用的数学/Mermaid/SVG 渲染。
- 全局搜索：`lib/search/search_palette.dart` 聚合会话、文件、动作、设置搜索（`conversation_search.dart`、`claude_conversation_search.dart`），依赖 `lib/ide/ide_fuzzy.dart` 与 `ide_quick_open.dart`。

## 5. 依赖关系

**D04 依赖**（固定依赖表）：`D01`、`D02`、`D03`、`D05`、`D06`、`D07`、`D08`。

- **D01（外壳与工作台 UI）**：`IdeWorkbench` 由应用外壳（`lib/workspace`、`lib/workbench.dart`、`lib/main.dart`）挂载与路由；IDE 大量引用主题（`lib/theme/workbench_theme.dart`、`app_theme.dart`）、本地化（`lib/l10n/l10n.dart`）、快捷键（`lib/keybindings/`）、侧栏与窗口部件。
- **D02（对话与模型）**：对话侧栏/代码引用/编辑器打开入口（`lib/chat/open_editor.dart`、`lib/chat/composer/composer_files.dart`、`lib/ide/services/chat.dart`）；全局搜索面板引用会话搜索与侧栏组件；对话侧栏与 IDE 共用 `GitChangesService` 生成本地改动 diff。
- **D03（内核与协作）**：终端面板引用 `lib/kernel/kernel_types.dart`（agent 后台命令/任务共用面板），IDE 扩展/语言环境引用 `lib/kernel/claude_code/claude_environment.dart` 等；`lib/stash` 的 Markdown 编辑复用 `bao_markdown`。
- **D05（终端与原生）**：终端渲染与仿真依赖 `packages/bao_xterm`、`packages/bao_pty`、`packages/bao_conpty`（分别经 `lib/ide/terminal/pty.dart`/`pty_io.dart` 与 `bao_xterm` 导入，135 处 `bao_xterm` 引用）；Oniguruma native asset 走 native assets 构建链。
- **D06（远程与网络）**：文件/搜索/Git 底层由 `bao_remote`（`package:bao_remote/files.dart`、`git.dart`、`search.dart`）承载，远程工作区由 `lib/remote/remote_services.dart` 代理。
- **D07（浏览器与调试）**：IDE 调试视图服务（`lib/ide/services/debug_view.dart`、`lib/ide/workbench/contributions/debug.dart`）依赖 `lib/debug/service/debug_service.dart`、调试会话/配置模型与 `lib/debug/ui/`。
- **D08（平台与数据）**：设置（`lib/settings/user_settings.dart`、`jsonc.dart`）、平台路径与数据目录（`lib/platform/data_dir.dart`、`app_paths.dart`、`child_process_registry.dart`）、诊断（`lib/diagnostics/input_lag.dart`）；LSP 安装目录与配置位于数据目录。

**被以下领域依赖**（依据固定依赖表）：`D01`、`D02`、`D03`、`D06`、`D07`、`D10`。

- D01：外壳/工作区挂载 IDE 窗口与编辑器启动器。
- D02：对话中的代码引用、文件预览与编辑、终端预览复用 IDE 组件。
- D03：编排器/工具链的代码查看、图视图等复用编辑器/语法高亮或 IDE 入口。
- D06：远程宿主与桥接复用 IDE 文件抽象与终端/LSP 代理约定。
- D07：调试 UI/语法高亮与浏览器工具引用编辑器组件。
- D10：构建发布打包 `bao_editor`/`bao_markdown` 资源与 native assets 钩子。

## 6. 扩展点与风险/已知环

**扩展点**：

- 新增工作台功能以 `WorkbenchContribution` 形式注册到 `lib/ide/workbench/contributions/all.dart`，通过 `WorkbenchScope` 获取服务，不直接修改 `IdeWorkbenchState`。
- 新文件视图实现 `FileView` 并经 `file_views.dart` 注册；新语言服务器定义加入 LSP 目录/语言包（`lib/ide/lsp/catalog`、`lsp/packs`）或用户 `lsp.json`。
- 编辑器能力通过 `bao_editor` 的公开 API（`EditorSurfaceController`、`EditorDocumentModel`、`TextMateSyntax`、`MonacoLanguagePacks`）扩展；语言包由应用经 `MonacoLanguagePacks` 注入，主题经 `TextMateThemeSource` 注入。
- 搜索/文件/Git/终端后端通过 `IdeHostFiles`/`IdeEncodedFiles`/`scm_host.dart`/`terminal_hosts.dart` 抽象替换本地或远程实现。

**风险与已知环**：

- **无领域级循环依赖**：按固定依赖表 D04 与 D05/D06/D07 为单向（D04→D05、D04→D06、D04→D07）；但 IDE 与外壳 UI 高度耦合（大量引用 D01 主题/本地化/键位），且 `lib/chat`、`lib/workspace` 反向导入 `lib/ide`（文件预览、终端预览、代码引用），运行期呈 D01↔D04 的模块级互引，分层上需以公共组件边界避免扩散。
- **vendored 代码体量与许可**：`packages/bao_editor` 内的 Monaco/VS Code/vscode-textmate 移植及 `packages/bao_markdown` 需保留 MIT/MPL 声明与 LICENSE（`packages/bao_editor/lib/monaco/LICENSE.txt`、`packages/bao_editor/assets/monaco/LICENSE.txt`、`packages/bao_editor/lib/textmate/vscode_textmate/LICENSE.md`、`assets/lsp/LICENSE-helix`、`assets/lsp/LICENSE-mason-registry`）；统计中 179 个包文件包含大量移植代码，阅读与升级需参照 `PORTING.md`/`PARITY.md`/`HANDOFF.md`。
- **编辑器双路径与未完成项**：`ide_code_editor.dart`（自绘）与 `ide_editor.dart`（含 Flutter `TextField` 回退）并存，由 `BAOCODE_NATIVE_EDITOR` 开关控制；`PARITY.md` 列出自绘 undo 偏差、viewport 非真正增量、多光标重叠丢编辑、IME 组合态与语义 token 非增量等缺口。
- **外部系统依赖**：Git 功能全部依赖用户机器上的 `git` CLI；LSP 服务器不在仓库内（靠 mason 安装或 PATH）；搜索为自研 Isolate 遍历，不依赖 ripgrep；`bao_editor` 的 Oniguruma 需要 native assets 工具链（Windows MSVC / macOS clang / Linux gcc），Web 关闭 TextMate。
- **文件体积与拆分**：`ide_scm_view.dart`（4196 行）、`ide_git_log_view.dart`（5337 行）、`ide_git_commit_panel.dart`（3091 行）、`ide_explorer.dart`（3273 行）、`lsp_manager.dart`（2792 行）等单体文件较大；`lib/ide/workbench/` 重构后主文件已拆小（`ide_workbench.dart` 1028 行），新功能应继续按服务/贡献拆分。
- **远程透明访问横切**：`bao_remote` 同时承载本地文件/搜索/Git 运行器与远程服务端，是 IDE 的实质底座，不能仅当作可选的远程附加层。

## 7. 交互流程

- **F04 SSH 远程主机项目**：D04 是 F04 的中间环节——本地 `IdeWorkbench` 通过 `lib/ide/file_service.dart`、`scm_host.dart`、`terminal_hosts.dart`、`lsp_process.dart` 等抽象，将文件/Git/终端/LSP 请求透明转发到 `lib/remote/remote_services.dart` 与 `packages/bao_remote` 服务端；本地与远程共用同一套 IDE 工作台与界面。
- **F02 Agent 对话回合与工具调用**：对话中的代码引用/文件预览通过 `lib/chat/open_editor.dart`、`lib/chat/side_panel/file_preview.dart` 等入口进入 IDE 编辑器或预览；agent 对文件的修改以 Diff/hunk 形式经 `ide_agent_edits.dart` 与 `ide_code_diff.dart` 呈现并由用户暂存/写回。
- **工作区打开到编辑**（常规路径）：外壳 D01 打开项目 → `IdeWorkbench` 创建 `WorkbenchServices` 与 `IdeWorkspace` → `IdeFileService` 枚举文件夹、`ide_explorer.dart` 显示文件树、`file_index_store` 建索引 → 用户经快速打开/资源管理器打开文件 → `IdeDocument` 载入 `bao_editor` 的文档模型 → `ide_code_editor`/`ide_editor` 渲染、TextMate/Monarch 高亮 → 编辑/保存回写，同时 `lsp_manager` 与 `ScmService` 同步诊断与 Git 状态。
