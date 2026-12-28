# backend —— 后端（分层架构、API 契约、认证授权、数据层、异步任务、可观测接口）

**定位**：服务端实现规范；API 契约与数据层规则的唯一定义来源。

## 何时读取（触发条件）

- 任务涉及服务端服务、API 端点/契约、认证授权、数据模型/迁移/查询/事务/缓存、队列/定时任务/外部集成、日志/指标/追踪/健康检查/优雅关闭、服务端测试中的任一项 → 必须读本文件与 [standards.md](standards.md)。
- 任务涉及项目结构、目录分层或模块边界 → 读 [standards.md](standards.md) 第 2 节，并按 [100k-quality-spec.md](../quality/100k-quality-spec.md) 第 2 节配置边界检查工具。
- 任务涉及 CI、部署、K8s、备份 → 追加读取 [deployment/standards.md](../deployment/standards.md)；涉及主机、容器与网络 → 追加读取 [server/standards.md](../server/standards.md)。
- 任务只涉及界面设计或客户端实现 → 不读本模块，改读 [design/README.md](../design/README.md) 或 [frontend/README.md](../frontend/README.md)。

## 必读规范

- [standards.md](standards.md)：语言与运行时、项目结构、API 设计、认证授权与安全、数据层、异步任务与集成、可观测性与运维接口、测试、交付前自查。
- [100k-quality-spec.md](../quality/100k-quality-spec.md)：规模阈值、模块边界、覆盖率门槛、安全与隐私编码、DoD。
- [deployment/standards.md](../deployment/standards.md)：CI 门禁清单、部署与回滚、可观测性运维。
- [server/standards.md](../server/standards.md)：主机与运行时、容器、网络与边缘。

## 核心强制项

1. **分层依赖单向**：`入口/路由 → 应用/用例 → 领域 ← 基础设施`；目录按业务领域组织为 `modules/<feature>/`，每个模块自含路由、用例、领域、数据访问、测试与 `README.md`；依赖方向必须由边界检查工具在 CI 中强制，出现循环依赖即未完成。
2. **契约与错误**：输入输出必须在边界用 schema 校验；错误响应必须遵循 RFC 9457 Problem Details，禁止返回堆栈，禁止用 200 返回错误体；列表接口必须游标分页，写操作必须支持 `Idempotency-Key`。
3. **认证授权不可自研**：认证必须用 OAuth 2.1/OIDC 成熟库或 Passkeys；授权必须在服务端逐请求校验并默认拒绝，必须做对象级权限检查（防 IDOR）；密码哈希用 Argon2id 或 bcrypt；密钥禁止进代码、日志与错误响应。
4. **数据层硬规则**：所有查询必须参数化；生产禁止 `SELECT *`、N+1、循环内查询；schema 变更必须走可回滚迁移，生产禁止自动同步 schema；事务短小且禁止事务内网络调用；时间以 `timestamptz` 存 UTC，金额用最小单位整数或十进制。
5. **弹性与可观测**：所有外部调用必须配置超时、取消与重试上限；后台任务必须幂等、可重试并接入死信队列；服务必须输出结构化 JSON 日志、RED 指标、OpenTelemetry 追踪与分离的 `/health/live`、`/health/ready`，并处理 SIGTERM 优雅关闭；测试必须覆盖正常路径与失败路径。

## 生成到项目的文件

本模块无固定模板（避免绑定语言）。条件：项目缺少下列任一配置 → 动作：按项目实际语言与框架生成并配置对应工具，版本以项目锁文件为准（2026-12 核实基线：uv 0.14、Ruff 0.17、ty 1.5（PyPI 标记 Production/Stable）或 pyright 1.1、import-linter 2.18、golangci-lint `depguard`、ArchUnit 1.5、dependency-cruiser 18.9、Biome 2.6、ESLint 10.17 flat config）：

- 依赖清单、锁文件、工具链版本声明：Python 用 `uv` + `pyproject.toml` + `uv.lock` + `.python-version`；JS/TS 用 `packageManager` + 锁文件；Go 用 `go.mod`/`go.sum`；Rust 用 `Cargo.toml`/`Cargo.lock`；Java 用 `pom.xml`/`build.gradle.kts` + wrapper；.NET 用 `*.csproj` + 锁文件。
- 格式化、lint、类型检查/静态分析配置（开启严格模式并进 CI）：Python 用 Ruff（格式化 + lint）+ ty 或 pyright；JS/TS 用 Biome 或 ESLint flat config + `tsc` 严格模式；Go 用 `gofmt` + golangci-lint；Java 用 Spotless/Checkstyle；.NET 用 `dotnet format` + analyzers。
- 架构边界检查配置：Python `import-linter`；Go `depguard`（golangci-lint 内置）；Java `ArchUnit`；JS/TS `dependency-cruiser` 或 `eslint-plugin-boundaries`；.NET 架构测试；其他语言用等价依赖检查工具。
- 测试配置与覆盖率门槛：单元、集成（真实依赖或 Testcontainers 类方案）、契约、E2E 与失败路径测试；覆盖率门槛按 [100k-quality-spec.md](../quality/100k-quality-spec.md) 执行（核心层行 ≥ 85% / 分支 ≥ 75%，全仓行 ≥ 70%；大型项目核心层 90% / 80%）。
- 环境变量示例与启动时 schema 校验：从 [.env.example](../quality/templates/.env.example) 生成 `.env.example` 并列出全部配置项；应用启动时按 schema 校验，缺失或非法即启动失败。
- 通用门禁骨架：从 [quality/templates/](../quality/templates/)（`.editorconfig`、`lefthook.yml` 等）与 [deployment/templates/](../deployment/templates/)（`Makefile`、`ci.yml`）生成；`Makefile` 的 `boundaries` 目标填入上面的边界检查命令。
- 生成后动作：依次执行格式化检查、lint、类型检查、边界检查、测试（含覆盖率）、构建，退出码必须为 0。

## 关联模块与边界

- API 契约、数据层规则、认证授权细则 → 只在本模块 [standards.md](standards.md) 定义；前端只按契约消费。
- 数值阈值（文件/函数/复杂度/覆盖率/变更规模）、边界检查工具要求与 DoD → 只在 [100k-quality-spec.md](../quality/100k-quality-spec.md) 定义。
- CI 门禁清单、发布回滚、可观测性运维（日志/指标/追踪/告警/SLO）→ 见 [deployment/standards.md](../deployment/standards.md)。
- 主机、容器镜像、网络与边缘 → 见 [server/standards.md](../server/standards.md)；编码风格与提交规范 → 见 [coding-standards.md](../bigtech/coding-standards.md)。
