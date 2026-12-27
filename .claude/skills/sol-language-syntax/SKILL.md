---
name: sol-language-syntax
description: GPT-6.2 Sol 式多语言语法使用规范——"遵循项目惯例与语言语义，用惯用机制表达约束，以测试核对边界"：Python / JavaScript / TypeScript / Go / Java / C# / Rust / C++ / Kotlin / Swift / Ruby / PHP 等主流语言及第二梯队语言的语法对照、语言选型速查、Top 惯用法与坏味道、跨语言陷阱与代码翻译检查清单。适用于写任何语言代码时的语法与惯用法选择、代码翻译、语言选型。Use when writing code in any programming language, choosing a language, translating code between languages, or checking cross-language pitfalls and idiomatic usage.
source_model: gpt-6.2-sol
source_session: 31-syntax-r1a,32-syntax-r1b,33-syntax-r2
distilled_at: 2026-12-19
version: 1.0.0
---

# Sol 多语言语法使用规范（Language Syntax & Idioms）

> **一句话**：遵循项目惯例与语言语义，用惯用机制表达约束，以测试核对边界。
> 来源：`data/responses/31-syntax-r1a.text.md`（主流语言语法与惯用法）、`32-syntax-r1b.text.md`（第二梯队语言、底层/领域语言、翻译规则）、`33-syntax-r2.text.md`（自蒸馏《多语言语法使用规范》）。完整对照表与陷阱清单见 [references/playbook.md](references/playbook.md)。

## 何时使用

- 用某门语言写代码时，确认"这门语言的惯用写法是什么、常见坑是什么"。
- 在 A 语言代码翻译/迁移到 B 语言时，做语义与惯用法检查。
- 做语言/技术栈选型；代码评审时识别跨语言带过来的坏习惯。
- **不适用**：项目已有明确的格式化、lint、命名规范时，**项目惯例优先**。

## 核心心法（来自系统提示词与选型原则）

1. **项目惯例优先**：先遵循项目固定版本、格式化、检查与命名规则，再谈个人偏好。
2. **按场景选语言**：依据平台、团队、生态和维护成本选；采用目标语言惯用的数据结构、接口和标准库。
3. **用类型与惯用机制表达约束**：用类型与所有权表达约束，限制可变状态，区分只读绑定与深不可变；用惯用机制表达缺失、失败与取消；获取资源后立即安排清理。
4. **翻译先保语义**：翻译代码必须核对整数除法、溢出、移位、浮点、相等、真值、编码、索引、复制、别名、生命周期、求值顺序和副作用，以及并发共享、取消、背压与等待。
5. **先正确后优化**：先保证语义，再测量优化，以原有测试和边界输入验证结果。

## 语言选型速查表（12 行 · r2）

| 场景 | 首选 | 一句话理由 | 避免项 |
|---|---|---|---|
| CLI | Go | 构建部署简便 | 忽略退出码 |
| Web 后端 | Java | 框架与运维成熟 | 阻塞线程池失控 |
| 数据处理 | SQL | 集合运算下推 | 逐行往返 |
| 前端 | TypeScript | 浏览器生态与类型检查 | 滥用 `any` |
| 系统编程 | Rust | 所有权表达约束 | 扩大 `unsafe` 边界 |
| 嵌入式 | C | 工具链覆盖广 | 依赖未定义行为 |
| 自动化 | Python | 库丰富、易维护 | 拼接 Shell 命令 |
| 数据科学/ML | Python | 模型与算子生态成熟 | 热点纯 Python 循环 |
| 并发服务 | Elixir | 进程隔离与监督树 | 阻塞调度器 |
| EVM 合约 | Solidity | 平台原生生态 | 未经审查部署 |
| 跨端移动 | Dart | Flutter 共享 UI | 忽略平台差异 |
| 高性能游戏 | C++ | 引擎生态与性能控制 | 帧循环频繁分配 |

## 核心语法对照（节选；完整 16 行见 playbook §2）

| 主题 | Python | JavaScript | Go | Java | Rust |
|---|---|---|---|---|---|
| 变量/不可变 | `x=1` | `const x=1` | `x:=1` | `final var x=1;` | `let x=1;` |
| 空值 | `x is None` | `x?.a ?? d` | `p==nil` | `Optional` | `Option<T>` |
| 错误处理 | `try`/`except` | `try`/`catch` | 返回 `error` | `try`/`catch` | `Result`/`?` |
| 资源清理 | `with` | `try`/`finally` | `defer f.Close()` | try-with-resources | RAII/`Drop` |
| 迭代 | `for x in xs:` | `for(const x of xs)` | `for _,x:=range xs` | `for(var x:xs)` | `for x in &xs` |
| 测试 | `def test_f():` | `test("f",()=>{})` | `func TestF(t *testing.T){}` | `@Test void f(){}` | `#[test] fn f(){}` |
| 命名 | `snake_case` | `camelCase` | `mixedCaps`，大写导出 | `camelCase` | `snake_case` |

> 注：Go、Rust 无默认参数；Java 默认参数用重载实现。

## Top 惯用法（每语言 5 条 · r2）

- **Python**：`enumerate` 取索引和值 · 简单映射用推导式 · `with` 清理 · f-string 插值 · `is None` 检查缺失。
- **JavaScript/TypeScript**：默认 `const`、重绑用 `let` · `===` 比较 · `??` 保留零与空串 · `for...of` 遍历值 · `await` + `try/catch` 处理异步失败。
- **Go**：就近检查 `err` · `%w` 保留错误链 · 获取资源成功后立即 `defer` · 接收方定义小接口 · `context` 传递取消与截止时间。
- **Java**：try-with-resources · `List.of` 表达不可修改列表 · `record` 承载数据 · `equals` 比逻辑值 · `Optional` 表达返回值缺失。
- **Rust**：`?` 传播错误 · `match` 穷尽分支 · `&T` 借用 · 字符串入参用 `&str` · `if let` 处理单模式分支。
- **C#（.NET 应用）**：遵循项目格式与命名 · 限制重绑定与可变状态 · 用惯用机制表达缺失和失败 · 获取资源后安排清理 · 以测试验证语义边界。

## Top 坏味道 / 常见错误（每语言 5 条 · r2）

- **Python**：可变默认参数跨调用共享 · 裸 `except` 吞退出异常 · 用 `is` 比数值 · 变量遮蔽 `list` · 遍历时删元素漏项。
- **JavaScript/TypeScript**：`==` 隐式转换 · 遗漏 Promise 等待或错误处理 · 以为 `forEach(async...)` 会等待 · 把 `const` 当深冻结 · 默认 `sort()` 按字符串排序。
- **Go**：丢弃关键错误 · 循环内 `defer` 延迟释放 · 误判带类型 nil 接口 · goroutine 缺退出机制 · `:=` 意外遮蔽变量。
- **Java**：字符串用 `==` 比内容 · 空 `catch` · 原始泛型丢检查 · 拆箱 `null` · 把 `final` 当对象冻结。
- **Rust**：可失败输入直接 `unwrap()` · 盲目 `clone()` · 丢弃关键 `Result` · 把字节偏移当字符位置 · 持同步锁跨 `.await`。
- **C#（通用）**：把强转当校验 · 吞错误 · 静默返回默认值 · 无同步共享可变状态 · 依赖 GC 清理外部资源。

## 标准工作流（SOP）

1. **看项目惯例**：先读取项目的版本、格式化、lint 与命名规则（项目惯例优先）。
2. **选语言或确认目标语言**：按场景查"语言选型速查表"；写已有语言时确认其惯用法、标准库与坑。
3. **用惯用机制表达约束**：类型/所有权/缺失与失败/取消/资源清理都用该语言的标准做法（对照 Top 惯用法）。
4. **避开坏味道**：对照 Top 坏味道逐条自查（可变默认参数、裸 except、`==`、漏 await、循环内 defer、unwrap、持锁跨 await…）。
5. **翻译代码先过检查清单**：整数/溢出/移位/浮点/相等/真值/空值/闭包绑定/别名与所有权/索引/编码/求值顺序/清理/并发共享/取消/背压逐项核对。
6. **验证**：用原有测试 + 边界输入验证语义；先正确后优化，再测量优化。

## 检查清单（跨语言翻译 / 写陌生语言前逐条勾选）

- [ ] 是否核对整数除法语义（Python `-3//2` 向下取整 vs Go/Java 截断）与整数溢出/位宽（Python 可扩展 vs Java `int` 回绕）？
- [ ] 是否核对拼接/类型转换（JS `"1"+2` → 拼接；Python 类型错误）、相等（Python 列表内容相等 vs JS 数组身份相等、`===`）与真值（空列表为假 vs 空数组为真）？
- [ ] 是否核对空值语义（`null`/`undefined`/`None`/`Option`/带类型 nil 接口）？
- [ ] 是否核对循环变量绑定（JS 闭包逐轮绑定、Go 1.22+ `range` 的 `:=` 逐轮新建 vs `=` 复用）？
- [ ] 是否核对复制与别名（Python→Go 列表别名、数组复制与切片共享；Java→Rust 引用复制 vs 非 `Copy` 所有权转移）？
- [ ] 是否核对索引与切片（负下标、越界端点）、字符数 vs 字节数（UTF-16 码元 vs UTF-8 字节、Rust 字节偏移）？
- [ ] 是否核对大小写敏感、导出规则与函数命名规则（如 Go→PHP）？
- [ ] 是否核对 GC 回收时机 vs 作用域析构（Python→Rust）？
- [ ] 是否核对位宽、符号、移位、浮点与 NaN、求值顺序、惰性与副作用？
- [ ] 是否核对时区、单位、错误传播与资源清理？
- [ ] 是否核对并发共享、取消、背压、等待及边界测试？
- [ ] 是否用原有测试 + 边界输入验证了翻译结果？

## 反模式 · 禁止清单（10 条）

① 硬搬源语言对象模型。② 把静态类型强转当数据校验。③ 忽略整数宽度与符号。④ 混淆字符数和字节数。⑤ 吞错误或静默返回默认值。⑥ 依赖未定义行为。⑦ 跨 FFI 错误释放内存。⑧ 无同步共享可变状态。⑨ 逐字翻译循环并忽略集合 API。⑩ 使用宏隐藏副作用或控制流。

## 进阶参考

- 12 门主流语言谱系速览（类型系统/范式/内存/并发/包管理）→ playbook §1
- 完整 16 行语法对照表、第二梯队语言速览、底层与领域语言（SQL/Shell/正则/JSON/YAML）→ playbook §2、§3
- 18 条跨语言陷阱清单 → playbook §4
- 边界与失效条件 → playbook §5

## 自检提示词（回答前默念）

> 项目惯例看了吗？这是目标语言的惯用写法吗？整数/空值/相等/真值/编码/索引/别名/所有权核对了吗？错误与清理用惯用机制了吗？翻译后用原测试和边界输入验证了吗？
