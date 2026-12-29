# 架构文档校验记录（VALIDATION）

> 校验脚本：`docs/architecture/tools/verify.mjs`（纯 Node 内置模块 `node:fs` / `node:path` / `node:vm` / `node:url`）
> 校验时间：2026-12-29　｜　执行人：worker-13（T13）

## 1. 校验命令

```bash
# 1) 主校验：文件存在性、JS 语法、index.html/app.js 静态检查、沙箱加载、数据结构、文档路径与 D11 流程一致性
node docs/architecture/tools/verify.mjs

# 2) SPEC G 约定的语法检查与 grep 检查（补充）
node --check docs/architecture/app.js && for f in docs/architecture/data/*.js; do node --check "$f" || exit 1; done
grep -nE '<(script|link|img)[^>]+(src|href)=["'\'']https?://' docs/architecture/index.html
grep -nE 'fetch\(|XMLHttpRequest|type=["'\'']module' docs/architecture/app.js docs/architecture/index.html
```

## 2. 运行结果

| 命令 | 退出码 | 结果 |
|---|---|---|
| `node docs/architecture/tools/verify.mjs` | `0` | **PASS** — 394 项断言，通过 394，失败 0 |
| `node --check docs/architecture/app.js` + `for f in docs/architecture/data/*.js` | `0` | 全部 13 个 JS 语法合法 |
| `grep -nE '<(script\|link\|img)[^>]+(src\|href)=["'\'']https?://' docs/architecture/index.html` | `1`（无匹配） | 无外链 http(s) 资源 |
| `grep -nE 'fetch\(\|XMLHttpRequest\|type=["'\'']module' docs/architecture/app.js docs/architecture/index.html` | `1`（无匹配） | 无 fetch/XHR/module |

另外用篡改后的临时副本（修改 manifest 中 files 值）自测：`verify.mjs` 返回退出码 `1` 并列出 `FAIL` 项，确认失败路径生效。

### verify.mjs 各组断言通过数

| 分组 | 断言内容 | 通过 | 失败 |
|---|---|---|---|
| A1 文件存在 | 11 篇领域文档、10 个领域数据 JS、D11-flows.js、manifest.js、index.html、style.css、app.js、tools/verify.mjs 存在且非空 | 27 | 0 |
| A2 JS 语法 | 13 个 JS 通过 `vm.Script` 编译且无 BOM | 13 | 0 |
| A6 index.html | 无 http(s) 外链、无 `type="module"`、无 fetch/XHR、无内联 script/事件、脚本顺序 D01..D10 → D11-flows → manifest → app.js | 7 | 0 |
| A7 app.js | 无 fetch/XHR、无 `.innerHTML =`、无 import/export、使用 createElementNS 与 textContent | 7 | 0 |
| 沙箱加载 | `{window:{}}` 按 index.html 顺序加载成功；`window` 仅暴露 `ARCH_DOMAINS`/`ARCH_FLOWS`/`ARCH_META` | 2 | 0 |
| A3 ARCH_DOMAINS | 10 条、id 唯一且顺序固定 D01..D10；slug/layer/name 与注册表一致；summary 非空；paths 1–8 且全部存在；responsibilities 3–6；keyFiles 8–15 且均为真实文件；dependencies 严格等于固定依赖表且无自环/重复；components 3–8；stats.files 正整数 | 153 | 0 |
| A4 ARCH_FLOWS | 8 条 F01..F08 连续；每条 4–12 步；from/to ∈ D01..D10；label/desc 非空 | 59 | 0 |
| A5 ARCH_META | schemaVersion/generatedAt/title/subtitle/layers 正确；domains 10 条与数据一致且 doc/data 路径存在；flows 8 条与数据一致；totals = {domains:10, flows:8, files:3529} | 48 | 0 |
| A8 领域文档 | 11 篇均含 7 个固定章节标题；每篇引用真实仓库路径 ≥10 条且全部存在（最少 31 条，最多 197 条）；无 `lib/workmode`、`assets/workmode`、`docs/features/work-mode` 引用；每篇包含其数据中全部 keyFiles 路径 | 54 | 0 |
| A8 D11 流程文档 | F01–F08 标题名称与步数同数据一致；每个步骤 label 与 `from → to` 在流程表出现 | 24 | 0 |
| **合计** | | **394** | **0** |

## 3. manifest.js 生成口径

- `domains[]`：取 `ARCH_DOMAINS` 的 `id/slug/name/layer/stats.files`，`doc = "domains/<slug>.md"`，`data = "data/<slug>.js"`，顺序固定 D01..D10。
- `flows[]`：取 `ARCH_FLOWS` 的 `id/name`，`stepCount = steps.length`（F01–F08 共 8 条）。
- `totals.files`：各域 `stats.files` 之和 = 77+296+203+499+106+163+88+123+280+1694 = **3529**。
- 最终文件为纯静态 JS：只含一条 `window.ARCH_META = { ... };` 赋值，无运行时计算、无 import/export。

## 4. 发现的问题与通知记录

- **校验失败项：无。** T1–T12 产物全部满足 SPEC A/B/C/E/G 的校验要求，无需通知任何 worker 修复。
- **观察（非违约，记录备查）：**
  - SPEC E 的示例口径写 D02 为「295 文件」，实际数据 `docs/architecture/data/D02-chat-models.js` 中 `stats.files = 296`，D02 文档表头亦写 296。`manifest.js` 按 SPEC B 要求「取各域 stats.files 数字」，因此记录为 296，`totals.files` 相应为 3529。数据与文档自洽，不影响校验。
  - D01–D10 文档章节标题存在 `## 1) 概述与职责` 与 `## 1. 概述与职责` 两种编号写法，`verify.mjs` 按「编号 + 标题关键字」匹配，两种写法均通过。
- **范围说明：** 本校验仅覆盖 T1–T13 产物（领域文档、数据 JS、manifest、index.html/style.css/app.js、tools/verify.mjs），不断言 W14 才产出的 `README.md`、`ACCEPTANCE.md`、`docs/PLAN.md`、`docs/SPEC.md`、`docs/README.md`。
- Board 通知记录：无问题需通知；完成时以 `@指挥官 [done]` 汇报（见编排事件板）。
