# Sol 后端编写风格 · Playbook（进阶参考）

> 素材来源：`data/responses/23-backend-agnostic-r1.text.md`、`24-backend-agnostic-r2.text.md`（Part B：语言无关规范）；`data/responses/14-backend-r1a.text.md`（工程哲学/选型/分层/命名/API/错误/代码级风格）、`16-backend-r1b.text.md`（数据建模与持久化、并发一致性与可靠性）、`16b-backend-r1b2.text.md`（安全默认值、可观测性、测试、依赖与配置）、`16c-backend-code.text.md`（幂等下单接口代码示范、反模式、风格自述）、`20-backend-r2.text.md`（自蒸馏《后端编码风格规范》：风格一句话、选型表、目录模板、硬性规则、15 条禁止项、命名表、Rename handler 模板、18 条 Code Review 清单、系统提示词）。标注"编辑性归纳"的段落为提炼整理。

## 1. 心智模型与决策原则：工程哲学

**风格一句话**（r2）：用数据库守住不变量，让主路径直白、失败有契约。

| 原则 | 代码中的落实 |
|---|---|
| 让正确性落到可执行约束 | 数据库承接唯一性、外键和检查约束，应用承接业务规则 |
| 让业务操作拥有完整边界 | 一个用例明确负责授权、事务和状态变化 |
| 让复杂度有具体来源 | 出现独立扩缩容、替换实现或跨进程协作需求时，引入对应机制 |
| 让失败成为接口契约 | 明确定义超时、冲突、重试和部分成功的行为 |
| 让代码便于局部理解 | 显式传入依赖，收敛修改范围，沿调用路径组织代码 |

**编码自述 5 条**：① 业务不变量放在 service 层，让不同入口共享同一套规则。② 优先用数据库约束解决并发正确性，再用应用代码改善错误信息和可读性。③ 依赖通过小接口注入，使核心逻辑可用内存替身测试。④ 用稳定的领域错误连接底层故障与外部响应，避免上层解析实现细节。⑤ 先保证失败路径和重试路径的状态一致，再优化抽象层次和代码数量。

## 2. 技术选型速查表（r2；默认面向 Go 业务型 HTTP 服务，接手现有项目先遵循其语言、协议与兼容要求）

| 场景 | 首选 | 一句话理由 | 避免项 |
|---|---|---|---|
| 常规业务 Web | Go + `net/http` + chi | 兼容标准库，依赖少 | 为统一风格强换已有 Gin |
| Python 数据服务 | FastAPI + Pydantic | 贴合 Python 生态 | 把 CPU 密集计算留在请求执行进程 |
| TypeScript 服务 | Fastify | 插件和请求模式清晰 | 没有成熟模块约定就上 NestJS |
| 关系数据与局部半结构化数据 | PostgreSQL + JSONB | 事务、约束和局部文档字段可共存 | 仅为少量半结构化字段引入 MongoDB |
| SQL 访问 | pgx + sqlc | SQL 可审查，生成类型可检查 | 在没有既有模型体系或 CRUD 主导需求时默认上 ORM |
| 缓存 | Redis | 集中管理缓存和限流状态 | 尚未定义失效、容量和故障行为就接入 |
| 后台任务与消息 | 轻量任务用 PostgreSQL 任务表 + worker；需要队列时优先托管队列 | 先减少运维负担，再按吞吐、隔离和投递需求升级 | 没有复杂路由或回放需求就上 RabbitMQ 或 Kafka |
| 请求接口 | 对外 REST + OpenAPI | 对外契约明确 | 没有聚合查询需求就用 GraphQL；内部强类型调用可用 gRPC |
| 身份认证 | OIDC 身份提供方 + 成熟库 | 复用成熟的凭证验证实现 | 自写凭证验证；浏览器默认优先服务端会话 |
| 配置、日志与组装 | 类型化启动配置、`slog` JSON、构造函数 + `main` | 启动时发现配置错误，依赖和日志字段可查 | 无在线调整需求就上动态配置，依赖图不大就引入生成器 |
| 部署 | 模块化单体 | 发布与事务管理直接 | 无独立团队、发布或扩缩容需求就拆服务 |

## 3. 目录与分层模板

```text
cmd/
  api/main.go              # HTTP 进程、路由和依赖组装
  worker/main.go           # 后台任务进程
internal/
  order/
    handler.go             # HTTP 解码、身份提取、响应映射
    service.go             # 用例、授权、事务与幂等
    order.go               # 状态转换与业务不变量
    repository.go          # 使用方需要的持久化接口
    postgres.go            # PostgreSQL 实现
    errors.go              # 稳定的业务错误
  customer/                # 另一业务模块
  platform/
    config/                # 类型化配置
    database/              # 连接池与事务设施
    observability/         # 日志、指标、追踪
db/
  migrations/              # 版本化迁移
  queries/                 # sqlc 查询
api/
  openapi.yaml             # 对外 HTTP 契约
```

| 层 | 职责 | 依赖方向 |
|---|---|---|
| Handler | 解码、提取身份、校验请求格式、映射 HTTP 响应 | → Service |
| Service | 编排用例，负责资源授权、事务边界和幂等协调 | → Domain / Repository 接口 |
| Domain | 状态转换、金额计算、业务不变量；按复杂度设置 | 不依赖 HTTP、SQL 或队列 |
| Repository 接口 | 表达用例需要的读写操作，由使用方定义 | Service 依赖接口，不依赖实现 |
| 基础设施适配器 | 实现持久化、队列、身份服务接入 | 实现业务侧接口，由 `main` 注入 |

- 按业务能力划模块，跨模块通过导出用例或事件协作；公共包需有真实复用方。
- 文件围绕一种职责拆分，约 200–400 行时检查内聚性；数据库生成类型留在持久化边界。

## 4. 硬性规则清单（必须，来自 r2）

**架构**
- 按业务能力划包，跨模块通过导出用例或事件协作。
- 用例决定事务范围，同一事务内的 repository 共享事务执行器。
- 构造函数显式注入依赖，由 `main` 组装。
- 数据库生成类型留在持久化边界。

**接口与错误**
- OpenAPI 声明成功结构、错误结构、认证要求和字段约束。
- 区分语法错误 `400`、字段校验 `422`、冲突 `409`、版本不匹配 `412`；强制条件更新缺少 `If-Match` 返回 `428`。
- `application/problem+json` 返回稳定错误码与请求 ID，字段错误附字段路径。
- 用 `errors.Is/As` 分类错误，用 `%w` 包装需保留的原因，并在请求或任务边界集中记录未预期错误。
- 创建响应返回 `201` 与 `Location`，空响应的成功操作返回 `204`。
- 明确缺省、`null` 和零值的契约，PATCH 保留字段是否出现的信息。
- 游标分页提供含唯一键的稳定排序，游标绑定过滤与排序条件，默认 50 条、上限 200 条。

**数据与事务**
- 用数据库约束承接唯一性、外键和可表达的检查规则，多租户业务唯一键包含租户 ID。
- SQL 值参数化、显式列名，动态排序等标识符走白名单。
- 事务短小、统一加锁顺序，网络调用移出事务。
- 计数用原子更新，状态竞争用条件更新或版本号，并检查影响行数。
- 迁移版本化，按 扩展 → 回填 → 切换 → 收缩 推进；大表分批回填并评估锁与复制延迟。

**安全**
- 限制请求体大小，校验字段类型、长度、范围及枚举，拒绝未知字段。
- 验证受保护接口凭证的有效期、签发方和受众；每次资源读写校验主体、租户、资源和动作权限。
- 独立服务身份授予最小权限；密钥由专用服务注入；日志字段按白名单输出。
- 验证出站 TLS 证书；接受用户指定的出站地址时，校验目标、解析地址及重定向目标（SSRF）。
- 浏览器会话 Cookie 设 `Secure`、`HttpOnly` 和适用的 `SameSite`；Cookie 认证的写操作校验 CSRF。

**可靠性**
- 关键写入与幂等记录同事务提交；用 主体 + 操作 + 键 限定唯一性；保存请求摘要及结果。
- 同键同参重放已存结果；同键异参返回 `409`。
- 向下传递截止时间；仅一层重试可安全重放的瞬态失败，限制次数与总时长，使用带全抖动的指数退避。
- 可靠事件写入与业务写入同事务的 outbox；消费者持久化去重、提交后确认；重试耗尽进入死信。
- 区分存活与就绪；关闭时先撤销就绪、停止接单和拉取，再限时排空，最后关闭连接池。
- 记录请求 ID、追踪 ID、路由模板、状态和耗时；指标标签不得使用用户 ID 或原始 URL。

**测试**
- 单元测试替换网络、时钟和随机源；集成测试用隔离容器；关键业务链路保留端到端测试。
- 覆盖成功、输入边界、未认证、越权、不存在，以及适用的重复提交和依赖失败。
- 验证持久化结果及副作用次数；失败路径断言无部分写入、无敏感信息泄露。

**代码风格**
- `context.Context` 放在首位；相关业务参数聚合成具名输入类型。
- 校验、授权和失败分支就近返回，主路径按执行顺序展开。
- 用 `error` 表达可预期失败；导出 API 的注释说明契约。

## 5. 禁止清单（15 条，绝不）

1. 把进程内 `map` 当成生产幂等存储。
2. 先查幂等键，再在没有事务或唯一约束协调的情况下插入订单。
3. 创建订单后异步补写幂等记录。
4. 把幂等键拼进订单号或业务字段。
5. 允许同一个幂等键代表不同请求意图。
6. 重放时只返回成功状态而丢失首次业务结果。
7. 解析数据库错误文本来识别唯一键冲突。
8. 让 handler 直接操作数据库。
9. 把 JSON 解码成功当作业务输入合法。
10. 把输入、授权、冲突和依赖故障一律返回 `500`。
11. 拼接用户值执行 SQL 或命令。
12. 记录密码、令牌或完整敏感个人信息，或向客户端暴露 SQL 或堆栈。
13. 跳过证书验证。
14. 用可陈旧缓存作为权限或余额决策的权威来源。
15. 让依赖故障通过存活检查触发重启风暴。

## 6. 命名速查表（r2）

| 类别 | 风格 | 正例 |
|---|---|---|
| Go 文件 | 小写下划线 | `order_service.go` |
| 包 | 简短、小写、业务名 | `order`、`billing` |
| 类型 | PascalCase | `Order`、`CreateInput` |
| 函数与方法 | 动词起头，按需导出 | `CreateOrder`、`loadOrder` |
| 变量 | camelCase，保留缩写和业务含义 | `orderID`、`expiresAt` |
| 布尔量 | 用 `is`、`has`、`can` 表达语义 | `canEdit` |
| 常量 | 按导出规则命名 | `StatusPaid`、`defaultPageSize` |
| 错误 | 哨兵用 `Err` 前缀，类型用 `Error` 后缀 | `ErrConflict`、`ValidationError` |
| 路由 | 复数名词，组合词用短横线 | `/v1/purchase-orders` |
| 表、列与消息字段 | snake_case，表名复数，必要时写明单位 | `orders`、`created_at`、`event_id`、`amount_minor` |
| 事件类型 | 业务域 + 已发生事实 + 版本 | `order.created.v1` |
| 测试（r1b2 规定） | 方法_条件_预期 | 示例名（编辑补充）：`TestCreateOrder_SameKeySameInput_ReplaysOrder` |

## 7. API 设计风格与错误处理（来自 r1a）

| 项目 | 规范 |
|---|---|
| 资源路径 | `/v1/orders/{order_id}`，嵌套通常 ≤2 层；业务动作 `POST /orders/{id}/cancel` |
| HTTP 方法 | GET 查询、POST 创建/动作、PUT 完整替换、PATCH 局部更新、DELETE 删除 |
| 成功状态 | 查询 200；创建 201 + Location；空响应 204；异步受理 202 + 任务地址 |
| 失败状态 | 400 语法；401 认证；403 权限；404 缺失；409 状态冲突；412 条件不匹配；422 字段校验；502/503/504 下游 |
| 单资源/列表 | 资源对象直接用 snake_case；列表 `{"items":[],"next_cursor":null}` |
| 分页 | 默认游标；默认 50、上限 200；稳定排序含唯一键 |
| 过滤排序 | 显式白名单，如 `status=paid&sort=-created_at` |
| 时间与金额 | 带时区 RFC 3339；最小货币单位整数 + 币种 |
| 空值与缺省 | 契约写明缺省、`null`、零值语义；PATCH 保留"字段是否出现"的信息 |
| 版本化 | URL 主版本号用于破坏性变更，兼容性新增保持当前版本 |
| 幂等与并发 | 创建类按需支持 `Idempotency-Key`（主体、操作、键、请求摘要、结果）；同键异参 409；强 ETag + `If-Match`，不匹配 412，缺失 428；游标绑定过滤/排序 |
| 文档 | OpenAPI 声明成功结构、错误结构、认证要求、字段约束 |

**统一错误体（`application/problem+json`，RFC 9457）**

```json
{
  "type": "https://api.example.com/problems/validation",
  "title": "请求字段校验失败",
  "status": 422,
  "code": "validation_failed",
  "detail": "请修正标记的字段",
  "instance": "/v1/orders",
  "request_id": "req_123",
  "errors": [{ "path": "/quantity", "code": "out_of_range", "message": "数量必须大于零" }]
}
```

- 输入/领域错误 → 稳定错误码 + 可操作说明；认证/授权 → 401/403 或隐藏存在性的 404；唯一/版本冲突 → 409/412；下游超时/不可用 → 502/503/504 保留内部原因；未预期 → 通用 500，记录错误链与关联标识。
- 预期业务失败按需计指标；未预期失败在请求/任务边界集中记录一次；重试只覆盖瞬态故障，操作须幂等，总期限 + 次数 + 带抖动退避；重试耗尽进入可查询失败态或死信；客户端错误经白名单映射；日志含 `request_id`、`trace_id`、操作、耗时、结果、错误类别、必要资源 ID。

## 8. 数据 / 可靠性 / 安全 / 可观测 / 测试 / 依赖 细则

**数据建模与持久化（r1b）**

| 项目 | 默认规范 |
|---|---|
| 主键 | 单库 `BIGINT` 自增，分布式用 UUIDv7；不可变；业务唯一性另建唯一约束（多租户含租户 ID） |
| 时间戳 | 带时区类型统一 UTC；必备 `created_at`、`updated_at`，明确由 DB 或应用维护；耗时用单调时钟 |
| 软删除 | 仅在恢复/审计需求明确时用 `deleted_at`；普通查询统一过滤；设计删除后的唯一性规则与保留期清理 |
| 枚举 | 稳定字符串或显式整数，禁止依赖序号；应用校验 + DB 约束；新增值先保证旧版本兼容 |
| 索引 | 按实际过滤/连接/排序建；联合索引左前缀 + 选择性；执行计划验证；定期清理冗余索引 |
| 迁移 | 版本化可追踪；扩展—回填—切换—收缩；大表分批、评估锁与复制延迟；破坏性变更延后并准备恢复 |
| SQL | 参数化；显式列名；禁止拼接用户值；避免 N+1；批处理分批；大分页优先游标；动态标识符白名单 |
| 事务 | 围绕单个业务不变量划定短事务；事务内避免网络调用；统一加锁顺序；默认常规隔离级别，按需加锁/提升 |
| 缓存对象 | 缓存热点、读多写少、可重建、容忍短暂陈旧的数据；权限/余额等强一致决策读权威源；定义缓存故障时的降级与 DB 限流 |
| key 与过期 | key 含业务域、版本、租户、实体 ID；TTL 按陈旧容忍度 + 随机抖动；默认提交后删缓存；可靠失效用 outbox/CDC |
| 击穿/穿透 | 热点加载合并请求（跨实例用带租约互斥）；空结果短缓存；入口校验无效参数；大规模不存在查询按需布隆过滤器 |

**并发、一致性与可靠性（r1b）**

| 项目 | 默认规范 |
|---|---|
| 幂等 | 保存幂等键、请求摘要与结果，唯一约束兜底；业务写入与幂等记录同事务；同键异参拒绝，同键重放返回已存结果 |
| 重试与退避 | 只重试瞬态故障且可安全重放；指数退避 + 全抖动；限制次数与总时长；遵循 `Retry-After`；只由一层负责重试 |
| 超时 | 所有外部调用设连接与请求超时；入口建截止时间向下传递；给依赖调用预算预留收尾时间；取消后释放连接 |
| 竞态 | 唯一性靠 DB 约束；计数用原子更新；状态流转用条件更新/版本号；冲突按业务规则返回或有限重试；检查影响行数 |
| 队列与补偿 | 按至少一次投递设计；DB 更新与 outbox 同事务；消费者提交成功后确认并持久化去重；失败有限重试后进死信，告警 + 人工重放；跨服务流程记录步骤 + 幂等补偿 |
| 优雅关闭 | 终止信号 → 撤销就绪、停止接单与拉取 → 限时等待在途 → 提交后确认 → 超时取消允许重投 → 关闭连接池 |
| 健康检查 | 存活关注进程能否继续工作（避免依赖故障触发重启风暴）；就绪覆盖接流量所需依赖（短超时）；启动检查容纳初始化耗时 |

**安全默认值（14 条，r1b2）**：输入校验（类型/长度/范围/枚举、拒未知字段、限体积）· 身份认证（有效期/签发方/受众，失败 401）· 对象授权（主体+租户+资源+动作，覆盖跨用户测试）· 注入防护（参数绑定、排序白名单、禁止拼接命令）· SSRF（出站白名单、检查解析地址、拦截内网/元数据地址/重定向目标）· 密钥管理（专用服务注入，不进代码/镜像/日志，验证轮换）· 最小权限（独立服务身份，DB/云权限最小化）· 限流（按身份与来源，速率+并发+成本，429）· 日志脱敏（字段白名单，不记密码/令牌/完整敏感个人信息）· 传输保护（TLS + 验证证书）· 浏览器安全（Secure/HttpOnly/SameSite、CSRF、CORS 精确来源）· 错误处理（对外稳定错误码 + 请求 ID，堆栈只进内部日志）· 资源保护（超时、分页/上传/解压上限）· 幂等防重（扣款等关键写操作持久化幂等键 + 唯一约束，验证并发与重试一致）。

**可观测性（最小可用标准）**：日志结构化字段：时间、级别、服务、环境、版本、事件、request_id、trace_id、路由模板、状态码、耗时；级别 DEBUG 短期开关 / INFO 请求摘要与关键状态 / WARN 降级 / ERROR 失败并保留异常链；指标：请求量、错误率、延迟直方图、资源饱和度、依赖失败（标签禁止用户 ID、原始 URL）；追踪：传播标准上下文，覆盖入口/DB/出站，配置采样并关联日志；告警：基于 SLO 多窗口错误预算消耗 + 容量告警，含负责人、运行手册、仪表盘链接，验证送达。

**测试风格**：单元/集成/端到端 ≈ 70:20:10（按风险调整，关键链路必须有端到端）；命名"方法_条件_预期"，按 准备—执行—断言 组织，每例聚焦一个行为；每接口至少测：成功、输入边界、未认证、越权、资源不存在、适用的重复提交与依赖失败；单元测试替换网络/时钟/随机源，集成测试用隔离容器，第三方补充契约测试；测试数据用工厂 + 独立清理 + 随机种子固定 + 禁用生产数据；断言状态码、响应结构与值、持久化结果、副作用次数；失败路径验证无部分写入、无敏感泄露。

**依赖与配置**：优先复用现有依赖，新增库查维护状态/许可证/漏洞/传递依赖/运行成本；提交锁文件，CI 冻结安装 + 完整性校验；配置覆盖顺序明确（默认值 → 配置文件 → 环境注入），密钥专用服务提供；启动时校验必填/类型/范围/跨字段，失败即退出，敏感配置禁止回显；开发/测试/生产隔离账号、数据、凭证，同一构建产物注入环境配置；feature flag 指定负责人、默认值与到期日，覆盖两条分支并在到期后清理。

## 9. 实战案例与代码示范：带幂等键的创建订单接口（Go 标准库，总量 ≤100 行）

> 说明：service 负责业务校验，repository 用唯一约束（`idempotency_key`）提供并发安全幂等；示例中的内存仓库对应真实实现里的事务 + 唯一索引行为。

```go
package order

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"strings"
	"sync"
)

var ErrInvalid = errors.New("invalid request")
var ErrConflict = errors.New("idempotency key conflict")

type CreateOrder struct {
	UserID string `json:"user_id"`
	Amount int64  `json:"amount"`
}

type Order struct {
	ID     string `json:"id"`
	UserID string `json:"user_id"`
	Amount int64  `json:"amount"`
}

type Repo interface {
	CreateIdempotent(context.Context, string, CreateOrder) (Order, error)
}

type Service struct{ repo Repo }

func (s Service) Create(ctx context.Context, key string, in CreateOrder) (Order, error) {
	if strings.TrimSpace(key) == "" || strings.TrimSpace(in.UserID) == "" || in.Amount <= 0 {
		return Order{}, ErrInvalid
	}
	return s.repo.CreateIdempotent(ctx, key, in)
}

func Handler(s Service) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodPost {
			http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
			return
		}
		var in CreateOrder
		if json.NewDecoder(r.Body).Decode(&in) != nil {
			http.Error(w, "invalid json", http.StatusBadRequest)
			return
		}
		o, err := s.Create(r.Context(), r.Header.Get("Idempotency-Key"), in)
		if errors.Is(err, ErrInvalid) {
			http.Error(w, "invalid request", http.StatusBadRequest)
			return
		}
		if errors.Is(err, ErrConflict) {
			http.Error(w, "idempotency key conflict", http.StatusConflict)
			return
		}
		if err != nil {
			http.Error(w, "internal error", http.StatusInternalServerError)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusCreated)
		_ = json.NewEncoder(w).Encode(o)
	})
}

type memoryRepo struct {
	mu    sync.Mutex
	byKey map[string]Order
	next  int
}

func (r *memoryRepo) CreateIdempotent(_ context.Context, key string, in CreateOrder) (Order, error) {
	r.mu.Lock()
	defer r.mu.Unlock()
	if old, ok := r.byKey[key]; ok {
		if old.UserID != in.UserID || old.Amount != in.Amount {
			return Order{}, ErrConflict
		}
		return old, nil
	}
	r.next++
	o := Order{ID: "o-" + string(rune('0'+r.next)), UserID: in.UserID, Amount: in.Amount}
	r.byKey[key] = o
	return o, nil
}
```

```go
package order

import (
	"bytes"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestCreateOrderIsIdempotent(t *testing.T) {
	repo := &memoryRepo{byKey: map[string]Order{}}
	h := Handler(Service{repo: repo})
	body := []byte(`{"user_id":"u1","amount":100}`)
	var got [2]string

	for i := range got {
		req := httptest.NewRequest(http.MethodPost, "/orders", bytes.NewReader(body))
		req.Header.Set("Idempotency-Key", "pay-123")
		rec := httptest.NewRecorder()
		h.ServeHTTP(rec, req)
		if rec.Code != http.StatusCreated {
			t.Fatalf("request %d: status = %d", i, rec.Code)
		}
		var o Order
		if err := json.NewDecoder(rec.Body).Decode(&o); err != nil {
			t.Fatal(err)
		}
		got[i] = o.ID
	}
	if got[0] != got[1] {
		t.Fatalf("ids differ: %q and %q", got[0], got[1])
	}
}
```

**反模式（表现 → 为什么坏 → 你会怎么做）**
1. 只在应用内存记录幂等键 → 多实例/重启后重复创建 → 幂等记录放具备唯一约束的持久化存储。
2. 先查幂等键再单独插入订单 → 并发请求同时查不到 → 唯一索引 + 事务原子化。
3. 幂等键拼进业务字段/订单号 → 模型被技术细节污染 → 单独建幂等记录并定义生命周期。
4. 重复请求只返回成功状态 → 客户端拿不到首次订单号 → 保存首次响应数据并复用。
5. 同一幂等键允许参数变化 → 一个键多个意图 → 保存请求摘要，不一致返回冲突。
6. 用数据库错误字符串判断唯一键冲突 → 驱动/版本/语言变化后失效 → 数据访问层转稳定领域错误。
7. handler 直接操作数据库 → HTTP/业务/持久化混在一起 → handler 协议转换，业务流程交给 service。
8. 只校验 JSON 能否解析 → 空用户、负金额、缺幂等键入流程 → service 边界集中校验必填、范围、格式。
9. 所有错误都返回 500 → 客户端无法区分输入/冲突/暂时故障 → 稳定错误类型映射明确状态码。
10. 创建订单后再异步补写幂等记录 → 两步之间退出则重试重复创建 → 订单与幂等记录同事务提交。

## 10. 代码模板（Rename handler，来自 r2 §7）

> 说明：协议校验在 handler，业务校验、资源授权和条件更新在 service。辅助函数遵循契约：`decodeRename` 限制请求体并拒绝未知字段；`writeProblem` 只输出白名单字段；`projectETag` 基于保存后的版本生成强 ETag。

```go
func (h *Handler) Rename(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	actorID, ok := actorFromContext(ctx)
	if !ok {
		writeProblem(w, r, http.StatusUnauthorized, "unauthenticated")
		return
	}
	in, err := decodeRename(w, r, actorID)
	if err != nil {
		writeInputProblem(w, r, err) // 400、422 或缺少 If-Match 时 428
		return
	}

	saved, err := h.projects.Rename(ctx, in)
	switch {
	case errors.Is(err, ErrForbidden):
		writeProblem(w, r, http.StatusForbidden, "forbidden")
	case errors.Is(err, ErrNotFound):
		writeProblem(w, r, http.StatusNotFound, "not_found")
	case errors.Is(err, ErrPreconditionFailed):
		writeProblem(w, r, http.StatusPreconditionFailed, "version_mismatch")
	case errors.Is(err, ErrInvalid):
		writeProblem(w, r, http.StatusUnprocessableEntity, "validation_failed")
	case err != nil:
		h.log.ErrorContext(ctx, "rename project failed",
			"request_id", requestID(ctx), "project_id", in.ProjectID,
			"error", err)
		writeProblem(w, r, http.StatusInternalServerError, "internal_error")
	default:
		w.Header().Set("ETag", projectETag(saved.Version))
		writeJSON(w, http.StatusOK, projectResponse(saved))
	}
}
```

service 侧代码示例（来自 r1a）：校验 → 取资源 → 授权 → 版本比对 → 领域方法改名 → 带版本条件更新；每个失败点就近返回并包装底层原因。

## 11. Code Review 自检清单（18 条，来自 r2 §8）

- [ ] 新依赖或抽象解决了哪个现有问题，还是只让目录更复杂？
- [ ] 从 handler 往下读，是否能顺着代码看到校验、授权、状态变化和写入？
- [ ] 事务是否覆盖完整不变量，且没有把外部调用放进去？
- [ ] 并发下正确性是否仍由约束或条件写入保证，而不是依靠先读后写？
- [ ] 条件更新是否检查影响行数，并把版本冲突映射成 `412`？
- [ ] 同键并发时是否只有一笔业务写入，同键异参是否被拒绝？
- [ ] 首次响应丢失后，重放能否返回原来的订单号和结果？
- [ ] 身份来自认证上下文吗？有没有把请求体中的 `user_id` 当成调用者？
- [ ] 是否测试了跨用户、跨租户的读取和修改？
- [ ] 错误能否通过 `errors.Is/As` 分类，且客户端看不到底层实现细节？
- [ ] 游标排序是否含唯一键，过滤或排序变化后还能否误用旧游标？
- [ ] 迁移在新旧版本并存时是否兼容，回填和收缩是否分开？
- [ ] 缓存失效或故障时，陈旧数据是否可接受，数据库是否有限流保护？
- [ ] 超时是否传到依赖调用，是否只有一层负责有限重试？
- [ ] 消费者是否提交后才确认，并能安全处理重复投递？
- [ ] 日志是否可关联请求与追踪，又不含敏感字段或重复报错？
- [ ] 测试是否验证副作用次数和失败时无部分写入，而不只检查状态码？
- [ ] 代码是否确实能编译，示例有没有漏 import，或误把内存替身当生产实现？

## 12. 边界与失效条件

- **团队现有栈**：选型表是"无既定约束时的默认值"；接手项目优先沿用其语言生态、协议与兼容要求（原文明确）。
- **小项目/脚本/原型**：分层、outbox、可观测全套不必照搬；但幂等、输入校验、错误映射等正确性与安全底线不可省。
- **代码示范中的内存仓库**：仅用于展示接口契约与测试，原文明确"内存替身不冒充生产保障"；真实实现应由唯一索引 + 同事务保证。
- **强一致 vs 性能**：原文规定权限/余额等强一致决策读权威源，不依赖可能陈旧的缓存。
- 本规范来自 2026-12-19 对 `gpt-6.2-sol` 的访谈；模型或系统提示变化后需重新蒸馏。

## 13. 素材来源

- `data/responses/14-backend-r1a.text.md`：工程哲学、选型矩阵、目录与分层、命名表、API/状态码/幂等/ETag、错误处理与 problem+json、函数与代码级风格、Rename 代码样本。
- `data/responses/16-backend-r1b.text.md`：数据建模与持久化表、并发一致性与可靠性表。
- `data/responses/16b-backend-r1b2.text.md`：14 条安全默认值、可观测性标准、测试风格、依赖与配置。
- `data/responses/16c-backend-code.text.md`：Go 幂等下单代码与测试、10 条反模式、5 条风格自述。
- `data/responses/20-backend-r2.text.md`：风格一句话、选型速查表、目录模板、30+ 条硬性规则、15 条禁止项、命名速查表、Rename handler 模板、18 条 Code Review 清单、系统提示词。


---

# Part B · 语言无关（跨语言）后端规范（来自 23-backend-agnostic-r1 / 24-backend-agnostic-r2）

> **风格一句话**：以不变量、显式边界、可控失败和可验证行为交付简单可靠的后端服务。

## 1. 语言无关内核与决策原则（r1 §1、§11）

- 权威存储以约束、条件写和原子操作守住不变量，跨资源一致性显式设计。
- 主路径顺序直白，副作用可见，抽象由重复和变化驱动。
- 失败有稳定分类、重试条件与对外契约。
- 用例决定事务、授权和依赖边界。
- 每份复杂度对应已知需求、故障或性能证据。

**五条决策原则**：① 先写不变量和失败契约，再选实现。② 优先团队能持续维护的成熟组件。③ 每次抽象必须降低已存在的重复或变化成本。④ 一致性、吞吐和延迟的取舍须量化。⑤ 新增机制必须具备验证、观测和恢复路径。

## 2. 语言与框架选型速查表（r2；默认选团队熟悉且满足约束的栈，没有收益不换语言或框架）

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

## 3. 分层与目录的跨语言模板（r2）

| 语言 | 业务目录 | 文件命名 |
|---|---|---|
| Go | `internal/order/` | `handler.go`、`service.go`、`domain.go`、`repository.go`、`infrastructure.go` |
| Python | `app/orders/` | `handler.py`、`service.py`、`domain.py`、`repository.py`、`infrastructure.py` |
| TypeScript | `src/orders/` | `handler.ts`、`service.ts`、`domain.ts`、`repository.ts`、`infrastructure.ts` |
| Java | `com.acme.orders` | `Handler.java`、`Service.java`、`Domain.java`、`Repository.java`、`Infrastructure.java` |
| C# | `Features/Orders/` | `Handler.cs`、`Service.cs`、`Domain.cs`、`Repository.cs`、`Infrastructure.cs` |
| Rust | `src/orders/` | `handler.rs`、`service.rs`、`domain.rs`、`repository.rs`、`infrastructure.rs`，由 `mod.rs` 导出 |

- `handler` 处理协议和输入输出；`service` 编排用例、事务和依赖调用；`domain` 表达领域规则和不变量；`repository` 定义持久化接口；`infrastructure` 实现数据库、消息系统及其他外部依赖。
- 按业务能力分包：一个业务目录聚合入口、规则和适配器；层只承担对应职责；跨业务通过公开接口协作；**按需设层，避免为了形式创建空壳层**。

## 4. 错误处理对照表（r2）

| 机制 | 规则 | 易错写法 |
|---|---|---|
| `error`（Go） | 包装原因，用类型或 `Is/As` 分类 | 忽略错误，按字符串匹配 |
| 异常（Python/Java/C#） | 使用具体类型，用异常链保留原因，在边界转换 | 裸捕获，捕获后返回成功 |
| `Result`（Rust） | 类型化错误，用传播操作传递失败 | 请求路径无条件 `unwrap` |
| Error 对象（TS） | 预期失败使用可收窄类型，统一转换响应 | 使用 `any`，未等待 Promise |

HTTP 错误使用 RFC 9457，含稳定 `code` 与 `request_id`，详情脱敏；错误边界保留原因和堆栈，内部细节不直接暴露：

| 情况 | 状态码 |
|---|---:|
| 校验失败 | 400 或 422 |
| 未认证 | 401 |
| 无权限 | 403 |
| 资源缺失 | 404 |
| 状态冲突 | 409 |
| 限流 | 429 |
| 内部故障 | 500 |
| 暂不可用 | 503 |

gRPC 使用对应标准码（r1 §4）。

## 5. 并发模型对照（r2）

| 模型 | 适用 | 重点 |
|---|---|---|
| goroutine / channel | 并发 I/O、流水线 | 管理生命周期与通道所有权 |
| asyncio | 异步 I/O | 阻塞任务移出事件循环 |
| Node 事件循环 | 大量连接 | CPU 工作交给 worker |
| Java 虚拟线程 / 线程池 | 阻塞 I/O、计算 | 仍限制下游容量 |
| C# async/await | 异步 I/O | 传播 `CancellationToken` |
| Rust tokio | 异步网络服务 | 隔离阻塞工作 |

通用规则：结构化并发 + 有界任务数和队列；向下传播截止时间，取消后回收资源；有界队列形成背压，禁止无上限积压；共享可变状态必须同步，多实例竞争依赖原子存储操作；重试受总时间预算约束，单个调用链只允许一层负责重试；仅对明确可重试的失败重试，重试整个可重试事务。

## 6. 数据访问与 API 契约要点（r1 §6、§7）

- 决策树：精确控制查询 → raw；动态组合复杂查询 → builder；聚合 CRUD 与关系管理占主导 → ORM（检查生成查询）；所有方案都要参数绑定、迁移版本化、兼容滚动发布。
- 生态对照（raw / builder / ORM / 迁移）：Python `DB-API / SQLAlchemy Core / SQLAlchemy / Alembic`；TS `pg / Kysely / Prisma / Prisma Migrate`；Java `JDBC / jOOQ / Hibernate / Flyway`；Go `database/sql / Squirrel / GORM / goose`；Rust `sqlx / SeaQuery / Diesel / diesel migration`。
- 事务覆盖一个一致性用例并保持短小；幂等以业务键、唯一约束或原子条件写落实；竞争按需求选版本号、锁或隔离级别；跨资源用 outbox / 补偿，重试整个可重试事务。
- REST 用 OpenAPI、gRPC 用 proto，变更检查兼容性；成功码匹配语义（204 无响应体）；分页设上限、游标绑定稳定且唯一的排序；幂等键限定主体与操作并校验请求指纹；优先兼容演进；明确缺失与 `null`、时区、金额精度、未知字段策略。
- 运行时验证/序列化：Go `validator`/`encoding/json`；Python `Pydantic`；TS `Zod`；Java `Jakarta Validation`/`Jackson`；C# `DataAnnotations`/`System.Text.Json`；Rust `validator`/`serde`。
- 测试框架：Python `pytest`；TS `Vitest`/`Jest`；Java `JUnit`；C# `xUnit`；Go `testing`；Rust `cargo test`。

## 7. 硬性规则清单（31 条，r2 §6）

- [ ] 先写不变量、失败契约和一致性边界。
- [ ] handler 只处理协议，不承载业务规则。
- [ ] service 编排完整用例和副作用。
- [ ] domain 集中表达可复用规则。
- [ ] repository 暴露持久化接口。
- [ ] 外部依赖实现放在 infrastructure。
- [ ] 跨业务调用通过公开接口。
- [ ] 参数校验包含类型、长度、范围和嵌套深度。
- [ ] 每次对象访问校验主体、租户和权限。
- [ ] 查询使用参数绑定。
- [ ] 动态标识符使用白名单。
- [ ] 事务覆盖一个一致性用例并保持短小。
- [ ] 迁移必须版本化。
- [ ] 幂等依赖业务键、唯一约束或原子条件写。
- [ ] 幂等键限定主体与操作，并校验请求指纹。
- [ ] 分页设置上限，游标绑定稳定且唯一的排序。
- [ ] 明确缺失、`null`、时间时区、金额精度和未知字段策略。
- [ ] 外部调用设置超时并传播截止时间。
- [ ] 重试设置条件、次数和总预算。
- [ ] 跨资源一致性使用 outbox 或补偿。
- [ ] 日志移除凭据、令牌和敏感个人信息。
- [ ] 密钥集中管理，权限最小化并支持轮换。
- [ ] 认证、授权、限流和并发限制同时生效。
- [ ] TLS 校验证书和主机名。
- [ ] Cookie 认证的写操作验证 CSRF。
- [ ] CORS 精确列举来源与凭据策略。
- [ ] 依赖锁定版本并扫描漏洞。
- [ ] 纯规则做单元测试，协议做契约测试。
- [ ] 查询、事务和迁移使用真实同类依赖验证。
- [ ] 关键流程做端到端测试。
- [ ] 控制时间和随机性，覆盖失败、边界、重试和并发。

## 8. 禁止清单（16 条，r2 §7）

1. handler 堆积业务规则。2. 使用全局可变请求状态。3. 创建无上限队列。4. 外部调用没有超时。5. 吞掉错误后返回成功。6. 非幂等操作盲目重试。7. 多层同时重试同一次调用。8. 跨网络等待时持有事务。9. 依赖 ORM 隐式触发 N+1 查询。10. 自动绑定可写权限字段。11. 日志输出完整请求或凭据。12. 在请求路径使用无条件 `unwrap`。13. 在事件循环执行阻塞或重计算任务。14. 使用未校验的动态查询标识符。15. 跳过对象级授权。16. 用错误字符串判断错误类别。

## 9. 跨语言验收清单（16 条，r2 §8）

- [ ] 业务按能力分包，职责边界清楚。
- [ ] 不变量、失败契约和事务边界有对应实现。
- [ ] API 契约已定义并检查兼容性。
- [ ] 成功状态码符合操作语义，204 没有响应体。
- [ ] 错误响应符合 RFC 9457，含稳定代码和请求标识。
- [ ] 分页、幂等键、缺失值和时间格式已明确。
- [ ] 数据库查询参数绑定，迁移可重复验证。
- [ ] 竞争场景使用版本号、锁、隔离级别或原子条件写。
- [ ] 外部调用具备超时、取消、限流和有界并发。
- [ ] 重试只发生一层，并受总预算控制。
- [ ] 输入校验、对象授权、密钥管理和日志脱敏已检查。
- [ ] TLS、CSRF、CORS 和外联目标限制符合场景。
- [ ] 单元、集成、契约和端到端测试覆盖对应边界。
- [ ] 测试覆盖失败、边界、并发、重试、时间和随机性。
- [ ] 日志、请求标识、故障分类和恢复路径可观测。
- [ ] 依赖版本锁定并完成漏洞扫描。

## 10. Part B 的边界与失效说明

- 本规范统一的是职责、契约、错误与并发语义；具体语法、标准库、框架 API 以语言生态与团队约定为准。
- 选型表是"无既定约束时的默认值"：接手现有项目先沿用其语言生态、协议与兼容要求；没有收益不换语言或框架。
- Part A（Go/PostgreSQL）是参考实现，不是强制栈；其原则同样适用于 Part B 的其它语言。
- 本部分未覆盖：嵌入式/实时系统、大数据批处理、区块链等特殊场景。
