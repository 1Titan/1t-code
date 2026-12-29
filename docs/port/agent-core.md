# BaoCode 侦察报告：Agent 后端 / 模型 / 协议 / 代理 / 编排

源：`D:\31702\baocode`（只读）。目标：`D:\31702\1t-code` 100% 复刻移植依据。
所有路径均相对 `baocode/`。统计口径：非 `node_modules/.dart_tool`，含 dart/ts/js/json/md。

## 1. 文件清单表

| 模块 | 文件数 | 行数 | 职责 | 关键入口 |
| --- | ---: | ---: | --- | --- |
| `packages/bao_agent` | 104（含测试 27） | 40,261（测试 11,098） | BaoCode 自研 Dart 编码 Agent（实现 Claude Code stream-json 协议，无 Flutter 依赖） | `lib/bao_agent.dart`、`engine/engine.dart`(`AgentEngine`)、`engine/isolate.dart`(`AgentIsolate`)、`engine/session.dart`(`EngineOptions`)、`cli/agent_cli.dart` |
| `lib/models` | 63 | 21,213 | 模型 provider、本地代理、协议翻译、账号（Codex/Antigravity）、secret 存储、模型图标 | `model_providers.dart`(`ModelProviders`)、`model_provider.dart`(`ProviderProtocol`)、`proxy/model_proxy.dart`(`ModelProxy`)、`model_runtime_io.dart`、`secret_store_io.dart` |
| `lib/kernel` | 104 | 43,143 | Agent 内核抽象与适配器：Claude Code、Codex、插件宿主（Bun/JSON-RPC v2）、ACP、MCP 端点 | `agent_kernel.dart`(`AgentKernel`)、`kernel_registry.dart`、`claude_code/claude_code_kernel.dart`、`codex/codex_kernel.dart`、`plugins/kernel_plugin_manager.dart`、`plugins/plugin_process_io.dart`、`plugins/plugin_claude_transport.dart` |
| `lib/network` | 8 | 1,709 | 系统代理检测（注册表 FFI）、HTTP 超时、TLS（系统 CA + Mozilla）、连接测试 | `network_proxy_io.dart`(`NetworkProxy`)、`proxy_settings.dart`(`ProxyMode`)、`tls.dart`、`windows_internet_settings.dart` |
| `lib/channel` | 14 | 3,418 | 分发渠道版（channel build）门禁：cookie 归因、白标欢迎页、账号站登录（new-api / sub2api） | `channel_gate.dart`、`channel_setup.dart`、`account/channel_account.dart`、`account/login_window.dart`(平台 MethodChannel) |
| `lib/orchestrator` | 13（4 UI） | 14,619 | Orchestrator v3 事件溯源看板、多组代理编排 MCP 工具、运行时、会话桥 | `orchestrator_board.dart`、`orchestrator_runtime.dart`、`orchestrator_host.dart`、`orchestrator_tools.dart`、`orchestrator_skill.dart` |
| `lib/swarm` | 1 | 25 | 仅 re-export `bao_remote/acp` 的 Swarm 数据结构 | `swarm_model.dart` |
| `lib/bots` | 14 | 6,236 | Bots：拟人化 bot 文件档案、群聊接力、主动消息、watch 规则、bot MCP 工具 | `bots.dart`(`Bots`)、`bot.dart`、`bot_files.dart`、`bot_groups.dart`、`bot_tools.dart`、`bot_prompt.dart`、`bot_watch.dart` |
| `kernels`（TS） | 89（含 tests） | 73,212 | Bun 运行的 kernel 插件工作区：SDK、ACP 桥、host runner、官方插件 codex/antigravity | `kernels/README.md`、`sdk/src/index.ts`、`host/src/runner.ts`、`acp/src/index.ts`、`plugins/{codex,antigravity}/src/index.ts`、`catalog.json` |
| `lib/forge` | 7 | 2,942 | Git forge（GitHub/GitLab/Gitee/GitCode）账号、API、引用解析、UI | `forge_accounts.dart`、`forge_api.dart`、`forge_ref.dart` |
| `lib/debug` | 34 | 14,849 | VS Code DAP 调试器移植（与 agent 无关，独立能力） | `service/debug_service.dart`、`session/debug_adapter.dart`、`session/dap_framing.dart` |
| `docs/` | 26 | 3,791 | 产品/构建/远端文档，无独立协议规范（协议在 `kernels/README.md`） | `docs/ssh-remote.md`、`docs/workbench-architecture.md` |

其他相关（范围外但耦合）：`lib/usage`（8,854 行，用量账本）、`packages/bao_remote`（远程 SSH/WSL 主机、remote plugin host、ClaudeStorage 远端）、`lib/workspace/session_tools.dart`（`session_*` 编排工具）。

## 2. Agent 运行时

### 2.1 统一接口 `AgentKernel`（`lib/kernel/agent_kernel.dart`）
- `descriptor: KernelDescriptor`（id/label/icon/description/create/catalog）、`events: Stream<KernelEvent>`、`health`、`sessionId`、`send(KernelTurn)`、`answer(requestId, InteractionAnswer)`、`cancel/restart/prepare/release/dispose/stopped`。
- 能力用可选接口声明（`SelectsModel/SelectsMode/SelectsPermission/SelectsEffort/ReportsContext/ReportsUsage/ReportsUsageLimit/QueuesMessages/RewindsConversation/ForksConversation/ManagesMcpServers/SessionCatalog...(共 35 项 KernelCapability)`），UI 只展示已声明能力；插件代理通过 `DynamicCapabilities` 动态暴露。
- `KernelEvent`（`kernel_event.dart`）统一事件：`TurnStarted/TurnEnded/ActivityReported/ItemUpserted/TextDelta/ItemCompleted/ItemRemoved/HistoryPrepended/InteractionRequested/...`，每事件带单调 `seq`，可幂等重放（`transcript.dart` 汇总为 `ChatItem` 状态机）。
- `KernelRegistry`（`kernel_registry.dart`）静态注册内置 `claude-code`；Codex/Antigravity 由插件系统（`kernels/catalog.json` 的 `bundled:codex`/`bundled:antigravity`）以 `PluginKernel` 提供。

### 2.2 Claude Code 适配（`lib/kernel/claude_code/`）
- 传输抽象 `ClaudeCodeTransport`（`claude_code_transport.dart`）：一行一个 JSON 对象，对应 `claude -p --input-format stream-json --output-format stream-json --verbose --include-partial-messages --replay-user-messages --permission-prompt-tool ... --thinking-display ...`，另含 `--permission-mode/--model/--effort/--autocompact/--resume/--add-dir/--settings/--no-session-persistence/--tools/--strict-mcp-config/--mcp-config/--allowedTools/--system-prompt-file / --append-system-prompt-file`（`arguments` 在 `claude_code_transport.dart:388-440`）。
- 两种后端（`claude_core_setting.dart` 的 `claudeCode.core` 设置）：
  - `builtin`：`DartCoreTransport`（`dart_core_transport_io.dart`）把 `package:bao_agent` 的 `AgentEngine` 放进 Dart Isolate（`AgentIsolate.spawn`），与 CLI 同协议同文件格式；用 `EngineOptions` 传参。
  - `cli`：`ProcessTransport`（`process_transport_io.dart`）起子进程；`LocalClaude`（`local_claude_io.dart`）定位/首次下载 Claude Code CLI 到 `<data>/claude`（另支持 `Settings` 路径覆盖与版本过旧检测）。
- `ClaudeCodeKernel`（6,458 行）负责能力接口、选项、权限交互、会话目录、rewind/fork、用量、历史分页（readHistory/page/until/searchEarlier）、子代理（Task）等；`ClaudeTranslator`（4,226 行）把 CLI 原始消息翻成 `KernelEvent`。
- 附带：`claude_sdk_tools.dart`（app 自有 MCP 工具 `mcp__baocode__*` 注入）、`claude_settings_guard.dart`（保护 ~/.claude 设置）、`claude_storage_io.dart`（读 `~/.claude/projects` 会话）、`claude_haiku_io.dart`（标题/摘要小模型）、`forked_runs_io.dart`、`scheduled_jobs.dart`、`usage_limit.dart`。

### 2.3 Codex 与 Antigravity 适配（插件）
- **Codex**：`kernels/plugins/codex`（TS，4,174 行 `src/index.ts`，protocolMode `events`）。`resolveCodex` → `codex app-server --stdio` 子进程（`src/client.ts:176`），NDJSON JSON-RPC 2.0；CLI 自管账号与 thread 存储；能力含 model/mode/permission/effort/contextSize/fast/commands/plans/mcp/subagents/swarm/quota/accounts/auxiliary/remote。另有 `lib/kernel/codex/codex_kernel.dart`（旧内置 Dart 适配器，仅 5 命令，仍编译在树中）。
- **Antigravity**：`kernels/plugins/antigravity`（TS，798 行 `src/index.ts`，protocolMode `claude-stream`，legacyKernelIds `antigravity-acp`）。启动 `antigravity acp --disable-telemetry --gemini-dir <data>/antigravity/home`，`AGY_CLI_DISABLE_AUTO_UPDATE=true`，走 ACP（JSON-RPC over stdio，`kernels/acp`）；自管安装/校验 SHA-512 到 `<data>/antigravity/bin/<ver>`；OAuth 或 `GEMINI_API_KEY`/`GOOGLE_GEMINI_BASE_URL`；配额、账号轮换、subagent/swarm transcript 监听（`swarm_watcher.ts`）。
- 两者均随 app 内嵌 `assets/kernel_host/bundled.tar.gz` 分发，首次运行解压到 `<data>/kernels/.runtime/<VERSION>/`（`plugin_runtime_assets_io.dart`）；运行时需要 **Bun**（`BunRuntime.pinnedVersion=1.4.2`，`tool/bundle_kernel_host.dart:11`），Bun 下载到 `<data>/tools/bun` 或 PATH。

### 2.4 子代理 / 多会话 / Orchestrator / Swarm
- Claude Code 与内置核心均支持子代理（`Task`/`Agent` 工具 + `.claude/agents/*.md`）；`packages/bao_agent` 有 `tools/agent_tool.dart`、`tools/team_tools.dart`、`engine/worktrees.dart`。
- **Orchestrator v3**（`lib/orchestrator/`）：事件溯源看板（追加 JSONL：`<data>/state/orchestrator/<key>.board.jsonl`，`orchestrator_board.dart` + `_io.dart`），带 **plan-first + QA 门禁**（只读 `[planner]` 产出 PLAN/SPEC，`[qa]` 通过 `orchestrator_plan(action:"review")` 打分通过后 `approve` 才解锁编码 worker）。Agent 侧通过 `ClaudeSdkTools` 注册 4 个 MCP 工具：`board_post`、`board_read`、`orchestrator_control`、`orchestrator_plan`（`orchestrator_tools.dart`）；会话管理工具在 `lib/workspace/session_tools.dart`：`session_list/read/new/send/models/wait/stop/rename/changes/merge`。规则：`files_owned` 写锁冲突 `OrchestratorOwnershipConflictException`；`[done]` 释放锁；`@name`/`@指挥官`/`@all` 唤醒；worker 自动继承主会话模型/effort（`orchestrator_runtime.dart`、`orchestrator_host.dart` 的 `WorkspaceOrchestratorHost`）。内置 skill 写入 `<configDir>/skills/1t-code-orchestrator/SKILL.md`（`orchestrator_skill.dart`）。
- **Swarm**：数据结构在 `packages/bao_remote/lib/src/acp`（`swarm_model.dart` 仅 re-export）；快照/边/停滞由 `buildSwarmSnapshot` 等计算；Codex/Antigravity 插件分别有 `swarm.ts`/`swarm_watcher.ts` 上报 `swarmReported`。

### 2.5 内置核心 `packages/bao_agent`（无 Flutter，可独立复用）
- 入口 `bin/bao_agent.dart`（CLI）；库导出 `lib/bao_agent.dart`。
- 模块：`api/`（`anthropic_client.dart` 仅 **Anthropic Messages API**、`model_client.dart`、`model_catalog.dart`、`sse.dart`、`message_accumulator.dart`）、`engine/`（`engine.dart`、`agent_loop.dart`、`agent_run.dart`、`session.dart/session_store.dart`、`context.dart`、`compaction.dart`、`checkpoints.dart`、`scheduler.dart`、`tasks.dart`、`toolbox.dart`、`worktrees.dart`、`transcript.dart`、`isolate.dart`）、`tools/`（Read/Write/Edit/NotebookEdit/Bash/TaskStop/Agent/AskUserQuestion/Enter-ExitPlanMode/Worktree/ListAgents/MCP 资源/Cron/SendMessage/Skill/WebSearch/WebFetch/ReportFindings/ScheduleWakeup 等，`engine/toolbox.dart:28-51`）、`permissions/`（`permission_engine.dart` deny→ask→tool→mode→allow；`rules.dart`、`shell_command.dart`）、`hooks/`（Claude Code 兼容 hook 事件 30+ 种，`hooks/hooks.dart`）、`mcp/`（`mcp_manager.dart`、`transports.dart`、`jsonrpc.dart`、`oauth.dart`、`mcp_bridge.dart`）、`config/`（`settings.dart`、`memory.dart`、`output_styles.dart`、`extensions.dart`、`foreign_brief.dart`、`paths.dart`、`frontmatter.dart`）。
- 协议消息：`user`、`control_request`/`control_response`/`control_cancel_request`、`system/init`、`assistant`、`result`、`stream_event` 等，控制请求含 `initialize/set_permission_mode/set_model/apply_flag_settings/get_settings/rewind_conversation/stop_task/mcp_*/file_suggestions/get_usage/get_context_usage/reload_plugins/end_session`（`engine/engine.dart:341-588`）。
- **文件路径**：`AgentPaths`（`config/paths.dart`）默认 `~/.claude`（`BAOCODE_CLAUDE_DATA_PATH` / `CLAUDE_CONFIG_DIR` 可改）：`projects/<dashed-cwd>/<sessionId>.jsonl`、`settings.json`、`CLAUDE.md`、`plans`、`plugins`、`file-history`。即内置核心与真实 Claude Code 共用 `~/.claude` 会话/记忆格式。

## 3. 模型 provider 体系（`lib/models/`）

### 3.1 协议（`model_provider.dart` `ProviderProtocol`）
- `anthropic`：直连 Anthropic Messages API（Claude Code 自己说）；`openai-chat`、`openai-responses`、`gemini`、`codex`（ChatGPT 账号 OAuth，按 Responses）、`antigravity`（Google 账号 OAuth，Gemini Code Assist，仅内置核心/插件）；后五者经本地代理翻译。
- 每个 provider 有 `baseUrl`、`apiKey`（SecretStore）、`auth`（auto/bearer/x-api-key）、`headers`、`env`、`models[]`（`ProviderModel`：id/label/contextWindow/efforts/contexts/images/fast/enabled/kind/protocol/endpointUrl 可单独覆盖协议与端点）、`roles`（opus/sonnet/haiku/subagent/auxiliary 等模型映射）；`models.providers` 存在 `User/settings.json`；`builtinProviderId='claude-code'`；上下文默认 200k，efforts `none/low/medium/high/xhigh/max`。
- 模型引用语法 `@<providerId>/<model>`（多上游角色），`modelRef` 由代理解析；`provider.throughProxy` 决定是否强制走代理。

### 3.2 本地代理 `ModelProxy`（`proxy/model_proxy.dart`）
- 监听 `127.0.0.1`、端口 `0`（系统分配），仅本机；每次运行生成随机 32 字节 `token`，校验 `Authorization: Bearer` 或 `x-api-key`（`_authorized`）。
- 路由：仅 `POST /p/<providerId>/v1/messages` 与 `.../v1/messages/count_tokens`（其余 404，`_answer:465-490`）；baseUrl 由 `modelProxyUrl(port, providerId)` 构造（`launch_environment.dart`）。
- 翻译器：`proxy/translate/{openai_chat,responses,gemini,antigravity}_{request,response}.dart`、`thinking.dart`、`signature.dart`、`antigravity_cloak.dart`、`antigravity_signature.dart`；SSE 流式互译；`prompt_cache_key.dart`；`watched_socket.dart` 客户端断连即中止上游。
- 交给 Claude Code / 内置核心的方式：**只通过环境变量**（`launchEnvironment()` 返回 `ANTHROPIC_BASE_URL=http://127.0.0.1:<port>/p/<id>`、`ANTHROPIC_AUTH_TOKEN=<token>`、`ANTHROPIC_API_KEY=''`、`ANTHROPIC_MODEL`、`ANTHROPIC_DEFAULT_{OPUS,SONNET,HAIKU,FABLE}_MODEL`、`CLAUDE_CODE_SUBAGENT_MODEL`、`NO_PROXY=127.0.0.1,localhost` 等；`launch_environment.dart`），**不改写 `~/.claude`**（Claude Code 的 `--settings` 走临时文件 `ClaudeSettingsFile`，`process_transport_io.dart`）。代理内密钥按请求实时从 `ModelProviders.key(id)` 读取，不落盘到子进程参数。
- 附加：`WebSearch` 工具本地回退（`bao_websearch`）、Codex/Antigravity 多账号轮换与故障转移（`codex_accounts_io.dart`、`antigravity_accounts_io.dart`、`balancer` 策略 manual/fill-first/round-robin/most-remaining）、Gemini 签名存储 `<data>/cache/gemini-signatures`、用量记账 `UsageLedger`（`lib/usage/`：`<data>/state` 记录、价格表 `usage_prices.dart`、配额窗口 `usage_quota.dart`、`agy/claude_usage_meter.dart`）。

### 3.3 凭据存储 `SecretStore`（`secret_store_io.dart`）
- macOS：登录钥匙串 `security`（service `BaoCode`）；Windows：DPAPI（`windows_dpapi.dart`）；Linux：Secret Service；失败回退到 `<data>/secrets` 文件（`FallbackSecretStore`）。插件 `configSchema` 中 `"secret": true` 字段同样存此处，经 `initialize`/`plugin/configUpdated` 注入，可 `ctx.host.getSecret/setSecret/deleteSecret`。

### 3.4 模型目录/图标/用量
- `model_icons.dart`、`model_brand.dart`、`model_display_name.dart`、`featured_upstreams*.dart`、`auxiliary_model_menu.dart`、`plugin_quota_windows.dart`；资源 `assets/model_icons/*.svg`、`assets/provider_logos/{antigravity.png,claude.svg}`。
- 用量：`lib/usage/usage_ledger.dart`、`usage_record.dart`、`usage_query.dart`、`usage_tools.dart`（模型价格查询/更新 MCP 工具）；代理对上游调用逐条记录 token/成本/首字延迟。

## 4. Bots 模块（`lib/bots/`）
- 每个 bot 是 `<data>/bots/<id>/` 文件夹：`BOT.md`（身份卡 frontmatter）、`STYLE.md`、`MEMORY.md`、`SELF.md`、`LATER.md`、`WATCH.md`、`EVENTS.md`、`PEOPLE.md`、`timeline/YYYY-MM-DD.md`、头像；共享 `WORLD.md`、`USER.md`（`bot_files.dart`、`bot_life.dart`）。
- `Bots`（1,850 行）把 bot 跑成专门的 Claude Code 会话（`KernelRegistry`），通过 `ClaudeSdkGate` 授予定制 MCP 工具（`mcp__baocode__bot_*`，`bot_tools.dart`），工具白名单见 `bot_permissions.dart`（WebSearch/WebFetch/Bash/Read/Edit/Write/NotebookEdit/ToolSearch/Task/TaskStop/Skill）。
- 提示词：`bot_prompt.dart`（`<bot_rules>`、`<bot_say>`/`<bot_narrate>`/`<bot_show_chat>` 输出协议）；群聊 `bot_groups.dart`（`groups/<id>/messages.jsonl` + `chat.md`，接力式 pass 机制，可 `@` 指定）；事件节奏 `bot_pacer.dart`；规则匹配 `bot_watch.dart`（`waiting/failed/done/running -> tell/notify/ignore`）。与手机端 link（`lib/link`、`bao_link`）协作。

## 5. `kernels/` 目录是什么
- **TypeScript workspace**（Bun workspaces，`kernels/package.json`），**Bun 直接执行 `.ts`，无构建步骤、无外部 npm 运行时依赖**；测试 `cd kernels && bun test`。
- 构成：`sdk/`（`@baocode/kernel-sdk`：`defineKernel`、`createSessionEmitter`、`ForeignBrief`、MCP loopback 辅助、账户均衡器、types，4,510 行）；`acp/`（`@baocode/kernel-acp`：`AcpClient` + `createAcpKernel`，封装 ACP 生命周期/session 更新翻译/权限/fs/terminal/权限请求，6,112 行含测试）；`host/`（`@baocode/kernel-host`：`runner.ts` 2,053 行，NDJSON JSON-RPC 2.0 host runner，经 `Bun.plugin` 注入 sdk/acp，按 `instanceId` 多路复用会话）；`plugins/codex`（4,174 行 index + client/mcp/accounts/swarm 等，共 22 个 src）；`plugins/antigravity`（798 行 index + runtime/transport/accounts/cli/status/swarm，共 14 个 src）；`catalog.json` 为「自定义→插件」展示的官方插件索引。
- **宿主启动命令**：`bun run --smol <runtime>/runner.js --plugin <dir> --entry <entry> --sdk <sdk.js> --acp <acp.js>`（`lib/kernel/plugins/plugin_process_io.dart` `buildRunnerArgs`），工作目录=插件目录，stdin/stdout JSON-RPC，stdout 被 runner 重定向防污染。另支持第三方插件（GitHub/npm/本地目录），远端主机经 `channelFactory`/`remoteLauncher`（`bao_remote`、`baocode-server`）。
- **随 app 分发**：`dart run tool/bundle_kernel_host.dart` 从 `kernels/` 生成 `assets/kernel_host/{runner.js,sdk.js,acp.js,bundled.tar.gz,catalog.json,VERSION}`（`pubspec.yaml:148` 声明为 asset）。当前仓库已含产物（`assets/kernel_host/`，bundled.tar.gz 约 275KB）。运行时解压到 `<data>/kernels/.runtime/<VERSION>/`；Bun 需要单独获取（`<data>/tools/bun` 下载或系统 PATH）。

## 6. 网络层
- `lib/network/`：不是 HTTP 客户端抽象，而是**全局出口代理与 TLS 策略**。`NetworkProxy.instance`（`network_proxy_io.dart`）按 `settings.json` 的 `http.proxyMode`（system/manual/off）与 `http.proxy` 解析系统代理（Windows 读注册表 `HKCU\...\Internet Settings`，FFI 实现；macOS/Linux 系统设置/环境变量），为所有 `HttpClient` 提供 `findProxy` 与环境变量（同时传给 Claude Code/插件子进程）；`tls.dart` 合并系统 CA 与 Mozilla roots；`http_timeout.dart` 提供带取消/空闲超时的请求；`connection_test.dart` 列出探测站点。
- 依赖：仅 `dart:io`（无第三方 HTTP/WS 库）。WebSocket：`lib/link`、`bao_remote` 等使用 `dart:io` WebSocket/自研；`lib/models/proxy/watched_socket.dart` 为可中止的 loopback socket。
- `lib/channel/` 与网络传输无关，是**分发渠道版**（渠道标识、站点 `baocode.dev/channels.json` 白标、账号站登录 new-api/sub2api、系统 WebView 登录窗 `baocode/login_window` MethodChannel）；网页版为 stub。

## 7. 与 Flutter 的接口边界
- `packages/bao_agent`：**完全无 Flutter**（pubspec 仅 crypto/html/image/path/yaml + `bao_websearch`），可作为独立 Dart 包复用；dev 依赖 `flutter_test` 仅用于测试运行器。
- `lib/models`、`lib/kernel`、`lib/orchestrator`、`lib/bots`、`lib/network`、`lib/forge` 等均 **import `package:flutter/foundation.dart` 或 `material.dart`**，与 UI 共享 `ChatItem`（`lib/chat/chat_models.dart`）、`IconData`、`ChangeNotifier`，不是独立包；移植需保持同等分层或剥离。
- `lib/debug` 同样为 Flutter 耦合的 VS Code DAP 移植，与 agent 核心无调用关系。

## 8. 移植要点与风险
1. **外部进程依赖**：Claude Code CLI（`claude`，首次自动下载）、Codex CLI（`codex`，npm 安装）、Antigravity CLI（`antigravity`/`agy`，官方 release feed 下载校验）、Bun 1.4.2（插件宿主）、`rg`（core_ripgrep）、Bash（Windows 下 BaoCode Bash/ConPTY，`packages/bao_conpty`、`lib/bash_exe`）。无 Rust 依赖；Node 不作为运行时需求（仅插件安装建议 npm）。
2. **`~/.claude` 耦合**：内置核心与 Claude Code 存续读写同一 `~/.claude`（projects JSONL、settings.json、CLAUDE.md、agents/skills/hooks）。模型代理本身不写 `~/.claude`，但 `claude_settings_guard.dart` 与 `ClaudeSettingsFile` 会读写其设置。1t-code 复刻需决定兼容或改名，改动面大。
3. **数据目录**：`DataDirectory`（`lib/platform/data_dir.dart`）：默认平台应用数据目录，可由 `BAOCODE_DATA_DIR` 或 `~/.baocode/config-dir.json` 指定；布局 `User/settings.json`、`state/`、`kernels/`、`tools/bun`、`bots/`、`claude/`、`secrets/`、`pastes/`、`cache/` 等。
4. **协议面巨大**：kernel Wire Protocol v2 共 25+11 能力、30+ `session/*` 方法、20+ `host/*` 回调（`kernels/README.md` 完整表）；`lib/kernel/plugins/plugin_claude_transport.dart`（5,533 行）与 `plugin_event_codec.dart`（1,220 行）是主要复杂度；`claude_code_kernel.dart`（6,458 行）+ `claude_code_translator.dart`（4,226 行）同样庞大。
5. **多平台特化**：macOS 钥匙串 `security`、Windows DPAPI/注册表 FFI、Linux Secret Service、系统证书加载、Windows `login_window` 原生窗口 MethodChannel、`bao_remote` 远端 `baocode-server`；移植需逐个替换。
6. **构建产物**：修改 `kernels/**` 后须重新运行 `dart run tool/bundle_kernel_host.dart` 更新 `assets/kernel_host/`（校验 VERSION 与 `expectedBunVersion`），否则 app 内嵌插件与源码漂移；官方插件更新另经签名注册表 `dl.baocode.dev/plugins/api-1/index.json`（Ed25519）。
7. **测试**：`packages/bao_agent/test` 27 文件约 11k 行（纯 Dart 假模型 `fake_api.dart`/`fake_model.dart`）；`test/kernel`、`test/models`、`test/channel`、`test/bots` 为 Flutter 测试；`kernels/**/test` 为 `bun test`；e2e 真实 CLI 测试带 tag（`e2e`），CI 默认不跑。
8. **建议移植顺序**：先 `bao_agent`（独立核心 + Anthropic client）→ `lib/models` 的 provider/SecretStore/ModelProxy（可独立验证翻译器）→ `AgentKernel` 抽象与 `PluginProcess`/runner 协议 → 再移植 `orchestrator`、`bots`。
