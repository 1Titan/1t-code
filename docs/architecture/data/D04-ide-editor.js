window.ARCH_DOMAINS = window.ARCH_DOMAINS || [];
window.ARCH_DOMAINS.push({
  id: "D04",
  slug: "D04-ide-editor",
  name: "IDE 与编辑器",
  layer: "logic",
  summary: "内嵌的 VS Code 式 IDE 与代码编辑器：Monaco/TextMate 的 Flutter 移植（bao_editor）、所见即所得的 Markdown 编辑器（bao_markdown）、工作台服务/贡献/界面分块、文件与工作区模型、Explorer、标签/快速打开/命令面板、查找替换、Diff、Git、LSP、终端面板、代码搜索、Markdown 预览以及全局搜索面板。",
  paths: [
    "lib/ide",
    "lib/search",
    "packages/bao_editor/lib",
    "packages/bao_markdown/lib",
    "packages/bao_editor/assets/monaco",
    "assets/lsp"
  ],
  responsibilities: [
    "提供内嵌 IDE 工作台：服务容器、贡献点（命令/按键/上下文键/状态栏/快速访问）、界面分块与布局，承载资源管理器、编辑器区、面板与状态栏",
    "管理打开文档的生命周期与文本模型（Monaco piece-tree 的 Flutter 移植）、保存基线/冲突检测、编码探测、本地历史、自动保存与 Diff 视图",
    "提供自绘代码编辑器（EditorSurface/TextInputClient）、Monarch 与 TextMate（Oniguruma native asset）语法高亮、主题、查找替换、折叠、Minimap、补全/hover/诊断等编辑体验",
    "集成系统 git CLI 的版本控制能力：仓库扫描、状态/暂存/提交/日志图/Blame/Timeline/分支/远程与合并对话视图，以及暂存 hunk 的部分提交",
    "集成 LSP：目录与语言包（assets/lsp）、mason 安装、JSON-RPC 客户端、多服务器管理器与编辑器语言会话（补全/跳转/重命名/格式化/语义 token/Problems）",
    "提供代码文本搜索（后台 Isolate、尊重 .gitignore）、Markdown 预览/编辑与格式工具、终端面板 UI（渲染依赖 D05 的 xterm/PTY 包）、扩展视图（语言服务器）以及会话/全局搜索面板"
  ],
  keyFiles: [
    { path: "lib/ide/ide_workbench.dart", role: "IDE 工作台入口与装配：创建服务容器、绑定工作区、组合各界面分块（1028 行）" },
    { path: "lib/ide/ide_workspace.dart", role: "IDE 工作区状态：打开文档 IdeDocument、文件夹、保存基线、文件监听、本地历史与 LSP 同步（2314 行）" },
    { path: "lib/ide/ide_code_editor.dart", role: "Monaco 自绘 Surface 编辑器接入：TextMate 高亮、语言配置、补全/CodeLens/内联建议、LSP 格式（855 行）" },
    { path: "lib/ide/file_service.dart", role: "文件读写抽象 IdeFileService / IdeEncodedFiles，编码读写的统一接口与远程/本地分派（509 行）" },
    { path: "lib/ide/ide_explorer.dart", role: "资源管理器文件树：多根、折叠文件夹、拖放、重命名/新建/删除、排除规则与键盘导航（3273 行）" },
    { path: "lib/ide/git/git_service.dart", role: "系统 git CLI 封装：status/add/restore/commit/log/show/blame/fetch/pull/push/refs 等命令（1922 行）" },
    { path: "lib/ide/git/git_repository.dart", role: "Git 仓库模型：分支、变更、log 图、blame、暂存 hunk 等状态聚合（1072 行）" },
    { path: "lib/ide/lsp/lsp_manager.dart", role: "LSP 多服务器管理器：文档同步、语言特性统一入口、工作区根解析与服务器附着（2792 行）" },
    { path: "lib/ide/lsp/lsp_client.dart", role: "LSP 客户端：JSON-RPC 传输、能力协商、动态注册、配置与 applyEdit（966 行）" },
    { path: "lib/ide/terminal/terminal_panel.dart", role: "面板终端标签页：活动终端、多终端标签与标题动作（560 行）" },
    { path: "lib/ide/search/ide_search_view.dart", role: "项目文本查找/替换视图：包含/排除 glob、大小写/全词/正则、结果树（2571 行）" },
    { path: "lib/ide/markdown/markdown_preview.dart", role: "Markdown 所见即所得预览/编辑：复用 bao_markdown 编辑器并接入模型、链接、数学/Mermaid、格式栏（1038 行）" },
    { path: "lib/search/search_palette.dart", role: "全局搜索面板：在会话/文件/动作/设置中检索并跳转（1041 行）" },
    { path: "packages/bao_editor/lib/monaco/flutter/editor_surface.dart", role: "bao_editor 自绘编辑器 Surface：TextInputClient 输入、滚动、选区、光标与语义（3364 行）" },
    { path: "packages/bao_markdown/lib/src/editor/md_editor.dart", role: "bao_markdown 编辑器 MarkdownEditor：源码即文本的按行渲染与编辑（3372 行）" }
  ],
  dependencies: ["D01", "D02", "D03", "D05", "D06", "D07", "D08"],
  components: [
    { name: "工作台内核（workbench/ + services/）", desc: "WorkbenchServices 服务容器、ContextKeyService、ActionRegistry、StatusbarService、WorkbenchStorage、EditorPaneRegistry、QuickAccessRegistry，以及 editors/explorer/layout/language/problems/scm/search/terminal_view 等有状态服务" },
    { name: "编辑器引擎（bao_editor）", desc: "Monaco v0.57.0 / VS Code 6a598d4a 的 Dart 移植：piece-tree 文档模型、EditorSurface 自绘层、Monarch 与 TextMate（vscode-textmate + Oniguruma native asset）高亮、主题、DiffEditor、Minimap、折叠与多光标" },
    { name: "工作区与文件模型", desc: "IdeWorkspace 持有 IdeDocument 与保存基线；IdeFileService/IdeEncodedFiles/IdeHostFiles 抽象本地与远程文件；file_index_store + ide_fuzzy 支撑快速打开" },
    { name: "Git 与 SCM", desc: "git_service 调用系统 git CLI（GIT_TERMINAL_PROMPT=0），git_repository/ide_scm_view/ide_git_log_view/ide_git_commit_panel/git_partial/git_graph_painter 提供 SCM、日志图、提交面板与 hunk 暂存" },
    { name: "LSP 与语言特性", desc: "lsp_manager + lsp_client + json_rpc + lsp_workspace_resolver；lsp_ui（editor_language_session/suggest_session/diagnostics/semantic_tokens/problems_panel/workspace_edit）消费 LSP 能力；mason_server_provider 负责安装" },
    { name: "终端面板 UI", desc: "terminal_service、terminal_instance、terminal_renderer（自绘渲染）、terminal_keyboard/mouse/selection/clipboard、terminal_find、shell_integration 与 links；内核与 PTY 由 D05 包提供" },
    { name: "Markdown 编辑与预览", desc: "bao_markdown 提供源码即文本的 WYSIWYG 编辑器；lib/ide/markdown 负责预览页、格式栏、链接、表格菜单、粘贴与查找；lib/search 提供全局搜索面板与会话搜索" },
    { name: "代码搜索与扩展视图", desc: "lib/ide/search 的文本搜索 UI 与 text_search（经 bao_remote local_search 在后台 Isolate 执行）；lib/ide/extensions 列出可安装/已安装的语言服务器" }
  ],
  stats: { files: 499, lines: null }
});
