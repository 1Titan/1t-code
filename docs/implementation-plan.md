# 1t-code 实现计划：Dart 编写的 TUI 优先 Agent Harness

> 版本：v1.0（2026-12-27）· 阶段：计划，**不含代码**
> 范围：整体架构、与 Claude Code / Codex 的能力对照、分阶段里程碑、验收与风险。
> 注：竞品能力来自公开资料的既有认知，**P0 阶段必须逐项对照官方文档复核**（见 §9 假设）。

---

## 1. 目标与口径

**一句话目标**：用 Dart 3 做一个以全屏 TUI 为一等界面的 coding agent harness，核心能力（agent loop、工具、权限沙箱、记忆与压缩、MCP、skills、hooks、subagents、会话恢复与回退、headless 自动化）对标 Claude Code 和 Codex；差异点是多模型 provider 与跨平台单文件二进制。

**口径**：
- 「对标」= 同一能力域有可用实现，且通过 §8 的验收任务集；不要求 UI 像素级或配置格式逐字兼容。
- 「超越」仅指多 provider、原生 Windows 体验、单二进制分发三项；其余不做"全面超过"的承诺。
- 「里程碑完成」= 该阶段交付项全部可用 + 验收指标达到 + 测试通过；口头完成不算。

**约束**：
- 语言锁定 Dart 3（本机 3.14.5 stable）；目标平台 Windows 11 / macOS / Linux。
- TUI 是主界面；CLI 参数和 headless 模式只服务于自动化与集成，不作为主要交互形态。
- 首版不依赖云端服务；用户自备 API Key。
- 单人 + AI 辅助开发节奏估计；工期给区间，给不出精确日期。

---

## 2. 事实、推断与未知

| 类别 | 内容 |
|---|---|
| 事实 | Dart 3.14.5 已安装；项目目录目前只有 `AGENTS.md` 与 `.claude/skills/wish-coding`；Dart 标准库无 PTY、无终端 raw mode、无 OS 沙箱 API；pub.dev 生态里 Dart TUI 库规模小、维护度不一（`dart_tui`、`nocterm`、`pixel_prompt` 等，需逐一验证）。 |
| 事实（竞品，待复核） | Claude Code：终端交互界面、内置文件/搜索/Shell/Web 工具、CLAUDE.md 记忆、权限模式与规则、hooks、skills、subagents、MCP、自定义 slash commands、会话恢复、checkpoint/rewind、headless `-p` 与 stream-json、SDK、IDE 集成、插件市场、后台任务。Codex CLI：Rust 全屏 TUI、审批模式 + OS 级沙箱（macOS Seatbelt / Linux Landlock 或 seccomp）、AGENTS.md、MCP、`codex exec` 非交互、会话 resume、多模型 provider 配置、云端 Codex 任务。 |
| 推断 | 1）自研终端渲染核心可控且成本可接受（约 2–3k 行），第三方库成熟度不足的概率较高；2）Windows 下 PTY、raw 输入、resize 是最大平台风险，需 FFI；3）OS 级沙箱三平台能力不对等，Windows 最弱，必须允许降级为"审批门控"。 |
| 未知 | 哪些 Dart TUI/PTY/MCP 包可用且活跃；目标用户以哪个 provider 为主（影响默认模型与 tool 格式优先级）；是否需要远程控制 / 云端任务（影响是否引入 daemon 架构）；是否需要与 CLAUDE.md / AGENTS.md / `.claude/` 目录格式兼容。 |

---

## 3. 产品范围

### 3.1 首版必须有的能力（对标基线）
- 全屏 TUI：对话流、流式 markdown、工具调用卡片、diff 预览、权限确认弹窗、输入编辑器（多行、粘贴、@文件补全、/命令补全）、状态栏（模型、模式、token/费用、上下文占用）、TODO 面板、会话选择器、主题与键位配置。
- Agent loop：流式输出、并行只读工具、串行写工具、取消、超时、重试、多轮直到完成或触达上限。
- 内置工具：Read、Write、Edit/MultiEdit、Glob、Grep、Bash（Windows 下 PowerShell/cmd 可选）、WebFetch、WebSearch、TodoWrite、Task（subagent）、Skill、AskUserQuestion、NotebookEdit。
- 权限与安全：allow/ask/deny 规则、工作区边界（路径规范化 + 符号链接/junction 检查）、危险命令检测、多档权限模式、pre/post 工具 hooks、三平台沙箱（可降级）、日志脱敏。
- 上下文与记忆：CLAUDE.md 与 AGENTS.md 分层加载、系统提示词组装、自动压缩 + 手动 `/compact`、token 与费用统计、prompt caching（按 provider 能力）。
- 扩展：MCP 客户端（stdio + Streamable HTTP）、skills（`SKILL.md` 渐进披露）、自定义 slash commands、subagents 定义、hooks、插件打包。
- 会话：JSONL 持久化、resume、fork、checkpoint/rewind（会话 + 文件快照）、FTS 搜索。
- 多 provider：Anthropic Messages API、OpenAI Responses API、OpenAI 兼容端点（DeepSeek、Qwen、Ollama、LM Studio 等）、Gemini（可选）。
- 自动化：`1t exec` headless、stream-json 输出、ACP（Agent Client Protocol）服务端供编辑器接入。

### 3.2 明确不做（首版非目标）
- 云端托管任务、GitHub App、浏览器/计算机操作（computer use）。
- 企业级管理后台、SSO、审计导出。
- 移动端或 Web 界面。
- 与 Claude Code / Codex 的配置文件逐字段兼容（可提供导入转换，但不保证）。

### 3.3 差异化
| 方向 | 内容 |
|---|---|
| 多 provider | 同一会话可切换 provider/model；能力描述符驱动工具格式与缓存策略。 |
| 跨平台单文件 | `dart compile exe` 产出原生二进制；Windows 作为一等平台。 |
| TUI 原生 | 不是"CLI 加壳"；键盘优先、可配置键位、线性/纯文本降级模式。 |
| 可嵌入核心 | 核心与 TUI 解耦，便于以后加 daemon、IDE 插件或远程控制。 |

---

## 4. 整体架构

### 4.1 架构风格与关键决策

**决策 D1：事件溯源核心 + 多前端。** 会话中所有状态变化都是事件（用户消息、模型增量、工具调用、权限请求/决定、工具结果、压缩、检查点、模式切换、错误）。TUI、headless、ACP 三个前端只做两件事：把输入翻译成命令（Command）发给引擎；订阅事件流并投影成本地状态。持久化就是事件日志追加（JSONL）。好处：resume/fork/rewind 天然成立；headless 与 TUI 行为一致；核心可测试。

**决策 D2：先单进程，后可选 daemon。** 首版每个 `1t` 进程内直接运行引擎。但核心是纯 Dart 库 + 命令/事件边界，未来拆分本地 daemon（多客户端、远程控制）不需要重写核心。

**决策 D3：自研终端渲染核心，widget 层按需。** 采用"单元缓冲区 + 行级 diff + 同步输出"的自研渲染层（约 2–3k 行），不把 TUI 库当作架构依赖；M0 用 spike 验证 `nocterm` 等库能否直接替代，若满足需求则收缩自研范围。

**决策 D4：端口与适配器。** 领域核心（会话、循环、权限规则、上下文预算）不依赖文件系统、网络、进程、终端；这些通过显式端口注入，便于测试与平台适配。

**决策 D5：Provider 归一化。** 内部统一消息/内容块/工具调用/流式增量/用量模型；每个 provider 适配器负责协议差异与能力声明（上下文窗口、工具格式、推理块、图片、缓存、结构化输出）。

### 4.2 分层与包结构

```
┌──────────────────────────────────────────────────────────────┐
│ 前端层 apps/cli · packages/tui · packages/headless · packages/acp │
├──────────────────────────────────────────────────────────────┤
│ 应用编排 packages/engine（agent loop）· packages/context · packages/sessions │
├──────────────────────────────────────────────────────────────┤
│ 能力层 packages/tools · packages/permissions · packages/sandbox        │
│        packages/mcp · packages/extensions · packages/subagents        │
├──────────────────────────────────────────────────────────────┤
│ 适配层 packages/providers · packages/config · packages/terminal(平台)  │
├──────────────────────────────────────────────────────────────┤
│ 领域核心 packages/core（纯 Dart：事件、消息、错误、值对象）            │
└──────────────────────────────────────────────────────────────┘
```

```
1t-code/
├─ apps/cli/                  # 入口二进制 1t，装配依赖、解析启动参数
├─ packages/
│  ├─ core/                   # 领域模型、事件、命令、结果类型、错误（无 I/O）
│  ├─ engine/                 # agent loop、并发调度、上下文组装、重试与取消
│  ├─ providers/              # anthropic / openai-responses / openai-compatible / gemini
│  ├─ tools/                  # 工具契约 + 内置工具实现
│  ├─ permissions/            # 规则引擎、模式、路径边界、危险命令检测
│  ├─ sandbox/                # 三平台沙箱 + 降级策略
│  ├─ context/                # 记忆文件、系统提示词、skills 发现、压缩算法
│  ├─ sessions/               # JSONL 存储、索引、FTS、快照/回退
│  ├─ mcp/                    # MCP 客户端与服务器生命周期
│  ├─ extensions/             # hooks、slash commands、subagents 定义、插件加载
│  ├─ terminal/               # 终端能力探测、raw 输入、resize、PTY、图片协议（FFI）
│  ├─ tui/                    # 渲染器、布局、组件、键位、主题
│  ├─ headless/               # exec、json/stream-json 输出、CI 集成
│  ├─ acp/                    # Agent Client Protocol 服务端
│  ├─ config/                 # 分层配置、schema 校验、密钥读取
│  └─ testkit/                # 假 provider、假终端、golden 辅助
├─ docs/
└─ tool/                      # 脚本：构建、发布、基准任务集
```

依赖规则：`core` 不依赖任何包；`engine` 依赖 `core` + 端口接口；`providers/tools/sessions/...` 实现端口；`tui/headless/acp` 只依赖 `core` 事件/命令与 `engine` 门面；禁止前端包互相依赖；禁止核心反向依赖 TUI 或平台 FFI。

### 4.3 领域模型（`packages/core`）

| 类型 | 说明 |
|---|---|
| `SessionId` / `TurnId` / `ToolCallId` / `RequestId` | 值对象标识 |
| `Message` | `role`（system/user/assistant/tool）+ `List<ContentBlock>` |
| `ContentBlock` | `text` / `thinking` / `toolUse` / `toolResult` / `image` / `document`（sealed class） |
| `ToolSpec` | 名称、描述、JSON Schema、风险等级（只读/写/执行/网络）、并发属性、权限类别 |
| `ToolCall` / `ToolResult` | 参数（已校验）+ 结果（内容块、isError、元数据：耗时、截断标记） |
| `PermissionMode` | `default` / `acceptEdits` / `plan` / `bypassPermissions`（名称可调；`plan` 为只读规划模式） |
| `PermissionRule` | 工具模式匹配 + 参数匹配 + 来源（user/project/local/session）+ allow/ask/deny |
| `ProviderCapabilities` | 上下文窗口、最大输出、工具调用格式、推理块、图片、缓存、计费表 |
| `TokenUsage` | 输入/输出/缓存读/缓存写 token、费用估算 |
| `AgentEvent` | sealed 层级，见下 |
| `AgentCommand` | `SubmitUserMessage` / `Cancel` / `AnswerPermission` / `SwitchMode` / `Compact` / `RewindTo` / `ForkSession` / `SetModel` 等 |
| `HarnessError` | 按恢复动作分类：`ConfigError` / `AuthError` / `RateLimited(retryAfter)` / `ProviderError(status, code)` / `ToolError` / `PermissionDenied` / `Cancelled` / `ContextOverflow` / `SandboxUnavailable` / `PlatformError` |

**事件流示例（每步都落盘）**：
`SessionStarted → UserMessageSubmitted → ModelRequestStarted → AssistantDelta* → AssistantMessageCompleted → ToolCallScheduled* → PermissionRequested → PermissionDecided → ToolStarted → ToolOutputDelta* → ToolCompleted → ModelRequestStarted → ... → TurnCompleted`
以及 `ContextCompacted`、`CheckpointCreated`、`ModeChanged`、`ErrorOccurred`、`SessionResumed`、`SessionForked`、`Rewound`。

事件都带单调递增 `seq`、时间戳、可选 `requestId`。投影器（reducer）是纯函数：`SessionState reduce(SessionState, AgentEvent)`，TUI 与测试共用。

### 4.4 Agent Loop（`packages/engine`）

1. **输入校验与入队**：同一会话单写入者；运行中收到新用户消息进入队列（可配置为追加或打断）。
2. **上下文组装**：系统提示词 + 记忆文件 + skills 索引 + 工具定义 + 可选子代理/输出风格 + 对话历史（已压缩形态）+ 当前用户输入。超过预算时先微压缩、再自动摘要压缩、仍超则拒绝并提示（不静默截断历史）。
3. **模型调用**：通过 `ModelProvider.stream(request)` 得到增量流；客户端超时（首字节超时 + 空闲超时 + 总时长由最大轮次兜底）；错误在 provider 适配器单层重试（仅可重试错误：429/5xx/网络中断且未产生有效输出），指数退避 + 抖动，尊重 `Retry-After`，受总预算约束。
4. **增量处理**：文本/推理增量实时发事件；工具调用参数流式累积，完成后做 JSON Schema 校验；不合法参数不执行，作为工具错误回给模型一次（可配置重试次数）。
5. **工具调度**：
   - 按工具声明的并发属性分组：只读批并行（上限 8，可配），写/执行/网络批串行；同一文件路径的写操作永不并行。
   - 每个工具先过 `PermissionEngine`：deny → 直接返回拒绝结果；allow → 执行；ask → 发 `PermissionRequested` 给前端并挂起该调用，其他可并行的调用不阻塞（若用户取消则整批取消）。
   - 执行时注入超时、取消令牌、工作目录、沙箱策略；输出超限截断并标注，完整输出存会话附件。
6. **循环终止条件**：无工具调用且模型结束本轮；或触达最大轮次（默认 50，可配）；或预算上限；或用户取消；或不可恢复错误。每轮结束产生 `TurnCompleted` 与 usage 汇总。
7. **持久化**：事件先落盘后对外广播（尽力而为的写盘错误上报为 `SessionStorageError`，不静默丢弃）。
8. **代码检查点**：每次写工具执行前，在 shadow git 仓库记录受影响文件旧版本；`rewind` 可恢复文件与对话到指定事件。

**取消与背压**：取消通过 `CancellationToken` 传播：中止 HTTP 流（`StreamSubscription.cancel`）、杀进程树（Windows `taskkill /T` 或 Job Object，POSIX 进程组信号）、丢弃工具结果并写入 `Cancelled` 事件。TUI 消费事件慢时，引擎对增量事件做合并（coalesce），只保留最新文本增量，不阻塞工具执行。渲染不做 I/O，副作用只在事件/生命周期边界触发。

### 4.5 Provider 适配层（`packages/providers`）

| 适配器 | 协议要点 | 首版优先级 |
|---|---|---|
| Anthropic Messages | 流式 SSE、tool_use/tool_result 块、prompt caching breakpoints、推理块、图片 | P0（M1） |
| OpenAI Responses | Responses API 流式事件、内置 function calling、推理摘要、prompt caching 字段（若可用） | P1（M1） |
| OpenAI Chat Completions 兼容 | 面向 DeepSeek/Qwen/Ollama/LM Studio 等；不支持项按能力声明降级 | P1（M2） |
| Gemini | 可选，按用户需求排后 | P3 |

**统一契约**：`Stream<ModelEvent>`，`ModelEvent` = `messageStart` / `textDelta` / `thinkingDelta` / `toolCallStart|argsDelta|toolCallEnd` / `usage` / `messageStop` / `error`。每个 provider 声明 `ProviderCapabilities`，引擎据此决定：是否发送缓存标记、是否传图片、字符串工具参数如何校验、上下文窗口取值。**不按错误消息字符串判断错误类型**，用状态码 + 结构化错误体映射到 `HarnessError`。API Key 只从环境变量或系统密钥链读取，不写入配置文件、不打印到日志。

### 4.6 工具系统（`packages/tools`）

**工具契约**：名称、描述、JSON Schema（严格校验：未知字段策略、类型、枚举、长度上限）、风险等级、并发属性、`execute(input, ToolContext)` 返回 `ToolResult`+事件流（长输出支持增量事件给 TUI）。

| 工具 | 行为要点 | 风险 |
|---|---|---|
| Read | 行号输出、`offset/limit`、大文件分页、二进制检测、图片转 image block | 只读 |
| Write | 覆盖/新建，写前保存快照，返回 diff 摘要 | 写 |
| Edit / MultiEdit | 字符串精确替换，必须唯一匹配；失败给出相似位置提示；写前快照 | 写 |
| Glob | 基于目录遍历（忽略 `.gitignore`/默认排除），按修改时间排序 | 只读 |
| Grep | 优先调用外部 ripgrep（存在时），否则内置纯 Dart 实现；支持正则、glob、上下文行 | 只读 |
| Bash / Shell | 非交互命令执行；Windows 下默认 PowerShell 或按配置；超时、输出上限、进程树清理；长时命令可转后台任务 | 执行 |
| WebFetch | 抓取 + 转 markdown + 大小上限；出站目标限制（默认拒绝内网/环回地址，除非显式配置）；内容标记为不可信 | 网络 |
| WebSearch | 可插拔搜索后端（按配置），无后端时工具明确返回"未配置"而非假装可用 | 网络 |
| TodoWrite | 会话内任务清单，驱动 TODO 面板 | 状态 |
| Task | 启动 subagent：独立上下文、工具子集、最大深度与轮次；返回结果摘要 | 执行/委派 |
| Skill | 加载 `SKILL.md` 及其引用的资源文件（渐进披露） | 只读 |
| AskUserQuestion | 结构化向用户提问（TUI 渲染为选项表单） | 状态 |
| NotebookEdit | 编辑 Jupyter cell | 写 |
| MCP 工具 | 动态注册为 `mcp__<server>__<tool>` | 按 MCP 注解，默认 ask |

**权限元数据**：每个工具调用在执行前把参数归一化为"权限目标"（如 Bash 的命令字符串、Edit 的绝对路径），供规则匹配与弹窗展示。

### 4.7 权限与安全（`packages/permissions` + `packages/sandbox`）

**检查顺序（确定性）**：
`hooks PreToolUse → 规则评估（deny > ask > allow，按 user/project/local/session 来源合并）→ 模式覆盖（plan 模式强制只读；bypass 仅允许在非 root 且显式配置时跳过 ask）→ 路径边界（写/删必须落在工作区或额外授权目录内；解析符号链接、Windows junction 与 `..`）→ 危险命令检测（`rm -rf /`、磁盘格式化、关系统进程、curl|sh 等降级为 ask 或 deny）→ 沙箱策略选择 → 执行 → hooks PostToolUse`。
- 用户回答「始终允许」时生成规则并对 `(工具, 目标)` 做稳定匹配，持久化到项目或用户配置（由用户选择）。
- hooks 是外部 shell 命令：通过 stdin 传 JSON、stdout 读 JSON 决定，设置超时与非零退出策略；hook 失败默认不阻断，可配置为阻断。

**沙箱能力矩阵（目标，M0 验证）**：

| 平台 | 机制 | 覆盖 | 降级 |
|---|---|---|---|
| macOS | `sandbox-exec` (Seatbelt profile) | 文件读写限制 + 网络开关 | 不可用时退回审批门控并提示 |
| Linux | Landlock + seccomp（`bwrap` 可选） | 文件、网络、进程 | 内核不支持则退回审批门控 |
| Windows | 受限令牌 + Job Object（最低权限），或引导用户使用 WSL2 | 尽力限制写目录与子进程清理 | 无法强限制时**明确标注"无 OS 沙箱"**，只靠审批与命令分析 |

原则：无法证明安全时降级并让用户可见，不假装已隔离。日志脱敏（`Authorization`、`*_KEY`、`*_TOKEN`、疑似密钥正则替换为 `***`）。

### 4.8 上下文与压缩（`packages/context`）

- **记忆文件层级**（从低到高优先级）：用户级 `~/.1t/1t.md`、用户级 `~/.claude/CLAUDE.md` 只读兼容（可选）、项目级 `/AGENTS.md` 与 `CLAUDE.md`（从仓库根到当前目录逐级）、项目本地 `AGENTS.local.md`（gitignored）、子目录按需加载。带长度上限与"已加载文件"提示，防重复注入。
- **系统提示词**：稳定段（身份、工具规则、安全规则）+ 动态段（环境：cwd、OS、shell、git 状态、日期；记忆文件；skills 索引；模式说明）。稳定段放前面以利用 prompt caching。
- **Skills 渐进披露**：启动只注入每个 skill 的 name + description（≤400 字符），模型调用 `Skill` 工具时才加载正文与按需读取 `references/`。
- **压缩策略**：每个请求前估算 token = 已用 + 系统 + 工具定义 + 输出预留；超过窗口 80% 触发微压缩（清除旧工具输出全文、保留摘要占位），仍超则摘要压缩（保留最近 N 轮 + 结构化摘要：目标、已完成、未完成、关键事实、文件清单），写入 `ContextCompacted` 事件并标注边界，不修改历史事件本身。
- **用量统计**：每次响应记录 usage 与费用（价目表可配置）；`/cost`、`/context` 命令可查。

### 4.9 会话、索引与检查点（`packages/sessions`）

- 目录：`~/.1t/projects/<workspace-hash>/<session-id>/events.jsonl` + `meta.json` + `attachments/` + `shadow.git/`。
- `events.jsonl` 只追加；resume 重放事件重建 `SessionState`；fork 复制到新 session 并写入分叉点；rewind 截断对话到目标事件并恢复文件快照。
- 索引：SQLite（`package:sqlite3`）存 session 元数据 + FTS5 全文检索（是否可用需 spike）；不可用时退化为 JSON 元数据文件 + 轻量扫描。
- 迁移：`schemaVersion` 字段，读取旧版本时迁移。

### 4.10 扩展体系（`packages/extensions` + `packages/mcp`）

- **MCP 客户端**：stdio 与 Streamable HTTP 两种传输；服务器配置来自分层配置；启动时 `initialize` + `tools/list`，工具动态注册；支持 OAuth 的 HTTP 服务器；调用超时、结果大小上限、失败不影响其他服务器；`/mcp` 面板管理（状态、重启、工具列表）。
- **Hooks**：事件点 `SessionStart`、`UserPromptSubmit`、`PreToolUse`、`PostToolUse`、`Stop`、`SubagentStop`、`PreCompact`、`Notification`；支持 shell 命令与 HTTP 两种执行器；JSON 输入输出约定；超时可配。
- **Slash commands**：`~/.1t/commands/*.md` 与 `.1t/commands/*.md`、`$ARGUMENTS` 替换、按需内联 `!command` 输出；内置命令（`/help` `/model` `/mode` `/compact` `/context` `/cost` `/clear` `/resume` `/rewind` `/mcp` `/skills` `/agents` `/config` `/init` `/review` 等）。
- **Subagents**：`~/.1t/agents/*.md` 与 `.1t/agents/*.md` 定义（name、description、tools、model、system prompt）；`Task` 工具启动独立上下文的子代理，默认最多嵌套 2 层、每层工具受白名单限制、结果只回传摘要；支持后台任务与 git worktree 隔离（M6）。
- **Skills**：兼容 Agent Skills 风格目录（`SKILL.md` frontmatter `name`/`description` + 正文 + `references/`），发现路径：`~/.1t/skills`、`.1t/skills`、`.agents/skills`、`.claude/skills`（只读兼容）。
- **Plugins**：把 commands/skills/agents/hooks/MCP 配置打成一个目录包，可安装到 `~/.1t/plugins/<name>`；市场与签名留到 M8 之后。

### 4.11 TUI 架构（`packages/tui` + `packages/terminal`）

**设计原则**（沿用前端设计规范的终端映射）：内容先于装饰；反馈安静准确；状态闭环（空闲 / 流式输出 / 工具执行中 / 等待审批 / 压缩中 / 出错 / 已取消）；不用颜色作为唯一信号（同时用图标 `✓ ✗ ⚠ …` 与文字标签）；键盘可完成全部主任务。

**分层**：
1. `terminal`：能力探测（UTF-8、TERM、COLORTERM truecolor、`NO_COLOR`、Windows Terminal/ConPTY、终端尺寸、Kitty 键盘协议、bracketed paste、鼠标、同步输出 DEC 2026、图片协议）；raw mode 进入/退出（异常路径也要恢复终端状态）；resize 事件（POSIX SIGWINCH；Windows Console FFI）；PTY 分配（子进程需要时）。
2. `renderer`：`CellBuffer(width × height)`（字符 + 显示宽度 + 前景/背景/样式）；行级 diff，只输出变化的行与列；合并帧（最小 33ms 间隔，约 30fps 上限，流式文本按帧合并）；裁剪与宽字符（CJK、emoji、组合字符）处理；同步输出包裹一帧防闪烁。
3. `layout/widgets`：垂直 Flex（主区 + 状态栏）、滚动视口（虚拟化，只渲染可见行）、markdown 渲染（标题、列表、代码块、表格、行内样式，增量解析）、diff 视图（红绿 + `+/-` 双信号 + 折叠）、工具卡片（标题、参数摘要、耗时、展开详情）、thinking 折叠块、弹窗（权限确认、模型选择、会话选择、帮助）、输入编辑器（多行、光标、选区、撤销、历史、粘贴、@路径补全、/命令补全）、状态栏、TODO 面板、spinner 与工具运行计时。
4. `app`：`SessionState` 投影（从事件流 reducer 得到）+ 本地 UI 状态（焦点、滚动位置、弹窗栈、输入框草稿）；`Update → View` 单向数据流；键位映射表（可配置 `keybindings.json`）；主题令牌（语义色：`bg/surface/text/muted/primary/success/warning/danger/border/focus`，提供 dark/light/16-color/无色降级）。
5. `event bridge`：引擎事件流 → 合并 → 触发重绘；输入 → `AgentCommand`；等待审批时焦点移到弹窗并在关闭后归还输入框。

**默认键位（草案，参考 Claude Code 习惯并可在配置中改）**：`Enter` 发送 / `Shift+Enter` 或 `Alt+Enter` 换行（不支持修饰键的终端用 `\` 续行）；`Esc` 中断当前轮；`Ctrl+C` 取消输入或中断，空输入双击退出；`Shift+Tab` 循环切换权限模式；`Ctrl+L` 清屏；`Ctrl+R` 历史/会话搜索；`Tab` 补全；`↑/↓` 历史；`PgUp/PgDn` 或 `Ctrl+U/D` 滚动对话；`?` 或 `F1` 打开帮助。
**降级**：非交互环境或 `--plain` 输出线性文本日志（等同于 transcript，无光标控制），供 CI、读屏和受限终端使用。

### 4.12 自动化与集成接口

- `1t exec "任务" [--output-format text|json|stream-json] [--permission-mode …] [--max-turns N] [--cwd …]`：复用同一引擎，stdin 可传入上下文，stream-json 每行一个事件，退出码区分成功/失败/被拒绝/超时。
- `1t resume <session-id> --print`、`1t sessions list|fork|export`。
- **ACP 服务端**（M6）：实现 Agent Client Protocol（JSON-RPC over stdio），让 Zed / JetBrains 等编辑器把 1t-code 作为外部 agent 调用。
- 库形态：`package:1t_core` / `package:1t_engine` 可供其他 Dart 程序嵌入（文档与稳定 API 承诺放到 M8）。

### 4.13 配置、密钥与可观测性

- **分层配置**：用户 `~/.1t/settings.json` → 项目 `.1t/settings.json` → 项目本地 `.1t/settings.local.json` → 环境变量 → 命令行参数（后者覆盖前者）；白名单合并/替换规则明确；JSON Schema 校验，未知字段告警不崩溃。
- **Provider 配置**：名称、类型（anthropic/openai/…）、baseUrl、模型列表（能力、上下文窗口、价格）、密钥引用（环境变量名或系统密钥链条目）。
- **密钥**：环境变量优先；系统密钥链（macOS Keychain、Windows Credential Manager、Linux Secret Service）通过 FFI 或调用系统命令实现，M0 验证可行性；配置文件只存引用名。
- **可观测性**：`~/.1t/logs/` 结构化日志（默认 info，`--debug` 提升），按 requestId 串联；`/doctor` 命令检查环境、终端能力、沙箱可用性、provider 连通性；可选 OpenTelemetry 导出放到 M8 以后。

### 4.14 错误模型与失败契约

| 场景 | 用户可见信息（可恢复） | 日志（技术细节） | 行为 |
|---|---|---|---|
| 鉴权失败 | "API Key 无效或未设置，请运行 `/config`" | 状态码、endpoint（不含密钥） | 不重试 |
| 429 / 5xx | "服务繁忙，正在重试（第 n 次，约 x 秒后）" | 响应头、requestId | 单层退避重试，有上限 |
| 上下文溢出 | "上下文已满，已自动压缩 / 请 `/compact`" | token 明细 | 先压缩再重试一次 |
| 工具参数非法 | 作为工具错误返回给模型 | schema 校验详情 | 最多重试 1 次 |
| 权限拒绝 | 工具卡片显示"已拒绝（规则/用户）" | 规则来源 | 结果回传模型，不中断会话 |
| 用户取消 | 输入框恢复可编辑，状态显示已取消 | — | 杀进程树、中止流 |
| 终端不可用 | 提示并切换 `--plain` 输出 | 探测结果 | 不抛栈 |
| 沙箱不可用 | 状态栏提示"无 OS 沙箱，仅审批门控" | 探测原因 | 继续但用户可见 |
| 写盘失败 | 明确报错并停止广播该事件 | 路径、errno | 不静默 |

不吞错；不把编程错误（违反不变量）伪装成用户错误；用户提示与日志分离。

---

## 5. Dart 特有技术与选型

| 主题 | 计划 | M0 需验证的问题 |
|---|---|---|
| TUI 渲染 | 自研 cell buffer + 行 diff；候选库 `nocterm`、`dart_tui`、`pixel_prompt` 只作参照或 widget 层 | 候选库是否支持 CJK 宽字符、resize、鼠标、raw 输入、维护活跃度 |
| 终端 raw mode / 输入解析 | `packages/terminal`：POSIX `termios` FFI；Windows `SetConsoleMode`（ENABLE_VIRTUAL_TERMINAL_INPUT） | 在 cmd、PowerShell、Windows Terminal 下的按键/粘贴/window resize 行为差异 |
| PTY | POSIX `openpty`/`forkpty` FFI；Windows ConPTY（`CreatePseudoConsole`）FFI | 是否有活跃 pub 包（如 `pty`）可直接用；Shell 工具首版是否先用 `Process.start` 非交互即可满足 |
| 文件监听/遍历 | `dart:io` `Directory.list`；大仓库用 isolate 并行，或调用 `rg --files` | Windows 长路径（>260 字符）处理 |
| 沙箱 | 子进程包装器 + 平台适配器；Windows 受限令牌需 FFI | 三平台最小可用方案与失败降级检测 |
| 数据库 | `sqlite3` 包 + FTS5 | Windows 原生库分发体积与打包 |
| MCP | 优先用官方/社区 Dart MCP SDK 的客户端实现；否则按规范自写 JSON-RPC（stdio 与 Streamable HTTP） | SDK 是否支持 Streamable HTTP 与 OAuth |
| JSON 解析 | `dart:convert` + `jsonPath` 风格访问；大流式用增量解析 | 流式 SSE 解析边界（跨 chunk 的事件） |
| 进程管理 | `Process.start(runInShell: false)` + 进程树清理；Windows Job Object 可选 | 杀进程树在 Windows 上的可靠性 |
| 并发 | Dart isolate 用于 CPU 密集任务（大目录遍历、diff 计算）；异步 I/O 在单 isolate 内 | TUI 主 isolate 不被文件遍历阻塞 |
| 进程内同步 | 单写入者 actor 模型（事件队列）+ `Completer`/`StreamController` | 共享可变状态的边界 |
| 构建与分发 | `dart compile exe`；GitHub Releases + 安装脚本（PowerShell/bash）；包管理分发（brew/scoop/winget）排到 M8 | 二进制体积（预计 10–25MB）、启动时间 |
| 自更新 | `1t update` 下载校验（SHA-256 + 签名）替换自身 | 暂缓到 M8 |

---

## 6. 能力对照矩阵

> 「Claude Code」「Codex」列基于公开资料的既有认知（截至 2026-12）；**★ 表示 P0 必须对照官方文档复核是否仍然准确或已有变化**。「1t-code 目标」列给出目标等级：`对标` = 同级；`超越` = 明确做得更好；`可选` = 视需求；`不做` = 非目标。

| # | 能力域 | Claude Code ★ | Codex（CLI / 云端）★ | 1t-code 目标 | 等级 | 里程碑 |
|---|---|---|---|---|---|---|
| 1 | 主界面 | 终端交互界面（全屏 TUI 化）+ IDE 面板 | CLI 全屏 TUI（Rust ratatui）；另有 IDE 扩展与云端 | 全屏 TUI 一等界面 | 对标 | M1–M2 |
| 2 | 模型 provider | Anthropic 模型为主，支持 Bedrock/Vertex 等托管入口 | OpenAI 模型为主，支持配置其他 provider | Anthropic、OpenAI、OpenAI 兼容、Gemini（可选），运行中切换 | **超越** | M1–M2 |
| 3 | 流式输出与推理展示 | 流式文本 + thinking 块 | 流式文本 + reasoning | 流式文本、可折叠 thinking | 对标 | M1 |
| 4 | 内置文件工具 | Read / Write / Edit / Glob / Grep / NotebookEdit | 读取、应用补丁、文件搜索、列表 | Read / Write / Edit / MultiEdit / Glob / Grep / NotebookEdit | 对标 | M1 |
| 5 | Shell 工具 | Bash 持久/非交互执行、后台运行 | shell 命令（受沙箱约束） | Bash（POSIX）/ PowerShell（Windows）、后台任务 | 对标 | M1/M6 |
| 6 | Web 能力 | WebFetch / WebSearch | 内置 web search（受配置约束） | WebFetch / WebSearch（可插拔后端） | 对标 | M7 |
| 7 | 任务清单 | TodoWrite + 任务面板 | plan/更新计划工具 | TodoWrite + TODO 面板 | 对标 | M1/M2 |
| 8 | 权限模式 | default / acceptEdits / plan / bypassPermissions 等，Shift+Tab 切换 | suggest / auto-edit / full-auto 等审批模式 | default / acceptEdits / plan / bypass，状态栏可见 | 对标 | M2–M3 |
| 9 | 细粒度权限规则 | settings 中 allow/ask/deny 规则（工具 + 参数模式） | 配置中审批与信任设置 | allow/ask/deny 规则、工作区边界、按项目或用户持久化 | 对标 | M3 |
| 10 | OS 级沙箱 | 依赖权限模式与容器/沙箱选项（★ 复核） | 原生沙箱：macOS Seatbelt、Linux Landlock/seccomp、Windows 支持情况待复核 | Seatbelt / Landlock / Windows 受限令牌，不可用明确降级 | 对标（Windows 可能弱于 Codex） | M3 |
| 11 | 危险命令防护 | 权限规则 + 钩子 | 沙箱本身限制影响面 | 规则 + 命令分析 + 沙箱 + hooks 多层 | 对标 | M3 |
| 12 | 项目记忆文件 | CLAUDE.md（多层、按目录、@import）；自动记忆（★ 复核） | AGENTS.md（全局 + 项目层级） | CLAUDE.md / AGENTS.md 分层加载 + 本地覆盖 | 对标 | M4 |
| 13 | 上下文压缩 | 自动 compact + 手动 `/compact`、微压缩 | 自动/手动 compact | 自动（80% 阈值）+ 微压缩 + `/compact` | 对标 | M4 |
| 14 | 用量与费用 | `/cost`、状态栏上下文占用 | 状态栏 token 用量 | `/cost` `/context`、状态栏 | 对标 | M4 |
| 15 | Prompt caching | Anthropic prompt caching | OpenAI 自动缓存 + 用量展示 | 按 provider 能力启用 | 对标 | M4 |
| 16 | 会话持久化 / 恢复 | `--resume`/`--continue`、会话列表 | `codex resume`、会话选择 | JSONL 事件日志、`/resume`、会话选择器、全文搜索 | 对标 | M1/M6 |
| 17 | 检查点 / 回退 | checkpointing 与 rewind 恢复代码与对话（★ 复核） | `/undo` 或等效会话回退（★ 复核） | shadow git 快照 + 对话按事件回退 | 对标 | M6 |
| 18 | MCP 客户端 | stdio / HTTP / SSE，OAuth，`/mcp` 管理 | stdio / HTTP，配置与工具发现 | stdio + Streamable HTTP，`/mcp` 面板 | 对标 | M5 |
| 19 | Hooks | 多生命周期的 shell hooks，可阻断工具 | 有限（notify 等，★ 复核） | 8 个生命周期点，shell + HTTP，可阻断 | 对标或超越 | M3/M5 |
| 20 | Skills | `SKILL.md` 渐进披露，多来源发现 | 支持 skills/AGENTS 扩展（★ 复核） | 兼容 `SKILL.md` 格式，多目录发现，`Skill` 工具加载 | 对标 | M5 |
| 21 | 自定义命令 | `.claude/commands/*.md`、`$ARGUMENTS`、内联 bash | prompts / custom prompts | `.1t/commands/*.md` | 对标 | M5 |
| 22 | Subagents | Task 工具、自定义 agent 定义、多代理并行/后台（★ 复核） | 云端并行任务；CLI 内多代理能力待复核 | `Task` 工具、`.1t/agents/*.md`、并行只读子代理、后台任务、worktree 隔离 | 对标 | M5/M6 |
| 23 | 插件体系 | plugin 包（命令+技能+agents+hooks+MCP）与市场 | 无同等插件生态（★ 复核） | 本地插件包，市场/签名排后 | 基本对标 | M5/M8 |
| 24 | Headless / CI | `-p` / `--print`、`--output-format stream-json`、`--max-turns` | `codex exec`、JSON 输出、CI 用法 | `1t exec`、text/json/stream-json、退出码契约 | 对标 | M6 |
| 25 | SDK / 嵌入 | Python/TS Agent SDK | Codex SDK（TS 等，★ 复核） | Dart 库嵌入 + ACP 服务端；其他语言 SDK 视需求 | 部分对标 | M6/M8 |
| 26 | 编辑器/IDE 集成 | VS Code / JetBrains 扩展、ACP 兼容 | VS Code / Cursor 扩展、ACP/IDE 集成 | ACP 服务端覆盖 Zed/JetBrains 等 | 对标（不自建 IDE 插件） | M6 |
| 27 | 远程控制 / 后台任务 | 后台任务、远程控制会话（★ 复核） | Codex 云端并行任务、浏览器/电脑操作 | 本地后台任务与 worktree 并行；云端不做 | 部分对标 | M6+ |
| 28 | 多模态 | 图片粘贴/读取、PDF | 图片输入 | 图片输入（TUI 图片协议 + Read 图片）、PDF 视需求 | 对标 | M7 |
| 29 | 权限/配置 UI | `/config`、`/permissions`、`/status`、`/doctor` | `/status`、配置面板 | `/config` `/permissions` `/status` `/doctor` 面板 | 对标 | M2/M3/M8 |
| 30 | 主题、键位、状态栏 | 主题、statusline 自定义、键位配置 | 主题、键位 | 语义令牌主题、keybindings.json、状态栏 | 对标 | M2 |
| 31 | 自动更新与安装 | 内置更新、原生安装器 | npm/brew 安装、更新机制 | 自更新 + 安装脚本 | 对标 | M8 |
| 32 | 非交互降级/无障碍 | `--print` 纯文本 | `codex exec` | `--plain` 线性输出模式 | 对标 | M2 |

**差距提示**：第 10（Windows 沙箱）、第 26（IDE 生态）、第 27（云端并行任务）预计首版弱于或不对等；第 16–17（会话与回退）、第 22（多代理）是容易低估工作量的部分。

---

## 7. 分阶段里程碑

> 工期为单人 + AI 辅助的估计区间，仅作节奏参考；每阶段有**退出条件**（未达不进入下一阶段）和**回退/调整条件**。角色列指职责分工（团队协作时对应负责人，单人时按顺序分配时间）。

### M0 · 调研与 spike（约 1 周）
- **目标**：把「未知」变成「已知」，消除三个平台级风险。
- **交付**：
  1. 竞品能力复核表（更新 §6，把 ★ 逐项替换为官方文档链接与结论）。
  2. TUI spike：渲染 1000 行流式文本 + CJK 宽字符 + resize，对比自研 cell buffer 与 `nocterm` 等库；记录帧耗时。
  3. 终端输入 spike：三平台 raw mode、粘贴、resize、鼠标事件探测；Windows Console FFI 验证。
  4. PTY spike：验证 Shell 工具是否必须首版支持交互式 PTY；记录结论。
  5. Provider spike：Anthropic 与 OpenAI 流式 + 工具调用最小脚本跑通，记录 SSE 边界问题。
  6. 沙箱 spike：三平台最小可用机制探测与降级检测方式。
  7. 依赖清单：SQLite、MCP SDK、密钥链方案的可行性结论。
- **验收指标**：spike 报告 + 决策记录（D1–D5 是否维持）；每项 spike 有可运行的最小代码（放 `spikes/`，不进主包）。
- **角色**：架构/研究。
- **回退条件**：若 Windows raw 输入或 PTY spike 失败 → Shell 工具首版限定非交互 `Process.start`，Windows 交互体验降级路线重新评估；若 `nocterm` 全面优于自研 → 采用库并只保留 diff 层自研。

### M1 · 可运行骨架（约 2 周）
- **目标**：在真实仓库里完成一次"读—改—跑测试"的端到端任务。
- **交付**：`core` 事件模型与 reducer；`engine` 循环（串行工具、取消、单层重试、最大轮次）；provider：Anthropic + OpenAI Responses；工具：Read、Write、Edit、Glob、Grep、Bash（非交互）、TodoWrite；JSONL 会话落盘；最小 TUI（流式文本、工具卡片、输入框、状态栏、Ctrl+C 取消）；`config` 基础加载。
- **验收指标**：
  - 在示例仓库完成 ≥3 类任务（修 bug、加测试、重构）成功率 ≥80%（10 次运行）；工具参数校验失败 0 崩溃。
  - 核心包单元测试覆盖 reducer、循环终止、重试、取消；假 provider 驱动的集成测试 100% 通过。
  - 启动到可输入 < 300ms（M8 再压到 <100ms）；流式输出无整屏闪烁。
- **角色**：核心引擎 / TUI / 测试（并行）。
- **调整条件**：若第二个 provider 使 M1 延期 >1 周 → OpenAI 适配挪到 M2，M1 只保留 Anthropic。

### M2 · TUI 完整化与权限弹窗（约 2–3 周）
- **目标**：日常可用的交互体验。
- **交付**：完整渲染组件（markdown 增量、diff 视图、thinking 折叠、弹窗、TODO 面板、spinner/计时、会话选择器）；输入编辑器增强（多行、粘贴、撤销、历史、@文件与 /命令补全）；权限确认弹窗（命令/路径/diff 预览、风险标签、允许一次/始终/拒绝/编辑）；权限模式切换与 `--plain` 线性模式；主题令牌 + dark/light/无色降级 + `NO_COLOR`；键位配置；OpenAI 兼容 provider 适配。
- **验收指标**：全部主任务仅用键盘完成；80×24 与 200×60 布局无溢出/裁切；`--plain` 模式在无 TTY 环境输出完整 transcript；TUI 交互测试（假终端 golden/快照）覆盖弹窗、补全、resize；输入中文/emoji 不串位。
- **角色**：TUI / 引擎 / 测试。
- **调整条件**：若主题/键位配置挤压权限弹窗 → 配置项后移，权限弹窗必须留在 M2。

### M3 · 权限引擎、hooks 与沙箱（约 2–3 周）
- **目标**：把"能跑"变成"敢用"。
- **交付**：`permissions` 规则引擎（来源合并、deny>ask>allow、按项目/用户持久化）；工作区边界（符号链接/junction/大小写/长路径）；危险命令检测；`sandbox` 三平台适配器（Seatbelt、Landlock/seccomp、Windows 受限令牌 + Job Object）与探测/降级提示；hooks 引擎（PreToolUse/PostToolUse/UserPromptSubmit/SessionStart/Stop/PreCompact）；日志脱敏；`/permissions` 查看界面。
- **验收指标**：安全测试用例集（越界写、路径穿越、符号链接逃逸、危险命令、hook 阻断、沙箱逃逸用例各 ≥5 个）全部按预期 allow/ask/deny；三平台 CI 上沙箱探测与降级行为有测试；日志中不出现测试密钥。
- **角色**：安全/后端 / 平台适配 / 测试。
- **调整条件**：若 Windows 受限令牌 spike 不达标 → 标记"Windows 无 OS 沙箱"，以审批门控 + 命令分析作为 Windows 默认，并在 UI 明确提示。

### M4 · 上下文、记忆与压缩（约 2 周）
- **目标**：长会话不崩、记忆文件生效、费用可见。
- **交付**：记忆文件分层加载（CLAUDE.md/AGENTS.md + 本地覆盖）；系统提示词分段组装；token 估算与预算；微压缩 + 自动摘要压缩 + `/compact` + `/context` + `/cost`；prompt caching 按 provider 能力启用；`/init` 生成记忆文件草案。
- **验收指标**：构造 20 万 token 等效长会话（假 provider + 真实 token 计数校准）压缩后请求不溢出且关键事实保留（抽查表 ≥8/10）；压缩前后事件日志可重放一致；usage 与 provider 返回一致（误差 0）；成本计算与价目表一致。
- **角色**：引擎 / provider。
- **调整条件**：若摘要压缩质量不达标 → 先保留"截断旧工具输出 + 提示用户手动 /compact"，自动摘要继续迭代不阻塞 M5。

### M5 · 扩展体系（约 2–3 周）
- **目标**：外接 MCP、复用技能、自定义命令与子代理。
- **交付**：MCP 客户端（stdio + Streamable HTTP、工具动态注册、超时与失败隔离、`/mcp` 面板）；skills 发现与 `Skill` 工具（渐进披露）；自定义 slash commands；subagents（`Task` 工具、`.1t/agents/*.md`、深度与工具白名单限制、并行只读子代理）；本地插件包格式与 `/plugin` 安装/列出；输出风格（可选）。
- **验收指标**：接入 ≥2 个真实 MCP 服务器（如文件系统、GitHub 类）完成工具调用；skill 索引不超预算且调用后正文正确加载；子代理无法调用白名单外工具且递归受限（测试覆盖）；MCP 服务器崩溃不影响主会话。
- **角色**：扩展 / 引擎 / 测试。
- **调整条件**：若 Dart MCP SDK 不可用 → 自写 JSON-RPC 客户端，范围不变；HTTP 传输若延期，stdio 必须先完成。

### M6 · 会话生命周期与自动化（约 2–3 周）
- **目标**：可恢复、可回退、可脚本化、可接入编辑器。
- **交付**：resume/fork/rewind（shadow git 快照 + 对话事件回退 + rewind 前确认）；会话搜索（SQLite FTS 或退化方案）；`1t exec` 与 stream-json、退出码契约、`--max-turns`；ACP 服务端；后台任务（长时 Bash 转后台 + 输出查看）；git worktree 隔离的并行任务；Dart 库公开 API 初版。
- **验收指标**：kill 进程后 `resume` 能恢复到最近事件且不丢已确认的用户消息；rewind 后文件内容与快照一致（逐字节）；`exec` 在 CI 脚本中完成真实任务并输出合法 JSON 行；ACP 至少在一个编辑器（Zed）中完成一次会话；后台任务取消后无残留进程（三平台测试）。
- **角色**：会话/存储 / 自动化 / 测试。
- **调整条件**：若 worktree 隔离复杂 → 降级为"独立工作目录手动指定"，worktree 推后；ACP 必须先于云端/远程设想落地。

### M7 · 多模态与高级交互（约 2 周）
- **目标**：补齐 Claude Code / Codex 日常高频细节。
- **交付**：图片输入（Read 图片、粘贴图片走 Kitty/iTerm/Sixel 或降级为路径提示）；WebFetch（含出站限制）+ WebSearch（可插拔后端）；plan 模式只读约束与计划确认流；thinking 块展示与折叠；子代理并行编排与结果汇总；NotebookEdit；大输出查看器（分页/搜索）；`/review` 等内置工作流命令。
- **验收指标**：图片在支持的终端正确显示、在不支持的终端有文字降级；WebFetch 拒绝访问环回/内网地址（测试覆盖）；plan 模式下写工具 100% 被拒；并行子代理总耗时显著低于串行（基准记录）。
- **角色**：工具 / TUI / 测试。
- **调整条件**：图片协议兼容成本过高 → 仅支持路径读取图片，终端内预览推后。

### M8 · 打磨、评测与发布（约 2 周）
- **目标**：可发布给外部用户。
- **交付**：性能（启动 <100ms、首帧 <50ms、滚动 60fps 目标实测、大仓库 Grep/Glob 延迟基准）；`/doctor`、`1t update` 自更新 + 校验；安装脚本与包管理分发；完整文档（README、命令参考、配置参考、迁移/导入 CLAUDE.md 与 AGENTS.md 说明）；兼容性评测报告；公开 beta。
- **验收指标**：§8 评测任务集通过率与 Claude Code / Codex 在同一任务集上的实测对比报告（不预设结论）；三平台安装包可用；连续 8 小时会话无内存泄漏（记录曲线）；P0/P1 缺陷清零。
- **角色**：全员 / 发布。
- **调整条件**：若与竞品实测差距集中在某一能力域 → 发布说明如实列出，不阻塞 beta，但列为 beta 后首要任务。

**总工期估计**：约 16–21 周（单人 + AI 辅助，区间而非承诺）。

---

## 8. 验证与评测

**测试金字塔**：
1. 单元测试：reducer、权限规则、路径规范化、压缩、JSON Schema 校验、SSE 解析、diff 渲染、宽字符宽度（纯函数为主）。
2. 集成测试：假 provider（可编排响应脚本）+ 假终端 + 临时仓库，覆盖完整 loop：多轮工具调用、审批挂起/恢复、取消、重试、压缩、压缩后重放。
3. 契约测试：每个 provider 适配器对录制的协议样本（sanitized fixtures）回放；MCP 客户端对规范样例。
4. 平台测试：三平台 CI 跑沙箱探测、进程树清理、raw 输入/PTY 冒烟、路径边界用例。
5. 端到端与评测：可复现任务集（见下），每次发布运行。

**评测任务集（`tool/bench/`）**：
- 类别：bug 修复、新增功能 + 测试、重构、代码理解问答、多文件修改、依赖升级、从零建小项目。
- 每个任务有干净仓库快照、成功判据（测试通过或脚本检查）、超时与费用上限。
- 同一批任务在三套 harness（1t-code / Claude Code / Codex）用相同模型与预算跑，记录：成功率、总 token、费用、轮次、墙钟时间、用户干预次数、权限弹窗次数。
- 评测只看会改变决策的数：成功率差异、单位任务成本、交互延迟。

**非功能指标**：启动时间、首 token 延迟开销（harness 自身引入的）、渲染帧间隔、内存峰值、大仓库 Grep 延迟。

---

## 9. 关键假设与推翻后的调整

| # | 假设 | 推翻证据 | 调整 |
|---|---|---|---|
| A1 | Dart 可通过 FFI 在三平台实现 raw 输入、resize、必要时的 PTY | M0 spike 在某个平台不可行或极不稳定 | 该平台交互降级（非交互 shell、线性模式）；或引入小型原生辅助二进制 |
| A2 | 自研渲染核心成本 2–3k 行且质量可控 | M0 对比发现成熟 TUI 库全面胜出 | 采用库，缩小自研范围到 diff 与组件 |
| A3 | 竞品能力列表（§6）与官方现状大体一致 | P0 复核发现有遗漏/错误/已变更项 | 更新矩阵与里程碑范围；新增项按"是否影响日常使用"排入 M5–M7 或列为 beta 后 |
| A4 | 至少能正常访问 Anthropic 或一个 OpenAI 兼容 provider | 目标用户只用某一家或需代理 | provider 优先级重排，但接口不变 |
| A5 | Windows 可用受限令牌实现有意义的沙箱 | 受限令牌无法可靠限制文件/网络且用户不接受 | Windows 明示无 OS 沙箱，默认更保守的审批策略；文档建议配合 WSL2 |
| A6 | SQLite/FTS5 与密钥链方案可打包分发 | 原生库分发或密钥链 FFI 成本过高 | 会话索引退化到 JSON + 扫描；密钥仅环境变量 |
| A7 | 事件溯源投影性能足够（长会话重放） | 1 万事件以上恢复慢于 1s | 增加周期快照（state snapshot）并保留事件日志为真源 |
| A8 | 不引入 daemon 也能覆盖编辑器/自动化 | 远程控制或后台多客户端需求出现 | 基于既有命令/事件边界拆本地 daemon，核心不改 |

---

## 10. 风险清单

| 风险 | 影响 | 概率 | 缓解 |
|---|---|---|---|
| Windows 终端输入/PTY 差异 | TUI 体验碎片化 | 中高 | M0 先 spike；抽象 `terminal` 层；提供 `--plain` 兜底 |
| 沙箱三平台不对等 | 安全承诺打折 | 中 | 降级可见；安全测试集；不宣称已隔离 |
| TUI 宽字符/emoji/组合字符错位 | 中文用户首屏即见 | 中 | 单元测试覆盖宽度表；M0 验证；golden 用例含 CJK |
| Provider 协议差异与变更 | 工具调用失败 | 中 | 适配器 + 录制 fixtures 契约测试；能力声明降级 |
| 上下文压缩丢关键信息 | 长任务质量下降 | 中 | 结构化摘要 + 抽查评测；保留原文附件可追溯 |
| 范围膨胀（想一次对标全部） | 延期、半成品 | 高 | 非目标清单；每阶段退出条件；M8 才算 beta |
| Dart 生态依赖不成熟 | 返工 | 中 | M0 依赖审计；关键路径（渲染、权限、循环）零第三方依赖 |
| 多代理/回退等复杂功能低估 | 里程碑滑期 | 中 | 已列调整条件；功能可推到 beta 后但必须在计划中回写 |
| 竞品快速迭代 | "对标"目标漂移 | 高 | 以能力域和验收任务集为准，不追每个新特性；每季度复核矩阵 |

---

## 11. 下一步

1. 评审本计划：确认 §3.2 非目标、§6 中标注「可选/部分对标」的项、以及是否需要兼容 Claude Code 配置目录。
2. 启动 M0 spike（约 1 周），产出 spike 报告与决策记录。
3. M0 通过后进入 M1，先把事件模型与 Agent loop 用假 provider 跑通，再接真实 provider 与最小 TUI。

---

## 12. 实施进展（2026-12-27 快照）

> 目标「一次性做完」后的实际落地情况。**「完成」仅指代码已实现且在本机（Windows 11 / Dart 3.14.5）通过 `dart analyze` 与 117 个自动化测试**；未做真机 TTY 人工交互验收，也未连接真实线上模型 API。原计划中"每阶段 1–3 周"的节奏不适用于本次一次性实施，以下按能力域对照里程碑如实标注。

| 里程碑 | 状态 | 已落地 | 未完成 / 与计划的差异 |
|---|---|---|---|
| M0 调研与 spike | 部分完成 | 终端能力探测、SSE 协议模拟测试、沙箱探测代码；竞品能力未对照官方文档复核（网络抓取受限） | 竞品复核表、TUI 库对比 spike 未做 |
| M1 可运行骨架 | 基本完成 | 事件模型与 reducer、agent loop（流式/取消/重试/最大轮次/并行只读工具）、Anthropic + OpenAI Responses + OpenAI 兼容 + Mock provider、Read/Write/Edit/MultiEdit/Glob/Grep/Bash/TodoWrite/NotebookEdit、JSONL 会话、TUI 骨架 | 未连真实线上 API 验证；Grep 未调用 ripgrep |
| M2 TUI 完整化 | 完成（组件测试级） | 行级 diff 渲染 + 同步输出、CJK 宽字符、markdown-lite、工具卡片、权限弹窗、提问弹窗、输入编辑器（多行/历史/粘贴/`/` 与 `@` 补全）、TODO 面板、状态栏、主题与无颜色降级、`--plain` 未单独实现（headless text 承担） | 未做真 TTY 人工验收；键位配置读写文件、主题切换命令未做；撤销未做 |
| M3 权限、hooks 与沙箱 | 大部分完成 | 规则引擎（deny>ask>allow、来源）、四种模式、工作区边界/符号链接/`..`、危险命令检测、PreToolUse/PostToolUse/UserPromptSubmit/SessionStart/Stop/PreCompact/SubagentStop hooks、`/permissions`、快照事件；macOS Seatbelt 与 Linux bwrap 包装代码、Windows 明示降级 | 日志脱敏未系统实现；Windows 受限令牌沙箱未做；macOS/Linux 沙箱未在真机验证 |
| M4 上下文与压缩 | 基本完成 | 记忆文件分层、系统提示词、token 估算、微压缩（出站副本）、摘要压缩 + `/compact` + `/context` + `/cost`、prompt caching 标记（Anthropic）、`/init` | 摘要压缩只做一次，不做多级递归；缓存断点只加在 system 上；无价格表配置文件（provider 内置默认价） |
| M5 扩展体系 | 大部分完成 | MCP stdio 客户端（连接、工具发现、失败隔离、超时、关闭）、skills 发现与 Skill 工具渐进披露、自定义 slash commands、subagents（Task 工具、定义、深度上限、工具白名单）、插件目录发现、`/mcp` `/skills` `/agents` | MCP Streamable HTTP / OAuth 未实现；`/plugin` 安装命令未做；输出风格仅配置字段 |
| M6 会话生命周期与自动化 | 部分完成 | resume、fork、rewind（shadow 快照恢复 + 事件截断）、会话列表/搜索（扫描实现）、`exec`（text/json/stream-json + 退出码）、ACP 服务端（initialize/session/new/session/prompt/cancel + 工具更新通知）、快照事件 | 后台任务、git worktree 隔离未做；会话搜索未用 SQLite FTS；exec 无超时参数 |
| M7 多模态与高级交互 | 未完成 | WebFetch（出站限制 + 去标签 + 不可信标记）、WebSearch（可插拔 `ONE_T_SEARCH_URL`）、plan 模式只读约束、thinking 折叠展示、大输出展开（Ctrl+O） | 图片输入与终端图片协议未做；子代理并行编排未做；`/review` 工作流命令未做 |
| M8 打磨、评测与发布 | 未完成 | `dart compile exe` 单文件构建（约 7.9MB）与二进制冒烟、`doctor`、README | 自更新、安装脚本与包管理分发、竞品同任务集评测、内存/性能基准、公开 beta 均未做；`/doctor` 未检测沙箱外的实际 API 连通性 |

**与计划的关键偏差**
1. 仓库结构从「pub workspaces 多包」简化为「单包 + `lib/src/*` 分模块」，降低一次性搭建成本；模块边界仍按计划划分，后续可拆包。
2. 第三方依赖为零（未引入 TUI 库、SQLite、MCP SDK），关键路径全部自实现；FTS 索引与 MCP HTTP 因此延后。
3. TUI 渲染为「行级 diff + ANSI 样式行」而非严格的 cell 级缓冲；CJK 宽度、截断、折行有单元测试，但未做真终端性能测量。

**下一步优先级（建议）**
1. 在真实终端（Windows Terminal / iTerm2 / Linux）人工验收 TUI，修复交互问题；补 `--plain` 模式。
2. 连接真实 Anthropic / OpenAI 端点做端到端验证，核对 SSE 字段与 usage 统计。
3. 补 M7 未完成项与 M6 的后台任务/worktree；再补 M8 的评测与分发。

---

## 13. 第二轮补齐记录（2026-12-27 晚）

> 针对 §12 列出的未完成项继续推进的结果。测试总数从 117 增至 **144**，全部通过；`dart analyze` 0 issues；二进制重新编译并通过冒烟。

| §12 列出的缺口 | 本轮状态 | 实现位置与验证 |
|---|---|---|
| MCP Streamable HTTP / OAuth | HTTP 传输 ✅；OAuth 授权流程 ❌（仅支持静态 `headers` 与 `authTokenEnv` Bearer） | `mcp/client.dart` 新增 `McpHttpClient`（JSON 与 SSE 响应、`Mcp-Session-Id`、鉴权错误映射）；`test/features_test.dart` 用本地 HTTP 服务器测 initialize/tools/list/tools/call/会话头/鉴权/失败隔离 |
| 图片多模态 | 输入链路 ✅；终端图片协议 ✅（Kitty / iTerm2 编码）；Sixel ❌ | `ImageAttachment`、reducer 写入 `ImageBlock`（事件日志含 `images`）、三个 provider 请求体支持图片；TUI `/image` 附加、状态栏提示、支持的终端内联输出；`tui/image_protocol.dart` 有探测/编码单测 |
| 后台任务 | ✅ | `tools/background.dart`（`BackgroundManager`、`BashOutput`、`KillShell`），`Bash` 新增 `run_in_background`；事件 `task_started`/`task_completed` 进入 transcript；引擎 dispose 时统一终止；测试覆盖启动/增量读取/终止/未知任务 |
| git worktree 隔离 | ✅（子代理 `Task(isolation: "worktree")`） | `sessions/worktree.dart` + 引擎子代理按 worktree 目录与独立权限边界执行；无改动自动清理，有改动保留并返回路径与分支；测试用真实 git 仓库验证主工作区不被修改 |
| 子代理并行编排 | ✅（同轮多个 Task 并发，最多 4 个；权限询问按 id 挂起） | 引擎 `_executeToolCalls` 把只读工具与 Task 一起并行分批，`_pendingPermissions` 改为按 id 的 Map；TUI 询问弹窗改为队列；测试用互等型 provider 证明并发（串行会死锁） |
| SQLite FTS | 用倒排索引替代（零第三方依赖） | `sessions/search_index.dart`（ASCII 词 + CJK 单字/二元组，`_index.json` 原子写入），`SessionStore.append/rewind` 维护索引，`searchSessions` 先走索引再取摘要、索引缺失回退扫描；有中文/英文/回退后重建索引测试 |
| 日志脱敏系统化 | ✅ | `core/redact.dart` + `core/logger.dart`（`~/.1t/logs/1t.log`，整行脱敏）；引擎把 `error`/`info` 事件消息脱敏后落盘 |
| 自更新与分发 | 自更新 ✅；安装脚本 ✅（占位发布 URL）；包管理分发 ❌ | `update/updater.dart`（清单、semver 比较、下载、SHA-256 校验、Windows `.old` 重命名替换、POSIX 直接替换）+ 纯 Dart SHA-256；`1t update [--apply]`；`scripts/install.sh`、`scripts/install.ps1`；测试用本地 HTTP 服务器覆盖检查/校验失败/替换 |
| 竞品同任务集评测 | ⚠️ 仅完成内部确定性任务集（8/8）与性能基准；竞品对比 ❌ | `tool/bench/run.dart`、`tool/bench/perf.dart`，实测见 `docs/BENCHMARKS.md`；竞品对比仍需真实 API Key 与人工/CI 评测 |
| `--plain` 线性模式 | ✅ | `headless/plain.dart`；CLI 在 `--plain` 或非 TTY 时自动使用；无 ANSI 转义序列，有管道集成测试 |
| 键位配置文件 | ✅ | `tui/keybindings.dart`：`~/.1t/keybindings.json`、`.1t/keybindings.json` 分层覆盖 `newline/interrupt/cycle_mode/expand_tools/scroll_up/scroll_down/undo/quit` |
| 输入撤销 | ✅（`Ctrl+Z`，栈深 200） | `InputEditor.undo()` 覆盖 insert/backspace/delete/clear/setText |
| 主题切换 | ✅（`/theme dark|noColor`） | TUI 主题运行时切换并触发整屏重绘 |
| 输出风格 | ✅ | `extensions/output_styles.dart` + 引擎 `setOutputStyle` + TUI `/style [name|off]`；系统提示词注入 |
| `/plugin` 安装命令 | ✅（`/plugin` 与 `1t plugins`） | `extensions/plugins.dart`：list/install（含 `--force`）/remove；插件目录中的 skills/commands/agents 会被自动发现（有测试） |
| `/review` 工作流命令 | ✅ | `extensions/commands.dart` 的 `buildReviewPrompt`（收集 `git diff HEAD` 与 `--stat`，20k 字符截断）+ TUI `/review [关注点]`；有 git 仓库测试 |
| 价目表配置 | ✅ | `Settings.pricing`（`{"model": {"input","output","cacheRead"}}`，支持 `"*"` 兜底），引擎按 settings 价目计算费用，否则回退 provider 内置价 |
| `exec` 超时参数 | ✅（`--timeout <秒>`，超时取消并返回退出码 3） | `runHeadless(timeout:)`；用慢响应本地 HTTP 服务器测试 |

**本轮新增的已知坑（已写入项目 skill）**
- Windows 上写文件前快照必须 `await`：若快照（文件复制）与写入并发，Windows 会报 "Cannot open file"（共享冲突）。`ToolContext.snapshot` 类型已改为 `FutureOr<void> Function(String)?`，所有写工具都 `await`。
- Dart `RegExp` 不支持内联 `(?i)`，大小写不敏感必须用 `caseSensitive: false`；脱敏的通用 `key=value` 规则需负向前瞻避免二次替换 `[REDACTED…]`。
- `Process.run` 在 Windows 上传相对路径且带 `/` 的可执行文件会找不到文件，使用 `File(...).absolute.path`。
- `1t --provider X` 未指定 `--model` 时应切换到 X 的默认模型，而不是沿用上一个 provider 的模型名。

**仍然未做（如实列出）**
1. 竞品同任务集实测对比（Claude Code / Codex 同模型同预算）。
2. 真实终端 TTY 人工验收（Windows Terminal / iTerm2 / Linux）、macOS 与 Linux 真机验证（沙箱、PTY、raw 输入）。
3. 真实 Anthropic / OpenAI 线上 API 端到端验证。
4. MCP OAuth 授权流程、Sixel 图片协议、包管理器分发（brew/scoop/winget）、8 小时内存浸泡测试。

---

## 14. 第三轮补齐记录（2026-12-27 深夜）

> 针对 §13 末尾「仍然未做」继续推进。测试总数从 144 增至 **154**，全部通过；`dart analyze` 0 issues；二进制重新编译，发布产物与冒烟通过。

| §13 遗留项 | 本轮结果 | 实现与验证 |
|---|---|---|
| MCP OAuth 授权流程 | ✅（client_credentials；authorization_code + PKCE(S256) + 环回回调；refresh_token 轮换；过期自动刷新；401/403 强制刷新并重试一次；token 持久化到 `~/.1t/oauth/<server>.json`） | `mcp/oauth.dart`（OAuthClient / OAuthManager / OAuthTokenStore / PKCE），`McpHttpClient` 接入 `oauth` 配置；`test/oauth_sixel_test.dart` 用本地授权服务器 + 资源服务器验证五种流程与凭据错误映射（含 RFC 7636 示例向量） |
| Sixel 图片协议 | ✅（纯 Dart PNG 解码：8 位灰度/RGB/索引色/灰度+Alpha/RGBA、非隔行；216 色量化 Sixel 编码 + RLE；探测 `TERM` 含 foot/mlterm/contour/sixel 或 `SIXEL=1`） | `tui/sixel.dart` + `image_protocol.dart` 接入；测试覆盖 PNG 像素往返、Sixel 头部/调色板/RLE/透明像素、非法输入降级为空 |
| 包管理器分发 | 发布打包工具 ✅（生成二进制副本、`.sha256`、`manifest.json`、Homebrew formula、Scoop manifest、3 份 winget YAML，全部带真实 SHA-256）；安装脚本已有；**实际提交到 tap/bucket/winget 与代码签名不在本环境内执行** | `update/release.dart` + `tool/package/release.dart`；已用真实二进制生成 `dist/`（7.90MB，见 `docs/BENCHMARKS.md` §7）；`test/release_test.dart` 端到端验证「发布清单 → 本地 HTTP → `1t update --apply` 替换自身」 |
| 8 小时内存浸泡 | 浸泡脚本 ✅ + 30 秒 / 60 秒实测 ✅（预热后 RSS 增长 +18MB / +6MB，呈平台期）；**完整 8 小时运行因墙钟时间限制未在本会话执行** | `tool/bench/soak.dart`（`--minutes 480` 可直接跑完整版本；超过 `--max-growth-mb` 退出码 1）；结果见 `docs/BENCHMARKS.md` §6 |
| 竞品同任务集对比 | 对比框架 ✅（3 个真实仓库任务 + 真实子进程验收；1t-code mock 自检 3/3 通过；支持 `--live` 调用 `claude` / `codex` 并解析用量/费用）；**竞品实测数据未产生（本机未安装 claude / codex）** | `tool/bench/compare.dart`；结果见 `docs/BENCHMARKS.md` §5 |

**仍然只能在真实环境完成、本会话无法代做的项（不再通过代码补齐）**
1. 真实 Anthropic / OpenAI 线上 API 端到端验证（需要用户 API Key）。
2. 真实终端 TTY 人工交互验收与 macOS / Linux 真机验证（本机只有 Windows 无 TTY 测试环境）。
3. 运行 `dart run tool/bench/compare.dart --live` 得到 Claude Code / Codex 的真实对比数据（需要安装对应 CLI 并登录账号，会消耗真实额度）。
4. 运行 `dart run tool/bench/soak.dart --minutes 480` 的完整 8 小时浸泡（需要 8 小时墙钟）。
5. 把 `dist/` 中的 Homebrew / Scoop / winget 清单提交到对应仓库并替换占位发布地址（需要真实 GitHub 仓库与外网发布权限）。

### 14.1 双击启动修复（2026-12-27）

用户反馈「`dist/1t-windows-x64.exe` 打不开」。复现结论：exe 本身可运行，但双击（无参、TTY）启动时 `bootstrap` 因缺少 `ANTHROPIC_API_KEY` 抛出 `AuthError`，控制台窗口打印错误后立即退出，表现为一闪而过。

修复：
- 新增 `app/onboarding.dart` 首次运行配置向导（Anthropic / OpenAI / OpenAI 兼容 / Mock 演示模式），写入 `~/.1t/settings.json`，API Key 可选保存到 `~/.1t/credentials.json`（环境变量优先）；`config/credentials.dart` 提供凭据读取回退。
- `bin/1t.dart` 的 `_tui`：TTY 下 bootstrap 出现 `AuthError`/`ConfigError` 时进入向导；向导取消或其他启动/运行错误会停在「按回车键退出…」，不再闪退。
- `createProvider(type: "mock")` 改为 `EchoMockProvider`（回显用户最后一条消息），便于首次体验。
- 新增 `test/onboarding_test.dart`（7 个测试，含向导四条路径、配置合并写入、凭据存储、EchoMockProvider）；测试总数 154 → 161。
- README 增加「Windows 双击启动（首次运行）」说明，包括 SmartScreen 与 `Unblock-File` 处理方式。

未验证项：真实 Windows 资源管理器双击 + 控制台交互需要人工确认一次（本环境无 TTY）；单元测试覆盖了向导的输入输出与文件写入。

### 14.2 TUI 体验重做与权限模式扩展（2026-12-27）

用户真机截图反馈：界面拼凑感强、没有 Markdown 渲染与 diff、缺少 `/` 命令提示、模式切换无效、需要工作区约束提示词、需要「非高危自动通过」的多模式授权。

完成项：
- **Windows 控制台 VT**：新增 `tui/win_console.dart`（dart:ffi 调用 kernel32 GetStdHandle/GetConsoleMode/SetConsoleMode），进入 TUI 时开启 `ENABLE_VIRTUAL_TERMINAL_PROCESSING`（颜色）与 `ENABLE_VIRTUAL_TERMINAL_INPUT` + 窗口输入（Shift+Tab、方向键、PgUp/PgDn 以转义序列送达），退出恢复原模式；无法开启时自动退回无颜色主题。`Shift+Tab` 之外新增 `Ctrl+T` 作为切换模式的后备键。
- **权限模式扩展**：`PermissionMode` 新增 `auto`（低风险自动通过：工作区写入、非危险命令、联网、子代理自动放行；危险命令与越界写仍询问；`deny`/`ask` 规则优先），共 5 种模式；输入框上方分隔线显示模式徽标 + 说明 + `Shift+Tab 切换模式`；切换后 Transcript 输出模式说明；`/mode` 列出全部模式与说明。
- **系统提示词**：新增「工作范围（硬性约束）」段：只能在当前项目目录内工作，不得因任何原因访问其他工作区，除非用户明确允许或位于 `allowedDirs`。
- **Markdown 渲染**（`tui/markdown.dart`）：标题、粗体/斜体/删除线/行内代码（底色小块）/链接、围栏代码块（左侧色条 + 语言标签，未闭合围栏按代码处理以适配流式）、有序/无序/任务列表、引用、分隔线、管道表格（超宽按比例收缩）。
- **Diff 视图**（`tui/diff.dart`）：LCS 行级 diff；引擎在 `toolCall` 事件中附带 `diff` 载荷（Write/Edit/MultiEdit）；工具卡片显示 `+` 绿 / `-` 红 / 上下文灰，默认最多 8 处变更并折叠（`Ctrl+O` 展开）；Read 折叠时显示「读取 N 行」；Glob/Grep 显示匹配数。
- **命令与文件补全浮层**：输入 `/` 或 `@` 时输入框上方实时列出候选与说明，`↑/↓` 选择、`Tab` 采用、`Esc` 关闭、`Enter` 执行完整命令或采用候选。
- **视觉重构**：Assistant 用 `●` + Markdown 渲染；工具卡片 `✓/⏺/✗ Name(summary) · 耗时` + `⎿` 缩进详情；状态栏严格单行（超宽先省略 session id 再截断），头部、TODO 面板、欢迎页统一排版；思考过程流式时只占一行「✻ 思考中…」、结束后折叠为字数。
- 新增 `test/redesign_test.dart`（13 个测试：Markdown、Diff、auto 权限、模式循环、工作区提示词、diff 载荷、Transcript 渲染、Ctrl+T）；测试总数 161 → 174，全部通过。

未验证项：本环境没有真实 TTY，Windows 控制台 VT 开启后 Shift+Tab/方向键/颜色的实际效果需要用户在 Windows Terminal 中确认（若无效可先用 `Ctrl+T` 切模式、`/mode auto` 切模式）。

### 14.3 弹窗、滚轮、审批说明与信息精简（2026-12-27）

用户第三轮真机反馈：模型提问弹窗排版拥挤、滚轮不能回看历史、审批弹窗「原因」太笼统希望由模型生成简洁说明、输入区附近信息堆太多希望用 `/stats` 查看。

完成项：
- **通用选择弹窗**（`tui/modal.dart` 的 `drawChoiceModal`）：顶部边框内嵌标题；详情按「标签列 + 折行内容」排版，长目标最多 4 行并提示省略字数；选项纵向逐行排列、选中项整行高亮；支持窄屏与超长问题不溢出。模型提问与权限确认共用；危险命令弹窗标题变为「危险操作，请确认」并用警示色；权限弹窗支持 `↑/↓/←/→`、`1/2/3`、`y/a/n`、Enter、Esc。
- **模型生成审批说明**：Bash/Write/Edit/MultiEdit/NotebookEdit/WebFetch/KillShell/Task 的 schema 增加可选 `description`；`PermissionEngine` 将其附在 `PermissionDecision.modelNote`；引擎写入 `permissionRequested.modelNote`；弹窗以「模型说明」优先展示，其次才是触发原因/工具/目标；系统提示词要求模型调用需确认工具时必须填写一句简短中文 description。
- **鼠标滚轮回看历史**：TUI 进入备用屏时开启 `?1000h ?1006h` 鼠标上报并在退出时关闭；`KeyParser` 解析 SGR 滚轮序列（含 Shift 修饰）为 `wheelUp/wheelDown`，TUI 每次滚动 3 行；`PgUp/PgDn` 保留。
- **信息精简 + `/stats`**：输入区只保留「模式徽标分隔线 + `❯ 输入行` + 一行短提示」；状态栏只保留运行状态与模式（以及上滚提示/Ctrl+C 提示/MCP 状态）；会话 ID、运行时长、provider/模型、工作目录、模式说明、消息数/工具调用数/事件数、上下文占用、token 细分、费用全部收进 `/stats`（`tui/stats.dart` 纯函数可测）。`/stats` 已注册进内置命令与 `/help`。
- 新增 `test/interaction_test.dart`（9 个测试：滚轮解析与终端序列、modelNote 三处链路、弹窗排版/窄屏/高亮、`/stats` 格式与命令注册）；测试总数 174 → 183，全部通过；二进制与 `dist/` 重新生成（sha256 `b984d500…`）。

未验证项：真实终端中的鼠标滚轮与弹窗观感需要用户在 Windows Terminal 中重启新版本确认（开启鼠标上报后选中文本需按住 Shift）。

### 14.4 弹窗边框、会话选择器、预览换行与输出上限（2026-12-27 深夜）

用户第四轮真机反馈（截图）：弹窗边框错位且内容过长、输入消息下方缺横线、`/resume` 想用独立界面上下键选会话、运行命令头部与输出间多空行、折行混乱、模式切换缺提示、删除 max_token 上限；并明确要求后续直接编辑代码、不再写脚本插入。

完成项：
- **弹窗修复**（`tui/modal.dart`）：顶边宽度公式修正（原少 3 格）、内容行左右内边距修正（原多 3 格），保证顶边/内容行/底边/左边框完全对齐；超长标题截断；详情行、省略提示、选项、帮助均限制在弹窗内部宽度内；移除权限弹窗的「原因」行（只保留「说明（模型 description）」「工具」「目标」）；缩短帮助文案避免在词中间折行。
- **TUI 读取 modelNote 的 bug**：`_onEvent` 构造 `PermissionAsk` 时漏传 `modelNote`，导致弹窗从不显示模型说明；已补上。
- **输入区**：输入行下方新增一条横线；输入区为「模式徽标分隔线 + 输入行 + 底部分隔线 + 短提示」；状态栏保留运行状态与模式。
- **模式切换提示**：切换时状态栏短暂（4 秒）高亮 `✓ 已切换到 <模式显示名>`，同时继续写入 transcript 模式说明。
- **`/resume` 会话选择器**：输入 `/resume` 进入独立整页界面（`drawSessionPicker` / `pickerWindowTop`，整页替换输入框与对话区），列出全部历史会话（更新时间倒序），`↑/↓`/滚轮选择、`PgUp/PgDn` 翻页、`Enter` 进入（TUI 退出并携带 `TuiSwitch`，由 `bin/1t.dart` 以目标会话的 cwd 与 sessionId 重新 bootstrap 并启动，`TuiApp.run()` 返回 `TuiSwitch?`）；`Esc` 取消；`/resume <id>` 直接切换。
- **工具输出预览**：去掉工具输出开头的空行（修复「命令头与输出间空一行」及预览只剩空行的问题）；折叠预览（3/4 行）每个源行只占一行、超宽用省略号截断，不再把长行折成一堆；`Ctrl+O` 展开时才折行并按 30/80 行截取；空行在折叠预览中跳过；全部为空时不渲染详情。
- **删除输出 token 上限**：`ModelRequest.maxTokens` 改为可空且默认 null；`Settings.maxTokens` 删除（旧配置中的 `maxTokens` 静默忽略）；引擎不再传上限；Anthropic 未指定时使用能力表 `maxOutputTokens`（默认上调为 64000），OpenAI Responses 不带 `max_output_tokens`，OpenAI 兼容 Chat 不带 `max_tokens`；摘要请求也不再设上限。`ProviderCapabilities.maxOutputTokens` 默认值更新（Anthropic 64000 / Responses 128000 / Chat 32000）。
- 新增 `test/tweaks_test.dart`（10 个测试：无上限请求体、旧配置兼容、预览空行/折叠/展开、极窄弹窗与超长标题边框、会话选择器窗口与渲染）；更新 `test/interaction_test.dart` 弹窗测试加入边框对齐与「无原因」断言；测试总数 183 → 193，全部通过；二进制与 `dist/` 重新生成（sha256 `bb299102…`）。

未验证项：真实终端里的输入框双横线、模式切换高亮与 `/resume` 页面观感需用户在 Windows Terminal 中重启新版本确认；`/resume` 切换后重新 bootstrap 的完整链路仅由代码与构建冒烟覆盖（无 TTY 自动化交互测试）。

### 14.5 /resume 切换崩溃修复、单一模式徽标、思考预览、TODO 侧边栏与模型上下文目录（2026-12-27）

用户第五轮反馈：`/resume` 切换没有生效且软件崩溃；界面同时出现两个模式指示；思考结束应空一行；思考显示太少；Todo 改右侧侧边栏；联网查询各模型真实 context 大小；图 10 输入区上方分隔线右侧缺一截。

完成项：
- **`/resume` 崩溃根因与修复**：`TuiApp._cleanup → Engine.dispose` 在回合仍在运行时先关闭事件 controller，而进行中的回合（取消后收尾）继续 `_controller.add` → `StateError: Cannot add event after closing` 未捕获 → 进程崩溃，导致切换未完成。修复：`Engine._emit` 在 `await store.append` 之后再次检查 `isClosed`，新增 `_safeAdd` 兜底捕获；`Engine.dispose` 先 `cancel()` + `killAll()`，再等待 `_queue` 当前回合收尾（最多 5 秒）后才关闭 controller。
- **切换后界面空白**：`TuiApp` 构造时若 `engine.state.messages` 非空，调用新增的 `TranscriptModel.seedFromMessages` 回填用户/助手/思考/工具调用与结果以及压缩摘要，`/resume`、`--resume` 与 fork 进入后都能看到历史。
- **测试污染用户数据目录**：`headless_test`、`extras_test` 的 `runHeadless`/`runPlainRepl` 原先写入真实 `~/.1t/projects`，导致用户会话选择器里出现 200 多个临时目录会话。新增 `setDataHomeOverride`（`context.dart`），两个测试文件改为临时数据目录；并清理了用户真实 `~/.1t/projects` 中 236 个测试临时会话（保留 17 个真实会话）。
- **单一模式显示**：顶部标题栏末尾改为唯一的彩色模式徽标（替代原来的普通文字 `· default`）；状态栏去掉模式文字；输入区上分隔线改为整行等宽横线 —— 同时修复 `chipW` 多算 2 格导致横线右侧缺 2 格的问题（图 10 圈出的位置）。
- **思考过程**：流式阶段显示 `✻ 思考中… 已思考 N 字` + 最近最多 8 行（约 1600 字）预览；结束后显示 `✻ 已思考 N 字` + 开头最多 8 行预览；思考块与后续内容之间固定空一行。
- **TODO 右侧侧边栏**（`tui/sidebar.dart`：`todoSidebarWidth`、`buildTodoSidebarLines`）：屏幕 ≥ 72 列且有任务时，右侧以竖线分隔显示「任务 完成/总数」与 `☑/◐/☐` 列表（折行、超出提示剩余）；对话区自动收窄；移除了顶部 TODO 面板。
- **模型上下文目录**（`providers/model_catalog.dart`）：联网检索 2026 年公开资料（whizi.io 100 模型上下文目录 2026-08 快照、openreplay 上下文窗口对照表）后整理约 80 条模型名匹配规则：Claude（Sonnet 4.5/Opus 4.5/Haiku 4.5 200K，Opus 5 / Sonnet 4.6 / Fable 5 / Opus 4.7-4.8 1M）、OpenAI（GPT-5 系列 400K，GPT-5.4 1M，GPT-5.4-mini/nano 400K，GPT-4.1 约 1M，GPT-4o 128K，o3/o4-mini 200K）、Gemini 2.5/3 1M、DeepSeek（V4 1M、V3.1/V3.2 164K、chat/r1 64K）、Qwen（3-Coder-Next/3-Max 262K、3.5+/Plus 1M、旧版 128K）、Kimi（K2 262K、K3 1M）、GLM（5/5.1/4.6/4.7 200K、5.2/5.3 1M）、Grok、Llama、Mistral、MiniMax、Command 等；三个 provider 的 `capabilities(model)` 先查显式表再查目录；OpenAI 兼容 provider 的未知模型默认值从 128K 降为保守的 64K。新增配置覆盖 `providers.<name>.models.<model>.contextWindow/maxOutputTokens/价格`（`"*"` 兜底），由 `OverriddenProvider` 装饰器应用。
- 新增 `test/tui_polish_test.dart`（11 个测试：`seedFromMessages` 与 resume 后 TUI 回填、运行中 dispose 不崩溃、思考预览与空行、TODO 侧边栏宽度/内容、模型目录查询/未知默认/配置覆盖）；测试总数 193 → 204，全部通过；二进制与 `dist/` 重新生成（sha256 `fbed11a0…`）。

未验证项：真实终端中新的标题栏徽标、TODO 侧边栏与 `/resume` 切换后的界面需要用户重启新版本确认；模型目录中的上下文值为公开资料整理，遇到新模型或与官方不一致时以配置覆盖为准。

### 14.6 项目指令自动注入、`/thinking` 磁吸挡位与 `~/.1t-code/1t.md` 记忆更新（2026-12-27）

完成项：
- **项目指令每次请求自动注入**（`context/context.dart` 的 `loadProjectInstructionFiles`，`Engine._refreshProjectInstructions`）：每轮任务开始及每轮模型请求前实时读取 cwd 下的 `CLAUDE.md`、`AGENTS.md`、`1t.md`（只读存在的文件、跳过空文件），合并进系统提示词「项目记忆」段；文件新增、修改、删除在下次请求立即生效，并与启动时分层加载的记忆按路径去重。`loadMemoryFiles` 同时支持项目级 `1t.md`。
- **思考强度 `/thinking`**（`core/thinking.dart` 的 `ThinkingLevel`、`tui/thinking_overlay.dart`、`Engine.setThinkingLevel`）：5 个磁吸挡位 off/low/medium/high/max，分别映射到真实 JSON 值——Anthropic `thinking: {"type":"enabled","budget_tokens":1024/4096/12000/24000}`（关闭为 `{"type":"disabled"}`，并按 `max_tokens - 1` 收敛预算）；OpenAI Responses `reasoning: {"effort":"none|low|medium|high|xhigh"}`；OpenAI Chat 兼容端点 `reasoning_effort` 同值。`ModelRequest.thinking` 由引擎每轮请求携带；切换写入 `thinking_level_changed` 事件并随会话恢复。TUI 输入 `/thinking` 回车后用 `drawThinkingOverlay` 完全覆盖输入栏（行数等于输入区高度、每行 ≤ 列宽），`←/→`/`↑/↓`/滚轮按挡位磁吸切换、`1–5` 直达、`Home/End`、`Enter` 确认、`Esc` 取消；`/thinking <挡位>` 可直接切换。
- **用户记忆 `~/.1t-code/1t.md`**（`context/memory.dart`）：`MemoryStore` 原子写入（临时文件 + 重命名），`loadMemoryFiles` 优先读取该路径（兼容旧的 `<dataHome>/1t.md`）；测试隔离目录（`setDataHomeOverride` / `ONE_T_HOME`）下记忆文件随隔离目录重定向。每完成一轮任务（最终回复产生且未被取消）由 `EngineOptions.onTurnComplete` 触发两阶段更新：先生成合并草稿（输入：现有记忆、用户消息、助手回复、本轮实际加载成功的 skills 及描述、实际调用的工具），再校对病句/错别字/错误理解；输出需通过校验（非空、长度 ≤8000、非拒绝/寒暄、含结构）否则保留原文件；失败只提示不影响任务结果。`bootstrap` 已接线到当前 provider/model（辅助请求关闭思考）。
- 新增 `test/subsystems_test.dart`（18 个测试：挡位与三种 provider 请求体 JSON、引擎切换与事件、磁吸吸附与覆盖组件绘制/宽度/无 ANSI、项目指令同轮与跨轮增删改、记忆两阶段更新/校验失败保留原文件/校对失败回退草稿/引擎传入用户消息与 skills/异常不影响任务）；更新 `test/context_test.dart`、`test/headless_test.dart`、`test/extras_test.dart` 适配新记忆路径与 mock 脚本；测试总数 204 → 222，全部通过，`dart analyze` 0 issues。

未验证项：`/thinking` 覆盖组件在真实 Windows Terminal 中的按键与观感需人工确认；真实 Anthropic/OpenAI/DeepSeek 端点上各挡位 JSON 字段的兼容性（尤其 `xhigh` 与 `none` 对旧模型的可用性）尚未联网实测；记忆更新的真实模型效果需实际对话观察。

### 14.7 会话持久化新规范、Skill 命令化、指令遵循强化、记忆静默与鼠标拖选（2026-12-27）

完成项：
- **会话持久化（`sessions/store.dart`）**：路径统一为 `~/.1t-code/session/<project>/<timestamp>/<sessionId>.json`（`<stateHome>` 默认 `~/.1t-code`，测试覆盖/`ONE_T_HOME` 时跟随隔离目录）。`<project>` = 项目目录名 slug + `cwd` 路径 FNV 哈希前 8 位（如 `1t-code-a1b2c3d4`）；`<timestamp>` = 创建时间 `YYYY-MM-DDTHH-mm-ss.ffffff`（冒号换 `-`，兼容 Windows 文件名）；`<sessionId>` 沿用 `YYYYMMDD-HHmmss-xxxx`。单文件 JSON 含 `meta` / `events` / `snapshots`（base64），原子写入（临时文件 + 重命名）；`append/loadEvents/open/listSessions/searchSessions/rewindTo/fork/snapshot/restoreCheckpoint` 全部切到新结构；会话文件损坏时 `open` 抛 `SessionStorageError`。旧 `~/.1t/projects` 不再读取。
- **Skill 命令化（`extensions/skill_commands.dart`）**：启动时扫描 `<cwd>/.agent/skills/*/SKILL.md`（只认单数 `.agent`），SKILL.md 所在目录名即命令名；输入 `/xxx 参数` 时把去 frontmatter 的正文按 `<skill name="xxx" path="绝对路径">正文</skill>\n\n用户消息：<参数或“请按该 skill 的说明执行。”>` 拼接后作为用户消息发送给模型。TUI 补全/执行与 `--plain` REPL 均支持；优先级：内置命令 > 自定义命令 > skill 命令。
- **指令遵循**：系统提示词新增硬规则——严格按用户当前消息的字面意图行动、不扩大范围；寒暄/问候/感谢/确认类消息直接简短回复，不调用工具、不扫描项目、不加载 skill；回复正文不输出 `<thinking>` 等内部标签。项目指令/记忆注入包装注明“仅作为相关任务的背景规则参考，寒暄或无关消息不执行其中的启动/扫描流程”。记忆更新 prompt 禁止记录寒暄问候、未执行的想法、被拒绝或失败的工具尝试。
- **记忆更新静默**：`Engine._maybeUpdateMemory` 不再发出任何 `info` 事件，成功与失败都不进入对话流，失败只写日志文件；已清空被测试污染的真实 `~/.1t-code/1t.md`。
- **鼠标拖选**：TUI 进入/退出不再发送 `?1000h/?1006h` 鼠标上报序列，终端原生长按拖动选择与复制恢复可用；历史回看用 `PgUp/PgDn`（滚轮解析保留但默认收不到事件）。
- 测试更新：`test/sessions_test.dart` 增加路径规范/单文件结构与损坏文件测试；`test/subsystems_test.dart` 增加 skill 扫描与 plain REPL 拼接、指令遵循提示词/记忆 prompt 约束、记忆静默断言；`test/interaction_test.dart` 改为断言不发送鼠标上报序列。测试总数 222 → 226，全部通过，`dart analyze` 0 issues。

未验证项：真实 Windows Terminal 中的原生拖选复制、`PgUp/PgDn` 回看与 `/xxx` 补全观感需人工确认；真实模型对强化后提示词的遵循效果需实际对话观察；旧 `~/.1t/projects` 历史会话未迁移。

### 14.8 修复思考显示顺序/动画与流式输出卡顿（2026-12-27）

问题根因：
- `TranscriptModel._renderAssistant` 在存在正文时把思考块渲染在正文之后且只在 `done` 后显示，流式期间看不到思考块与“思考中…”动画。
- 新会话单文件 JSON 存储对每个流式增量事件（`assistant_delta` / `thinking_delta`）都执行整文件重写 + flush + 索引更新，token 越多写盘越慢，SSE 流式输出变成逐 token O(n) 落盘。

完成项：
- **思考顺序与动画**（`tui/transcript.dart`，`tui/app.dart` 传入 `_tick` 帧）：思考块始终渲染在正文之前，流式阶段实时显示旋转图标（`✻ ✶ ✷ ✸ ✹ ✺`）+“思考中… 已思考 N 字”最近内容预览，正文流式期间思考仍在上方；结束后显示“✻ 已思考 N 字”并与正文空一行。没有思考内容时也显示旋转的“思考中…”。
- **流式落盘合并**（`sessions/store.dart`）：`assistant_delta` / `thinking_delta` 只追加到内存事件列表并标记 dirty，不再逐 token 重写文件；下一个结构性事件（`assistant_message`、工具调用/结果、`turn_completed` 等）或 `flush()`（`Engine.dispose` 时调用）一次性原子落盘，索引只在结构性事件更新。流式期间每个 token 零磁盘 I/O。
- 新增测试：思考块在正文之前、流式中同时显示动画与字数、不同帧图标变化、500 个增量不重写文件且结构性事件/flush 后完整落盘。测试总数 226 → 228，全部通过，`dart analyze` 0 issues；重新编译 `build/1t.exe`。

### 14.9 滚轮只滚动界面、Write/Edit 实时逐行显示（2026-12-27）

完成项：
- **滚轮只滚动界面**（`tui/keys.dart`、`tui/app.dart`）：不开启鼠标上报时终端会把滚轮转成上/下方向键；单行输入下 `↑/↓` 改为滚动 transcript（每次 1 行），不再切换历史消息；历史消息改由 `Ctrl+P` / `Ctrl+N` 切换（新增 `KeyType.ctrlP` / `ctrlN` 解析）。帮助与输入栏提示同步更新。
- **Write/Edit 逐行实时显示**：`ToolContext.onProgress` → `EventTypes.toolProgress`（`{id, name, phase, line, total}`，流式增量事件，不逐条落盘）。`WriteTool` 改为逐行写入文件并每行回调进度；`EditTool` / `MultiEditTool` 对替换文本逐行回调（按总时长约 0.8 秒自适应节拍，取消时中止）。TUI `ToolItem` 记录 `progressLine / progressTotal`，运行中以绿色 `+` 行实时显示已写入内容；超过显示上限（折叠 8 行）后窗口自动滚动显示最近 8 行，并提示“⋮ 前面 N 行已折叠，自动跟随当前行”和“正在写入/正在编辑：第 X/Y 行（显示第 A–B 行）”；完成后切回正常 diff。
- 新增 4 个测试（Ctrl+P/N 解析、运行中逐行/上限滚动窗口/完成态、Write 与 Edit 进度事件及文件内容完整）；测试总数 228 → 231，全部通过，`dart analyze` 0 issues；重新编译 `build/1t.exe`。

未验证项：真实终端里滚轮滚动与逐行写入动画的观感需人工确认；流式进度事件在进程被强杀时可能丢失最后一小段（结构性事件落盘时补齐）。

### 14.10 MCP 项目配置、界面国际化与精准编辑子系统（2026-12-27）

完成项：
- **MCP 项目配置**（`config/mcp_config.dart`，`bootstrap.dart`）：加载 `<cwd>/.1t-code/mcp.json` 标准格式 `{"mcpServers": {"名称": {...}}}`，支持 stdio（command/args/env）、http（url/headers/authTokenEnv/oauth）、`sse`/`streamable-http` 别名按 http 传输、`disabled: true` 静默跳过；非法条目/语法错误以 warnings 通过 `onStatus` 提示不阻断启动。与 `settings.json` 的 `mcpServers` 合并，同名以项目 `mcp.json` 为准；连接后自动注册 `mcp__<server>__<tool>` 工具。`/mcp` 未配置提示更新。
- **国际化 i18n**（`i18n/i18n.dart`）：`I18n.locale` 自动跟随系统（`ONE_T_LANG` > `LC_ALL` > `LC_MESSAGES` > `LANG` > `Platform.localeName`，`zh*` → 中文，其余 → 英文），`I18n.setOverride` 供测试/手动切换；`tr(key, vars)` 占位符替换，缺键回退中文再回退键名。已覆盖 TUI 界面文案：内置命令说明、会话进入/恢复提示、输入占位与快捷键提示、状态栏、欢迎页、`/help`、权限模式名称与说明、权限确认/模型提问弹窗、会话选择器、`/thinking` 覆盖组件与挡位名称/说明、TODO 侧边栏。
- **精准编辑子系统**（`tools/precise_edit.dart`）：`LineIndex` 把行号映射到 UTF-8 字节偏移（按文件路径 + mtime + size 缓存，编辑后立即刷新），`PreciseEditEngine.editRange` 直接按字节切片替换第 `start_line..end_line` 行，无需逐行扫描/比对旧文本；可选 `expected_sha256` 校验目标行范围哈希，不一致返回当前内容并拒绝写入；空 `new_text` 表示删除行；自动维护行边界换行并以临时文件 + 重命名原子写入。新工具 `PreciseEdit` 注册进内置工具表；`Read` 新增 `include_hash: true` 在输出末尾给出所读行范围 sha256 供校验；系统提示词建议大文件局部替换优先使用 PreciseEdit。
- 新增测试（`test/subsystems_test.dart`）：MCP 标准配置解析/告警与 `.1t-code/mcp.json` 端到端连接 fake stdio 服务器并注册工具；i18n 语言归一化/回退与英文界面文案；PreciseEdit 哈希校验/替换/删除/越界/缓存与请求体 token 对比。测试总数 231 → 237，全部通过，`dart analyze` 0 issues；重新编译 `build/1t.exe`。

未验证项：真实第三方 MCP 服务器（npm 包等）的兼容性与 `sse` 旧协议端点需实测；英文界面只覆盖上述 TUI 文案，其余中文提示/日志尚未翻译；PreciseEdit 依赖模型按行号正确寻址，真实模型使用效果需对话观察。

### 14.11 项目引导自动检测与五条硬性规则增量注入（2026-12-27）

完成项：
- **项目引导自动检测**（`context/project_rules.dart` 的 `ensureProjectGuidance`，`bootstrap` 启动时调用）：
  - 缺少 `AGENTS.md` / `CLAUDE.md` 时自动创建，`CLAUDE.md` 内容固定为 `@../AGENTS.md`；已存在永不覆盖。
  - 检测 `.agent/skills/` 或 `.claude/skills/`：任一存在即复用（优先 `.agent/skills`），都不存在时创建 `.agent/skills/`；若其中没有 `project-*` 项目专属 skill，则自动创建 `project-<项目名>/SKILL.md`（frontmatter + 自动识别技术栈/目录地图/命令与约定占位/验收清单）。
  - `loadProjectInstructionFiles` 支持展开指令文件中的 `@相对路径` 引用行（如 `CLAUDE.md` 的 `@../AGENTS.md` 会展开为父目录 `AGENTS.md` 内容，最大递归 3 层）。
- **五条硬性规则增量注入**（`kProjectRules` / `buildIncrementalRulesSection`，`buildSystemPrompt` 末尾调用）：规则为①项目根需有 `AGENTS.md` 且 `CLAUDE.md` 内容只能是 `@../AGENTS.md`；②需有 `.agent/skills/` 或 `.claude/skills/` 与项目专属 skill（缺失自动创建）；③禁止生成垃圾注释；④每个子模块都要有 `README.md` 介绍；⑤禁止讨好用户。按每条规则的签名短语检查现有提示词/项目记忆，已存在同类规则时不重复插入（由已有表述生效），未覆盖的规则追加到 `# 硬性规则（必须遵守）` 段，并附带“回复前自动逐条检查是否违反以上规则，违反先修正再输出”的自检要求。
- 为本仓库补齐 `AGENTS.md` 与 `CLAUDE.md`（内容 `@../AGENTS.md`）。
- 新增 5 个测试（引导文件自动创建/不覆盖/复用已有 skills、`@../AGENTS.md` 展开、规则增量插入与去重、bootstrap 自动补齐并进入初始记忆）；测试总数 237 → 242，全部通过，`dart analyze` 0 issues；重新编译 `build/1t.exe`。

未验证项：规则对真实模型生成内容（垃圾注释、子模块 README）的约束效果需实际任务观察；自动创建的后端只在启动时执行，运行中手动删除项目 skill 不会在同会话内重建。

### 14.12 数据路径统一到 `.1t-code` 与引导界面重做（2026-12-27）

完成项：
- **数据路径统一**（`context.dart` 的 `stateHome` / `dataHome` / `userDataHome` / `projectDataHome`）：用户级数据目录统一为 `~/.1t-code`（测试覆盖或 `ONE_T_HOME` 时重定向），项目级配置目录统一为 `<cwd>/.1t-code`；settings / credentials / 会话 / 记忆 / 日志 / worktrees / 插件 / 命令 / 子代理 / output-styles / keybindings 全部只读写 `.1t-code`。移除旧的 `~/.1t/1t.md` 兼容回退与项目 `.1t/*` 配置路径；skill 发现改为用户 `~/.1t-code/skills`、项目 `.1t-code/skills` 加显式约定的 `.agent/skills` 与 `.claude/skills`（不再扫描 `.agents/skills`）。全局搜索/跳过目录/错误与帮助文案中的 `.1t` 路径同步更新。
- **引导界面重做**（`app/onboarding.dart`）：分步卡片式界面——顶部标题框（欢迎语与触发原因）、步骤 1/3 提供方选择（Anthropic / OpenAI / OpenAI 兼容端点 / Mock，带说明与编号高亮）、步骤 2/3 端点与模型（显示默认值与校验）、步骤 3/3 API Key（自动检测环境变量与本地凭据，粘贴时脱敏显示）、底部「配置摘要」框（提供方、模型、端点、API Key 状态、配置文件路径）与下一步提示；TTY 下启用 ANSI 配色（不支持时自动降级纯文本），所有写入落在 `~/.1t-code/settings.json` 与 `~/.1t-code/credentials.json`。
- 更新测试路径（`context_test`、`engine_test`、`extras_test`、`features_test`、`onboarding_test`、`tweaks_test`）为 `.1t-code`，并把旧兼容测试改为断言旧的 `~/.1t` 不再被读取。测试总数 242 全部通过，`dart analyze` 0 issues；重新编译 `build/1t.exe`。

未验证项：真实终端里引导界面的配色与对齐观感需人工确认；用户已有的 `~/.1t/settings.json` 不再读取，首次启动会重新进入引导向导（未自动迁移）。

### 14.13 项目引导改为由模型创建（2026-12-27）

调整：
- 移除 bootstrap 启动时的 `ensureProjectGuidance` 自动创建逻辑（不再在程序启动时生成 `AGENTS.md`、`CLAUDE.md` 或项目专属 skill）。
- 硬性规则文案更新为明确要求模型在首次处理项目任务时自行检测并用 Write 工具创建：`AGENTS.md` / `CLAUDE.md`（`CLAUDE.md` 内容只能是 `@../AGENTS.md`）、检测 `.agent/skills/` 或 `.claude/skills/`（存在就复用）及 `project-<项目名>/SKILL.md`（缺失才创建），并注明寒暄类消息不触发检测、程序启动时不会代建。
- `project_rules.dart` 精简为规则定义、缺口检测与增量段落生成；测试改为断言 bootstrap 不创建文件且系统提示词包含“由你使用 Write 工具创建”“程序启动时不会代你创建”。测试总数 240 全部通过，`dart analyze` 0 issues；重新编译 `build/1t.exe`。

未验证项：真实模型在首次项目任务中是否按要求自行创建这些文件，需实际对话观察。

### 14.14 引导界面修复边框溢出并精简文案（2026-12-27）

完成项：`app/onboarding.dart` 的引导框改为按显示宽度自动折行（长原因文本不再撑破边框，顶边公式修正为 `boxWidth - 3 - titleWidth` 保证四边严格对齐）；文案大幅压缩（标题框 3 行内、选项单行短说明、步骤标题紧凑、配置摘要 5 行）；修正选项显示顺序为 1→2→3→4。新增测试断言长原因文本折行后所有边框行宽度恒为 60 且选项顺序正确。测试总数 240 → 241，全部通过，`dart analyze` 0 issues；重新编译 `build/1t.exe`。

### 14.15 滚轮滚动流畅化、写入/编辑流式逐行显示与静默切换模式（2026-12-27）

完成项：
- **滚轮滚动流畅**（`tui/app.dart`、`tui/transcript.dart`）：输入事件处理后在空闲状态下立即重绘（不再等 33ms 帧计时器）；空闲时按「宽度/主题/展开/内容版本（`TranscriptModel.revision`）」缓存已渲染的 transcript 行，滚动零重排；连续滚动按键/滚轮（90ms 内）自动加速 1→2→3→5 行；仍只滚动界面，不切换输入历史。
- **写入/编辑过程流式逐行显示**：写入/编辑节拍调整为小文件每行约 120ms、大文件合并步进总时长约 2 秒内，运行中 TUI 每帧实时显示已写入的 `+` 行（超过 8 行折叠窗口跟随当前行并标出“正在写入/编辑：第 X/Y 行”），完成后再切换为完整 diff。
- **切换模式不再刷长提示**：`_applyMode` 不再向对话流写入“已切换权限模式：…”长说明，仅更新头部模式徽标与状态栏短暂高亮。
- 测试 241 个全部通过，`dart analyze` 0 issues；重新编译 `build/1t.exe`。

未验证项：真实终端里滚轮加速度与逐行写入动画的观感需人工确认。

### 14.16 展示类命令改为可滚动信息弹窗（2026-12-27）

完成项：新增 `InfoModalState` / `drawInfoModal`（`tui/modal.dart`）——居中定宽边框弹窗，按内部宽度自动折行（保留 ANSI）、标题栏右侧显示当前可见范围 `a-b / total`、底部滚动/关闭提示，任何行不超出屏幕；窄屏自动收窄、短内容不显示滚动指示。TUI 接入 `_infoModal` 状态与按键处理（`↑/↓`/滚轮逐行、`PgUp/PgDn` 翻页、`Home/End`、`Esc/Enter/q` 关闭），打开时隐藏输入光标与补全浮层。`/help`、`/model`(无参)、`/mode`(无参)、`/cost`、`/context`、`/stats`、`/skills`、`/agents`、`/mcp`、`/permissions`、`/doctor`、`/style`(无参)、`/plugin list` 的结果全部改为弹窗展示，不再写入对话消息流（错误与短状态提示仍在对话流或状态栏）。新增 1 个弹窗折行/滚动/窄屏测试；测试总数 242，全部通过，`dart analyze` 0 issues；重新编译 `build/1t.exe`。

未验证项：真实终端中弹窗的滚动与视觉观感需人工确认。

### 14.17 清理垃圾注释并为各子模块补齐 README（2026-12-27）

完成项：
- 清理无信息量注释：移除 `tui/app.dart`、`tui/transcript.dart`、`tui/modal.dart`、`tui/markdown.dart`、`tui/thinking_overlay.dart`、`i18n/i18n.dart` 的分区/步骤/布局复述类注释，以及 `permissions.dart`、`sessions/store.dart`、`acp_server.dart`、`extensions/skills.dart`、`engine.dart` 中被代码自身说明的注释；保留解释“为什么”与复杂约束的注释。
- 为 `lib/src/` 下全部 17 个子模块（acp、app、config、context、core、engine、extensions、headless、i18n、mcp、permissions、providers、sandbox、sessions、tools、tui、update）补充 `README.md`，介绍职责、关键文件与对外接口。
- 测试 242 个全部通过，`dart analyze` 0 issues；重新编译 `build/1t.exe`。

### 14.18 状态切换类反馈改为状态栏短暂提示，不再写入对话流（2026-12-27）

完成项：`tui/app.dart` 新增通用状态栏 toast（约 4 秒，`_showToast`）。切换思考强度（`/thinking` 组件确认与 `/thinking <挡位>`）、切换模型（`/model <name>`）、切换/清除输出风格（`/style`）、切换主题（`/theme dark|noColor`）、`/compact` 完成、`/image` 附加成功均改为状态栏短暂提示，不再向对话流 `addInfo` 写消息；`Engine.setOutputStyle` 也不再生 `info` 事件。`/model`、`/theme` 无参查询改为信息弹窗。测试 242 个全部通过，`dart analyze` 0 issues；重新编译 `build/1t.exe`。

### 14.19 文件写入/编辑改为模型生成参数时的真实流式显示（2026-12-27）

完成项：
- 新增 `ToolCallDelta` 模型事件（`core/models.dart`）：Anthropic（`input_json_delta`）、OpenAI Chat（`tool_calls` 增量 arguments）、OpenAI Responses（`response.function_call_arguments.delta`）在模型生成工具参数时实时产出增量片段；引擎转成流式事件 `tool_input_delta`（`{id, name, index, delta}`，不逐条落盘），与文本/思考同样实时到达 TUI。
- TUI（`tui/transcript.dart`）：收到 `tool_input_delta` 时创建/更新 `streaming` 状态的工具卡片，从可能不完整的 JSON 中增量解析 `file_path` 摘要与 `content` / `new_string` / `new_text` 内容，以 `+` 行逐行显示并带 `▍` 光标与“正在生成写入内容：第 N 行 · 已接收 M 字符”；超过 8 行同样跟随当前行。`toolCall` 到达时复用同一卡片进入执行阶段，`toolProgress` / `toolResult` 照常收尾（不再有额外重复卡片）。
- 移除 `file_tools.dart` 中人为的逐行延迟动画（`_paceProgress` 延时），Write 逐行写入与 Edit/MultiEdit 进度只如实上报，不再“写完后放动画”。
- 新增测试：三个 provider 的 `ToolCallDelta` 实时片段与拼接完整参数；TUI 流式 `tool_input_delta` 逐行预览、不完整 JSON 字符串解析、`toolCall` 复用卡片；测试总数 242 → 243，全部通过，`dart analyze` 0 issues；重新编译 `build/1t.exe`。

未验证项：真实 DeepSeek/Anthropic/OpenAI 端点上工具参数流式的实际观感需人工确认（部分端点可能把 tool_calls 一次性下发，此时仍会显示完整内容再执行，但不会有人为延迟动画）。

### 14.20 垃圾注释程序化检测与写入拦截（2026-12-27）

完成项：新增 `tools/comment_lint.dart`（`findJunkComments` / `junkCommentRejection`）检测装饰性分隔注释（`// ---------- renderer ----------`、`// ==== 模块 ====`、`# ----- init -----`）、无信息量/复述代码注释（定义变量、返回结果、同上等）、被注释掉的废弃代码；忽略文档注释 `///`、解释“为什么”的有效注释、字符串内的 `//` 与非代码文件。`WriteTool`、`EditTool`、`MultiEditTool`、`PreciseEditTool` 写入前校验，发现违规直接返回错误并列出行号/原因，拒绝修改文件；硬性规则文案补充具体禁用示例并说明工具会自动拦截。清理了 `providers/model_catalog.dart` 中残留的 `// ---- xxx ----` 分区注释。新增 2 个测试（检测规则与误伤边界、三种工具拒绝写入且不改文件、合法注释可通过）；测试总数 243 → 245，全部通过，`dart analyze` 0 issues；重新编译 `build/1t.exe`。

未验证项：检测规则覆盖常见机械模式，语义上“换汤不换药”的废话注释仍依赖模型自检；真实模型被拒后重试的表现需实际对话观察。

### 14.21 修复 `/resume` 切换会话后重复订阅 stdin 崩溃（2026-12-27）

根因：`/resume` 选中会话后入口循环销毁旧 `TuiApp` 并以新 bundle 创建第二个 `TuiApp`；旧实现的 `Terminal.input()` 每次对 `stdin` 做 `transform(utf8.decoder)` 并 `listen`，而 `stdin` 是单订阅流——第二次订阅抛 `Bad state: Stream has already been listened to`，旧订阅取消又关闭了 stdin 套接字，导致后续 `readLineSync`/退出提示出现 `FileSystemException: Socket is closed`。

完成项：`tui/terminal.dart` 新增 `SharedInput`（对 stdin 只订阅一次，对外暴露广播流，支持先后多个监听者且取消监听不关闭 stdin）；`TuiApp` 新增可选 `inputStream` 参数；`bin/1t.dart` 的 TUI 循环在整个生命周期共用同一个 `SharedInput`（首次真正进入 TUI 前才启动，循环结束 `finally` 中关闭，异常路径先关闭再等待按键）。新增 1 个测试验证广播输入流先后两个监听者互不影响。测试总数 245 → 246，全部通过，`dart analyze` 0 issues；重新编译 `build/1t.exe`。

未验证项：真实终端中 `/resume` 连续多次切换会话需人工确认（无 TTY 自动化交互测试）。

### 14.22 发布到 GitHub（1Titan）、安装程序、自适应图标与自动更新（2026-12-27）

完成项：
- **图标**：采用六瓣拓扑 + 中心 1t 标志设计，`assets/icon/` 提供 `1t-icon.svg`（内置 `prefers-color-scheme: light` 自适应）与显式 `1t-icon-light.svg`，以及深色/浅色 PNG 与多尺寸 ICO（`tool/package/make_icon.dart` 纯 Dart 栅格化生成）。
- **独立安装程序** `tool/installer/installer.dart` → `1t-setup.exe`：默认从 GitHub Releases 下载最新 `1t-windows-x64.exe` 并校验 `.sha256`（也支持 `--local` 或同目录程序离线安装），复制到 `~/.local/bin/1t.exe`，把该目录写入用户 PATH 并更新当前进程 PATH（POSIX 写入 shell rc）；`scripts/install.ps1` / `install.sh` 同步改为 `~/.local/bin` 并自动加入 PATH。
- **自动更新**：`updater.dart` 新增 `defaultUpdateManifestUrl`、`checkForUpdate`、`downloadUpdateToFile`（流式进度、取消）、`downloadVerifiedUpdate`、`launchDownloadedUpdate`；TUI 启动后台检查更新，发现新版本弹窗提供「取消 / 更新」，更新时显示进度条（`progressBar` / `drawUpdateProgressModal`），下载校验后启动下载的新程序（`--finish-update <旧exe> <旧PID>`），新程序等待旧进程结束后替换旧可执行文件并以原参数重新启动；`1t update [--apply]` 默认使用 GitHub 清单地址。
- **GitHub 仓库与协议**：仓库 `https://github.com/1Titan/1t-code`；新增 `LICENSE`（1Titan Open Source License 1.0 / 1TOSL-1.0），发布清单中的 license 字段同步更新；README 补充安装、更新与协议说明。
- 测试 247 个全部通过，`dart analyze` 0 issues。

### 14.23 发布形态调整：仅发布自解压安装程序与源码、协议独立仓库（2026-12-27）

完成项：`tool/installer/installer.dart` 支持读取自身末尾内嵌的 1t.exe 负载（`[1t.exe][1TSETUP1][uint64 长度]`）完成离线自解压安装，并新增 `--update <旧exe> <旧PID> [参数]` 自动更新模式（等待旧进程退出→替换→重启）；`tool/package/build_installer.dart` 负责把 `1t.exe` 嵌入安装程序并生成仓库根目录 `manifest.json`（指向 Releases 最新 `1t-setup.exe`）。更新器默认清单改为 `raw.githubusercontent.com/1Titan/1t-code/main/manifest.json`，下载并校验新安装程序后以 `--update` 启动它并退出旧进程。README 重写为简洁的项目介绍（含贡献者 @boxiaolanya2008）；1Titan 开源协议移至独立仓库 `1Titan/1titan-open-source-license` 并在主仓 LICENSE/README 链接；提交附带 `Signed-off-by: 1Titan` 与贡献者署名。

### 14.24 版本 0.2.0（2026-12-27）

- `/resume` 会话选择器与 `/resume <id>` 仅列出当前工作目录的会话：`SessionStore.listSessions` 新增可选 `cwd` 过滤（斜杠与尾部斜杠归一化，Windows 忽略大小写）。
- 版本号统一升至 0.2.0（`pubspec.yaml`、`appVersion`、ACP/MCP clientInfo、安装脚本默认版本、打包脚本默认值）；重新编译 `build/1t.exe` 与安装程序基座，生成 `dist/1t-setup.exe` 并更新根目录 `manifest.json`，发布 GitHub Release v0.2.0。
- 测试 248 个全部通过，`dart analyze` 0 issues。

### 14.25 启动动画与 API 模型列表切换（2026-12-27）

- **启动动画**：`lib/src/tui/splash.dart` 在交互式全屏 TUI 启动时于备用屏播放：居中图标（复用图标几何实时栅格化为 ANSI truecolor 半块字符，无彩色终端退化为明暗字符；按终端宽高自适应尺寸）→ 空两行 → 居中版本号 → 空两行 → 进度条（easeOutCubic 填充动画，约 1 秒，含淡入）。`--no-splash` 或 `ONE_T_NO_SPLASH=1` 可跳过；`--plain`、非 TTY 不播放。`buildStartupSplashFrame` 为纯函数，`test/splash_test.dart` 校验元素顺序、空行、居中和进度百分比。
- **通过用户 API/Key 获取模型**：新增 `lib/src/providers/model_listing.dart`（`ModelInfo`、`ModelLister`、`listModelsForProvider`、通用 `getJson` 与 OpenAI 列表解析）。`AnthropicProvider` 分页请求 `/v1/models`（x-api-key + anthropic-version，解析 display_name）；`OpenAiChatProvider` 请求 `{baseUrl}/models`，404 且 baseUrl 未带 `/v1` 时回退 `/v1/models`；`OpenAiResponsesProvider` 请求 `/models`；`MockProvider`/`EchoMockProvider` 提供 mock-1..3；`OverriddenProvider` 透传。鉴权失败映射为 `AuthError`，限流映射为 `RateLimitedError`。
- **`/model` 选择器**：TUI 中输入 `/model`（无参数）调用当前 provider 的 `listModels` 拉取模型，打开整页模型选择器（`drawModelPicker`：↑/↓/滚轮、PgUp/PgDn、Home/End、Enter 切换并 `engine.setModel`、Esc 取消，标记当前模型）；`/model <name>` 仍可直接切换；网络/鉴权失败在不丢当前会话的前提下提示错误。`test/model_listing_test.dart` 用本地 HTTP 服务覆盖三种 provider、分页、404 回退、鉴权失败、Mock 与选择器渲染。
- 测试 255 个全部通过，`dart analyze` 0 issues。

### 14.26 Orchestrator 多 agent 模式（许愿式编程）（2026-12-27）

- 背景调研：「许愿式编程（Wish Coding）」指用户用一句话提出愿望即等同于交付一个完整产品：不向用户追问规格、缺口用有记录的默认值补齐、交付必须端到端可运行并有验收证据；本地 `.claude/skills/wish-coding/` 给出了完整方法论（`wish-product-orchestrator`、`wish-to-product-spec.md`）。
- 新增 `lib/src/orchestrator/`：
  - `prompts.dart` 提供主代理系统提示词（`orchestratorSystemPrompt`）、子代理系统提示词（`subAgentSystemPrompt`）与主代理发送给子代理的任务提示词（`subAgentTaskPrompt`，自动拼入原始愿望、任务目标、独占文件范围、批次目标/接口约定/规格提示与交付要求）。
  - `orchestrator.dart` 的 `OrchestratorManager` 与 `DispatchTasks` 工具：主代理通过 `DispatchTasks` 传入 `tasks[{name, role, prompt, files}]` 批量派发；每个子代理是独立 `Engine` + `SessionStore`（存放在 `<stateHome>/orchestrator/<主会话ID>/<agentId>`，不出现在 `/resume`），继承主引擎模型/provider/工具/权限模式/skills，但不含 `DispatchTasks`、不提问用户、不更新记忆；最多 4 个子代理并行，完成后汇总最终汇报返回主代理；子代理权限询问串行转发到 TUI 提问弹窗；取消/退出时取消并清理子代理；子代理事件实时记录供 TUI 查看。
  - `Engine.setExtraSystemPrompt` 支持在主引擎上注入/清除 Orchestrator 系统提示词；`ToolRegistry.unregister` 支持退出时移除 `DispatchTasks`。
- TUI：`/orchestrator <愿望>` 开启模式（自动允许 `DispatchTasks` 派发，其余子代理操作仍按权限模式审批）；顶部 agent 标签栏显示 `主会话` 与各子代理编号/名称/状态图标；Orchestrator 模式期间启用鼠标点击上报（`1000h/1006h`）解析 SGR 左键点击坐标，可点击标签进入子代理只读会话查看实时进度，`Esc`/点击「主会话」/`Ctrl+G` 返回或循环切换；子代理会话跳过冗长任务提示词展示，只保留任务摘要；`/orchestrator agents|main|<编号|名称>|off` 管理查看与退出。
- 新增 `test/orchestrator_test.dart`（6 个用例）覆盖提示词内容、主代理派发双子代理并行执行与工具汇总、子代理提示词注入、权限询问转发、点击坐标解析与 `Ctrl+G`。
- 测试 261 个全部通过，`dart analyze` 0 issues。

### 14.27 Orchestrator 侧边子代理组件面板与记忆静默后台更新（2026-12-27）

- **记忆写入完全后台静默**：`Engine._runTurn` 在最终回复后先发出 `turnCompleted`，再以 `unawaited(_maybeUpdateMemory(...))` 触发记忆维护；记忆生成/校对只消费 provider 的文本增量（忽略 `ThinkingDelta`），不向对话流、transcript 或 TUI 发出任何思考/提示事件，也不阻塞回合结束与界面状态；失败仅写日志。
- **子代理组件面板**：新增 `lib/src/tui/orchestrator_panel.dart`，在 Orchestrator 模式右侧显示每个子代理一张卡片（编号/名称、状态图标与用时、角色、当前正在做什么：最近工具调用/等待权限确认/思考或生成中/完成/出错、负责文件），顶部「主会话」卡片可点击返回；宽终端（≥84 列）显示面板并记录整卡鼠标命中区域，窄终端退回顶部标签栏；点击卡片进入子代理会话（只读查看），`Esc`/点击主会话卡片返回，`Ctrl+G` 循环切换；面板随 `updates` 流实时刷新。
- 新增 `test/orchestrator_test.dart` 面板渲染/活动摘要/命中区域用例与 `test/subsystems_test.dart` 记忆后台静默用例。
- 测试 263 个全部通过，`dart analyze` 0 issues。

### 14.28 修复思考重复、子代理卡片重绘、积极派发与子代理默认 auto（2026-12-27）

- **思考块重复显示修复**：流式 `tool_input_delta` 会在当前 `AssistantItem` 之后插入 `ToolItem`，`assistant_message` 原先只合并 `items.last` 导致新建重复的 AssistantItem；现从末尾向前查找未定稿的 AssistantItem 合并并定稿。
- **子代理组件面板重绘**：`orchestrator_panel.dart` 去掉所有框线字符（`╭╮╰╯│─`），改为实心 surface 背景色块卡片；当前查看卡片标题反色高亮，卡片之间空行分隔，内容显示状态/用时、角色、当前活动与负责文件，整卡可点击。
- **更积极派发子代理**：主代理系统提示词与 `DispatchTasks` 工具描述加入强制前置规则（最多 3 次只读调研后必须立即派发、默认首批至少 2 个子代理、不允许自己写实现）；TUI 在主代理结束回合但仍未派发任何子代理时自动追加最多 2 次提醒要求立即调用 `DispatchTasks`。
- **子代理默认 auto 权限**：所有子代理固定使用 `auto` 模式（`_SubagentPermissionEngine`），工作区写入与普通命令自动通过；仅当 Bash/Shell 命令匹配 `rm / rmdir / unlink / shred / del / erase / rd / Remove-Item / git clean -f` 等删除类命令（或越界写/项目 deny 规则）时转交主 TUI 询问。
- 子代理面板视觉二次优化：参照双列信息卡片设计，标题行 `ORCHESTRATOR` + 圆角数量徽章、主会话卡片显示「愿望 / 权限（胶囊徽章）· N 子代理」两列，子代理卡片标题行左侧编号名称 + 右侧状态点与耗时，`角色 / 状态 / 文件` 两列弱化标签 + 亮色内容，选中卡片左侧亮蓝竖条 + 卡片实心背景，思考/生成状态用灰色斜体 + spinner，完成/出错/等待权限分别用绿/红/琥珀色，文件使用 `📄` 图标；面板宽度 30–44 列。
- 网络/TLS 瞬时错误重试修复：`HandshakeException` / `TlsException` 以及流式读取阶段的 Socket/Http/IO 错误统一映射为可重试 `ProviderError`，引擎按退避策略自动重试，避免偶发 TLS 握手中断直接让子代理失败。
- 测试 265 个全部通过，`dart analyze` 0 issues。

### 14.29 版本 0.3.0 发布（2026-12-27）

- 版本号统一升至 0.3.0（`pubspec.yaml`、`appVersion`、安装脚本默认版本、打包脚本默认值）；重新编译 `build/1t.exe` 与安装程序基座，生成 `dist/1t-setup.exe`（15.1 MB）并更新根目录 `manifest.json`，提交并发布 GitHub Release v0.3.0。
- 本版本包含：Orchestrator 多 agent 许愿式编程模式（提示词、`DispatchTasks`、右侧可点击子代理卡片、子代理默认 auto 权限、积极派发与自动提醒）、启动动画、通过用户 API Key 获取模型列表与 `/model` 选择器、`/resume` 仅列当前目录会话、记忆后台静默更新、流式思考重复修复、网络/TLS 瞬时错误可重试。
- 测试 265 个全部通过，`dart analyze` 0 issues。

### 14.30 桌面 GUI（Flutter/Dart）与 modern-2026 审计（2026-12-28）

完成项：

- **modern-2026 全量审计**：17 个审计分片报告写入 `docs/audit/parts/audit-*.md`（acp/app/config/config-repo/context/core/cross/engine/entry-tool/extensions/mcp/orchestrator/providers/sessions/tools/tui-a/tui-b），汇总为 `docs/audit-report.md`（P0=5、P1=72、P2=227，仓库配置缺失 P0=1/P1=12/P2=8）；延后项登记 `docs/tech-debt.md`（`TD-001`–`TD-236`，无 `EX-*` 豁免）。审计发现的 P0 中，WriteTool 落盘字节损坏已修复；TUI `lib/src/tui/app.dart` 4 项 P0（单文件 2078 行与 `_renderNow`/`_handleKey`/`_handleBuiltin` 超长）保留在摘要中，拆分工作按 P1/P2 登记 TD 延后。
- **P0 修复（WriteTool）**：`lib/src/tools/file_tools.dart` 的 `WriteTool.run` 统一 `lastWriteIdx = rawLines.length - 1`，修复以 `\n` 结尾内容多写一个空行导致落盘字节与传入 `content` 不一致；`test/tools_test.dart` 新增 2 个用例（落盘字节精确断言覆盖 `'a\n'`/`'a'`/`'a\nb\n'`/`'a\nb'`/`''`/`'\n'`/`'a\n\n'`，以及逐行进度回调断言）。`dart analyze` 0 issues、`dart test` 267 通过。
- **仓库工程配置补齐**：新增 `.editorconfig`、`.env.example`、`analysis_options.yaml`（`strict-casts` + 零告警 lint 规则集）、`Makefile`（`verify` 聚合安装/格式/分析/测试/审计/密钥扫描/构建，含 `gui-*` 目标）、`lefthook.yml`（pre-commit）、`.github/workflows/ci.yml`（Dart 根包 job + Flutter `gui` job，含 Windows release 构建 job）、`.github/CODEOWNERS`、`.github/dependabot.yml`、`.github/pull_request_template.md`、`.github/ISSUE_TEMPLATE/{bug_report,feature_request,question}.md`、`SECURITY.md`、`CHANGELOG.md`（Unreleased + 0.2.0/0.3.0）、`docs/adr/0000-template.md`，并补全 `.gitignore`。
- **设计系统与契约**：`gui/design/tokens.json`（W3C DTCG 三层令牌，亮/暗主题映射）、`gui/docs/design/tokens.md`（含 WCAG 对比度实测表）、`gui/docs/design/architecture.md`（冻结架构契约 v1）、`gui/docs/adr/0001-flutter-desktop-gui.md`（采用 Flutter 3.50.4 + `material_ui ^1.14.0`，否决 WebView/Tauri/Electron/FFI/第三方状态库），以及 `shell.md`、`chat.md`、`composer.md`、`dialogs.md`、`orchestrator.md`、`a11y-i18n.md` 设计稿。
- **GUI 包实现（`gui/`，pubspec name `one_t_code_gui`）**：新增 `gui/` Flutter 包（依赖仅 `flutter`、`material_ui ^1.14.0`、`one_t_code: {path: ../}`；dev 仅 `flutter_test`、`flutter_lints ^6.0.0`；移除模板 `cupertino_icons`）。
  - domain（纯 Dart）：`engine_contract`（26 类事件常量与根包逐字一致）、`transcript_item`、`transcript_model`（事件投影与 replay）、`tool_summary`、`format`、`slash_commands`（18 条命令）、`settings_view`、`orchestrator_view`。
  - infrastructure：`engine_gateway.dart` 作为唯一 `import 'package:one_t_code'` 的端口文件，定义 `EngineGateway`/`EngineBinding`/`OrchestratorBinding` 与 `OneTEngineGateway` 真实实现（复用 `bootstrap()`、`Engine` 事件流、`SessionStore`、`ModelLister`、`OrchestratorManager`、i18n）。
  - application：4 个 `ChangeNotifier` 控制器（`AppController`/`ChatController`/`SessionController`/`OrchestratorController`），微任务合并通知、权限/提问队列、斜杠命令分派与自定义命令/skill 展开、会话切换/fork/rewind 串行化。
  - ui：`theme`（`AppTokens` 四套主题与 `AppTheme`）、`shared`（`AppButton`/`AppDialog`/`StatusBadge`/`StateViews`/`FocusRing`/`CodeBlock`/自研 `MarkdownView`/`ToolCard`）、`features/{shell,chat,composer,dialogs,sessions,orchestrator,settings}` 全部界面。
  - i18n：根包新增 `lib/src/i18n/gui_messages.dart`（`gui.*` 文案 zh/en 成对）与 `test/i18n_gui_test.dart`；GUI 经 `lib/src/l10n.dart` 的 `tr()` 读取。
  - 文档：`gui/README.md` 重写为项目介绍，新增 `gui/docs/README.md` 文档索引；根 `README.md` 增加「桌面 GUI（Flutter）」章节；各模块目录补齐 `README.md`。
- **测试数变化**：根包 265 → 267（审计后 WriteTool 修复 +2）→ **273**（i18n GUI key 测试等）；`gui/` `flutter test` 全量 **458 passed**（2026-12-28 全量验收），`flutter analyze` 0 issues，`dart format --output=none --set-exit-if-changed lib test` 通过；`flutter test --coverage`：`lib/` 行覆盖 93.1%（8481/9110），`domain + application` 96.0%（1496/1558）。`flutter pub get` / `flutter analyze` / `flutter test` 之后新增的架构边界测试（`gui/test/architecture_layers_test.dart`）与 Windows release 构建/冒烟结果见后续记录（写本节时 verify-build 尚未完成）。
- **未验证项（如实列出）**：
  - 真实 API 网络调用（Anthropic/OpenAI 真实流式、模型列表拉取、真实工具执行）未在 GUI 中端到端验证，测试全部基于 `MockProvider`、`FakeEngineGateway` 与本地夹具。
  - 真实桌面/终端人工走查未执行（GUI 键盘全流程走查、拖选复制、输入法 composing、高对比主题实机观感、真实窗口截图确认）。
  - Windows release 构建产物与冒烟运行结果由 verify-build 补记（见后续记录）；macOS/Linux 构建不支持且未验证。
  - 真实 MCP 服务器、真实插件/skill/自定义命令发现、`Task` 子代理与 Orchestrator 全链路仅在 fake/本地夹具层面覆盖，未接真实模型与外部 MCP 进程验证。
  - `Makefile` 目标与 `lefthook.yml` 未验证（本机未安装 make/lefthook，未执行 `lefthook validate`/`install`）；`analysis_options.yaml` 生效后根包 `dart analyze` 0 issues 已验证。
  - 根包 `dart format --output=none --set-exit-if-changed lib bin tool test` 未基线化：本轮实测退出码 1（108/115 文件不符合默认格式），CI 根包 job 暂不阻断格式检查（见 `.github/workflows/ci.yml` 注释）；GUI 包格式检查已通过。
  - 架构边界检查配置（`docs/tech-debt.md` `TD-234`）与 `pubspec.yaml` SDK 约束收紧（`TD-233`）仍为 open 技术债。

### 14.31 最终全量门禁复验（final-gate，2026-12-28）

所有实现与修复结束后，由 final-gate 逐条实跑（无其他 worker 并行），实测结果如下：

- **根包（`D:/31702/1t-code`）**
  - `dart analyze`：退出码 0，`No issues found!`。
  - `dart test`：退出码 0，**273 passed**（stderr 仅 2 条预期的配置字段警告）。
  - `dart compile exe bin/1t.dart -o build/1t.exe`：退出码 0，产物 `build/1t.exe` 8,933,888 字节（约 8.9 MB）。
- **GUI（`gui/`，Flutter 3.50.4）**
  - `flutter pub get`：退出码 0。
  - `flutter analyze`：退出码 0，`No issues found!`。
  - `dart format --output=none --set-exit-if-changed lib test tool`：退出码 0（136 文件 0 changed）。
  - `flutter test`：退出码 0，**499 passed**。
  - `flutter test --coverage` + `dart run tool/check_coverage.dart`：退出码 0；总体行覆盖 **8640/9265 = 93.3%**（阈值 ≥70%），核心层（domain+application）**1521/1584 = 96.0%**（阈值 ≥85%）；分支覆盖不可用（lcov BRDA 0 条，`TD-237`）。
  - `dart run tool/check_coverage.dart --self-test`：退出码 0（`ok/coreFail/overallFail/empty` 四项 ok）。
  - `flutter build windows --release`：退出码 0，产物 `gui/build/windows/x64/runner/Release/one_t_code_gui.exe`（90,624 字节），Release 目录 30,329,418 字节（约 29 MB）。
- **桌面冒烟**：以 `ONE_T_HOME=%TEMP%\one_t_gui_smoke_final` 隔离启动 `one_t_code_gui.exe`，8 秒后进程存活、`MainWindowTitle=1t-code`、`Responding=True`，随后 `Stop-Process` 结束。
- **规范自查**：`gui/lib` 有效代码行 >400 的文件 0 个（最大 `ui/shared/tool_card.dart` 400 行）；`// ignore` 0 处；`ui/features` 与 `ui/shared` 硬编码 `Color(0x`/`Colors.` 0 处；启发式扫描 >50 行函数命中 2 处（`app_tokens.dart` `AppTokens.copyWith` 签名约 91 行、函数体 47 行，属 `ThemeExtended` 公开令牌字段保留；`shell_dialogs.dart` `showRequestedDialog` 约 94 行，为 switch 分派器，已如实记录在复核报告）；根包 `git status --short` 共 21 项改动（5 项修改 + 16 项新增），无 Node/Python 脚本改写 Dart 的痕迹。
- **文档一致性**：`gui/README.md` 覆盖率数字按实测更正为 8640/9265 = 93.3%；`CHANGELOG.md` `[Unreleased]` 含 GUI 条目；`docs/audit-report.md` 第 6 节含 WriteTool 修复与工程配置补齐记录；`gui/docs/review-2026-12-28.md` 末尾追加「复核结果（final-gate）」章节。
- **未闭环 / 遗留**：根包 `dart format` 未基线化；根包架构边界检查仍为占位（`TD-234`，CI `Architecture boundaries` 步骤仍为 echo）；`gui/lib/src/ui/features/dialogs/question_dialog.dart:156` 仍有中文字面量比较（P1-5 部分）；无 Windows 桌面 E2E 与 CI 独立 a11y 扫描（`TD-238`）；`Makefile`/`lefthook` 本机未验证。
