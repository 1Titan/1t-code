# quality —— 工程质量（10 万行规模硬约束，最高约束）

**定位**：所有平台通用的数值阈值、架构边界、覆盖率门禁、变更评审、豁免与 DoD 的唯一定义来源。

## 何时读取（触发条件）

满足任一条件时，必须先读本文件与 [100k-quality-spec.md](100k-quality-spec.md)：

- 加载 `modern-2026` 后开始任何任务 → 与 [audit/project-audit.md](../audit/project-audit.md) 一起作为第一步必读（见 [SKILL.md](../SKILL.md) 第 3 节）。
- 需要判断文件、符号、函数、参数、复杂度、嵌套、导入数或模块规模是否超限，或要设计目录结构与模块依赖方向 → 读取第 1、2 节。
- 要配置或调整覆盖率门槛、架构边界检查、CI 门禁、pre-commit 钩子、仓库根标准配置 → 读取第 4、6 节。
- 评估 PR 是否超过 400 行、判断是否需要写 ADR、登记技术债或申请门禁豁免 → 读取第 5、8、12 节。
- 交付前核对 Definition of Done，或与其他规范冲突需要裁决数值阈值 → 读取第 13 节；数值阈值只以本模块为准。

## 必读规范

- [100k-quality-spec.md](100k-quality-spec.md)：30 秒红线；1 规模阈值（小型 <2 万行 / 中型 2–10 万行 / 大型 ≥10 万行三档）；2 架构与模块边界；3 代码可理解性；4 测试与覆盖率门禁；5 变更规模与评审；6 配置与工程门禁；7 依赖治理；8 10 万行专项；9 安全与隐私编码；10 文档与可维护性；11 AI 辅助代码规则；12 豁免流程；13 DoD。
- 基线：2026-12；文中版本号与工具用法以项目锁文件和官方最新文档为准。

## 核心强制项

1. **阈值按当前规模档位取值，超出必须拆分**：单文件有效代码行 ≤400 / 350 / 300，单函数 ≤50 / 45 / 40 行，参数 ≤4 / 4 / 3，圈复杂度 ≤10 / 10 / 8，认知复杂度 ≤15 / 12 / 10，嵌套深度 ≤3，单文件导出符号 ≤15 / 12 / 10，文件内导入数 ≤30 / 25 / 20，单模块 ≤2 万 / 1.5 万 / 1 万行（小型 / 中型 / 大型）。确需突破 → 按第 12 节在 `docs/tech-debt.md` 登记 `EX-NNN` 豁免（规则、原因、影响范围、替代缓解措施、到期时间、负责人缺一不可）；禁止通过修改配置全局关闭规则或降低阈值来通过门禁。
2. **依赖方向单向，边界规则进 CI**：依赖方向必须为 `ui → application → domain ← infrastructure`（或项目既定等价分层）；禁止循环依赖、跨模块深层导入、越界导入；每个模块只有一个公开入口，domain 层禁止依赖框架、数据库与 HTTP；边界检查工具按语言选定（JS/TS：`eslint-plugin-boundaries` 或 `dependency-cruiser`；Python：`import-linter`；Java：ArchUnit；Go：`depguard`；.NET：架构测试），规则必须写入仓库并由 CI 阻断。
3. **覆盖率由 CI 阻断且只升不降**：核心业务逻辑行覆盖 ≥85%、分支 ≥75%（大型项目 90% / 80%）；全仓库行覆盖 ≥70%，且每次提交不得低于现有基线；禁止把 `skip`/`only` 留在主干，禁止为凑覆盖率写无断言测试，禁止跳过测试合并；bug 修复必须先写复现测试，新功能必须覆盖正常路径与失败路径。
4. **变更规模与 ADR 触发条件**：单个 PR/提交集有效变更 ≤400 行（生成代码、lockfile、迁移文件不计），超出必须拆分；出现新依赖、新服务、数据库 schema 变更、公开 API 变更、跨模块接口变更任一情况 → 必须按 [templates/adr-template.md](templates/adr-template.md) 写 `docs/adr/NNNN-title.md`；`CODEOWNERS` 必须指定模块负责人，核心目录变更必须经负责人评审；禁止自我批准绕过评审。
5. **仓库标配与本地钩子必须齐全**：仓库根目录必须具备 `.editorconfig`、`.gitignore`、`.env.example`、格式化配置、lint 配置、类型/静态检查配置、CI 工作流、依赖锁文件、Makefile 或等价任务入口；pre-commit 钩子（[templates/lefthook.yml](templates/lefthook.yml) 或等价物）必须执行格式化 + lint + 类型检查，并复用 CI 的同一套配置；禁止提交密钥、`.env`、依赖目录、构建产物与调试代码；禁止无理由的 `@ts-ignore`、`# type: ignore`、`# noqa`。

## 生成到项目的文件

`templates/` 下共 7 个模板，均为语言无关骨架；每个模板头部注释含“用途 / 生成位置 / 占位符 / 规范”四项，其中“规范：”是指向本 skill 内规范文件的相对链接（相对模板文件本身，复制到项目后不指向项目文件 → 按项目文档布局改写或删除，不得留下悬空链接）。

- 目标文件已存在 → 只合并缺失项，保留项目已有定制；目标文件不存在 → 复制并替换全部占位符与 `<...>`。
- 生成后 → 运行对应工具确认退出码为 0（例如 `lefthook validate`、`lefthook install`，格式化/lint/类型检查按项目语言执行）。

| 模板文件（全部位于 `templates/`） | 生成到项目 | 头部占位符 | 约束与说明 |
| --- | --- | --- | --- |
| [`.editorconfig`](templates/.editorconfig) | 仓库根 `.editorconfig` | 无（按项目语言在末尾追加 `[*.ext]` 覆盖段；注释只能独占一行） | 对齐 EditorConfig 规范 0.17.2；`max_line_length` 不是 0.17.2 规范键，仅部分编辑器读取，必须与项目格式化行宽一致，不适用时写 `unset` |
| [`.gitignore`](templates/.gitignore) | 仓库根 `.gitignore` | 无（按项目语言与工具链追加模式） | 锁文件必须提交，不得加入本文件；`.env` 及所有变体忽略，`.env.example` 必须提交 |
| [`.env.example`](templates/.env.example) | 仓库根 `.env.example` | `<PROJECT_ENV_VARS>` | 按项目配置 schema 逐项追加，每项上方注释写“用途；必填/可选；取值范围或默认值；是否敏感”；键名全大写、不得重复；禁止写入真实密钥、令牌或个人数据；配置项规范见 [backend/standards.md](../backend/standards.md) |
| [`lefthook.yml`](templates/lefthook.yml) | 仓库根 `lefthook.yml`（或等价 git 钩子配置） | `<SOURCE_FILE_GLOB>`、`<FORMAT_WRITE_COMMAND>`、`<LINT_COMMAND>`、`<TYPECHECK_COMMAND>`、`<SECRET_SCAN_COMMAND>` | `pre-commit` 先执行格式化并以 `stage_fixed: true` 回写暂存区，再并行执行 lint、类型检查、密钥扫描；使用 `jobs`、`group`、`glob_matcher: doublestar` 配置项，按 lefthook 当前官方文档校验（2026-12 最新版本 2.3.3）；命令必须与 CI 同一套配置 |
| [`CODEOWNERS`](templates/CODEOWNERS) | GitHub：`.github/CODEOWNERS`（或仓库根 `CODEOWNERS`）；GitLab：根 `CODEOWNERS` 或 `.gitlab/CODEOWNERS`，按 GitLab 语法改写 | `<ORG>`、`<USERNAME>` | 模板按 GitHub 语法与路径编写；平台路径差异与语法差异见下方 |
| [`tech-debt.md`](templates/tech-debt.md) | `docs/tech-debt.md` | 示例行中的 `<PATH>`、`<CONTENT>`、`<IMPACT>`、`<PLAN>`、`<OWNER>`、`<RULE_AND_LOCATION>`、`<REASON>`、`<SCOPE>`、`<MITIGATION>` 及 `YYYY-MM-DD` | 技术债（`TD-NNN`）与门禁豁免（`EX-NNN`）的唯一台账；每条必须有负责人与到期日期；ID 单调递增、关闭不复用；无记录的 `TODO` 与豁免视为违规 |
| [`adr-template.md`](templates/adr-template.md) | `docs/adr/0000-template.md`（写新 ADR 时复制为 `docs/adr/NNNN-title.md`） | `NNNN`、`YYYY-MM-DD`、`<标题>`、`<决策人>`、`<咨询对象>`、`<知会对象>` 及正文全部 `<...>` | 章节与字段对齐 MADR 4.0.0（2024-09-17 发布）：Context and Problem Statement、Decision Drivers、Considered Options、Decision Outcome（含 Consequences、Confirmation）、Pros and Cons of the Options、More Information；元数据写在正文列表而非 YAML front matter，并在“后果”下增加“迁移与回滚”一项 |

### CODEOWNERS 平台差异（必须按托管平台处理）

- **GitHub**：查找顺序为 `.github/CODEOWNERS` → 仓库根 `CODEOWNERS` → `docs/CODEOWNERS`，只用第一个找到的文件（模板头部“生成位置”为 `.github/CODEOWNERS`）。规则语义：最后一个匹配模式生效，默认 `*` 规则必须写在最前，越具体的规则越靠下；不支持 `!` 取反、`[ ]` 字符范围和 `\#` 转义；路径区分大小写；同一模式的多个负责人必须写在同一行；被指定的用户/团队必须对仓库有显式写权限；语法错误的行整行忽略；文件必须小于 3 MB。
- **GitLab**：查找顺序为 `./CODEOWNERS` → `./docs/CODEOWNERS` → `./.gitlab/CODEOWNERS`，只用第一个找到的文件（与 GitHub 顺序不同，`docs/` 优先于 `.gitlab/`）。把模板用于 GitLab 时必须改写：支持 `[Section]` 分组、`^[Section]` 可选审批段、`[Section][N]` 指定审批数、段标题行写该段默认负责人、`@@<role>` 角色与邮箱；每个段内最后一个匹配生效；路径改为 GitLab 对应文件（自保护改为 `/.gitlab/CODEOWNERS` 或所选位置，`.github/workflows/` 改为 `.gitlab-ci.yml` 与 `.gitlab/`）；GitLab 按目标分支读取 CODEOWNERS，无匹配规则的文件不要求 Code Owner 审批，需要全覆盖时在文件顶部写 `* @<default-owner>`；Code Owners 审批属 GitLab Premium / Ultimate 功能。
- 两个平台都必须把 `<ORG>`、`<USERNAME>` 替换为真实存在的团队/用户，并确认其对仓库有写权限。

## 关联模块与边界

- 审计流程、死代码判定与报告格式：[../audit/project-audit.md](../audit/project-audit.md)、[../audit/README.md](../audit/README.md)；审计延后项登记到 `docs/tech-debt.md`。
- 编码风格、提交信息与评审文化：[../bigtech/coding-standards.md](../bigtech/coding-standards.md)、[../bigtech/README.md](../bigtech/README.md)（只引用本模块阈值，不重复定义）。
- CI 门禁清单与实现：[../deployment/standards.md](../deployment/standards.md)；平台 Rulesets、受保护分支与 CODEOWNERS 强制评审：[../platforms/github.md](../platforms/github.md)、[../platforms/gitlab.md](../platforms/gitlab.md)。
- 环境变量与 12-factor 配置约定：[../backend/standards.md](../backend/standards.md)；配置 schema 启动校验：[../deployment/standards.md](../deployment/standards.md) 第 3 节；设计令牌与可访问性底线：[../design/ui-design.md](../design/ui-design.md)。
- 边界：本模块只定义数值阈值、门禁、豁免与 DoD；审计流程只在 audit，编码风格只在 bigtech，CI 门禁内容只在 deployment，设计令牌只在 design。
