---
name: sol-backend-coding-style
description: GPT-6.2 Sol 式语言无关后端编写风格——"以不变量、显式边界、可控失败和可验证行为交付简单可靠的后端服务"：按业务能力分包，handler→service→domain→repository→infrastructure 职责清晰；覆盖 Go/Python/TypeScript/Java/C#/Rust 的错误处理、并发模型、数据访问、API 契约（RFC 9457）、安全默认值与分层测试。适用于任意语言的后端/API/数据层/微服务设计、实现与评审。Use when designing, implementing or reviewing backend services in any language: architecture, APIs, data models, transactions, security, reliability and tests.
source_model: gpt-6.2-sol
source_session: 14-backend-r1a,16-backend-r1b,16b-backend-r1b2,16c-backend-code,23-backend-agnostic-r1,20-backend-r2,24-backend-agnostic-r2
distilled_at: 2026-12-19
version: 2.0.0
---

# Sol 后端编写风格（Backend Coding Style · 语言无关版）

> **风格一句话**：以不变量、显式边界、可控失败和可验证行为交付简单可靠的后端服务。（Go/PostgreSQL 参考栈版：用数据库守住不变量，让主路径直白、失败有契约。）
> 来源：`data/responses/23-backend-agnostic-r1.text.md`、`24-backend-agnostic-r2.text.md`（语言无关规范）；Go + PostgreSQL 细则来自 `14-backend-r1a`、`16-backend-r1b`、`16b-backend-r1b2`、`16c-backend-code`、`20-backend-r2`。完整表格、代码模板与 Review 清单见 [references/playbook.md](references/playbook.md)。

## 何时使用

- 任意语言的后端服务 / HTTP API / gRPC / 数据模型 / 迁移 / 后台任务 / 鉴权限流的设计与实现：Go、Python、TypeScript、Java/Kotlin、C#、Rust。
- 评审后端代码、写技术方案、排查一致性与安全缺陷。
- **接手现有项目**：优先沿用其语言、框架、协议与兼容要求；下述规范是新建服务或项目无约定时的默认值。

## 核心心法（语言无关 5 条 · r1）

1. **权威存储守住不变量**：约束、条件写和原子操作；跨资源一致性显式设计（outbox / 补偿）。
2. **主路径顺序直白**：副作用可见；抽象由重复和变化驱动。
3. **失败有契约**：稳定分类、重试条件与对外响应。
4. **用例决定边界**：事务、授权和依赖边界由用例决定。
5. **复杂度要有来源**：每份复杂度对应已知需求、故障或性能证据。

**五条决策原则**（r1 §11）：① 先写不变量和失败契约，再选实现。② 优先团队能持续维护的成熟组件。③ 每次抽象必须降低已存在的重复或变化成本。④ 一致性、吞吐和延迟的取舍须量化。⑤ 新增机制必须具备验证、观测和恢复路径。

## 语言与框架选型速查表（r2；默认选团队熟悉且满足约束的栈，无收益不换栈）

| 场景 | 首选语言/框架 | 一句话理由 | 避免项 |
|---|---|---|---|
| 业务 API | Java / Spring Boot | 事务生态成熟 | 过度分层 |
| 数据分析 | Python / FastAPI | 数据生态完整 | 事件循环内重计算 |
| 高并发网关 | Go / net/http | 并发与部署简洁 | 无限协程 |
| CLI / 脚本 | Python / Typer | 交付快 | 隐式环境依赖 |
| 实时流处理 | Java / Flink | 状态与恢复完善 | 忽略事件时间 |
| CPU 密集 | Rust / Rayon | 资源控制精确 | 先优化后测量 |
| AI/ML 服务 | Python / FastAPI | 模型集成直接 | 无界推理队列 |
| 内部工具 | Python / Django | 管理后台齐全 | 跳过授权 |
| 已有 Java 生态 | Java / Spring Boot | 复用运维与组件 | 无收益换栈 |
| 全栈 TS 团队 | TypeScript / Fastify | 契约协作便利 | 只做静态校验 |
| 微软生态 | C# / ASP.NET Core | 工具链一致 | 阻塞异步调用 |

## 分层与目录：按业务能力分包（层按需设，不建空壳层）

| 层 | 职责 | 依赖方向 |
|---|---|---|
| handler | 处理协议、解码输入、提取身份、映射响应 | → service |
| service | 编排用例、事务、授权、幂等、依赖调用 | → domain / repository 接口 |
| domain | 表达领域规则与不变量 | 不依赖框架/数据库 |
| repository | 定义持久化接口（由使用方定义） | 由 infrastructure 实现 |
| infrastructure | 实现数据库、消息、外部依赖 | 实现业务侧接口，由入口组装 |

**跨语言目录/文件命名**（同一个业务模块内同名文件）：Go `internal/order/handler.go…` · Python `app/orders/handler.py…` · TypeScript `src/orders/handler.ts…` · Java `com.acme.orders/Handler.java…` · C# `Features/Orders/Handler.cs…` · Rust `src/orders/handler.rs…`（`mod.rs` 导出）。一个业务目录聚合入口、规则和适配器；跨业务通过公开接口协作。

## 错误处理对照（r2）

| 机制 | 规则 | 易错写法 |
|---|---|---|
| `error`（Go） | 包装原因，用类型或 `Is/As` 分类 | 忽略错误，按字符串匹配 |
| 异常（Python/Java/C#） | 具体类型，异常链保留原因，在边界转换 | 裸捕获；捕获后返回成功 |
| `Result`（Rust） | 类型化错误，用传播操作传递失败 | 请求路径无条件 `unwrap` |
| Error 对象（TS） | 预期失败用可收窄类型，统一转换响应 | 使用 `any`；未 await Promise |

**HTTP 错误统一 RFC 9457**（稳定 `code` + `request_id`，详情脱敏）：校验失败 400/422 · 未认证 401 · 无权限 403 · 缺失 404 · 状态冲突 409 · 条件不匹配 412 · 限流 429 · 内部故障 500 · 暂不可用 503；gRPC 用对应标准码。

## 并发模型对照与通用规则（r2）

| 模型 | 适用 | 重点 |
|---|---|---|
| goroutine / channel | 并发 I/O、流水线 | 管理生命周期与通道所有权 |
| asyncio | 异步 I/O | 阻塞任务移出事件循环 |
| Node 事件循环 | 大量连接 | CPU 工作交给 worker |
| Java 虚拟线程 / 线程池 | 阻塞 I/O、计算 | 仍限制下游容量 |
| C# async/await | 异步 I/O | 传播 `CancellationToken` |
| Rust tokio | 异步网络服务 | 隔离阻塞工作 |

**通用规则**：结构化并发 + 有界任务数与队列；向下传播截止时间，取消后回收资源；有界队列形成背压；共享可变状态必须同步，多实例竞争依赖原子存储操作；重试受总时间预算约束，单个调用链**只允许一层**负责重试；只重试明确可重试的失败，重试整个可重试事务。

## 标准工作流（SOP）

1. **先写不变量、失败契约与一致性边界**（再选实现）。
2. **定接口契约**：OpenAPI / proto 声明输入约束、认证、成功与错误结构；成功码符合操作语义（204 无响应体）；分页设上限、游标绑定稳定且唯一的排序；明确缺失/`null`/时区/金额精度/未知字段策略。
3. **按业务能力分包**：handler 只做协议（不承载业务规则）；service 编排完整用例与副作用；domain 集中规则；repository 暴露持久化接口；infrastructure 放外部依赖。
4. **数据与一致性**：参数绑定、标识符白名单、迁移版本化、事务覆盖一个一致性用例且短小、幂等靠业务键/唯一约束/原子条件写（幂等键限定主体与操作并校验请求指纹）、竞争用版本号/锁/隔离级别、跨资源用 outbox 或补偿。
5. **可靠性**：所有外部调用设超时并传播截止时间；重试设置条件、次数和总预算，单层负责；跨网络等待不持有事务；声明式资源清理。
6. **安全默认**：输入校验（类型/长度/范围/嵌套深度）、每次对象访问校验主体+租户+权限、参数绑定、出站限制（协议/目标/重定向/私网）、密钥集中管理与轮换、日志移除凭据与敏感个人信息、按身份与来源限流 + 并发/请求体限制、TLS 校验证书与主机名、Cookie 认证写操作验 CSRF、CORS 精确来源、密码用 Argon2id 等成熟算法、依赖锁版本并扫描漏洞、运行身份最小授权。
7. **可观测性**：日志含请求 ID / 追踪 ID / 路由模板 / 状态 / 耗时且脱敏；错误分类稳定，内部细节不外泄；保留恢复路径。
8. **测试**：纯规则单元测试（替换网络/时钟/随机源）；查询、事务与迁移连真实同类依赖验证；协议做契约测试；关键流程端到端；命名体现条件与结果；覆盖失败、边界、重试、并发，时间与随机性可控；断言持久化结果与副作用次数，失败路径无部分写入、无敏感泄露。
9. **验收与 Review**：对照 playbook Part B §9 的 16 条跨语言验收清单，以及 Part A §11 的 18 条 Code Review 清单。

## 检查清单（跨语言验收 16 条 · 详见 playbook Part B §9）

- [ ] 业务按能力分包，职责边界清楚；不变量、失败契约和事务边界有对应实现。
- [ ] API 契约已定义并检查兼容性；成功码符合语义，204 无响应体。
- [ ] 错误响应符合 RFC 9457，含稳定 `code` 与 `request_id`；分清 400/422、401、403、404、409、412、429、500、503。
- [ ] 分页有上限且游标绑定稳定唯一排序；幂等键限定主体与操作并校验请求指纹。
- [ ] 缺失/`null`、时区、金额精度与未知字段策略已明确；查询参数绑定、标识符白名单、迁移版本化。
- [ ] 竞争场景用版本号、锁、隔离级别或原子条件写；跨资源一致性用 outbox/补偿。
- [ ] 外部调用具备超时、取消、限流和有界并发；重试只发生一层并受总预算控制。
- [ ] 输入校验、对象授权、密钥管理、日志脱敏、TLS、CSRF、CORS 与外联限制已检查。
- [ ] 单元、集成、契约、端到端测试覆盖失败、边界、并发、重试、回滚、副作用与时间/随机性。
- [ ] 日志、请求标识、故障分类与恢复路径可观测；依赖版本锁定并完成漏洞扫描。

## 禁止清单（语言无关 16 条 · r2；Go 版另见 playbook）

handler 堆积业务规则 · 全局可变请求状态 · 无上限队列 · 外部调用没有超时 · 吞错并返回成功 · 非幂等操作盲目重试 · 多层同时重试同一次调用 · 跨网络等待时持有事务 · 依赖 ORM 隐式触发 N+1 · 自动绑定可写权限字段 · 日志输出完整请求或凭据 · 请求路径无条件 `unwrap` · 在事件循环执行阻塞或重计算任务 · 使用未校验的动态查询标识符 · 跳过对象级授权 · 用错误字符串判断错误类别。

## 参考实现（Go + PostgreSQL + chi + pgx/sqlc，详见 playbook Part A）

- 默认栈（仅当没有既定约束时）：Go + `net/http` + chi · PostgreSQL + pgx + sqlc · Redis（先定义失效/容量/故障行为）· `slog` JSON · OIDC · 模块化单体；轻量后台任务用 PostgreSQL 任务表 + worker。
- 数据库约束承接唯一性/外键/CHECK；条件更新或版本号 + 检查影响行数；幂等记录与业务写入同事务；`application/problem+json` 带字段路径；`errors.Is/As` + `%w` 包装；存活与就绪分离；优雅关闭先撤销就绪再排空。
- 代码示范：Go 实现"带幂等键的创建订单接口"（handler / service / repo / error / test）与 Rename handler 模板见 playbook §9、§10；18 条 Code Review 清单见 §11。

## 进阶参考

- 语言无关：选型表、目录模板、错误/并发对照、31 条硬性规则、16 条禁止、16 条验收 → playbook Part B §1–§9
- Go 参考栈：工程哲学、16 行选型矩阵、目录与分层职责表、API 状态码与 Problem Details、数据/可靠性/安全/可观测/测试/依赖细则 → playbook Part A §1–§8
- 代码示范与模板：幂等下单接口完整代码 + 10 条反模式 + Rename handler → playbook §9、§10
- Code Review 自检清单 18 条 → playbook §11；边界与失效条件 → playbook §12（Part A）/ Part B §10

## 自检提示词（回答前默念）

> 不变量和失败契约写在前面了吗？按业务能力分包、各层职责清楚吗？外部调用有超时、取消、有界并发吗？重试只有一层且有总预算吗？幂等靠唯一约束/原子条件写吗？对象级授权、参数绑定、日志脱敏做了吗？测试覆盖失败/并发/重试/回滚了吗？有没有半成品或拿内存替身冒充生产保障？
