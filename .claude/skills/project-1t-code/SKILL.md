---
name: project-1t-code
description: 1t-code 项目约定——用 Dart 3 编写的 TUI 优先 coding agent harness（对标 Claude Code 与 Codex）。触发词：1t-code、agent harness、TUI agent、Dart TUI、里程碑、provider 适配、权限、沙箱、MCP、skills、subagents、exec、ACP。Use when changing anything in this repo: architecture, TUI, agent loop, tools, providers, permissions, sessions, extensions, tests.
source: self-created
created_at: 2026-12-27
---

# project-1t-code

## 项目定位
- 用 Dart 3 实现的 coding agent harness，**TUI 是一等界面**；headless `exec`、`--plain` 线性 REPL 与 ACP 服务端复用同一引擎与事件流。
- 能力对标 Claude Code 与 Codex；差异化是多 provider、零第三方运行时依赖、跨平台单文件二进制。
- 状态（2026-12-27）：核心能力 + 后续补齐轮次全部实现，204 个测试全绿，`dart analyze` 0 issues，`dist/` 发布产物可生成（占位发布地址）。
- 仍需真实环境验证的：真实线上模型 API、真实 TTY 人工验收、macOS/Linux 真机、`compare.dart --live` 竞品实测、完整 8 小时浸泡、向真实包管理仓库提交清单。
- 文档：`docs/implementation-plan.md`（§12–§14 进展记录）、`docs/BENCHMARKS.md`（实测数据）、`README.md`（使用说明）。

## 技术栈与版本
- Dart SDK 3.14.5 stable（`D:\DevTool\dart-sdk`），`sdk: ^3.6.0`。
- 运行时依赖：无（只用 `dart:io` / `dart:async` / `dart:convert` / `dart:typed_data` / `dart:math` / `dart:ffi`）。dev 依赖仅 `test`。
- 入口：`bin/1t.dart`；公共库导出：`lib/one_t_code.dart`。

## 目录地图
- `bin/1t.dart`：子命令 `tui`（默认；`--plain` 或非 TTY 走线性 REPL；`/resume` 切换会话后以新 cwd/sessionId 重新 bootstrap，循环运行直到正常退出）/ `exec`（`--timeout`）/ `resume` / `sessions` / `plugins` / `update` / `acp` / `doctor` / `version`。
- `lib/src/core/`：模型（`models.dart`，含 `ImageAttachment`，`ModelRequest.maxTokens` 可空默认 null）、事件与 `PermissionMode`（`events.dart`，5 种模式：default/acceptEdits/auto/plan/bypassPermissions，各有 `displayName`/`description`）、`SessionState` + `reduceEvent`（`state.dart`）、错误（`errors.dart`）、脱敏（`redact.dart`）、日志（`logger.dart`）、SHA-256（`sha256.dart`）。
- `lib/src/engine/engine.dart`：agent loop、按 id 挂起的权限（支持并行 Task）、重试、取消、自动压缩、子代理（`isolation: worktree`）、并行批次（只读工具 + Task，≤4）、后台任务管理器、`setOutputStyle`、`history`、`_diffPayloadFor`（Write/Edit/MultiEdit 的 diff 载荷）、费用按 `settings.costOf`；`PermissionAsk.modelNote`。
- `lib/src/providers/`：`anthropic.dart`（未指定 maxTokens 时用 `caps.maxOutputTokens`）、`openai_responses.dart`（null 时不发 `max_output_tokens`）、`openai_chat.dart`（null 时不发 `max_tokens`，未知模型默认上下文 64K）、`model_catalog.dart`（按模型名查真实 context/maxOutput：Claude 200K/1M、GPT-5 400K、GPT-5.4 1M、GPT-4.1 ~1M、GPT-4o 128K、Gemini 1M、DeepSeek V4 1M、DeepSeek Chat 64K、Qwen/Kimi/GLM/Grok/Llama/Mistral 等；`capabilitiesWithCatalog`）、`mock.dart`（`MockProvider` + `EchoMockProvider`）、`sse.dart`、`http_support.dart`、`registry.dart`（环境变量 → `CredentialStore` 回退；`OverriddenProvider` 用配置 `providers.<p>.models.<m>` / `"*"` 覆盖能力）。
- `lib/src/tools/`：`tool.dart`（Tool / ToolContext / BaseTool / schema 校验；`snapshot` 为 `FutureOr<void>`）、`file_tools.dart`、`shell_tool.dart`（含 `run_in_background`）、`background.dart`（BackgroundManager / BashOutput / KillShell）、`web_tools.dart`、`misc_tools.dart`（Task 支持 `isolation: worktree`）、`builtin.dart`。需确认的工具 schema 带可选 `description`。
- `lib/src/permissions/permissions.dart`：规则、模式、工作区边界、危险命令、路径解析；`evaluate` 把 `description` 放进 `PermissionDecision.modelNote`；`auto` 模式对非高危操作放行（deny/plan/高危命令/ask 规则/越界写仍拦）。
- `lib/src/sandbox/sandbox.dart`：三平台探测与包装（Windows 明确降级）。
- `lib/src/context/context.dart`：记忆文件、系统提示词（含「工作范围（硬性约束）」与 description 要求）、token 估算、微压缩/摘要压缩。
- `lib/src/sessions/store.dart`：JSONL 日志、快照、fork、rewind、搜索、列表；`search_index.dart` 倒排索引（`<project>/_index.json`）；`worktree.dart`。
- `lib/src/mcp/client.dart`：`McpConnection`、`McpStdioClient`、`McpHttpClient`（JSON/SSE 响应、`Mcp-Session-Id`、`authTokenEnv` 或 `oauth`，401/403 强制刷新重试一次）、`McpToolAdapter`、`McpManager`；`mcp/oauth.dart`：`OAuthClient`（client_credentials / authorization_code+PKCE / refresh）、`OAuthManager`、`OAuthTokenStore`。
- `lib/src/extensions/`：`hooks.dart`、`skills.dart`、`commands.dart`（命令/子代理/`buildReviewPrompt`）、`output_styles.dart`、`plugins.dart`。
- `lib/src/config/settings.dart`：分层 settings、规则、`persistRuleToProject`、`pricing`、`updateUrl`、MCP http 字段（`maxTokens` 已删除，旧配置静默忽略）、`ProviderConfig.models`（`ModelOverride` 按模型覆盖 contextWindow/maxOutputTokens/价格）；`config/credentials.dart`：`CredentialStore`；`app/onboarding.dart`：`runSetupWizard()`。
- `lib/src/headless/exec.dart`（`runHeadless(timeout:)`，退出码 0/1/2/3）、`plain.dart`（`runPlainRepl`）。
- `lib/src/acp/acp_server.dart`：ACP 服务端。
- `lib/src/update/updater.dart`、`update/release.dart`（`buildRelease`、brew/scoop/winget 清单）。
- `lib/src/orchestrator/`：`prompts.dart`（主代理/子代理系统提示词与任务提示词）、`orchestrator.dart`（`OrchestratorManager`、`DispatchTasks` 工具、子代理独立 Engine 并发池、权限询问转发、事件采集）；TUI `/orchestrator <愿望>` 开启，顶部标签点击/Ctrl+G 查看子代理（鼠标上报 `?1000h?1006h` 仅在模式开启时启用，退出/清理时关闭），Esc 返回主会话。
- `lib/src/tui/`：
  - `width.dart`（显示宽度/截断/折行）、`screen.dart`（Screen/FrameRenderer/Theme/Ansi；`Theme.hunk` 是字段，不要同名方法）、`keys.dart`（方向键、Ctrl 键、SGR 鼠标滚轮 `wheelUp/wheelDown`、`ctrlT`）、`keybindings.dart`（`cycle_mode` 默认 `shift+tab` + `ctrl+t`）、`input_editor.dart`（undo 栈）、`terminal.dart`（进入返回是否支持颜色；开启/关闭 `?1000h?1006h` 鼠标上报与 VT）、`win_console.dart`（kernel32 FFI 开 VT 输入/输出）、`image_protocol.dart` / `sixel.dart`、`markdown.dart`、`diff.dart`、`modal.dart`（`drawChoiceModal`、`drawSessionPicker`、`pickerWindowTop`；details 是 `(label, value)` 位置记录）、`sidebar.dart`（`todoSidebarWidth`、`buildTodoSidebarLines` 右侧 TODO 侧边栏）、`stats.dart`（`formatSessionStats`）、`transcript.dart`（含 `seedFromMessages` 从恢复的消息回填 transcript；思考预览最多 8 行/1600 字并在结束后空一行）、`app.dart`（TuiApp：头部末尾唯一模式徽标；输入区上下两条等宽横线；`run()` 返回 `TuiSwitch?` 供 `/resume` 切换会话）。
- `test/`：`*_test.dart`（core、permissions、tools、providers、engine、sessions、context、tui、headless、mcp、acp、features、extras、oauth_sixel、release、onboarding、redesign、interaction、tweaks）、`helpers.dart`（`EngineHarness`，构造 PermissionAsk 时带 `modelNote`）、`fixtures/`（`hook_block.dart`、`fake_mcp_server.dart`）。
- `tool/bench/`（`run.dart`、`perf.dart`、`soak.dart`、`compare.dart`）、`tool/package/release.dart`、`scripts/install.sh`、`scripts/install.ps1`。
- `.agents/skills/` 与 `.claude/skills/` 是镜像，修改需同步；`.claude/skills/wish-coding/` 是原有 skill，不要改。

## 运行/构建/测试命令
```bash
dart pub get
dart analyze                         # 必须 0 issues
dart test                            # 当前 204 个测试全部通过
dart run tool/bench/run.dart         # 8/8 确定性 harness 基准
dart run tool/bench/perf.dart        # 性能基准（先编译 build/1t.exe）
dart run tool/bench/soak.dart --seconds 60             # 内存浸泡冒烟（完整 8 小时用 --minutes 480）
dart run tool/bench/compare.dart                       # 1t-code 自检 + 竞品检测；--live 才调用 claude/codex
dart run tool/package/release.dart --version 0.1.0 --out dist   # 重新生成 dist/ 发布产物
dart run bin/1t.dart doctor
dart compile exe bin/1t.dart -o build/1t.exe           # 若 exe 正在运行会锁定，先让用户关掉或输出到 build/1t-new.exe 再 release
```
- 测试不需要真实 API Key：用 `MockProvider`；环境变量 `ONE_T_HOME` 可隔离数据目录。
- 构建产物：`build/1t.exe`（8MB 左右）与 `dist/`（已 gitignore）。

## 代码约定与工作方式
- **直接编辑 Dart 文件（Edit/Write），不要写 Node/JS 脚本来批量替换代码**（用户明确要求；脚本转义极易破坏 Dart 字符串和换行）。
- 领域模型不可变；副作用通过 `ToolContext`、`EngineOptions` 显式注入。
- 状态真源是事件日志：`Engine._emit(type, data)` → `store.append` → `reduceEvent`；新事件类型同步更新 `EventTypes`、`reduceEvent`（如需）、`TranscriptModel.apply`（如需）。
- 错误用 `HarnessError` 子类；工具失败返回 `ToolResult.error`，不向上抛业务异常。
- 权限默认保守：写/执行/网络/委派默认 ask，越界写永远 ask，plan 只读，auto 非高危通过，bypass 全部放行（高危命令仍 ask）。
- TUI 信息密度约定：头部 1 行（标题 + 模型 + 唯一一个彩色模式徽标）；输入区为「等宽横线 + `❯ 输入行` + 等宽横线 + 短提示」；状态栏只保留运行状态与切换模式时的短暂高亮；有 TODO 时右侧显示竖线分隔的任务侧边栏（≥72 列），对话区收窄；会话 ID/上下文/token/费用只在 `/stats` 查看。不要把统计信息或第二个模式指示塞回界面。
- 恢复会话（`--resume` / `/resume` / fork）必须通过 `TranscriptModel.seedFromMessages` 回填界面历史，否则进入后空白会被误认为“没切换”。
- 模型上下文：不要给未知模型假设 128K；`model_catalog.dart` 按模型名查真实值，未知模型用 64K 保守默认，用户可用 `providers.<name>.models.<model>` 覆盖。
- 弹窗：权限确认与模型提问共用 `drawChoiceModal`，纵向选项、整行高亮、详情最多 4 行并提示省略；权限弹窗不显示「原因」，只显示「说明（模型 description）」「工具」「目标」。
- 工具预览：折叠时每个源行占一行（`_detail(wrap: false)` 截断加省略号），`Ctrl+O` 展开时才折行；去掉内容开头的空行；折叠时跳过空行。
- 测试用 `EngineHarness.create(script)` 编排 `MockTurn`；provider 测试用本地 `HttpServer` 模拟 SSE/HTTP；CLI/ACP 测试起子进程。

## 常见坑与陷阱
- **测试隔离数据目录**：`runHeadless` / `runPlainRepl` / `bootstrap` 会写 `dataHome`；测试文件必须在 setUp 里 `setDataHomeOverride(tempDir)`、tearDown 里传 null，否则会话会写进用户真实 `~/.1t/projects`（曾污染 200+ 条）。
- **dispose 与事件流**：`Engine.dispose` 会先取消并等待当前回合结束（最多 5s）再关闭 controller；`_emit` 在 await 之后必须再次检查 `isClosed` 并走 `_safeAdd`，否则 `/resume` 在回合运行中切换会因 `add after close` 崩溃。
- **Windows 引号**：Dart `Process.start` 对带引号参数做反斜杠转义，`cmd.exe` 不认；HookRunner 在 Windows 拆成 exe + args 后 `runInShell: true`。测试 fixture 路径用 `Platform.pathSeparator`。
- **Windows 子进程编码**：stdin 用 `utf8.encode` 字节写入，stdout 用 `Utf8Decoder(allowMalformed: true)`。
- **Windows 控制台 VT**：Shift+Tab/方向键/颜色依赖 `win_console.dart` 开启 VT（FFI 失败自动降级 noColor）。无 TTY 环境调用安全失败。
- **鼠标滚轮**：进入备用屏发 `?1000h?1006h`，退出发 `?1000l?1006l`；开启后终端选中文本要按住 Shift。
- **快照竞态**：写文件前 `await ctx.snapshot?.call(abs)`，否则 Windows 上并发复制会报 "Cannot open file"。
- **StreamController 同步性**：引擎事件用 `broadcast(sync: true)`；启动事件靠 `engine.history` 补发。
- **SSE 解析**：处理结尾无换行；`event:` 后空行会重置事件名。
- **宽字符与行宽**：所有渲染行必须满足 `displayWidth(line) <= width`（有测试）；`Theme.color == false` 时不能输出 ANSI。
- **弹窗对齐**：顶边 `╭─ 标题 ──╮` 宽度 = boxWidth（`fill = boxWidth - 5 - titleW`）；内容行 `'$side $line $side'` 且 `line` 宽度恰为 `inner = boxWidth - 4`；省略提示等拼接行也要 clamp 到 inner。
- **`Settings` / `PermissionDecision` 等不是 const 构造**，测试别写 `const Settings(...)`。
- **位置记录**：`ChoiceModalSpec.details` 是 `List<(String label, String value)>`，调用写 `('说明', '...')`。
- **`PermissionRequested` 事件**：字段 `modelNote` 由 `PermissionEngine.evaluate` 附加；`EngineHarness`、`TuiApp._onEvent` 构造 `PermissionAsk` 时必须传 `modelNote`。
- **输出 token 上限**：`ModelRequest.maxTokens` 默认为 null（不限制）；Anthropic 必填 `max_tokens` 用 `caps.maxOutputTokens`；不要在引擎里重新引入 `settings.maxTokens`。
- **子代理请求列表**：`MockProvider.requests` 保存引用，子代理返回前会向同一 `messages` 追加 assistant 消息，断言按首条消息判断。
- **单订阅捕获 sink**：测试里 `controller.stream.join()` 必须在 close 之前订阅。
- **`git worktree`**：要求 git 仓库且配置 user.email/user.name；无改动自动清理，有改动保留并在结果附 worktree 路径。
- **MCP/ACP 测试**启动子进程较慢（1–3 秒），超时给足；OAuth 测试用本地授权/资源服务器，不依赖外网。
- **`Process.run` 相对路径**：Windows 上用 `File(...).absolute.path`。
- **`/resume` 切换**：`TuiApp.run()` 返回 `TuiSwitch?`；入口循环以新 cwd/sessionId 重新 bootstrap；会话 cwd 不存在时回退原 cwd。
- **Dart 原始字符串**：多行模板里的 `$` 用 `r'''...'''` 或 `\$` 转义，否则被当插值。

## 验收清单
- `dart analyze` 0 issues；`dart test` 全部通过（当前 193）。
- 改动事件/压缩/权限/工具/TUI 渲染时同步补测试，并在 `docs/implementation-plan.md` 追加进展记录、必要时更新 `docs/BENCHMARKS.md` 的测试数。
- 修改 skill 时同步 `.agents/skills/` 与 `.claude/skills/` 两侧。
- 声称"已实现"必须有代码与测试；未验证项（真实终端观感、真实 API、macOS/Linux 真机、竞品实测、8 小时浸泡）保持如实标注。
