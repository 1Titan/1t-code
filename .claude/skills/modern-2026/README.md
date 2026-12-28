# modern-2026 —— 2026 年全栈开发规范（强制性）

覆盖界面设计、前端、后端、服务器、部署、代码托管平台与大厂规范的全链路开发规范；**加载后第一件事是对项目做自动审计**（无用代码与弯弯绕绕代码）；所有代码同时受 10 万行规模质量硬约束管辖；随附语言无关的配置模板，可直接生成到项目。

基线：2026-12。版本号与平台功能以项目锁文件和官方最新文档为准。

## 快速使用

1. 加载本 skill → 按 [audit/project-audit.md](audit/project-audit.md) 执行项目审计并生成 `docs/audit-report.md`（模板见 [audit/templates/audit-report.md](audit/templates/audit-report.md)）。
2. 按 `SKILL.md` 第 3 节"任务 → 必读路由"读取对应领域规范；`quality/100k-quality-spec.md` 每次必读。
3. 术语不确定时先查 [glossary.md](glossary.md)。
4. 缺失的平台标准配置从各模块 `templates/` 复制到项目并替换 `<PLACEHOLDER>`（流程见下文"模板使用流程"）。
5. 跑门禁 → 对照 DoD 自查 → 如实交付。

## 规范优先级

用户明确要求 > 项目既有规范与锁文件版本 > 本 skill 强制规则（质量硬约束不可降低门禁）> 各领域规范（冲突取更严格者）> 无法核实的事实不猜不编造。

## 模板使用流程

项目缺少平台标准配置时（仓库根缺 `.editorconfig`、`.gitignore`、`.env.example`、格式化/lint/类型检查配置、CI 工作流、`Makefile`、容器/K8s 文件、平台协作模板等），按 [SKILL.md](SKILL.md) 第 7 节顺序执行：

1. 从对应模块 `templates/` 读取模板头部注释（用途 / 生成位置 / 占位符 / 规范），列出全部占位符与目标路径。
2. 目标不存在 → 复制并按"生成位置"落位；目标已存在 → 只合并缺失项，禁止整文件覆盖。
3. 逐个替换所有 `<PLACEHOLDER>`；生成后不得残留 `<大写占位符>`（头部声明"不是占位符"的格式语法如 `<type>` 除外），模板头部相对本 skill 的链接改写为项目内路径或删除。
4. 对每个生成的配置运行对应工具确认退出码为 0；无法执行的检查在交付说明写明原因。
5. 新增模板时同步模块 README、`SKILL.md` 第 7.3 节与本文件目录结构。

## 目录结构

```
modern-2026/
├── SKILL.md                      入口：优先级、模块地图、任务路由、全局规则、工作流程、交付检查、模板清单、维护规则
├── README.md                     本文件：快速使用、优先级、模板使用流程、目录结构、边界约定
├── glossary.md                   术语表：一词多义/易混淆术语的一句话判定与定义来源
├── audit/                        第一件事：项目自动审计
│   ├── README.md
│   ├── project-audit.md          工具矩阵、死代码三级判定、弯弯绕绕代码模式、重构手法、报告格式、防止越写越乱
│   └── templates/
│       └── audit-report.md       → docs/audit-report.md
├── quality/                      最高约束：10 万行规模硬约束
│   ├── README.md
│   ├── 100k-quality-spec.md      分档阈值、架构边界、覆盖率、评审、门禁、依赖治理、安全隐私、DoD、豁免
│   └── templates/
│       ├── .editorconfig         → .editorconfig
│       ├── .env.example          → .env.example
│       ├── .gitignore            → .gitignore
│       ├── CODEOWNERS            → .github/CODEOWNERS（GitLab 按 quality/README.md 改写）
│       ├── adr-template.md       → docs/adr/0000-template.md
│       ├── lefthook.yml          → lefthook.yml
│       └── tech-debt.md          → docs/tech-debt.md
├── bigtech/                      大厂编码规范与设计系统
│   ├── README.md
│   ├── coding-standards.md       Google/Airbnb/Microsoft/Uber/Alibaba 等规范提炼、评审、提交
│   ├── frontend-design-standards.md  设计系统选型、DTCG 令牌同源、企业组件规范
│   └── templates/
│       ├── commit-convention.md  → 合并进 CONTRIBUTING.md 或 .github/CONTRIBUTING.md
│       └── tokens.dtcg.json      → design/tokens.json
├── design/                       界面设计原则唯一来源
│   ├── README.md
│   └── ui-design.md              视觉方向、三层令牌、布局响应式、组件、表单、动效、WCAG 2.2、i18n、文案、数据可视化
├── frontend/                     前端实现选型
│   ├── README.md
│   └── standards.md              渲染架构、框架、样式实现、浏览器 API、安全、Web Vitals、构建测试
├── backend/                      后端与 API 契约唯一来源
│   ├── README.md
│   └── standards.md              分层、API、认证授权、数据层、异步、可观测接口、测试
├── server/                       主机与容器
│   ├── README.md
│   ├── standards.md              运行时镜像、容器化、网络边缘、主机加固、进程、存储备份
│   └── templates/
│       ├── .dockerignore         → .dockerignore
│       ├── Dockerfile            → Dockerfile
│       ├── compose.yaml          → compose.yaml
│       └── nginx.conf            → deploy/nginx.conf
├── deployment/                   CI 门禁与运维唯一来源
│   ├── README.md
│   ├── standards.md              CI、IaC、环境、编排、数据库变更、发布回滚、可观测性、SLO、灾备、供应链、成本
│   └── templates/
│       ├── Makefile              → Makefile
│       ├── ci.yml                → .github/workflows/ci.yml
│       ├── deploy.yml            → .github/workflows/deploy.yml
│       ├── k8s-deployment.yaml   → deploy/k8s/deployment.yaml
│       ├── k8s-service.yaml      → deploy/k8s/service.yaml
│       ├── prometheus-alerts.yml → deploy/observability/alerts.yml
│       └── renovate.json         → renovate.json
└── platforms/                    代码托管平台
    ├── README.md
    ├── github.md                 Rulesets、Actions 安全、OIDC、供应链、PR/Release
    ├── gitlab.md                 受保护分支、MR、CI 安全、安全扫描
    └── templates/github/
        ├── dependabot.yml        → .github/dependabot.yml
        ├── pull_request_template.md → .github/pull_request_template.md
        ├── SECURITY.md           → SECURITY.md
        ├── ISSUE_TEMPLATE/
        │   ├── bug_report.md     → .github/ISSUE_TEMPLATE/bug_report.md
        │   ├── feature_request.md → .github/ISSUE_TEMPLATE/feature_request.md
        │   └── question.md       → .github/ISSUE_TEMPLATE/question.md
        └── workflows/
            └── codeql.yml        → .github/workflows/codeql.yml
```

`design`、`frontend`、`backend` 没有 `templates/`：设计令牌按 `design/ui-design.md` 第 2 节生成（跨工具令牌文件用 `bigtech/templates/tokens.dtcg.json`）；前端/后端的格式化、lint、类型检查、测试与边界检查配置按各自 README 的"生成到项目的文件"用项目语言工具生成，通用门禁骨架统一用 quality 与 deployment 的模板。

## 边界约定（避免重复定义）

- 设计原则、令牌、布局、可访问性、内容设计：只在 `design/ui-design.md`。
- 设计系统选型与组件规范：只在 `bigtech/frontend-design-standards.md`。
- 数值阈值、覆盖率、门禁、豁免、DoD：只在 `quality/100k-quality-spec.md`。
- CI 门禁内容与发布流程：只在 `deployment/standards.md`。
- API 契约与数据层：只在 `backend/standards.md`。
- 审计流程与报告格式：只在 `audit/project-audit.md`。
- 编码风格、评审、提交信息：只在 `bigtech/coding-standards.md`。
- 术语判定：以 `glossary.md` 索引的正文定义为准，本表与各 README 不重复定义。
