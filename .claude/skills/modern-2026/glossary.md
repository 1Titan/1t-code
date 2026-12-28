# 术语表（glossary）

本表收录规范中**一词多义、缩写与易混淆**的术语，每条给出一句话判定与定义所在文件（链接相对本文件）。规范正文中的明确定义优先于本表；本表只做索引，不新增规则。

## 1. 一词多义术语

### 令牌（token）

| 义项 | 一句话定义（在规范中的判定） | 定义来源 |
| --- | --- | --- |
| 设计令牌（design token） | 以命名变量承载、可在主题间替换的设计取值，是所有颜色、间距、圆角、字体、阴影、层级、动效的唯一取值来源。 | [design/ui-design.md](design/ui-design.md) 第 2 节 |
| 令牌三层 | 令牌的引用结构：`primitive`（原始值）→ `semantic`（语义）→ `component`（组件专用）；主题只覆盖 semantic 层，组件只消费 semantic/component 令牌。 | [design/ui-design.md](design/ui-design.md) 第 2 节、[bigtech/frontend-design-standards.md](bigtech/frontend-design-standards.md) 红线 2 |
| 语义层令牌 | 按用途而非外观命名的变量（正例 `--color-text-muted`，反例 `--color-gray-500` 被组件直接引用）。 | [design/ui-design.md](design/ui-design.md) 第 2 节 |
| 认证令牌 | 认证/会话凭证，只可放在 `HttpOnly` + `Secure` + `SameSite` Cookie 或平台安全存储，禁止进入代码、日志、错误响应与前端包。 | [quality/100k-quality-spec.md](quality/100k-quality-spec.md) Q9.5、[frontend/README.md](frontend/README.md) |
| 取消令牌（cancellation token） | 并发调用中传递取消信号的机制，每个外部调用必须带超时与取消。 | [quality/100k-quality-spec.md](quality/100k-quality-spec.md) Q3.11 |

### 基线（baseline）

| 义项 | 一句话定义（在规范中的判定） | 定义来源 |
| --- | --- | --- |
| 基线日期 | 本 skill 的参考时间点 2026-12，版本号一律以项目锁文件与官方最新文档为准。 | [SKILL.md](SKILL.md) 第 1 节 |
| 风格基线 | 某语言官方风格指南 + 固化该指南的格式化/lint 工具组合，是格式争议的唯一裁决依据。 | [bigtech/coding-standards.md](bigtech/coding-standards.md) 术语表 |
| 设计系统基线 | 项目唯一选用的设计系统（或其官方组件库），禁止混搭多套外观，选型结论写入 ADR。 | [bigtech/frontend-design-standards.md](bigtech/frontend-design-standards.md) 红线 1 |
| 指标基线（ratchet 基线） | 上次门禁记录并受版本控制或 CI 持久化的指标值，覆盖率不得低于它、复杂度/重复率/死代码数/循环依赖数不得高于它。 | [quality/100k-quality-spec.md](quality/100k-quality-spec.md) 术语与测量约定 |
| 视觉回归基线 | 截图对比测试所用的基线图，更新需经评审。 | [bigtech/frontend-design-standards.md](bigtech/frontend-design-standards.md) 术语表、R5.4 |
| 审计基线 | 审计开始前记录的现有门禁命令与结果、工具版本与缺失配置。 | [audit/project-audit.md](audit/project-audit.md) 第 2 节 |

### 边界（boundary）

| 义项 | 一句话定义（在规范中的判定） | 定义来源 |
| --- | --- | --- |
| 架构边界 / 模块边界 | 层间单向依赖方向与模块唯一公开入口的约束，由边界检查工具在 CI 强制阻断违规。 | [quality/100k-quality-spec.md](quality/100k-quality-spec.md) 第 2 节 |
| 系统边界 / 输入输出边界 | 数据进入或离开系统、模块的位置，必须在此做 schema 校验与按上下文转义。 | [backend/standards.md](backend/standards.md) 第 1 节、[quality/100k-quality-spec.md](quality/100k-quality-spec.md) Q9.1 |
| 边界注入 | 在模块边界（端口/适配器）注入时间、随机与网络替身的测试要求，禁止 mock 内部实现。 | [quality/100k-quality-spec.md](quality/100k-quality-spec.md) Q4.5 |
| 边界约定 / 边界声明 | 规范文件之间"本文件不定义、由唯一来源定义"的职责划分，用于避免重复定义。 | [SKILL.md](SKILL.md) 第 2 节、[README.md](README.md) |

### 分档 / 档位（tier）

| 义项 | 一句话定义（在规范中的判定） | 定义来源 |
| --- | --- | --- |
| 规模档位 | 按仓库有效代码行总数 N 分档：小型 <2 万、中型 2–10 万、大型 ≥10 万，所有数值阈值按当前档位取值。 | [quality/100k-quality-spec.md](quality/100k-quality-spec.md) 术语与测量约定 |
| 密度档位 | 企业组件的紧凑/舒适两档密度，由同一组件的 `size`/`density` 属性切换，不得缩小触控目标。 | [bigtech/frontend-design-standards.md](bigtech/frontend-design-standards.md) R3.3 |
| 窗口尺寸类 | 自适应窗口按 compact / medium / expanded 三档决定导航形态与栅格列数，禁止按设备型号判档。 | [bigtech/frontend-design-standards.md](bigtech/frontend-design-standards.md) R4.1 |
| 圆角档位 | 圆角令牌固定 sm/md/lg 三档加 `full` 胶囊档，禁止出现其他圆角值。 | [design/ui-design.md](design/ui-design.md) 2.3 |

### 审计（audit）

| 义项 | 一句话定义（在规范中的判定） | 定义来源 |
| --- | --- | --- |
| 项目自动审计 | 加载 skill 后的第一个动作：检索死代码与弯弯绕绕代码，输出 `docs/audit-report.md` 与 P0/P1/P2 摘要；完成前禁止开始编码任务。 | [audit/project-audit.md](audit/project-audit.md) |
| 依赖审计 | CI 中的依赖漏洞/弃用检查步骤，失败即阻断合并。 | [deployment/standards.md](deployment/standards.md) 第 1 节、[quality/100k-quality-spec.md](quality/100k-quality-spec.md) Q6.2 |
| 可访问性审计 | CI `e2e` job 中的 axe 类自动断言与无障碍扫描，退出码非 0 即阻断。 | [deployment/standards.md](deployment/standards.md) 第 1 节、[quality/100k-quality-spec.md](quality/100k-quality-spec.md) Q4.7 |
| 操作审计记录 | 运维语境下对配置变更、密钥访问等操作留痕，用于追溯而非代码质量判定。 | [deployment/standards.md](deployment/standards.md) 第 3 节 |

### 模板（template）

| 义项 | 一句话定义（在规范中的判定） | 定义来源 |
| --- | --- | --- |
| 配置模板（`templates/`） | 本 skill 各模块 `templates/` 下的语言无关骨架文件，复制生成到项目并替换全部占位符，头部注释是唯一契约。 | [SKILL.md](SKILL.md) 第 7 节 |
| 协作/文档模板 | PR、Issue、ADR、技术债、审计报告等固定格式文档模板。 | [platforms/README.md](platforms/README.md)、[quality/README.md](quality/README.md)、[audit/README.md](audit/README.md) |
| 2019 模板感 | 被禁止的 UI 模板化外观：紫蓝渐变 + 居中大标题 + 三张等宽卡片、Bootstrap 3/4 外观等。 | [design/ui-design.md](design/ui-design.md) 30 秒红线 |

### 占位符（placeholder）

| 义项 | 一句话定义（在规范中的判定） | 定义来源 |
| --- | --- | --- |
| 模板占位符 `<PLACEHOLDER>` | 模板中形如 `<大写字母与下划线>` 的待填项，生成到项目后必须逐个替换，不得残留。 | [SKILL.md](SKILL.md) 7.2 |
| 非占位符的格式语法 | 提交信息等模板中的 `<type>`、`<scope>`、`<summary>` 是格式语法说明，不是占位符。 | [bigtech/README.md](bigtech/README.md) 生成到项目的文件 |
| 界面占位内容 | 界面中禁止 Lorem ipsum 占位；加载态的骨架屏则是合法的占位内容块。 | [design/ui-design.md](design/ui-design.md) 第 1 节、6.4 |

### 门禁（gate）

| 义项 | 一句话定义（在规范中的判定） | 定义来源 |
| --- | --- | --- |
| CI 门禁 / 质量门禁 | 任一必需检查（格式化、lint、类型、测试、覆盖率、边界、构建、依赖审计、密钥扫描、制品扫描等）失败即阻断合并的检查集合。 | [deployment/standards.md](deployment/standards.md) 第 1 节、[quality/100k-quality-spec.md](quality/100k-quality-spec.md) Q6.2 |
| ratchet 门禁 | 只允许指标向更好方向变化的基线比较门禁：覆盖率不得低于基线，复杂度等不得高于基线。 | [quality/100k-quality-spec.md](quality/100k-quality-spec.md) 术语与测量约定 |
| 发布门禁 | 每次发布前必须通过的视觉回归与可访问性自动扫描。 | [bigtech/frontend-design-standards.md](bigtech/frontend-design-standards.md) R5.4 |
| 界面门禁 | 界面交付前不可绕过的 30 秒红线（WCAG 2.2 AA、令牌唯一来源、状态齐全等）。 | [design/ui-design.md](design/ui-design.md) 30 秒红线 |

### 阈值标记（硬约束 / 应当）

| 义项 | 一句话定义（在规范中的判定） | 定义来源 |
| --- | --- | --- |
| 硬约束（必须 / 强制 / 禁止） | 违反即视为未完成或验收失败的强制规则，执行者不得自行降低、关闭或绕过，只有用户明确同意才能放宽。 | [SKILL.md](SKILL.md) 1.2、1.3 |
| 应当 / 优先 | 默认遵守的默认项，偏离时必须在交付说明或 PR 中写明理由与替代措施。 | [SKILL.md](SKILL.md) 1.3、[quality/100k-quality-spec.md](quality/100k-quality-spec.md) 标记约定 |
| 豁免（EX-NNN） | 按 quality 第 12 节登记、写明规则/原因/影响范围/缓解措施/到期时间/负责人的书面例外；无记录的例外视为违规。 | [quality/100k-quality-spec.md](quality/100k-quality-spec.md) 第 12 节 |

### 骨架（skeleton）

| 义项 | 一句话定义（在规范中的判定） | 定义来源 |
| --- | --- | --- |
| 模板骨架（语言无关骨架） | `templates/` 下与语言无关的配置骨架，命令用 `<PLACEHOLDER>` 占位，再按项目语言选用工具。 | [SKILL.md](SKILL.md) 7.1 |
| 页面骨架 | 页面整体布局结构，必须用 Grid（一维排列用 Flex），禁止固定像素宽度拼装。 | [design/ui-design.md](design/ui-design.md) 3.1 |
| 骨架屏 | 时长未知的加载态的占位 UI（占位内容块模拟最终布局），优先于转圈指示。 | [design/ui-design.md](design/ui-design.md) 6.4 |
| 门禁骨架 | `.editorconfig`、`lefthook.yml`、`Makefile`、`ci.yml` 等通用门禁配置，统一从 quality 与 deployment 的模板生成。 | [SKILL.md](SKILL.md) 7.3、[design/README.md](design/README.md) |

## 2. 其他易混淆术语与缩写

| 术语 | 一句话定义（在规范中的判定） | 定义来源 |
| --- | --- | --- |
| ADR（Architecture Decision Record） | 架构决策记录：每项架构级决策一个文件 `docs/adr/NNNN-title.md`，含背景、决策、后果与替代方案；新依赖、新服务、schema 变更、公开 API 变更、跨模块接口变更、设计系统选型必须写。 | [quality/100k-quality-spec.md](quality/100k-quality-spec.md) 术语与测量约定、Q5.3；[quality/templates/adr-template.md](quality/templates/adr-template.md) |
| 死代码三级置信度 | 按证据把候选项分为可删（高置信，同时满足无引用/非入口/无反射/删后测试通过四条）、待确认（中置信，禁止直接删，等确认）、不可删（低置信，入口/动态加载/序列化字段/迁移/公开 API/配置键/i18n 键/兼容层，禁止删除）。 | [audit/project-audit.md](audit/project-audit.md) 3.2 |
| 弯弯绕绕的代码（弯曲代码） | 命中量化阈值（函数长度、复杂度、嵌套、参数、重复、循环依赖、越界导入）或八类模式（多余抽象、绕路逻辑、布尔开关参数、隐式状态、过度泛化、重复实现、死分支、命名与结构背离）的代码。 | [audit/project-audit.md](audit/project-audit.md) 第 4 节 |
| 告警燃烧率（Burn Rate） | 错误预算消耗速度相对正常速度的倍数：1x = 窗口结束时刚好耗尽预算，14.4x = 1 小时消耗 30 天预算的 2%；告警按 14.4x/6x/1x 多窗口组合配置。 | [deployment/standards.md](deployment/standards.md) 术语、第 7 节；[deployment/templates/prometheus-alerts.yml](deployment/templates/prometheus-alerts.yml) |
| 有效变更行 | 单个 PR diff 中新增行数与删除行数之和，只计非空非纯注释的源码行（排除生成代码、lockfile、迁移文件、快照与二进制资源），上限 400 行。 | [quality/100k-quality-spec.md](quality/100k-quality-spec.md) 术语与测量约定、Q5.1 |
| 有效代码行（SLOC） | 源文件中非空且非纯注释的行数，排除测试、生成代码、迁移文件、依赖目录与构建产物，用于确定规模档位。 | [quality/100k-quality-spec.md](quality/100k-quality-spec.md) 术语与测量约定 |
| 核心层 | 承担业务规则的 domain 与 application 层（或仓库声明的等价分层），覆盖率门槛高于全仓库，目录清单必须写入仓库配置。 | [quality/100k-quality-spec.md](quality/100k-quality-spec.md) 术语与测量约定、Q0.3 |
| 公开入口 | 每个模块唯一对外导出的入口（桶文件/`__init__`/`mod` 等），模块外代码只能从公开入口导入。 | [quality/100k-quality-spec.md](quality/100k-quality-spec.md) Q2.2 |
| 契约（contract） | 接口输入输出的机器可读 schema（OpenAPI、Protobuf、GraphQL SDL、JSON Schema 等），是前后端协作的唯一依据。 | [backend/standards.md](backend/standards.md) 第 1 节 |
| 架构适应度函数 | 在 CI 中自动运行、对依赖方向/模块边界/循环依赖/命名/规模阈值给出通过或失败并阻断合并的检查。 | [quality/100k-quality-spec.md](quality/100k-quality-spec.md) 术语与测量约定、Q8.3 |
| 技术债（TD-NNN） | 登记在 `docs/tech-debt.md` 的延后处理项，必须含内容、影响、偿还计划、负责人与到期日；无记录的 `TODO` 视为违规。 | [quality/100k-quality-spec.md](quality/100k-quality-spec.md) Q8.5；[quality/templates/tech-debt.md](quality/templates/tech-debt.md) |
| DoD（Definition of Done） | 交付完成定义：交付前必须逐项核对并在交付说明中如实列出通过/未通过/不适用结论与证据的验收清单。 | [quality/100k-quality-spec.md](quality/100k-quality-spec.md) 第 13 节 |
| P0 / P1 / P2 | 审计发现的优先级：P0 = 阻断（必须本轮处理），P1 = 本轮修复，P2 = 登记技术债。 | [audit/project-audit.md](audit/project-audit.md) 第 5 节 |
| SBOM | 软件物料清单，机器可读的组件与依赖清单（CycloneDX 或 SPDX）。 | [quality/100k-quality-spec.md](quality/100k-quality-spec.md) 术语与测量约定 |
| 视觉回归 | 对同一组件/页面截图并与基线图对比的自动测试。 | [bigtech/frontend-design-standards.md](bigtech/frontend-design-standards.md) 术语表 |
| 发布周期 | 项目相邻两次正式发布（有版本标签与 CHANGELOG 条目）之间的间隔；弃用代码超过一个发布周期必须清理。 | [quality/100k-quality-spec.md](quality/100k-quality-spec.md) 术语与测量约定、Q7.6 |
| 绞杀者模式（strangler fig） | 遗留模块改造时逐步用新实现替换旧实现、共存期以路由/开关与对照验证推进的迁移方式。 | [quality/100k-quality-spec.md](quality/100k-quality-spec.md) Q8.9 |
