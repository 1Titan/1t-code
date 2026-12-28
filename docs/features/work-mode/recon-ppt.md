# 工作模式 PPT 侦察报告（wm-recon-ppt）

范围：只读侦察 + 原型验证（未改 `lib/`）。原型脚本与产物：`docs/features/work-mode/proto/`。
环境：Windows 11，PowerPoint 16 COM 可用（`POWERPNT.EXE`），PowerShell 5.1，无 LibreOffice/Python；Flutter/Dart 3.14.5。

## 1. 结论摘要

1. **用户消息附图 → 模型**：四个内核（one_t_engine / Claude Code / Codex / Plugin）都实现了 `AcceptsImages`，图片确实到达模型（Anthropic `image` 块、OpenAI `image_url` / `input_image`）。工作模式若只靠「用户手动附图」可行但不自动。
2. **工具结果附图 → 模型**：Claude Code 内核**已支持**（SDK MCP 工具可返回 `claudeSdkImage` 图片块，浏览器截图、`generate_image` 均在用）；**1t-code 自有内核 one_t_engine 不支持**（`ToolResult.content` 只有 String、`Read` 拒绝二进制），需要一处小改动（见 §2.2）。
3. **推荐方案**：统一提供 `ppt`（读/渲染，返回文本大纲 + 每页 PNG 图片块）与 `ppt_edit`（写）。Claude Code 用 `ClaudeSdkTool` 适配即可让模型「看到」渲染图；one_t_engine 给 `ToolResult` 增加 `images` 并在 reducer 里补一条 user 图片消息。**"先渲染看图、再改、改后再看"** 的闭环由此成立。
4. **本机 PPT 能力**：PowerPoint COM 全部验证通过——新建 2 页含中文、读回文本、导出 1280×720 PNG（7.4KB/8.2KB）、改第 2 页文本再保存再导出（6986B）、无残留进程。
5. **纯 Dart 解析**：`xml` 已是直接依赖，`archive` 仅传递依赖。独立小包原型成功读取 pptx 文本与页面尺寸（需在 pubspec 把 `archive: ^4.7.1` 提为直接依赖）。推荐**混合**：文本大纲/简单文本编辑走 zip，渲染与结构编辑走 COM；无 PowerPoint 时降级为纯文本模式。

## 2. 模型看图链路

### 2.1 用户消息图片（现状：已打通）
- 能力标记：`lib/kernel/agent_kernel.dart:443` `abstract interface class AcceptsImages`；`lib/chat/chat_session.dart:984` `acceptsImages`，`:1811` 仅在支持时把 `message.images` 放进 `KernelTurn.images`；composer 据此显示附图入口（`lib/chat/composer/composer.dart:331`）。
- 实现者：one_t_engine（`one_t_engine_kernel.dart:40`）、Claude Code（`claude_code_kernel.dart:153`）、Codex（`codex_kernel.dart:26`）、Plugin（`plugin_kernel.dart:35`）。
- one_t_engine：`one_t_engine_kernel.dart:508-515` base64 后 `bundle.engine.submit(text, images:)` → `engine.dart:331` 发 `userMessage` 事件（含 images）→ `core/state.dart:122-139` reducer 生成 `Message(Role.user, [TextBlock, ImageBlock...])`。
- Provider 编码：`providers/anthropic.dart:87` → `{type:image, source:{type:base64,...}}`；`openai_chat.dart:66-78` → `image_url` data URL；`openai_responses.dart:76` → `input_image`。均只处理 **user 消息**里的 `ImageBlock`。
- Claude Code：`claude_code_kernel.dart:1825-1851` 把 `KernelTurn.images` 写成 stream-json user content 的 `{type:image, source:{...}}` 块交给 CLI。
- Codex：`codex_kernel.dart:170` 仅展示 `UserMessageItem.images`，未见显式图片发送字段（未深挖，非工作模式主路径）。

### 2.2 工具结果图片（关键缺口）
- **one_t_engine（缺口）**：`core/models.dart:163` `ToolResult` 只有 `content:String`；`engine.dart:781-810` `_runSingleTool` 只发字符串 `toolResult`；`ToolResultBlock.content` 为 String；`tools/file_tools.dart:125` `ReadTool` 遇二进制直接报错。仓库内**没有** `view_image/read_image/ReadImage` 之类工具（仅有 browser 截图与 `generate_image`，属于 Claude SDK 工具）。
- **Claude Code（已有）**：`lib/kernel/claude_code/claude_sdk_tools.dart:99` `claudeSdkImage(base64, mimeType)`；`ClaudeSdkTool.run` 可返回 `List<Object?>` 内容块（text/image）；`ClaudeSdkTools.handle` 原样作为 MCP `content` 返回（`:300-310`），CLI 会把它作为图片给模型。现有用例：`lib/browser/browser_tools.dart:1237`（`mcp__baocode__browser_screenshot`）、`lib/images/image_tools.dart:280`、`lib/bots/bot_tools.dart:567`。
  注册：`ClaudeSdkTools.register(tool)`（全局静态表），`alwaysLoad: true` 可避免被 Claude Code 工具搜索隐藏；`ClaudeSdkTools.gate`（`bots.dart:550`）对非 bot 能力工具默认放行给项目 agent。启动挂钩参考 `workbench.dart:783 ImageTools.start()`。
- **Plugin 内核**：`plugin_claude_transport.dart:2986` 已能解码工具结果 image 块，非本次重点。
- **最小改法（建议合入 packages/one_t_engine）**：
  1) `models.dart`：`ToolResult` 增加 `final List<ImageAttachment> images`（默认 `const []`）。
  2) `engine.dart` `_runSingleTool/_emitToolResult`：`toolResult` 事件 data 增加 `'images': [...]`（同 userMessage 的 `toJson`）。
  3) `core/state.dart` `reduceEvent` 的 `toolResult` 分支：仍加 `Message(Role.tool,[ToolResultBlock])`，若 images 非空**再追加** `Message(Role.user, [ImageBlock(...)])`。这样三家 provider 无需改动：Anthropic 合并连续 user 消息成 `[tool_result, image]`（合法）；OpenAI Chat 得到 `tool` + `user(image_url)`；Responses 得到 `function_call_output` + `user(input_image)`。会话 JSONL 重放自然保留历史图片。
  4) 可选：`one_t_engine_kernel._onToolResult` 把 images 挂到工具卡片缩略图；`_toolKind` 增加 `ppt`/`ppt_edit` 名称。
- **不改引擎的临时路径**（仅 fallback，不推荐）：工具只返回文本+PNG 路径，内核事后调用 `bundle.engine.submit('以下是渲染结果…', images: …)`——会新建一个用户回合、UI 多出一条用户消息、消耗额外 turn。

### 2.3 两种可行路径对照
- 路径 A「用户消息附图片」：把渲染 PNG 作为 `KernelTurn.images` 发送。零内核改动，但需要用户/上层再发一轮，时序不自然。
- 路径 B「工具结果图片」：`ppt` 工具一次调用同时返回文本大纲与 PNG 图片块。Claude Code 零改动；one_t_engine 需 §2.2 的 ~4 处改动。**推荐路径 B**。

## 3. 本机能力原型验证

### 3.1 PowerPoint COM（`proto/ppt_com.ps1`，产物 `proto/out/`）
| 操作 | 结果 |
|---|---|
| `create`（`outline.json` 2 页，中文标题/要点） | 退出码 0，`out/deck.pptx` 36,322 B，无兼容性弹窗（需无交互保存） |
| `outline` 读回 | `[工作模式 PPT 原型, Prototype deck]`、`[核心要点, 模型先看图…\r每页导出…\rPowerPoint COM 渲染]`，UTF-8 正确 |
| `export` 1280×720 PNG | 2 张，PNG IHDR 校验为 1280×720；7,392 B / 8,244 B；目视中文与要点排版正常 |
| `edit` 第 2 页标题+正文 → `Save` → 再 `outline`/`export` | 读回「新标题：看图改稿 / 只改这一页的正文」，重导出 6,986 B（内容已变） |
| `export -Slides 2` 页范围 | 只导出第 2 页 |
| `export -Width 960 -Height 540` | 960×540 PNG（参数即像素） |
| 导出 JPG（对照） | 1280×720 文字页 28,990 B > PNG，**文字幻灯用 PNG 更小** |
| `Visible = msoFalse` | **失败**：`Invalid request. Hiding the application window is not allowed.` 必须保持可见（会闪窗口） |
| `Presentations.Open(..., WithWindow=msoFalse)` | 可用，不显示编辑窗口 |
| `Save()` | 只读方式打开后保存报「演示文稿是只读文件」，**edit 必须以 ReadOnly=false 打开** |
| 并发 2 个 export 进程 | 共 3.7s 成功，产物齐全，无残留 POWERPNT |
| 进程清理 | 先记录已有 POWERPNT PID；只对**新出现**的 PID 执行 Kill；仅当启动前无 PowerPoint 时才 `Quit()`，避免关掉用户已打开的演示文稿 |
| 冷启动耗时 | 单次 create/export 约 2.7s（含 COM 启动） |

脚本要点：参数化 action（create/outline/export/edit）、`SaveAs(path, 24)`（ppSaveAsOpenXMLPresentation）、`Slide.Export(path,"PNG",w,h)`、页尺寸设 960×540pt（16:9）、`try/finally` 释放 COM 对象 `FinalReleaseComObject` + GC；错误走 stderr 并以非 0 退出（PowerShell 5.1 控制台输出默认 GBK，Dart 调用时应强制 `[Console]::OutputEncoding=UTF8` 或让脚本写 JSON 文件）。

### 3.2 纯 Dart 解析 pptx（`proto/read_pptx.dart` + `proto/dart_probe/`）
- 依赖现状：`pubspec.yaml` 已有 `xml: ^7.0.1`、`image: ^4.13.1`；`pubspec.lock` 中 `archive 4.7.1` 为 **transitive**（不能直接 import，需在 pubspec 加一行 `archive: ^4.7.1`，已解析无需联网）。
- 原型（独立小包 `dart_probe`，`dart pub get --offline`）：`ZipDecoder().decodeBytes` → 解析 `ppt/slides/slideN.xml` 的 `<a:t>` → 输出 `slide 1: 工作模式 | PPT | 原型 | Prototype deck`、`slide 2: 新标题：看图改稿 | 只改这一页的正文`、`slide size: 12192000 x 6858000 EMU`。注意必须 `utf8.decode`（`String.fromCharCodes` 会把中文弄乱）。
- 局限：slide 顺序应按 `ppt/presentation.xml` 的 `p:sldIdLst` + `ppt/_rels` 解析而非文件名；备注页 `ppt/notesSlides` 可另读；只能读文本/改 XML，**不能渲染、不处理版式/图表/母版**。项目根目录 `dart run` 会触发 `bao_iroh` 原生构建 hook（缺 Rust 失败），在应用内运行无此问题。
- 取舍：**COM** 负责渲染 PNG、增删页、版式/主题类编辑（保真）；**zip+xml** 负责快速文本大纲（无需启动 PowerPoint、跨平台、不锁文件）与无 Office 时的文本降级；两者都不需要 Python/LibreOffice。

## 4. 工具与 Dart 接口设计

### 4.1 工具（对模型）
建议 2 个工具（读写分离便于权限与 plan 模式）：
- `ppt`（只读，Risk.readOnly）— `{ "file": "a.pptx", "action": "outline"|"render"|"full", "slides": "1-3,5"?, "width"?: 1280, "height"?: 720, "out_dir"?: "..." }`
  - `outline`：纯 Dart 读文本大纲（逐页标题/正文/备注）。
  - `render`/`full`：COM 导出指定页 PNG（默认本次最多 8 页，超出提示分批），返回文本（页数、每页文本、PNG 绝对路径）+ **每张 PNG 的图片内容块**；`full` 同时给大纲。
  - 工具描述要写清：编辑前后都要 `render` 查看；模型收图后按图修正。
- `ppt_edit`（写，Risk.write）— `{ "file": "a.pptx", "action": "create"|"replace_text"|"update_slide"|"add_slide"|"delete_slide"|"set_theme", ... }`
  - `create`：`outline: [{title, subtitle?, bullets: [...]}]` 从 JSON 大纲生成（`Add` + 版式/文本框 + `SaveAs`）。
  - `update_slide`：`slide` + `title?`/`bullets?`；`replace_text`：`find`/`replace`（全稿文本替换，COM TextRange 或 zip XML）。
  - 写操作后返回新文本大纲，并提示模型立即调用 `ppt` 的 `render` 复核。

### 4.2 Dart 层（建议文件）
- `lib/workmode/ppt/ppt_service.dart`：路径解析（`resolvePath(cwd, file)`，拒绝目录/非 .pptx）、页范围解析、PNG 输出目录（`<cwd>/.1t-code/ppt-render/<hash>/` 或系统临时目录，限制单张字节与总张数）、调用 PowerShell（`-NoProfile -ExecutionPolicy Bypass -File <script> ...`）、复用 `proto/ppt_com.ps1` 作为脚本。
- `lib/workmode/ppt/ppt_zip.dart`：纯 Dart 读大纲/替换文本（`archive` + `xml`），无 PowerPoint 降级。
- `lib/workmode/ppt/ppt_tools.dart`：两套适配器共用同一 service：
  - `ClaudeSdkTool`：`kind: ToolKind.other`、`alwaysLoad: true`、`summary`；`run` 返回 `[claudeSdkText(text), claudeSdkImage(base64, 'image/png'), ...]`；在 `workbench.dart` 启动处（靠近 `ImageTools.start()`）注册；若 `run` 在远程 SSH cwd 下无本机文件则返回明确错误。
  - one_t_engine `Tool`（`BaseTool` 子类）：`ToolSpec(name:'ppt', risk: Risk.readOnly, inputSchema: ...)`、`ppt_edit` risk write；返回 `ToolResult(text, images:[...])`（依赖 §2.2）。在 `OneTEngineKernel._startBundle` 拿到 bundle 后 `bundle.engine.options.tools.register(...)`（`EngineOptions.tools` 是可变 `ToolRegistry`，`engine.dart:52`），或给 `bootstrap` 加 `extraTools` 参数更干净。
- **脚本打包**：把 `ppt_com.ps1` 放 `assets/workmode/ppt_com.ps1`，在 `pubspec.yaml` 的 `flutter.assets` 增加 `- assets/workmode/`；运行时 `rootBundle.loadString` 写到应用数据目录（如 `<data_dir>/workmode/ppt_com.ps1`，版本号变了才覆盖）再执行——PowerShell 需要真实文件路径。备选：脚本作为 Dart 常量字符串写成临时文件（省去 assets 配置）。测试可用仓库内路径覆盖。
- **降级**：先探测 `Platform.isWindows` 与 `C:\Program Files\Microsoft Office\root\Office16\POWERPNT.EXE`（或注册表 App Paths），或直接运行脚本捕获退出码 2/3。不可用时：`ppt` 仍返回 `outline`（纯 Dart）并注明「本机无 PowerPoint，无法渲染查看，仅文本模式」；`ppt_edit` 仅允许 `create`（纯 Dart 生成最小 pptx，需补 zip 写入）与 `replace_text`（XML 级），其余返回不可用说明。模型无视觉能力（`ProviderCapabilities.supportsImages == false`，如 openai_chat 默认值）时也在结果里提示，避免误以为模型看过图。

## 5. 后续实现建议

### 5.1 文件所有权建议
- 引擎图片改动：`packages/one_t_engine/lib/src/core/models.dart`、`core/state.dart`、`engine/engine.dart`；测试 `packages/one_t_engine/test/`（新增 `tool_images_test.dart`）。
- 内核接入：`lib/kernel/kernels/one_t_engine_kernel.dart`（注册工具、`_toolKind`、`_onToolResult` 展示）；`lib/workbench.dart`（注册 SDK 工具）。
- 新模块：`lib/workmode/ppt/*`；脚本资源 `assets/workmode/ppt_com.ps1` + `pubspec.yaml`；测试 `test/workmode/`、夹具 `test/fixtures/workmode/sample.pptx`。

### 5.2 测试方式（证明模型真的收到图片）
- 引擎单测（复用 `packages/one_t_engine/test/helpers.dart` `EngineHarness` + `MockProvider`）：脚本第 1 轮 `MockTurn(toolCalls:[(id:'c1', name:'ppt', input:{...})])`，注册假 `ppt` 工具返回 `ToolResult('slide 1 ...', images:[ImageAttachment(...)])`；断言 `toolResult` 事件含 `images`、`provider.requests[1].messages` 末尾存在 `Message(Role.user, ...[ImageBlock])` 且 base64 一致、会话重放后仍在。
- Provider 序列化单测：`AnthropicProvider.toAnthropicMessages` 生成的 user content 含 `tool_result` 后跟 `image`；`OpenAiChatProvider.toChatMessages` 在 `role:tool` 后有 `role:user` 的 `image_url`；Responses 为 `function_call_output` + `input_image`。
- Claude Code 路径：参考 `test/kernel/claude_sdk_tools_test.dart` / `claude_code_sdk_tools_refresh_test.dart`，经 `ClaudeSdkTools.handle({'method':'tools/call','params':{'name':'ppt',...}})` 断言返回 `content` 含 `{'type':'image','mimeType':'image/png','data':...}`；或假 transport 记录 `mcp_message` 响应。
- `ppt_service`：纯 Dart outline 对夹具 pptx 断言文本；COM 测试用 `skip: !Platform.isWindows || 无 POWERPNT`，跑 create→export→edit→export，断言 PNG 头 `89 50 4E 47`、尺寸、读回文本变化、进程无残留；不跑全量套件（CLAUDE.md 要求只跑相关测试）。

### 5.3 风险
- PowerPoint 必须可见，会闪窗口并把窗口带到前台；首次冷启动 2–3s；用户已开着 PowerPoint 时 COM 会挂到同一实例——只关自己打开的 presentation，不 `Quit`。
- COM 为 STA，未做从 Dart 直接调用；统一走 `Process.run('powershell', ...)` 子进程（勿阻塞 UI isolate，可 `await`）。路径含空格/中文需正确引用；PowerShell 输出编码统一 UTF-8。
- 体量/成本：每张 1280×720 图约按 1500 token 估算（`context.dart:292`），多页渲染要限张数/分批；压缩摘要会丢弃旧图（`context.dart:368` 只写「[user 图片]」），长对话需重新渲染；base64 存进会话 JSONL 会增大文件。
- 权限：`ppt_edit` 属 write 风险，default 模式会弹审批；plan 模式只给 `ppt`（只读）。`ppt` 输出目录写盘需在允许目录内或临时目录。
- 纯 Dart 改 pptx 文本要谨慎（run 拆分 `<a:r>`、共享字符串无、关系文件），首版建议只做只读大纲；写操作统一走 COM，保证保真。
- 文案本地化：工具描述需按项目 i18n 约定补齐（现有引擎内置工具描述为中文、ClaudeSdkTool 多为英文，需统一）。
