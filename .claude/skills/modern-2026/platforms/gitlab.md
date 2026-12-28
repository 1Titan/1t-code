# GitLab 平台规范（2026）

覆盖 GitLab 项目设置、分支保护、MR 评审、CI/CD 安全、安全扫描与发布；适用于所有托管在 GitLab（GitLab.com、Self-Managed、Dedicated）的项目。

- **执行者与主语**：加载本 skill 的 AI agent / 项目维护者。本文件每条规则的主语是"执行者"或规则中写明的角色（Owner、Maintainer、Developer、Runner 管理员）；"验收："后为可检查的通过条件。
- **边界**：CI 门禁清单以 [deployment/standards.md](../deployment/standards.md) 为准；数值阈值以 [quality/100k-quality-spec.md](../quality/100k-quality-spec.md) 为准；本文件只定义 GitLab 平台机制，不重复定义上述内容。
- **事实基线**：2026-12-28 依据 docs.gitlab.com 当前官方文档核实。套餐归属（Free / Premium / Ultimate）以文内标注为准；自建实例版本低于文内引入版本时，执行者必须写明"当前实例不支持"并按同节"等价做法"降级，不得静默跳过。

## 术语

| 术语 | 定义（本文件含义） |
| --- | --- |
| 受保护分支（Protected branch） | 在 `Settings > Repository > Branch rules` 为分支名或通配符（`*`）设置的规则，控制 Allowed to merge、Allowed to push and merge、Allowed to force push 与 Require approval from code owners。受保护分支由权限模型阻止直接推送/强推/删除；未受保护的分支没有这些限制。 |
| 受保护标签（Protected tag） | 在 `Settings > Repository > Protected tags` 设置的规则，控制谁可以在匹配的标签名/通配符上创建标签；标签被保护后创建需在 Allowed to create 列表内。 |
| 受保护环境（Protected environment） | `Settings > CI/CD > Protected environments` 中配置的环境，限定 Allowed to deploy 的角色/用户/组与 Approvers（Premium / Ultimate）。 |
| Code Owners | `CODEOWNERS` 文件中按路径模式指定负责人（用户、组或角色）的机制；受保护分支开启 Code Owner 审批后，变更命中规则的文件必须由对应 Code Owner 批准（Premium / Ultimate）。GitLab 按**目标分支**读取 CODEOWNERS，查找顺序为 `./CODEOWNERS` → `./docs/CODEOWNERS` → `./.gitlab/CODEOWNERS`，只用第一个找到的文件。 |
| CI_JOB_TOKEN | 每个 CI/CD job 启动时由 GitLab 生成的临时令牌（预定义变量），只在 job 运行期间有效，权限等同触发流水线的用户但可用资源更少。跨项目访问默认需目标项目把它加入 Job token allowlist（默认 allowlist 仅含自身）。 |
| OIDC id_tokens | 在 job 中用 `id_tokens:` 声明签发给该 job 的 JWT（必填子键 `aud`），云厂商用 OIDC 校验 `aud` 与 `sub` 后签发短期凭据；取代已在 GitLab 17.0 移除的 `CI_JOB_JWT` / `CI_JOB_JWT_V2`。 |
| 受保护变量（Protected variable） | 勾选 `Protect variable` 的 CI/CD 变量，仅在受保护分支或受保护标签的流水线中可用；合并结果流水线与 MR 流水线可选择性获得受保护变量。 |
| 掩码变量（Masked variable） | Visibility 设为 `Masked`（18.3 起为默认可见性）或 `Masked and hidden`（19.0+）的变量；job 日志输出其精确值时替换为 `[MASKED]`，值经编码/转义后不再匹配。 |
| SAST | 静态应用安全测试：在流水线中对源代码做漏洞扫描（GitLab 模板/组件，Free / Premium / Ultimate）。 |
| Secret Detection | 流水线密钥检测（job 名 `secret_detection`），扫描已推送进仓库的提交（Free / Premium / Ultimate；MR 报告、漏洞管理与策略为 Ultimate）。Secret Push Protection（Ultimate，17.5 GA）在推送前拦截密钥。 |
| Dependency Scanning | 依赖漏洞扫描（Ultimate）；推荐方式是基于 CycloneDX SBOM 的扫描，原 Gemnasium 分析器自 17.9 起弃用。 |
| Container Scanning | 容器镜像漏洞扫描，GitLab 集成 Trivy（Free / Premium / Ultimate；MR 报告等为 Ultimate）。 |
| License Scanning | 基于 CycloneDX 的许可证扫描（Ultimate）；旧 `License-Scanning.gitlab-ci.yml` 分析器已在 17.0 移除。 |
| SBOM | 软件物料清单，本文件指 CycloneDX 格式（GitLab 支持 1.4–1.7）的依赖清单制品。 |
| CI/CD Component | 可在 CI/CD Catalog 发布、通过 `include:component` 以 `<FQDN>/<project-path>/<component>@<version>` 引用的可复用流水线单元（17.0 GA）。 |
| Merge train | 合并列车（Premium / Ultimate）：按队首顺序把多个 MR 叠加到目标分支逐一跑合并结果流水线，失败者不合并；用于防止"各自绿灯、合并后主干被破坏"。GitLab 无 GitHub Merge queue 同名产品。 |
| 机密 Issue（Confidential issue） | 仅项目成员可见的 Issue，用于私密安全报告；GitLab 官方文档未提供与 GitHub 私有漏洞报告对应的原生入口，`SECURITY.md` 仅作为仓库内渠道说明。 |
| 语义化版本（SemVer） | `MAJOR.MINOR.PATCH`，定义见 [deployment/standards.md](../deployment/standards.md)。 |

标记约定（与 [deployment/standards.md](../deployment/standards.md) 一致）：**必须 / 强制 / 禁止** = 硬约束，违反即未完成；**应当 / 优先** = 默认遵守，偏离须在交付说明写明理由。

## 30 秒红线

- **必须** 在群组或实例级强制 2FA；令牌必须有到期时间与最小 scope；外部用户只授予 Guest。
- **必须** 用 Branch rules 保护 `main` 与发布分支：Allowed to push and merge 设为 No one、关闭 Allowed to force push、开启 Require approval from code owners 与必需审批、合并检查通过后才可合并。验收：Developer 直接 push、强推、删除均被拒绝。
- **必须** 生产变量同时为 Protected + Masked；**禁止** 在 `.gitlab-ci.yml` 写明文密钥；云凭据必须走 OIDC `id_tokens`。
- **必须** 固定 `include:component` 版本（SHA 或精确 tag）、固定 `include:project` 的 `ref`、为 `include:remote` 配 `integrity`；镜像固定摘要或精确 tag；**禁止** 把不可信 MR 输入拼进 shell。
- **禁止** 共享 runner 用于不受信公开项目；**禁止** 用 `allow_failure: true` 或 `when: manual` 让安全扫描变为可选。
- **必须** 启用 SAST、Secret Detection、Dependency Scanning、Container Scanning，并让高危结果阻断合并。

## 1. 项目与权限（强制）

1. 群组 Owner 必须在群组级（或实例管理员在实例级）开启 2FA 强制；成员未启用 2FA 时不得访问该群组项目。验收：新建未绑定 2FA 的账号访问群组项目被拒或被强制引导设置。
2. 项目 Maintainer 必须按角色最小授权：默认 Developer；仅确需管理仓库与流水线者给 Maintainer；Owner 只给群组管理员。自建实例的外部用户（external user）必须授予 Guest，需更高权限时走书面审批并逐项升级。验收：成员列表中无未说明的 Owner/Maintainer，外部协作者角色为 Guest。
3. 创建项目访问令牌、群组访问令牌、部署令牌或个人访问令牌（PAT）时，执行者必须设置到期日期并只勾选完成该任务所需的最小 scope（如只读镜像用 `read_registry`）；GitLab 默认到期为创建后 365 天，禁止主动延长或无到期设计。**禁止** 用个人令牌（PAT）配置自动化或 CI。验收：`Settings > Access tokens` 中每项有到期日与最小 scope，CI/配置中无个人令牌。
4. 项目默认分支必须为 `main`；`Settings > Merge requests` 必须勾选默认删除源分支（Delete source branch）；合并方式（Merge method）必须只保留团队约定的一种（`Merge commit`、`Merge commit with semi-linear history`、`Fast-forward merge` 三选一）。
5. 项目必须启用安全能力（按套餐可用项）：SAST、Secret Detection、Dependency Scanning、Container Scanning、License Scanning。套餐不含某能力时，执行者必须在交付说明写明，并用等价开源工具（如 Semgrep、Gitleaks、Trivy）在 CI 中补齐同类检查。验收：`.gitlab-ci.yml` 含对应模板/组件，或交付说明列出套餐缺口与替代工具。
6. Maintainer 必须启用 Container Registry 与 Package Registry 清理策略并写明保留期。验收：`Settings > Packages and registries` 清理策略为启用状态并含保留规则。
7. CI/CD 变量与 CI 模板必须在群组级（`Group > Settings > CI/CD > Variables`）统一管理；项目级变量只允许存放项目特有配置，同名不同值的环境配置必须用 Environments scope 区分。验收：群组级已定义共享变量；项目级变量清单不含其他项目通用项。
8. 项目必须维护 `CODEOWNERS`（模块负责人，语法按 GitLab 改写，见第 6 节）、`SECURITY.md`（写明漏洞报告渠道为机密 Issue 与安全联系人）、MR 模板（`.gitlab/merge_request_templates/`）与 Issue 模板（`.gitlab/issue_templates/`）。验收：四个文件/目录存在且无 `<UPPER_PLACEHOLDER>` 残留。
9. **禁止**：成员使用个人令牌做自动化；创建永不过期或全权限的项目访问令牌；关闭任何已启用的安全扫描。

## 2. 分支保护与合并请求（强制）

1. Maintainer 必须通过 `Settings > Repository > Branch rules`（Add branch rule，支持通配符 `*`）保护 `main` 与发布分支（如 `release/*`、`*-stable`）；群组级受保护分支（Premium / Ultimate）可统一多项目。Push rules（Premium / Ultimate，pre-receive 钩子）只能作为提交信息、分支名、签名等附加校验，不能替代分支保护。验收：`main` 与每个发布分支都能匹配到一条分支规则。
2. 受保护分支必须同时满足：Allowed to push and merge = No one（新建规则时 GitLab 默认选中 Maintainers，必须显式改为 No one）；Allowed to merge = Maintainers（或更小范围）；Allowed to force push 关闭；除发布机器人外不得把用户/组/部署密钥加入 Allowed to push and merge，因为拥有该权限的用户可直接推送并跳过 MR 审批（含 Code Owner 审批）；解除保护权限（unprotect access level，Premium / Ultimate 可配置）只授予 Owner 或极少数指定人。验收：Developer 账号直接 push、强推、删除受保护分支均被拒绝。
3. 合并只能由 Maintainer 执行：`main` 与发布分支的 Allowed to merge 设为 Maintainers；紧急修复必须走 `hotfix/*` 分支 + MR 加速评审，**禁止** 直接推主干。
4. MR 审批必须配置为 1–2 名必需审批人（`Settings > Merge requests > Merge request approvals`，必需审批为 Premium / Ultimate；Free 仅支持可选审批、不阻断合并——Free 项目必须在交付说明登记该偏离并至少配置等价人工检查）。同时必须开启：Prevent approval by merge request creator（禁止作者自批）、Prevent approvals by users who add commits、Prevent editing approval rules in merge requests。Code Owner 审批必须在受保护分支开启 Require approval from code owners（Premium / Ultimate）；需要覆盖全部文件时在 `CODEOWNERS` 第一行写 `* @<owner>`，因为无匹配规则的文件不要求 Code Owner 审批。新提交必须重置审批：Code Owner approval removals 设为 Remove all approvals（或至少 Remove approvals by Code Owners if their files changed）。验收：作者自批不计数；已审批 MR 追加新提交后审批数归零；改动命中规则的目录时缺少 Code Owner 审批无法合并。
5. 必需状态检查必须通过：`Pipelines must succeed` 与 `All threads must be resolved` 必须启用；"分支为最新"在 GitLab 无独立开关，等价做法是启用 merged results pipelines 或 merge trains，使流水线在"源分支 + 目标分支最新合并结果"上运行。验收：流水线失败或存在未解决讨论线程时，MR 不能合并。
6. 线性历史必须满足：Merge method 选 `Fast-forward merge` 或 `Merge commit with semi-linear history`；`Squash commits when merging` 设为 `Require`（或团队书面约定 Allow/Encourage）。验收：`main` 历史中无交叉合并提交，每个 MR 产生单一可回滚提交。
7. 高频合并到 `main` 的仓库应当启用 Merge trains（Premium / Ultimate）；启用后 MR 仅在自身合并列车流水线成功且队首全部合入后才合并。验收：同时排队两个 MR 时，第二个 MR 的流水线基于二者叠加结果运行。
8. MR 模板必须包含：目的、变更内容、验证方式、风险、回滚；模板文件放在 `.gitlab/merge_request_templates/`。验收：新建 MR 时可选择模板，五个字段齐全。
9. 每个 MR 必须有至少 1 名非作者审批；所有评论线程必须解决后才能合并；**禁止** 绕过规则：不得通过 Allowed to push and merge 直接推送跳过 MR、不得关闭必需检查、不得滥用管理员身份解除保护或强制合并。验收：MR 审批记录中至少 1 名非作者审批人，讨论列表全部 resolved。
10. 发布必须使用 GitLab Releases（`Deploy > Releases`、CI `release:` 作业或 Releases API）+ SemVer 标签（`vMAJOR.MINOR.PATCH`）+ Changelog（提交带 `Changelog: added|fixed|changed|deprecated|removed|security|performance|other` trailer 由 GitLab 生成，或维护 `CHANGELOG.md`）；发布标签必须用 Protected tags（`Settings > Repository > Protected tags`）保护，Allowed to create 仅限 Maintainer 或发布机器人；删除与 Release 关联的 tag 会同时删除 Release，**禁止**；环境必须绑定受保护环境（第 3.3 条）。验收：每次 Release 有 SemVer 标签、自动或手工 changelog、且标签在 Protected tags 列表中。

## 3. CI/CD 安全（强制）

1. `CI_JOB_TOKEN` 只能访问必要项目：`Settings > CI/CD > Job token permissions` 的 allowlist 默认只含自身项目，除确需跨项目访问外**禁止** 添加其他项目/群组；确需跨项目时必须使用 fine-grained permissions（18.3 GA）限定到具体 REST 端点。**禁止** 把 `$CI_JOB_TOKEN` 写入制品、日志或传给不受信脚本。验收：allowlist 仅含必要条目；日志与制品中 grep 不到令牌值。
2. fork / MR 流水线默认不得获取受保护变量：受保护变量只用于受保护分支/受保护标签流水线；`CI/CD variables` 官方文档明确，在父项目为 fork 来的 MR 运行 MR 流水线时父项目全部变量对该流水线可用，因此执行者必须禁止 fork 来源 MR 自动运行含敏感变量的流水线（改为维护者批准后运行或仅在受保护分支流水线使用敏感变量）。验收：非受保护分支的 MR 流水线中生产变量为空。
3. 生产变量必须同时勾选 `Protect variable` 与 `Visibility = Masked`（19.0+ 优先 `Masked and hidden`）；Masked 只对精确值生效（Base64、转义、拼接后不掩码），因此**禁止** 在脚本、日志、制品中输出变量值。验收：非受保护分支流水线中 `$PROD_*` 为空；日志无 `[MASKED]` 之外的明文。
4. 部署 job 必须声明 `environment:`；生产环境必须设为 Protected environment（Premium / Ultimate），Allowed to deploy 仅 Maintainer 或发布机器人，Approvers 设为安全/运维负责人并按需配置 Approval rules；只有受保护分支/受保护标签的流水线才能部署生产。验收：Developer 触发的生产部署被拒或进入待审批状态。
5. 云部署优先使用 `id_tokens` + 云厂商 OIDC（AWS、Azure、GCP、HashiCorp Vault 均受支持）：job 必须声明 `id_tokens: { <NAME>: { aud: <云侧配置的 audience> } }`，云侧信任策略必须同时校验 `aud` 与 `sub`，生产角色必须把 `sub` 限定到 `ref:main` 或 `ref_type:tag`（默认格式 `project_path:{group}/{project}:ref_type:{type}:ref:{branch}`，支持通配）；云厂商支持时，信任条件应同时使用 `project_id`/`namespace_id` 等不可变标识（可用 `ci_id_token_sub_claim_components` 把 `sub` 首段改为 `project_id`），避免群组/项目改名导致策略失效。**禁止** 把长期云密钥存入项目变量，**禁止** 使用已移除的 `CI_JOB_JWT` / `CI_JOB_JWT_V2`。验收：job 不读取长期云密钥即可获得临时凭据；非 `main`/非发布 tag 签发的 id_token 被云侧拒绝。
6. 外部配置引用必须固定版本：`include:component` 的 `<version>` 优先用 commit SHA，其次精确 tag（如 `@1.0.0`），**禁止** 省略版本或使用浮动范围；`include:project` 必须带 `ref:` 指向精确 tag 或 SHA；`include:remote` 必须配 `integrity:`（Base64 编码的 SHA256，17.9+，不匹配时流水线失败）。镜像必须固定 `@sha256:<digest>` 或精确 tag，**禁止** `latest`；工具与分析器版本必须固定。验收：`.gitlab-ci.yml` 中所有 `include` 带 SHA/精确 tag/integrity，所有 `image:` 带摘要或精确 tag。
7. **禁止** 把不可信 MR 输入（`$CI_MERGE_REQUEST_TITLE`、`$CI_MERGE_REQUEST_SOURCE_BRANCH_NAME`、`$CI_COMMIT_MESSAGE`、`$CI_COMMIT_BRANCH` 等）直接插值进 `script:`；必须复制到环境变量并用双引号引用。反例：`- echo $CI_MERGE_REQUEST_TITLE`（会分词并解释特殊字符）；正例：`- printf '%s\n' "$CI_MERGE_REQUEST_TITLE"`。
8. 密钥优先使用 External secrets（`secrets:` 关键字，Premium / Ultimate，支持 HashiCorp Vault、AWS Secrets Manager、Azure Key Vault、GCP Secret Manager，基于 ID token 认证）或 GitLab Secrets Manager；**禁止** 在 `.gitlab-ci.yml`、仓库文件或变量默认值中写明文密钥。验收：仓库与流水线文件中无明文密钥，秘密读取走 `secrets:`。
9. Runner 隔离：实例管理员必须对公开项目禁用共享 runner；项目 job 必须用 `tags:` 显式匹配带标签的项目 runner；敏感 job 必须使用 Protected runner（只运行受保护分支/标签的 job）；自建 runner 必须每次 job 临时化（ephemeral）、以非 root 运行、不持久化凭据与工作区。验收：公开测试项目无共享 runner 可用；运行生产部署的 runner 为 Protected 且非 root。
10. 缓存与制品：缓存键必须包含锁文件哈希，缓存不得跨受信边界共享；`artifacts:expire_in` 必须显式设置；敏感制品必须设置 `artifacts:access: 'developer'` 或 `'maintainer'`（18.4+；旧版本用 `artifacts:public: false`），**禁止** 敏感产物设为默认可匿名访问。验收：每个 artifacts 块有 `expire_in`，敏感 job 的 access 不为 `all`。
11. 复用与语法：必须使用 CI/CD Components（17.0 GA）或 `include:` 共享模板避免项目间复制粘贴；条件统一使用 `rules:`（当前 YAML 参考已不收录 `only` / `except`）。验收：无重复流水线片段，无 `only:` / `except:` 关键字。
12. **禁止**：`allow_failure: true` 掩盖安全检查；`when: manual` 让安全扫描变为可选（安全扫描 job 不得为手动或允许失败）；在 CI 日志打印变量；在 MR 流水线挂载生产环境变量。

## 4. 安全与供应链（强制）

1. 安全扫描必须进入 MR 流水线并阻断高危：SAST、Secret Detection（`secret_detection` job）、Dependency Scanning（Ultimate，基于 CycloneDX SBOM 的扫描为推荐方式，Continuous Dependency Scanning 在 advisory 数据库更新时重扫默认分支）、Container Scanning（Trivy）、License Scanning（Ultimate，基于 CycloneDX）。阻断机制必须二选一：Ultimate 用 merge request approval policies 对 High/Critical 要求安全审批；非 Ultimate 用 job 解析扫描报告，存在 High/Critical 时以非零退出码失败。验收：在测试 MR 中注入已知高危问题，该 MR 无法合并。
2. 镜像必须在构建后立即扫描；必须生成并归档 CycloneDX SBOM（依赖扫描产物 `gl-sbom-*.cdx.json`，或构建工具生成并作为制品上传，规范 1.4–1.7），保留期与制品策略一致。验收：流水线制品中存在 `.cdx.json` SBOM 且 `artifacts:expire_in` 已设置。
3. 制品应当使用 Cosign / Sigstore 签名并在部署前验签；适用合规或溯源要求（客户合同、行业监管）时必须执行（要求升级见 [deployment/standards.md](../deployment/standards.md) 第 10 节）。验收：生产部署 job 在拉取镜像前执行验签且失败即终止。
4. 依赖更新必须自动开 MR 并安全更新优先：GitLab 官方文档不提供 Dependabot，执行者必须使用 Renovate（支持 GitLab）并提交 `renovate.json`（模板见 [deployment/README.md](../deployment/README.md)），Ultimate 项目同时开启 Continuous Dependency Scanning；新增依赖必须满足 [quality 依赖治理](../quality/100k-quality-spec.md) 的准入条件。验收：存在 renovate MR，或交付说明写明因由与替代方案。
5. 漏洞响应必须走私密 Issue（Confidential issue）+ 漏洞报告（Vulnerability Report，Ultimate）或依赖列表；**禁止** 在公开 Issue/MR 讨论漏洞细节；严重（Critical/High）漏洞必须优先修复并发布安全版本（修复时限以 [deployment/standards.md](../deployment/standards.md) 第 10 节为准）。
6. **禁止**：提交密钥（即使后续删除仍留在历史；Ultimate 项目必须启用 Secret Push Protection 在推送前拦截）；在仓库或 CI 日志打印环境变量；在 CI 执行未固定版本的 `curl | bash` 类远程脚本。

## 5. MR / Issue 协作（强制）

1. 提交信息必须遵循 Conventional Commits（或团队统一约定，见 [bigtech/coding-standards.md](../bigtech/coding-standards.md)）；发布相关提交必须带 `Changelog:` trailer 或由维护者手工更新 `CHANGELOG.md`。
2. MR 必须聚焦一件事；有效变更必须 ≤ 400 行（生成代码、lockfile、迁移文件不计；阈值以 [quality/100k-quality-spec.md](../quality/100k-quality-spec.md) 为准），超过必须拆分。
3. MR 必须关联 Issue（描述中写 `Closes #<iid>` 等关键字）；破坏性变更必须标注（如标题前缀 `feat!:` 或 `BREAKING CHANGE:`）并附迁移说明。
4. Issue 必须使用 `.gitlab/issue_templates/` 下的模板，并填写标签（labels）、里程碑（milestone）、负责人（assignee）；未填写视为未完成。
5. 敏感安全内容必须走 Confidential issue 或漏洞报告，**禁止** 公开讨论利用细节。
6. Release 必须附变更说明与迁移指南；破坏性变更必须至少提前一个发布周期公告（公告窗口与兼容要求以 [deployment/standards.md](../deployment/standards.md) 第 6 节为准）。

## 6. 平台配置生成到项目

GitLab 没有独立模板目录；按 [platforms/README.md](README.md) 的说明从 `templates/github/` 与 `quality/templates/` 复制后改写：

- `templates/github/pull_request_template.md` → 内容放入 `.gitlab/merge_request_templates/<NAME>.md`（路径相对项目根），按 GitLab 语法与字段调整。
- `templates/github/ISSUE_TEMPLATE/bug_report.md`、`feature_request.md`、`question.md` → 内容分别放入 `.gitlab/issue_templates/<NAME>.md`。
- `quality/templates/CODEOWNERS` → 项目根 `CODEOWNERS` 或 `.gitlab/CODEOWNERS`，必须按 GitLab 语法改写（支持 `[Section]`、`^[Section]`、`[Section][N]`、`@@<role>` 与邮箱；每个段内最后匹配生效；需要全覆盖时在文件顶部写 `* @<owner>`）；GitLab 查找顺序为 `./CODEOWNERS` → `./docs/CODEOWNERS` → `./.gitlab/CODEOWNERS`，只用第一个找到的文件。
- `templates/github/SECURITY.md` → 仓库根 `SECURITY.md`，替换 `<SECURITY_EMAIL>`、`<SLA_DAYS>`，并把报告渠道改为 Confidential issue。
- `templates/github/dependabot.yml` 与 `templates/github/workflows/codeql.yml` 是 GitHub 专属配置，禁止原样复制到 GitLab：依赖更新改用 `deployment/templates/renovate.json` → `renovate.json`（或 GitLab Dependency Scanning）；代码安全扫描改用 GitLab SAST 模板/组件。
- 模板中的 `<PACKAGE_ECOSYSTEM>`、`<CODEQL_LANGUAGE>`、`<CODEQL_BUILD_MODE>`、`<ORG>`、`<USERNAME>` 等占位符必须按项目替换；分支保护、审批与 Protected environments 必须在 Settings 中配置，字段以平台最新文档为准。
- 验收：目标文件无 `<UPPER_PLACEHOLDER>` 残留；用 `glab ci lint` 或 CI/CD → Pipeline editor → Validate 校验 `.gitlab-ci.yml` 通过。

## 7. 交付前自查（强制）

- [ ] 2FA 已在群组/实例级强制；成员最小权限；外部用户为 Guest；所有令牌有到期日与最小 scope。
- [ ] 受保护分支（Branch rules：Allowed to push and merge = No one、force push 关闭、Allowed to merge = Maintainers、Require approval from code owners）+ 必需审批 + 合并检查（Pipelines must succeed、All threads must be resolved）+ 新提交重置审批齐全；Free 项目的审批偏离已登记。
- [ ] `CI_JOB_TOKEN` allowlist 最小化；生产变量为 Protected + Masked；部署走受保护环境与审批；云凭据走 OIDC `id_tokens` 且 `sub` 限定分支/标签。
- [ ] `include:component`/`project`/`remote` 固定 SHA、精确 tag 或 integrity；镜像固定摘要或精确 tag；无不可信 MR 输入被拼进脚本；runner 已隔离且非 root。
- [ ] SAST、Secret Detection、Dependency Scanning、Container Scanning 已启用，高危结果阻断合并（验收测试已做）；SBOM 已归档且签名策略已说明。
- [ ] MR/Issue 模板、CODEOWNERS、SECURITY.md 齐全且按 GitLab 位置放置；发布使用 SemVer + GitLab Release + Changelog，发布标签为 Protected tags。

## 本文件不定义

- 数值质量阈值（覆盖率、文件/函数长度、复杂度、MR 变更行数、豁免流程）→ [quality/100k-quality-spec.md](../quality/100k-quality-spec.md)
- CI 门禁清单、发布策略与回滚、环境、SBOM 与签名要求、漏洞修复时限 → [deployment/standards.md](../deployment/standards.md)
- GitHub 平台的仓库规则、Rulesets、Actions 与协作机制 → [github.md](github.md)
- 提交信息、代码评审风格与命名 → [bigtech/coding-standards.md](../bigtech/coding-standards.md)
- 平台模板清单与生成流程、GitLab 模板放置说明 → [README.md](README.md)、[deployment/README.md](../deployment/README.md)、[quality/README.md](../quality/README.md)
- 一词多义术语（令牌、基线、模板、门禁、占位符等）的判定 → [glossary.md](../glossary.md)
