# 项目审计报告

> 用途：记录一次项目自动审计的范围、证据、执行动作与指标基线，作为修复与复查依据。生成位置：`docs/audit-report.md`；延后项登记到 `docs/tech-debt.md`。
> 规范：关联规范：[审计规范](.claude/skills/modern-2026/audit/project-audit.md)、[audit 模块说明](.claude/skills/modern-2026/audit/README.md)、[质量规范](.claude/skills/modern-2026/quality/100k-quality-spec.md)、[技术债模板](.claude/skills/modern-2026/quality/templates/tech-debt.md)、[编码规范](.claude/skills/modern-2026/bigtech/coding-standards.md)、[部署规范](.claude/skills/modern-2026/deployment/standards.md)。
> 填写规则：每条发现均给出可复核证据（`文件:行号`、工具输出或可执行命令及退出码）。标记词：**必须** / **禁止** = 硬约束，**应当** = 默认执行。优先级：**P0** = 阻断，必须本轮处理；**P1** = 本轮修复；**P2** = 登记技术债。

- 日期：2026-12-28
- 范围：全量（排除依赖目录 `.dart_tool/`、构建产物 `build/`、生成代码、迁移文件；含 `lib/src/**` 18 个模块、`lib/one_t_code.dart`、`bin/`、`tool/`、`scripts/`、`test/` 结构与仓库根配置）
- 审计类型：首次全量
- 基线版本：main@78c958d
- 审计人：17 个审计分片 agent（audit-acp、audit-app、audit-config、audit-config-repo、audit-context、audit-core、audit-cross、audit-engine、audit-entry-tool、audit-extensions、audit-mcp、audit-orchestrator、audit-providers、audit-sessions、audit-tools、audit-tui-a、audit-tui-b）+ collate-audit

## 摘要（必须填写）

- P0 数量：5；位置：`lib/src/tools/file_tools.dart:176`、`lib/src/tui/app.dart:1`、`lib/src/tui/app.dart:1800`、`lib/src/tui/app.dart:794`、`lib/src/tui/app.dart:1417`
- P1 数量：72；位置：`lib/src/core/state.dart:120`、`lib/src/core/state.dart:60`、`lib/src/acp/acp_server.dart:22`、`lib/src/acp/acp_server.dart:51`、`lib/src/acp/acp_server.dart:153`、`lib/src/app/bootstrap.dart:52`、`lib/src/app/onboarding.dart:9`、`lib/src/headless/exec.dart:28`、`lib/src/headless/exec.dart:165`、`lib/src/headless/plain.dart:13`、`lib/src/config/settings.dart:1`、`lib/src/config/settings.dart:287`、`lib/src/core/events.dart:16`、`lib/src/engine/engine.dart:1`、`lib/src/engine/engine.dart:331`、`lib/src/engine/engine.dart:848`、`lib/src/engine/engine.dart:641`、`lib/src/engine/engine.dart:528`、`lib/src/engine/engine.dart:541`、`lib/src/i18n/i18n.dart:196`、`lib/src/i18n/i18n.dart:212`、`lib/src/engine/engine.dart:458`、`lib/src/engine/engine.dart:483`、`bin/1t.dart:567`、`bin/1t.dart:1`、`bin/1t.dart:276`、`bin/1t.dart:493`、`lib/src/extensions/commands.dart:56`、`lib/src/extensions/hooks.dart:48`、`lib/src/extensions/output_styles.dart:19`、`lib/src/mcp/client.dart:1`、`lib/src/mcp/client.dart:82`、`lib/src/mcp/client.dart:251`、`lib/src/mcp/oauth.dart:243`、`lib/src/orchestrator/orchestrator.dart:1`、`lib/src/orchestrator/orchestrator.dart:210`、`lib/src/orchestrator/orchestrator.dart:121`、`lib/src/permissions/permissions.dart:217`、`lib/src/permissions/permissions.dart:110`、`lib/src/orchestrator/prompts.dart:96`、`lib/src/providers/anthropic.dart:170`、`lib/src/providers/openai_chat.dart:117`、`lib/src/providers/openai_responses.dart:101`、`lib/src/providers/sse.dart:11`、`lib/src/providers/openai_chat.dart:148`、`lib/src/providers/anthropic.dart:199`、`lib/src/providers/http_support.dart:74`、`lib/src/providers/http_support.dart:38`、`lib/src/update/updater.dart:118`、`lib/src/sessions/search_index.dart:86`、`lib/src/tools/file_tools.dart:1`、`lib/src/tools/shell_tool.dart:45`、`lib/src/tools/precise_edit.dart:112`、`lib/src/tui/orchestrator_panel.dart:44`、`lib/src/tui/keys.dart:55`、`lib/src/tui/markdown.dart:8`、`lib/src/tui/sixel.dart:31`、`lib/src/tui/sixel.dart:147`、`lib/src/tui/modal.dart:44`、`lib/src/tui/diff.dart:15`、`lib/src/tui/diff.dart:110`、`lib/src/tui/modal.dart:150`、`lib/src/tui/thinking_overlay.dart:41`、`lib/src/tui/app.dart:356`、`lib/src/tui/app.dart:1294`、`lib/src/tui/app.dart:1360`、`lib/src/tui/app.dart:1007`、`lib/src/tui/transcript.dart:288`、`lib/src/tui/transcript.dart:569`、`lib/src/tui/transcript.dart:205`、`lib/src/tui/app.dart:267`、`lib/src/tui/app.dart:166`
- P2 数量：227；位置：见第 3 节 #1–#103 中优先级为 P2 的 95 项与第 4 节 #3–#203 中优先级为 P2 的 132 项（逐项位置见各节表格“文件 / 符号 / 依赖”或“位置”列），均已登记 `TD-001`–`TD-228`
- 补充（不计入上述代码审计计数，见第 2 节与 `docs/tech-debt.md` `TD-229`–`TD-236`）：仓库工程配置缺失 19 项中 P0 1 项（缺 `.github/workflows/ci.yml`）、P1 12 项（`.editorconfig`、`.gitignore` 不完整、`.env.example`、格式化未对齐、`analysis_options.yaml`、`Makefile`、`lefthook.yml`、ADR 目录、`CODEOWNERS`、`dependabot.yml`、`CHANGELOG.md` 等）、P2 8 项（已登记 TD）
- 本轮结论：存在阻断项，先处理 P0

## 1. 项目概览

- 语言 / 框架 / 运行时版本：Dart SDK 3.14.5 stable（来源：`pubspec.lock` 的 `sdks.dart: ">=3.13.0 <4.0.0"`、`pubspec.yaml` 声明 `environment.sdk: ^3.6.0`、本机 `dart --version` 实测 3.14.5）；包 `one_t_code` 0.3.0（来源：`pubspec.yaml:1-3`）；运行时依赖：无（`pubspec.yaml` 无 `dependencies` 段）；开发依赖：`test ^1.25.0`（来源：`pubspec.yaml`、`pubspec.lock` 解析 `test 1.34.0`）
- 入口：服务入口：无常驻服务，`1t acp` 子命令按需启动 `AcpServer`（`lib/src/acp/acp_server.dart:11`、`bin/1t.dart:189`）；路由：CLI 子命令分派 `bin/1t.dart:127-199` 与 ACP JSON-RPC 方法分派 `lib/src/acp/acp_server.dart:51-171`；CLI：`bin/1t.dart:127`（`main`）；公开导出：`lib/one_t_code.dart:1-76`（73 条 export）；定时任务：无；事件消费者：引擎事件流 `lib/src/engine/engine.dart:102`、hooks `lib/src/extensions/hooks.dart:48`、TUI `lib/src/tui/app.dart:714`、ACP 通知 `lib/src/acp/acp_server.dart:29`；动态加载目录：插件根 `~/.1t-code/plugins`（`lib/src/extensions/plugins.dart:30`）、skills（`lib/src/extensions/skills.dart:80-128,131`）、命令/代理目录（`lib/src/extensions/commands.dart:56-116`）、MCP 配置 `.1t-code/mcp.json`（`lib/src/config/mcp_config.dart`）
- 模块地图（依赖方向为“→ 被依赖”；18 个 `lib/src` 顶层分组全覆盖）：
  - `lib/src/core`（9 文件 1003 行）：模型/事件/状态 reducer/错误/哈希/脱敏/日志/版本 → 被全部模块依赖；唯一反向回边 `core/logger.dart → context`，见第 5 节
  - `lib/src/context`（3 文件 648 行）：路径约定、项目指令与记忆加载、系统提示词、上下文压缩 → `core`
  - `lib/src/config`（3 文件 662 行）：settings / credentials / mcp_config → `context`、`core`、`permissions`
  - `lib/src/permissions`（1 文件 305 行）：权限规则、路径解析、危险命令检测 → `core`
  - `lib/src/sandbox`（1 文件 117 行）：平台沙箱探测与包装 → `dart:io`
  - `lib/src/sessions`（3 文件 723 行）：会话存储、搜索索引、worktree → `context`、`core`
  - `lib/src/update`（2 文件 526 行）：发布产物与自更新 → `core`
  - `lib/src/providers`（9 文件 1496 行）：LLM provider 适配、模型目录与列举、SSE → `config`、`core`
  - `lib/src/tools`（9 文件 1740 行）：内置工具、工具注册表、后台任务、精确编辑 → `core`、`permissions`、`sandbox`
  - `lib/src/extensions`（6 文件 678 行）：自定义命令/代理、技能、hooks、插件、输出样式 → `context`、`config`、`core`
  - `lib/src/mcp`（2 文件 855 行）：MCP stdio/HTTP 客户端、OAuth、工具适配 → `config`、`context`、`core`、`providers`、`tools`
  - `lib/src/engine`（1 文件 1036 行）：主循环、工具执行、权限、压缩、子代理、记忆 → `config`、`context`、`core`、`extensions`、`permissions`、`sandbox`、`sessions`、`tools`
  - `lib/src/orchestrator`（2 文件 633 行）：多代理编排与提示词 → `engine`、`sessions`、`tools`、`permissions`、`context`、`core`
  - `lib/src/headless`（2 文件 339 行）：headless exec 与 plain REPL → `app`、`config`、`core`、`extensions`、`providers`
  - `lib/src/acp`（1 文件 173 行）：ACP JSON-RPC 服务端 → `app`、`core`
  - `lib/src/app`（2 文件 439 行）：bootstrap 装配与 onboarding 向导 → 多模块（组合根）
  - `lib/src/i18n`（1 文件 238 行）：中英文文案 → 仅 `dart:io`
  - `lib/src/tui`（19 文件 6022 行）：TUI 渲染、输入、弹窗、转录、编排面板、平台终端 → 顶层（仅 `bin/1t.dart` 使用）；依赖 `core`、`providers`、`sessions`、`update`、`orchestrator`、`extensions` 等
  - 另：`bin/1t.dart`（CLI 入口，569 行）、`tool/**`（8 个开发/发布脚本，1801 行）、`scripts/install.{sh,ps1}`（135 行）、`test/**`（24 个测试文件，265 个用例）
- 工具基线：
  - 格式化：Dart SDK 3.14.5 自带 `dart format --output=none --set-exit-if-changed lib bin tool test`（无独立配置，SDK 默认 80 列）
  - lint：Dart SDK 3.14.5 自带 `dart analyze`（无 `analysis_options.yaml`，仅默认 analyzer）
  - 类型检查/静态分析：`dart analyze`（Dart SDK 3.14.5）
  - 测试：`dart test`（Dart SDK 3.14.5 + `test 1.34.0`，来源 `pubspec.lock`）
  - 构建：`dart compile exe bin/1t.dart -o build/1t.exe`（Dart SDK 3.14.5）
  - 复杂度/重复/依赖分析：未安装专用工具（无 lizard/jscpd/dependency-cruiser 等）；审计以 `grep`/`awk`/`wc` 静态统计与人工核对替代，见各分片命令

## 2. 基线门禁结果

| 命令 | 结果 | 备注 |
| --- | --- | --- |
| 格式化检查 | 未配置（`dart format --output=none --set-exit-if-changed lib bin tool test` 退出码 1） | 未配置格式化门禁（无格式化配置，SDK 默认 80 列）；实测 113 个文件中 106 个未按默认格式化，格式化检查不可作为通过基线；按 `.claude/skills/modern-2026/quality/templates/.editorconfig` 与 CI 补齐 |
| lint | `analysis_options.yaml` 不存在，未执行 | 未配置 lint 规则集，仅有 analyzer 默认错误；按 `.claude/skills/modern-2026/quality/100k-quality-spec.md` Q6.1/Q6.2 补齐 `analysis_options.yaml`（可写内联 linter 规则，避免新增运行时依赖） |
| 类型检查 / 静态分析 | `dart analyze` 退出码 0 | 通过（`No issues found!`，Dart SDK 3.14.5；`dart analyze bin tool`、`dart analyze lib/src/providers` 等分片同样 0 告警） |
| 架构边界检查 | 无配置，未执行 | 未配置依赖方向/循环依赖检查工具；按 `.claude/skills/modern-2026/quality/100k-quality-spec.md` Q2.6 补齐（可用仓库内脚本或 analyzer 插件），并修复第 5 节违规 |
| 测试 / 覆盖率 | `dart test` 退出码 0 | 通过：基线 main@78c958d 为 265 个用例全部通过（24 个 `*_test.dart`；stderr 有 2 条无害配置警告：fixtures `unknownField`/`maxTokens` 被忽略）。覆盖率未配置（`dart test --coverage` 未纳入门禁，按 `quality/100k-quality-spec.md` Q4.1/Q4.2 补齐） |
| 依赖审计 | 无配置，未执行 | 未配置依赖审计命令；按 `.claude/skills/modern-2026/deployment/templates/ci.yml` 补齐（Dart 项目 `dart pub outdated`/`dart pub deps` 等） |
| 密钥扫描 | 无配置，未执行 | 未配置密钥扫描；按 `.claude/skills/modern-2026/deployment/templates/ci.yml` 补齐（如 gitleaks） |
| 构建 | `dart compile exe bin/1t.dart -o build/1t.exe` 退出码 0 | 通过，生成 `build/1t.exe`（2026-12-28 复跑确认） |
| 制品扫描 | 无配置，未执行 | 未配置制品扫描；按 `.claude/skills/modern-2026/deployment/templates/ci.yml` 补齐（SBOM/二进制扫描） |

缺失的配置（对照 audit-config-repo 分片；仓库根 `/` 均指项目根；逐项模板路径见分片）：

- 缺失 `.editorconfig`（按 `.claude/skills/modern-2026/quality/templates/.editorconfig` 生成，将模板中的最大行宽占位符替换为 80，删除 Python/Go 段）
- 缺失/不完整 `.gitignore`（现有 6 行，缺 `.env`/`.env.*`、IDE 临时文件、`coverage/`、`.1t-code/` 等；按 `.claude/skills/modern-2026/quality/templates/.gitignore` 补齐）
- 缺失 `.env.example`（按 `.claude/skills/modern-2026/quality/templates/.env.example` 生成，列出代码实际读取的 `ANTHROPIC_API_KEY`、`OPENAI_API_KEY`、`ONE_T_*`、`CLAUDE_BIN`/`CLAUDE_ARGS`、`CODEX_BIN`/`CODEX_ARGS` 等，删除模板示例段）
- 格式化未纳入门禁/未对齐（106/113 文件；按 `.claude/skills/modern-2026/quality/templates/.editorconfig` 对齐并接入 CI）
- 缺失 `analysis_options.yaml`（按 `.claude/skills/modern-2026/quality/100k-quality-spec.md` Q6.1/Q6.2 新建；模板目录无 Dart 专用文件）
- 缺失 `.github/workflows/ci.yml`（按 `.claude/skills/modern-2026/deployment/templates/ci.yml` 生成，11 项阻断门禁全部未进 CI，分片定级 P0，见第 7 节备注）
- 缺失 `Makefile` 等价任务入口（按 `.claude/skills/modern-2026/deployment/templates/Makefile` 生成）
- 缺失 `lefthook.yml`（按 `.claude/skills/modern-2026/quality/templates/lefthook.yml` 生成）
- 缺失 `docs/adr/` 目录（按 `.claude/skills/modern-2026/quality/templates/adr-template.md` 建立）
- 缺失 `.github/CODEOWNERS`（按 `.claude/skills/modern-2026/quality/templates/CODEOWNERS` 生成）
- 缺失 `.github/dependabot.yml`（按 `.claude/skills/modern-2026/platforms/templates/github/dependabot.yml` 生成，`package-ecosystem: pub`）
- 缺失 `CHANGELOG.md`（按 `quality/100k-quality-spec.md` Q10.5 补齐 0.2.0 → 0.3.0 条目）
- 缺失 `.github/pull_request_template.md`（按 `.claude/skills/modern-2026/platforms/templates/github/pull_request_template.md` 生成；`TD-230`）
- 缺失 `.github/ISSUE_TEMPLATE/*`（按 `.claude/skills/modern-2026/platforms/templates/github/ISSUE_TEMPLATE/` 复制；`TD-231`）
- 缺失 `SECURITY.md`（按 `.claude/skills/modern-2026/platforms/templates/github/SECURITY.md` 生成；`TD-232`）
- 工具链版本声明不完整/不一致（`pubspec.yaml` `sdk: ^3.6.0` 低于 `pubspec.lock` 实际 `>=3.13.0`；按 `quality/100k-quality-spec.md` Q6.5 补 `.tool-versions`/收紧约束；`TD-233`）
- 缺失架构边界/循环依赖检查配置（按 `quality/100k-quality-spec.md` Q2.6 补齐；`TD-234`）
- 缺失类型检查配置显式化（无 `strict-casts`/`strict-raw-types` 等显式配置；按 `quality/100k-quality-spec.md` Q6.1 固化；`TD-229`）
- `docs/architecture.html` 无引用（未在 README 链接，待确认是否归档；`TD-235`）
- `docs/tech-debt.md` 原缺失（本轮已按 `.claude/skills/modern-2026/quality/templates/tech-debt.md` 建立）；`AGENTS.md` 与 `README.md` 重复描述（`TD-236`）

## 3. 死代码清单

| # | 文件 / 符号 / 依赖 | 类型 | 置信度 | 证据 | 建议动作 | 优先级 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `lib/src/core/state.dart:237` `prettyJson` | 私有函数 | 可删 | `grep -rn --include='*.dart' "prettyJson" lib bin test tool` 仅命中定义行；不在桶导出 | 删除，调试 JSON 需求放调用方或 `tool/`；登记 TD-001 | P2 |
| 2 | `lib/src/core/redact.dart:44-47` `Redact.applyMap` | 私有函数 | 可删 | `grep -rn --include='*.dart' "applyMap" lib bin test tool` 仅命中定义行；日志走 `Redact.apply`（`logger.dart:15-19`） | 删除；登记 TD-002 | P2 |
| 3 | `lib/src/core/models.dart:178` `CancelToken.whenCancelled`（及 `_cancelled`，`:173,183`） | 字段 | 可删 | `grep -rn "whenCancelled" lib bin test tool` 仅定义行；全库用 `isCancelled` 与 `addListener` | 删除 getter 与 Completer；登记 TD-003 | P2 |
| 4 | `lib/src/core/errors.dart:43-47,49-53,67-71` `ToolError` / `PermissionDeniedError` / `SandboxUnavailableError` | 类型 | 待确认 | 逐类 `grep -rn "\b类名\b" lib bin test tool`（排除 core）均为 0；core 内也无引用；经 `one_t_code.dart` 导出 | 确认是否对外保留；否则删除三个子类；登记 TD-004 | P2 |
| 5 | `lib/src/acp/acp_server.dart:22-23` `AcpServer.sendError` | 导出 | 可删 | `grep -rn "sendError" lib bin test` 仅定义行；类内 92-96/158-162/165-169 手写同形错误 JSON | 让 3 处错误响应统一调用该方法，或删除方法 | P1 |
| 6 | `lib/src/acp/acp_server.dart:51` `_handle(...,{required notify})` | 字段 | 可删 | `grep -n "notify" lib/src/acp/acp_server.dart` 仅 37 行传参与 51 行声明，函数体未引用 | 删除 `notify` 参数及调用处；登记 TD-005 | P2 |
| 7 | `lib/src/acp/acp_server.dart:48` `run()` 返回 `error` 字段 | 字段 | 待确认 | `bin/1t.dart:190-191` 只读 `r.code`；唯一 return 为 `(code: 0, error: null)` | 简化为 `Future<int>` 或补注释；登记 TD-006 | P2 |
| 8 | `lib/src/acp/acp_server.dart:18` `IOSink get _sink => stdout` | 字段 | 待确认 | `grep -n "_sink" lib/src/acp/acp_server.dart` 仅 18、26 两处，无注入能力 | 内联 `stdout`，或改为构造注入；登记 TD-007 | P2 |
| 9 | `lib/src/app/bootstrap.dart:208-219` `currentGitBranch()` | 导出 | 待确认 | `grep -rn "currentGitBranch" . --include=*.dart --include=*.md` 仅定义行；经 `one_t_code.dart:5` 导出 | 无外部消费者则删除，否则加测试；登记 TD-008 | P2 |
| 10 | `lib/src/app/bootstrap.dart:57` `bootstrap()` 参数 `sessionId` | 字段 | 待确认 | 3 个调用点（`bin/1t.dart:328`、`tui/app.dart:117`、`acp_server.dart:13`）均未传；仅内部透传 `SessionStore.create` | 可删或标注仅库使用者可用；登记 TD-009 | P2 |
| 11 | `lib/src/app/bootstrap.dart:64` `bootstrap()` 参数 `worktreesRootOverride` | 字段 | 待确认 | `grep -rn "worktreesRootOverride" lib bin test` 仅定义与 `:175` 透传，无调用方 | 确认嵌入式用途，否则删除；登记 TD-010 | P2 |
| 12 | `lib/src/app/onboarding.dart:153` `provider == 'openai-compatible' ? 'openai-compatible' : provider` | 私有函数 | 可删 | 两分支恒等，`provider` 取值仅 anthropic/openai/openai-compatible（`:82-97`） | 改为 `'type': provider`；登记 TD-011 | P2 |
| 13 | `lib/src/headless/exec.dart:47-48` 重复设置 `permissionMode` | 字段 | 可删 | `bootstrap.dart:69` 以 `modeOverride ?? s.permissionMode` 恒覆盖 `exec.dart:48` 的 `copyWith` | 删除 `exec.dart:48` 仅保留 `modeOverride`；登记 TD-012 | P2 |
| 14 | `lib/src/i18n/i18n.dart:212-216` `mode.*.name` 5 个 key | 依赖 | 可删 | 字面 key 集合与 101 个定义 key 求差（`comm -23`），唯一动态模式键为 `.desc`（`app.dart:1219`）；`PermissionMode.displayName`（`events.dart:16-22`）硬编码中文覆盖该 5 key | 删除 5 条 key 或让 `displayName` 改走 `tr` | P1 |
| 15 | `lib/src/i18n/i18n.dart:196-199` `thinking.switched` | 依赖 | 可删 | `grep -rn "thinking.switched" lib test` 仅定义行；实际使用 `thinking.toast`（`app.dart:1249,1459`） | 删除 | P1 |
| 16 | `lib/src/config/credentials.dart:32,39` `CredentialStore.has` / `remove` | 导出 | 待确认 | `grep -rn "\.has(\|\.remove(" lib test bin tool` 中凭据相关仅 `test/onboarding_test.dart:33,37`；生产只用 `get`/`save`/`path` | 保留为公开库 API 并标注 `@visibleForTesting`；登记 TD-013 | P2 |
| 17 | `lib/src/config/settings.dart:157-167` `McpServerConfig.toJson` | 导出 | 待确认 | `grep -rn "toJson" lib bin test tool` 无 `McpServerConfig` 实例调用 | 保留对称 API 并补单测，或删除；登记 TD-014 | P2 |
| 18 | `lib/src/config/mcp_config.dart:18` `mcpServerConfigFromStandardJson` | 导出 | 待确认 | `grep -rn` 仅定义与 `:77` 自调用；测试只测 `parseStandardMcpConfig` | 改私有或补测试；登记 TD-015 | P2 |
| 19 | `lib/src/config/mcp_config.dart:7` `projectMcpDirName` | 导出 | 待确认 | 仅定义与 `:97` 自用；`projectMcpFileName` 被 `bootstrap.dart:115` 使用 | 私有化或保留，登记 TD-016 | P2 |
| 20 | `lib/src/config/settings.dart:342` maxTokens 注释称“静默忽略” | 字段 | 待确认 | `known` 集合（`:330-334`）不含 `maxTokens`，实际走 `:336-338` 打印警告，与注释矛盾 | 将 `maxTokens` 加入已知列表或修正注释；登记 TD-017 | P2 |
| 21 | `lib/src/context/context.dart:22` `dataHomeOverride` getter | 导出 | 待确认 | `grep -rn "dataHomeOverride\b" lib bin test tool`：其余命中均为命名参数，无读取该 getter | 删除 getter（测试改断言 `stateHome`）；登记 TD-018 | P2 |
| 22 | `lib/src/context/project_rules.dart:3,6` `ProjectRule.id` | 字段 | 待确认 | 仅声明与构造赋值，`:48-55`/`:58-68` 只读 `matchHints`/`text`，外部无引用 | 删除字段或补文档；登记 TD-019 | P2 |
| 23 | `lib/src/context/memory.dart:21,33` `TurnMemoryInput.sessionId` | 字段 | 待确认 | `grep -rn "sessionId" lib/src/context/` 仅声明/构造；`buildMemoryDraftPrompt` 不使用 | 无会话区分需求则删除；登记 TD-020 | P2 |
| 24 | `lib/src/context/context.dart:14,41` `homeDir` / `projectDataDirName` | 导出 | 待确认 | `grep -rn "homeDir\b\|projectDataDirName" lib bin tool` 仅声明与同文件使用，test 0 命中 | 改私有或从桶导出隐藏；登记 TD-021 | P2 |
| 25 | `lib/src/context/{context,memory,project_rules}.dart` 仅模块内使用的导出符号（`estimateMessageTokens`、`buildSummarizePrompt`、`CompactionResult`、`userMemoryFileName`、`userMemoryDir`、`defaultMaxMemoryChars`、`buildMemoryProofreadPrompt`、`MemoryUpdateOutcome`、`ProjectRule`、`kProjectRules`、`missingProjectRules`、`buildIncrementalRulesSection`） | 导出 | 待确认 | 逐符号执行 `grep -rn "\b符号\b" lib bin test tool` 并排除 `lib/src/context/` 路径后均 0 命中（仅 `projectInstructionFileNames`、`formatMemoryFiles` 各有外部引用）；内部均有真实调用 | 用 `show` 白名单收窄 `one_t_code.dart` 的 context 导出；登记 TD-022 | P2 |
| 26 | `lib/src/engine/engine.dart:73,97,99` `EngineOptions._initialRules` / `initialRules` | 字段 | 可删 | `grep -rn "initialRules" lib test tool bin` 仅 73/97/99 三行，无读取 | 删除字段、初始化项与 getter；登记 TD-023 | P2 |
| 27 | `lib/src/engine/engine.dart:142-143` `Engine.outputStyle` getter | 导出 | 可删 | `grep -rn "\.outputStyle\b\|engine\.outputStyle"` 无 `engine.outputStyle` 调用 | 删除 getter；登记 TD-024 | P2 |
| 28 | `lib/src/engine/engine.dart:153` `Engine.settings` getter | 导出 | 可删 | `grep -rn "engine\.settings" lib test tool bin` 无输出 | 删除 getter；登记 TD-025 | P2 |
| 29 | `lib/src/engine/engine.dart:117,134,728,964` `Engine.background` 公开字段 | 字段 | 待确认 | `grep -rn "\.background\b"` 仅 `ctx.background`（tools），无 `engine.background` | 可改名私有 `_background`；登记 TD-026 | P2 |
| 30 | `lib/src/engine/engine.dart:888,935` `counter = {'n': 0}` | 字段 | 可删 | `grep -n "counter"` 仅初始化与读取，无自增，恒为 1 | 删除，id 改 `'sub-${c.id}'`；登记 TD-027 | P2 |
| 31 | `lib/src/engine/engine.dart:483-486` `_maybeCompact` 中 `!force && est <= threshold && rawEst > threshold` 分支 | 私有函数 | 可删 | `:480` 已对 `!force && est <= threshold` 提前 return，该分支对 `!force` 永假、对 `force=true` 首个条件为假，永不执行 | 调整判断顺序恢复“微压缩提示”并补测试 | P1 |
| 32 | `lib/src/engine/engine.dart:500` `_state.messages.length <= 4` 恒假子条件 | 私有函数 | 可删 | 到达该行前必经 `:487-492` 的 `length <= 4` 早退，故 `<= 4` 恒假 | 简化为 `if (res.summary.trim().isEmpty) return;`；登记 TD-028 | P2 |
| 33 | `lib/src/engine/engine.dart:70-72,458` `onTurnComplete` 返回值 `String?` 被丢弃 | 字段 | 待确认 | 注释承诺“返回非空字符串时作为 info 事件展示”；`:458` 未接收返回值，`bootstrap.dart:177-184` 返回 `outcome.message` 无消费方 | 二选一：发出 info 事件或改回调为 `Future<void>` 并修注释；登记 TD-029 | P1 |
| 34 | `lib/src/engine/engine.dart:773-779` `_diffPayloadFor` 两个无效果 catch | 私有函数 | 可删 | `old` 初值即 null，两个 catch 仅写 `old = null` | 合并为单 catch；登记 TD-030 | P2 |
| 35 | `lib/src/engine/engine.dart:533,542` 取消路径 `_ModelResult` 字段 | 字段 | 待确认 | 调用方 `:378-382` 仅判断 `cancelled`，未读 `text/thinking/toolCalls`；`:380` 输出空用量与 `:377` 累加不一致 | 统一取消路径字段与用量语义并补测试；登记 TD-031 | P2 |
| 36 | `lib/src/engine/engine.dart:152` `isRunning` 中 `?? true` 不可达 | 字段 | 可删 | 左操作数已保证 `_currentCancel != null` | 改 `final c = _currentCancel; return c != null && !c.isCancelled;`；登记 TD-032 | P2 |
| 37 | `bin/1t.dart:567-569` `_pretty` 及 `:2` `import 'dart:convert'` | 私有函数 | 可删 | `grep -rn "_pretty\|JsonEncoder\|jsonEncode\|jsonDecode" bin/` 仅定义处与注释；`// ignore: unused_element` 压制告警 | 删除函数与 import | P1 |
| 38 | `bin/1t.dart:77` `valueFlags` 中 `'session-id'` | 字段 | 可删 | `args['...']` 20 处取值无 `session-id`；仅 77 行声明与 usage 占位文本 | 从集合移除或接线；登记 TD-033 | P2 |
| 39 | `bin/1t.dart:79` `switches` 中 `'allow-private-fetch'` | 字段 | 可删 | 仅声明行；lib 中 `Settings.allowPrivateFetch` 只从配置文件读取（`settings.dart:191,303,347`） | 删除或接到 `_loadSettings`；登记 TD-034 | P2 |
| 40 | `bin/1t.dart:2` `import 'dart:async'` | 依赖 | 待确认 | `grep -nE "Timer\|Completer\|StreamController\|unawaited\|TimeoutException\|StreamSubscription" bin/1t.dart` 无输出 | 删除后跑 `dart analyze` 验证；登记 TD-035 | P2 |
| 41 | `bin/1t.dart:22` `const version = appVersion` 公开顶层 | 导出 | 待确认 | `grep -rn "version" test/` 无导入 bin 取该常量；对比 `tool/installer/installer.dart:8` 为私有 `_version` | 改私有或直接用 `appVersion`；登记 TD-036 | P2 |
| 42 | `tool/package/make_icon.dart:211` `encodeIconPng(int, _Palette)` | 导出 | 待确认 | 参数类型 `_Palette` 文件私有，外部无法构造实参；仅 `_buildSet` 调用 | 改私有 `_encodeIconPng`；登记 TD-037 | P2 |
| 43 | `tool/bench/compare.dart`、`tool/bench/run.dart` 内部符号公开命名 | 导出 | 待确认 | `compare.dart` 的 `CompareTask/HarnessRun/prepareTaskDir/verifyTask/run1t/findClaudeBin/findCodexBin/runClaude/runCodex`、`run.dart` 的 `BenchTask/BenchResult/runTask/tasks` 均仅脚本内部使用 | 统一私有化缩小公开面；登记 TD-038 | P2 |
| 44 | `bin/1t.dart:192-193` `default:` 不可达 | 私有函数 | 可删 | `commands` 9 项 + `tui` 共 10 个值均被 switch 覆盖 | 删除或保留并注明防御性；登记 TD-039 | P2 |
| 45 | `lib/src/extensions/plugins.dart:15-16,25-26,86-87` `PluginInfo.hasHooks` / `hasMcp` | 字段 | 待确认 | `grep -rn "hasHooks\|hasMcp" lib bin test tool` 仅定义/赋值；`bin/1t.dart:459-463`、`tui/app.dart:1638` 打印插件未使用 | 在插件列表展示或删除字段；登记 TD-040 | P2 |
| 46 | `lib/src/extensions/hooks.dart:24` `HookEvents.notification` | 字段 | 待确认 | `grep -rn "HookEvents\.notification" lib bin test tool` 无输出；其余 7 个事件均在 engine/test 使用 | 删除或补齐触发点；登记 TD-041 | P2 |
| 47 | `lib/src/extensions/commands.dart:6-16` `CustomCommand.name/description/source` | 字段 | 待确认 | 调用点只访问 `custom.expand(args)`（`app.dart:1378`、`features_test.dart:385`），`description`/`source` 无读取方；`name` 由 key 替代（`CommandRegistry.commandNames`） | 删除未读字段或用于 `/help` 展示；登记 TD-042 | P2 |
| 48 | `lib/src/extensions/commands.dart:35,42,100` `AgentDef.source` | 字段 | 待确认 | `engine.dart:853-891` 只用 `tools/model/systemPrompt/name`，`app.dart:1530` 只用 `description`；`source` 无读取方 | 删除或用于 `/agents` 展示；登记 TD-043 | P2 |
| 49 | `lib/src/extensions/hooks.dart:33` `_hooksFor` | 私有函数 | 可删 | `grep -n "_hooksFor"` 仅 33 定义与 36 调用，单行转发 `settings.hooksFor` | 删除，直接调用 `settings.hooksFor`；登记 TD-044 | P2 |
| 50 | `lib/src/extensions/commands.dart:128-132` 重复空 catch、`output_styles.dart:30-31` 冗余大小写分支 | 私有函数 | 可删 | 两 catch 体相同且注释重复；`:31` 在 `:30` 已 `toLowerCase().endsWith('.md')` 后仍传 `caseSensitive: false` | 合并 catch、简化正则；登记 TD-045 | P2 |
| 51 | `lib/src/mcp/client.dart:418,428` `McpManager.clientFactory` | 字段 | 待确认 | `grep -rn "clientFactory" . --include=*.dart` 仅 418/428，无任何赋值；经桶导出属公开 API | 确认无外部使用后删除或补注入测试；登记 TD-046 | P2 |
| 52 | `lib/src/permissions/permissions.dart:164,172` `PermissionEngine.extraDangerCheck` | 字段 | 可删 | `grep -rn "extraDangerCheck\|extraDanger"` 仅声明与构造赋值，`_evaluateCore` 未使用 | 删除字段与参数；登记 TD-047 | P2 |
| 53 | `lib/src/permissions/permissions.dart:16-17` `PermissionDecision.isAllowed` / `isDenied` | 导出 | 待确认 | `grep -rn "isAllowed\|isDenied" lib bin test tool` 仅声明本身；engine 直接比较 `decision.kind` | 删除或统一改用 getter；登记 TD-048 | P2 |
| 54 | `lib/src/orchestrator/orchestrator.dart:74,384-387` `_disposers` | 字段 | 可删 | `grep -rn "_disposers" lib` 仅初始化为空与 dispose 遍历，无 `add` 写入点 | 删除字段与循环；登记 TD-049 | P2 |
| 55 | `lib/src/permissions/permissions.dart:163,175` `resolve` 注入参数 | 字段 | 待确认 | `grep -rn "resolve:" lib bin test tool` 无命中，所有构造调用均未传 | 无注入计划则删除；登记 TD-050 | P2 |
| 56 | `lib/src/orchestrator/orchestrator.dart:66,80` `_providerFactory` | 字段 | 待确认 | 仅 `test/orchestrator_test.dart:178,241,286,320` 使用，生产 `tui/app.dart:303` 未传 | 保留并注明仅测试使用；登记 TD-051 | P2 |
| 57 | `lib/src/permissions/permissions.dart:45-51` `PermissionRule.fromJson` | 导出 | 待确认 | 仅 `test/permissions_test.dart:132` 引用；`settings.dart:370` 用 `PermissionRule.parse` | 保留公开 API 或降级；登记 TD-052 | P2 |
| 58 | `lib/src/permissions/permissions.dart:71` `globToRegExp({caseSensitive})` | 字段 | 待确认 | `grep -rn "globToRegExp"` 仅默认调用，无 `caseSensitive: false` | 保留并注明对外选项；登记 TD-053 | P2 |
| 59 | `lib/src/orchestrator/orchestrator.dart:369` `cancelAll` | 导出 | 待确认 | 仅定义与 `:378` `dispose` 内部调用 | 改私有或保留对外取消接口；登记 TD-054 | P2 |
| 60 | `lib/src/providers/http_support.dart:9-13` `HttpResponseHandle` | 类型 | 可删 | `grep -rn "\bHttpResponseHandle\b" lib test bin tool` 仅定义与构造器；实际返回 record（`:16,37`），未导出 | 删除类；登记 TD-055 | P2 |
| 61 | `lib/src/providers/model_catalog.dart:135` `modelCatalogSize` | 导出 | 待确认 | `grep -rn "\bmodelCatalogSize\b"` 仅定义；经 `one_t_code.dart:39` 导出 | 删除或补测试断言；登记 TD-056 | P2 |
| 62 | `lib/src/providers/anthropic.dart:160-164` 空 `if (caps.supportsPromptCaching) {}` | 私有函数 | 可删 | 分支体为空，map 等价于 `req.tools.map((t) => t.toAnthropic()).toList()` | 删除空 if 与包装闭包；登记 TD-057 | P2 |
| 63 | `lib/src/providers/anthropic.dart:105-119` `if (prev is String)` 永假分支 | 私有函数 | 可删 | 同函数仅写入 `List<Map<String,dynamic>>`（`:80,118`），`prev is String` 永假，注释与实现不符 | 删除该分支；登记 TD-058 | P2 |
| 64 | `lib/src/sessions/store.dart:132` `legacyProjectsRoot` | 导出 | 可删 | `grep -rn "legacyProjectsRoot" .` 仅定义行，无迁移提示调用 | 删除或补齐调用；登记 TD-059 | P2 |
| 65 | `lib/src/sessions/store.dart:119` `snapshotsDir` | 导出 | 可删 | 全仓仅定义行；快照以内联 base64 存储（`:348,366`） | 删除 getter；登记 TD-060 | P2 |
| 66 | `lib/src/sessions/search_index.dart:52` `sessionCount` | 导出 | 可删 | `grep -rn "sessionCount"` 仅定义行 | 删除；登记 TD-061 | P2 |
| 67 | `lib/src/sessions/store.dart:355` `restoreCheckpoint` | 导出 | 待确认 | 仅定义与 `:377` 同类内部调用；test/tool/bin 0 引用，经桶导出 | 降私有或确认公共 API；登记 TD-062 | P2 |
| 68 | `lib/src/sessions/store.dart:475` `searchableEventText` | 导出 | 待确认 | 仅 `store.dart:327,403,475,527` 同文件使用 | 降私有或补测试；登记 TD-063 | P2 |
| 69 | `lib/src/update/release.dart:43,96,123` `buildHomebrewFormula` / `buildScoopManifest` / `buildWingetManifests` | 导出 | 待确认 | 仅 `release.dart` 定义与 `:228,233,238` 内部调用；`test/release_test.dart` 只调 `buildRelease` | 保留并补单测，或降私有；登记 TD-064 | P2 |
| 70 | `lib/src/sessions/store.dart:31` `SessionMeta.copyWith` 的 `model` 参数 | 字段 | 待确认 | `grep -rn "\.copyWith(" lib/src/sessions/store.dart` 仅 `:291,:384` 且未传 `model` | 移除参数或补使用场景；登记 TD-065 | P2 |
| 71 | `lib/src/sessions/search_index.dart:72` `return acc ?? {};` | 私有函数 | 可删 | `tokens.isEmpty` 已在 `:65` 返回，循环至少执行一次，`acc` 恒非空 | 改为 `return acc!;`；登记 TD-066 | P2 |
| 72 | `lib/src/sessions/store.dart:529` `metaById[meta.sessionId] ?? meta` 的 `?? meta` | 私有函数 | 可删 | `ordered` 来自 `metas` 子集，左值恒存在 | 删除 `metaById` 回退；登记 TD-067 | P2 |
| 73 | `lib/src/sessions/worktree.dart:41-47` 三个同体 catch | 私有函数 | 可删 | `on ProcessException` / `FileSystemException` / `Object` 分支均 `return null` | 合并为单个 `on Object`；登记 TD-068 | P2 |
| 74 | `lib/src/tools/shell_tool.dart:83,134` `errBuf` | 字段 | 可删 | `grep -n "errBuf"` 仅声明与 `toString()`，全文无 `.write`，恒为空串 | 删除声明与拼接；登记 TD-069 | P2 |
| 75 | `lib/src/tools/precise_edit.dart:74-85` `PreciseEditResult.isError` | 字段 | 待确认 | 唯一调用方 `:233-235` 只用 `ok/content/metadata`；全仓 `\.isError` 命中均为 `ToolResult.isError` | 删除字段或收窄接口；登记 TD-070 | P2 |
| 76 | `lib/src/tools/precise_edit.dart:109` `PreciseEditEngine.invalidate` | 导出 | 待确认 | `grep -rn "invalidate(" lib test` 无 `PreciseEditEngine` 调用（命中为 `tui/screen.dart:130`） | 接入写工具缓存失效或删除；登记 TD-071 | P2 |
| 77 | `lib/src/tools/builtin.dart:10` `buildBuiltinRegistry(preciseEditEngine:)` 参数 | 字段 | 待确认 | `grep -rn "preciseEditEngine"` 仅定义与 precise_edit 自身；生产调用 `bootstrap.dart:106-109` 未传 | 删除参数或由 bootstrap 注入共享引擎；登记 TD-072 | P2 |
| 78 | `lib/src/tools/shell_tool.dart:14,16,39,41` `shellOverride` | 字段 | 可删 | `grep -rn "shellOverride" lib bin test tool` 仅同文件；未从桶导出，注册处无参 `BashTool()`（`builtin.dart:21`） | 删除字段/参数与分支；登记 TD-073 | P2 |
| 79 | `lib/src/tools/background.dart:53` `BackgroundManager.list()` | 导出 | 可删 | 在 `lib test` 中 `grep -rnF ".list()"` 后过滤 background 无结果（其余 `.list()` 均为 `Directory.list()`） | 删除；登记 TD-074 | P2 |
| 80 | `lib/src/tools/misc_tools.dart:86-88` `TaskTool` 深度上限分支 | 私有函数 | 待确认 | 主上下文 `engine.dart:711` 恒 `depth: 0`；子代理 `:952-961` 设 `runSubagent: null` 先于 `:85` 返回，`:86-88` 不可达 | 透传真实 depth 或删除分支；登记 TD-075 | P2 |
| 81 | `lib/src/tools/shell_tool.dart:101-107` stderr 部分截断未置 `truncatedErr` | 私有函数 | 可删 | errBytes 未满但单块超 `remain` 时只写入 sublist 未置位；仅满缓冲置位，与 stdout 分支不对称 | 复用限长读取助手统一 `(bytes, truncated)`；登记 TD-076 | P2 |
| 82 | `lib/src/tui/input_editor.dart:16` `InputEditor.undoDepth` | 导出 | 可删 | `grep -rn "undoDepth" lib bin test tool` 仅定义行 | 删除 getter；登记 TD-077 | P2 |
| 83 | `lib/src/tui/screen.dart:9` `Ansi.inverse` | 字段 | 可删 | `grep -rn "inverse" lib bin test tool` 仅定义行 | 删除；登记 TD-078 | P2 |
| 84 | `lib/src/tui/screen.dart:62` `Theme.warn` | 导出 | 可删 | `grep -rn "\.warn(" lib bin test tool` 无 tui/测试调用 | 删除或补单测；登记 TD-079 | P2 |
| 85 | `lib/src/tui/screen.dart:98-106` `Screen.renderFull` | 导出 | 可删 | `grep -rn "renderFull"` 仅定义行；app 使用 `FrameRenderer.render/invalidate` | 删除或委托 FrameRenderer；登记 TD-080 | P2 |
| 86 | `lib/src/tui/terminal.dart:40` `Terminal.colorSupported` | 导出 | 可删 | `grep -rn "colorSupported"` 仅内部字段 `_colorSupported` 的引用，getter 无外部调用 | 删除 getter；登记 TD-081 | P2 |
| 87 | `lib/src/tui/sixel.dart:12-16` `RgbaImage.pixelAt` | 导出 | 可删 | `grep -rn "pixelAt"` 仅定义行 | 删除；登记 TD-082 | P2 |
| 88 | `lib/src/tui/sixel.dart:147` `encodeSixel({maxColors})` | 字段 | 可删 | 函数体无 `maxColors` 引用，全局仅签名处 1 次；注释称“最多 216 色” | 删除参数或实现截断；登记 TD-083 | P2 |
| 89 | `lib/src/tui/image_protocol.dart:20` `xterm-kitty` 分支 | 私有函数 | 可删 | `:14` 已判 `TERM.contains('kitty')`，该分支不可达 | 删除第 20 行；登记 TD-084 | P2 |
| 90 | `lib/src/tui/image_protocol.dart:38-54` `loadImageAttachment` | 导出 | 待确认 | 仅定义与 `test/features_test.dart:316,319,321`；生产 `app.dart:1560-1590` 自行实现同一逻辑 | 生产复用或降为测试专用；登记 TD-085 | P2 |
| 91 | `lib/src/tui/splash.dart:156-158` 空 `if (fade < 1.0)` 块 | 私有函数 | 可删 | 块内仅注释无语句 | 删除空 if；登记 TD-086 | P2 |
| 92 | `lib/src/tui/diff.dart:157` 同分支三元 | 私有函数 | 可删 | 两分支字符串完全相同 | 合并为单表达式；登记 TD-087 | P2 |
| 93 | `lib/src/tui/modal.dart:106` `${k == 0 ? '' : ''}` | 私有函数 | 可删 | 两分支均为空串 | 删除插值；登记 TD-088 | P2 |
| 94 | `lib/src/tui/width.dart:78` `len == 2 && cp >= 0x20000 ? 2 : runeWidth(cp)` | 导出 | 待确认 | `_isWide`（`:34-35`）已覆盖 `0x20000-0x3FFFD`，`runeWidth(cp)` 返回 2，仅 `cp > 0x3FFFD` 不同 | 改为直接 `runeWidth(cp)`；登记 TD-089 | P2 |
| 95 | `lib/src/tui/app.dart:147,1881` `_mcpStatus` | 字段 | 可删 | `grep -rn "_mcpStatus\|mcpStatus" lib test` 仅声明与条件拼接，从未赋值，条件恒假 | 删除字段与 1881 分支或接入真实状态源；登记 TD-090 | P2 |
| 96 | `lib/src/tui/app.dart:1552-1554` `case '/exit'` | 私有函数 | 可删 | `builtinCommands`（`:89-113`）无 `/exit` 键，`_submit` 只对已知命令调用 `_handleBuiltin`（`:1372`），该 case 不可达 | 注册 `/exit` 或删除 case；登记 TD-091 | P2 |
| 97 | `lib/src/tui/app.dart:1555-1556` `default:` 不可达分支 | 私有函数 | 不可删 | 23 个内置命令均有 case；属防御性分支 | 保留并注释不可达原因 | 无 |
| 98 | `lib/src/tui/transcript.dart:165` `partialToolSummary` | 导出 | 待确认 | 仅定义与 `:360` 内部调用，库外 0 引用 | 降为私有 `_partialToolSummary`；登记 TD-092 | P2 |
| 99 | `lib/src/tui/transcript.dart:98,114` `extractPartialJsonStrings` / `extractPartialJsonString` | 导出 | 不可删 | 定义 + `:691-700` 内部使用 + `test/subsystems_test.dart:555` 直接测试 | 保留（可加 `@visibleForTesting`） | 无 |
| 100 | `lib/src/extensions/skill_commands.dart` 整文件外部无引用（`SkillCommand` 等） | 导出 | 待确认 | `grep -rnw "SkillCommand" bin test tool` 无命中；仅 `extensions/commands.dart` 内部引用 | 改为不导出或保留；登记 TD-093 | P2 |
| 101 | `lib/src/tui/win_console.dart` `enableWindowsVtConsole` / `restoreWindowsConsole` 外部无引用 | 导出 | 待确认 | `grep -rnw "enableWindowsVtConsole\|restoreWindowsConsole" bin test tool` 无命中；仅 `tui/terminal.dart` 内部引用 | 同上；登记 TD-094 | P2 |
| 102 | 全库 95 个导出符号在 `bin/ test/ tool/` 0 次命中（典型：`file_tools.dart` 的 7 个工具类、`precise_edit.dart` 的 `LineIndex`/`PreciseEditResult`/`PreciseEditTool`、`comment_lint.dart` 的 4 符号、三个 provider 类、`tui/modal.dart` 5 个绘制函数） | 导出 | 待确认 | `grep -rnw "符号名" bin test tool` 逐符号匹配，脚本输出 `TOTAL UNUSED OUTSIDE lib/: 95`；多数经 `buildBuiltinRegistry()`/`Engine` 间接测试使用 | 不建议据此删除；需收紧时用 `show` 分批收窄导出；登记 TD-095 | P2 |
| 103 | `lib/src/providers/http_support.dart`、`lib/src/tools/misc_tools.dart`、`lib/src/tools/shell_tool.dart` 未从 `lib/one_t_code.dart` 导出 | 导出 | 待确认 | `lib/one_t_code.dart` 73 条 export 覆盖 73/76 个源文件，以上 3 文件不在其中；含 `BashTool`、`TodoWriteTool`、`postJsonForStream` 等公开符号，与 AGENTS“新增公共符号必须同步导出”存在张力 | 确认是否有意收敛；登记 TD-096 | P2 |

- 未核查项：未安装专用死代码/调用图工具（Dart 无内置未使用导出分析），本清单基于全仓 `grep -rn`、`grep -rnw`、`awk` 静态引用与桶导出对照；仓库外消费者对公开 API 的使用无法核查，相关项均标“待确认”；未运行 `dart analyze` 的 IDE 级未使用符号诊断之外的检查（`dart analyze` 本身 0 告警）。

## 4. 复杂代码清单

档位说明：项目为小型档位（`lib+bin+tool` 约 17,974 有效行 < 20,000；来源 `grep`/`wc` 统计，见第 8 节）；小型档位上限：单文件有效代码行 ≤400、单函数长度 ≤50 行、参数 ≤4、圈复杂度 ≤10、认知复杂度 ≤15、嵌套深度 ≤3、文件内导入数 ≤30、单模块规模 ≤20,000 行、单文件导出符号 ≤15。实测来源为 `wc -l`/`grep -cvE`/`awk` 花括号深度统计与人工分支计数（未安装 lizard 等工具）。

| # | 位置 | 指标 | 当前档位 | 实测数值 | 模式 | 重构建议 | 优先级 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | `lib/src/core/state.dart:120-222` `reduceEvent` | 函数长度 / 圈复杂度 / 认知复杂度 / 嵌套深度 | 小型（≤50 行 / ≤10 / ≤15 / ≤3） | 103 行；16 个 case；圈复杂度 ≥17；认知约 20+；嵌套约 4 | 过度泛化 | 按事件域拆纯函数，末尾统一补 `lastSeq`；验收 `dart test test/core_test.dart` | P1 |
| 2 | `lib/src/core/state.dart:60-116` `copyWith` / `copyWithSession` | 参数个数 / 重复实现 | 小型（≤4 参） | `copyWith` 16 个命名参数；`copyWithSession` 19 行整段重复 | 重复实现 | 把 `sessionId/cwd/providerName` 并入 `copyWith` 并删除 `copyWithSession`；验收 `dart test test/core_test.dart` | P1 |
| 3 | `lib/src/core/logger.dart:21-22` 不可达 null 检查 | 嵌套深度（死分支） | 小型（嵌套 ≤3） | `filePath` 构造器恒非空，`return` 不可达 | 死分支 | 类型改 `final String filePath` 并删局部判断；验收 `dart analyze` | P2 |
| 4 | `lib/src/core/logger.dart:15-19` `log()` 二次脱敏 | 圈复杂度（重复逻辑） | 小型（≤10） | 同一字符串被 5 组正则扫描两次 | 绕路逻辑 | 拼接后只调用一次 `Redact.apply(line)`；验收 `dart test test/features_test.dart` | P2 |
| 5 | `lib/src/core/sha256.dart:4-72` `sha256Hex` | 函数长度 | 小型（≤50 行） | 69 行，圈复杂度约 3 | 多余抽象（长度超标） | 抽 `_compressChunk` 降低主函数至约 25 行；验收 `dart test test/features_test.dart` | P2 |
| 6 | `lib/src/core/models.dart:6-338` | 单文件导出符号 | 小型（≤15） | 顶层公开符号 25 | 过度泛化 | 按 content/tool_spec/provider 拆 3 文件，`models.dart` 作 barrel；验收 `dart analyze` | P2 |
| 7 | `lib/src/core/models.dart:247-256,136-141,277-285` | 参数个数 | 小型（≤4 参） | `ProviderCapabilities` 8 参、`ModelRequest` 7 参、`ThinkingLevel` 5 位置参 | 过度泛化 | `ThinkingLevel` 改命名参数，大配置类分组；验收 `dart analyze` | P2 |
| 8 | `lib/src/core/state.dart:175-177`、`lib/src/context/context.dart:390`、`lib/src/tui/transcript.dart:214` | 重复实现 | 小型（重复代码块 ≤0） | 压缩摘要前缀字面量 3 处 | 重复实现 | 提常量 `compactionSummaryPrefix`/工厂方法三处共用；验收 `dart test test/core_test.dart test/context_test.dart` | P2 |
| 9 | `lib/src/core/redact.dart:31-41` `Redact.apply` | 圈复杂度 | 小型（≤10） | 自定义 `$1` 替换解析分支 | 绕路逻辑 | 用 `replaceAllMapped` 直接展开捕获组或分模式显式处理；验收 `dart test test/features_test.dart` | P2 |
| 10 | `lib/src/core/errors.dart:85-89` `asHarnessError` | 圈复杂度 | 小型（≤10） | 1 个 `is` 判断，注释称不吞未知错误但整体包装为 `PlatformError` | 命名背离 | 区分 `Error` 与 `Exception` 或修正注释；验收 `dart analyze` | P2 |
| 11 | `lib/src/acp/acp_server.dart:51-171` `AcpServer._handle` | 函数长度 / 圈复杂度 / 嵌套深度 | 小型（≤50 行 / ≤10 / ≤3） | 121 行；圈复杂度约 16；嵌套约 6 层；2 参（含死参 `notify`） | 多余抽象 | 按方法拆 `_handleInitialize/_handleSessionNew/_handleSessionPrompt/_handleCancel`；验收 `dart test test/acp_test.dart` | P1 |
| 12 | `lib/src/acp/acp_server.dart:109-150` `session/update` 与错误响应外壳 | 重复实现 | 小型（重复代码块 ≤0） | 4 处同形 `session/update` JSON 外壳；3 处同形 error JSON | 重复实现 | 抽 `_notifyUpdate` 与 `sendError` 统一外壳；验收 `dart test test/acp_test.dart` | P2 |
| 13 | `lib/src/acp/acp_server.dart:153-155` `Future.delayed(20ms)` | 隐式状态 | 小型（≤10） | 固定 20ms 等待流式事件排空，无确定性屏障 | 绕路逻辑 | 改用引擎完成事件/事件队列 flush 后取消订阅；验收 `dart test test/acp_test.dart` | P1 |
| 14 | `lib/src/acp/acp_server.dart:29` async `listen` 未串行化 | 隐式状态 | 小型（≤10） | 多条请求可并发进入 `_handle`，`_sessions` 无保护 | 隐式状态 | 改 `await for` 或 Future 链串行处理；验收 `dart test test/acp_test.dart` | P2 |
| 15 | `lib/src/acp/acp_server.dart:55-61` `id == null` 静默丢弃 | 圈复杂度 | 小型（≤10） | 非 cancel 无 id 请求直接 return 无日志 | 隐式状态 | 保留 JSON-RPC 忽略语义并加注释/日志；验收 `dart analyze` | P2 |
| 16 | `lib/src/sandbox/sandbox.dart:39-115` `Sandbox.detect` | 函数长度 / 嵌套深度 | 小型（≤50 行 / ≤3） | 77 行；嵌套约 5 层；圈复杂度约 9 | 过度泛化 | 拆 `_detectMacOs/_detectLinux/_degraded`；验收 `dart test test/context_test.dart` | P2 |
| 17 | `lib/src/sandbox/sandbox.dart:57-63,91-114` 降级构造 | 重复实现 | 小型（重复代码块 ≤0） | 4 段同构 `SandboxInfo` 降级构造 | 重复实现 | 抽 `SandboxInfo._degraded(platform, reason)`；验收 `dart analyze` | P2 |
| 18 | `lib/src/sandbox/sandbox.dart:30-33` `_onPath` catch | 重复实现 | 小型（重复代码块 ≤0） | 两个 catch 分支体相同 | 重复实现 | 合并为 `on Object`；验收 `dart analyze` | P2 |
| 19 | `lib/src/sandbox/sandbox.dart:48` macOS profile 转义 | 隐式状态 | 小型（嵌套 ≤3） | 仅转义 `"` 未转义 `\` | 隐式状态 | 同时转义 `\`（先 `\` 后 `"`）；验收 `dart test test/context_test.dart` | P2 |
| 20 | `lib/src/app/bootstrap.dart:52-206` `bootstrap()` | 函数长度 / 参数个数 | 小型（≤50 行 / ≤4 参） | 155 行；12 个命名参数；嵌套 2 | 过度泛化 | 拆 `_resolveSettings/_buildProvider/_setupMcp/_buildEngine`，参数收进 `BootstrapOptions`；验收 `dart test` | P1 |
| 21 | `lib/src/app/bootstrap.dart:145-158` `completeForMemory` 闭包 | 嵌套深度 | 小型（≤3） | 14 行局部闭包捕获 `provider`/`engine` | 隐式状态 | 提为顶层私有函数显式传参；验收 `dart test test/subsystems_test.dart` | P2 |
| 22 | `lib/src/app/bootstrap.dart:61` `loadMcp` 布尔透传 | 圈复杂度 | 小型（≤10） | 三层透传，仅控制 `:118` 一个分支 | 布尔开关 | 收进 `Settings` 或 `BootstrapOptions`；验收 `dart analyze` | P2 |
| 23 | `lib/src/app/onboarding.dart:9-175` `runSetupWizard()` | 函数长度 / 参数个数 | 小型（≤50 行 / ≤4 参） | 167 行；5 个参数；6 个局部函数 | 多余抽象 | 抽 `_AnsiStyle`/`_BoxWriter` 与三步询问函数，参数收为 `SetupWizardOptions`；验收 `dart test test/onboarding_test.dart` | P1 |
| 24 | `lib/src/app/onboarding.dart:118-119,152-157` 别名与重复表达式 | 重复实现 | 小型（重复代码块 ≤0） | 无实义别名；`dataHomeOverride` 构造在 `:79` 与 `:174` 重复 | 绕路逻辑 | 内联别名并抽 `_reloadSettings`；验收 `dart test test/onboarding_test.dart` | P2 |
| 25 | `lib/src/app/onboarding.dart:177-218` `_runeWidth`/`_displayWidth`/`_wrapPlain` | 重复实现 | 小型（重复代码块 ≤0） | 与 `lib/src/tui/width.dart` 的 `runeWidth`/`displayWidth`/`wrapToWidth` 功能重复 | 重复实现 | 宽度纯函数下沉到 `core/` 或复用 `tui/width.dart`；验收 `dart test test/onboarding_test.dart` | P2 |
| 26 | `lib/src/headless/exec.dart:28-175` `runHeadless()` | 函数长度 / 参数个数 | 小型（≤50 行 / ≤4 参） | 148 行；14 个参数；嵌套 3 | 过度泛化 | 定义 `enum HeadlessOutputFormat` 并校验；注入项收进 `HeadlessIo`；拆步骤函数；验收 `dart test test/headless_test.dart` | P1 |
| 27 | `lib/src/headless/exec.dart:71-78,83-88` 事件补发与监听分发 | 重复实现 | 小型（重复代码块 ≤0） | 两处逐字重复；先遍历 history 再 listen 存在竞态 | 重复实现 | 抽 `emit(Event e)`，先订阅再补发或引擎提供带游标事件流；验收 `dart test test/headless_test.dart` | P2 |
| 28 | `lib/src/headless/exec.dart:139` `Future.delayed(20ms)` | 隐式状态 | 小型（≤10） | 硬编码 20ms 等待事件刷新 | 绕路逻辑 | 删除或等待引擎完成信号，必要时命名常量并注释；验收 `dart test test/headless_test.dart` | P2 |
| 29 | `lib/src/headless/exec.dart:165-167` 退出码嵌套三元 | 圈复杂度 | 小型（≤10） | `sawError` 判断两次，可线性化简 | 绕路逻辑 | 抽 `_exitCode({timedOut, sawError, permissionDenied, hasText})`；验收 `dart test test/headless_test.dart` | P1 |
| 30 | `lib/src/headless/plain.dart:13-147` `runPlainRepl()` | 函数长度 / 参数个数 / 命名背离 | 小型（≤50 行 / ≤4 参） | 135 行；12 个参数；嵌套 3；`/help` 宣称 `/model [name]` 但裸 `/model` 被当消息提交 | 过度泛化 | 拆 `_handleSlashCommand` 返回枚举，`/model` 无参打印当前模型，注入项收进 `PlainIo`；验收 `dart test test/extras_test.dart` | P1 |
| 31 | `lib/src/headless/plain.dart:44,55-62,82-88` `pendingPermission` Map | 隐式状态 | 小型（≤10） | 非交互时也写入且永不删除，`keys.last` 假定唯一 | 隐式状态 | 改为单个 `Map? pending` 或队列，非交互不入 Map；验收 `dart test test/extras_test.dart` | P2 |
| 32 | `lib/src/headless/exec.dart:177-180` 与 `plain.dart:149-152` `_short` | 重复实现 | 小型（重复代码块 ≤0） | 两文件同名函数 4 行逐字符相同 | 重复实现 | 抽 `headless/common.dart` 共享私有 helper；验收 `dart analyze` | P2 |
| 33 | `lib/src/config/settings.dart:1-490` | 单文件有效代码行 | 小型（≤400 行） | 有效 454 行 | 过度泛化 | 拆 `config_models.dart` 与 `SettingsLoader`；验收 `dart test test/context_test.dart` | P1 |
| 34 | `lib/src/config/settings.dart:287-439` `Settings.load` | 函数长度 / 嵌套深度 | 小型（≤50 行 / ≤3） | 153 行；嵌套 7 层；3 参 | 绕路逻辑 | 抽 `_applyJsonLayer/_parsePermissions/_parseHooks/_parseProviders`，`known` 提为 `static const`；验收 `dart test test/context_test.dart` | P1 |
| 35 | `lib/src/config/settings.dart:393` `pj` 遮蔽 | 圈复杂度 | 小型（≤10） | `:289` 与 `:393` 同名 `pj` 分别指路径与 providers JSON | 命名背离 | 重命名 `providersJson` / `projectProviders`；验收 `dart test test/context_test.dart` | P2 |
| 36 | `lib/src/config/settings.dart:253-284` `Settings.copyWith` | 参数个数 | 小型（≤4 参） | 7 个参数 | 布尔开关 | 拆 `withProvider/withModel` 或收敛为覆盖对象 ≤4 参；验收 `dart test test/context_test.dart` | P2 |
| 37 | `lib/src/config/mcp_config.dart:41-93` `parseStandardMcpConfig` | 函数长度 / 嵌套深度 | 小型（≤50 行 / ≤3） | 53 行；forEach→if 嵌套 3–4 层；disabled 双重判断 | 重复实现 | 抽 `_parseServerEntry(name, value)` 返回 record；验收 `dart test test/subsystems_test.dart` | P2 |
| 38 | `lib/src/config/mcp_config.dart:26-37` 手工重建 `McpServerConfig` | 重复实现 | 小型（重复代码块 ≤0） | 9 个字段逐一抄写 | 重复实现 | 给 `McpServerConfig` 加 `copyWith({type})` 或收敛类型规范化进 `fromJson`；验收 `dart test test/subsystems_test.dart` | P2 |
| 39 | `lib/src/config/mcp_config.dart:10-15,41` 结果载体 | 多余抽象 | 小型（重复代码块 ≤0） | class `McpConfigLoadResult` 与内部 record 两套结果载体 | 多余抽象 | 统一为 record typedef 或复用 `McpConfigLoadResult`；验收 `dart analyze` | P2 |
| 40 | `lib/src/i18n/i18n.dart:7` `_override` 全局可变静态 | 隐式状态 | 小型（≤10） | 仅测试经 `setOverride` 修改 | 隐式状态 | 保留并注明非线程安全/仅测试用，或改注入；验收 `dart test test/subsystems_test.dart` | P2 |
| 41 | `lib/src/core/events.dart:16-31` 与 `i18n.dart` `mode.*` 文案 | 重复实现 | 小型（重复代码块 ≤0） | 5 模式 × 2 字段中文文案两处维护，i18n 5 个 key 因此死掉 | 重复实现 | `displayName/description` 改走 `tr('mode.${label}.name/.desc')`；验收 `dart test test/subsystems_test.dart` | P1 |
| 42 | `lib/src/config/settings.dart:330-339` `known` 集合每次循环重建 | 圈复杂度 | 小型（≤10） | 每层配置文件重复构造同一 Set | 绕路逻辑 | 提为 `static const Set<String> _knownFields`；验收 `dart analyze` | P2 |
| 43 | `lib/src/config/settings.dart:437` `copyWith(model:)` 回填 | 圈复杂度 | 小型（≤10） | 构造后再 copyWith 一次仅回填 model | 绕路逻辑 | 构造前直接计算 `model`；验收 `dart test test/context_test.dart` | P2 |
| 44 | `lib/src/context/context.dart:195-264` `buildSystemPrompt` | 函数长度 / 单文件导出符号 | 小型（≤50 行 / ≤15） | 70 行；同文件公开导出 22 个 | 过度泛化 | 固定提示词抽 `const` 段落/列表，导出面用 `show` 收窄；验收 `dart test test/context_test.dart` | P2 |
| 45 | `lib/src/context/context.dart:311-339` `microCompactMessages` | 嵌套深度 / 布尔开关 | 小型（嵌套 ≤3） | 29 行；嵌套 4 层；局部 `bool changed` | 布尔开关 | 抽 `_compactMessage` 并用 `sublist` 分区降嵌套至 2；验收 `dart test test/context_test.dart` | P2 |
| 46 | `lib/src/context/context.dart:111-158` `loadMemoryFiles` | 函数长度 / 隐式状态 | 小型（≤50 行） | 48 行；闭包修改外层 `total`；嵌套三元拼路径 | 隐式状态 | 返回 `({files, used})` 记录；路径统一走 `userMemoryPath`；验收 `dart test test/context_test.dart` | P2 |
| 47 | `lib/src/context/context.dart:16-31` `_dataHomeOverride` 全局状态 | 隐式状态 | 小型（≤10） | 模块级可变变量被 6+ 模块隐式读取，测试依赖时序 | 隐式状态 | 保留测试用途并注明，或改参数注入；验收 `dart test` | P2 |
| 48 | `lib/src/context/context.dart:89-107` 与 `:111-158` 两套加载 | 重复实现 | 小型（重复代码块 ≤0） | 都读 AGENTS.md/CLAUDE.md/1t.md，顺序与 `@` 展开行为不一致 | 重复实现 | 明确分工或共用“读文件+展开+截断”私有函数；验收 `dart test test/context_test.dart` | P2 |
| 49 | `lib/src/context/memory.dart:41` 与 `context.dart:45` 上限常量 | 重复实现 | 小型（重复代码块 ≤0） | 两处 `8000` 无共享定义 | 重复实现 | 集中为单常量；验收 `dart analyze` | P2 |
| 50 | `lib/src/context/context.dart:26-38` 与 `memory.dart:8-13` 路径计算 | 重复实现 | 小型（重复代码块 ≤0） | `stateHome`/`dataHome`/`userDataHome`/`userMemoryDir` 四条计算入口 | 重复实现 | 收敛为单一 `configRoot({home})`，其余互相委托；验收 `dart test test/context_test.dart` | P2 |
| 51 | `lib/src/context/context.dart:35` `dataHome => stateHome` | 圈复杂度 | 小型（≤10） | 别名 getter，外部 19 处 `dataHome`、10 处 `stateHome` | 命名背离 | 统一命名并一次性替换；验收 `dart analyze` | P2 |
| 52 | `lib/src/engine/engine.dart:1-1035`（`Engine` 类 `102-1013`） | 单文件有效代码行 / 单函数（类行数） | 小型（≤400 行） | 有效 931 行（超 2.3 倍）；`Engine` 912 行、约 20 个公开成员、8 类职责 | 过度泛化 | 按职责拆 `TurnRunner/ToolCallExecutor/ModelCaller/Compactor/SubagentRunner/PermissionBroker`；验收 `dart test test/engine_test.dart` | P1 |
| 53 | `lib/src/engine/engine.dart:331-442` `_runTurn` | 函数长度 / 嵌套深度 | 小型（≤50 行 / ≤3） | 112 行；花括号深度 8（控制嵌套 6）；取消事件三处重复 emit；每 turn 两次读盘 | 重复实现 | 抽 `_emitCancelled/_finishTurn`，删除重复刷新，拆单轮辅助函数；验收 `dart test test/engine_test.dart` | P1 |
| 54 | `lib/src/engine/engine.dart:848-983` `_runSubagent` | 函数长度 / 参数个数 / 嵌套深度 | 小型（≤50 行 / ≤4 / ≤3） | 136 行；5 参；嵌套 7 层；四组逻辑与主循环重复 | 重复实现 | 拆 `_prepareSubagent/_streamSubagentTurn/_executeSubagentToolCall`，`isolation` 改枚举；验收 `dart test test/orchestrator_test.dart` | P1 |
| 55 | `lib/src/engine/engine.dart:641-759` `_runSingleTool` | 函数长度 | 小型（≤50 行） | 119 行；权限 switch + hooks + 7 个闭包 + 异常转换 | 重复实现 | 拆 `_checkPermission/_buildToolContext/_runToolBody` 并与子代理共用；验收 `dart test test/engine_test.dart` | P1 |
| 56 | `lib/src/engine/engine.dart:528-615` `_callModelWithRetry` | 函数长度 / 嵌套深度 / 布尔开关 | 小型（≤50 行 / ≤3） | 88 行；嵌套 5；`overflowRetried/emittedAny/attempt`；退避硬编码 `Random().nextInt(200)` | 布尔开关 | 抽 `_aggregateStream` 与 `RetryPolicy`，拆分溢出重试与可重试错误；验收 `dart test test/engine_test.dart` | P1 |
| 57 | `lib/src/engine/engine.dart:762-805` `_diffPayloadFor` | 嵌套深度 | 小型（≤3） | 44 行；花括号深度 7（控制嵌套 5） | 绕路逻辑 | diff 生成下沉 Tool 可选方法/策略表；验收 `dart test test/tools_test.dart` | P2 |
| 58 | `lib/src/engine/engine.dart:617-639` `_executeToolCalls` | 嵌套深度 / 隐式状态 | 小型（≤3） | 每轮重建 `parallelSafe`；批大小魔数 4；`'Task'` 字符串特判 | 隐式状态 | 提出私有方法、批大小常量、改用工具能力标记；验收 `dart test test/engine_test.dart` | P2 |
| 59 | `lib/src/engine/engine.dart:47-100` `EngineOptions` | 参数个数 | 小型（≤4 参） | 构造器 23 个具名参数、22 个字段 | 过度泛化 | 拆 `EngineRuntimeDeps` 与 `EngineHooks`；验收 `dart analyze` | P2 |
| 60 | `lib/src/engine/engine.dart:807-815` `_emitToolResult` | 参数个数 | 小型（≤4 参） | 5 个位置参数 | 过度泛化 | 改具名参数或 `ToolResult` 记录；验收 `dart test test/engine_test.dart` | P2 |
| 61 | `lib/src/engine/engine.dart:26-45` `PermissionAsk` | 参数个数 | 小型（≤4 参） | 7 个必填具名参数 | 过度泛化 | 可保留 DTO，扩展时拆 `PermissionAskTarget`；验收 `dart analyze` | P2 |
| 62 | `lib/src/engine/engine.dart:159-180` `restoreFrom` | 嵌套深度 | 小型（≤3） | 22 行；控制嵌套 4 层 | 绕路逻辑 | 抽 `_applySessionStarted(s, e)`；验收 `dart test test/sessions_test.dart` | P2 |
| 63 | `lib/src/engine/engine.dart:541-570,906-917,708-739,949-965,667-694,930-947,713-721,954-959` | 重复实现 | 小型（重复代码块 ≤0） | 流聚合/ToolContext 构造/权限评估/snapshot 四组双写已行为漂移 | 重复实现 | 提取 `_aggregateModelStream/_buildToolContext/_authorizeToolCall/_snapshotFile` 共用；验收 `dart test test/engine_test.dart` | P1 |
| 64 | `lib/src/engine/engine.dart:379-381,425-427,431-432` 取消结算 | 重复实现 | 小型（重复代码块 ≤0） | 3 处取消 emit 重复；`:380` 输出空用量与 `:377` 累计不一致 | 重复实现 | 抽 `_emitCancelled(TokenUsage usage)` 统一三处并补测试；验收 `dart test test/engine_test.dart` | P2 |
| 65 | `lib/src/engine/engine.dart:337,360` `_refreshProjectInstructions` | 圈复杂度 | 小型（≤10） | 同一 turn 无条件调用两次，每次读盘 | 绕路逻辑 | 删除 `:337` 保留循环内单次刷新；验收 `dart test test/engine_test.dart` | P2 |
| 66 | `lib/src/engine/engine.dart:1015-1018` `TaskToolDepth` 与 `tools/misc_tools.dart:63` `maxDepth` | 重复实现 | 小型（重复代码块 ≤0） | 两份同值常量 `2`，注释称为避免假想循环而复制 | 重复实现 | 常量迁至 `tools/tool.dart` 共用，删除 `TaskToolDepth`；验收 `dart test test/engine_test.dart` | P2 |
| 67 | `bin/1t.dart:1-569` | 单文件有效代码行 | 小型（≤400 行） | 有效 526 行 | 过度泛化 | 拆 CLI 解析、子命令处理与自更新逻辑到 `bin/src/*.dart` 或 `lib/src/update`；验收 `dart analyze bin` | P1 |
| 68 | `bin/1t.dart:276-378` `_tui` | 函数长度 / 参数个数 / 嵌套深度 | 小型（≤50 行 / ≤4 参 / ≤3） | 103 行；5 参；嵌套 5；`:313` `!args.has('plain')` 恒真死分支；两处重复打印启动失败 | 死分支 | 抽 `_buildTui`/`_buildWithOnboard`，删除恒真子条件并合并重试分支；验收 `dart analyze bin` | P1 |
| 69 | `bin/1t.dart:493-526`、`tool/installer/installer.dart:194-230`、`lib/src/update/updater.dart:218-246` 自我替换 | 重复实现 | 小型（重复代码块 ≤0） | 三份逐段相同的替换/重试/重启逻辑 | 重复实现 | 在 `updater.dart` 提供单一 `replaceExecutableWithRetry(...)` 供三处调用；验收 `dart test test/release_test.dart test/extras_test.dart` | P1 |
| 70 | `bin/1t.dart:127-199` `main` | 函数长度 | 小型（≤50 行） | 73 行；解析/usage/分派/异常捕获混杂 | 绕路逻辑 | 抽 `_parseCommand/_dispatch`；验收 `dart analyze bin` | P2 |
| 71 | `bin/1t.dart:380-447` `_sessions` | 函数长度 | 小型（≤50 行） | 68 行；5 个子命令内联，参数校验模板重复 4 次 | 绕路逻辑 | 抽 `_requireArg` 与各子命令函数；验收 `dart analyze bin` | P2 |
| 72 | `bin/1t.dart:213-250,252-274` `_exec`/`_resume` | 参数个数 / 重复实现 | 小型（≤4 参） | 均 5 个位置参数；`_resume` 不校验 output-format、不支持 timeout、重复 join | 重复实现 | 引入 `_RunOptions`，共享参数校验与 timeout；验收 `dart analyze bin` | P2 |
| 73 | `tool/bench/perf.dart:8-141` `main` | 函数长度 | 小型（≤50 行） | 134 行，8 段基准模板重复 | 绕路逻辑 | 抽 `_bench(name, body)` 与各段函数；验收 `dart analyze tool` | P2 |
| 74 | `tool/bench/soak.dart:12-151` `main` | 函数长度 / 隐式状态 | 小型（≤50 行） | 140 行；7 个可变状态 + `newSession` 闭包改写外层 | 隐式状态 | 抽 `_parseArgs` 与 `_SoakSession` 类；验收 `dart analyze tool` | P2 |
| 75 | `tool/bench/run.dart:188-267` `runTask` | 函数长度 | 小型（≤50 行） | 80 行，6 步内联；catch 中 13 字段构造 | 绕路逻辑 | 拆 `_prepareDir/_runEngine/_collectResult`；验收 `dart analyze tool` | P2 |
| 76 | `tool/bench/compare.dart:234-285,287-338,345-431` | 函数长度 / 重复实现 | 小型（≤50 行） | `main` 87 行；`runClaude`/`runCodex` 各 52 行骨架相同；文件有效 394 行 | 重复实现 | 抽 `_runExternalHarness`，拆 `_parseArgs/_renderReport`；验收 `dart analyze tool` | P2 |
| 77 | `tool/installer/installer.dart:20-86,131-190` | 函数长度 / 嵌套深度 | 小型（≤50 行 / ≤3） | `main` 67 行；`_install` 60 行、嵌套 4 | 绕路逻辑 | 拆 `_parseArgs/_printSummary`，源定位抽 `_resolveSource` 早返回链；验收 `dart analyze tool` | P2 |
| 78 | `tool/installer/installer.dart:246-269` `_verifyDownloaded` | 隐式状态 | 小型（≤10） | 靠 `e.message.startsWith('SHA-256')` 区分校验失败；非 200 静默跳过 | 隐式状态 | 用显式返回值/bool 标记，非 200 返回提示；验收 `dart analyze tool` | P2 |
| 79 | `tool/installer/installer.dart:283-327` `_ensureOnPath` | 隐式状态 | 小型（≤50 行） | 45 行；三态被压成 bool；内嵌 10 行 PS 脚本 | 命名背离 | PS 脚本提常量，返回 enum/记录；验收 `dart analyze tool` | P2 |
| 80 | `tool/package/build_installer.dart:14-87` `main` | 函数长度 | 小型（≤50 行） | 74 行 | 绕路逻辑 | 拆 `_parseArgs/_writeManifest/_wrapSelfExtracting` 并共享魔数常量；验收 `dart analyze tool` | P2 |
| 81 | `tool/package/release.dart:7-69` `main` | 函数长度 | 小型（≤50 行） | 63 行 | 绕路逻辑 | 拆 `_parseArgs` 与 `_printResult`；验收 `dart analyze tool` | P2 |
| 82 | `tool/package/make_icon.dart:211-240` `encodeIconPng` | 嵌套深度 | 小型（≤3） | 最大嵌套 4（for py→px→sy→sx） | 绕路逻辑 | 抽 `_accumulateSample` 或单层索引循环；验收 `dart analyze tool` | P2 |
| 83 | `scripts/install.sh:8,12`、`scripts/install.ps1:6,10` 版本常量 | 隐式状态 / 命名背离 | 小型（≤10） | 硬编码 `v0.3.0` 且注释称“默认 latest”；与 `version.dart`/`pubspec.yaml` 四处独立维护 | 隐式状态 | 发布脚本校验版本一致或默认查 latest；修正注释；验收 `grep -n "v0.3.0" scripts/` | P2 |
| 84 | `tool/package/make_icon.dart:5` 注释引用本机绝对路径 `D:\下载\1t.svg` | 命名背离 | 小型（≤10） | 生成器输入源未入库、不可复现 | 命名背离 | 源 SVG 放入 `assets/icon/src/` 或改写注释；验收 `dart analyze tool` | P2 |
| 85 | `lib/src/extensions/commands.dart:56-116` `CommandRegistry.discover` | 函数长度 | 小型（≤50 行） | 61 行；靠路径后缀判断命令/代理，`.md` 去后缀正则重复 | 隐式状态 | `dirs` 增加显式 `kind`，抽共用 `listMdFiles` 辅助；验收 `dart test test/context_test.dart` | P1 |
| 86 | `lib/src/extensions/hooks.dart:48-105` `HookRunner._runOne` | 函数长度 | 小型（≤50 行） | 58 行；进程启动/等待/解析/超时全塞一处；两个空 catch | 绕路逻辑 | 拆 `_startProcess/_awaitResult/_parseOutput`；验收 `dart test test/context_test.dart` | P1 |
| 87 | `lib/src/extensions/output_styles.dart:19-44` `OutputStyleRegistry.discover` | 嵌套深度 | 小型（≤3） | 嵌套 5 层（for→try→await for→try→if） | 绕路逻辑 | 抽 `_loadStyleDir` 扁平化双层 try；验收 `dart test test/context_test.dart` | P1 |
| 88 | `lib/src/extensions/skills.dart:80-128` `SkillRegistry.discover` | 命名背离 | 小型（≤50 行） | 49 行；`:113` 注释“先发现的不覆盖”与后写覆盖实现相反，插件覆盖项目 | 命名背离 | 修正注释并明确插件优先级，抽共用扫描辅助；验收 `dart test test/context_test.dart` | P2 |
| 89 | `lib/src/extensions/skills.dart:65-67` `byName`/`find` | 绕路逻辑 | 小型（≤10） | 每次查找 O(n) 重建 Map；调用点 `engine.dart:455,731` 循环查找 | 绕路逻辑 | 构造时缓存 `late final Map`；验收 `dart test test/context_test.dart` | P2 |
| 90 | `lib/src/extensions/plugins.dart:30,91-104`、`skills.dart:131-144`、`output_styles.dart:31`、`commands.dart:86`、`plugins.dart:39,51,109` | 重复实现 | 小型（重复代码块 ≤0） | 插件根/子目录遍历/.md 去后缀/基名提取多处重复 | 重复实现 | 抽出插件路径与文件名小工具供复用；验收 `dart test test/context_test.dart` | P2 |
| 91 | `lib/src/extensions/hooks.dart:109-138` `splitWindowsCommand` | 布尔开关 | 小型（≤10） | `hasToken` 与 `sb.isNotEmpty` 双状态并存 | 布尔开关 | 用 `StringBuffer.isEmpty` 单一状态并补边界单测；验收 `dart test test/context_test.dart` | P2 |
| 92 | `lib/src/extensions/README.md:6-7` | 命名背离 | 小型（≤10） | README 称 commands 只读 `.1t-code/commands` 与 `agents`，实际扫描用户级与插件目录；未提 skill_commands 仅认 `.agent/skills` | 命名背离 | 更新 README 列出候选目录与优先级；验收 `dart test` | P2 |
| 93 | `lib/src/mcp/client.dart:1-473` | 单文件有效代码行 | 小型（≤400 行） | 有效 422 行；stdio+HTTP+Adapter+Manager 四类聚于一文件 | 多余抽象 | 拆 `stdio_client.dart`/`http_client.dart`/`manager.dart`，`client.dart` 保留接口与解析函数；验收 `dart test test/mcp_test.dart` | P1 |
| 94 | `lib/src/mcp/client.dart:82-140` `McpStdioClient.start` | 函数长度 / 嵌套深度 | 小型（≤50 行 / ≤3） | 59 行；嵌套约 5 层 | 绕路逻辑 | 拆 `_attachStdoutHandler/_attachExitHandler/_handleLine`；验收 `dart test test/mcp_test.dart` | P1 |
| 95 | `lib/src/mcp/client.dart:251-302` `McpHttpClient._post` | 函数长度 / 嵌套深度 | 小型（≤50 行 / ≤3） | 52 行；嵌套约 6 层；捕获 `AuthError` 后空 catch 再重映射 | 绕路逻辑 | 抽 `_parseResponse`，OAuth 刷新失败直接 `rethrow`；验收 `dart test test/features_test.dart test/oauth_sixel_test.dart` | P1 |
| 96 | `lib/src/mcp/oauth.dart:243-316` `OAuthClient.authorizationCode` | 函数长度 | 小型（≤50 行） | 74 行；环回监听/HTML 回调/URL 组装/换 token 混写 | 绕路逻辑 | 抽 `_handleCallback` 与 `_buildAuthorizeUrl`；验收 `dart test test/oauth_sixel_test.dart` | P1 |
| 97 | `lib/src/mcp/oauth.dart:345-362,365-379` `accessToken`/`forceRefresh` | 重复实现 | 小型（重复代码块 ≤0） | 刷新→保存→缓存 / 清 store 逻辑两处几乎一致 | 重复实现 | 抽 `_tryRefresh` 或统一 `_resolve({force})`；验收 `dart test test/oauth_sixel_test.dart` | P2 |
| 98 | `lib/src/mcp/client.dart:111-113,323-326,165-169,368-372` | 重复实现 | 小型（重复代码块 ≤0） | JSON-RPC error 映射两处相同；两客户端 `listTools`/`callTool` 完全一致 | 重复实现 | `McpConnection` 默认实现/mixin + 抽 `_rpcError`；验收 `dart test test/mcp_test.dart` | P2 |
| 99 | `lib/src/mcp/oauth.dart:115-119` `codeChallengeFor` | 圈复杂度 | 小型（≤10） | sha256Hex→逐字节 hex 还原→base64url 绕路 | 绕路逻辑 | `sha256.dart` 暴露 `sha256Bytes` 直接编码；验收 `dart test test/oauth_sixel_test.dart` | P2 |
| 100 | `lib/src/mcp/client.dart:355` `_uri;` 裸表达式 | 圈复杂度 | 小型（≤10） | 仅作合法性校验，取值丢弃 | 绕路逻辑 | 改 `final _ = _uri;` 或显式 `_validateUrl()`；验收 `dart test test/features_test.dart` | P2 |
| 101 | `lib/src/mcp/client.dart:200-201,225,363-364,376-377` `_started`/`_stopped` | 布尔开关 / 隐式状态 | 小型（≤10） | 两 bool 组合表达三态 | 布尔开关 | 改 `enum _HttpState { idle, running, stopped }`；验收 `dart analyze lib/src/mcp` | P2 |
| 102 | `lib/src/mcp/oauth.dart:129-137,16-22`、`client.dart:206-212` 构造器 | 参数个数 | 小型（≤4 参） | 7 / 5 / 5 个参数 | 过度泛化 | 合并 `interactive` 进配置；测试注入改覆盖对象/工厂；验收 `dart test test/oauth_sixel_test.dart` | P2 |
| 103 | `lib/src/mcp/oauth.dart:336-338` `_obtain` | 布尔开关 / 死分支 | 小型（≤10） | 配置 `authorizationUrl` 但 `interactive=false` 时静默走 client_credentials | 布尔开关 | 非交互且有授权 URL 时显式报配置错误或告警；验收 `dart test test/oauth_sixel_test.dart` | P2 |
| 104 | `lib/src/mcp/oauth.dart:250` `Random.secure()` 每次迭代重建 | 圈复杂度 | 小型（≤10） | 每次迭代重建随机源，与 `:109` 风格不一致 | 重复实现 | 抽 `_randomBytes(int n)` 共用；验收 `dart test test/oauth_sixel_test.dart` | P2 |
| 105 | `AGENTS.md:30` 分层清单未列 `mcp` | 命名背离 | 小型（≤10） | 分层规则未说明 mcp 归属与允许依赖方向 | 命名背离 | 补充 mcp 分层说明；验收 `grep -n "mcp" AGENTS.md` | P2 |
| 106 | `lib/src/orchestrator/orchestrator.dart:1-479` | 单文件有效代码行 | 小型（≤400 行） | 有效 431 行 | 过度泛化 | 拆 `orchestrator_manager.dart`/`orchestrator_agent.dart`/`dispatch_tool.dart`；验收 `dart test test/orchestrator_test.dart` | P1 |
| 107 | `lib/src/orchestrator/orchestrator.dart:210-317` `_runAgentBody` | 函数长度 | 小型（≤50 行） | 108 行 | 绕路逻辑 | 拆 `_buildWorkerEngine/_collectOutcome/_cleanup`；验收 `dart test test/orchestrator_test.dart` | P1 |
| 108 | `lib/src/orchestrator/orchestrator.dart:121-184` `dispatch` | 函数长度 | 小型（≤50 行） | 64 行 | 布尔开关 | 拆 `_createAgents` 与 `_formatBatchReport`；验收 `dart test test/orchestrator_test.dart` | P1 |
| 109 | `lib/src/permissions/permissions.dart:217-286` `_evaluateCore` | 函数长度 | 小型（≤50 行） | 70 行；魔法序号注释从 "4." 开始 | 绕路逻辑 | 拆 `_evaluateRules`/`_applyModePolicy`，具名常量替代序号；验收 `dart test test/permissions_test.dart` | P1 |
| 110 | `lib/src/permissions/permissions.dart:110-144` `resolvePath` | 嵌套深度 / 死分支 | 小型（≤3） | 嵌套 4 层；`:115-119` 与 `:120-121` 重复 symlink 处理 | 死分支 | 删除重复分支、抽 `_resolveExistingAncestor` 降嵌套；验收 `dart test test/permissions_test.dart` | P1 |
| 111 | `lib/src/orchestrator/prompts.dart:96-152` `subAgentTaskPrompt` | 参数个数 / 函数长度 | 小型（≤4 参 / ≤50 行） | 8 个参数；57 行 | 过度泛化 | 引入 `SubTaskPromptInput` 值对象并抽 `_appendSection`；验收 `dart test test/orchestrator_test.dart` | P1 |
| 112 | `lib/src/orchestrator/orchestrator.dart:135,138` `name`/`role` 各求值两次 | 重复实现 | 小型（重复代码块 ≤0） | `(t['name'] as String? ?? '').trim()` 重复 | 重复实现 | 先取局部变量再判空；验收 `dart analyze lib/src/orchestrator` | P2 |
| 113 | `lib/src/orchestrator/orchestrator.dart:392-418,395-398` `_deletion` | 重复实现 | 小型（重复代码块 ≤0） | 与 `permissions.dart:89-100` 删除类命令正则独立维护 | 重复实现 | 正则抽到 permissions 统一导出，子代理只叠加判断；验收 `dart test test/orchestrator_test.dart` | P2 |
| 114 | `lib/src/orchestrator/orchestrator.dart:238,266-273` worker 订阅状态 | 隐式状态 | 小型（≤10） | 事件回调持有 `worker`，`sub` 在 `dispose` 后才 cancel；`agent.engine` 兼作句柄 | 隐式状态 | `OrchestratorManager` 统一持有 subscription 或加显式 dispose 语义；验收 `dart test test/orchestrator_test.dart` | P2 |
| 115 | `lib/src/orchestrator/orchestrator.dart:341-354` `_handleWorkerPermission` | 隐式状态 | 小型（≤10） | 串行队列依赖可变 `_askChain` 字段 | 隐式状态 | 抽 `_serialize(() async {...})` 显式封装意图；验收 `dart test test/orchestrator_test.dart` | P2 |
| 116 | `lib/src/permissions/README.md:6` | 命名背离 | 小型（≤10） | 称 `resolvePath` 供沙箱复用，但 `sandbox/` 0 处 import permissions | 命名背离 | 修正 README 或让沙箱使用 `isWithinDirectory`；验收 `grep -rn "permissions" lib/src/sandbox/` | P2 |
| 117 | `lib/src/providers/anthropic.dart:170-304` `stream` | 函数长度 | 小型（≤50 行） | 135 行 | 重复实现 | 抽公共 SSE 流模板，事件映射抽私有处理函数；验收 `dart test test/providers_test.dart` | P1 |
| 118 | `lib/src/providers/openai_chat.dart:117-236` `stream` | 函数长度 | 小型（≤50 行） | 120 行 | 重复实现 | 同上，tool_calls 聚合抽 `_OpenAiToolAccumulator`；验收 `dart test test/providers_test.dart` | P1 |
| 119 | `lib/src/providers/openai_responses.dart:101-237` `stream` | 函数长度 | 小型（≤50 行） | 137 行 | 重复实现 | 同上，按 SSE type 分发私有方法；验收 `dart test test/providers_test.dart` | P1 |
| 120 | `lib/src/providers/sse.dart:11-68` `parseSse` | 函数长度 / 绕路逻辑 | 小型（≤50 行） | 58 行；闭包 `handleLine` + `pending` 缓冲与两处 drain 循环 | 绕路逻辑 | 行解析改纯函数返回 `List<SseEvent>`，消除 pending 缓冲；验收 `dart test test/providers_test.dart` | P1 |
| 121 | `lib/src/providers/openai_chat.dart:148-201` tool_calls 解析 | 嵌套深度 | 小型（≤3） | 6 层嵌套 | 绕路逻辑 | guard clause 提前 continue，抽 `_handleToolCallDelta`；验收 `dart test test/providers_test.dart` | P1 |
| 122 | `lib/src/providers/anthropic.dart:201-287`、`openai_responses.dart:138-221` | 嵌套深度 | 小型（≤3） | 4 层（await for→switch→if→if） | 绕路逻辑 | 每个 SSE type 抽私有方法；验收 `dart test test/providers_test.dart` | P2 |
| 123 | `lib/src/providers/{anthropic.dart:170-303,openai_chat.dart:117-235,openai_responses.dart:101-236}` | 重复实现 | 小型（重复代码块 ≤0） | 三份 stream 骨架（URL 规范化、取消检查、usage/done、catch、close）相同 | 重复实现 | 在 `http_support.dart` 提供 `streamSse(...)` 模板，三 provider 只留事件映射；验收 `dart test test/providers_test.dart` | P1 |
| 124 | `lib/src/providers/http_support.dart:71-114` 与 `model_listing.dart:84-113` | 重复实现 | 小型（重复代码块 ≤0） | 归一化 5 行块连续命中 5 段（HTTP 错误/retry-after 解析） | 重复实现 | `model_listing` 复用 `_mapHttpError`（可加 context 参数）；验收 `dart test test/providers_test.dart test/model_listing_test.dart` | P1 |
| 125 | `lib/src/providers/http_support.dart:38-56` 与 `model_listing.dart:65-76` | 重复实现 | 小型（重复代码块 ≤0） | 6 个 catch 分支映射文案逐字相同 | 重复实现 | 统一改调 `mapStreamError(e)`，`getJson` 另保留 FormatException；验收 `dart test test/providers_test.dart test/model_listing_test.dart` | P1 |
| 126 | `lib/src/providers/{anthropic.dart:249-255,openai_chat.dart:207-213,openai_responses.dart:178-185}` | 重复实现 | 小型（重复代码块 ≤0） | 3 份工具参数 JSON 解码 + `__raw_invalid_json` 兜底 | 重复实现 | 抽 `decodeToolArguments(String raw)` 三处复用；验收 `dart test test/providers_test.dart` | P2 |
| 127 | `lib/src/providers/{anthropic.dart:42,171,openai_chat.dart:42,118,openai_responses.dart:40,102}` | 重复实现 | 小型（重复代码块 ≤0） | `baseUrl.replaceAll(RegExp(r'/$'), '')` 共 6 处 | 重复实现 | 构造时规范化 `baseUrl` 或抽 `_base(url)`；验收 `dart test test/providers_test.dart` | P2 |
| 128 | `lib/src/providers/mock.dart:37-47,92-101` | 重复实现 | 小型（重复代码块 ≤0） | `MockProvider` 与 `EchoMockProvider` 的 `capabilities/listModels` 返回值逐字相同 | 重复实现 | 抽公共 mixin 或共享常量列表；验收 `dart test test/providers_test.dart` | P2 |
| 129 | `lib/src/providers/registry.dart:57-62` `OverriddenProvider.listModels` | 重复实现 / 多余抽象 | 小型（重复代码块 ≤0） | 重复 `listModelsForProvider` 的检查与报错文案，多一次多余强转 | 重复实现 | 删除 override 统一走 `listModelsForProvider` 或简化委托；验收 `dart test test/model_listing_test.dart` | P2 |
| 130 | `lib/src/providers/registry.dart:88-96` `createProvider` | 参数个数 | 小型（≤4 参） | 7 个命名参数 | 过度泛化 | 引入 `ProviderBuildConfig` 值对象或按类型拆工厂；验收 `dart test test/providers_test.dart` | P2 |
| 131 | `lib/src/providers/http_support.dart:16-22` `postJsonForStream` | 参数个数 | 小型（≤4 参） | 5 个命名参数 | 过度泛化 | 合并 `cancel/providerLabel` 为 options record；验收 `dart test test/providers_test.dart` | P2 |
| 132 | `lib/src/providers/registry.dart:31-48` `_envLookup` + `setEnvLookup` | 隐式状态 | 小型（≤10） | 全局可变函数指针，仅测试使用（`test/providers_test.dart:360,362`） | 隐式状态 | 改 `resolveApiKey(..., {lookup})` 可选参数；验收 `dart test test/providers_test.dart` | P2 |
| 133 | `lib/src/providers/openai_chat.dart:185,189` `toolBuf.putIfAbsent` 两次 | 绕路逻辑 | 小型（≤10） | 同一次迭代按 name/args 分支重复初始化 | 绕路逻辑 | 循环开头统一 `putIfAbsent` 一次；验收 `dart test test/providers_test.dart` | P2 |
| 134 | `lib/src/providers/openai_chat.dart:43,51` `Uri primary` 重赋值 | 绕路逻辑 | 小型（≤10） | catch 中仅对 404 重试一次 `/v1/models` | 绕路逻辑 | 可抽 `_modelsPath(base)` 或二次调用 `getJson`；验收 `dart test test/model_listing_test.dart` | P2 |
| 135 | `lib/src/providers/README.md:5-9` | 命名背离 | 小型（≤10） | README 未提及 `model_listing.dart`/`ModelLister`（TUI 直接使用） | 命名背离 | 补 model_listing 职责说明；验收 `grep -n "model_listing" lib/src/providers/README.md` | P2 |
| 136 | `lib/src/sessions/store.dart:1-536` | 单文件有效代码行 | 小型（≤400 行） | 有效 455 行；元数据/写盘/索引/快照/fork/搜索多职责 | 多余抽象 | 拆 `session_store.dart` 与 `session_search.dart`，`SessionMeta` 抽到 `session_meta.dart`；验收 `dart test test/sessions_test.dart` | P2 |
| 137 | `lib/src/update/release.dart:173-246` `buildRelease` | 函数长度 / 参数个数 | 小型（≤50 行 / ≤4 参） | 74 行；5 个参数；清单写入模式重复 4 次 | 重复实现 | 抽 `_writeGenerated`/`_writePackageManifests`，收配置对象；验收 `dart test test/release_test.dart` | P2 |
| 138 | `lib/src/update/release.dart:43-93` `buildHomebrewFormula` | 函数长度 | 小型（≤50 行） | 51 行；`block()` 每块调用两次；mac/linux 块对称 | 重复实现 | 抽 `_writePlatformBlock`，`block` 返回 `String?` 或 `containsKey` 预判；验收 `dart test test/release_test.dart` | P2 |
| 139 | `lib/src/update/updater.dart:118-163` `downloadUpdateToFile` | 参数个数 / 隐式状态 | 小型（≤4 参） | 5 参；46 行；`done.isCompleted` 恒假致 `CancelledError` 不可达；文档称删除半截文件但未实现 | 隐式状态 | 用 `bool cancelled` 显式标记并在取消时关闭 sink、删除文件、抛 `CancelledError`；注入项收 `DownloadOptions`；验收 `dart test test/release_test.dart test/extras_test.dart` | P1 |
| 140 | `lib/src/sessions/search_index.dart:86-105` `SearchIndex.save` | 隐式状态 / 死分支 | 小型（≤10） | 写盘前即 `_dirty=false`，异常被吞后变更永久不落盘；先 delete 后 rename 非原子 | 隐式状态 | 写成功后清脏标记，失败保留；改用 `store.dart:267-271` 的 rename 覆盖策略；验收 `dart test test/sessions_test.dart test/features_test.dart` | P1 |
| 141 | `lib/src/update/updater.dart:47-74,93-114,118-163` | 重复实现 | 小型（重复代码块 ≤0） | URL 校验/HttpClient 构造/SocketException 映射各 3 份 | 重复实现 | 抽 `_validateHttpUri/_openClient/_mapSocketError`，`downloadUpdateBytes` 复用文件下载；验收 `dart test test/release_test.dart` | P2 |
| 142 | `lib/src/sessions/store.dart:373-411` `rewindTo` | 隐式状态 | 小型（≤10） | `:382` 置 `_dirty=true`，`_persist()` 后未复位；索引重建重复 `_indexEvent` 逻辑 | 隐式状态 | `_persist()` 成功后清脏标记，抽 `_rebuildIndex`；验收 `dart test test/sessions_test.dart` | P2 |
| 143 | `lib/src/sessions/store.dart:209-255` `open` | 嵌套深度 | 小型（≤3） | 4 层；与 `listSessions`/`searchSessions` 重复三层目录遍历 | 重复实现 | 抽 `_walkSessionFiles(root)` 供三处复用；验收 `dart test test/sessions_test.dart` | P2 |
| 144 | `lib/src/sessions/store.dart:443-472` `listSessions` | 嵌套深度 | 小型（≤3） | 4 层；每文件整份读取只取 meta | 重复实现 | 复用目录遍历辅助，按文件名/大小预过滤；验收 `dart test test/sessions_test.dart` | P2 |
| 145 | `lib/src/sessions/store.dart:497-535` `searchSessions` | 重复实现 / 死分支 | 小型（≤10） | `?? meta` 回退不可达；内联拼 `_index.json`；对每候选 `open` 全量扫描 O(n²) | 死分支 | 删 `metaById` 回退、抽 `_projectIndexFile`、按 meta 记录目录直接打开；验收 `dart test test/sessions_test.dart` | P2 |
| 146 | `lib/src/sessions/store.dart:172-207` `create` | 参数个数 | 小型（≤4 参） | 6 个命名参数 | 过度泛化 | 收拢为 `SessionCreateOptions` 或 `SessionMeta` 入参；验收 `dart test test/sessions_test.dart` | P2 |
| 147 | `lib/src/sessions/search_index.dart:6-105`、`store.dart:126` `_openIndex` | 隐式状态 | 小型（≤10） | 多 store 各自缓存陈旧索引并整份覆盖，`fork` 后可能丢词条 | 隐式状态 | 按索引路径共享进程内实例或 merge-on-save；验收 `dart test test/sessions_test.dart` | P2 |
| 148 | `lib/src/update/README.md:6` | 命名背离 | 小型（≤10） | 称生成“各平台压缩包”，实际直写二进制、`.sha256`、`manifest.json` 与包管理清单 | 命名背离 | 修正 README 为二进制/校验文件/包管理清单；验收 `grep -n "压缩包" lib/src/update/README.md` | P2 |
| 149 | `lib/src/tools/file_tools.dart:176,182-190` `WriteTool.run` | 嵌套深度 / 死分支 | 小型（嵌套 ≤3） | 嵌套 4；`lastWriteIdx` 在带尾换行时取 `rawLines.length`，导致以 `\n` 结尾的 content 多写一个空行（如 `"a\n"` 落盘 `"a\n\n"`） | 死分支 | **P0 阻断原因：写入内容数据损坏，且现有测试未断言落盘字节。** `lastWriteIdx` 统一取 `rawLines.length - 1`；补落盘字节精确断言；验收 `dart test test/tools_test.dart` | P0 |
| 150 | `lib/src/tools/file_tools.dart:1-493` | 单文件有效代码行 | 小型（≤400 行） | 有效 467 行；承载 7 个工具 + 3 个辅助函数 | 重复实现 | 拆 `read_tool.dart`/`write_edit_tools.dart`/`notebook_tool.dart`/`search_tools.dart`；验收 `dart test test/tools_test.dart` | P1 |
| 151 | `lib/src/tools/shell_tool.dart:45-161` `BashTool.run` | 函数长度 / 隐式状态 | 小型（≤50 行） | 117 行；5+ 可变标志与死变量 `errBuf` | 隐式状态 | 抽 `_startProcess/_pumpOutput/_formatResult`，标志改结果记录；验收 `dart test test/tools_test.dart` | P1 |
| 152 | `lib/src/tools/precise_edit.dart:112-185` `PreciseEditEngine.editRange` | 函数长度 / 参数个数 | 小型（≤50 行 / ≤4 参） | 74 行；5 个参数；返回自造 `PreciseEditResult` | 绕路逻辑 | 用请求对象收敛参数、拆校验与原子写盘、直接返回 `ToolResult`；验收 `dart test test/subsystems_test.dart` | P1 |
| 153 | `lib/src/tools/tool.dart:68-131` `validateJsonSchema` | 函数长度 | 小型（≤50 行） | 64 行 | 绕路逻辑 | 按 type/string/number/object/array 拆私有校验函数；验收 `dart test test/tools_test.dart` | P2 |
| 154 | `lib/src/tools/tool.dart:11-39` `ToolContext` | 参数个数 | 小型（≤4 参） | 11 个字段与构造参数 | 过度泛化 | 按关注点分组为 `ToolHooks`/`SubagentPort` 等子对象；验收 `dart test test/tools_test.dart` | P2 |
| 155 | `lib/src/tools/web_tools.dart:79-131` `WebFetchTool.run` | 函数长度 / 嵌套深度 | 小型（≤50 行 / ≤3） | 53 行；控制嵌套 4 | 绕路逻辑 | 抽 `_resolveAndGuard`、`_readLimited`；验收 `dart test test/tools_test.dart` | P2 |
| 156 | `lib/src/tools/file_tools.dart:446-492` `GrepTool.run` | 嵌套深度 | 小型（≤3） | 嵌套 5 层；47 行 | 隐式状态 | 抽 `_searchFile` 返回命中行列表；验收 `dart test test/tools_test.dart` | P2 |
| 157 | `lib/src/tools/shell_tool.dart:37-42` 与 `background.dart:57-65` | 重复实现 | 小型（重复代码块 ≤0） | 各自硬编码 Windows `cmd.exe /c` 与 POSIX `/bin/sh -c`，后台不感知 `shellOverride` | 重复实现 | 抽共享 `buildShellCommand(command, {shellOverride})`；验收 `dart test test/tools_test.dart` | P2 |
| 158 | `lib/src/tools/precise_edit.dart:74-85` `PreciseEditResult` | 多余抽象 | 小型（重复代码块 ≤0） | 与 `core/models.dart:165-169` `ToolResult` 字段等价且调用方手动映射（`:233-235`） | 多余抽象 | 删除 `PreciseEditResult`，`editRange` 直接返回 `ToolResult`；验收 `dart test test/subsystems_test.dart` | P2 |
| 159 | `lib/src/tools/file_tools.dart:176,209` 与 `precise_edit.dart:168` | 重复实现 | 小型（重复代码块 ≤0） | 三处各自计算换行数；Write 进度循环与 `_emitLineProgress` 重叠 | 重复实现 | 抽 `countNewLines(String)` 并复用进度约定；验收 `dart test test/tools_test.dart` | P2 |
| 160 | `lib/src/tools/precise_edit.dart:88-107,164-167` 缓存 | 隐式状态 | 小型（≤10） | 仅靠 `size+modified` 判断失效；写工具不调用 `invalidate`，同毫秒同大小改写可能读旧索引 | 隐式状态 | 写工具统一调用 `invalidate` 或改内容哈希校验；验收 `dart test test/subsystems_test.dart` | P2 |
| 161 | `lib/src/tools/background.dart:46,68,72-75` 任务表 | 隐式状态 | 小型（≤10） | `_tasks` 只增不减，`killAll` 只 kill 不清理，长会话无界增长 | 隐式状态 | 按 TTL 或最大保留数（如 20）清理，`killAll` 清空表；验收 `dart test test/features_test.dart` | P2 |
| 162 | `lib/src/tui/orchestrator_panel.dart:44-212` `buildOrchestratorPanel` | 函数长度 / 参数个数 | 小型（≤50 行 / ≤4 参） | 169 行；8 个参数；9 个局部闭包 | 过度泛化 | 拆 `_buildHeader/_buildMainCard/_buildAgentCard` 与 `_AgentCardPainter`，参数收敛为 `OrchestratorPanelSpec`；验收 `dart test test/orchestrator_test.dart` | P1 |
| 163 | `lib/src/tui/keys.dart:55-197` `KeyParser.feed` | 函数长度 / 嵌套深度 | 小型（≤50 行 / ≤3） | 143 行；最大嵌套 5；27 项转义表每次调用重建 | 绕路逻辑 | 常量表提 `static const`，拆 `_parseSgrMouse/_parseEscapeSeq/_parseControl`；验收 `dart test test/tui_test.dart test/interaction_test.dart` | P1 |
| 164 | `lib/src/tui/markdown.dart:8-138` `renderMarkdown` | 函数长度 / 嵌套深度 | 小型（≤50 行 / ≤3） | 131 行；嵌套 4；约 20 个 RegExp 每次循环重建 | 绕路逻辑 | 拆 `_renderCodeFence/_renderTable/_renderQuote/_renderListItem`，RegExp 提 `static final`；验收 `dart test test/redesign_test.dart` | P1 |
| 165 | `lib/src/tui/sixel.dart:31-144` `decodePng` | 函数长度 | 小型（≤50 行） | 114 行 | 绕路逻辑 | 拆 `_parseChunks/_unfilterScanlines/_convertToRgba`；验收 `dart test test/oauth_sixel_test.dart` | P1 |
| 166 | `lib/src/tui/sixel.dart:147-218` `encodeSixel` | 函数长度 / 嵌套深度 | 小型（≤50 行 / ≤3） | 72 行；嵌套 4；哨兵 `runChar=-1`；死参数 `maxColors` | 绕路逻辑 | 拆 `_buildPalette/_encodeBand`，用显式 `(char,len)` 状态替代哨兵，删 `maxColors`；验收 `dart test test/oauth_sixel_test.dart` | P1 |
| 167 | `lib/src/tui/modal.dart:44-138` `drawChoiceModal` | 函数长度 / 参数个数 | 小型（≤50 行 / ≤4 参） | 95 行；5 个参数 | 绕路逻辑 | 拆 `_buildDetailsRows/_buildOptionRows/_drawCenteredBox`，参数合并为 `ChoiceModalSpec` 或 `ModalLayout`；验收 `dart test test/interaction_test.dart` | P1 |
| 168 | `lib/src/tui/diff.dart:15-79` `lineDiff` | 函数长度 | 小型（≤50 行） | 65 行 | 绕路逻辑 | 提 `_lcsTable/_backtrack`，主函数 ≤40 行；验收 `dart test test/redesign_test.dart` | P1 |
| 169 | `lib/src/tui/diff.dart:110-165` `renderDiffLines` | 函数长度 / 参数个数 / 布尔开关 | 小型（≤50 行 / ≤4 参） | 56 行；7 个参数；`expand+newFile` 双 bool；`:157` 同分支三元 | 布尔开关 | 引入 `DiffRenderOptions`，删除同分支三元，下标遍历替代 `lines.indexOf`；验收 `dart test test/redesign_test.dart` | P1 |
| 170 | `lib/src/tui/modal.dart:150-253` `drawSessionPicker`/`drawModelPicker` | 重复实现 / 参数个数 | 小型（≤4 参） | 各 49/53 行、7/8 参；窗口计算/标题/高亮/页脚约 70% 相同 | 重复实现 | 抽通用 `_drawPickerList`，两处只留适配层；验收 `dart test test/interaction_test.dart test/model_listing_test.dart` | P1 |
| 171 | `lib/src/tui/thinking_overlay.dart:41-104` `drawThinkingOverlay` | 函数长度 / 参数个数 | 小型（≤50 行 / ≤4 参） | 64 行；5 个参数；按 height 1..5 级联硬编码 | 绕路逻辑 | 行组装改数据驱动，参数收敛；验收 `dart test test/subsystems_test.dart` | P1 |
| 172 | `lib/src/tui/sidebar.dart:14-68` `buildTodoSidebarLines` | 函数长度 | 小型（≤50 行） | 55 行 | 绕路逻辑 | 拆 `_layoutTodoItem`，主函数 ≤40 行；验收 `dart test test/tui_polish_test.dart` | P2 |
| 173 | `lib/src/tui/splash.dart:71-117` `_frameString` | 参数个数 / 重复实现 | 小型（≤4 参） | 47 行；7 个参数；版本号与进度条 plain/colored 两套字符串各算居中 | 重复实现 | 参数收敛进 `_SplashLayout`，只构建一次内容再包装样式；验收 `dart test test/splash_test.dart` | P2 |
| 174 | `lib/src/tui/splash.dart:119-161,171-202` `_logoLine`/`_renderLogo` | 函数长度 / 嵌套深度 | 小型（≤50 行 / ≤3） | `_logoLine` 43 行/5 参；`_renderLogo` 嵌套 4（四重 for） | 重复实现 | 无色分支独立小函数，采样循环抽 `_samplePixel`；验收 `dart test test/splash_test.dart` | P2 |
| 175 | `lib/src/tui/stats.dart:11-46` `formatSessionStats` | 参数个数 | 小型（≤4 参） | 7 个参数 | 过度泛化 | 收敛为 `StatsSnapshot` 记录或 `SessionState` 派生方法；验收 `dart test test/interaction_test.dart` | P2 |
| 176 | `lib/src/tui/modal.dart:286-316` `drawUpdateProgressModal` | 参数个数 | 小型（≤4 参） | 9 个参数 | 过度泛化 | 收敛为 `UpdateProgressSpec` 值对象；验收 `dart test test/tweaks_test.dart` | P2 |
| 177 | `lib/src/tui/orchestrator_panel.dart:29-39,64-77` | 重复实现 | 小型（重复代码块 ≤0） | 硬编码 10 个 256 色常量 + 本地样式闭包，与 `Theme` 重复；用中文文案子串判状态着色 | 重复实现 | 改用 `Theme` 语义令牌与 `OrchestratorAgentStatus` 字段判定颜色；验收 `dart test test/orchestrator_test.dart` | P2 |
| 178 | `lib/src/tui/modal.dart:181,235`、`thinking_overlay.dart:63-65` | 重复实现 | 小型（重复代码块 ≤0） | 选中行高亮 ANSI 内联手写 3 处，`modal.dart:38` `_bgChip` 未复用 | 重复实现 | 提 `Theme.highlight(String)` 统一调用；验收 `dart test test/interaction_test.dart` | P2 |
| 179 | `lib/src/tui/screen.dart:66` `Theme.strike` | 命名背离 | 小型（≤10） | 实现为 `Ansi.dim`（SGR 2）而非删除线 SGR 9 | 命名背离 | 改实现为 `\x1b[9m` 或改名 `muted/dim`；验收 `dart test test/redesign_test.dart test/tui_test.dart` | P2 |
| 180 | `lib/src/tui/keybindings.dart:68-104` `matchesSpec` | 隐式状态 | 小型（≤10） | 37 行；`char` 分支未拒绝 `event.alt=true`，`alt+a` 同时命中 `a`；`toLowerCase` 使 shift+字母不可表达 | 隐式状态 | 统一 `if (event.alt != alt) return false` 并补测试；验收 `dart test test/extras_test.dart` | P2 |
| 181 | `lib/src/tui/splash.dart:90-106` 版本号/进度条 | 重复实现 | 小型（重复代码块 ≤0） | plain/colored 两套字符串手写 ANSI；居中偏移用 `versionPlain.length` 而非显示宽度 | 重复实现 | 抽 `_center` 与样式包装，用 `displayWidth`；验收 `dart test test/splash_test.dart` | P2 |
| 182 | `lib/src/tui/app.dart:1-2224` | 单文件有效代码行 / 文件内导入数 | 小型（≤400 行 / ≤30） | 2078 有效行（超 5.2 倍）；34 条 import（>30）；单类 `TuiApp` 约 51 字段 + 63 方法、8 类职责 | 过度泛化 | **P0 阻断原因：单文件体量与聚合度导致无法安全修改/评审，是本轮 TUI 多项 P0/P1 的根因。** 按“输入、命令、弹窗、Orchestrator、渲染、生命周期”拆控制器/文件，壳类 ≤300 行；验收 `dart analyze`、`dart test` | P0 |
| 183 | `lib/src/tui/app.dart:1800-2107` `_renderNow` | 函数长度 / 嵌套深度 | 小型（≤50 行 / ≤3） | 308 行（超 6.1 倍）；嵌套 5（缩进上界 8）；读 15+ 字段、写缓存与滚动状态 | 隐式状态 | **P0 阻断原因：单函数 308 行、分支 >25，渲染逻辑不可评审。** 拆 `_drawHeader/_drawInputArea/_drawTranscript/_drawSidebar/_drawModalStack/_emitFrame`，主方法 ≤60 行；验收 `dart test test/tui_test.dart test/tui_polish_test.dart` | P0 |
| 184 | `lib/src/tui/app.dart:794-979` `_handleKey` | 函数长度 | 小型（≤50 行） | 186 行；弹窗优先级/Orchestrator/建议/编辑器四段混写 | 绕路逻辑 | **P0 阻断原因：186 行输入分派，且 888-899 与 `_submit` 重复解析命令。** 拆 `_handleModalKey/_handleOrchestratorKey/_handleSuggestionKey/_handleEditorKey`，改表驱动；验收 `dart test test/tui_test.dart test/interaction_test.dart` | P0 |
| 185 | `lib/src/tui/app.dart:1417-1558` `_handleBuiltin` | 函数长度 / 死分支 | 小型（≤50 行） | 142 行；23 个 case；含不可达 `/exit` 与 default | 过度泛化 | **P0 阻断原因：142 行命令分派且含死分支。** 按命令族拆 `_handleModelCommand/_handleModeCommand/_handleInfoCommand/_handleFileCommand` 或命令表；验收 `dart test test/tui_test.dart test/tweaks_test.dart test/subsystems_test.dart` | P0 |
| 186 | `lib/src/tui/app.dart:356-443` `_handleOrchestrator` | 函数长度 | 小型（≤50 行） | 88 行；用法帮助/开关/路由/子代理查找/愿望提交 5 件事 | 命名背离 | 拆 `_orchestratorUsage/_enableOrchestrator/_disableOrchestrator/_routeOrchestratorArg/_submitOrchestratorWish`；验收 `dart test test/orchestrator_test.dart` | P1 |
| 187 | `lib/src/tui/app.dart:1294-1349` `_updateSuggestions` | 函数长度 / 嵌套深度 | 小型（≤50 行 / ≤3） | 56 行；嵌套 5；排序/截断逻辑两处重复 | 过度泛化 | 抽 `_slashSuggestions/_fileSuggestions` 纯函数并合一排序截断；验收 `dart test test/tui_test.dart` | P1 |
| 188 | `lib/src/tui/app.dart:1360-1415` `_submit` | 函数长度 / 重复实现 | 小型（≤50 行） | 56 行；命令解析与 `_handleKey:888-899`、`_updateSuggestions:1302` 三处重复 | 重复实现 | 抽 `_resolveCommand(text) → (kind, name, args)` 三处共用，提取 `_sendToEngine`；验收 `dart test test/tui_test.dart` | P1 |
| 189 | `lib/src/tui/app.dart:1007-1059` `_handlePermissionKey` | 函数长度 / 隐式状态 | 小型（≤50 行） | 53 行；`bool? allow` + `always` 中间态手工拼装，魔数 3 | 隐式状态 | 抽 `_permissionDecision` 返回记录，用选项表替代魔数；验收 `dart test test/interaction_test.dart` | P1 |
| 190 | `lib/src/tui/transcript.dart:288-440` `TranscriptModel.apply` | 函数长度 | 小型（≤50 行） | 153 行；单 switch 覆盖 16 种事件类型；两处重复查找运行中工具 | 过度泛化 | 按事件族拆 `_applyAssistantEvent/_applyToolCall/_applyToolDelta/_applyToolResult/_applyLifecycle`，共用 `_runningTool(id)`；验收 `dart test test/tui_polish_test.dart` | P1 |
| 191 | `lib/src/tui/transcript.dart:1-797` | 单文件有效代码行 | 小型（≤400 行） | 总 797 行 / 有效 726 行 | 过度泛化 | 随 `_renderTool`/`apply` 拆分将渲染与状态模型分文件，目标 ≤400 有效行；验收 `dart analyze` | P2 |
| 192 | `lib/src/tui/transcript.dart:569-676` `_renderTool` | 函数长度 / 布尔开关 | 小型（≤50 行） | 108 行；4 参（上限）；`expandAll` 贯穿并与魔数 10000/8/30/4 耦合 | 布尔开关 | 拆 `_renderDiffTool/_renderErrorTool/_renderReadTool/_renderListTool/_renderGenericTool`，折叠上限封装 `RenderOptions`；验收 `dart test test/redesign_test.dart test/tools_test.dart` | P1 |
| 193 | `lib/src/tui/transcript.dart:205-256` `seedFromMessages` | 函数长度 | 小型（≤50 行） | 52 行；与 `apply` 重复构造 Assistant/ToolItem | 绕路逻辑 | 抽 `_assistantItemFromBlocks/_toolItemFromUse` 供两条重建路径共用；验收 `dart test test/tui_polish_test.dart` | P1 |
| 194 | `lib/src/tui/app.dart:267-298` 与 `646-675` picker 按键处理 | 重复实现 | 小型（重复代码块 ≤0） | 32/30 行，8 个 case 逐字相同仅 enter 载荷不同 | 重复实现 | 抽 `int? applyListNav(KeyEvent k, int selected, int count)` 共用；验收 `dart test test/model_listing_test.dart` | P1 |
| 195 | `lib/src/tui/app.dart:166-168,1827` `_orchActive` 双事实源 | 布尔开关 / 隐式状态 | 小型（≤10） | `_orchActive && _orchestrator != null` 出现 5 处，两字段需手工同步 | 布尔开关 | 以 `_orchestrator != null` 单一事实源替代 `_orchActive`；验收 `dart test test/orchestrator_test.dart` | P1 |
| 196 | `lib/src/tui/app.dart:1222-1226,1788-1798` 徽章拼装 | 重复实现 | 小型（重复代码块 ≤0） | 与 `_drawAgentTabs` 597/612 共 4 处重复同一高亮徽章生成 | 重复实现 | 抽 `String _chip(String label, int color)`；验收 `dart test test/redesign_test.dart` | P2 |
| 197 | `lib/src/tui/app.dart` 全文 `_dirty = true` | 隐式状态 | 小型（≤10） | 出现 58 次，变更点手工置脏，漏置即不刷新 | 隐式状态 | 引入 `_markDirty()` 或收拢 `_UiState` 观察者；验收 `dart test test/tui_test.dart test/tui_polish_test.dart` | P2 |
| 198 | `lib/src/tui/app.dart:331-354` `_submitOrchestrator` | 参数个数 / 绕路逻辑 | 小型（≤4 参） | 4 参（上限）；`unawaited` 自递归重入，`nudges` 隐式状态 | 绕路逻辑 | 改返回 `Future<void>` 并用 for 循环最多 2 次提醒；验收 `dart test test/orchestrator_test.dart` | P2 |
| 199 | `lib/src/tui/app.dart:180,1973-1981` `_transcriptCacheKey` | 隐式状态 | 小型（≤10） | 缓存键依赖字段手工字符串拼接，新增依赖易漏 | 隐式状态 | 用值对象/record 作键并固定依赖清单；验收 `dart test test/tui_polish_test.dart` | P2 |
| 200 | `lib/src/tui/app.dart:848-850,954-956,843-846` 翻页/滚轮 | 重复实现 | 小型（重复代码块 ≤0） | 翻页公式两处逐字重复；滚轮方向约定在两套方法中相反 | 重复实现 | 抽 `_pageScroll(int dir)` 并统一方向约定与注释；验收 `dart test test/tui_test.dart` | P2 |
| 201 | `lib/src/tui/app.dart:1207-1217,1229,989` | 命名背离 / 绕路逻辑 | 小型（≤10） | `_cycleMode` 借道 `_handleOrchestrator('on')`；`_handleThinkingKey` 实为 modal 按键；`_handleCtrlC` 命名与行为不一致 | 命名背离 | 直接调用 `_enableOrchestrator()`，重命名或按调用点拆分按键处理；验收 `dart test test/tui_test.dart` | P2 |
| 202 | `lib/src/tui/app.dart:714-756,462-504` `_onEvent` / `_syncAgentTranscript` | 隐式状态 | 小型（≤10） | 事件投影/权限队列构造/状态同步混写；`skippedTaskMessage` 布尔 + 游标 Map 隐式增量同步 | 隐式状态 | 拆 `_buildPermissionAsk/_applyEngineState/_seedAgentTranscript` 并明确游标不变量；验收 `dart test test/orchestrator_test.dart test/tui_polish_test.dart` | P2 |
| 203 | `lib/src/tui/transcript.dart:685-729,733-767` | 重复实现 | 小型（重复代码块 ≤0） | 流式工具预览与实时写入渲染共享截断窗口/换行/末尾行统计完全重复 | 重复实现 | 合并为 `_renderLineWindow(...)`；验收 `dart test test/redesign_test.dart test/tools_test.dart` | P2 |

## 5. 循环依赖与边界违规

| # | 依赖链 / 违规导入 | 说明 | 修复方案 |
| --- | --- | --- | --- |
| 1 | `lib/src/core/logger.dart:3` → `lib/src/context/context.dart:3-4` → `lib/src/core/events.dart` / `lib/src/core/models.dart` | 模块级循环依赖 `core ↔ context`，同时是分层违规：AGENTS.md 规定 `core` 为纯模型/事件/错误层，但 `core/logger.dart` 反向 import `context` 的 `dataHome`；工具输出：`grep -rn "import '../context" lib/src/core` 命中 `logger.dart:3`；分片 audit-core/audit-cross/audit-context 一致确认 | 将 `stateHome`/`dataHome`/`setDataHomeOverride` 下沉到独立叶子模块 `lib/src/core/paths.dart`（不依赖 core 其他文件），`context.dart` 改为 `export`/转调保持 API 不变；`logger.dart` 改 import `core/paths.dart`；复跑 `dart analyze`、`dart test`、`grep -rn "import '../context" lib/src/core`（期望无输出） |
| 2 | `lib/src/context/context.dart:5` → `lib/src/context/memory.dart:3` → `lib/src/context/context.dart` | 文件级循环依赖（context 模块内部）：`context.dart` import `memory.dart show userMemoryPath`，`memory.dart` import `context.dart show stateHome`；工具输出：`grep -n "^import" lib/src/context/*.dart`；违反 Q2.6 依赖方向/无循环约束（无边界检查配置，工具不可用，以静态 import 图枚举） | 将 `userMemoryFileName`/`userMemoryPath`/`userMemoryDir` 路径常量下沉到 `context/paths.dart` 或 `core/paths.dart`，`context.dart` 与 `memory.dart` 单向依赖该文件，桶文件补 export；复跑 `dart analyze`、`dart test test/context_test.dart` |
| 3 | `lib/src/tools/tool.dart:8` → `lib/src/tools/background.dart:8` → `lib/src/tools/tool.dart` | 文件级循环依赖（tools 模块内部）：`ToolContext.background` 需 `BackgroundManager` 类型，`background.dart` 的 `BashOutputTool`/`KillShellTool` 继承 `BaseTool`；工具输出：`grep -n "^import" lib/src/tools/*.dart`；违反 Q2.6 无循环约束 | 拆分 `background.dart`：`BackgroundTask`/`BackgroundManager`（含协议接口）移到 `background_manager.dart`，仅依赖 `core/events.dart`、`core/models.dart`、`sandbox/sandbox.dart`；`tool.dart` 只 import 新文件，`background.dart` 保留两个工具类；复跑 `dart analyze`、`dart test test/tools_test.dart` |
| 4 | `bin/1t.dart:5-20` → 16 个 `package:one_t_code/src/**` 内部路径（绕过 `lib/one_t_code.dart` 公共桶） | 边界违规：入口层直接深层导入内部实现，且 16 个文件均已被 `lib/one_t_code.dart`（行 4-76）导出；同仓 `tool/**` 统一走桶文件，策略不一致；src 内部文件移动/改名将直接打断 CLI 编译；证据：`grep -n "^import" bin/1t.dart` | 将 `bin/1t.dart:5-20` 合并为 `import 'package:one_t_code/one_t_code.dart';`（或新增 `lib/cli.dart` 导出 CLI 所需子集）；复跑 `dart analyze bin`、`dart test test/acp_test.dart` |
| 5 | `lib/src/mcp/client.dart:10` → `../tools/tool.dart`（`McpToolAdapter extends BaseTool`） | 分层边界耦合（单向、无环）：传输层直接依赖工具抽象并把远端工具包装为 `BaseTool`，使 `mcp` 同时承担协议与工具适配职责，与 `mcp` 在分层中的定位不清叠加（`AGENTS.md:30` 未列 mcp）；证据：`grep -n "tools/" lib/src/mcp/*.dart` | 将 `McpToolAdapter` 迁至 `tools/`（或 `mcp/manager.dart` 并注释单向依赖），并在 `AGENTS.md:30` 补 `mcp` 分层规则；复跑 `dart analyze`、`dart test test/mcp_test.dart` |
| 6 | `lib/src/headless/{exec.dart:5,plain.dart:5}` → `../app/bootstrap.dart`；`lib/src/app/bootstrap.dart:18` → `../providers/mock.dart` | 边界观察（单向、无环）：`headless` 依赖入口装配层 `app` 与生产装配层直接引入 `MockProvider` 测试替身，把测试缝带入生产依赖路径；证据：`grep -n "app/bootstrap\|providers/mock" lib/src/headless/*.dart lib/src/app/bootstrap.dart` | 将 `bootstrap` 抽为不依赖 TUI 的工厂/接口，`mock` 注入改为 `Provider? providerOverride`；复跑 `dart analyze`、`dart test test/headless_test.dart test/extras_test.dart` |

## 6. 已执行动作与验证

审计完成后本轮（2026-12-28）继续执行了 P0 修复、仓库工程配置补齐与 Flutter GUI 实现；下表为已执行动作与验证结果：

| # | 动作 | 位置 | 验证 / 结果 |
| --- | --- | --- | --- |
| 1 | **P0 修复：WriteTool 落盘字节损坏**（以 `\n` 结尾内容多写空行）。`WriteTool.run` 统一 `lastWriteIdx = rawLines.length - 1` | `lib/src/tools/file_tools.dart` | `dart analyze` 0 issues；`dart test` 267 通过（新增 2 用例） |
| 2 | 新增 WriteTool 回归测试：落盘字节精确断言（`'a\n'`/`'a'`/`'a\nb\n'`/`'a\nb'`/`''`/`'\n'`/`'a\n\n'`）与逐行进度回调断言 | `test/tools_test.dart` | 与上条同一轮 `dart test` 通过 |
| 3 | 补齐仓库工程配置 | `.editorconfig`、`.env.example`、`analysis_options.yaml`（strict-casts + lint 规则集）、`Makefile`（含 `gui-*` 目标）、`lefthook.yml`、`.github/workflows/ci.yml`（根包 job + Flutter `gui` job + Windows release 构建 job）、`.github/CODEOWNERS`、`.github/dependabot.yml`、`.github/pull_request_template.md`、`.github/ISSUE_TEMPLATE/{bug_report,feature_request,question}.md`、`SECURITY.md`、`CHANGELOG.md`、`docs/adr/0000-template.md`，补全 `.gitignore` | 配置存在性已核对；`analysis_options.yaml` 生效后 `dart analyze` 0 issues；`Makefile` 与 `lefthook.yml` 未在本机执行验证（无 make / 未安装 lefthook） |
| 4 | 新增 Flutter 桌面 GUI 包 `gui/`（`one_t_code_gui`）：依赖仅 `flutter` / `material_ui ^1.14.0` / `one_t_code: {path: ../}`，dev 仅 `flutter_test` / `flutter_lints`；移除模板 `cupertino_icons`；新增 `gui/analysis_options.yaml`、`gui/windows/` runner 与 `gui/README.md`、`gui/docs/README.md` | `gui/` | `flutter pub get` 退出码 0；`flutter analyze` 0 issues；`dart format --output=none --set-exit-if-changed lib test` 退出码 0；`flutter test` **458 passed**（2026-12-28 全量验收）；`flutter test --coverage`：`lib/` 行覆盖 93.1%（8481/9110），`domain + application` 96.0%（1496/1558） |
| 5 | GUI 设计令牌、架构契约、ADR 与设计稿：`gui/design/tokens.json`、`gui/docs/design/{tokens,architecture,shell,chat,composer,dialogs,orchestrator,a11y-i18n}.md`、`gui/docs/adr/0001-flutter-desktop-gui.md` | `gui/design/`、`gui/docs/` | 令牌与对比度由 `gui/test/theme/{app_tokens_test,contrast_test}.dart` 门禁（随 `flutter test` 通过） |
| 6 | GUI i18n：根包新增 `gui.*` 文案（zh/en 成对）与对应测试，GUI 经 `lib/src/l10n.dart` 的 `tr()` 引用 | `lib/src/i18n/gui_messages.dart`、`test/i18n_gui_test.dart`、`gui/lib/src/l10n.dart` | `dart analyze` 0 issues；`dart test` **273 通过**（根包测试数 265 → 267 → 273） |
| 7 | 文档更新：根 `README.md` 增加「桌面 GUI（Flutter）」章节与链接；`docs/implementation-plan.md` 追加 §14.30 | `README.md`、`docs/implementation-plan.md` | 相对 Markdown 链接目标逐一 `test -e` 校验存在 |

**未验证 / 未完成项（如实记录）**：

- 根包 `dart format --output=none --set-exit-if-changed lib bin tool test` **未基线化**：本轮实测退出码 1（108/115 文件不符合默认格式）；CI 根包 job 暂不阻断该检查，待后续统一格式化。
- `Makefile` 目标与 `lefthook.yml` 未验证：本机无 make，未安装 lefthook（未执行 `lefthook validate`/`install`/`run`）。
- `flutter build windows --release` 产物与桌面冒烟运行由 verify-build 另行记录，写本节时尚未完成；macOS/Linux 构建不支持且未验证。
- 真实 API 网络调用、真实桌面/终端人工走查、真实 MCP 与子代理全链路未执行（测试基于 `MockProvider`、`FakeEngineGateway` 与本地夹具）。

## 7. 遗留与不确定项

| # | 内容 | 原因 | 需确认人 | 登记位置（tech-debt / ADR） |
| --- | --- | --- | --- | --- |
| 1 | 第 3 节 #1 `core/state.dart:237` `prettyJson` 无引用 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-001` |
| 2 | 第 3 节 #2 `core/redact.dart:44` `Redact.applyMap` 无引用 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-002` |
| 3 | 第 3 节 #3 `core/models.dart:178` `CancelToken.whenCancelled` 无引用 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-003` |
| 4 | 第 3 节 #4 `core/errors.dart:43,49,67` 三个错误子类 0 引用（公开导出） | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-004` |
| 5 | 第 3 节 #6 `acp_server.dart:51` 死参数 `notify` | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-005` |
| 6 | 第 3 节 #7 `acp_server.dart:48` 恒 null `error` 字段 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-006` |
| 7 | 第 3 节 #8 `acp_server.dart:18` `_sink` 无注入价值 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-007` |
| 8 | 第 3 节 #9 `bootstrap.dart:208` `currentGitBranch` 零引用（公开导出） | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-008` |
| 9 | 第 3 节 #10 `bootstrap.dart:57` `sessionId` 参数无调用方 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-009` |
| 10 | 第 3 节 #11 `bootstrap.dart:64` `worktreesRootOverride` 参数无调用方 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-010` |
| 11 | 第 3 节 #12 `onboarding.dart:153` 恒等三元 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-011` |
| 12 | 第 3 节 #13 `exec.dart:47-48` 冗余 mode copyWith | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-012` |
| 13 | 第 3 节 #16 `credentials.dart:32,39` `has/remove` 仅测试使用 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-013` |
| 14 | 第 3 节 #17 `settings.dart:157` `McpServerConfig.toJson` 无调用 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-014` |
| 15 | 第 3 节 #18 `mcp_config.dart:18` 仅模块内使用 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-015` |
| 16 | 第 3 节 #19 `mcp_config.dart:7` `projectMcpDirName` 仅自用 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-016` |
| 17 | 第 3 节 #20 `settings.dart:342` maxTokens 注释与警告矛盾 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-017` |
| 18 | 第 3 节 #21 `context.dart:22` `dataHomeOverride` getter 无读取 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-018` |
| 19 | 第 3 节 #22 `project_rules.dart:3` `ProjectRule.id` 只写不读 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-019` |
| 20 | 第 3 节 #23 `memory.dart:21` `TurnMemoryInput.sessionId` 只写不读 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-020` |
| 21 | 第 3 节 #24 `context.dart:14,41` `homeDir/projectDataDirName` 仅内部使用 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-021` |
| 22 | 第 3 节 #25 context 仅内部使用的导出符号 12 个 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-022` |
| 23 | 第 3 节 #26 `engine.dart:73,97` `initialRules` 无读取 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-023` |
| 24 | 第 3 节 #27 `engine.dart:142` `outputStyle` getter 无调用 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-024` |
| 25 | 第 3 节 #28 `engine.dart:153` `settings` getter 无调用 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-025` |
| 26 | 第 3 节 #29 `engine.dart:117` `background` 公开字段仅内部使用 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-026` |
| 27 | 第 3 节 #30 `engine.dart:888,935` `counter` 永不递增 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-027` |
| 28 | 第 3 节 #32 `engine.dart:500` 恒假子条件 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-028` |
| 29 | 第 3 节 #33 `engine.dart:458` `onTurnComplete` 返回值被丢弃（待确认行为） | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-029` |
| 30 | 第 3 节 #34 `engine.dart:773-779` 两个无效果 catch | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-030` |
| 31 | 第 3 节 #35 `engine.dart:533,542` 取消路径字段未消费/用量不一致 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-031` |
| 32 | 第 3 节 #36 `engine.dart:152` 冗余 `?? true` | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-032` |
| 33 | 第 3 节 #38 `bin/1t.dart:77` 未消费 `session-id` | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-033` |
| 34 | 第 3 节 #39 `bin/1t.dart:79` 未消费 `allow-private-fetch` | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-034` |
| 35 | 第 3 节 #40 `bin/1t.dart:2` 可能冗余 `dart:async` 导入 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-035` |
| 36 | 第 3 节 #41 `bin/1t.dart:22` 公开 `version` 常量 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-036` |
| 37 | 第 3 节 #42 `make_icon.dart:211` `encodeIconPng` 实为私有类型参数 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-037` |
| 38 | 第 3 节 #43 tool/bench 内部符号公开命名 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-038` |
| 39 | 第 3 节 #44 `bin/1t.dart:192-193` 不可达 default | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-039` |
| 40 | 第 3 节 #45 `plugins.dart:15-16` `hasHooks/hasMcp` 未消费 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-040` |
| 41 | 第 3 节 #46 `hooks.dart:24` `HookEvents.notification` 未触发 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-041` |
| 42 | 第 3 节 #47 `commands.dart:6-16` `CustomCommand` 字段未读 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-042` |
| 43 | 第 3 节 #48 `commands.dart:35` `AgentDef.source` 未读 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-043` |
| 44 | 第 3 节 #49 `hooks.dart:33` `_hooksFor` 单行转发 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-044` |
| 45 | 第 3 节 #50 `commands.dart:128-132` 空 catch 与 output_styles 冗余分支 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-045` |
| 46 | 第 3 节 #51 `mcp/client.dart:418` `clientFactory` 无赋值 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-046` |
| 47 | 第 3 节 #52 `permissions.dart:164,172` `extraDangerCheck` 死字段 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-047` |
| 48 | 第 3 节 #53 `permissions.dart:16-17` `isAllowed/isDenied` 无调用 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-048` |
| 49 | 第 3 节 #54 `orchestrator.dart:74,384` `_disposers` 永空 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-049` |
| 50 | 第 3 节 #55 `permissions.dart:163,175` `resolve` 注入参数未用 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-050` |
| 51 | 第 3 节 #56 `orchestrator.dart:66,80` `_providerFactory` 仅测试使用 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-051` |
| 52 | 第 3 节 #57 `permissions.dart:45-51` `PermissionRule.fromJson` 仅测试引用 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-052` |
| 53 | 第 3 节 #58 `permissions.dart:71` `caseSensitive` 未用参数 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-053` |
| 54 | 第 3 节 #59 `orchestrator.dart:369` `cancelAll` 仅内部调用 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-054` |
| 55 | 第 3 节 #60 `http_support.dart:9-13` `HttpResponseHandle` 未使用类 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-055` |
| 56 | 第 3 节 #61 `model_catalog.dart:135` `modelCatalogSize` 无引用 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-056` |
| 57 | 第 3 节 #62 `anthropic.dart:160-164` 空 if 分支 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-057` |
| 58 | 第 3 节 #63 `anthropic.dart:105-119` `prev is String` 永假 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-058` |
| 59 | 第 3 节 #64 `store.dart:132` `legacyProjectsRoot` 无引用 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-059` |
| 60 | 第 3 节 #65 `store.dart:119` `snapshotsDir` 无引用 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-060` |
| 61 | 第 3 节 #66 `search_index.dart:52` `sessionCount` 无引用 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-061` |
| 62 | 第 3 节 #67 `store.dart:355` `restoreCheckpoint` 仅内部调用（公开导出） | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-062` |
| 63 | 第 3 节 #68 `store.dart:475` `searchableEventText` 仅内部使用（公开导出） | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-063` |
| 64 | 第 3 节 #69 `release.dart:43,96,123` 包管理清单函数仅内部调用 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-064` |
| 65 | 第 3 节 #70 `store.dart:31` `copyWith(model:)` 参数未传 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-065` |
| 66 | 第 3 节 #71 `search_index.dart:72` 不可达 `?? {}` | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-066` |
| 67 | 第 3 节 #72 `store.dart:529` 不可达 `?? meta` | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-067` |
| 68 | 第 3 节 #73 `worktree.dart:41-47` 同体三 catch | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-068` |
| 69 | 第 3 节 #74 `shell_tool.dart:83,134` `errBuf` 恒空 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-069` |
| 70 | 第 3 节 #75 `precise_edit.dart:74-85` `isError` 未读取 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-070` |
| 71 | 第 3 节 #76 `precise_edit.dart:109` `invalidate` 无调用方 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-071` |
| 72 | 第 3 节 #77 `builtin.dart:10` `preciseEditEngine` 参数生产未传 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-072` |
| 73 | 第 3 节 #78 `shell_tool.dart:14` `shellOverride` 无调用方 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-073` |
| 74 | 第 3 节 #79 `background.dart:53` `list()` 无调用 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-074` |
| 75 | 第 3 节 #80 `misc_tools.dart:86-88` 深度分支不可达（依赖宿主注入） | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-075` |
| 76 | 第 3 节 #81 `shell_tool.dart:101-107` stderr 截断标志缺失 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-076` |
| 77 | 第 3 节 #82 `input_editor.dart:16` `undoDepth` 无引用 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-077` |
| 78 | 第 3 节 #83 `screen.dart:9` `Ansi.inverse` 无引用 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-078` |
| 79 | 第 3 节 #84 `screen.dart:62` `Theme.warn` 无引用 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-079` |
| 80 | 第 3 节 #85 `screen.dart:98-106` `Screen.renderFull` 无引用 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-080` |
| 81 | 第 3 节 #86 `terminal.dart:40` `colorSupported` 无外部调用 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-081` |
| 82 | 第 3 节 #87 `sixel.dart:12-16` `pixelAt` 无引用 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-082` |
| 83 | 第 3 节 #88 `sixel.dart:147` `maxColors` 未使用参数 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-083` |
| 84 | 第 3 节 #89 `image_protocol.dart:20` kitty 分支不可达 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-084` |
| 85 | 第 3 节 #90 `image_protocol.dart:38-54` `loadImageAttachment` 仅测试使用 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-085` |
| 86 | 第 3 节 #91 `splash.dart:156-158` 空 if 块 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-086` |
| 87 | 第 3 节 #92 `diff.dart:157` 同分支三元 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-087` |
| 88 | 第 3 节 #93 `modal.dart:106` 空三元 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-088` |
| 89 | 第 3 节 #94 `width.dart:78` 冗余宽字符特判 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-089` |
| 90 | 第 3 节 #95 `app.dart:147,1881` `_mcpStatus` 从未赋值 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-090` |
| 91 | 第 3 节 #96 `app.dart:1552-1554` `/exit` 不可达 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-091` |
| 92 | 第 3 节 #98 `transcript.dart:165` `partialToolSummary` 可私有化 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-092` |
| 93 | 第 3 节 #100 `skill_commands.dart` 整文件外部无引用 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-093` |
| 94 | 第 3 节 #101 `win_console.dart` 导出外部无引用 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-094` |
| 95 | 第 3 节 #102 全库 95 个导出符号在 bin/test/tool 0 命中 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-095` |
| 96 | 第 3 节 #103 三个源文件未从桶导出 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-096` |
| 97 | 第 4 节 #3 `logger.dart:21-22` 不可达 null 检查 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-097` |
| 98 | 第 4 节 #4 `logger.dart:15-19` 二次脱敏 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-098` |
| 99 | 第 4 节 #5 `sha256.dart:4-72` `sha256Hex` 69 行 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-099` |
| 100 | 第 4 节 #6 `models.dart` 单文件导出 25 符号 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-100` |
| 101 | 第 4 节 #7 `ProviderCapabilities/ModelRequest/ThinkingLevel` 参数超限 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-101` |
| 102 | 第 4 节 #8 压缩摘要前缀字面量 3 处重复 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-102` |
| 103 | 第 4 节 #9 `redact.dart:31-41` 自定义 `$1` 解析 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-103` |
| 104 | 第 4 节 #10 `errors.dart:85-89` `asHarnessError` 命名背离 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-104` |
| 105 | 第 4 节 #12 `acp_server.dart` `session/update`/error 外壳重复 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-105` |
| 106 | 第 4 节 #14 `acp_server.dart:29` 异步 listen 未串行化 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-106` |
| 107 | 第 4 节 #15 `acp_server.dart:55-61` 静默丢弃通知 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-107` |
| 108 | 第 4 节 #16 `sandbox.dart:39-115` `detect` 77 行 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-108` |
| 109 | 第 4 节 #17 `sandbox.dart` 4 处降级构造重复 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-109` |
| 110 | 第 4 节 #18 `sandbox.dart:30-33` 同体 catch | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-110` |
| 111 | 第 4 节 #19 `sandbox.dart:48` 反斜杠未转义 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-111` |
| 112 | 第 4 节 #21 `bootstrap.dart:145-158` `completeForMemory` 闭包 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-112` |
| 113 | 第 4 节 #22 `bootstrap.dart:61` `loadMcp` 布尔透传 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-113` |
| 114 | 第 4 节 #24 `onboarding.dart` 别名与重复表达式 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-114` |
| 115 | 第 4 节 #25 `onboarding.dart` 宽度/折行工具重复 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-115` |
| 116 | 第 4 节 #27 `exec.dart:71-88` emit 重复与竞态 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-116` |
| 117 | 第 4 节 #28 `exec.dart:139` 20ms 魔数等待 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-117` |
| 118 | 第 4 节 #31 `plain.dart` `pendingPermission` 隐式状态 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-118` |
| 119 | 第 4 节 #32 headless `_short` 两处重复 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-119` |
| 120 | 第 4 节 #35 `settings.dart:393` `pj` 遮蔽 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-120` |
| 121 | 第 4 节 #36 `settings.dart:253-284` `copyWith` 7 参 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-121` |
| 122 | 第 4 节 #37 `mcp_config.dart:41-93` 53 行/嵌套 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-122` |
| 123 | 第 4 节 #38 `mcp_config.dart:26-37` 手工重建 `McpServerConfig` | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-123` |
| 124 | 第 4 节 #39 `mcp_config.dart` 结果载体重复 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-124` |
| 125 | 第 4 节 #40 `i18n.dart:7` `_override` 全局可变状态 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-125` |
| 126 | 第 4 节 #42 `settings.dart:330-339` `known` 集合重建 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-126` |
| 127 | 第 4 节 #43 `settings.dart:437` 构造后 copyWith 回填 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-127` |
| 128 | 第 4 节 #44 `context.dart:195-264` `buildSystemPrompt` 70 行/22 导出 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-128` |
| 129 | 第 4 节 #45 `context.dart:311-339` `microCompactMessages` 嵌套 4 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-129` |
| 130 | 第 4 节 #46 `context.dart:111-158` `loadMemoryFiles` 隐式状态 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-130` |
| 131 | 第 4 节 #47 `context.dart:16-31` 全局 `_dataHomeOverride` | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-131` |
| 132 | 第 4 节 #48 `context.dart` 两套加载逻辑重复 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-132` |
| 133 | 第 4 节 #49 `memory.dart:41` 与 `context.dart:45` 8000 常量重复 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-133` |
| 134 | 第 4 节 #50 context 路径计算四重入口 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-134` |
| 135 | 第 4 节 #51 `context.dart:35` `dataHome` 别名 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-135` |
| 136 | 第 4 节 #57 `engine.dart:762-805` `_diffPayloadFor` 嵌套 5 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-136` |
| 137 | 第 4 节 #58 `engine.dart:617-639` 闭包重建/魔数 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-137` |
| 138 | 第 4 节 #59 `EngineOptions` 23 参 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-138` |
| 139 | 第 4 节 #60 `engine.dart:807-815` `_emitToolResult` 5 参 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-139` |
| 140 | 第 4 节 #61 `PermissionAsk` 7 参 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-140` |
| 141 | 第 4 节 #62 `engine.dart:159-180` `restoreFrom` 嵌套 4 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-141` |
| 142 | 第 4 节 #64 `engine.dart` 取消结算三处重复与用量不一致 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-142` |
| 143 | 第 4 节 #65 `engine.dart:337,360` 重复刷新指令 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-143` |
| 144 | 第 4 节 #66 `TaskToolDepth` 与 `misc_tools.maxDepth` 重复常量 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-144` |
| 145 | 第 4 节 #70 `bin/1t.dart:127-199` `main` 73 行 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-145` |
| 146 | 第 4 节 #71 `bin/1t.dart:380-447` `_sessions` 68 行 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-146` |
| 147 | 第 4 节 #72 `bin/1t.dart` `_exec/_resume` 参数与语义不一致 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-147` |
| 148 | 第 4 节 #73 `tool/bench/perf.dart:8-141` `main` 134 行 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-148` |
| 149 | 第 4 节 #74 `tool/bench/soak.dart:12-151` `main` 140 行 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-149` |
| 150 | 第 4 节 #75 `tool/bench/run.dart:188-267` `runTask` 80 行 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-150` |
| 151 | 第 4 节 #76 `tool/bench/compare.dart` 函数超长/重复 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-151` |
| 152 | 第 4 节 #77 `tool/installer/installer.dart` `main/_install` 超长 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-152` |
| 153 | 第 4 节 #78 `installer.dart:246-269` 异常控制流 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-153` |
| 154 | 第 4 节 #79 `installer.dart:283-327` `_ensureOnPath` 三态压 bool | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-154` |
| 155 | 第 4 节 #80 `build_installer.dart:14-87` `main` 74 行 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-155` |
| 156 | 第 4 节 #81 `tool/package/release.dart:7-69` `main` 63 行 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-156` |
| 157 | 第 4 节 #82 `make_icon.dart:211-240` 嵌套 4 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-157` |
| 158 | 第 4 节 #83 `scripts/install.*` 版本硬编码/注释矛盾 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-158` |
| 159 | 第 4 节 #84 `make_icon.dart:5` 本机绝对路径注释 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-159` |
| 160 | 第 4 节 #88 `skills.dart:80-128` 注释与覆盖优先级矛盾 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-160` |
| 161 | 第 4 节 #89 `skills.dart:65-67` `byName` 每次重建 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-161` |
| 162 | 第 4 节 #90 extensions 路径/正则重复 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-162` |
| 163 | 第 4 节 #91 `hooks.dart:109-138` `splitWindowsCommand` 双状态 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-163` |
| 164 | 第 4 节 #92 `extensions/README.md` 文档漂移 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-164` |
| 165 | 第 4 节 #97 `oauth.dart:345-379` 刷新逻辑重复 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-165` |
| 166 | 第 4 节 #98 `mcp/client.dart` 错误映射/方法重复 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-166` |
| 167 | 第 4 节 #99 `oauth.dart:115-119` `codeChallengeFor` 十六进制约路 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-167` |
| 168 | 第 4 节 #100 `mcp/client.dart:355` 裸 `_uri;` | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-168` |
| 169 | 第 4 节 #101 `mcp/client.dart` `_started/_stopped` 双布尔 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-169` |
| 170 | 第 4 节 #102 mcp 构造器 7/5/5 参 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-170` |
| 171 | 第 4 节 #103 `oauth.dart:336-338` 非交互静默切换授权流 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-171` |
| 172 | 第 4 节 #104 `oauth.dart:250` 每次重建 `Random.secure()` | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-172` |
| 173 | 第 4 节 #105 `AGENTS.md:30` 分层缺 `mcp` | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-173` |
| 174 | 第 4 节 #112 `orchestrator.dart:135,138` 重复求值 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-174` |
| 175 | 第 4 节 #113 `orchestrator.dart:392-418` 删除命令正则重复 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-175` |
| 176 | 第 4 节 #114 `orchestrator.dart` worker 订阅隐式状态 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-176` |
| 177 | 第 4 节 #115 `orchestrator.dart:341-354` 串行队列隐式状态 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-177` |
| 178 | 第 4 节 #116 `permissions/README.md:6` 沙箱描述不符 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-178` |
| 179 | 第 4 节 #122 provider SSE 解析嵌套 4 层 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-179` |
| 180 | 第 4 节 #126 工具参数 JSON 解码重复 3 份 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-180` |
| 181 | 第 4 节 #127 `baseUrl` 去尾斜杠重复 6 处 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-181` |
| 182 | 第 4 节 #128 `mock.dart` 两 mock 重复 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-182` |
| 183 | 第 4 节 #129 `OverriddenProvider.listModels` 重复/多余强转 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-183` |
| 184 | 第 4 节 #130 `createProvider` 7 参 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-184` |
| 185 | 第 4 节 #131 `postJsonForStream` 5 参 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-185` |
| 186 | 第 4 节 #132 `providers/registry.dart` `_envLookup` 全局 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-186` |
| 187 | 第 4 节 #133 `openai_chat.dart:185,189` `toolBuf` 重复初始化 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-187` |
| 188 | 第 4 节 #134 `openai_chat.dart:43,51` `primary` 重赋值 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-188` |
| 189 | 第 4 节 #135 `providers/README.md` 缺 model_listing | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-189` |
| 190 | 第 4 节 #136 `sessions/store.dart` 有效 455 行 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-190` |
| 191 | 第 4 节 #137 `update/release.dart` `buildRelease` 74 行/5 参 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-191` |
| 192 | 第 4 节 #138 `release.dart` `buildHomebrewFormula` 51 行 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-192` |
| 193 | 第 4 节 #141 `update/updater.dart` 三处重复校验/客户端 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-193` |
| 194 | 第 4 节 #142 `store.dart:373-411` `rewindTo` `_dirty` 未复位 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-194` |
| 195 | 第 4 节 #143 `store.dart:209-255` `open` 嵌套 4 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-195` |
| 196 | 第 4 节 #144 `store.dart:443-472` `listSessions` 嵌套 4 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-196` |
| 197 | 第 4 节 #145 `store.dart:497-535` `searchSessions` 死回退/O(n²) | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-197` |
| 198 | 第 4 节 #146 `store.dart:172-207` `create` 6 参 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-198` |
| 199 | 第 4 节 #147 多 store 陈旧索引实例 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-199` |
| 200 | 第 4 节 #148 `update/README.md` 文档与实现不符 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-200` |
| 201 | 第 4 节 #153 `tools/tool.dart:68-131` `validateJsonSchema` 64 行 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-201` |
| 202 | 第 4 节 #154 `tools/tool.dart:11-39` `ToolContext` 11 字段 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-202` |
| 203 | 第 4 节 #155 `web_tools.dart:79-131` `WebFetchTool.run` 嵌套 4 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-203` |
| 204 | 第 4 节 #156 `file_tools.dart:446-492` `GrepTool.run` 嵌套 5 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-204` |
| 205 | 第 4 节 #157 shell 命令构造两处重复 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-205` |
| 206 | 第 4 节 #158 `PreciseEditResult` 与 `ToolResult` 重复 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-206` |
| 207 | 第 4 节 #159 换行计数三处重复 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-207` |
| 208 | 第 4 节 #160 precise_edit 缓存一致性 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-208` |
| 209 | 第 4 节 #161 `background.dart` 任务表无界增长 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-209` |
| 210 | 第 4 节 #172 `tui/sidebar.dart:14-68` 55 行 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-210` |
| 211 | 第 4 节 #173 `tui/splash.dart:71-117` `_frameString` 7 参/重复 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-211` |
| 212 | 第 4 节 #174 `splash.dart` `_logoLine/_renderLogo` 嵌套 4 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-212` |
| 213 | 第 4 节 #175 `tui/stats.dart:11-46` 7 参 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-213` |
| 214 | 第 4 节 #176 `tui/modal.dart:286-316` 9 参 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-214` |
| 215 | 第 4 节 #177 `orchestrator_panel.dart` 硬编码颜色/中文文案判定 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-215` |
| 216 | 第 4 节 #178 选中高亮内联 3 处 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-216` |
| 217 | 第 4 节 #179 `screen.dart:66` `Theme.strike` 实为 dim | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-217` |
| 218 | 第 4 节 #180 `keybindings.dart:68-104` alt 匹配不对称 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-218` |
| 219 | 第 4 节 #181 `splash.dart:90-106` plain/colored 两套字符串 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-219` |
| 220 | 第 4 节 #191 `tui/transcript.dart` 有效 726 行 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-220` |
| 221 | 第 4 节 #196 `tui/app.dart` 徽章拼装 4 处重复 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-221` |
| 222 | 第 4 节 #197 `tui/app.dart` `_dirty` 散布 58 处 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-222` |
| 223 | 第 4 节 #198 `tui/app.dart:331-354` `_submitOrchestrator` 递归/4 参 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-223` |
| 224 | 第 4 节 #199 `tui/app.dart:180,1973-1981` 缓存键字符串拼接 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-224` |
| 225 | 第 4 节 #200 `tui/app.dart` 翻页/滚轮重复与方向约定相反 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-225` |
| 226 | 第 4 节 #201 `tui/app.dart` 命名背离与借道路由 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-226` |
| 227 | 第 4 节 #202 `tui/app.dart` `_onEvent`/同步隐式状态 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-227` |
| 228 | 第 4 节 #203 `tui/transcript.dart` 流式/实时渲染窗口重复 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-228` |
| 229 | 第 2 节缺失配置：`analysis_options.yaml` 类型检查/严格模式显式化 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-229` |
| 230 | 第 2 节缺失配置：`.github/pull_request_template.md` | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-230` |
| 231 | 第 2 节缺失配置：`.github/ISSUE_TEMPLATE/*` | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-231` |
| 232 | 第 2 节缺失配置：`SECURITY.md` | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-232` |
| 233 | 第 2 节缺失配置：工具链版本声明（`pubspec.yaml` `sdk: ^3.6.0` 与 lock `>=3.13.0` 不一致，缺 `.tool-versions`） | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-233` |
| 234 | 第 2 节缺失配置：架构边界/循环依赖检查配置 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-234` |
| 235 | 第 2 节遗留文档：`docs/architecture.html` 全局 0 引用 | 需业务确认 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-235` |
| 236 | 第 2 节文档重复：`AGENTS.md` 与 `README.md` 多处重复描述 | 超出本轮范围 | 项目维护者 boxiaolanya2008 | `docs/tech-debt.md` `TD-236` |

- 说明：第 7 节 #1–#96 对应第 3 节优先级 P2 条目（95 项）与待确认条目（第 3 节 #33）；#97–#228 对应第 4 节全部 P2 条目（132 项）；#229–#236 对应第 2 节缺失配置/文档类 P2（8 项）。第 2 节仓库工程门禁 P0（缺 CI）与 P1 配置项属于本轮必须处理项，不登记技术债，仅在第 2 节列出。未核查项（专用复杂度/重复/边界工具未安装，见第 3、4 节末尾及第 8 节）为工具不可用导致，非技术债。
- 补充（2026-12-28）：本轮范围内的 P0（`lib/src/tools/file_tools.dart:176` WriteTool 落盘字节）已修复并补测；第 2 节缺失配置（CI、`.editorconfig`、`.env.example`、`analysis_options.yaml`、`Makefile`、`lefthook.yml`、`CODEOWNERS`、PR/Issue 模板、`SECURITY.md`、`CHANGELOG.md`、ADR 模板等）已补齐，其中 `.github/pull_request_template.md` / Issue 模板 / `SECURITY.md` 对应 `TD-230`–`TD-232` 已标 `done`。**本轮未处理的 P0：`lib/src/tui/app.dart` 拆分 4 项**（第 4 节 #182 单文件 2078 行、#183 `_renderNow` 308 行、#184 `_handleKey` 186 行、#185 `_handleBuiltin` 142 行）。原因：本轮用户任务为 Flutter GUI 与审计，未授权重构 TUI 大文件；拆分按 P1/P2 登记到 `docs/tech-debt.md`（`TD-220`–`TD-228` 等相关条目）延后处理，P0 阻断状态如实保留在摘要中，不因未处理而撤销。另：根包其余 72 项 P1（分布于 acp/engine/tools/tui/providers 等）未在本轮修复，保持 open；第 2 节 P1 配置项中需人工/工具链验证的 `Makefile`/`lefthook.yml` 未在本机验证（见第 6 节）。

## 8. 指标基线（供后续对比）

- 死代码项数：103（第 3 节清单条目数；来源：17 个分片 `grep -rn`/`grep -rnw` 静态引用核查汇总去重；其中可删/待确认/不可删见第 3 节“置信度”列）
- 圈复杂度超阈值函数数：2（静态可确认 >10：`lib/src/core/state.dart:120-222` `reduceEvent` ≥17、`lib/src/acp/acp_server.dart:51-171` `_handle` ≈16；来源：分片人工控制流计数 + `awk`，未安装 lizard 等工具，其余函数未逐函数仪器化）
- 认知复杂度超阈值函数数：1（静态可确认 >15：`reduceEvent` 约 20+；来源：分片人工估算 + `awk`，工具不可用）
- 超长文件 / 函数数：9 个文件 / 66 个函数（文件 >400 有效行：`lib/src/config/settings.dart` 454、`lib/src/engine/engine.dart` 931、`lib/src/tui/app.dart` 2078、`lib/src/tui/transcript.dart` 726、`lib/src/tools/file_tools.dart` 467、`lib/src/mcp/client.dart` 422、`lib/src/orchestrator/orchestrator.dart` 431、`lib/src/sessions/store.dart` 455、`bin/1t.dart` 526；函数 >50 行按第 4 节“指标”列含“函数长度”条目计 66 行；来源：`wc -l`、`grep -cvE '^\s*($|//)'`、`awk` 花括号深度统计汇总）
- 重复代码块数：58（第 4 节“模式”列含“重复实现”的条目数；来源：分片 `grep`/`awk` 归一化 5 行块与人工核对汇总，未安装 jscpd）
- 循环依赖数：3（第 5 节 #1–#3：文件级 2 + 模块级 1；来源：静态解析 `lib/src/**` 相对 `import`/`export` 有向图枚举环）
- 边界违规数：3（第 5 节 #4–#6：入口深层导入绕过桶、mcp→tools 分层耦合、headless→app/app→mock 测试缝；来源：`grep -n "^import"` 与分层清单人工核对，未配置边界检查工具）
- 测试行 / 分支覆盖率：未配置、未采集（`dart test --coverage` 未配置，无行/分支覆盖率基线；测试基线 24 个 `*_test.dart` / 265 个用例全部通过，来源：`dart test` 退出码 0 于 main@78c958d）
