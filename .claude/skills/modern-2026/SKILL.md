---
name: modern-2026
description: 强制执行的 2026 年全栈开发规范，覆盖界面设计、前端、后端、服务器、部署、GitHub/GitLab 平台、大厂编码与设计系统，外加 10 万行规模质量硬约束与语言无关配置模板。加载后第一步必须自动审计项目：检索无用代码与弯弯绕绕的代码，输出 docs/audit-report.md 与 P0/P1/P2 摘要，审计完成前不得开始用户的编码任务；不确定的版本或用法必须先查最新官方文档。Use this skill whenever a task designs, writes, reviews, refactors, deploys, or audits any code, UI, configuration, CI/CD, container, or repository setting, whenever the user asks for "modern", "latest", "2026", "当前最佳实践", "项目规范", or questions a library version or API, and even when the skill is not named explicitly.
---

# 2026 年全栈开发规范（modern-2026）

一套**强制性全栈开发规范**：从界面设计、前端、后端、服务器到部署，每个领域一份规范 + 可直接生成到项目的语言无关模板；所有平台同时受 [quality/100k-quality-spec.md](quality/100k-quality-spec.md) 的 10 万行规模质量硬约束管辖；加载后第一件事是项目自动审计。

- **执行者**：加载并执行本 skill 的 AI agent。下文"必须 / 禁止"的主语都是执行者，每节写明触发条件。
- **基线**：2026-12。文中版本号均为参考基线，**实际一律以项目锁文件与官方最新文档为准**（见 4.2）。
- **术语**：一词多义或缩写（令牌、基线、边界、分档、审计、模板、占位符等）的判定见 [glossary.md](glossary.md)。

## 1. 触发条件、优先级与冲突裁决

### 1.1 何时适用（触发条件）

满足任一条件时，执行者必须完整执行本 skill（含第 5 节步骤 0 审计）：

- 任务要设计、编写、修改、评审、重构、部署或审计任何代码、UI、配置、CI/CD、容器、基础设施或仓库设置；
- 用户提到 "modern"、"latest"、"2026"、"当前最佳实践"、"项目规范"，或询问某版本/API/库/配置是否为最新、是否可用；
- 用户未点名本 skill，但任务会产出或修改代码与项目配置——同样适用。

### 1.2 优先级（从高到低）

上一级优先于下一级；同级冲突按下列规则裁决。

1. **用户明确要求**：照做，不反复劝导。只有用户明确同意才能放宽或绕过第 3 级硬约束；执行者不得替用户推定同意。
2. **项目既有规范与锁文件版本**：按项目执行；可在回复中用一句话指出过时点与替代方案。与第 3 级冲突时按项目执行，但必须：(a) 在交付说明列出偏离项与影响；(b) 若偏离等于放宽质量硬约束（阈值、门禁、lint/类型规则、覆盖率），未经用户明确同意不得据此交付——保留第 3 级约束并请用户裁决。
3. **本 skill 的强制规则**（[quality/100k-quality-spec.md](quality/100k-quality-spec.md) 与本文件）：执行者不得自行降低、关闭或绕过任何阈值与门禁；确需豁免只按 `quality/100k-quality-spec.md` 第 12 节登记。
4. **各领域规范**（design / frontend / backend / server / deployment / platforms / bigtech / audit）：同级冲突取"更严格者"执行；通用规则（命名、评审、提交、错误处理等）以 `quality` 与 [bigtech/coding-standards.md](bigtech/coding-standards.md) 为准；领域文档声明"本文件不定义"时，到第 2 节指定的唯一来源读取，不得自行补定义。
5. **无法核实的事实**：不猜、不编造版本号或 API；必须明确写"未能核实"，并退回项目内已验证方案。

### 1.3 标记约定

- **必须 / 强制 / 禁止** = 硬约束，违反即未完成。
- **应当 / 优先** = 默认遵守；偏离须在交付说明写明理由。

## 2. 模块地图（各司其职，不重复定义）

| 模块 | 入口 | 唯一职责 | 必读规范 |
| --- | --- | --- | --- |
| 项目审计 | [audit/README.md](audit/README.md) | 加载后第一件事：检索无用代码与弯弯绕绕代码并报告 | [audit/project-audit.md](audit/project-audit.md) |
| 工程质量 | [quality/README.md](quality/README.md) | 跨平台的规模阈值、架构边界、覆盖率、门禁、DoD（最高约束） | [quality/100k-quality-spec.md](quality/100k-quality-spec.md) |
| 大厂规范 | [bigtech/README.md](bigtech/README.md) | 大厂编码规范与设计系统选型、组件规范 | [coding-standards.md](bigtech/coding-standards.md)、[frontend-design-standards.md](bigtech/frontend-design-standards.md) |
| 界面设计 | [design/README.md](design/README.md) | 设计原则、令牌体系、色彩排版、布局、可访问性、内容设计、数据可视化 | [design/ui-design.md](design/ui-design.md) |
| 前端 | [frontend/README.md](frontend/README.md) | 渲染架构、框架选型、样式实现、浏览器 API、性能、构建测试 | [frontend/standards.md](frontend/standards.md) |
| 后端 | [backend/README.md](backend/README.md) | 分层结构、API 契约、认证授权、数据层、异步任务、可观测接口 | [backend/standards.md](backend/standards.md) |
| 服务器 | [server/README.md](server/README.md) | 主机与运行时、容器、网络与边缘、系统加固、存储备份 | [server/standards.md](server/standards.md) |
| 部署 | [deployment/README.md](deployment/README.md) | CI/CD、IaC、环境、编排、数据库变更、发布回滚、可观测性、SLO、灾备、供应链、成本 | [deployment/standards.md](deployment/standards.md) |
| 代码托管平台 | [platforms/README.md](platforms/README.md) | GitHub / GitLab 的仓库规则、分支保护、CI 安全、协作流程 | [github.md](platforms/github.md)、[gitlab.md](platforms/gitlab.md) |

**边界约定**：设计令牌与可访问性底线只在 `design/ui-design.md` 定义，`bigtech/frontend-design-standards.md` 只做设计系统选型与组件规范；布局手法只在 `design` 定义，`frontend` 只写实现选型；API 契约只在 `backend` 定义；CI 门禁清单只在 `deployment` 定义；数值阈值只在 `quality` 定义。

## 3. 任务 → 必读路由

执行者开始任务前必须按表读取对应文件（路径相对本 skill 根目录）；可同时命中多行时读取所有命中行；`quality/100k-quality-spec.md` 每次必读。术语不明时先查 [glossary.md](glossary.md)。

| 任务 | 必须读取 |
| --- | --- |
| 任何任务（第一步） | `audit/project-audit.md`、`quality/100k-quality-spec.md` |
| 页面 / 组件 / 设计系统 / 令牌 | `design/ui-design.md`、`bigtech/frontend-design-standards.md`、`frontend/standards.md` |
| 前端功能 / 构建 / 性能 | `frontend/standards.md`、`design/ui-design.md`（涉及界面时） |
| 后端服务 / API / 数据库 / 队列 | `backend/standards.md` |
| Docker / Nginx / 主机 / 网络 | `server/standards.md` |
| CI / K8s / 发布 / 监控 / 备份 | `deployment/standards.md`、`server/standards.md` |
| GitHub / GitLab 配置与工作流 | `platforms/github.md` 或 `platforms/gitlab.md` |
| 写任何代码（命名/提交/评审） | `bigtech/coding-standards.md` |
| 审计后清理 / 重构 | `audit/project-audit.md`、`quality/100k-quality-spec.md` |
| 项目缺少标准配置，需要从模板生成 | 本文件第 7 节、对应模块 README 的"生成到项目的文件" |

## 4. 全局硬性规则（所有平台）

4.1 **先看项目再谈最新**：动手前必须读项目清单与锁文件（`package.json`、`pyproject.toml`、`go.mod`、`Cargo.toml`、`*.csproj`、`pom.xml`/`build.gradle.kts`、lockfile），在已锁定版本内使用该版本可用的最新写法；不顺手做无关的大规模迁移。

4.2 **不确定就查最新文档，不凭旧记忆**：涉及版本号、API 是否存在、参数签名、弃用状态、配置格式时，必须先查官方文档、Release Notes、Migration Guide、包仓库弃用标记（`npm view <pkg> version deprecated`、PyPI、pkg.go.dev、docs.rs、learn.microsoft.com）；优先本地可核实来源（`npm view`、`pip index versions`、`cargo search`、`go list -m -versions`、`go doc`、`node_modules` 中的 `.d.ts`）；查不到就明说"未能核实"，退回项目内已验证方案。

4.3 **2026 默认、避开 2019**：各领域规范的"优先采用 / 避免"清单是默认答案；禁止在新代码引入"避免"列中的 API、库、设计语言、布局手法与写法。

4.4 **标准能力优先于依赖**：语言内置、平台内置、Web 标准能覆盖的不引入第三方库；新依赖须同时满足近 12–18 个月有发布、非 archived、非 deprecated、维护活跃，以及 `quality` 第 7 节全部门槛。

4.5 **不追实验特性**：默认稳定版；草案/实验特性须确认目标运行时或浏览器支持并写明降级方案。

4.6 **质量硬约束不可绕过**：不得通过关闭 lint 规则、加 `@ts-ignore`/`# noqa`/`# type: ignore`、降低覆盖率阈值等方式绕过阈值与门禁，即使测试因此失败也不得自行豁免；确需豁免按 `quality` 第 12 节记录。

4.7 **禁止垃圾注释**：注释只解释"为什么"和约束条件，不复述代码。

4.8 **配置生成**：项目缺少平台标准配置时，按第 7 节从对应模块 `templates/` 复制生成到项目并替换全部占位符；生成后必须运行工具确认退出码为 0。模板语言无关，前端/后端的格式化、lint、类型检查、测试、边界检查配置按项目实际语言选用对应工具生成。

4.9 **持续整洁**：不新增平行实现；修改逻辑时同一 PR 删除旧代码；新增抽象须有 ≥2 个使用者，或在 ADR 中写明替换计划，二者皆无禁止新增。

## 5. 工作流程（每次任务）

执行者按顺序执行；未完成前一步不得进入下一步。

0. **第一件事：项目自动审计（强制，无条件）**。加载本 skill 后、开始任何编码任务前，执行者必须按 [audit/project-audit.md](audit/project-audit.md) 完成审计：
   - **范围**：首次进入项目 → 全量；之后 → 只复查与本次变更相关的模块；始终排除依赖目录、构建产物、生成代码、迁移文件。
   - **检索**：无用代码（死代码、未使用导出与依赖）与弯弯绕绕的代码（高复杂度、深嵌套、长函数、多余抽象、循环依赖、重复实现等八类模式）。
   - **报告**：首次审计必须按模板写入 `docs/audit-report.md`；后续审计在回复中给出摘要与报告路径。每次回复都必须给出 P0/P1/P2 数量与关键位置，每条发现附可复核证据。
   - **处理**：按优先级重构、删除仅限"可删"置信度的死代码；审计不得改变业务行为；延后项登记 `docs/tech-debt.md`；清理后门禁重新全绿、覆盖率与指标只降不升，然后才进入用户任务。
1. **路由**：按第 3 节路由表识别任务类型并读取对应必读文件；`quality` 每次必读。
2. **摸清项目与配置**：检查项目清单、锁文件与现有配置；缺失的标准配置按第 7 节从 `templates/` 生成到项目。
3. **核实不确定项**：按 4.2 查官方文档或本地类型定义；查不到就写"未能核实"。
4. **实现**：按规范实现；优先级为 标准能力 > 已安装依赖 > 维护活跃的新库；给出一个明确推荐，不罗列一堆选项。
5. **跑门禁**：格式化、lint、类型检查、测试（覆盖率）、边界检查、依赖审计、构建。任一项退出码非 0 → 修复后重跑，直至全部退出码为 0；无法修复的必须如实报告。
6. **自查与交付**：对照 `quality` 的 Definition of Done（第 13 节）与本文件第 6 节逐项自查；如实报告未通过项，不隐瞒、不美化。

## 6. 交付前总检查

- [ ] 已先执行项目审计并输出 `docs/audit-report.md` 摘要；本次改动未新增死代码、循环依赖、越界导入、无说明的新抽象。
- [ ] 涉及领域规范已读取，未引入任何"避免"列的写法。
- [ ] 未凭记忆写未验证的 API 或版本号；查不到的已明示"未能核实"。
- [ ] 质量阈值全部满足（文件/函数/复杂度/嵌套/依赖方向/覆盖率等），豁免已按 `quality` 第 12 节记录。
- [ ] 平台标准配置已生成到项目，全部 `<PLACEHOLDER>` 已替换，对应工具退出码为 0；全部门禁通过。
- [ ] 无绕过 lint/类型的注释式豁免；无垃圾注释；无调试残留。
- [ ] 测试覆盖新增与失败路径；提交信息与 PR 描述符合 `bigtech/coding-standards.md`。
- [ ] 交付说明写清：改了什么、为什么、如何验证、偏离项与未覆盖/不确定项。

## 7. 模板使用与 templates/ 清单

### 7.1 何时使用

项目缺少平台标准配置时（如仓库根缺 `.editorconfig`、`.gitignore`、`.env.example`、格式化/lint/类型检查配置、CI 工作流、`Makefile`、容器/K8s 文件、平台协作模板），执行者必须从对应模块 `templates/` 生成到项目。模板是语言无关骨架；格式化、lint、类型检查、测试与边界检查按项目实际语言选用工具。

### 7.2 默认配置生成流程（必须按顺序）

1. **读模板头部注释**：每个模板头部（`#`、HTML、YAML 注释、引用块或 JSON `$description`）的"用途 / 生成位置 / 占位符 / 规范"是唯一契约；先从中列出全部占位符与目标路径，再动手。
2. **复制到目标位置**：目标不存在 → 复制并按头部"生成位置"（或模块 README 表格）落位；目标已存在 → 只合并缺失项，保留项目已有有效配置，禁止整文件覆盖。
3. **替换所有 `<PLACEHOLDER>`**：逐个替换为项目实际值/命令；生成后不得残留 `<大写占位符>`（用 `grep -n '<[A-Z_]*>'` 类检查核对）。模板头部链接相对本 skill，复制到项目后必须改写为项目内路径或删除，不得留下悬空链接；头部明确"不是占位符"的格式语法（如 `<type>`）除外。
4. **运行工具确认退出码 0**：对每个生成的配置运行其对应工具（格式化检查、lint、类型检查、边界检查、测试、构建、`lefthook validate`、CI 本地等价命令等），必须确认退出码为 0；非 0 → 修正占位符或配置后重跑，直至为 0；无法执行的检查在交付说明写明原因与未核查项。
5. **登记新增项**：本次新增了模板时，按第 9 节同步模块 README 与本文件清单。

### 7.3 templates/ 清单索引

各模板的完整占位符列表与填写要求见模板头部注释及各模块 README（入口见第 2 节）。

| 模块 | 模板目录 | 模板文件 → 生成位置 |
| --- | --- | --- |
| audit | `audit/templates/` | `audit-report.md` → `docs/audit-report.md` |
| bigtech | `bigtech/templates/` | `tokens.dtcg.json` → `design/tokens.json`；`commit-convention.md` → 合并进 `CONTRIBUTING.md` 或 `.github/CONTRIBUTING.md` |
| deployment | `deployment/templates/` | `ci.yml` → `.github/workflows/ci.yml`；`deploy.yml` → `.github/workflows/deploy.yml`；`Makefile` → `Makefile`；`k8s-deployment.yaml` → `deploy/k8s/deployment.yaml`；`k8s-service.yaml` → `deploy/k8s/service.yaml`；`renovate.json` → `renovate.json`；`prometheus-alerts.yml` → `deploy/observability/alerts.yml` |
| platforms | `platforms/templates/github/` | `dependabot.yml` → `.github/dependabot.yml`；`workflows/codeql.yml` → `.github/workflows/codeql.yml`；`pull_request_template.md` → `.github/pull_request_template.md`；`ISSUE_TEMPLATE/bug_report.md`、`ISSUE_TEMPLATE/feature_request.md`、`ISSUE_TEMPLATE/question.md` → `.github/ISSUE_TEMPLATE/`；`SECURITY.md` → `SECURITY.md` |
| quality | `quality/templates/` | `.editorconfig` → `.editorconfig`；`.gitignore` → `.gitignore`；`.env.example` → `.env.example`；`lefthook.yml` → `lefthook.yml`；`CODEOWNERS` → `.github/CODEOWNERS`（GitLab 按 [quality/README.md](quality/README.md) 改写）；`tech-debt.md` → `docs/tech-debt.md`；`adr-template.md` → `docs/adr/0000-template.md` |
| server | `server/templates/` | `Dockerfile` → `Dockerfile`；`.dockerignore` → `.dockerignore`；`compose.yaml` → `compose.yaml`；`nginx.conf` → `deploy/nginx.conf` |

无模板目录的模块：`design` 没有 `templates/`，令牌定义按 [design/ui-design.md](design/ui-design.md) 第 2 节生成（跨工具令牌文件用 bigtech 的 `tokens.dtcg.json`）；`frontend` 与 `backend` 没有 `templates/`，配置按各自 README 的"生成到项目的文件"用项目语言工具生成，门禁骨架统一用 quality 与 deployment 的模板。

## 8. 术语表

一词多义或缩写（如"令牌""基线""边界""分档""审计""模板""占位符"）的判定以 [glossary.md](glossary.md) 为准：每条给出一句话定义与定义所在文件链接。规范正文中的明确定义优先于字面直觉。

## 9. 维护规则

- 基线日期 2026-12；版本号、平台功能、工具推荐只写参考基线，随官方文档更新，不写"当前最新"式断言；变更时同步对应模块 README、本文件第 7.3 节与 [README.md](README.md) 目录结构。
- 新增规范前必须先确定归属模块与"唯一职责"（第 2 节），避免与其他模块重复定义；跨模块引用写相对链接；改完运行链接检查确认全部相对链接有效。
- 新增模板必须是语言无关骨架，命令用 `<PLACEHOLDER>` 占位，头部注释含"用途 / 生成位置 / 占位符 / 规范"，并登记到对应模块 README 的"生成到项目"清单、本文件第 7.3 节与 README 目录结构。
