# 1t-code

<img src="assets/icon/1t-icon.png" width="96" alt="1t-code icon" align="right" />

用 Dart 3 编写的 **TUI 优先** coding agent harness，能力对标 Claude Code 与 Codex：agent loop、内置工具、权限与沙箱、记忆文件、上下文压缩、MCP、skills、hooks、subagents、会话恢复/回退、后台任务、worktree 隔离、图片输入、headless 与 ACP 自动化。

- 计划文档：[docs/implementation-plan.md](docs/implementation-plan.md)（§12 首轮进展、§13 第二轮补齐、§14 第三轮补齐）
- 实测数据：[docs/BENCHMARKS.md](docs/BENCHMARKS.md)
- 技术栈：Dart 3.14+，**零运行时第三方依赖**（仅 `dart:` 标准库），测试用 `package:test`
- 平台：Windows / macOS / Linux
- 图标：`assets/icon/`（深色 `1t-icon.{svg,png,ico}`、浅色 `1t-icon-light.{svg,png,ico}`；SVG 支持 `prefers-color-scheme` 自动切换）

## 安装

### 独立安装程序（Windows）

下载 Releases 中的 `1t-setup.exe` 并运行：

```powershell
.\1t-setup.exe                 # 下载最新 1t.exe，安装到 %USERPROFILE%\.local\bin\1t.exe，并加入用户 PATH
.\1t-setup.exe --local .\1t.exe  # 使用本地已有的 1t.exe 离线安装
```

安装后新开终端，在任意项目目录运行 `1t` 即可（首次运行进入配置向导）。也可用脚本安装：`powershell -ExecutionPolicy Bypass -File scripts\install.ps1`，或 macOS/Linux 的 `sh scripts/install.sh`；两者同样安装到 `~/.local/bin` 并加入 PATH。

## 快速开始

```bash
dart pub get
dart run bin/1t.dart                 # 启动全屏 TUI（默认 anthropic provider）
dart run bin/1t.dart --provider mock # 无 API Key 的本地演示模式
dart run bin/1t.dart --plain         # 线性 REPL（无光标控制；非 TTY 自动切换）
dart run bin/1t.dart doctor          # 环境自检
dart run bin/1t.dart --help          # 全部命令与选项

dart compile exe bin/1t.dart -o build/1t.exe   # 单文件二进制（约 7.9MB，冷启动约 86ms）
```

### Windows 双击启动（首次运行）

直接双击 `1t-windows-x64.exe`（不带参数）时：

- 若还没有可用的模型配置，不会闪退，而是进入**首次运行配置向导**：选择 Anthropic / OpenAI / OpenAI 兼容端点 / Mock 演示模式 → 填写（或回车用默认）模型名 → 粘贴 API Key（或留空稍后用环境变量设置）。
- 向导把配置写入 `%USERPROFILE%\.1t\settings.json`；选择保存的 API Key 写入 `%USERPROFILE%\.1t\credentials.json`（仅本机账户可读；环境变量 `ANTHROPIC_API_KEY` / `OPENAI_API_KEY` / `ONE_T_API_KEY` 始终优先）。
- 首次运行时会先弹出 Windows SmartScreen「Windows 已保护你的电脑」：点「更多信息」→「仍要运行」。如果 exe 是从网络下载的，可在 PowerShell 执行 `Unblock-File .\1t-windows-x64.exe`。
- 其他启动错误在 TUI 模式下也会停在「按回车键退出…」，不会一闪而过；之后可运行 `1t doctor` 查看配置状态。

### Provider 与密钥

| provider | 说明 | 环境变量 |
|---|---|---|
| `anthropic` | Anthropic Messages API（流式、tool use、prompt caching、thinking、图片） | `ANTHROPIC_API_KEY` 或 `ONE_T_API_KEY` |
| `openai` | OpenAI Responses API（流式、function calling、reasoning、图片） | `OPENAI_API_KEY` 或 `ONE_T_API_KEY` |
| `openai-compatible` | Chat Completions 兼容端点（DeepSeek、Qwen、Ollama、LM Studio…），需配置 `baseUrl` | `ONE_T_API_KEY` / `OPENAI_API_KEY` / 自定义 `apiKeyEnv` |
| `mock` | 测试与演示用，不需要密钥 | — |

命令行覆盖：`--provider <name>`、`--model <name>`；环境变量 `ONE_T_PROVIDER`、`ONE_T_MODEL`、`ONE_T_BASE_URL`、`ONE_T_HOME`（数据目录，默认 `~/.1t`）。

> 默认模型名（`claude-sonnet-4-5` / `gpt-5-codex`）只是初始值，请按账号可用模型用 `--model` 或配置覆盖。

## 界面：全屏 TUI

```
 1t-code · D:\work\proj · claude-sonnet-4-5 · default
 [x] 读代码
 [~] 修改实现
 [ ] 跑测试

 ❯ 帮我修复登录限流 bug
   先看一下相关代码。
 ✓ Read(lib/rate_limit.dart) 12ms
   1  class RateLimiter {
   … +42 行（Ctrl+O 展开）
   已定位问题并完成修复，测试通过。

 ────────────────────────────────────────────────────────
  输入消息，或 / 查看命令；@ 补全文件，Tab 补全命令…
 Enter 发送 · Alt+Enter 换行 · Esc 中断 · Shift+Tab 切换模式 · Tab 补全 · Ctrl+O 展开 · Ctrl+Z 撤销
 ○ 就绪 · default                        ctx 12% · 840 tok · $0.0031 · 20261227-143137
```

| 按键（默认，可在 keybindings.json 改） | 作用 |
|---|---|
| `Enter` | 发送（补全浮层打开时：已输入完整命令则执行，否则采用选中候选） |
| `Alt+Enter` | 换行（`newline`，可改为如 `ctrl+j`） |
| `Esc` | 关闭补全浮层；中断当前轮；空闲时清空输入（`interrupt`） |
| `Shift+Tab` 或 `Ctrl+T` | 循环切换权限模式（`cycle_mode`）；切换后 Transcript 会显示模式说明 |
| `Tab` | 采用当前补全候选（`/` 命令或 `@` 文件） |
| `↑/↓` | 补全浮层打开时选择候选；否则单行输入时浏览历史 |
| 鼠标滚轮 | 上下滚动对话（每次 3 行）；`PgUp/PgDn` 也可滚动 |
| `PgUp/PgDn` | 滚动对话 |
| `Ctrl+O` | 展开/折叠工具输出与完整 diff（`expand_tools`） |
| `Ctrl+Z` | 撤销输入编辑（`undo`） |
| `Ctrl+C` | 运行中取消；空闲时清空输入；空输入 1.5 秒内连按两次退出 |
| `Ctrl+D` | 输入为空且空闲时退出（`quit`） |

**权限模式**（顶部标题栏末尾用唯一一个彩色徽标显示当前模式；切换时状态栏高亮 `✓ 已切换到 …` 4 秒；`/mode` 查看全部与说明）：

| 模式 | 行为 |
|---|---|
| `default` | 只读工具自动放行；写入、命令、联网与子代理都需确认 |
| `acceptEdits` | 工作区内文件编辑自动放行；命令、联网与子代理仍需确认 |
| `auto` | **低风险自动通过**：工作区写入、普通命令、联网读取、子代理自动放行；只有高危命令（`rm -rf /`、下载管道执行等）与越界写入需确认；`ask`/`deny` 规则仍生效 |
| `plan` | 只读调研并给出计划；任何写入与命令都被拒绝 |
| `bypassPermissions` | 除 `deny` 规则与高危命令外全部放行（谨慎使用） |

**界面渲染**
- Markdown：标题、粗体、斜体、删除线、行内代码、链接、围栏代码块（左侧色条 + 语言标签）、有序/无序/任务列表、引用、分隔线、管道表格（超宽自动收缩）。
- Diff：`Write` / `Edit` / `MultiEdit` 工具卡片直接显示彩色 diff（`+` 绿、`-` 红、上下文灰），超过 8 行变更自动折叠，`Ctrl+O` 展开完整 diff；`Read` 折叠时显示「读取 N 行」。
- 补全浮层：输入 `/` 或 `@` 时在输入框上方实时列出匹配的命令/文件（带说明），`↑/↓` 选择、`Tab` 采用。
- Windows 终端：启动时通过 FFI 开启控制台 VT 输入/输出模式（`ENABLE_VIRTUAL_TERMINAL_PROCESSING` / `ENABLE_VIRTUAL_TERMINAL_INPUT`），使颜色、`Shift+Tab`、方向键、`PgUp/PgDn` 在 Windows Terminal / conhost 中生效；若无法开启则自动切换为无颜色主题。

权限确认弹窗（纵向选项 + 整行高亮）：`↑/↓` 选择，`Enter` 确认，或 `y`（允许一次）/ `a`（始终允许，写入项目 `.1t/settings.local.json`）/ `n`（拒绝）。弹窗展示「说明」（模型为这次操作填写的 `description`，若有）、工具与目标（长命令最多显示 4 行，其余以「… 其余 N 字已省略」收尾），不再显示泛泛的「原因」；并行子代理产生的多个询问会排队逐个确认。

模型提问弹窗（AskUserQuestion）：同样为纵向选项列表，`↑/↓` 选择、`1-4` 直接选、`Enter` 确认、`Esc` 取消；系统提示词要求模型在调用需要确认的工具（Bash / Write / Edit / MultiEdit / WebFetch / KillShell / Task 等）时填写一句简短中文 `description` 说明这次操作要做什么，直接显示在审批弹窗里。

内置斜杠命令：`/help` `/model [name]` `/mode [mode]` `/stats` `/compact` `/context` `/cost` `/clear` `/resume` `/skills` `/agents` `/mcp` `/permissions` `/doctor` `/init` `/image <path>` `/theme [dark|noColor]` `/style [name]` `/plugin list|install <dir>|remove <name>` `/review [关注点]` `/quit`。输入框与状态栏保持精简（只显示运行状态与模式徽标），会话 ID、上下文占用、token 用量与费用统一用 `/stats` 查看。另可发现 `.1t/commands/*.md` 与 `~/.1t/commands/*.md` 自定义命令（支持 `$ARGUMENTS`、`$1..$9`）。

- **`/resume`**：输入后进入独立的会话选择界面（整页列表，按更新时间排序），`↑/↓` 或滚轮选择、`PgUp/PgDn` 翻页、`Enter` 进入所选会话（会先取消并收尾当前回合，再以该会话自己的工作目录与会话 ID 重新启动 TUI，并把历史消息回填到界面）、`Esc` 取消；也可以 `/resume <session-id>` 直接切换。
- **TODO 侧边栏**：`TodoWrite` 更新任务清单后，屏幕右侧出现独立侧边栏（竖线分隔，显示 `任务 完成数/总数` 与逐项状态 `☑/◐/☐`，长任务自动折行，放不下时提示剩余数量）；屏幕较窄（< 72 列）时自动隐藏。
- **思考过程**：流式阶段显示「✻ 思考中… 已思考 N 字」+ 最近最多 8 行（约 1600 字）预览；结束后显示「✻ 已思考 N 字」+ 开头最多 8 行预览，并在其与后续内容之间空一行。
- **模型上下文窗口**：内置 `model_catalog.dart` 按模型名给出真实上下文与最大输出（如 Claude Sonnet 4.5 200K、Opus 5 / Sonnet 4.6 1M、GPT-5 400K、GPT-5.4 1M、GPT-4.1 约 1M、GPT-4o 128K、Gemini 2.5/3 1M、DeepSeek V4 1M、DeepSeek Chat 64K、Qwen3-Coder 256K、Qwen3.5-Plus / Qwen-Plus 1M、Kimi K2 262K、GLM-5 200K / GLM-5.2 1M、Grok 4.3 1M 等）；未收录的模型按保守的 64K 处理，不再统一按 128K。可在配置中按模型覆盖：`"providers": {"openai-compatible": {"models": {"my-model": {"contextWindow": 200000, "maxOutputTokens": 8192}, "*": {"contextWindow": 32000}}}}`。
- **输入区**：上下各一条横线包住输入行（等宽整行）；当前权限模式只在顶部标题栏用彩色徽标显示一次；切换权限模式时状态栏会短暂高亮「✓ 已切换到 acceptEdits · 自动接受编辑」，同时写入对话记录。
- **输出长度**：不再人为限制输出 token（`maxTokens` 配置已废弃并被忽略）；Anthropic 请求使用模型能力表里的最大输出 token 数，OpenAI Responses / Chat 兼容端点不发送 `max_output_tokens` / `max_tokens`。

图片：`/image shot.png` 把图片（png/jpg/gif/webp，≤3MB）附加到下一条消息，随消息发送给模型；终端支持 Kitty 或 iTerm2 图片协议时内联显示，否则只显示 `[图片 xN]` 标记。

## 配置

分层合并（后者覆盖前者）：`~/.1t/settings.json` → `<项目>/.1t/settings.json` → `<项目>/.1t/settings.local.json` → 环境变量 → 命令行参数。

```json
{
  "provider": "openai-compatible",
  "model": "qwen3-coder",
  "providers": {
    "openai-compatible": {
      "type": "openai-compatible",
      "baseUrl": "http://localhost:11434/v1",
      "apiKeyEnv": "ONE_T_API_KEY"
    }
  },
  "pricing": {
    "qwen3-coder": {"input": 0.3, "output": 1.2, "cacheRead": 0.0}
  },
  "permissions": {
    "allow": ["Bash(git status*)", "Bash(git diff*)"],
    "ask": ["Write"],
    "deny": ["Bash(rm -rf *)"]
  },
  "hooks": {
    "PreToolUse": [{"command": "python audit.py", "timeoutMs": 5000, "blockOnError": false}],
    "Stop": [{"command": "notify-send done"}]
  },
  "mcpServers": {
    "fs": {"command": "npx", "args": ["-y", "@modelcontextprotocol/server-filesystem", "/tmp"]},
    "remote": {"type": "http", "url": "https://example.com/mcp", "authTokenEnv": "MY_MCP_TOKEN"}
  },
  "allowedDirs": ["../shared-lib"],
  "sandbox": true,
  "autoCompact": true,
  "compactThreshold": 0.8,
  "maxTurns": 50,
  "outputStyle": "concise",
  "updateUrl": "https://example.com/1t/manifest.json"
}
```

- 权限规则：`Tool` 或 `Tool(目标 glob)`，优先级 `deny > ask > allow`，之后看权限模式与工作区边界（越界写一律询问）。
- 系统提示词包含工作范围硬性约束：只能在当前项目目录（cwd）内工作，不得因任何原因访问其他工作区，除非用户明确允许或目录在 `allowedDirs` 中。
- 凭据：环境变量优先；没有环境变量时回退读取 `~/.1t/credentials.json`（键名为环境变量名，如 `ANTHROPIC_API_KEY`，可由首次配置向导写入，也可手动创建）。
- 记忆文件：`~/.1t/1t.md` → 从仓库根到 cwd 的 `AGENTS.md`、`CLAUDE.md` → `AGENTS.local.md`。
- 技能目录：`~/.1t/skills/*/SKILL.md`、`.1t/skills`、`.agents/skills`、`.claude/skills`（只读兼容）；启动只注入 name + description，调用 `Skill` 工具时才加载正文。
- 子代理定义：`~/.1t/agents/*.md`、`.1t/agents/*.md`（frontmatter：`name`、`description`、`tools`、`model`）。
- 输出风格：`~/.1t/output-styles/*.md`、`.1t/output-styles/*.md`；`outputStyle` 可写风格名或内联文本。
- 键位：`~/.1t/keybindings.json`、`.1t/keybindings.json`，格式 `{"newline": "ctrl+j", "expand_tools": ["ctrl+o", "f1"]}`。
- 插件：`~/.1t/plugins/<name>/`（`plugin.json`、`skills/`、`commands/`、`agents/`）；用 `1t plugins install <dir>` 或 `/plugin install <dir>` 安装。
- MCP：`type: "stdio"`（默认，`command`/`args`/`env`）或 `type: "http"`（Streamable HTTP：`url`、`headers`、`authTokenEnv` 作为 Bearer token）。OAuth 用 `oauth` 字段：`{"clientId","clientSecret","tokenUrl","authorizationUrl","scopes"}`——无 `authorizationUrl` 用 client_credentials，有则走授权码 + PKCE(S256) 环回回调；token 存 `~/.1t/oauth/<server>.json`，过期自动刷新，401/403 强制刷新并重试一次。
- 日志：`~/.1t/logs/1t.log`，所有日志与错误/提示事件先经密钥脱敏。
- 全文检索：会话写入时维护 `~/.1t/projects/<hash>/_index.json` 倒排索引（ASCII 词 + CJK 单字/二元组），索引缺失时回退扫描。
- WebSearch 需要设置 `ONE_T_SEARCH_URL`（含 `{query}` 占位符）；未配置时工具明确报错。

## 命令行

```bash
1t [--resume <id>] [--provider p] [--model m] [--mode mode] [--cwd dir] [--plain]   # TUI / 线性 REPL
1t exec "<任务>" [--output-format text|json|stream-json] [--resume <id>] [--max-turns N] [--timeout 秒]
1t resume <id> --print ["补充任务"]
1t sessions list | search <q> | fork <id> | export <id> | rewind <id> <seq>
1t plugins list | install <dir> [--force] | remove <name>
1t update [--apply] [--update-url <url>]     # 读取更新清单（version/url/sha256/notes），校验 SHA-256 后替换自身
```

TUI 启动后会在后台检查 GitHub Releases 的最新 `manifest.json`：发现新版本时弹窗提示（取消 / 更新）；选择更新后显示下载进度条，下载并校验完成后启动下载的新程序，由新程序等待并结束旧进程、替换旧可执行文件并重新启动。可用环境变量 `ONE_T_NO_UPDATE_CHECK=1` 关闭启动检查，或用 `updateUrl` / `ONE_T_UPDATE_URL` 指向自定义清单。
1t acp                                       # Agent Client Protocol 服务端（JSON-RPC over stdio）
1t doctor
```

`exec` 退出码：`0` 成功，`1` 出错，`2` 需要审批（非交互下自动拒绝并继续），`3` 超时（`--timeout`），`64` 参数错误。非交互模式下遇到权限询问默认拒绝并把拒绝结果回传模型。

发布与构建：

```bash
dart compile exe bin/1t.dart -o build/1t.exe
dart compile exe tool/installer/installer.dart -o build/1t-setup.exe
dart run tool/package/make_icon.dart
dart run tool/package/release.dart --version 0.1.0 --out dist
# 生成：二进制副本 + .sha256 + manifest.json（供 1t update）+ homebrew/1t.rb + scoop/1t.json + winget/*.yaml
```

发布仓库：<https://github.com/1Titan/1t-code>（Releases 中提供 `1t-windows-x64.exe`、`1t-setup.exe`、`manifest.json` 与图标）。

## 已实现能力一览

| 能力域 | 状态 |
|---|---|
| Agent loop（流式、并行只读工具与并行 Task、串行写工具、取消、最大轮次、空响应处理、单层重试） | ✅ |
| 权限引擎（模式、allow/ask/deny 规则、工作区边界、符号链接逃逸、危险命令、并行询问队列） | ✅ |
| OS 沙箱 | ⚠️ macOS `sandbox-exec`、Linux `bwrap` 包装代码已接入（未在真机验证）；Windows 明确降级为"仅审批门控" |
| Provider：Anthropic Messages / OpenAI Responses / OpenAI 兼容 Chat / Mock，含图片输入 | ✅（本地 SSE 模拟服务器协议级测试，未连真实线上 API） |
| 内置工具：Read、Write、Edit、MultiEdit、Glob、Grep、Bash（含后台运行）、BashOutput、KillShell、WebFetch、WebSearch、TodoWrite、Task（含 worktree 隔离）、Skill、AskUserQuestion、NotebookEdit | ✅（Grep 为纯 Dart 实现，未调用 ripgrep） |
| 后台任务：`Bash(run_in_background)` + `BashOutput` + `KillShell`，事件进入 transcript | ✅ |
| 子代理：独立上下文、工具白名单、深度上限、同轮多 Task 并行（最多 4）、`isolation: "worktree"` 独立 git worktree | ✅ |
| 上下文：记忆文件、系统提示词、token 估算、微压缩、摘要压缩、`/compact`、用量与费用（支持 `pricing` 价目表） | ✅ |
| 会话：JSONL 事件溯源、resume、fork、快照回退（rewind）、倒排索引全文搜索 | ✅ |
| 扩展：MCP stdio + Streamable HTTP + OAuth（client_credentials / 授权码 + PKCE / refresh）、skills、自定义命令、子代理、输出风格、插件安装/移除、hooks（8 个生命周期点） | ✅ |
| TUI：行级 diff + 同步输出、CJK 宽字符、Markdown 渲染（标题/行内样式/代码块/列表/引用/表格）、工具 diff 视图（+/- 着色与折叠）、命令与文件补全浮层、权限模式徽标与 5 种模式、弹窗、输入编辑器（撤销/历史/粘贴）、可配置键位、主题切换、无颜色降级、图片协议内联（Kitty / iTerm2 / Sixel）、Windows 控制台 VT 输入/输出 | ✅（无真 TTY 自动化交互测试；组件、渲染与权限有单测，Windows 真终端交互需人工验收） |
| 线性 REPL：`--plain`（无光标控制） | ✅ |
| 自动化：headless exec（text/json/stream-json、超时）、ACP 服务端 | ✅ |
| 自更新与分发：清单拉取、SHA-256 校验、Windows 重命名替换、POSIX 直接替换；发布打包（二进制/.sha256/manifest/brew/scoop/winget）与安装脚本 | ✅（发布地址为占位；清单提交到包管理仓库需真实发布权限） |
| 日志脱敏与结构化日志 | ✅ |

## 架构

```
bin/1t.dart              入口：TUI / plain / exec / resume / sessions / plugins / update / acp / doctor
lib/src/
├─ core/                 领域模型、事件、错误、reducer、脱敏（redact）、日志（logger）、SHA-256
├─ engine/               agent loop：流式、重试、取消、权限挂起（按 id）、压缩、并行 Task、worktree、后台任务
├─ providers/            anthropic / openai_responses / openai_chat / mock / sse
├─ tools/                工具契约 + schema 校验 + 内置工具 + background（后台任务）
├─ permissions/          规则引擎、路径边界、危险命令检测
├─ sandbox/              三平台沙箱探测与包装
├─ context/              记忆文件、系统提示词、token 估算、压缩
├─ sessions/             JSONL 存储、快照、fork、rewind、search_index（倒排索引）、worktree
├─ mcp/                  MCP stdio + Streamable HTTP 客户端、OAuth（PKCE/refresh/token 存储）与工具适配
├─ extensions/           hooks、skills、命令、子代理定义、output_styles、plugins
├─ config/               分层 settings（含 pricing、updateUrl、MCP http 配置）
├─ tui/                  终端适配、宽度、屏幕缓冲、diff 渲染、键位（keybindings）、输入编辑器、图片协议（Kitty/iTerm2/Sixel + PNG 解码）、transcript、TUI App
├─ headless/             exec 输出格式、plain 线性 REPL
├─ acp/                  ACP 服务端
├─ update/               自更新、发布打包（release.dart）
└─ app/bootstrap.dart    依赖装配
tool/bench/               run.dart（8 个确定性任务）、perf.dart（性能）、soak.dart（内存浸泡，--minutes 480 可跑完整 8 小时）、compare.dart（与 Claude Code / Codex 的同任务集对比框架）
tool/package/             release.dart（生成发布产物与 brew/scoop/winget 清单）
scripts/                  install.sh / install.ps1
```

数据流：`命令 → Engine → 事件（落盘 JSONL + 广播）→ reducer（SessionState）/ TranscriptModel（TUI）`。核心与 TUI 解耦，headless、plain 与 ACP 复用同一引擎与事件流。

## 测试与基准

```bash
dart analyze                      # 0 issues
dart test                         # 204 个测试
dart run tool/bench/run.dart      # 8/8 通过（确定性 harness 基准）
dart run tool/bench/perf.dart     # 性能基准
dart run tool/bench/soak.dart --seconds 60           # 内存浸泡冒烟（完整 8 小时用 --minutes 480）
dart run tool/bench/compare.dart [--live]            # 竞品同任务集对比框架（--live 会消耗真实额度）
# 实测数据见 docs/BENCHMARKS.md
```

## 已知限制

- 未在真实终端里做过人工交互验收（本仓库测试环境无 TTY），TUI 仅通过组件测试和管道冒烟验证。
- 未连接真实 Anthropic / OpenAI 线上 API 验证，仅按公开协议格式做本地模拟测试。
- Windows 无 OS 沙箱；Bash 工具在 Windows 使用 `cmd.exe /c`；hooks 在 Windows 经 `runInShell` 拆分可执行文件与参数执行，复杂管道命令兼容性未完整验证。
- MCP 支持 stdio 与 Streamable HTTP（JSON/SSE 响应）与 OAuth（client_credentials / 授权码 + PKCE / refresh）；未实现动态客户端注册（DCR）。
- 首次配置向导与 `~/.1t/credentials.json` 的保存逻辑由单元测试覆盖；真实控制台双击流程需要在 Windows 资源管理器中人工确认一次。
- 竞品对比框架已就绪并跑通 1t-code 自检（3/3），但本机未安装 Claude Code / Codex，真实对比数据尚未产生；完整 8 小时浸泡未执行（只跑了 30s/60s，RSS 呈平台期）；macOS/Linux 未真机验证。
- 发布清单（brew/scoop/winget）已能生成，但指向占位仓库，未提交到对应包管理仓库，也未做代码签名。
- 详见 [docs/implementation-plan.md](docs/implementation-plan.md) 与 [docs/BENCHMARKS.md](docs/BENCHMARKS.md)。

## 开源协议

本项目采用 **1Titan Open Source License 1.0（1TOSL-1.0）**，允许免费使用、修改、再分发（包括商用），需保留版权与协议声明并注明来源 1Titan / 1t-code；完整条款见 [LICENSE](LICENSE)。
