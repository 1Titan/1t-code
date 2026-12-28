# 提交信息规范（Conventional Commits 1.0.0 + SemVer 2.0.0）

> 用途：约束 git 提交信息格式与语义化版本映射，供 CHANGELOG 生成、版本计算、本地提交钩子与 CI 评审检查使用。生成位置：合并进项目 `CONTRIBUTING.md` 或 `.github/CONTRIBUTING.md`（GitLab 项目放 `CONTRIBUTING.md`）。
> 占位符：唯一占位符为 `<COMMIT_LINT_COMMAND>`（第 9、10 节），生成后必须替换为项目实际校验命令；正文中的 `<type>`、`<scope>`、`<summary>`、`<description>`、`<body>`、`<footer>`、`<token>`、`<value>`、`<issue>`、`<sha>`、`<identifier>`、`<what changed + migration steps>` 是格式语法，不是占位符，不替换。
> 规范：本模板细化 [Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/) 与 [SemVer 2.0.0](https://semver.org/)（项目规则严于官方规范处已在对应条目注明）。关联规范：[编码规范](../coding-standards.md)（第 8、9 节）、[质量规范](../../quality/100k-quality-spec.md)、[GitHub 规范](../../platforms/github.md)、[GitLab 规范](../../platforms/gitlab.md)。
>
> 填写规则：生成到项目后，必须把上方关联规范链接替换为项目内对应文档路径，不得保留相对本 skill 的链接；合并进 `CONTRIBUTING.md` 后删除本说明块中不适用的部分并替换 `<COMMIT_LINT_COMMAND>`。标记词：**必须** / **禁止** = 硬约束；**应当** = 默认执行，偏离须在 PR 描述写明理由。本文“判定”给出可执行的检查条件；所有英文示例中的 `<...>` 均为格式语法。

## 1. 提交信息结构（强制）

```
<type>(<scope>)!: <summary>

<body>

<footer>
```

- **规则 1.1 标题语法**：第一行必须匹配正则 `^(feat|fix|perf|refactor|docs|test|build|ci|chore|revert)(\([a-z][a-z0-9-]*\))?!?: \S.*$`。
  - 判定：对 `git log -1 --format=%s` 的返回值运行该正则，必须匹配；`type` 必须取自第 2 节取值表；冒号后必须恰好一个半角空格。
  - 正例：`feat(api): add cursor pagination`
  - 反例：`feat:add cursor pagination`（冒号后缺空格）、`Feat(api): add x`（type 大写）、`feature(api): add x`（type 不在取值表）。
- **规则 1.2 `!` 位置**：`!` 只能紧贴 `:` 之前，且仅用于破坏性变更。
  - 判定：标题中 `!` 只允许出现在 `)`（或 `type`）与 `:` 之间，出现次数为 1 或 0。
  - 正例：`feat(api)!: drop v1 pagination`；反例：`!feat(api): drop v1`、`feat(api): drop v1!`。
- **规则 1.3 summary 长度与标点**：`<summary>` 不超过 50 个字符；完整标题不超过 72 个字符；结尾禁止出现句号（`.` 或 `。`）。
  - 判定：`awk '{print length($0)}'` 或等价脚本按 Unicode 码点计数，`summary ≤ 50` 且 `标题 ≤ 72`；末字符不得为 `.` 或 `。`。
  - 正例：`fix(auth): reject expired session tokens`；反例：`feat: add export.`（句号结尾）、`feat(api): add a very long summary that goes far beyond fifty characters (共 63 字符)`。
- **规则 1.4 summary 祈使句**：英文 summary 必须使用祈使句（动词原形开头，小写首字母），中文 summary 必须使用动宾短语描述“改了什么”。
  - 判定：把 summary 代入 `This commit will <summary>` 能读通即合格；英文 summary 不得以 `added`/`fixes`/`fixed`/`adding`/`updated`/`updates` 等过去式或第三人称形式开头。
  - 正例：`add CSV export to order list`、`修复订单列表分页越界`；反例：`added CSV export`、`fixes bug`、`更新了代码`。
- **规则 1.5 空行分隔**：标题与 `body` 之间、`body` 与 `footer` 之间必须各有一个空行；没有 `body` 时，`footer` 必须直接跟在标题后的空行之后。
  - 判定：`git log -1 --format=%B` 的标题行下一行若存在 `body` 必须为空行；`body` 最后一段与首个 `footer` 之间必须为空行。
  - 正例：`fix: reject expired tokens` + 空行 + `body` + 空行 + `Fixes #123`；反例：标题下一行直接写正文（无空行），或 `footer` 紧贴 `body` 末行。
- **规则 1.6 行宽**：`body` 与 `footer` 每行应当不超过 72 字符；中文字符按显示宽度 2 计。
  - 判定：按东亚宽字符宽度计算，单行宽度 ≤ 72。
- **规则 1.7 单一逻辑变更**：一次提交必须只包含一个逻辑变更；重构与功能改动必须分开提交，禁止夹带无关格式化或重排。
  - 判定：变更文件清单能用本提交的 summary 一句话概括；重构且行为不变与新增/修复行为同时出现，或出现与主题无关的纯格式化 diff 即为违规。
  - 正例：`refactor(parser): extract token cursor` 仅含等价重构；反例：`refactor: extract cursor and add YAML support`（混合重构与功能）。

## 2. type 取值表（必须取其一）

| type | 含义（判定条件） | 响应式版本影响 | 示例 summary |
| --- | --- | --- | --- |
| `feat` | 新增用户可见功能或公开 API 能力 | MINOR | `add CSV export to order list` |
| `fix` | 修复错误行为或缺陷，且存在可复现路径 | PATCH | `reject expired session tokens` |
| `perf` | 性能优化，不改变外部行为 | PATCH | `cache user lookup by id` |
| `refactor` | 等价重构，不新增功能、不修复缺陷、不改变外部行为 | 无 | `extract invoice tax calculation` |
| `docs` | 仅文档与注释变更，不改可执行代码 | 无 | `document retry policy` |
| `test` | 仅测试代码或测试夹具变更 | 无 | `cover retry backoff on timeout` |
| `build` | 构建系统、包管理器或依赖清单/锁文件变更 | 无固定映射；PUBLIC API 受影响时按第 6 节评估 | `bump vite to 7.1` |
| `ci` | 仅 CI/CD 流水线与自动化脚本变更 | 无 | `cache dependencies in lint job` |
| `chore` | 其他不修改源码行为的杂项（清理、脚本、配置） | 无 | `remove unused fixture` |
| `revert` | 回滚既有提交 | 按被回滚变更评估（破坏性回滚见第 6 节） | `revert CSV export in order list` |

- **规则 2.1 type 判定顺序**：按“是否新增用户可见能力 → `feat`；是否修复错误且有复现路径 → `fix`；是否仅改非行为性结构 → `refactor`；是否仅改单一非源码资产”依次判定；无法归入上表时按 `chore` 并确认不是文档（`docs`）、测试（`test`）、构建（`build`）、CI（`ci`）中任一更具体类型。
  - 正例：`docs(readme): document retry policy`（只改 README）；反例：`chore: update README`（应使用 `docs`）、`fix: rename variable`（无错误修复，应为 `refactor`）。
- **规则 2.2 禁止自造 type**：新增 type 必须先在 `CONTRIBUTING.md` 与提交校验配置中登记，禁止临时自造。
  - 正例：`test(parser): cover empty input`；反例：`feature: add login`、`hotfix: patch crash`、`wip: tmp`。
- **规则 2.3 多 type 拆分**：同一提交同时命中多个 type 时，必须拆分为多个提交，每个提交按主变更选择 type。
  - 判定：提交 diff 同时满足两类条件（例如既新增 `feat` 又只含测试改动可合并为 feat 的测试，但“修复缺陷 + 新增无关功能”必须拆分）。
  - 正例：`fix(auth): reject expired tokens` 与 `feat(auth): add refresh token rotation` 两个提交；反例：`feat(auth): add refresh and fix expired token bug`。

## 3. scope 规则

- **规则 3.1 scope 格式**：`scope` 必须为小写模块名或目录名，只含小写字母、数字与连字符，正则 `^[a-z][a-z0-9-]*$`；禁止大写、下划线、斜杠、空格与点。
  - 正例：`fix(auth): ...`、`feat(order-list): ...`；反例：`fix(Auth): ...`、`feat(user_profile): ...`、`feat(api/v2): ...`。
- **规则 3.2 scope 省略条件**：变更影响全局配置或无法归属单一模块时应当省略括号；省略后标题必须仍符合规则 1.1。
  - 正例：`chore: bump node to 24`、`docs: fix typo in CONTRIBUTING`；反例：`chore(root): bump node to 24`、`docs(*): fix typo`（禁止用占位 scope）。
- **规则 3.3 scope 唯一性**：同一模块在全仓库必须只使用一个 scope 名称，`scope` 清单应当登记在 `CONTRIBUTING.md`。
  - 判定：`git log --format=%s | grep -oE '^[a-z]+\([^)]+\)' | sort -u` 中同一目录只出现一种写法；`api` 与 `API`、`user` 与 `users` 并存即为违规。

## 4. body 规则

- **规则 4.1 何时必须写 body**：存在“为什么改”“影响范围”“验证方式”任一信息时，必须写 `body`；`body` 禁止复述 `summary`。
  - 判定：删掉 `body` 后评审者无法回答“为什么这样改”或“如何验证”即必须补写；`body` 首句与 `summary` 仅措辞不同视为复述。
  - 正例：`body` 写“旧实现每请求重查数据库，导致 P95 升高；改为按用户 id 缓存 60s，附压测对比”；反例：`summary` 为 `cache user lookup by id`，`body` 仍写 `cache user lookup by id`。
- **规则 4.2 fix 与 perf 的必填内容**：缺陷修复的 `body` 必须写明复现条件、根因、修复方式；性能优化的 `body` 必须写明优化前后的指标数据（指标名、数值、测量条件）。
  - 正例：`复现：token 过期后仍返回 200；根因：未校验 exp；修复：校验 exp 并返回 401`；反例：`fix(auth): fix expired token` 无 `body`。
- **规则 4.3 问题单编号位置**：一次提交关联多个问题单时，问题单编号必须写在 `footer`，禁止只写在 `body`。
  - 正例：`footer` 写 `Refs: #12, #34`；反例：`body` 写“关联 #12 与 #34”而 `footer` 缺省。

## 5. footer 规则

- **规则 5.1 footer 语法**：每个 `footer` 行必须匹配 `^([A-Za-z][A-Za-z0-9-]*|BREAKING CHANGE)(: | #)\S.*$`，即 `<token>: <value>` 或 `<token> #<value>`；`token` 中的空格必须用 `-` 代替（如 `Reviewed-by`、`Co-authored-by`）。
  - 判定：逐行匹配上述正则；`token` 含空格（`BREAKING CHANGE` 除外）或不含 `: ` / ` #` 分隔符即违规。
  - 正例：`Reviewed-by: @alice`、`Co-authored-by: Bob <bob@example.com>`、`Refs #123`、`Refs: #123`；反例：`Reviewed by: alice`、`Co-authored by Bob`、`Fixes：#123`（全角冒号）。
- **规则 5.2 破坏性变更双标记**：破坏性变更必须同时满足两条：标题在 type/scope 后加 `!`；`footer` 写 `BREAKING CHANGE: <what changed + migration steps>`，关键字必须全大写（`BREAKING-CHANGE:` 为官方同义写法，本项目统一用空格形式）。本规则严于 Conventional Commits 1.0.0（官方允许仅用 `!` 省略 footer 说明）。
  - 判定：标题含 `!` 且 footer 存在以 `BREAKING CHANGE: ` 开头且包含迁移步骤的行，二者缺一即违规。
  - 正例：标题 `feat(api)!: drop v1 pagination` + footer `BREAKING CHANGE: 合并 page 与 pageSize 为 cursor；客户端改用 nextCursor 翻页。`；反例：只写 `feat(api)!: drop v1 pagination` 无 footer，或只写 `breaking change: ...` 小写关键字。
- **规则 5.3 关闭与关联问题单**：关闭问题单必须使用 `Fixes #<issue>`；仅关联不关闭必须使用 `Refs: #<issue>`。
  - 判定：需要自动关闭的提交检查 `git log -1 --format=%B | grep -E '^Fixes #[0-9]+'` 命中；仅关联时使用 `Refs: #<issue>`，不得写 `Fixes` 以免误关闭。
  - 正例：`Fixes #123`、`Refs: #456`；反例：`fixes: #123`（关键字小写且缺自动关闭规范写法）、`Close #123`（不在约定 token 白名单）。
- **规则 5.4 回滚提交**：`revert` 提交的 `footer` 必须用 `Refs:` 列出被回滚提交的完整 SHA（多个用逗号分隔）。
  - 正例：`revert: remove CSV export path` + `Refs: 676104e, a215868`；反例：`revert: undo last commit` 无 SHA。
- **规则 5.5 敏感信息禁止**：禁止在提交信息（含 summary、body、footer）中写入密钥、令牌、密码、个人敏感信息或内部主机地址。
  - 判定：对提交信息执行密钥扫描规则或关键词检索（`password`、`token=`、`secret`、内网 IP 等）；命中即阻断。
  - 正例：`fix(api): rotate session signing key`；反例：`fix(api): use token=abc123 for prod`。

## 6. 破坏性变更与 SemVer 2.0.0 映射（强制）

- **规则 6.1 版本号语法**：版本号必须遵循 SemVer 2.0.0：`MAJOR.MINOR.PATCH`，每段为非负整数且禁止前导零；可选预发布 `-<identifier>` 与构建元数据 `+<identifier>`，标识符仅允许 ASCII 字母、数字与连字符 `[0-9A-Za-z-]`，各段不得为空；数字型标识符禁止前导零。官方校验正则：`^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:-((?:0|[1-9]\d*|\d*[a-zA-Z-][0-9a-zA-Z-]*)(?:\.(?:0|[1-9]\d*|\d*[a-zA-Z-][0-9a-zA-Z-]*))*))?(?:\+([0-9a-zA-Z-]+(?:\.[0-9a-zA-Z-]+)*))?$`。
  - 正例：`1.0.0`、`2.0.0-rc.1`、`1.4.2+exp.sha.5114f85`；反例：`1.2`、`1.02.0`、`1.0.0-01`、`v1.0.0`（tag 可带 `v` 前缀，版本号本身不带）。
- **规则 6.2 提交到版本递增映射**：`feat` 递增 MINOR 并把 PATCH 清零；`fix`（及不破坏外部行为的 `perf`/`build` 修复类变更）递增 PATCH；破坏性变更递增 MAJOR 并把 MINOR、PATCH 清零，不论其 `type` 是 `feat` 还是 `fix`；`refactor`/`docs`/`test`/`ci`/`chore` 不单独触发版本递增。公开 API 的功能被标记为废弃时，MINOR 必须递增。
  - 判定：对两次发布之间的全部提交运行映射：存在 `BREAKING CHANGE` 或 `!` → MAJOR+1；否则存在 `feat` → MINOR+1；否则存在 `fix` → PATCH+1；都没有则不发版或视项目发布节奏处理。
  - 正例：`fix!` 提交使 `1.4.2 → 2.0.0`；反例：破坏性变更只使 `1.4.2 → 1.5.0`。
- **规则 6.3 0.y.z 与 1.0.0**：`0.y.z` 为初始开发阶段，任何内容随时可变，公开 API 不应视为稳定，但仍必须遵守本规范的格式与 `BREAKING CHANGE` 标注；`1.0.0` 定义公开 API，此后按规则 6.2 递增。
  - 正例：`0.3.0` 到 `0.4.0` 含破坏性变更且标注 `BREAKING CHANGE:`；反例：以“还在 0.x 阶段”为由省略 `!` 与 `BREAKING CHANGE:`。
- **规则 6.4 已发布版本不可变**：已发布版本的内容禁止修改，任何修复必须发布新版本；禁止直接热改已发布的制品或标签内容。
- **规则 6.5 预发布与构建元数据的优先级**：预发布版本写作 `X.Y.Z-<identifier>`，优先级低于对应的正式版本并参与版本比较（数字标识符按数值比较、非数字按 ASCII 字典序比较、数字标识符优先级低于非数字、前缀相同的标识符集合越多优先级越高）；构建元数据写作 `X.Y.Z+<identifier>`，必须被忽略、不参与优先级比较。
  - 判定：`1.0.0-alpha < 1.0.0-alpha.1 < 1.0.0-alpha.beta < 1.0.0-beta < 1.0.0-beta.2 < 1.0.0-beta.11 < 1.0.0-rc.1 < 1.0.0`；`1.0.0+build.1` 与 `1.0.0+build.2` 优先级相同。
  - 正例：发布候选按 `2.0.0-rc.1 → 2.0.0-rc.2 → 2.0.0` 递增；反例：认为 `1.0.0-rc.1` 高于 `1.0.0`（预发布优先级更低）。
- **规则 6.6 CHANGELOG**：CHANGELOG 必须由提交信息自动生成或按上述映射手工维护；破坏性变更必须单独成节并附迁移步骤；发布说明必须列出破坏性变更与迁移步骤。

## 7. 禁止事项（命中即阻断）

- **规则 7.1 无信息 summary**：禁止使用 `update`、`fix bug`、`changes`、`wip`、`tmp`、`misc`、`various`、`stuff` 等无信息 summary；禁止空提交信息与纯标点 summary。
  - 判定：`summary` 去空白后长度 < 3、仅含标点、或完全等于上述禁用词（忽略大小写）即违规。
  - 正例：`fix(cache): evict stale user entries`；反例：`update`、`fix bug`、`wip`、`...`。
- **规则 7.2 混合提交**：禁止在一次提交中混合重构与功能、混合格式化与逻辑修改、混入无关重排。
  - 判定：diff 中存在与本提交主题无关的整文件格式化、重排或重命名即违规，必须拆出。
- **规则 7.3 绕过校验**：禁止为了通过校验而使用 `--no-verify`、关闭钩子或放宽提交校验规则；确需豁免必须按[质量规范](../../quality/100k-quality-spec.md)的豁免流程记录为 `EX-NNN`。
- **规则 7.4 敏感与隐私**：禁止在 `summary` 中引用无法公开的工单标题、客户名称或人员姓名（关联工单改用 `footer` 编号，见规则 4.3）。

## 8. 正例与反例

| 判定 | 提交信息 | 原因 |
| --- | --- | --- |
| 正例 | `fix(auth): reject expired session tokens` | 合法 type/scope，祈使句，标题 ≤ 72 字符 |
| 正例 | `feat(api)!: drop v1 pagination`<br><br>`BREAKING CHANGE: 合并 page 与 pageSize 为 cursor；客户端改用 nextCursor 翻页。` | `!` 与 `BREAKING CHANGE:` 同时存在，写明迁移步骤 |
| 正例 | `perf(db): index order lookup by user`<br><br>P95 查询延迟 420ms → 38ms（10k 订单，本地压测）。 | 性能优化写明前后指标 |
| 正例 | `revert: remove CSV export path`<br><br>`Refs: 676104e, a215868` | 回滚用 `Refs:` 列出被回滚 SHA |
| 反例 | `fix: fixed bug` | summary 无信息且非祈使句 |
| 反例 | `update code` | 缺少 type |
| 反例 | `feat:add export` | 冒号后缺少空格 |
| 反例 | `feat: add export.` | summary 以句号结尾 |
| 反例 | `feat(api)!: drop v1 pagination`（无 footer） | 缺少 `BREAKING CHANGE:` 迁移说明 |
| 反例 | `refactor: rewrite parser and add YAML support` | 同一提交混合重构与功能 |
| 反例 | `WIP` | 无信息且不在 type 取值表 |

## 9. 校验与落地

- 提交前必须运行 `<COMMIT_LINT_COMMAND>`（例如 commitlint 读取仓库内 `commitlint.config.*`，配置需覆盖第 1–7 节的标题正则、type 枚举、长度、footer 语法与 `BREAKING CHANGE` 规则），退出码必须为 0；CI 必须对 PR 的全部提交执行同一校验。
- 提交钩子应当与 CI 使用同一份配置，本地与 CI 规则一致；禁止在钩子或 CI 中排除部分提交。
- 合并策略应当使用 squash 并保留符合本规范的提交信息；PR/MR 标题必须采用与提交标题相同的格式。
- 版本发布应当由提交信息自动计算下一版本号（见第 6 节映射）并更新 CHANGELOG；发布后核对生成版本号是否匹配 SemVer 正则。

## 10. 检查表

- [ ] 标题符合 `<type>(<scope>)!: <summary>`（匹配规则 1.1 正则），type 在取值表内，summary 为祈使句且 ≤ 50 字符，标题 ≤ 72 字符且不以句号结尾。
- [ ] scope 为小写模块名（正则 `^[a-z][a-z0-9-]*$`）或按规则 3.2 省略。
- [ ] 一次提交只含一个逻辑变更；重构与功能未混合。
- [ ] `body` 写明了原因、影响与验证方式；`fix`/`perf` 含必填内容；问题单编号在 `footer`。
- [ ] 破坏性变更同时有 `!` 与全大写 `BREAKING CHANGE:` 迁移说明，并按 SemVer 递增 MAJOR。
- [ ] 版本号通过 SemVer 正则；预发布与构建元数据格式与优先级符合规则 6.5。
- [ ] `<COMMIT_LINT_COMMAND>` 与 CI 校验退出码为 0；未使用 `--no-verify`；提交信息无敏感信息。
