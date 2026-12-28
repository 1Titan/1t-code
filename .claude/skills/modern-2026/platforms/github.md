# GitHub 平台规范（2026）

覆盖 GitHub 组织与仓库设置、权限、分支保护与 Rulesets、Actions 供应链安全、代码安全、发布与协作；适用于所有托管在 GitHub 的项目。CI 门禁清单以 [deployment/standards.md](../deployment/standards.md) 为准；数值阈值与豁免以 [quality/100k-quality-spec.md](../quality/100k-quality-spec.md) 为准；本文件只定义 GitHub 平台机制。

- **执行者**：加载本 skill 的 AI agent。下文每条规则的主语"执行者"指执行者本人或其代为操作仓库的管理员；条件在句首写明，动作随条件触发。
- **标记**：**必须 / 强制 / 禁止** = 硬约束，违反即未完成；**应当 / 优先** = 默认遵守，偏离须在交付说明写明理由。每条规则的"验收："后为可检查的通过条件。
- **基线**：2026-12，GitHub 产品界面与字段随官方文档更新，配置前以 docs.github.com 最新文档为准；菜单路径以文档为准，不复述过时界面文案。

## 术语

- **Ruleset（规则集）**：GitHub 中按分支/标签匹配模式生效的一组仓库规则（Settings → Rules 或组织级配置），作用等同于或强于经典 Branch protection rules。规则可含必需评审、必需状态检查、禁止删除、禁止强推、线性历史、合并队列等；可设 **bypass（绕过）** 列表，允许指定角色、团队或 GitHub App 不受该规则约束。可用性：公开仓库所有当前套餐可用；私有仓库需 GitHub Pro / Team / Enterprise Cloud。
- **merge queue（合并队列）**：把待合入 PR 排入队列，由 GitHub 依次把每个 PR 与最新目标分支及队列中前序 PR 合并后重跑必需检查，通过才合入的机制，用于避免"分支单独为绿、合入主干后破坏主干"。需 CI 工作流监听 `merge_group` 事件才会上报检查。
- **必需状态检查（required status checks）**：合并前必须为成功状态的 CI 检查（check run 或 commit status）。"严格要求"（Require branches to be up to date before merging）指头分支落后目标分支时必须先更新再重跑检查。
- **CODEOWNERS**：仓库内声明路径负责人（用户或团队）的文件，GitHub 从 `.github/CODEOWNERS`、根目录 `CODEOWNERS`、`docs/CODEOWNERS` 依次查找并使用第一个命中项；文件必须位于 PR 的目标分支才生效。
- **OIDC（OpenID Connect）**：GitHub Actions 每个 job 向云厂商出示短期 JWT（含 `sub`、`aud` 等声明），云厂商按预先配置的信任策略核验后签发仅在该 job 生命周期内有效的短期云凭据的机制。需要工作流权限 `id-token: write`，不需要在 Secrets 中保存长期云密钥。
- **Artifact Attestation（制品证明）**：把制品摘要（subject）与构建来源（predicate，默认 SLSA 构建溯源）绑定并用 Sigstore 短期证书签名的可验证声明，以 in-toto 格式保存在 GitHub attestations API。使用 `actions/attest`（取代早期 `actions/attest-build-provenance`）生成，用 `gh attestation verify` 验证。单独的 Artifact Attestations 满足 SLSA v1.0 Build Level 2。
- **SBOM**（Software Bill of Materials）：制品所含组件与依赖的机器可读清单（CycloneDX 或 SPDX），定义见 [deployment/standards.md](../deployment/standards.md)。
- **secret scanning（密钥扫描）**：扫描 Git 历史、所有分支以及 Issue/PR/讨论文本中硬编码凭据的功能；**push protection（推送保护）** 是其在 push 时拦截含密钥提交的部分，被拦截时可填写理由绕过，绕过会生成告警并写入审计日志。可用性：公开仓库自动免费；组织私有/内部仓库需 GitHub Secret Protection（Team 或 Enterprise Cloud）。
- **Dependabot alerts / security updates / version updates**：alerts 是依赖存在已知漏洞时的告警；security updates 是对已知漏洞依赖自动创建修复 PR；version updates 是按 `.github/dependabot.yml` 定期升级依赖版本的 PR。
- **CodeQL / code scanning**：GitHub 的语义代码分析引擎（CodeQL）及其告警展示（code scanning）。支持语言：C/C++、C#、Go、Java/Kotlin、JavaScript/TypeScript、Python、Ruby、Rust、Swift 与 GitHub Actions 工作流；不支持 PHP、Scala 等。可用性：公开仓库可用；组织私有仓库需 GitHub Code Security。
- **细粒度 PAT（fine-grained personal access token）**：限定访问单一用户或组织资源的个人访问令牌，按具体权限授权且必须设置到期时间；与之相对的 **classic PAT** 以宽泛 scope（如 `repo`）授权全部可访问仓库。
- **Private vulnerability reporting（PVR，私密漏洞报告）**：公开仓库中由仓库所有者/管理员开启后，安全研究者通过仓库私有表单提交漏洞报告、不公开细节的机制。
- **GitHub Environment（部署环境）**：工作流 job 通过 `environment:` 引用的部署目标对象，可配置 protection rules（required reviewers、wait timer、deployment branches）与环境级 Secrets；job 必须通过保护规则后才能读取环境 Secrets。可用性：公开仓库所有当前套餐可用；私有/内部仓库的环境、环境 Secrets 与 deployment branches 需 GitHub Pro / Team / Enterprise，而 required reviewers 与 wait timer 仅 GitHub Enterprise Cloud 的私有仓库可用。
- **SemVer**（语义化版本）：`MAJOR.MINOR.PATCH`；**Conventional Commits**：`<type>(<scope>): <description>` 形式的提交信息约定，破坏性变更用 `!` 或 `BREAKING CHANGE:` 脚注标注。两者完整定义分别见 [deployment/standards.md](../deployment/standards.md) 与 [bigtech/coding-standards.md](../bigtech/coding-standards.md)。

## 30 秒红线

- **必须** 组织强制 2FA；外部协作者只授予所需仓库的细粒度权限。
- **必须** `main` 与发布分支由 Rulesets 保护：禁止直接 push、强推、删除；必需评审与 CODEOWNERS 批准；必需 CI 状态检查（且分支为最新）；必需线性历史或合并队列。
- **必须** Actions 顶层 `permissions: contents: read`，按 job 提升；每个 `uses:` 固定到完整 commit SHA。
- **禁止** 在 `pull_request_target` / `workflow_run` 中 checkout 并执行不可信 PR 代码；**禁止** 把不可信输入直接拼接进 `run:`。
- **必须** 云凭据走 OIDC 短期凭据；**禁止** 把长期云密钥写入 Secrets。
- **必须** 开启 Secret scanning + Push protection、Dependabot、CodeQL；**禁止** 提交密钥。

## 1. 组织与仓库设置（强制）

- **必须** 组织所有者对组织开启"Require two-factor authentication"（覆盖成员、外部协作者与 billing managers）；**应当** 同时限制为安全 2FA 方式（passkey、安全密钥、认证器 App、GitHub Mobile），禁止仅用 SMS。验收：组织 Security 设置显示 2FA 已强制；成员与外部协作者均已启用安全 2FA 方式。
- **必须** 按角色授予最小权限；外部协作者只能获得所需仓库的细粒度访问，**禁止** 外部协作者使用 classic PAT 或全量 `repo` scope 令牌访问组织资源。验收：外部协作者清单逐人写明角色与所需仓库；其令牌为 fine-grained、权限限于所需仓库且带到期时间。
- **应当** 新建仓库设为私有；**必须** 公开仓库由所有者/管理员开启 Private vulnerability reporting（PVR）。验收：Security and quality → Reporting 中 Private vulnerability reporting 为 Enabled。
- **必须** 开启 Secret scanning 与 Push protection。条件：公开仓库自动可用；组织私有/内部仓库需 GitHub Secret Protection。当套餐不含该功能时，执行者必须在 CI 加入阻断式密钥扫描（如 gitleaks/trufflehog）并在交付说明登记"平台级 secret scanning / push protection 未开启及原因"。验收：Settings → Security and quality 中两项为 Enabled，或 CI 存在会阻断合并的密钥扫描步骤及登记记录。
- **必须** 开启 Dependabot alerts、Dependabot security updates 与 Dependabot version updates；version updates 由 `.github/dependabot.yml`（见第 6 节）生效，默认每周更新、按 minor/patch 与 major 分组、设置 cooldown（默认 3 天，不作用于 security updates）。验收：Security and quality 中 alerts 与 security updates 已开启；Insights → Dependency graph → Dependabot 的 Recent update jobs 无配置错误。
- **必须** 启用 CodeQL code scanning 或等价 SAST，并覆盖默认分支 push、PR 与每周定时扫描。条件：私有仓库需 GitHub Code Security 才能使用 CodeQL；项目使用 CodeQL 不支持的语言时，使用等价 SAST 并把 SARIF 上传到 code scanning。验收：Security and quality → Code scanning 有最近 7 天内的成功分析，PR 上出现对应检查；`.github/workflows/codeql.yml` 已生成且 `actionlint` 退出码为 0。
- **必须** 仓库只允许团队约定的合并方式（**优先** Squash merge 或 Rebase merge），禁用其余合并方式；该设置必须与第 2 节的"Require linear history"一致（启用线性历史要求仓库允许 squash 或 rebase 合并）。验收：Settings → General → Merge button 仅勾选约定方式，且与 Rulesets 的合并类型要求不冲突。
- **必须** 合并后自动删除源分支（Automatically delete head branches）；默认分支必须为 `main`。验收：该开关为开启状态；仓库默认分支显示 `main`。
- **必须** 维护以下文件：`CODEOWNERS`（模块负责人，按 `.github/CODEOWNERS` 放置）、`SECURITY.md`（漏洞报告渠道）、`CONTRIBUTING.md`（本地开发、提交与评审流程）、PR 模板与 Issue 模板（Bug / Feature / Question 三类）。验收：五类文件存在；`CODEOWNERS` 位于默认分支且覆盖全部顶层模块目录。
- **必须** PR 合并前通过 CI（由第 2 节必需状态检查强制）。
- **禁止**：组织成员用个人 PAT 配置 CI；开放全部合并方式；长期不清理 collaborator；关闭可用的 secret scanning。

## 2. 分支保护 / Rulesets（强制）

- **必须** 执行者使用 Rulesets 保护 `main` 与发布分支（如 `refs/heads/release/**`）。条件：仓库所在套餐不支持 Rulesets（如 GitHub Free 组织的私有仓库）时，改用经典 Branch protection 配置等价规则，并在交付说明登记。验收：`gh api repos/{owner}/{repo}/rulesets` 返回覆盖 `main` 的 active ruleset，或经典保护规则列出全部等价项。
- **必须** Rulesets 启用"Restrict deletions"（禁止删除）与"Block force pushes"（禁止强推），并以"Require a pull request before merging"禁止直接 push。验收：对 `main` 直接 push 或强推被 GitHub 拒绝（规则违规错误），Merge 只能经 PR。
- **必须** "Require a pull request before merging" 要求 1–2 名批准，并同时启用：
  - "Require review from Code Owners"：修改 CODEOWNERS 所辖路径的 PR 必须由对应 code owner 批准；多个 owner 中任一批准即满足；反例：非 owner 的同事批准不能代替 code owner。
  - "Dismiss stale pull request approvals when new commits are pushed"：PR 有新提交后旧批准失效，必须重新批准。
  - **应当** 同时启用 "Require approval of the most recent reviewable push"：至少一名批准人不是最后推送者，防止批准后追加未审代码。
  - 验收：无 code owner 批准时 Merge 被禁用；新 push 后必需批准数归零；批准数不足时 Merge 被禁用。
- **必须** 启用"Require status checks to pass before merging"，列出 CI 全部门禁检查名，并勾选"Require branches to be up to date before merging"（头分支落后目标分支时必须先更新并重跑）。**应当** 把必需检查的来源限定为指定 GitHub App，防止他人或集成伪造同名状态。验收：任一必需检查失败或缺失时无法合并；分支落后目标分支时合并按钮提示更新分支。
- **应当** 按团队合规要求启用"Require signed commits"（只接受 GitHub 标记为 verified 的签名提交）。
- **必须** 启用"Require linear history"（只允许 squash/rebase，禁止 merge commit）或"Require merge queue"，二者至少其一；启用合并队列时还必须满足下一条的 `merge_group` 要求。验收：启用线性历史时含 merge commit 的分支无法合入；启用合并队列时 PR 只能经队列合入。
- **必须** 启用 PR 评论全部解决（conversation resolution）后才允许合并的规则。验收：存在未解决评论的 PR 无法合并。
- **必须** bypass 列表只包含极少数管理员角色或团队（默认仅组织管理员/仓库管理员），并定期审计 bypass 记录；**禁止** 把普通开发者或 CI 机器人加入 bypass。验收：ruleset 的 bypass 列表仅含约定的管理员项；审计日志中 bypass 事件均有对应事故或 PR 记录。
- **应当** 高频合并仓库（如日均合并 PR ≥ 5 个）启用 Merge queue。条件：合并队列在组织的公开仓库任意套餐可用，组织的私有仓库需 GitHub Enterprise Cloud。启用后，所有必需检查工作流必须在 `on:` 中增加 `merge_group:` 触发器，否则检查不会上报、队列合并失败。验收：相关 workflow 含 `merge_group:`；向队列添加 PR 后检查在 `merge_group` 事件上运行并上报；`actionlint` 退出码为 0。
- **必须** 发布使用 SemVer 标签（`vMAJOR.MINOR.PATCH`）；Release 必须生成 release notes（自动生成会列出合并 PR、贡献者与完整变更日志链接，分类规则写在 `.github/release.yml`）并同步更新 `CHANGELOG.md`；发布制品必须附 Artifact Attestation 或 Sigstore 签名（见第 4 节）。验收：Release 页面有标签、release notes 与制品 attestation/签名记录。
- **必须** 紧急修复走 `hotfix/*` 分支 + PR + 加速评审（可减少评审人数但不得为 0，且必需检查仍须通过）；**禁止** 直接推主干或为热修临时关闭规则。验收：热修提交历史中存在 hotfix 分支 PR，无 bypass 记录。
- **禁止**：关闭必需检查；允许管理员常规绕过。

## 3. GitHub Actions 工作流规范（强制）

### 3.1 权限与引用

- **必须** 工作流顶层声明 `permissions: contents: read`；需要写权限的 job 按 job 单独提升（如 `packages: write`、`id-token: write`、`attestations: write`、`security-events: write`、`artifact-metadata: write`）；**禁止** 省略顶层 `permissions`（可能继承仓库默认宽权限）或使用 `permissions: write-all`。验收：`actionlint` 退出码为 0；工作流中无 `write-all`；每个 job 的 `permissions` 与该 job 所需权限一致。
- **必须** 每个 `uses:` 固定到完整 40 位 commit SHA，并在行尾用注释标注对应版本号（如 `# v7.0.1`）；只允许引用官方或已验证组织的 Action；组织策略必须开启"Require actions to be pinned to a full-length commit SHA"并限制允许的 Action 列表（Allow select actions / Marketplace verified creators）。注意：该组织策略不强制可复用工作流按 SHA 引用，本规范要求可复用工作流同样固定 SHA；若项目采用 GitHub 的工作流依赖 lockfile（锁定直接与传递依赖并校验来源），可用 lockfile 替代 SHA 固定。验收：仓库工作流中所有 `uses:` 均为 40 位 SHA 且带版本注释；组织 Actions 策略为限制模式。
- **优先** 使用可复用工作流（`workflow_call`）或组织级 required workflows，避免各仓库复制粘贴大段 YAML；可复用工作流引用同样固定 SHA。验收：重复的构建/部署逻辑收敛到可复用工作流。

### 3.2 不可信输入与事件

- **禁止** 把 `github.event.*`、PR 标题、分支名、commit message、Issue 正文等不可信输入直接插入 `run:` 或 `script:`；**必须** 先经 `env:` 环境变量中转，并在脚本中以带引号方式引用。正例：`env: PR_TITLE: ${{ github.event.pull_request.title }}` 后写 `run: echo "$PR_TITLE"`；反例：`run: echo "${{ github.event.pull_request.title }}"`。验收：工作流中无 `${{ github.event` 直接出现在 `run:`/`script:` 内（grep 与 CodeQL 的 Actions 查询均无告警）。
- **禁止** 在 `pull_request_target` 或 `workflow_run` 工作流中 checkout 并执行不可信 PR 代码（含构建脚本与测试）；确需读取 PR 元数据时，该 job 不得引用 Secrets、不得授予写权限（仅 `contents: read`），且不得与特权 job 共享缓存或制品。验收：含这两个触发器的工作流中没有 checkout PR head 的步骤、没有 `secrets.` 引用、没有写权限。
- **必须** 禁止通过任何配置绕过"fork PR 默认拿不到 Secrets 且 `GITHUB_TOKEN` 只读"的限制；**应当** 保留首次贡献者运行需批准（Approve runs from forks）的设置不关闭。验收：无 `pull_request_target` / `workflow_run` / artifact 传递向 fork 代码暴露 Secrets 或写令牌的路径。

### 3.3 凭据与 OIDC

- **必须** 云凭据通过 GitHub OIDC 获取：job 声明 `id-token: write`，云厂商信任策略按 `sub`（仓库、分支或 Environment）与 `aud` 限制可换取凭据的工作流，运行时换取短期云凭据；**禁止** 把长期云密钥（AK/SK、服务账号 JSON）写入 Secrets。验收：工作流与 Secrets 中无长期云密钥；信任策略的 `sub` 不包含跨仓库宽泛通配（如 `repo:org/*`）；换取的凭据仅在单个 job 内有效。
- **必须** 生产部署 job 绑定 GitHub Environment（如 `environment: production`），并配置 required reviewers（最多 6 人或团队，任一批准即可）、wait timer 与 deployment branches（仅允许受保护分支）；环境 Secrets 只对通过保护规则且来自允许分支的 job 开放。条件：私有仓库的 required reviewers 与 wait timer 仅 GitHub Enterprise Cloud 可用，其它套餐必须在交付说明登记该缺口，并用受保护分支限制与人工发布审批补偿。验收：未获批准时部署 job 挂起；非允许分支无法引用该环境 Secrets。

### 3.4 缓存、制品、运行器与超时

- **禁止** 缓存不可信 PR 可写入的内容；**必须** 缓存键包含锁文件哈希（如 `hashFiles('**/pnpm-lock.yaml')`）与依赖范围，避免跨分支污染；**必须** 制品上传明确 `retention-days`；**禁止** 把敏感产物上传到公开仓库的 artifact（公开仓库 artifact 对任何人可下载）。验收：每个缓存步骤的 `key` 含 `hashFiles` 锁文件哈希；每个 `actions/upload-artifact` 含 `retention-days`。
- **禁止** `curl | bash`、`wget -O - | sh` 等执行未固定版本远程脚本的用法；**必须** 固定工具版本（版本号、校验和，或使用固定 SHA 的 Action）。验收：工作流中无 `curl ... | sh/bash` 模式。
- **必须** 每个工作流设置 `concurrency`（group 含工作流名与 ref；可取消场景设 `cancel-in-progress: true`，生产部署等不可取消场景设 `false`）；每个 job 设置 `timeout-minutes`（不晚于 [deployment/standards.md](../deployment/standards.md) 规定的 15/20/30 分钟档位）。验收：`actionlint` 退出码为 0；每个 job 均有 `timeout-minutes`，每个工作流均有 `concurrency`。
- **禁止** 在公开仓库使用自托管 runner；**必须** 私有仓库自托管 runner 使用临时（ephemeral/JIT）runner，每个 runner 最多执行一个 job、job 结束即销毁、不持久化凭据或缓存，并放入独立 runner group 限制可访问仓库。验收：公开仓库无自托管 runner；自托管 runner 按 JIT/ephemeral 注册。
- **应当** 矩阵 `fail-fast` 按场景决定（需要全量结果时设 `false`）；构建产物必须附 provenance/SBOM（见第 4 节）。
- **禁止**：`actions/checkout` 保留默认的持久凭据（其默认 `persist-credentials: true`，必须显式写 `persist-credentials: false`，除非该 job 确需推送且已最小化权限）；在日志打印 `${{ secrets.* }}` 或未用 `::add-mask::` 掩码的派生敏感值；使用已归档或弃用的 Action；在主工作流中直接 `eval` 输入。验收：所有 checkout 步骤含 `persist-credentials: false`；工作流中无 `echo ${{ secrets.` 之类输出。

## 4. 安全与供应链（强制）

- **必须** CodeQL（或等价 SAST）覆盖默认分支、PR 与每周定时扫描。验收：见第 1 节 CodeQL 验收项。
- **必须** 开启 Secret scanning 与 Push protection；个别绕过必须填写理由，对应告警须按"used in tests / false positive"关闭或跟踪到修复，组织应当配置 delegated bypass 限制可绕过人员。验收：告警列表中无未关闭的"真实密钥"绕过；绕过事件有审计记录。
- **必须** 开启 Dependabot alerts，并对高危漏洞按 [deployment/standards.md](../deployment/standards.md) 第 10 节的修复时限（Critical/High 7 天、Medium 30 天、Low 90 天）设定期限；安全更新 PR 优先于版本更新 PR 处理。验收：每条高危告警有负责人与截止日期，逾期项有升级记录。
- **必须** 构建产出 SBOM（CycloneDX 或 SPDX）；发布制品必须创建 GitHub Artifact Attestations（`actions/attest`，旧名 `actions/attest-build-provenance`；权限 `id-token: write`、`attestations: write`、`contents: read`，容器镜像另需 `packages: write`、`artifact-metadata: write`）或使用 Sigstore/Cosign 签名；部署前必须验证（`gh attestation verify <制品路径> -R <owner>/<repo>` 或 `gh attestation verify oci://<registry>/<image>@sha256:<digest> -R <owner>/<repo>`；SBOM 证明加 `--predicate-type`）。条件：私有/内部仓库的 Artifact Attestations 仅 GitHub Enterprise Cloud 可用，其余套餐必须改用 Sigstore/Cosign 签名并部署前验签。验收：发布流水线存在 attest 或 sign 步骤；部署 job 含 verify 步骤且失败即中止。
- **必须** 依赖变更经 PR 与 CI；新增依赖必须满足 [quality/100k-quality-spec.md](../quality/100k-quality-spec.md) 第 7 节准入条件（Q7.1）。验收：PR 含依赖核对结论或依赖评审检查通过。
- **必须** 漏洞响应走 `SECURITY.md` + PVR（私有仓库按 `SECURITY.md` 指定渠道）；严重漏洞必须优先修复并发布安全版本。验收：`SECURITY.md` 中的渠道可用；安全公告关联修复版本标签。
- **必须** 供应链满足：Actions 固定 SHA 或 lockfile；容器镜像引用固定摘要（`@sha256:<digest>`）；只从可信 registry 拉取；生产只用已扫描且已签名/已证明的制品。验收：生产部署引用摘要而非可变标签；拉取来源在允许列表内。
- **禁止**：把密钥提交进仓库（即使删除也留在 Git 历史中，泄露后必须立即轮换并审计访问记录）；在 PR 评论或 Issue 中粘贴敏感信息；在公开仓库日志打印环境变量。

## 5. PR / Issue 与协作（强制）

- **必须** 提交信息遵循 Conventional Commits（或团队统一约定）并说明"为什么"；破坏性变更必须用 `!` 或 `BREAKING CHANGE:` 标注。验收：PR 内提交信息匹配约定格式；破坏性变更可被提交解析工具识别。
- **必须** 一个 PR 只做一件事；有效变更必须 ≤ 400 行（口径与豁免以 [quality/100k-quality-spec.md](../quality/100k-quality-spec.md) Q5.1 为准，生成代码、lockfile、迁移文件不计），超过必须拆分或按 quality 第 12 节取得豁免。验收：CI 输出有效变更行数；超过 400 行且无豁免编号即阻断。
- **必须** PR 正文按模板填写：目的、变更内容、验证方式、风险、回滚、未覆盖 / 不确定项与 DoD 检查项；必须关联 Issue（`Closes #<编号>`，确无关联 Issue 时在"目的"中写明原因）；破坏性变更必须标注并附迁移说明。验收：新建 PR 自动带出模板；必填项无空缺。
- **必须** 每个 PR 至少 1 名非作者且有写权限的评审人批准；CODEOWNERS 所辖路径必须由 code owner 批准；所有评审评论解决后才能合并；**禁止** 自我批准或绕过规则合并。验收：规则与合并记录显示非作者批准与 code owner 批准；无未解决评论。
- **必须** Issue 使用模板（Bug / Feature / Question）；标签与负责人必须明确；优先级与期限必须可见。验收：新建 Issue 使用模板；每条打开的 Issue 有标签、负责人与优先级/期限字段（Question 除外可无期限）。
- **禁止** 在公开 Issue、PR 或讨论区讨论安全漏洞细节；敏感安全问题必须走 PVR 或 `SECURITY.md` 指定渠道。
- **必须** Release 包含：SemVer 标签 + release notes（自动生成或手写）+ 更新后的 `CHANGELOG.md`；制品附 attestation 或签名。验收：Release 页面四项齐全并可访问。
- **禁止**：强制推送已共享分支；把大段无关重排或格式化混入 PR；用 `git commit --amend` 或 rebase 改写已共享历史（共享分支纠错用 revert）。

## 6. 平台配置生成到项目

从 `templates/github/` 复制到项目 `.github/` 与根目录（与 [platforms/README.md](README.md) 及 SKILL.md 第 7.3 节清单一致）：

- `dependabot.yml` → `.github/dependabot.yml`；占位符 `<PACKAGE_ECOSYSTEM>`（多生态时复制 `updates` 条目，每个条目一个生态，删除项目不使用的条目）；文件必须位于默认分支才生效。生成后验证：`npx --yes prettier --check .github/dependabot.yml` 退出码为 0；Insights → Dependency graph → Dependabot 无配置错误。
- `workflows/codeql.yml` → `.github/workflows/codeql.yml`；占位符 `<CODEQL_LANGUAGE>`、`<CODEQL_BUILD_MODE>`（取值与语言兼容关系见模板头部注释）；若仓库已启用 CodeQL default setup，必须先关闭再启用该 advanced setup 工作流。生成后验证：`actionlint .github/workflows/codeql.yml` 退出码为 0；`gh workflow view codeql.yml --yaml` 可读到工作流。
- `pull_request_template.md` → `.github/pull_request_template.md`；占位符 `<ISSUE_NUMBER>`。生成后验证：合并到默认分支后新建 PR，正文自动带出模板。
- `ISSUE_TEMPLATE/bug_report.md`、`ISSUE_TEMPLATE/feature_request.md`、`ISSUE_TEMPLATE/question.md` → `.github/ISSUE_TEMPLATE/`。格式约束：YAML front matter 必须在文件第一行，`name`（超过 3 个字符）与 `about` 为必需键。生成后验证：New issue 选择器出现三个模板。
- `SECURITY.md` → `SECURITY.md`；占位符 `<SECURITY_EMAIL>`、`<SLA_DAYS>`。生成后验证：Security and quality → Reporting → Security policy 正常渲染且占位符已替换。

Rulesets 必须在仓库 Settings → Rules → New ruleset 配置（或在组织级统一配置），字段以 GitHub 最新文档为准。生成到项目的配置必须按 [SKILL.md](../SKILL.md) 第 7.2 节完成占位符替换与工具验证。

## 7. 交付前自查（强制）

- [ ] 组织已强制 2FA（安全方式），成员按角色最小权限，外部协作者仅细粒度权限；公开仓库已开启 PVR。
- [ ] Rulesets 保护 `main` 与发布分支：必需评审（1–2 人）、CODEOWNERS 批准、新提交撤销旧批准、必需状态检查且分支最新、线性历史或合并队列、禁止删除与强推、评论全部解决；bypass 仅限管理员并有审计。
- [ ] Actions 顶层 `permissions: contents: read`、按 job 提升、每个 `uses:` 固定完整 SHA、checkout 设 `persist-credentials: false`；无 `pull_request_target` / `workflow_run` 执行不可信代码，无不可信输入直插 `run:`。
- [ ] 云凭据走 OIDC（`id-token: write` + 受限信任策略），生产部署绑定受保护 Environment 与必需评审，Secrets 不出现在日志。
- [ ] Secret scanning + Push protection、Dependabot alerts / security updates / version updates、CodeQL（或等价 SAST）均已启用；不支持的套餐已有补偿措施与登记。
- [ ] PR 模板、三个 Issue 模板、`SECURITY.md`、`CODEOWNERS`、`CONTRIBUTING.md` 齐全且占位符已替换。
- [ ] 发布包含 SemVer 标签 + release notes + CHANGELOG + attestation/签名或 SBOM，部署前已验证。

## 本文件不定义

- CI 门禁清单、流水线阶段顺序、制品构建/推送与部署后验签的流水线实现、SBOM 与签名的部署要求 → [deployment/standards.md](../deployment/standards.md)
- 数值阈值（PR 有效变更行数、覆盖率、文件/函数复杂度、模块规模）、依赖准入条件、豁免流程与 DoD → [quality/100k-quality-spec.md](../quality/100k-quality-spec.md)；`CODEOWNERS` 模板生成 → [quality/README.md](../quality/README.md)
- GitLab 对应机制（受保护分支、MR、CI/CD 安全、安全扫描） → [gitlab.md](gitlab.md)
- 提交信息格式、评审风格与编码规范 → [bigtech/coding-standards.md](../bigtech/coding-standards.md)
- 项目自动审计与死代码清理 → [audit/project-audit.md](../audit/project-audit.md)
- 容器镜像构建、镜像扫描实现与服务器加固 → [server/standards.md](../server/standards.md)、[deployment/standards.md](../deployment/standards.md)
- 后端 API 契约、认证授权与健康检查接口 → [backend/standards.md](../backend/standards.md)
- 本模块模板清单、占位符与生成说明 → [README.md](README.md) 与 `templates/github/`
