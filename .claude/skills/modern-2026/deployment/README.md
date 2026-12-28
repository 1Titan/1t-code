# deployment —— 部署与运维（CI/CD、IaC、编排、发布回滚、可观测性、SLO、灾备、供应链、成本）

**定位**：CI 门禁清单与发布运维规范（CI/CD、IaC、环境管理、编排、数据库变更、发布策略与回滚、可观测性、SLO 与事件响应、灾难恢复、供应链安全、成本治理）的唯一定义来源；`templates/` 下 7 个语言无关模板是参考实现。

## 何时读取（触发条件）

- 任务涉及 CI 工作流、Makefile 门禁入口、镜像构建与发布流水线、K8s 清单、Prometheus 告警、依赖自动更新（Renovate）、IaC、环境、数据库迁移、发布回滚、SLO、灾备或成本中的任一项 → 必须读本文件与 [standards.md](standards.md)。
- 任务要新增或修改 `Makefile`、`.github/workflows/ci.yml`、`.github/workflows/deploy.yml`、`deploy/k8s/*.yaml`、`deploy/observability/alerts.yml` 或 `renovate.json` → 先读 [standards.md](standards.md) 对应章节，再按本文件“生成到项目的文件”落位并替换全部占位符，最后执行验证命令；退出码非 0 不得交付。
- 任务涉及 Dockerfile、Compose、Nginx、主机加固或存储备份 → 不读本模块的容器模板，改读 [server/README.md](../server/README.md) 与 [server/standards.md](../server/standards.md)。
- 任务涉及 GitHub/GitLab 仓库规则、分支保护、平台自有模板（dependabot、codeql、PR/Issue 模板、SECURITY）→ 改读 [platforms/README.md](../platforms/README.md)；依赖更新在 Dependabot 与 Renovate 间二选一，选 Renovate 时用本模块的 [renovate.json](templates/renovate.json)。
- 任务只涉及界面、前端或应用内 API 契约 → 不读本模块，改读 [design/README.md](../design/README.md)、[frontend/README.md](../frontend/README.md) 或 [backend/README.md](../backend/README.md)。

## 必读规范

- [standards.md](standards.md)：30 秒红线；1 持续集成（强制门禁）；2 基础设施即代码；3 环境管理；4 编排与运行时平台；5 数据库与数据变更；6 发布策略与回滚；7 可观测性；8 SLO 与事件响应；9 灾难恢复；10 供应链与制品安全；11 成本与资源治理；12 交付前自查。
- [server/standards.md](../server/standards.md)：镜像编写、反向代理与 TLS、主机加固、进程托管、存储与备份。
- [platforms/github.md](../platforms/github.md)、[platforms/gitlab.md](../platforms/gitlab.md)：工作流权限、Action 固定 SHA、OIDC、环境与分支保护。
- [100k-quality-spec.md](../quality/100k-quality-spec.md)：覆盖率、变更行数等数值阈值、豁免流程与 DoD；[quality/README.md](../quality/README.md) 中的仓库标配配置。
- [templates/](templates/)：7 个模板，占位符完整清单在各自头部注释。

## 核心强制项

1. **CI 门禁（本模块是唯一来源）**：格式化、lint、类型/静态检查、单元与集成测试、覆盖率门槛（只升不降）、架构边界、构建、依赖审计、密钥扫描、制品扫描任一失败 → CI 必须阻断合并；流水线分两段：`quality` job 按“格式化 → lint → 类型/静态 → 架构边界 → 测试与覆盖率 → 依赖审计 → 密钥扫描 → 构建 → 制品扫描”执行，通过后 `e2e` job 执行 E2E 与可访问性审计；job 硬超时为质量 15 分钟、E2E/部署 20 分钟、构建 30 分钟；顶层 `permissions: contents: read`，仅对需要写的 job 提升；第三方 Action 必须固定完整 commit SHA 并注释版本；禁止 `continue-on-error: true`、`write-all`、跳过 CI 合并、个人机器构建生产制品。
2. **制品与发布**：制品只构建一次，按 dev → staging → production 逐级晋级；生产部署必须引用 `@sha256:<digest>`，禁止可变标签；版本用 SemVer `vMAJOR.MINOR.PATCH` 标签触发 `deploy.yml`；构建必须产出 SBOM，并用 Trivy 等扫描 HIGH/CRITICAL（失败即阻断）后生成构建溯源 attestation；每次发布必须有已演练的回滚方案；面向外部用户且处于营收/核心链路（登录、支付、下单、核心 API）的服务必须金丝雀发布（初始 1%–5%，每阶段观察 ≥10 分钟，按 5% → 25% → 50% → 100% 放量，超阈值自动回滚）；破坏性变更提前至少一个发布周期公告；禁止周五 15:00 后（团队时区）的高危发布，团队另有发布窗口规定的从其规定，但仍必须可回滚。
3. **编排与 K8s**：每个长期运行工作负载必须配置 `resources.requests/limits`、`startupProbe`/`readinessProbe`/`livenessProbe`（readiness 走 `/health/ready`，liveness/startup 走 `/health/live`）、非 root `securityContext`（`runAsNonRoot: true`、`readOnlyRootFilesystem: true`、`allowPrivilegeEscalation: false`、`capabilities.drop: ["ALL"]`、Pod 级 `seccompProfile.type: RuntimeDefault`；集群支持 AppArmor 时必须补 `appArmorProfile.type: RuntimeDefault`）、PDB、跨 `topology.kubernetes.io/zone` 与 `kubernetes.io/hostname` 的 `topologySpreadConstraints`、NetworkPolicy 默认拒绝入站并另附按实际流量放行的允许规则、`terminationGracePeriodSeconds` 与 `preStop`；7 天内 ≥20% 的时间 CPU 或内存利用率高于 requests 的 70% 或低于 30% → 必须配置 `HorizontalPodAutoscaler` 并设 `minReplicas`/`maxReplicas`，静态流量服务在服务 README 写明不配理由；禁止 `kubectl edit` 手改生产、禁止 `:latest` 镜像、禁止密钥放 ConfigMap。
4. **数据变更**：迁移必须版本化、评审并由流水线执行；生产迁移前必须备份或快照，并提供回滚或前滚修复方案；向后兼容顺序为“加列/加表 → 发布新代码 → 回填 → 确认无旧代码后删旧列/旧表”；发布窗口内禁止执行预计锁表 >5 秒或阻塞 >100 并发请求的操作；大数据回填每批 ≤1000 行或 ≤1 秒。
5. **可观测性与告警**：日志必须为结构化 JSON 并输出到 stdout/stderr，禁止记录密钥与个人敏感信息；指标必须覆盖 RED + 资源使用 + 业务关键指标，`/health/live` 与 `/health/ready` 分离；追踪必须用 OpenTelemetry（OTLP 导出、W3C `traceparent` 传播，默认 head 采样 ≤10%，错误与慢请求 100%）；每条告警必须有阈值、分级（critical/warning）、`team` 归属与 runbook URL；`alerts.yml` 的 6 条告警（`ErrorBudgetFastBurn`、`ErrorBudgetMediumBurn`、`ErrorBudgetSlowBurn`、`HighLatencyP95`、`TargetDown`、`ContainerMemoryNearLimit`）及其双窗口阈值不得删减：99.9% SLO（错误预算 0.001，30 天窗口）下燃烧率 14.4x（1h 与 5m，critical）、6x（6h 与 30m，critical）、1x（3d 与 6h，warning），P95 延迟超阈值 10 分钟（warning），采集目标不可达 2 分钟（critical），容器内存工作集 > limit 的 90% 持续 10 分钟（warning）；燃烧率参数出自 Google SRE Workbook 表 5-8（`prometheus-alerts.yml` 头部注释写作“表 5-9”与 [standards.md](standards.md) 第 7 节及原文不一致，以表 5-8 为准，改动模板时同步修正）。
6. **环境、密钥与供应链**：必须具备 dev/staging/production 三层环境；配置走环境变量，`.env.example` 必须提交、`.env` 禁止提交，应用启动时按 schema 校验配置；生产关闭调试模式；密钥存入密钥管理服务并默认 ≤90 天轮换；基础镜像至少每月重建一次，基础镜像安全补丁发布后 7 天内重建；漏洞修复时限 Critical/High 7 天、Medium 30 天、Low 90 天。

## 生成到项目的文件

`deployment/templates/` 共 7 个文件（无隐藏文件，已按 `ls -la` 核对）。模板头部注释统一给出“用途 / 生成到 / 占位符 / 规范”，但**未单列适用版本与生成后验证命令**（`renovate.json` 头部“占位符：无”）；下表与下文补齐适用版本与验证命令。

生成规则（按顺序执行）：

- 条件：目标文件不存在 → 动作：复制到“生成到项目”列位置；条件：目标文件已存在 → 动作：只合并缺失项，保留项目已有有效配置，禁止整文件覆盖。
- 条件：模板含 `<PLACEHOLDER>` → 动作：替换为项目实际命令或取值；替换后执行 `grep -n '<[A-Z_]*>' <目标文件>` 确认无残留。
- 条件：复制到项目后头部“规范：../standards.md”（`deploy.yml` 另有 `../../platforms/github.md`）不再指向项目文件 → 动作：改写为项目内路径或删除，不得留下悬空链接；`renovate.json` 的 `$schema` 指向官方 schema，保留。
- 条件：替换完成 → 动作：执行“生成后验证”命令，退出码必须为 0；环境不具备（无集群、无 Docker、无法联网安装校验工具）→ 动作：在交付说明写明未执行的检查与未核查项。

| 模板（`templates/`） | 生成到项目 | 头部占位符（数量） | 适用版本 / 前提 |
| --- | --- | --- | --- |
| [`Makefile`](templates/Makefile) | `Makefile` | 11 个：`<INSTALL_FROZEN_LOCKFILE_COMMAND>`、`<FORMAT_WRITE_COMMAND>`、`<FORMAT_CHECK_COMMAND>`、`<LINT_COMMAND>`、`<TYPECHECK_COMMAND>`、`<BOUNDARY_CHECK_COMMAND>`、`<TEST_WITH_COVERAGE_COMMAND>`、`<E2E_TEST_COMMAND>`、`<DEPENDENCY_AUDIT_COMMAND>`、`<SECRET_SCAN_COMMAND>`、`<BUILD_COMMAND>` | GNU Make + bash（`SHELL := /bin/bash`），默认目标 `verify`；目标清单：`install`、`format`、`format-check`、`lint`、`typecheck`、`boundaries`、`test`、`e2e`、`audit`、`secret-scan`、`build`、`verify`（`verify` 不含 `e2e`） |
| [`ci.yml`](templates/ci.yml) | `.github/workflows/ci.yml` | 13 个：`<SETUP_TOOLCHAIN_AT_PINNED_VERSION_COMMAND>`、`<INSTALL_FROZEN_LOCKFILE_COMMAND>`、`<FORMAT_CHECK_COMMAND>`、`<LINT_COMMAND>`、`<TYPECHECK_COMMAND>`、`<BOUNDARY_CHECK_COMMAND>`、`<TEST_WITH_COVERAGE_COMMAND>`、`<DEPENDENCY_AUDIT_COMMAND>`、`<SECRET_SCAN_COMMAND>`、`<BUILD_COMMAND>`、`<ARTIFACT_SCAN_COMMAND>`、`<E2E_TEST_COMMAND>`、`<A11Y_TEST_COMMAND>` | GitHub Actions；`runs-on: ubuntu-26.04`（GitHub 托管 runner 标签，已核实可用）；`actions/checkout` 固定 `3d3c42e5aac5ba805825da76410c181273ba90b1`（v7.0.1）；`quality` 15 分钟、`e2e` 20 分钟；`pull_request` 与 `push: main` 触发；`concurrency` 取消过期运行 |
| [`deploy.yml`](templates/deploy.yml) | `.github/workflows/deploy.yml` | 2 个：`<DEPLOY_COMMAND_USING_IAC_OR_PLATFORM_CLI>`、`<POST_DEPLOY_HEALTH_CHECK_COMMAND>` | GitHub Actions；`v*` 标签触发；`ubuntu-26.04`；固定 SHA 的 Action：`actions/checkout` v7.0.1（`3d3c42e5…`）、`docker/setup-buildx-action` v4.4.1（`f87e5991…`）、`docker/login-action` v4.8.0（`8aa5831f…`）、`docker/metadata-action` v6.2.0（`dc802804…`）、`docker/build-push-action` v7.4.0（`c3c9e263…`）、`aquasecurity/trivy-action` v0.36.0（`ed142fd0…`）、`actions/attest` v4.2.2（`1e69f48a…`）；`build-and-push` job 需 `packages: write`、`id-token: write`、`attestations: write`、`artifact-metadata: write`；`deploy` job 绑定 `environment: production`（需先在仓库 Settings → Environments 建好并配置评审人/保护分支） |
| [`k8s-deployment.yaml`](templates/k8s-deployment.yaml) | `deploy/k8s/deployment.yaml` | 6 个：`<APP_NAME>`、`<IMAGE_REPOSITORY>`、`<IMAGE_DIGEST>`、`<CONTAINER_PORT>`、`<CONFIG_MAP_NAME>`、`<SECRET_NAME>` | Kubernetes 1.30+ 且在官方支持窗口内（2026-12 核对为 1.36–1.38）；`apps/v1` Deployment；Pod 级 `seccompProfile` 已启用；集群支持 AppArmor 时必须在容器 `securityContext` 补 `appArmorProfile.type: RuntimeDefault` |
| [`k8s-service.yaml`](templates/k8s-service.yaml) | `deploy/k8s/service.yaml` | 2 个：`<APP_NAME>`、`<SERVICE_PORT>` | Kubernetes 1.30+；`v1` Service、`policy/v1` PodDisruptionBudget、`networking.k8s.io/v1` NetworkPolicy；`<APP_NAME>` 必须与 deployment 同名 |
| [`prometheus-alerts.yml`](templates/prometheus-alerts.yml) | `deploy/observability/alerts.yml` | 5 个：`<SERVICE_NAME>`、`<SLO_ERROR_BUDGET_RATIO>`、`<LATENCY_SLO_THRESHOLD_SECONDS>`、`<RUNBOOK_BASE_URL>`、`<OWNER_TEAM>` | Prometheus 规则文件（`groups`/`rules`，用 `promtool check rules` 校验）；依赖应用暴露 `http_requests_total{job,status,...}`、`http_request_duration_seconds_bucket{job,...}` 以及 cAdvisor 的 `container_memory_working_set_bytes`、`container_spec_memory_limit_bytes` |
| [`renovate.json`](templates/renovate.json) | `renovate.json`（仓库根目录） | 无（头部写明“占位符：无”） | Renovate（`$schema` 指向 `https://docs.renovatebot.com/renovate-schema.json`，`extends: ["config:recommended"]`）；适用于 GitHub 与 GitLab；与 Dependabot 二选一（[platforms/README.md](../platforms/README.md)） |

### 逐模板：取值约束与生成后验证

- **`Makefile`**：每个占位符填一条与 CI 完全相同的命令（CI 与本地复用同一套配置）；`boundaries` 填项目语言的边界检查命令（见 [backend/README.md](../backend/README.md)、[frontend/README.md](../frontend/README.md)）；安装命令必须使用冻结锁文件（如 `npm ci`、`uv sync --frozen`、`go mod download`）；`<SECRET_SCAN_COMMAND>` 填密钥扫描工具命令且不得返回 0 掩盖命中。
  - 验证：`make verify` 与 `make e2e` 退出码均为 0；任一步失败先修正占位符或配置再重跑。
- **`ci.yml`**：<SETUP_TOOLCHAIN_AT_PINNED_VERSION_COMMAND> 固定工具链版本并与运行时声明一致（[server/standards.md](../server/standards.md) 第 2.3 节）；不得新增 `continue-on-error: true` 或删除步骤；`<A11Y_TEST_COMMAND>` 为可访问性自动扫描（axe 类）；`<ARTIFACT_SCAN_COMMAND>` 为构建产物漏洞扫描（如 Trivy fs）；Action 注释中的版本号与 SHA 必须成对更新。
  - 验证：`actionlint .github/workflows/ci.yml` 退出码为 0（未安装 actionlint 时用 `npx --yes prettier --check .github/workflows/ci.yml` 至少校验 YAML）；提交后在 Actions 页确认 `quality` 与 `e2e` 两个 job 均被执行且无 `continue-on-error`。
- **`deploy.yml`**：`<DEPLOY_COMMAND_USING_IAC_OR_PLATFORM_CLI>` 必须使用 `IMAGE` 环境变量（即 `ghcr.io/<owner>/<repo>@<digest>`）部署，禁止改用可变标签；`<POST_DEPLOY_HEALTH_CHECK_COMMAND>` 必须检查部署后的健康端点并在失败时返回非 0；`registry` 默认 `ghcr.io`，换仓库时同步改 `env.REGISTRY` 与登录用户名；云凭据走 OIDC（`id-token: write`），禁止长期云密钥。
  - 验证：`actionlint .github/workflows/deploy.yml` 退出码为 0；推送 `v*` 标签后 `build-and-push`（推送 + Trivy HIGH/CRITICAL 阻断 + attestation）与 `deploy`（production 环境审批 + 部署 + 健康验证）均成功。
- **`k8s-deployment.yaml`**：`<IMAGE_REPOSITORY>` 填不含摘要的镜像仓库地址，`<IMAGE_DIGEST>` 填部署版本镜像的 sha256 摘要（不带 `sha256:` 前缀）；`<CONTAINER_PORT>` 与 Dockerfile `<PORT>`、Service `<SERVICE_PORT>` 一致；`runAsUser`/`runAsGroup`/`fsGroup` 为 1001，必须与镜像 `USER` 的 UID/GID 一致；探针路径 `/health/live`、`/health/ready` 必须由应用提供；`<CONFIG_MAP_NAME>` 与 `<SECRET_NAME>` 指向已存在对象，密钥不得写入 ConfigMap。
  - 验证：`kubectl apply --dry-run=server -f deploy/k8s/deployment.yaml`（无集群时 `kubectl apply --dry-run=client -f deploy/k8s/deployment.yaml`）退出码为 0；部署后 `kubectl rollout status deployment/<APP_NAME>` 成功，`kubectl get pod -l app.kubernetes.io/name=<APP_NAME> -o jsonpath='{range .items[*]}{.status.containerStatuses[0].ready}{"\n"}{end}'` 全部为 `true`。
- **`k8s-service.yaml`**：包含 Service、PodDisruptionBudget 与默认拒绝入站的 NetworkPolicy（`ingress: []`）；生成后必须按实际流量补一条允许规则（例如来自 ingress 控制器命名空间的 Ingress），否则服务不可达。
  - 验证：`kubectl apply --dry-run=server -f deploy/k8s/service.yaml` 退出码为 0；部署后从允许来源访问 Service 端口成功，从非允许命名空间访问超时。
- **`prometheus-alerts.yml`**：`<SERVICE_NAME>` 必须与应用指标标签 `job` 一致；`<SLO_ERROR_BUDGET_RATIO>` 按 99.9% SLO 填 `0.001`；`<LATENCY_SLO_THRESHOLD_SECONDS>` 为 P95 延迟 SLO 阈值（秒）；`<RUNBOOK_BASE_URL>` 指向含至少一个可执行动作（回滚/降级/扩容命令或链接）的 runbook 基地址；`<OWNER_TEAM>` 为值班团队标识；禁止删除或放宽 6 条告警与双窗口条件。
  - 验证：`promtool check rules deploy/observability/alerts.yml` 退出码为 0（输出 `SUCCESS`）；加载到 Prometheus 后在 Alert 页确认 6 条规则已加载且 recording rules 有数据。
- **`renovate.json`**：无占位符；`pinDigests: true` 保证 GitHub Actions 保持 SHA 固定；`dependencyDashboardApproval: true` 要求 major 更新在 Dependency Dashboard 审批；`vulnerabilityAlerts` 安全更新不等待冷却期；使用本文件时必须在仓库停用 Dependabot 版本更新，避免双机器人重复开 PR。
  - 验证：`npx --yes renovate-config-validator renovate.json` 退出码为 0；接入 Renovate 后确认 Dependency Dashboard Issue 已创建且首次运行日志无配置错误。

## 关联模块与边界

- CI 门禁清单与顺序、IaC、环境、K8s 工作负载、数据库变更、发布回滚、可观测性、SLO、灾备、供应链、成本 → 只在本模块 [standards.md](standards.md) 定义。
- 容器镜像 Dockerfile/Compose、反向代理与 TLS、主机加固、系统级存储备份 → 见 [server/README.md](../server/README.md) 与 [server/standards.md](../server/standards.md)。
- GitHub/GitLab 平台机制、分支保护与 Rulesets、Actions 权限与 SHA 固定、平台自有模板（dependabot、codeql、PR/Issue、SECURITY）→ 见 [platforms/README.md](../platforms/README.md)、[platforms/github.md](../platforms/github.md)、[platforms/gitlab.md](../platforms/gitlab.md)。
- 数值阈值（覆盖率、变更行数、文件/函数复杂度）、豁免流程与 DoD → 只在 [100k-quality-spec.md](../quality/100k-quality-spec.md) 定义；仓库根标配（`.editorconfig`、`lefthook.yml`、`.env.example`、`CODEOWNERS`）→ 见 [quality/README.md](../quality/README.md)；编码风格与提交规范 → 见 [coding-standards.md](../bigtech/coding-standards.md)。
