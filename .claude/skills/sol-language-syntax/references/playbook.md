# Sol 多语言语法使用规范 · Playbook（进阶参考）

> 素材来源：`data/responses/31-syntax-r1a.text.md`（12 门主流语言谱系、语法对照、惯用法/坏味道、跨语言陷阱）、`32-syntax-r1b.text.md`（第二梯队语言、底层/领域语言、选型表、翻译规则）、`33-syntax-r2.text.md`（自蒸馏《多语言语法使用规范》）。r2 自注：C# 无专属语法原文，其条目沿用通用原则；JS/TS 条目采用原文 JS 运行时惯例。

## 1. 心智模型与决策：一句话与语言选型速查

**一句话**：遵循项目惯例与语言语义，用惯用机制表达约束，以测试核对边界。

| 场景 | 首选语言 | 一句话理由 | 避免项 |
|---|---|---|---|
| CLI | Go | 构建部署简便 | 忽略退出码 |
| Web 后端 | Java | 框架与运维成熟 | 阻塞线程池失控 |
| 数据处理 | SQL | 集合运算下推 | 逐行往返 |
| 前端 | TypeScript | 浏览器生态与类型检查 | 滥用 any |
| 系统编程 | Rust | 所有权表达约束 | 扩大 unsafe 边界 |
| 嵌入式 | C | 工具链覆盖广 | 依赖未定义行为 |
| 自动化 | Python | 库丰富、易维护 | 拼接 Shell 命令 |
| 数据科学/ML | Python | 模型与算子生态成熟 | 热点纯 Python 循环 |
| 并发服务 | Elixir | 进程隔离与监督树 | 阻塞调度器 |
| EVM 合约 | Solidity | 平台原生生态 | 未经审查部署 |
| 跨端移动 | Dart | Flutter 共享 UI | 忽略平台差异 |
| 高性能游戏 | C++ | 引擎生态与性能控制 | 帧循环频繁分配 |

## 2. 核心语法对照总表（16 行 · r2 §3）

| 主题 | Python | JavaScript | Go | Java | Rust |
|---|---|---|---|---|---|
| 变量/不可变 | `x=1` | `const x=1` | `x:=1` | `final var x=1;` | `let x=1;` |
| 空值 | `x is None` | `x?.a ?? d` | `p==nil` | `Optional` | `Option<T>` |
| 条件/分支 | `if`/`elif` | `if`/`else` | `switch` | `switch` 表达式 | `match` |
| 迭代 | `for x in xs:` | `for(const x of xs)` | `for _,x:=range xs` | `for(var x:xs)` | `for x in &xs` |
| 函数/默认值 | `def f(x=0):` | `function f(x=0){}` | `func f(x int){}` | `void f(int x){}` | `fn f(x:i32){}` |
| 字符串 | `f"{x}"` | 模板字面量 | `fmt.Sprintf("%v",x)` | `"%s".formatted(x)` | `format!("{x}")` |
| 集合 | `[1,2]` | `[1,2]` | `[]int{1,2}` | `List.of(1,2)` | `vec![1,2]` |
| 泛型 | `list[int]` | 无原生泛型 | `func F[T any](x T){}` | `List<T>` | `Vec<T>` |
| 错误处理 | `try`/`except` | `try`/`catch` | 返回 `error` | `try`/`catch` | `Result`/`?` |
| 资源清理 | `with` | `try`/`finally` | `defer f.Close()` | try-with-resources | RAII/`Drop` |
| 导入 | `import math` | `import {f} from "./m.js";` | `import "fmt"` | `import java.util.List;` | `use std::io;` |
| 函数命名 | `snake_case` | `camelCase` | `mixedCaps`，大写导出 | `camelCase` | `snake_case` |
| 常量/枚举 | 大写约定/`Enum` | `const`，无原生枚举 | `const`/`iota` | `static final`/`enum` | `const`/`enum` |
| 测试 | `def test_f():` | `test("f",()=>{})` | `func TestF(t *testing.T){}` | `@Test void f(){}` | `#[test] fn f(){}` |
| 注释/文档 | `#`/文档字符串 | `//`/JSDoc | `//`/声明前文档 | `//`/Javadoc | `//`/`///` |
| 相等/身份 | `==` 比列表内容 | `===` 比数组身份 | 接口注意带类型 nil | `equals` 比逻辑值 | `match` 区分枚举分支 |

说明：Go、Rust 无默认参数，Java 默认参数用重载；测试示例分别对应 pytest、Node、Go testing、JUnit 与 Rust 测试机制。

## 3. 语言谱系与第二梯队（来自 r1a/r1b，编辑性提要）

- **r1a 覆盖的 12 门主流语言**：Python、JavaScript、TypeScript、Go、Java、C#、Rust、C++、Kotlin、Swift、Ruby、PHP（谱系速览：类型系统、主流范式、内存管理、并发模型、包管理、定位）。
- **r1b 补充**：C、Scala、Elixir、Haskell、OCaml、Clojure、Lua、Dart、R、Julia、Zig、Perl、Bash/PowerShell、Solidity 等第二梯队；底层/系统级语法要点（指针与引用、值/引用语义、内存布局、`unsafe`/FFI、位运算、宏/元编程、编译期计算、手动资源管理）；领域语言习惯（SQL：命名/格式化/CTE/分页/注入防护；Shell：严格模式/引号/退出码；正则/JSON/YAML/Protobuf/GraphQL/Makefile/Dockerfile 的惯用法）；语言选型表与跨语言翻译检查清单。
- 全量原始内容见 `data/responses/31-syntax-r1a.text.md` 与 `32-syntax-r1b.text.md`。

## 4. 案例与决策规则：跨语言陷阱与翻译检查清单（18 条 · r2 §6）

- [ ] JS→Python：`"1"+2` 从拼接变为类型错误。
- [ ] Python→Go/Java：`-3//2` 向下取整 vs 整数除法截断。
- [ ] Python→Java：可扩展整数 vs `int` 溢出回绕。
- [ ] Python→Go：列表别名、数组复制与切片共享。
- [ ] Java→Rust：引用复制 vs 非 `Copy` 值所有权转移。
- [ ] JS→Python：循环闭包逐轮绑定 vs 调用时查找。
- [ ] Go 版本迁移：1.22+ 语言语义下 `range` 的 `:=` 逐轮新建 vs `=` 复用。
- [ ] Python→JS：列表内容相等 vs 数组身份相等。
- [ ] Python→JS：空列表为假 vs 空数组为真。
- [ ] JS→Rust：核对 `null`、`undefined` 与 `Option` 的缺失语义。
- [ ] Python→Go：负下标与切片越界端点。
- [ ] JS→Rust：字符串长度是 UTF-16 码元还是 UTF-8 字节。
- [ ] Go→PHP：大小写、导出与函数名规则。
- [ ] Python→Rust：GC 回收时机 vs 作用域析构。
- [ ] 任意语言互译：位宽、符号、移位、浮点与 NaN。
- [ ] 任意语言互译：求值顺序、惰性与副作用。
- [ ] 任意语言互译：时区、单位、错误传播与清理。
- [ ] 任意语言互译：共享、取消、背压、等待及边界测试。

## 5. 反模式清单（10 条 · r2 §7）

1. 硬搬源语言对象模型。2. 把静态类型强转当数据校验。3. 忽略整数宽度与符号。4. 混淆字符数和字节数。5. 吞错误或静默返回默认值。6. 依赖未定义行为。7. 跨 FFI 错误释放内存。8. 无同步共享可变状态。9. 逐字翻译循环并忽略集合 API。10. 使用宏隐藏副作用或控制流。

## 6. 边界与失效条件

- **项目惯例优先**：r2 系统提示词第一条即"优先遵循项目固定版本、格式化、检查与命名规则"；本规范只在项目无约定时作为默认。
- C# 无专属语法原文（仅通用规则）；JS/TS 惯用法采用 JS 运行时惯例，TS 特有类型系统细节未展开。
- 语言版本差异（如 Go 1.22 range 语义、Python 3.13+、Java 新版本特性）以官方文档为准；表中片段为最小时尚用法示例。
- 本规范覆盖"语法与惯用法层"，不替代数据结构选型（见 `sol-data-structures`）与程序设计/OOP（见 `sol-program-design`）。
- 来自 2026-12-19 对 `gpt-6.2-sol` 的访谈。

## 7. 素材来源

- `data/responses/31-syntax-r1a.text.md`、`32-syntax-r1b.text.md`：两场 r1 原始回答。
- `data/responses/33-syntax-r2.text.md`：一句话、选型表、16 行核心语法对照、Top 惯用法/坏味道（6 语言）、18 条跨语言陷阱、禁止清单 10 条、系统提示词。
