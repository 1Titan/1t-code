# 部署与运维规范（2026，平台无关）

覆盖 CI/CD、基础设施即代码、环境、编排、数据变更、发布策略、可观测性、事件响应、灾难恢复与成本；适用于任何运行时与云平台。数值阈值（覆盖率、变更行数等）以 [quality/100k-quality-spec.md](../quality/100k-quality-spec.md) 为准；本文件是 CI 门禁清单的唯一来源。

标记约定：**必须 / 强制 / 禁止** = 硬约束，违反即未完成；**应当 / 优先** = 默认遵守，偏离须在交付说明写明理由。规则中"验收："后为可检查的通过条件。

## 术语

- **CI / CD**：持续集成（每次提交自动检查）/ 持续交付与部署（自动晋级到环境）。
- **IaC**（Infrastructure as Code）：用版本化代码定义基础设施（Terraform/OpenTofu、Pulumi、CloudFormation、Kubernetes 清单等）。
- **制品（Artifact）**：一次构建产出的交付物（容器镜像、二进制、包、SBOM、签名/attestation）。**不可变制品**：版本号或摘要一旦发布，不再对应不同内容。
- **SLI / SLO**：SLI 是服务质量的可量化指标（请求成功率、P95 延迟等）；SLO 是 SLI 在给定时间窗口内的目标（如"30 天成功率 ≥ 99.9%"）。
- **错误预算（Error Budget）**：`1 − SLO`；99.9% SLO 的错误预算为 0.1%（30 天约 43.2 分钟）。
- **燃烧率（Burn Rate）**：错误预算消耗速度相对正常速度的倍数；1x = 窗口结束时刚好耗尽预算，14.4x = 1 小时消耗 30 天预算的 2%。
- **金丝雀发布（Canary）**：先把新版本暴露给小比例流量，再按指标自动放量或自动回滚的发布方式。
- **回滚（Rollback）**：把生产恢复到上一个已验证版本/状态的可执行动作（重部署旧制品、回切流量或逆向迁移）。
- **RTO / RPO**：RTO（恢复时间目标）= 故障后允许的最长不可用时长；RPO（恢复点目标）= 故障时允许丢失的最长数据时长。
- **SBOM**（Software Bill of Materials）：制品所含组件与依赖清单，格式为 CycloneDX 或 SPDX。
- **GitOps**：以 Git 仓库为期望状态唯一来源，由 Argo CD/Flux 等控制器持续同步集群状态。
- **探针**：K8s 健康检查。startup 判断启动是否完成（成功前暂停 liveness/readiness）；readiness 失败把 Pod 从 Service 端点摘除；liveness 失败重启容器。
- **PDB**（PodDisruptionBudget）：限制自愿驱逐（drain、节点升级等）时同时不可用 Pod 数的策略对象；不影响滚动更新。
- **漂移（Drift）**：实际环境与 IaC 声明状态之间的差异。
- **12-factor**：配置走环境变量、进程无状态、日志输出到 stdout 等云原生应用原则。
- **语义化版本（SemVer）**：`MAJOR.MINOR.PATCH`；不兼容变更升 MAJOR，向后兼容的新功能升 MINOR，向后兼容的修复升 PATCH。
- **无责复盘（Blameless Postmortem）**：只针对系统与流程找原因、不追责个人的事故复盘。

## 30 秒红线

- **必须** CI 在以下任一检查失败时阻断合并：格式化、lint、类型/静态检查、测试、覆盖率门槛、架构边界、构建、依赖审计、密钥扫描、制品扫描。
- **必须** 所有云资源由 IaC 定义且应用前经 `plan` 审核；**禁止** 在云控制台手工修改生产资源。
- **必须** 每个 K8s 工作负载设置资源 `requests`/`limits`、startup/readiness/liveness 探针、非 root `securityContext`、PDB、NetworkPolicy；**禁止** 使用 `latest` 镜像标签。
- **必须** 数据库迁移向后兼容并在发布前完成备份；**禁止** 在发布窗口（生产正常承载流量的时段）内执行预计锁表超过 5 秒的操作。
- **必须** 每次发布可回滚且已演练；**禁止** 无回滚方案直接上线。
- **必须** 每个对外服务接入结构化日志、指标、追踪、告警与 SLI/SLO；**禁止** 只靠 `console.log` 观测、无告警上线。

## 1. 持续集成（强制门禁）

- **必须** PR 与 main 推送触发 CI；以下任一检查失败时 CI 阻断合并：格式化检查、lint、类型检查/静态分析、单元与集成测试、覆盖率门槛（只升不降）、架构边界检查、构建、依赖漏洞审计、密钥泄露扫描、制品扫描。验收：工作流含同名步骤且无 `continue-on-error: true`，分支保护把该检查设为必需。
- **必须** 流水线按固定顺序分两段执行：`quality` job 内 格式化检查 → lint → 类型/静态检查 → 架构边界 → 测试与覆盖率 → 依赖审计 → 密钥扫描 → 构建 → 制品扫描；`quality` 通过后 `e2e` job 执行 E2E 与可访问性审计；部署在 E2E 通过后发生。验收：步骤顺序与 [templates/ci.yml](templates/ci.yml) 一致，任一步非零退出码使 job 失败。
- **必须** 流水线可复现：runner 镜像与工具版本固定，依赖用冻结锁文件安装，缓存键含锁文件哈希且不缓存构建产物；CI 与本地经 `Makefile` 等入口执行同一命令。验收：同一 commit 两次构建的制品摘要一致。
- **必须** 首轮反馈 ≤ 10 分钟：PR 触发到 `quality` job 给出结论 ≤ 10 分钟；job 硬超时 `timeout-minutes` 为 15（质量）/ 20（E2E、部署）/ 30（构建）。
- **必须** 密钥经 CI secret 或密钥管理服务注入；**禁止** 在流水线文件、日志或构建参数中硬编码密钥。
- **必须** 工作流权限最小化：顶层只读（GitHub 为 `permissions: contents: read`，其他平台取等价只读配置），仅对需要写的 job 单独提升（如 `packages: write`、`id-token: write`、`attestations: write`）；**禁止** `write-all`。
- **必须** 第三方 Action/插件固定到完整 commit SHA（GitHub Actions）或精确版本，并注释对应版本号。
- **必须** 制品构建一次、多环境晋升：同一制品摘要按 dev → staging → production 逐级晋级；**禁止** 为不同环境重复构建。
- **禁止** 跳过 CI 合并、关闭检查规则、用个人机器构建生产制品。

## 2. 基础设施即代码（强制）

- **必须** 云资源、网络、数据库、DNS、权限策略全部由 IaC 管理（Terraform/OpenTofu、Pulumi、CloudFormation、Kubernetes 清单等）；**禁止** 控制台手工修改生产资源。
- **必须** IaC 进入版本控制并走代码评审；apply 前审核 `plan` 差异，删除/替换类变更需第二人批准并附 `plan` 输出。
- **必须** Terraform/OpenTofu state 加密存储并启用状态锁；环境用变量或独立工作区隔离，各环境 state 路径不重叠。
- **必须** 基础设施变更走与代码相同的评审与回滚流程；删除/替换类变更在说明中写明影响面，并在应用前完成备份。
- **必须** 环境差异用变量/`tfvars`/overlay 显式声明，**禁止** 依赖手工记忆；至少每周运行一次漂移检测，结果作为发布前检查项。

## 3. 环境管理

- **必须** 至少具备 dev / staging / production 三层环境，各有明确所有者与用途说明。
- **必须** staging 与生产同构：同运行时版本、同服务拓扑；无法同构的差异（规模、第三方沙箱等）逐条记录在环境说明文档（如 `docs/environments.md`）。
- **禁止** 把生产数据复制到低环境；低环境必须使用脱敏或合成数据。验收：低环境数据抽样无真实个人敏感信息。
- **必须** 配置遵循 12-factor 走环境变量；`.env.example` 必须提交并列出全部变量，`.env` 禁止提交（由 `.gitignore` 排除）。
- **必须** 应用启动时校验配置 schema，缺失或非法配置即非零退出。验收：删除任一必需环境变量后启动测试失败。
- **必须** 生产环境关闭调试模式、详细错误页面与开发工具，并开启结构化日志、追踪与监控。
- **必须** 功能开关集中管理（平台或配置中心）；开关全量开启或永久关闭后超过 30 天或 2 个发布周期（取较长者）的，必须删除开关及死分支。
- **必须** 生产配置变更走版本控制与评审；**禁止** 在配置中心直接改生产而无审计记录。
- **必须** 密钥存入密钥管理服务，由应用启动时拉取或经平台注入；必须定期轮换（默认 ≤ 90 天）；泄露后立即轮换并审计访问记录。

## 4. 编排与运行时平台

- **优先** 使用托管平台（PaaS、托管容器、Serverless、云数据库）而非自建集群。
- **必须** 容器编排使用 Kubernetes 1.30+ 或等价平台，且版本处于官方支持窗口内（官方只维护最近 3 个 minor、每版约 1 年补丁支持；2026-12 核对为 1.36–1.38，1.30 已 EOL）。验收：`kubectl version` 的 server 版本在官方支持列表。
- **必须** 每个长期运行的 K8s 工作负载配置：`resources.requests/limits`、`startupProbe`/`readinessProbe`/`livenessProbe`、`PodDisruptionBudget`、`topologySpreadConstraints`（至少跨 `topology.kubernetes.io/zone` 与 `kubernetes.io/hostname`）、`NetworkPolicy`、优雅关闭（`terminationGracePeriodSeconds` 与 `preStop`）；参考 [templates/k8s-deployment.yaml](templates/k8s-deployment.yaml) 与 [templates/k8s-service.yaml](templates/k8s-service.yaml)。
  - 验收：三类探针齐全，readiness 走 `/health/ready`，liveness/startup 走 `/health/live`；PDB 已设 `maxUnavailable` 或 `minAvailable`；NetworkPolicy 默认拒绝入站（`ingress: []`）并另附按实际流量放行的允许规则，否则服务不可达。
- **必须** 当服务负载随时间变化（7 天内 ≥ 20% 的时间 CPU 或内存利用率高于 requests 的 70% 或低于 30%）时配置 `HorizontalPodAutoscaler`，并设置 `minReplicas` 与 `maxReplicas`；静态流量服务可不配，但须在服务 README 写明理由。
- **必须** `securityContext` 满足：`runAsNonRoot: true`、`readOnlyRootFilesystem: true`、`allowPrivilegeEscalation: false`、`capabilities.drop: ["ALL"]`、Pod 级 `seccompProfile.type: RuntimeDefault`；集群支持 AppArmor 时必须加 `appArmorProfile.type: RuntimeDefault`（K8s 1.30+ 稳定字段）。验收：命名空间按 Pod Security Standards `restricted` 档位校验通过。
- **必须** 多环境差异用 Helm/Kustomize/overlay 管理；集群状态由 GitOps（Argo CD/Flux）或声明式流水线同步；**禁止** `kubectl edit` 手改生产（紧急止血后须在同一变更中回写 Git）。
- **必须** Serverless 显式配置：超时（≤ 调用方超时）、内存、并发上限、冷启动策略（P95 冷启动超过上游超时预算时启用预置并发/预热）、幂等（按事件 ID 去重）；有状态数据禁止放本地磁盘；必须最小化函数 IAM 权限与入口（仅必要触发源）。
- **禁止** `latest` 镜像、无资源限制、无健康检查、以 root 运行、密钥放 ConfigMap、`kubectl edit` 手改生产、使用 `docker-compose` v1 命令（必须用 `docker compose` v2）。

## 5. 数据库与数据变更

- **必须** 迁移随代码版本化、评审并由流水线自动执行；**禁止** 直接对生产库手跑未评审 SQL、跳过迁移系统改 schema、生产库公网暴露。
- **必须** 生产迁移前完成备份或快照；每次迁移提供回滚或前滚修复方案，写入迁移 PR 说明。
- **必须** 向后兼容迁移按序执行：加列/加表（可空或有默认值）→ 发布读写新结构的代码 → 回填数据 → 确认无旧代码使用后删除旧列/旧表。验收：任一阶段回滚旧代码后服务可用。
- **禁止** 发布窗口内执行长时间锁表操作；判定：单条语句预计持有表级排他/共享锁 > 5 秒或阻塞 > 100 个并发请求。超限时改用在线变更（`CREATE INDEX CONCURRENTLY`、在线 schema 变更工具）或安排维护窗口。
- **必须** 大数据量回填分批执行（每批 ≤ 1000 行或 ≤ 1 秒）、可暂停、可观测进度。
- **必须** 备份含自动备份 + 时间点恢复（PITR）+ 定期恢复演练；RPO/RTO 以具体时长文档化（如 RPO ≤ 5 分钟、RTO ≤ 1 小时）并注明负责人；验收：恢复演练实测耗时 ≤ RTO，恢复点数据丢失 ≤ RPO。
- **禁止** 直接对生产库手跑未评审 SQL、跳过迁移系统修改 schema、生产库公网暴露。

## 6. 发布策略与回滚

- **必须** 默认采用滚动或蓝绿发布；面向外部用户且处于营收/核心链路（登录、支付、下单、核心 API，清单写入服务 README）的服务必须采用金丝雀发布，按指标自动放量或自动回滚。
  - 金丝雀验收：初始流量 1%–5%，每阶段观察 ≥ 10 分钟错误率与 P95 延迟；超阈值自动回滚，达标后按 5% → 25% → 50% → 100% 放量。
- **必须** 每次发布可回滚，回滚步骤文档化并至少演练一次；验收：回滚后关键指标恢复基线。
- **必须** 制品不可变：同一版本号永远对应同一镜像摘要，部署引用 `@sha256:<digest>`（见 [templates/deploy.yml](templates/deploy.yml)）；**禁止** 用可变标签部署生产。
- **必须** 使用语义化版本 `vMAJOR.MINOR.PATCH`（如 `v1.4.2`），由 `v*` 标签触发发布流水线，自动生成或维护 `CHANGELOG.md`，每次发布打标签。
  - 发布流水线验收（对应 [templates/deploy.yml](templates/deploy.yml)）：构建并推送镜像（semver 与 sha 标签、附 provenance 与 SBOM）→ Trivy 扫描 HIGH/CRITICAL（`exit-code: 1`）→ 生成构建溯源 attestation → 仅以镜像摘要部署到 production 环境 → 部署后健康检查通过。
- **必须** 发布前确认四项：迁移兼容、配置就绪、监控正常、回滚方案已确认；任一缺失不得开始放量。
- **必须** 发布后观察错误率与延迟等关键指标，达标后再继续放量。
- **必须** 破坏性变更提前公告（至少提前一个发布周期），并提供迁移指南与双写/兼容窗口（至少一个版本）。
- **禁止** 手工发版、无回滚方案上线、周五 15:00 后（团队时区）的高危发布（高危指涉及 schema、认证授权、支付、核心链路或配置的变更）；团队另有发布窗口规定的从其规定，但仍必须可回滚。

## 7. 可观测性（强制）

- **必须** 日志为结构化 JSON，输出到 stdout/stderr，携带请求/追踪 ID、服务名、版本、环境；生产禁止 `debug` 级别；集中收集并配置保留策略。验收：任意生产日志行可 JSON 解析且上述字段齐全。
- **禁止** 日志记录密钥与个人敏感信息（密码、令牌、完整证件号、银行卡号等）。
- **必须** 指标覆盖 RED（Rate 请求率、Errors 错误率、Duration 延迟分布）+ 资源使用 + 业务关键指标；`/health/live`（存活）与 `/health/ready`（就绪）必须分离，就绪检查不执行外部写操作。
- **必须** 追踪接入 OpenTelemetry 标准（OTLP 导出，W3C Trace Context `traceparent` 跨服务传播），并声明采样策略（默认 head 采样 ≤ 10%，错误与慢请求 100% 采样）。验收：同一请求在两个服务的日志/追踪中共享同一 trace ID。
- **必须** 错误进入集中错误跟踪平台，携带 release 版本与私密上传的 sourcemap/符号文件；禁止公开提供 sourcemap。
- **必须** 告警基于用户影响（错误率、延迟、饱和度、SLO 燃烧率）；每条告警有阈值、分级（critical/warning）、值班归属（team 标签）与 runbook URL，runbook 含至少一个可执行动作（回滚/降级/扩容的命令或链接）。
  - 与 [templates/prometheus-alerts.yml](templates/prometheus-alerts.yml) 一致：99.9% SLO（错误预算 0.1%、30 天窗口）下，燃烧率 14.4x 于 1h 与 5m 双窗口 → `ErrorBudgetFastBurn`（critical）；6x 于 6h 与 30m → `ErrorBudgetMediumBurn`（critical）；1x 于 3d 与 6h → `ErrorBudgetSlowBurn`（warning）；P95 延迟超阈值 10 分钟 → `HighLatencyP95`（warning）；采集目标不可达 2 分钟 → `TargetDown`（critical）；容器内存工作集 > limit 90% 持续 10 分钟 → `ContainerMemoryNearLimit`（warning）。燃烧率参数取自 Google SRE Workbook 表 5-8。
- **必须** 仪表盘包含：流量、错误、延迟、资源、依赖健康、部署事件标记、业务核心漏斗。
- **禁止** 只靠 `console.log`、无告警无仪表盘上线、告警无分级导致风暴（同一根因告警必须聚合或抑制）。

## 8. SLO 与事件响应

- **必须** 每个对外服务定义 SLI/SLO 与错误预算；错误预算耗尽（剩余 ≤ 0）时冻结高风险变更，仅允许可靠性修复与回滚，直到预算恢复为正。
- **必须** 事件按影响分级（SEV1–SEV4）并按 发现 → 止损（优先回滚/降级）→ 沟通 → 修复 → 复盘 处理。
  - 分级判定：SEV1 核心服务全站不可用或数据丢失/泄露；SEV2 核心功能降级或部分用户不可用；SEV3 非核心功能受影响且有绕行方案；SEV4 轻微问题、无用户影响。
- **必须** 每个 SEV1/SEV2 事件在关闭后 5 个工作日内完成无责复盘（blameless postmortem），记录时间线、根因、影响、改进项、负责人与期限；改进项纳入待办并跟踪到关闭。
- **必须** 明确值班轮值与升级路径（一线 → 二线 → 服务负责人），并维护联系人清单。
- **必须** 关键依赖准备降级预案；每季度至少执行一次混沌演练或故障注入；降级开关必须有可操作的面板。

## 9. 灾难恢复与业务连续性

- **必须** 明确 RTO/RPO 并写入服务文档；跨可用区/跨区域方案按业务等级选择（RTO ≤ 15 分钟的服务必须跨区域热备，其余至少跨可用区）。
- **必须** 每半年至少演练一次备份恢复、区域故障切换、密钥恢复并记录实测耗时；实测超过 RTO/RPO 必须开整改项。
- **必须** 维护单点依赖清单（数据库、队列、第三方 API、DNS、证书），每项给出降级或备选方案与负责人。

## 10. 供应链与制品安全

- **必须** 依赖锁定（lockfile）并纳入 CI 漏洞扫描；镜像构建必须产出 SBOM（CycloneDX 或 SPDX；[templates/deploy.yml](templates/deploy.yml) 以 `sbom: true` 生成）。
- **应当** 启用镜像签名与部署前验签（Sigstore/Cosign 类方案）；当项目适用合规或溯源要求（客户合同、行业监管、SLSA Build L2+ 目标）时升级为**必须**。模板 `deploy.yml` 已通过 `actions/attest` 生成构建溯源 attestation（对应 SLSA Build L2 的签名 provenance 要求）。
- **必须** 构建环境隔离；**禁止** 从非受信源下载脚本执行（如未固定版本的 `curl | bash`）；第三方 Action/插件必须固定版本。
- **必须** 基础镜像与运行时定期重建更新（至少每月一次，或基础镜像安全补丁发布后 7 天内）；漏洞响应时限：Critical/High 7 天、Medium 30 天、Low 90 天内修复；责任人为服务 owner。
- **必须** 制品仓库权限最小化；生产部署只允许拉取已扫描且已签名（启用签名时）的制品。

## 11. 成本与资源治理

- **必须** 每个云资源打标签：项目、环境、负责人、成本中心。
- **必须** 设置预算告警（月度预算 50%/80%/100% 三档），每月至少审查一次闲置资源。
- **必须** 资源规格基于监控数据（7 天 P95 利用率）调整；自动伸缩设置上下限；日志保留分级（热/温/冷）。
- **禁止** 无预算告警、无标签资源、无限保留全量调试日志、长期闲置仍计费的资源。

## 12. 交付前自查（强制）

- [ ] CI 全部门禁通过；制品固定为不可变摘要、非 root、已扫描、有 SBOM 与（适用时）attestation/签名。
- [ ] 全部生产资源由 IaC 管理，变更经评审与 `plan` 审核，漂移检测通过。
- [ ] 配置经 schema 校验；密钥在密钥管理服务；生产已关闭调试。
- [ ] 健康检查（startup/readiness/liveness）、资源限制、PDB、拓扑打散、网络策略、优雅关闭齐全（容器编排环境）。
- [ ] 结构化日志、指标、追踪、错误跟踪、告警与仪表盘齐全，告警有分级、归属与 runbook。
- [ ] 发布可回滚且已验证；数据库迁移向后兼容；备份与恢复演练通过且实测满足 RTO/RPO。
- [ ] SLI/SLO 与错误预算已定义；事件响应与值班流程可用；关键路径基准与性能预算已建立。

## 本文件不定义

- 数值质量阈值（覆盖率、文件/函数长度、复杂度、PR 变更行数、模块规模）与豁免流程 → [quality/100k-quality-spec.md](../quality/100k-quality-spec.md)
- 后端 API 契约、认证授权、数据层、健康检查接口的实现 → [backend/standards.md](../backend/standards.md)
- 容器镜像 Dockerfile 编写、反向代理与 TLS、主机加固、系统级存储与备份 → [server/standards.md](../server/standards.md)
- GitHub/GitLab 的仓库设置、分支保护与 Rulesets、PR 协作、平台级 secret scanning 配置 → [platforms/github.md](../platforms/github.md)、[platforms/gitlab.md](../platforms/gitlab.md)
- 命名、提交信息、代码评审与设计系统选型 → [bigtech/coding-standards.md](../bigtech/coding-standards.md)、[bigtech/frontend-design-standards.md](../bigtech/frontend-design-standards.md)
- 界面设计与可访问性底线 → [design/ui-design.md](../design/ui-design.md)；前端实现 → [frontend/standards.md](../frontend/standards.md)
- 项目自动审计与死代码清理 → [audit/project-audit.md](../audit/project-audit.md)
- 本模块模板与生成说明 → [deployment/README.md](README.md) 与 `templates/`
