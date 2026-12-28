# 大厂编码规范（2026）

**定位**：面向所有语言与平台的编码、评审、提交底线，由 [SKILL.md](../SKILL.md) 第 3 节路由为"写任何代码"的必读规范；数值阈值、门禁与豁免流程由 [质量规范](../quality/100k-quality-spec.md) 唯一规定，本文件只引用、不重复。基线日期 2026-12；来源核实见第 1 节。

## 30 秒红线

- 每个项目必须先选定本语言官方风格基线（定义见术语表），并由格式化、lint、类型检查工具在本地钩子与 CI 中强制执行；评审中禁止争论格式风格。
- 命名必须表达意图与单位；禁止 `data`/`temp`/`foo` 类无意义命名与魔法数字（定义见术语表）。
- 函数、文件、复杂度、嵌套、参数、覆盖率必须满足[质量规范](../quality/100k-quality-spec.md)当前档位阈值；禁止降低阈值，禁止关闭 lint/类型检查/覆盖率规则来通过门禁。
- 错误必须显式处理并保留 cause 链；禁止空 catch、吞异常、在日志中记录密钥与个人敏感信息。
- 禁止无理由使用 `any`/`Any`/`interface{}`；外部调用必须设置超时与取消；禁止无界队列与无界缓存。
- 提交必须遵循 Conventional Commits；每个 PR 必须经评审、评论全部解决后合并；禁止自我批准。

**标记约定**：`必须`/`禁止` = 硬约束，违反即未完成；`应当`/`优先` = 默认执行，偏离须在 PR 描述或交付说明写明理由。标记词对整个条目生效；条目中"验收"指可重复执行的检查动作或可观察证据。

**冲突裁决**：与项目既有规范冲突时以项目为准，但不得低于本文件底线，且所有偏离项必须写入交付说明；与 `SKILL.md` 第 1 节的优先级链路冲突时按该节裁决。数值阈值（文件/函数长度、复杂度、嵌套、参数、覆盖率、变更规模）只在[质量规范](../quality/100k-quality-spec.md)定义，本文件不重述。

## 术语表

| 术语 | 本文件中的含义 |
| --- | --- |
| 风格基线 | 某语言官方风格指南 + 把该指南固化为配置的格式化/lint 工具组合，是格式争议的唯一裁决依据 |
| 魔法数字 / 魔法字符串 | 代码中直接出现、未命名为常量或配置、读者无法从字面得知含义与来源的字面量（`if (status === 3)` 中的 `3`；`retry(5)` 中无说明的 `5`） |
| 圈复杂度（McCabe） | 以函数控制流分支数度量的复杂度，约等于判定点个数 + 1；由 lint 统计 |
| 认知复杂度 | 度量"读者理解控制流需要付出的心智成本"，对嵌套与跳转加权；由 lint 统计 |
| 嵌套深度 | 函数体内控制块（`if`/`for`/`while`/`switch`/`try` 等）的最大层级数 |
| 早返回 / 卫语句 | 在函数开头用 `if (不满足前置条件) return ...` 先排除异常分支，使主流程保持在最外层缩进 |
| cause 链 | 错误对象携带的"由哪个更底层错误引起"的引用链（Go `%w`、Java `initCause`、Python `raise ... from ...`、TS `Error.cause`、Rust `Error::source`） |
| 空 catch / 吞异常 | `catch {}` 空块，或捕获后既不处理、不记录、也不重新抛出的行为 |
| 结构化日志 | 以固定字段（键值对/JSON）而非拼接字符串输出的日志，字段可被检索与聚合 |
| Problem Details | RFC 9457 定义的 HTTP 错误响应体格式（`type`/`title`/`status`/`detail`/`instance`），取代 RFC 7807 |
| branded type / 新类型 | 用类型系统给原始类型附加领域标签（TS 为品牌交叉类型，Rust 为 newtype `struct UserId(String)`，Go 为具名类型），使不同 ID 不可互换 |
| 不可表示非法状态 | 通过枚举、联合类型、密封类让非法值组合在编译期无法构造 |
| 结构化并发 | 子任务生命周期限定在明确的作用域内，作用域结束前必须等待或取消全部子任务（`asyncio.TaskGroup`、`errgroup`、虚拟线程 + `StructuredTaskScope`、Kotlin `coroutineScope`、tokio `JoinSet`） |
| 幂等 | 同一操作执行一次与执行多次对系统状态的影响相同 |
| 指数退避 + 抖动 | 第 n 次重试等待 `base × factor^n` 加上随机量，避免重试风暴 |
| stub / fake | 测试替身：stub 返回预设值；fake 是轻量可工作的实现（如内存仓库）；两者都用于替代外部依赖，不替代被测逻辑 |
| Arrange–Act–Assert | 测试三段式：准备输入与依赖（Arrange）→ 执行被测行为（Act）→ 断言结果（Assert） |
| PR | Pull Request / Merge Request，代码合并请求 |
| ADR | 架构决策记录（Architecture Decision Record），路径 `docs/adr/NNNN-title.md`，模板见 [adr-template.md](../quality/templates/adr-template.md) |
| SemVer | 语义化版本 2.0.0，`MAJOR.MINOR.PATCH` |
| Conventional Commits | 约定式提交 1.0.0，提交标题格式 `<type>(<scope>)!: <summary>` |
| 豁免 | 按[质量规范](../quality/100k-quality-spec.md)第 12 节登记并批准的对某条规则的有期限例外 |

## 1. 规范来源与定位

下表"核实结论"为 2026-12 对官方页面的核对结果；来源本身会更新，使用具体条目时以官方页面为准；本文件规则与来源细节冲突时以本文件为准。

| 来源 | 覆盖 | 核心可借鉴点（经核实） |
| --- | --- | --- |
| Google Style Guides（google.github.io/styleguide 索引，含 C++/C#/Java/Python/Go/TS/JS/Shell/Swift/Kotlin 等） | 全语言 | 命名一致、注释讲意图、工具化（google-java-format 等）、评审文化；索引中部分指南托管在对应项目仓库 |
| Google Engineering Practices（Code Review） | 评审 | 小变更（small CLs）、评审关注设计正确性而非格式风格 |
| Airbnb JavaScript Style Guide（含 `react/` 子指南） | JS/React | 不可变、函数式/高阶函数、函数式组件；React 子指南要求单文件一个组件（纯函数组件可多个）；该子指南成文于 class 组件时代，Hooks 规则以 React 官方文档为准 |
| React 官方文档（react.dev，Meta 维护） | React | 组件组合优先、状态最小化（"minimal but complete representation"）、可由 props/state 计算的值不放进 state、Rules of Hooks |
| Microsoft TypeScript Coding Guidelines（microsoft/TypeScript 仓库 wiki） | TS | 注意：这是 TypeScript 编译器**贡献者**规范，官方明确声明不是社区通用标准；可借鉴：PascalCase 类型名、接口不加 `I` 前缀、私有属性不加 `_` 前缀、用 `undefined` 而非 `null`、对象与数组默认视为不可变 |
| Uber Go Style Guide + Effective Go | Go | 接口小而精（Effective Go：单方法接口常以方法名 + `er` 命名）、错误显式包装与只处理一次、降嵌套（reduce nesting）、避免可变全局与 fire-and-forget goroutine、`context` 传递 |
| Google Go Style Guide（Overview / Guide / Decisions / Best Practices） | Go | 包名小写字母数字、无下划线、避免 `util`/`common`/`helper`；顶层导出名必须有 doc comment 且以被描述对象名开头；库不暴露包级全局状态 |
| Rust API Guidelines + Rust Style Guide（doc.rust-lang.org/style-guide） | Rust | 命名可预测；错误类型实现 `std::error::Error`（C-GOOD-ERR）；公共项有 rustdoc 示例且示例使用 `?` 而非 `unwrap`；格式由 rustfmt 固化 |
| Linux Kernel Coding Style | C/系统 | 函数短小且只做一件事、tab 8 字符缩进、避免过度嵌套 |
| Alibaba Java Coding Guidelines（alibaba/p3c 官方仓库） | Java | 分层与命名、异常与日志、并发与集合、SQL 与 ORM；官方仓库 README 标注最新公开版本为黄山版（2022.2.3），泰山版为更早版本，引用具体条目时须注明版本名 |
| Google Java Style / Google Kotlin Style / Android 源码与 Kotlin 风格指南 | Java/Kotlin | google-java-format 工具化、Javadoc/KDoc、可空性、Android 架构分层 |
| PEP 8 + Google Python Style Guide | Python | PEP 8：导入分组（标准库/第三方/本地）与文档字符串约定；Google Python：3.19 Type Annotations、docstring、显式异常 |
| Swift API Design Guidelines | Swift | 调用点清晰（clarity at the point of use）为第一目标、按角色（role）而非类型命名、文档注释用一句话摘要 |
| Conventional Commits 1.0.0 + SemVer 2.0.0 | 提交/发布 | 提交 `type`（必选）与 `scope`（可选）、`!` 或 `BREAKING CHANGE:` 标示破坏性变更；SemVer 以 MAJOR/MINOR/PATCH 语义递增，预发布与构建元数据为扩展 |

采用原则：

- 每个项目必须选定一套与本语言匹配的官方风格指南作为风格基线，禁止同一语言混用两套基线。
- 基线必须由格式化与 lint 工具固化并强制执行（gofmt、rustfmt、ktlint、swift-format、black/ruff、clang-format、prettier/biome 等），配置须提交进仓库。
- 风格问题由工具裁决；评审中禁止争论格式风格，评审记录中不得出现"缩进/引号/换行"类评论。

验收：

- 仓库中能找到每种语言对应的格式化/lint/类型检查配置，且 CI 与本地钩子调用同一配置文件。
- 抽查 1 个 PR 的评审评论，无格式风格争论；所有否决意见可归因于本文件第 2–9 节或质量规范。

## 2. 通用命名

- 名称必须表达意图与单位：数值型变量的名称必须带单位后缀（`timeoutMs`、`sizeBytes`、`retryDelay` 需说明单位）；仅允许通用缩写（`id`、`url`、`http`、`io`），禁止缩写堆砌（`usrCfgMgr`）；反例：`process(x)`、`val`、`d`。
- 同一概念在全仓库必须只用一个名字：同一个业务对象禁止既叫 `user` 又叫 `account`；同义不同名视同缺陷，命名变更必须全仓库统一。
- 布尔值与谓词函数：布尔变量、布尔字段、布尔返回值的函数必须以 `is/has/can/should/must` 开头（`isExpired`、`hasPermission`）；执行动作的函数必须以动词开头（`fetchUser`、`parseConfig`）；类型/类必须用名词（`OrderRepository`）；接口/能力用形容词或名词（`Readable`、`PaymentGateway`）。
  - 反例：`validate() → boolean`（应为 `isValid()`）；`userStatus = true`（应为 `isActive`）。
  - 正例：`canRetry(attempt)`、`OrderService`、`Iterator`。
- 禁止无意义命名：`data`、`info`、`temp`、`tmp`、`foo`、`bar`、`helper2`、`doSomething` 不得作为变量、函数、类、文件的名称；这些词仅允许出现在测试数据或文档示例中。
- 单字母名只允许用于循环下标（`i`、`j`）或数学/领域惯例（坐标 `x`/`y`、泛型参数 `T`）；其余位置禁止。
- 常量必须具名并遵循语言约定（Go 用 MixedCaps、Java 用 `UPPER_SNAKE_CASE`、Rust 用 `UPPER_SNAKE_CASE`、TS/Python 常用 `UPPER_SNAKE_CASE`）；魔法数字与魔法字符串必须提取为具名常量或配置项。例外：`0`、`1`、`-1` 用作计数/下标起点，或测试中被测值本身。
- 文件与目录命名必须遵循语言社区标准：

  | 语言/生态 | 文件与目录规则 | 示例 |
  | --- | --- | --- |
  | Go | 包名小写字母数字、无下划线；文件名小写 | `orderrepo/order_repo.go` |
  | Python | 模块与包 snake_case；类 PascalCase | `order_service.py` |
  | Java | 类 PascalCase 且文件名与公共类名一致；包名全小写 | `OrderService.java` |
  | Rust | 文件与模块 snake_case；类型 PascalCase | `order_service.rs` |
  | TS/React | 组件文件 PascalCase；非组件模块 camelCase 或 kebab-case 按项目统一 | `OrderList.tsx`、`formatOrder.ts` |

- 缩写词大小写必须全仓库统一：外部风格基线已有规定的从其规定（如 Go 混成词大小写规则）；其他语言选 `HTTPServer` 或 `HttpServer` 之一并写进项目规范，禁止混用。
- 测试名必须描述行为与预期，格式见第 7 节（`should_<behavior>_when_<condition>` 或 `does X when Y`）；禁止 `test1`、`testLogin`。

验收：

- lint 命名规则（如 `naming-convention`、`revive`、`clippy::…`）通过；项目命名约定写入 lint 配置或 `CONTRIBUTING.md`。
- 对本次改动执行检索：不存在魔法数字/字符串（除上述例外）、单字母名（循环下标与惯例除外）、无意义命名与混用缩写大小写。

## 3. 结构与函数

- 每个函数必须单一职责：一个函数只完成一件可一句话描述的事，函数名能完整概括其行为；出现"并且/同时/顺便"时视为违反，必须拆分。
- 函数长度、圈复杂度、认知复杂度、嵌套深度、参数个数超过[质量规范](../quality/100k-quality-spec.md)第 1 节当前档位阈值时，必须执行其一：拆分函数；用早返回/卫语句消除深层 `if/else`；用参数对象/结构体替换超限参数。
  - 反例：4 层 `if` 内嵌套 `for` 再加 `try`（嵌套深度 6）；必须改写为卫语句 + 提取内层循环体函数。
  - 正例：参数超过 4 个时定义为 `CreateOrderInput` 参数对象。
- 一个函数必须只处于一个抽象层级：同一函数内禁止混写高层编排与底层细节（如业务步骤与字符串拼接/位运算并列），出现时必须把底层细节提取为具名函数。
- 模块/包必须小而内聚，并且只暴露最小公开接口：仅被模块内部使用的符号禁止导出；单模块规模超阈值时必须按领域拆分（阈值见质量规范第 1 节）。
- 禁止包级可变状态与全局单例；依赖必须通过参数或构造函数注入。例外：语言运行时的常量/只读表，或测试中的隔离夹具；确需包级变量时必须由依赖注入在应用入口一次性初始化并只读。
- 同一逻辑第 3 次重复时应当抽象为共享函数/模块；禁止为预想的复用提前抽象（错误抽象比重复更糟）；新增抽象必须满足 `SKILL.md` 第 4.9 条（≥2 个使用者或替换计划 + ADR）。
- 注释必须解释"为什么"与约束条件（不变量、边界条件、外部协议要求、绕过某问题的原因）；禁止复述代码，禁止垃圾注释。
  - 反例：`// 增加计数` 写在 `count++` 上方。
  - 正例：`// 第三方接口按分钟限流，窗口取 60s 以对齐其配额重置边界`。
- 公共 API（对模块外可见的函数、类型、常量、模块）必须有文档注释（Javadoc/KDoc/docstring/rustdoc/Go doc comment），写明行为、边界、错误与线程安全；Go doc comment 必须以被描述对象名开头；Rust 公开项示例必须可编译运行。
- 修改行为时，该行为对应的注释必须同步更新；注释与代码不一致且无法判断哪方正确时，必须向作者/需求方确认，禁止保留矛盾注释。

验收：

- 质量规范第 1 节全部结构类阈值由 lint/静态检查在 CI 报告为 0 违规。
- 每个新增公共导出符号有文档注释；新增/修改函数内无复述代码的注释；`TODO` 均有对应 `docs/tech-debt.md` 记录。

## 4. 错误处理与日志

- 错误必须显式处理：每个可能失败的操作的结果必须被检查，按"恢复→重试→降级→向上传递"之一处置；禁止空 catch、禁止吞异常、禁止用异常控制正常流程。
- 构造错误信息时必须包含四要素：操作（`loadOrder`）、关键标识（`orderId=42`）、期望值与实际值（`expected status=paid, got=draft`），并保留 cause 链（包装而非丢弃原错误）。
  - 反例：`throw new Error('failed')`、`return errors.New("db error")`。
  - 正例：`fmt.Errorf("loadOrder orderId=%d: expected status=paid, got=%s: %w", id, status, err)`。
- 系统边界必须区分业务错误（用户可理解、可预期）与系统错误（内部故障），并转换为稳定的对外错误码或 Problem Details 响应；向客户端禁止泄露内部堆栈、SQL、主机名与内部路径。
- 日志必须使用结构化日志（JSON 或键值字段）；禁止用字符串拼接/插值生成日志消息内容。
- 日志级别必须取且只取 DEBUG/INFO/WARN/ERROR 四级，语义固定：DEBUG 诊断、INFO 关键业务事件、WARN 可恢复异常、ERROR 需人工介入的失败；禁止自定义级别或混用。
- 禁止在日志中记录密钥、令牌、密码、个人敏感信息（身份证号、手机号、邮箱、住址、支付信息等）；需要关联时只记录脱敏值或不可逆哈希。
- 禁止在循环内输出逐条高频日志；批量处理必须聚合为一条汇总日志或采样输出。
- 重试与降级必须同时输出日志（WARN 级别，含重试次数与最终结果）并记录指标（重试次数、降级次数）；禁止静默重试或静默降级。

验收：

- 静态检查/评审确认：新增代码无空 catch、无吞异常、无字符串拼接日志、无敏感字段进入日志。
- 错误路径单测断言：错误消息包含操作与关键标识，cause 链可追溯（`errors.Is`/`cause` 不为空）。
- 日志级别仅出现四级常量；重试与降级分支存在对应日志与指标埋点。

## 5. 类型与数据

- 必须启用严格类型：TypeScript 开启 `strict`；Python 全量类型注解并接入类型检查器（mypy/pyright 类）；Go 显式类型声明并避免 `any`；Java 使用规范泛型（禁止裸类型 `List`）；Rust 优先用类型系统约束不变量（newtype、枚举）。
- 禁止无理由使用 `any`/`Any`/`interface{}` 或让原始类型逃逸成无约束类型；确需豁免时必须按[质量规范](../quality/100k-quality-spec.md)第 12 节记录（写明原因、范围、到期时间与负责人）。
- 必须区分"可选"与"缺失"：字段可不存在（optional/`undefined`/`Option`）与字段存在但值为空（`null`/空串）必须用不同表示；解析外部 JSON 时必须显式处理两种情况。
- 领域标识禁止都用同一种原始字符串类型混用；不同领域 ID 必须用 branded type / newtype 区分（`UserId` 与 `OrderId` 不可互相赋值），跨边界解析时必须校验格式。
- 非法状态必须不可表示：用枚举、可辨识联合或密封类替代"布尔组合 + 注释说明"。
  - 反例：`{ status: string; paidAt: Date | null; refundedAt: Date | null }`。
  - 正例：`{ kind: 'paid'; paidAt: Date } | { kind: 'refunded'; paidAt: Date; refundedAt: Date }`。
- 不可变优先：优先 `const`/`readonly`/`final`/`val` 与 Rust 默认绑定不可变；禁止原地修改共享数据或入参对象；需要变更时必须返回新值或使用显式拷贝。
- 集合与范围边界必须显式处理：空集合、单元素、越界下标、半开区间与闭区间差异必须有测试覆盖（见第 7 节）；禁止依赖隐式越界行为。
- 禁止用 `null` 表达多种含义（"未加载"、"加载失败"、"无数据"必须可区分，分别用独立状态或结果类型表示）。
- 金额必须使用十进制类型（decimal）或最小货币单位整数（如分），并同一仓库统一一种表示；禁止用二进制浮点数表示和计算金额。
- 时间必须以 UTC 存储与传输，并使用带时区类型（`Instant`/`OffsetDateTime`/`time.Time`/`Date`+明确 UTC 约定）；禁止用本地时间字符串或裸 epoch 无单位整数跨边界传递。

验收：

- 类型检查器以严格模式通过；`any`/`interface{}` 出现处均有对应豁免记录或为外部库边界适配。
- 新增 DTO/领域模型中不存在多含义 `null` 与可构造的非法状态；金额与时间字段类型符合规则并有对应单测。

## 6. 并发与资源

- 并发必须使用语言现代原语（结构化并发：`asyncio.TaskGroup`、`errgroup`、虚拟线程、Kotlin 协程、Rust `Send/Sync` + tokio），并且每个并发任务必须有归属与回收；禁止裸起无管理的线程/goroutine（如 Go 裸 `go func()` 无等待、无错误上报）。
- 所有外部调用（RPC、HTTP、数据库、消息队列、文件/网络 I/O）必须设置超时、取消信号与重试上限；超时值必须可配置且有默认值，取消信号必须向下传递。
- 重试只允许用于幂等操作；重试必须采用指数退避 + 抖动，并设置最大重试次数与总时限；非幂等操作必须先去重或幂等键保护。
- 锁粒度必须最小化，禁止嵌套锁（持有锁 A 时再获取锁 B）；确需多把锁时必须把全局锁顺序写入相关模块文档，并保证所有路径遵守同一顺序。
- 共享状态应当优先用不可变数据或消息传递替代锁；无法替代时必须在类型或模块注释中写明同步策略（谁持有锁、保护哪些字段）。
- 禁止无界队列与无界缓存：队列必须有容量上限与满时策略（阻塞/拒绝/丢弃并记录指标），缓存必须有容量上限与淘汰策略。
- 资源（连接、文件句柄、锁、事务、订阅）必须使用语言原生机制管理（`with`、`try-with-resources`、`defer`、`using`、RAII），确保正常返回、异常与取消所有退出路径都释放；禁止依赖手工 `close()` 散落在多个分支。

验收：

- 并发启动点均有作用域归属：测试或静态检查可证明任务在作用域结束前被等待或取消。
- 每个外部调用点存在超时与取消参数（代码检索可核对），重试逻辑有上限、退避与抖动。
- 队列与缓存构造处存在容量参数；资源获取点均由原生机制包裹。

## 7. 测试

- 测试命名必须为 `should_<behavior>_when_<condition>` 或 `does X when Y` 风格，名称必须包含被测行为与预期结果；一个测试只验证一个行为主题。
- 测试必须采用 Arrange–Act–Assert 三段式（准备输入与依赖 → 执行被测行为 → 断言结果），三段之间应当以空行分隔。
- 测试必须独立、确定性、可重复、无共享可变状态；时间、随机数、网络必须在边界注入（时钟、随机源、客户端接口），禁止在测试中调用真实系统时间等待或访问外网。
- 必须测试公开行为，禁止断言私有实现细节；单元测试依赖使用 stub/fake；关键集成测试必须使用真实依赖（容器化，见质量规范第 4 节）。
- 每个 bug 修复必须先写一条能复现缺陷的失败测试，再修复使其通过；每个新功能必须覆盖正常路径、边界路径与失败路径。
- 覆盖率必须满足[质量规范](../quality/100k-quality-spec.md)第 4 节门槛，禁止降低阈值，禁止为凑覆盖率写无断言测试。
- 禁止 `skip`/`only` 留在主干（确需跳过的用例必须关联工单并在 `docs/tech-debt.md` 记录）；禁止无断言测试；禁止依赖执行顺序的测试。

验收：

- CI 覆盖率报告达到当前档位门槛；新增与修改逻辑均有对应测试，bug 修复 PR 含复现测试。
- 主干检索无 `skip`/`only` 残留；随机顺序/并发执行测试套件仍全部通过。

## 8. 代码评审

- 评审必须覆盖以下维度且逐项给出结论：设计清晰、复杂度可控、无过度工程、无未测试逻辑、无命名与注释问题、无安全与性能隐患；安全项按质量规范第 9 节核对。
- 变更规模必须满足[质量规范](../quality/100k-quality-spec.md)第 5 节上限（单个 PR 有效变更 ≤400 行）；超出必须拆分为多个 PR。
- 重构与功能必须分成不同 PR；禁止在功能 PR 中夹带无关格式化或重排。
- 作者提交评审前必须完成自我评审；PR 描述必须写清目的、变更内容、验证方式、风险与回滚方式，缺任一项评审者应当退回补充。
- 评审者应当在 1 个工作日内首次响应。
- 评审评论必须区分"必须改"（阻塞合并）与"建议"（不阻塞）；指出问题时必须给出方向或替代方案；对事不对人。
- 评论全部解决后方可合并；禁止自我批准绕过评审；禁止无描述的 PR；合入门禁按 [quality](../quality/100k-quality-spec.md) 第 5 节与 [platforms/github.md](../platforms/github.md)、[platforms/gitlab.md](../platforms/gitlab.md) 的分支保护执行。

验收：

- PR 含描述且包含目的/验证/风险；变更行数在阈值内或已拆分；重构与功能不在同一 PR。
- 合并记录显示至少一名非作者评审者批准，且全部评审线程已解决。

## 9. 提交与版本文档

提交格式以模板 [commit-convention.md](templates/commit-convention.md) 为唯一细则来源，本节只列编码规范层面的要求；二者冲突时以模板为准并修订本节。

- 提交信息必须遵循 Conventional Commits：`<type>(<scope>): <summary>`；`<summary>` 使用祈使句、不超过 50 字符，完整标题不超过 72 字符且结尾无句号。
- `type` 必须取 `feat/fix/perf/refactor/docs/test/build/ci/chore/revert` 之一（模板第 2 节取值表），禁止临时自造 type。
- 破坏性变更必须在 type/scope 后加 `!`，并在 footer 写 `BREAKING CHANGE: <改了什么 + 迁移步骤>`；两者必须同时存在（比 Conventional Commits 1.0.0 规范更严：规范允许仅用 `!` 省略 footer，本规范与模板要求同时具备）。
- 一次提交只包含一个逻辑变更；提交信息必须说明"为什么"；禁止 `fix`、`update`、`wip` 等无信息摘要。
- 版本号必须遵循 SemVer 2.0.0：`MAJOR.MINOR.PATCH`；破坏性变更递增 MAJOR（不论 type 是 `feat` 还是 `fix`），`feat` 递增 MINOR，`fix` 递增 PATCH；预发布写作 `X.Y.Z-<标识>`、构建元数据写作 `X.Y.Z+<标识>`，二者不参与版本比较。
- CHANGELOG 必须由提交信息自动生成或随发布维护；破坏性变更必须单独成节并附迁移步骤。
- 发布说明必须列出破坏性变更与迁移步骤。
- 每个模块必须有 `README.md`（职责、边界、公开接口、依赖、运行与测试方式）；发生架构级决策时（新依赖、新服务、schema 变更、公开 API 变更、跨模块接口变更，见质量规范第 5 节）必须写 ADR 到 `docs/adr/NNNN-title.md`。
- 公共 API 文档必须由契约自动生成（OpenAPI/Protobuf/JSON Schema/类型定义等），禁止手写文档与代码重复维护。

验收：

- 提交校验工具（commitlint 类）对本次全部提交退出码为 0；PR 标题符合提交标题格式。
- 破坏性变更提交同时含 `!` 与 `BREAKING CHANGE:` 说明，且 CHANGELOG/发布说明含迁移步骤。
- 模块有 README；架构级决策有对应 ADR 编号文件。

## 10. 落地检查表

- [ ] 已选定本语言官方风格基线，格式化、lint、类型检查已工具化并进入本地钩子与 CI。
- [ ] 命名、结构、错误处理与日志、类型与数据、并发与资源、测试、评审、提交逐项符合本文件第 2–9 节的"必须/禁止"条目，偏离项已写入交付说明。
- [ ] 公共 API 有文档注释；错误不泄露内部信息；日志结构化且无敏感数据；重试与降级有日志与指标。
- [ ] 函数、文件、复杂度、覆盖率、变更规模满足[质量规范](../quality/100k-quality-spec.md)当前档位（数值未在本文件写死）；破坏性变更已标注并递增 MAJOR。
- [ ] 工具配置在仓库中可复现，本地与 CI 一致；无注释式绕过（`@ts-ignore`、`# noqa`、`# type: ignore` 等）或无记录的豁免。

## 11. 本文件不定义

以下内容不在本文件定义，引用对应唯一来源，避免重复与冲突：

| 不定义的内容 | 唯一来源 |
| --- | --- |
| 数值阈值（文件/函数长度、复杂度、嵌套、参数、覆盖率、变更规模）、门禁清单、豁免流程、Definition of Done | [quality/100k-quality-spec.md](../quality/100k-quality-spec.md) |
| 设计原则、设计令牌、色彩排版、布局手法、可访问性底线、数据可视化 | [design/ui-design.md](../design/ui-design.md) |
| 设计系统选型与组件规范、DTCG 令牌模板 | [bigtech/frontend-design-standards.md](frontend-design-standards.md) |
| 提交信息格式细则、type 取值表、scope/body/footer 规则、正反例 | [bigtech/templates/commit-convention.md](templates/commit-convention.md) |
| 前端渲染架构、框架选型、样式实现、构建与测试 | [frontend/standards.md](../frontend/standards.md) |
| 后端分层、API 契约、认证授权、数据层、异步任务 | [backend/standards.md](../backend/standards.md) |
| 主机与运行时、容器、网络与边缘、系统加固、存储备份 | [server/standards.md](../server/standards.md) |
| CI/CD、IaC、环境、编排、发布回滚、可观测性、SLO、灾备、供应链 | [deployment/standards.md](../deployment/standards.md) |
| GitHub/GitLab 仓库规则、分支保护、CI 安全、协作流程 | [platforms/github.md](../platforms/github.md)、[platforms/gitlab.md](../platforms/gitlab.md) |
| 加载后项目审计流程与审计报告模板 | [audit/project-audit.md](../audit/project-audit.md) |
