# 审计分片：仓库级配置与工程门禁

- 范围：仓库根配置与门禁（`pubspec.yaml`、`pubspec.lock`、`.gitignore`、`README.md`、`AGENTS.md`、`docs/implementation-plan.md`、`docs/BENCHMARKS.md`、`docs/architecture.html`、`scripts/`、`tool/**`、`test/**` 结构、`git ls-files` 清单），以及 `modern-2026` 标准配置模板对照；不审计 `lib/src/**` 内部逻辑（由各模块分片负责）。
- 审计人：audit-config-repo
- 日期：2026-12-28
- 审计类型：首次全量（增量：本分片）

## 模块概况

- 仓库文件数：`git ls-files` 共 268 个跟踪文件；Dart 源文件合计 113 个（`lib/` + `bin/` + `tool/` + `test/`），`dart format` 可枚举到 113 个。
- 目录结构：`lib/src/` 下 18 个模块目录（acp/app/config/context/core/engine/extensions/headless/i18n/mcp/orchestrator/permissions/providers/sandbox/sessions/tools/tui/update），每个都有 README.md（18/18）；另有 `bin/1t.dart`、`tool/bench|installer|package/`、`scripts/install.{sh,ps1}`、`assets/icon/`、`test/`、`docs/`、`.claude/`、`.agents/`。
- 语言/运行时版本（来源文件）：
  - Dart SDK：`pubspec.yaml` 声明 `environment.sdk: ^3.6.0`；`pubspec.lock` 解析 `sdks.dart: ">=3.13.0 <4.0.0"`；本机实测 `dart --version` = 3.14.5 stable。
  - 版本不一致：声明下限 ^3.6.0 低于锁文件实际下限 >=3.13.0（由 `test 1.34.0` 等传递依赖拉动）；见下方配置缺失/问题清单。
- 依赖清单（`pubspec.yaml` 全文 10 行）：无 `dependencies:` 字段（即零运行时依赖）；`dev_dependencies:` 仅 `test: ^1.25.0`（锁文件解析 `test 1.34.0`，另有 analyzer 14.8.0 等传递依赖）。与 `AGENTS.md` "零第三方运行时依赖（只用 dart: 标准库），dev 依赖仅 test" 一致，**未发现违反**。
- 入口/公开导出：
  - `bin/1t.dart`（526 有效行）：CLI/TUI 入口、子命令。
  - `lib/one_t_code.dart`：公共导出（模块分片细查）。
  - `scripts/install.sh`、`scripts/install.ps1`：安装脚本。
  - `tool/bench/{run,perf,compare,soak}.dart`、`tool/installer/installer.dart`、`tool/package/{build_installer,make_icon,release}.dart`：开发/发布工具入口。
  - 无服务端常驻进程入口（ACP 由 `bin/1t.dart` 子命令启动）；无 `Makefile` 等价任务入口。
- 依赖的本项目模块：本分片不涉及（仅配置/门禁）。

## 1. 死代码候选

| # | 文件:行号 / 符号 | 类型 | 置信度（可删/待确认/不可删） | 证据（全局搜索命令与结论） | 建议动作 | 优先级（P0/P1/P2/无） |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `docs/architecture.html`（682 行，41.7 KB，未跟踪? 否，已跟踪） | 文档/遗留资产 | 待确认（中置信） | `grep -rn "architecture.html" . --exclude-dir=.git --exclude-dir=.dart_tool --exclude-dir=build --exclude-dir=dist` 无任何命中；`README.md` 链接的是 `docs/implementation-plan.md`、`docs/BENCHMARKS.md`、`LICENSE`，未链接本文件 | 仅报告，不删。若保留建议在 README 增加链接或改名为说明文档；否则登记 TD 待确认（无引用但可能是对外交付的架构图） | P2 |

## 2. 复杂代码与八类模式命中

本分片审查配置/文档类文本，不统计源码复杂度指标（由各模块分片负责）。配置/文档层面观察：

| # | 位置（文件:起止行） | 指标 | 实测数值 | 模式（多余抽象/绕路逻辑/布尔开关/隐式状态/过度泛化/重复实现/死分支/命名背离） | 重构建议 | 优先级 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `docs/architecture.html:1-682` | 无引用文档 | 682 行、41,684 字节；全局 0 引用 | 死分支/遗留残留（疑似旧版"HTML 全景架构图"产物，`docs/implementation-plan.md` §3.2 明确"移动端或 Web 界面"为非目标） | 仅报告不删；由负责人确认是否归档或在 README 引用 | P2 |
| 2 | `AGENTS.md` 与 `README.md` 多处重复描述目录/约束（如安装步骤、`.1t-code` 路径、提交签名） | 文档重复 | 两份文档各自维护同一事实 | 重复实现 | 保持单一来源：AGENTS.md 只留工程规则，README 引用安装/配置章节；非本轮必须 | P2 |

阈值（小型项目档位）：单文件有效代码行 ≤400；单函数 ≤50；参数 ≤4；圈复杂度 ≤10；认知复杂度 ≤15；嵌套深度 ≤3；文件内导入数 ≤30；单文件导出符号 ≤15。（源码侧由各模块分片实测。）

## 3. 循环依赖与边界违规

不涉及（本分片不审 `lib/**` 导入图；由各模块分片与汇总阶段核查）。仓库级配置侧观察：无边界检查工具配置、无 lint 配置文件接入 CI（见下节）。

## 仓库配置缺失清单

对照 `modern-2026/audit/project-audit.md` 2.3 与 `modern-2026/quality/100k-quality-spec.md` Q6.1（仓库根必备配置）逐项核对：

| # | 配置项 | 状态 | modern-2026 模板路径 | 需替换的占位符 / 说明 | 优先级 |
| --- | --- | --- | --- | --- | --- |
| 1 | `.editorconfig` | **缺失** | `.claude/skills/modern-2026/quality/templates/.editorconfig` | `<MAX_LINE_LENGTH>`（按项目格式化器行宽，Dart 默认 80；删除无 Python/Go 的 `[*.py]`、`[*.go]` 段） | P1 |
| 2 | `.gitignore` | **存在但不完整**（6 行，仅 `build/ .dart_tool/ .packages .1t/settings.local.json *.log dist/`） | 同上 `.gitignore` 模板 | 无占位符；缺口：未忽略 `.env` / `.env.*`（模板要求 `git check-ignore -q .env` 退出码 0）、无编辑器/IDE 临时文件、无覆盖 `coverage/`、`.1t-code/` 本地配置等；模板要求"锁文件必须提交"，`pubspec.lock` 已跟踪，合规 | P1 |
| 3 | `.env.example` | **缺失** | `quality/templates/.env.example` | `<PROJECT_ENV_VARS>`。代码实际读取的环境变量（`grep` 汇总）：`ANTHROPIC_API_KEY`、`OPENAI_API_KEY`、`ONE_T_API_KEY`、`ONE_T_BASE_URL`、`ONE_T_MODEL`、`ONE_T_PROVIDER`、`ONE_T_HOME`、`ONE_T_LANG`、`ONE_T_MAX_TURNS`、`ONE_T_NO_SPLASH`、`ONE_T_NO_UPDATE_CHECK`、`ONE_T_NO_COLOR`、`ONE_T_SEARCH_URL`、`ONE_T_UPDATE_URL`、`ONE_T_INSTALL_HOME`、`ONE_T_SETUP_DIR`、`CLAUDE_BIN`、`CLAUDE_ARGS`、`CODEX_BIN`、`CODEX_ARGS`（另系统变量 `PATH`/`PATHEXT`/`HOME`/`USERPROFILE`/`NO_COLOR` 不属应用配置项）。模板示例段（APP_ENV/APP_PORT/DATABASE_URL 等）需整段删除替换 | P1 |
| 4 | 格式化配置 | **仅 tool 默认**：无独立配置文件，`dart format` 用 SDK 默认（80 列）。实测 `dart format --output=none --set-exit-if-changed lib bin tool test` **退出码 1**：113 文件中 106 个会被格式化 | Dart 生态无独立模板（由 `.editorconfig` 的 `max_line_length` 对齐） | 需明确采用 `dart format` 并让全仓通过（或建基线），与 CI 同一命令 | P1 |
| 5 | lint 配置 `analysis_options.yaml` | **缺失** | skill 的 `quality/templates/` 无 Dart 专用模板（仅通用 7 个文件） | 需新建；当前 `dart analyze` 仅跑默认 analyzer 无 lint 规则集（零额外依赖约束下不能加 `lints`/`flutter_lints`，可写内联 `analyzer.errors`/`linter.rules` 或经评审允许新增 dev 依赖）；对应 Q6.1/Q6.2 | P1 |
| 6 | 类型/静态检查配置 | **存在（隐式）**：`dart analyze` 无需配置文件即运行，实测 `No issues found!` 退出码 0 | — | 建议通过第 5 项 `analysis_options.yaml` 显式固化（`strict-casts`/`strict-raw-types` 等），并在 CI 固定 | P2 |
| 7 | CI 工作流 `.github/workflows/ci.yml` | **缺失**（无 `.github/` 目录） | `.claude/skills/modern-2026/deployment/templates/ci.yml`（另有 `platforms/templates/github/workflows/codeql.yml`） | 占位符：`<SETUP_TOOLCHAIN_AT_PINNED_VERSION_COMMAND>`、`<INSTALL_FROZEN_LOCKFILE_COMMAND>`、`<FORMAT_CHECK_COMMAND>`、`<LINT_COMMAND>`、`<TYPECHECK_COMMAND>`、`<BOUNDARY_CHECK_COMMAND>`、`<TEST_WITH_COVERAGE_COMMAND>`、`<DEPENDENCY_AUDIT_COMMAND>`、`<SECRET_SCAN_COMMAND>`、`<BUILD_COMMAND>`、`<ARTIFACT_SCAN_COMMAND>`、`<E2E_TEST_COMMAND>`、`<A11Y_TEST_COMMAND>` | P0（Q6.2 要求 11 项门禁全进 CI 阻断；无 CI 即无任何自动门禁） |
| 8 | Makefile / 等价任务入口 | **缺失** | `.claude/skills/modern-2026/deployment/templates/Makefile` | 占位符：`<INSTALL_FROZEN_LOCKFILE_COMMAND>`、`<FORMAT_WRITE_COMMAND>`、`<FORMAT_CHECK_COMMAND>`、`<LINT_COMMAND>`、`<TYPECHECK_COMMAND>`、`<BOUNDARY_CHECK_COMMAND>`、`<TEST_WITH_COVERAGE_COMMAND>`、`<E2E_TEST_COMMAND>`、`<DEPENDENCY_AUDIT_COMMAND>`、`<SECRET_SCAN_COMMAND>`、`<BUILD_COMMAND>`；Dart 项目对应 `dart pub get` / `dart format` / `dart analyze` / `dart test --coverage` / `dart compile exe` | P1 |
| 9 | `lefthook.yml`（本地提交钩子） | **缺失** | `.claude/skills/modern-2026/quality/templates/lefthook.yml` | 占位符：`<SOURCE_FILE_GLOB>`、`<FORMAT_WRITE_COMMAND>`、`<LINT_COMMAND>`、`<TYPECHECK_COMMAND>`、`<SECRET_SCAN_COMMAND>`（`min_version: 2.0.4`） | P1 |
| 10 | `docs/tech-debt.md` | **缺失** | `.claude/skills/modern-2026/quality/templates/tech-debt.md` | 占位符：`<PATH>`、`<CONTENT>`、`<IMPACT>`、`<PLAN>`、`<OWNER>`、`<RULE_AND_LOCATION>`、`<REASON>`、`<SCOPE>`、`<MITIGATION>`；首次使用需删除示例行 | P1 |
| 11 | `docs/adr/` | **缺失**（无目录） | `.claude/skills/modern-2026/quality/templates/adr-template.md` | 占位符：`<TITLE>`、`<DECISION_MAKERS>`、`<CONSULTED>`、`<INFORMED>`、`<CONTEXT>`、`<DRIVER>`、`<OPTION_A>`、`<OPTION_B>`、`<JUSTIFICATION>`、`<POSITIVE_CONSEQUENCE>`、`<NEGATIVE_CONSEQUENCE>`、`<MIGRATION_AND_ROLLBACK>`、`<CONFIRMATION>`、`<OPTION_A_DESCRIPTION>`、`<OPTION_A_PRO>`、`<OPTION_A_NEUTRAL>`、`<OPTION_A_CON>`、`<OPTION_B_DESCRIPTION>`、`<OPTION_B_PRO>`、`<OPTION_B_NEUTRAL>`、`<OPTION_B_CON>`、`<MORE_INFO>`；另 `NNNN`、`YYYY-MM-DD`、`ADR-NNNN` | P1 |
| 12 | `.github/CODEOWNERS` | **缺失** | `.claude/skills/modern-2026/quality/templates/CODEOWNERS` | 占位符：`<ORG>`（本仓库 owner 为 `1Titan`）、`<USERNAME>`（贡献者 `boxiaolanya2008`）；模板中 `/src/domain/` 等分层路径需改为本项目实际目录（`lib/src/*`、`bin/`、`tool/`、`docs/adr/`、`.github/workflows/`） | P1 |
| 13 | `.github/dependabot.yml` | **缺失** | `.claude/skills/modern-2026/platforms/templates/github/dependabot.yml`（与 `deployment/templates/renovate.json` 二选一） | `<PACKAGE_ECOSYSTEM>`：Dart 项目填 `pub`（可另加 `github-actions`）；`renovate.json` 模板无占位符 | P1 |
| 14 | `.github/pull_request_template.md` | **缺失** | `.claude/skills/modern-2026/platforms/templates/github/pull_request_template.md` | `<ISSUE_NUMBER>`（创建 PR 时替换，无 Issue 删该行） | P2 |
| 15 | `.github/ISSUE_TEMPLATE/*` | **缺失** | `.claude/skills/modern-2026/platforms/templates/github/ISSUE_TEMPLATE/{bug_report,feature_request,question}.md` | 按模板直接复制 | P2 |
| 16 | `SECURITY.md` | **缺失** | `.claude/skills/modern-2026/platforms/templates/github/SECURITY.md` | `<SECURITY_EMAIL>`、`<SLA_DAYS>` | P2 |
| 17 | `CHANGELOG.md` | **缺失** | skill 中无专用模板（Q10.5 要求变更日志 + 语义化版本） | 当前只有根目录 `manifest.json` 的 `notes` 字段与 git tag 记录（v0.3.0）；需补 `CHANGELOG.md` 并补历史 0.2.0 → 0.3.0 条目 | P1 |
| 18 | 工具链版本声明（`.tool-versions` / `pubspec.yaml` 精确 SDK） | **部分缺失/不一致**：仅有 `pubspec.yaml` `sdk: ^3.6.0`，无 `.tool-versions` 或 CI 固定版本 | Q6.5 | `pubspec.lock` 要求 `>=3.13.0`，与本机 3.14.5；建议将约束改为 `^3.13.0`（或按 CI 镜像固定版本）并补 `.tool-versions` 写 `dart 3.14.5` | P2 |
| 19 | 边界/循环依赖检查配置（`dart` 等价工具或 custom_lint 规则） | **缺失** | Q2.6 "其他语言：等价依赖检查工具" | 需在 CI 加依赖方向/循环检查（可用仓库内脚本或 `dart` analyzer 插件，不引入运行依赖） | P2 |

其他核对结果：

- `CLAUDE.md` 内容为 `@../AGENTS.md`，符合 `AGENTS.md` 启动协议第 2 条。
- `pubspec.lock` 已提交，符合 `.gitignore` 模板"锁文件必须提交"。
- 已跟踪文件中未发现 `build/`、`dist/`、`.dart_tool/`、`*.exe`、`*.log`、`.env` 等应忽略产物（`git ls-files | grep -E '^(build|dist|\.dart_tool)/|\.log$|\.env$|\.exe$'` 无输出）。
- 源码中 `grep -rn "TODO" lib bin tool --include='*.dart'` 仅命中 `lib/src/tui/sidebar.dart:6,12` 的中文注释"右侧 TODO 侧边栏"（业务概念，非待办标记），无违规无主 TODO。
- `test/` 中未发现 `skip:` / `only:` 标记（`grep -rnE '(skip:|, only:|^\s*skip\()' test` 无输出）。
- `README.md` 含定位、特性、安装、快速开始、配置、自动更新、协议；缺架构总览（Q8.2 四类内容中的"架构总览/模块地图"：仅链接 `docs/implementation-plan.md` 与 `docs/BENCHMARKS.md`，未给出模块地图）；每个 `lib/src/<module>/README.md` 18/18 都存在。
- `docs/architecture.html` 全局无引用（见第 1 节）。
- `lib/src/mcp/oauth.dart` 与 `test/interaction_test.dart` 中出现的 `.html` 字符串与 `docs/architecture.html` 无关（OAuth/测试载荷）。

## 规模与测试统计

### 有效代码行（近似 SLOC，口径：非空且不以 `//` 开头，未剔除块注释/行尾注释，略高于 cloc nloc）

| 范围 | 文件数 | 有效行（近似） | 原始 wc -l |
| --- | --- | --- | --- |
| `lib/`（含 `lib/one_t_code.dart`）+ `bin/` + `tool/` | 86 | **17,974** | 20,003 |
| 其中 `lib/src/**` 18 模块 | — | 15,732（各模块合计） | — |
| 其中 `bin/1t.dart` | 1 | 526 | 约 570 |
| 其中 `tool/**`（8 文件） | 8 | 1,642 | 1,801 |
| `test/**`（不计入规模档位） | 27（24 测试 + 1 helper + 2 fixtures） | — | 7,038 |

- **规模档位结论：小型（<2 万行）成立**。按近似 SLOC 17,974 行，距 2 万行档位线余量约 2,026 行（约 10%）；若按标准 cloc 剔除块注释后实际更低，仍属小型。需注意 `lib/src/tui` 单模块约 5,431 行（小档单模块上限 2 万行，未超），但 `lib/src/tui/app.dart` 2,224 行、`lib/src/engine/engine.dart` 1,035 行等单文件已远超小档 400 行阈值（源码超限项由各模块分片量化）。
- 最接近档位线的是测试与工具增行，建议在 CI 中加入 SLOC 统计并锁定档位（Q0.1 要求 CI 或报告输出总行数与档位）。

### 测试统计

- 测试文件：`test/*_test.dart` **24 个**（不是 26 个；`test/` 下共 27 个 `.dart`：24 测试 + `helpers.dart` + `fixtures/{fake_mcp_server,hook_block}.dart`）。
- 用例数：`grep -rhoE "\btest\(" test --include='*.dart' | wc -l` = **266**；其中 1 处为 `test/acp_test.dart:32` 的 `if (test(m)) return m;`（非用例声明），实际用例 **265 个**；与 `dart test` 实测 `+265: All tests passed!` 一致。`group(` 计数 69。
- 源码内无 `skip` / `only`。

| 测试文件 | 用例数 | 覆盖范围简述 |
| --- | --- | --- |
| `test/acp_test.dart` | 2 | ACP 服务端 initialize → session/new → session/prompt 协议流程 |
| `test/context_test.dart` | 18 | Settings 分层加载、扩展发现、记忆文件分层（~/.1t-code/1t.md）、旧路径隔离 |
| `test/core_test.dart` | 7 | 核心事件模型序列化往返、reducer 消息/工具结果/用量 |
| `test/engine_test.dart` | 17 | Engine 简单回复事件顺序、工具循环、审批、状态与用量 |
| `test/extras_test.dart` | 9 | 自更新（版本比较/校验/替换）、键位配置、输入编辑器撤销、plain REPL |
| `test/features_test.dart` | 18 | 日志脱敏与 SHA-256、全文索引、后台任务、git worktree 隔离 |
| `test/headless_test.dart` | 7 | `exec` headless text/json 输出、摘要与事件列表 |
| `test/interaction_test.dart` | 9 | 鼠标滚轮 SGR 解析、权限说明、选择弹窗、/stats 统计 |
| `test/mcp_test.dart` | 1 | MCP stdio 连接、工具发现、调用、失败路径 |
| `test/model_listing_test.dart` | 5 | OpenAI 兼容/Anthropic/Responses `/models` 获取、分页、404 回退、模型选择器 |
| `test/oauth_sixel_test.dart` | 9 | Sixel/PNG 解码、MCP OAuth 流程 |
| `test/onboarding_test.dart` | 8 | 本地凭据存储、首次运行配置向导（各 provider 写 settings/credentials） |
| `test/orchestrator_test.dart` | 9 | Orchestrator 提示词、主代理派发子代理、权限转发、侧边面板渲染/命中/点击 |
| `test/permissions_test.dart` | 13 | 默认策略只读放行、acceptEdits、auto、路径边界等权限规则 |
| `test/providers_test.dart` | 14 | Anthropic Messages、OpenAI Responses、Chat Completions 流式解析、SSE、错误映射 |
| `test/redesign_test.dart` | 13 | Markdown/Diff 渲染、auto 模式与工作区提示词、Transcript 展示 |
| `test/release_test.dart` | 2 | `buildRelease` 产物/sha256/清单，更新检查与下载进度 |
| `test/sessions_test.dart` | 8 | 会话事件追加/重放/元数据/标题、session 路径规范 |
| `test/splash_test.dart` | 2 | 启动画面元素顺序、ANSI truecolor 与进度 |
| `test/subsystems_test.dart` | 39 | 思考挡位与 JSON 映射、/thinking 组件、项目指令注入、Skill 命令化、记忆后台静默等子系统 |
| `test/tools_test.dart` | 17 | Write/Read/Edit/Glob/Grep/Bash 等工具行为与错误返回 |
| `test/tui_polish_test.dart` | 11 | 会话恢复回填、运行中 dispose、思考展示、TODO 侧边栏 |
| `test/tui_test.dart` | 18 | 显示宽度、KeyParser、InputEditor、Screen/FrameRenderer |
| `test/tweaks_test.dart` | 10 | 移除输出 token 上限、工具输出预览折叠、/resume 选择器、弹窗边框对齐 |

- 覆盖面观察：单元/集成（本地 HttpServer + MockProvider）较完整；**缺少**覆盖率采集与门槛（`dart test --coverage` 未配置）、无 E2E 类测试、无契约测试与失败路径的系统性统计（Q4.1/Q4.2）。`test/subsystems_test.dart` 单文件 39 个用例、54,556 字节，明显偏大（测试不计入规模指标，但可读性偏弱）。

### 基线门禁实测

| 门禁项 | 命令 | 退出码 | 结果 |
| --- | --- | --- | --- |
| 静态分析 | `dart analyze` | 0 | 通过（No issues found!） |
| 单元/集成测试 | `dart test` | 0 | 通过（+265 All tests passed!，stderr 有 2 条无害配置警告：fixtures 中 unknownField/maxTokens 被忽略） |
| 格式化检查 | `dart format --output=none --set-exit-if-changed lib bin tool test` | **1** | 失败：113 文件中 106 个未按默认格式化（`dart format` 与构建/测试基线未对齐） |
| lint | `analysis_options.yaml` 不存在 | — | 未配置（无 lint 规则集，仅有 analyzer 默认错误） |
| 覆盖率 | `dart test --coverage` | — | 未配置 |
| 架构边界/循环依赖 | 无配置 | — | 未配置 |
| CI | `.github/workflows/ci.yml` 不存在 | — | 未配置 |
| 提交前钩子 | `lefthook.yml` 不存在 | — | 未配置 |
| 任务入口 | `Makefile` 不存在 | — | 未配置 |
| 依赖审计/密钥扫描/制品扫描 | 无配置 | — | 未配置 |

## 4. 未核查项

- `lib/src/**` 内部源码复杂度、死代码、循环依赖：由其他分片负责，本分片未复查。
- `docs/architecture.html` 的视觉/内容正确性未逐行审读，仅确认全局无引用与页面主题。
- `test/` 测试质量/断言强度未逐用例审读，仅统计用例数与覆盖面。
- `.claude/skills/**` 与 `.agents/**` 的跟踪内容不属于项目源码，未审计。
- 工作区中未跟踪的 `gui/` 目录（非本分片产出，未被任何跟踪文件引用）未审计。

## 5. 分片结论

- P0：**1 项**（#7 缺少 `.github/workflows/ci.yml`，Q6.2 要求的 11 项阻断门禁全部未进 CI）。
- P1：**12 项**（#1 `.editorconfig` 缺失、#2 `.gitignore` 不完整、#3 `.env.example` 缺失、#4 全仓格式化未对齐（106/113 文件）、#5 `analysis_options.yaml` 缺失、#8 Makefile 缺失、#9 `lefthook.yml` 缺失、#10 `docs/tech-debt.md` 缺失、#11 `docs/adr/` 缺失、#12 `.github/CODEOWNERS` 缺失、#13 `.github/dependabot.yml` 缺失、#17 `CHANGELOG.md` 缺失）。
- P2：**8 项**（#6 类型检查配置显式化、#14 PR 模板、#15 ISSUE 模板、#16 `SECURITY.md`、#18 工具链版本约束、#19 边界检查配置；另第 1 节 `docs/architecture.html` 无引用待确认、第 2 节 AGENTS.md/README.md 文档重复）。
- 合计：P0 1 项；P1 12 项；P2 8 项。
- 关键位置：仓库根无 `.github/`、`.editorconfig`、`.env.example`、`analysis_options.yaml`、`Makefile`、`lefthook.yml`、`docs/tech-debt.md`、`docs/adr/`、`CHANGELOG.md`；`pubspec.yaml` 仅有 dev `test` 依赖；`dart analyze` 通过、`dart test` 265 用例通过、`dart format` 检查失败；规模约 17,974 行（小型档位成立，余量约 10%）；测试 24 个文件 / 265 用例；`docs/architecture.html` 全局 0 引用，仅报告未删。
