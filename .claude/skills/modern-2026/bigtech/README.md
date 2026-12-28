# bigtech —— 大厂编码规范与设计系统

**定位**：编码风格、错误日志、类型、并发、测试、评审、提交与版本规则，以及设计系统选型与组件规范的唯一来源；基础设计原则与可访问性底线以 [../design/ui-design.md](../design/ui-design.md) 为准。

## 何时读取（触发条件）

满足任一条件时读取对应规范：

- 写、评审或重构任何代码（命名、结构、错误与日志、类型、并发、测试、评审）→ 必读 [coding-standards.md](coding-standards.md)。
- 写提交信息、评审 PR、维护 CHANGELOG、计算语义化版本 → 必读 `coding-standards.md` 第 8、9 节与 [templates/commit-convention.md](templates/commit-convention.md)。
- 新项目选设计系统、搭建组件库或组件规范、生成或调整设计令牌、实现页面与组件 → 必读 [frontend-design-standards.md](frontend-design-standards.md)；并按 [SKILL.md](../SKILL.md) 第 3 节路由同时读取 [../design/ui-design.md](../design/ui-design.md) 与 [../frontend/standards.md](../frontend/standards.md)。
- 与项目既有规范冲突 → 以项目为准但不得低于本模块底线，偏离项必须写入交付说明。

## 必读规范

- [coding-standards.md](coding-standards.md)：30 秒红线；1 规范来源与定位（Google Style Guides、Google Code Review、Airbnb、Meta、Microsoft TypeScript、Uber Go、Rust API Guidelines、Linux Kernel、Alibaba Java、PEP 8、Swift API Design、Conventional Commits + SemVer）；2 通用命名；3 结构与函数；4 错误处理与日志；5 类型与数据；6 并发与资源；7 测试；8 代码评审；9 提交与版本文档；10 落地检查表。
- [frontend-design-standards.md](frontend-design-standards.md)：30 秒红线；1 主流设计系统对照与选型（15 套，选型规则强制）；2 令牌与设计代码同源；3 企业级组件规范；4 自适应与密度的实现约定；5 采用与交付流程；6 交付前自查。

## 核心强制项

1. **风格基线唯一且工具化**：每个项目必须选定一套与语言匹配的官方风格指南作为格式基线，由格式化、lint、类型检查工具强制执行并进入 CI；禁止多套混用；风格问题由工具裁决，评审中禁止争论格式风格。
2. **代码底线**：命名必须表达意图与单位，禁止 `data`/`info`/`temp`/`foo` 类命名与魔法数字；禁止无理由的 `any`/`Any`/`interface{}`；错误必须显式处理并保留 cause 链，禁止空 catch、吞异常、在日志中记录密钥与个人敏感信息；所有外部调用必须设置超时、取消与重试上限；禁止无界队列与无界缓存；函数、文件、复杂度、嵌套、参数与覆盖率必须满足 [quality 规范](../quality/100k-quality-spec.md) 当前档位，禁止降低阈值或关闭规则绕过。
3. **提交与版本**：提交信息必须遵循 Conventional Commits 1.0.0，标题为 `<type>(<scope>)!: <summary>`，`type` 只能取 `feat`/`fix`/`perf`/`refactor`/`docs`/`test`/`build`/`ci`/`chore`/`revert` 之一；破坏性变更必须同时写 `!` 与 `BREAKING CHANGE:` 脚注，并按 SemVer 2.0.0 递增 MAJOR；提交前必须运行 `<COMMIT_LINT_COMMAND>` 且退出码为 0，CI 对 PR 全部提交执行同一校验，禁止 `--no-verify` 或放宽校验；一次提交只含一个逻辑变更，重构与功能必须分开提交；每个 PR 必须经评审且评论全部解决后合并，禁止自我批准。
4. **设计系统只选一套并写 ADR**：新项目必须只选一套成熟设计系统或其组件库作基线，选型结论必须按 [ADR 模板](../quality/templates/adr-template.md) 写入 `docs/adr/NNNN-title.md`（选了什么、为什么、替代方案、定制范围）；禁止混搭多套组件外观，禁止引入 Material 2、Ant Design 4 及更早、Bootstrap 3/4 视觉；已有项目必须先统一令牌与基础组件再替换页面，禁止新旧两套视觉长期并存。
5. **令牌与组件**：令牌必须遵循 W3C DTCG 2025.10（Design Tokens Format Module 2025.10 + Color Module 2025.10）三层 `primitive → semantic → component`，颜色用 OKLCH 对象值（`colorSpace: "oklch"` + `components` + 可选 `alpha`），主题只覆盖 semantic 层，组件只消费 semantic/component 令牌，设计与代码令牌必须同源并自动导入导出；组件 API 必须语义化（`variant`/`size`/`tone`/`loading`/`disabled`/`invalid`/`readonly`），状态矩阵覆盖 default、hover、focus-visible、active、selected、disabled、loading、error、readonly、empty 且亮/暗/高对比三主题齐全；禁止改组件库源码、全局 CSS 覆盖组件、复制组件后自行演化。

## 生成到项目的文件

`templates/` 下共 2 个模板，均为语言无关骨架：

| 模板文件 | 生成到项目 | 头部与占位符 | 约束与说明 |
| --- | --- | --- | --- |
| [`templates/tokens.dtcg.json`](templates/tokens.dtcg.json) | `design/tokens.json` | 无头部注释、无占位符；根 `$description` 标明依据 DTCG Format Module 2025.10 + Color Module 2025.10、三层结构与 OKLCH 规则 | 示例令牌集（color/space/size/radius/font/typography/shadow/motion/z/component）；按所选设计系统替换令牌值与名称，保留三层引用关系；规范链接见 `frontend-design-standards.md` 第 2 节；生成后必须能被 JSON 解析器解析且引用目标存在 |
| [`templates/commit-convention.md`](templates/commit-convention.md) | 合并进项目 `CONTRIBUTING.md` 或 `.github/CONTRIBUTING.md`（GitLab 项目放 `CONTRIBUTING.md`） | 头部为引用块（非注释），含用途、生成位置、关联规范链接（编码规范、质量规范、GitHub 规范、GitLab 规范）与填写规则；唯一占位符 `<COMMIT_LINT_COMMAND>`（第 9、10 节）；正文 `<type>`、`<scope>`、`<summary>` 等为格式语法，不是占位符 | 头部要求：生成到项目后必须把上方关联规范链接替换为项目内对应文档路径，不得保留相对本 skill 的链接；合并后运行 `<COMMIT_LINT_COMMAND>` 对最近提交校验，退出码必须为 0 |

- 头部引用块的关联规范链接相对模板文件本身（位于本 skill 的 `bigtech/templates/`），复制到项目后不指向项目文件 → 按项目文档布局改写或删除，不得留下悬空链接。

## 关联模块与边界

- 基础设计原则、令牌分类与命名清单、布局响应式、组件状态与 ARIA、WCAG 2.2、i18n、UX 写作、数据可视化：[../design/ui-design.md](../design/ui-design.md)（唯一来源），模块入口 [../design/README.md](../design/README.md)。
- 前端实现选型与质量：[../frontend/standards.md](../frontend/standards.md)、[../frontend/README.md](../frontend/README.md)。
- 数值阈值、覆盖率、门禁、豁免与 DoD：[../quality/100k-quality-spec.md](../quality/100k-quality-spec.md)、[../quality/README.md](../quality/README.md)。
- 平台协作流程、分支保护与发布：[../platforms/github.md](../platforms/github.md)、[../platforms/gitlab.md](../platforms/gitlab.md)。
- 边界：本模块只定义编码风格/提交/评审规则与设计系统选型、组件规范；不定义基础设计原则与可访问性底线（只在 design），不重复数值阈值（只在 quality），不定义 API 契约（只在 backend）。
