# 架构文档与离线交互式架构图 — 验收报告（ACCEPTANCE）

> 执行人：worker-14（T14）　｜　核验日期：2026-12-29　｜　基线：批准版计划 v6（[../SPEC.md](../SPEC.md) 的「验收项」与 [../PLAN.md](../PLAN.md)）
> 以下每条均写明实际运行的命令与结果，未编造。

## 汇总

| 项 | 结论 | 要点 |
|---|---|---|
| A1 文件存在非空 | PASS | 11 篇领域文档、10 个领域数据 JS、D11-flows.js、manifest.js、index.html/style.css/app.js、tools/verify.mjs、README.md、VALIDATION.md、ACCEPTANCE.md 全部存在非空 |
| A2 JS 语法 | PASS | 13 个 JS（app.js + data/*.js）`node --check` 退出码 0 |
| A3 ARCH_DOMAINS | PASS | verify.mjs 153 项断言全通过 |
| A4 ARCH_FLOWS | PASS | verify.mjs 59 项断言全通过 |
| A5 ARCH_META | PASS | verify.mjs 48 项断言全通过 |
| A6 index.html | PASS | verify.mjs 7 项断言 + 两条 grep 均无匹配 |
| A7 app.js | PASS | verify.mjs 7 项断言 + 特性函数 grep |
| A8 领域文档 | PASS | verify.mjs 54 项（领域）+ 24 项（D11 流程）全通过 |
| A9 架构 README | PASS | 链接自检 60 条相对链接全部存在；含打开方式、领域表、流程表、契约、校验命令、文件全列表 |
| A10 入口更新 | PASS | 根 README/CHANGELOG/AGENTS 最小增量；docs/README.md 登记 docs/architecture |
| A11 PLAN/SPEC 落盘 | PASS | docs/PLAN.md（7044 字节）、docs/SPEC.md（21538 字节）存在，内容取自批准版 v6 |
| A12 git 基线核对 | PASS | 相对基线仅新增 docs/architecture/、docs/PLAN.md、docs/SPEC.md、docs/README.md；无新增 lib/packages/kernels/test 改动 |
| A13 Edge 无头渲染 | PASS | 实际运行 Edge headless dump-dom，DOM 含 10 个领域卡片（D01..D10） |
| A14 全部 worker [done] | PASS | board 状态表 planner-lib/runtime/html/verify、qa-plan/qa-verify、worker-1..13 均 done=true 且末条为 [done]；本报告即 worker-14 收尾 |

## A1 文件存在且非空

命令：

```bash
ls docs/architecture docs/architecture/domains docs/architecture/data docs/architecture/tools
node docs/architecture/tools/verify.mjs   # 分组「A1 文件存在」
```

结果：

- `docs/architecture/`：`VALIDATION.md`、`app.js`、`data/`、`domains/`、`index.html`、`style.css`、`tools/`；T14 新增 `README.md`、`ACCEPTANCE.md`。
- `docs/architecture/domains/`：11 篇 `D01-shell-ui.md` … `D10-build-release.md`、`D11-cross-flows.md`（每篇 89–216 行）。
- `docs/architecture/data/`：11 个数据 JS（`D01-shell-ui.js` … `D10-build-release.js`、`D11-flows.js`）+ `manifest.js`，共 12 个（每个 31–124 行）。
- `docs/architecture/tools/verify.mjs`（510 行）；`index.html`（86 行）、`style.css`（751 行）、`app.js`（1188 行）。
- 新建 T14 文件：`docs/architecture/README.md`、`docs/architecture/ACCEPTANCE.md`（本文件）、`docs/PLAN.md`、`docs/SPEC.md`、`docs/README.md`。
- `verify.mjs` 分组 `A1 文件存在: PASS 27 / FAIL 0`（27 个文件逐个存在且非空）。

## A2 全部 JS 通过 node --check

命令：

```bash
node --check docs/architecture/app.js && for f in docs/architecture/data/*.js; do node --check "$f" || exit 1; done; echo $?
```

结果：退出码 `0`，13 个 JS（`app.js` + 12 个 `data/*.js`）全部语法合法；`verify.mjs` 分组 `A2 JS 语法: PASS 13 / FAIL 0` 一致。

## A3–A5 verify.mjs 394 项断言

命令：

```bash
node docs/architecture/tools/verify.mjs; echo $?
```

结果：退出码 `0`，输出逐项 `[PASS]`，汇总：

```text
A1 文件存在: PASS 27 / FAIL 0
A2 JS 语法: PASS 13 / FAIL 0
A6 index.html: PASS 7 / FAIL 0
A7 app.js: PASS 7 / FAIL 0
沙箱加载: PASS 2 / FAIL 0
A3 ARCH_DOMAINS: PASS 153 / FAIL 0
A4 ARCH_FLOWS: PASS 59 / FAIL 0
A5 ARCH_META: PASS 48 / FAIL 0
A8 领域文档: PASS 54 / FAIL 0
A8 D11 流程文档: PASS 24 / FAIL 0
总计: 394 项断言，通过 394，失败 0
RESULT: PASS
```

- 沙箱加载：按 `index.html` 脚本顺序在 `{window:{}}` 中加载后，`window` 仅暴露 `ARCH_DOMAINS` / `ARCH_FLOWS` / `ARCH_META`。
- A3（153 项）：`ARCH_DOMAINS` 恰 10 条、id 唯一且顺序 D01..D10；slug/layer/name 与固定注册表一致；`paths` 1–8 且全部存在；`responsibilities` 3–6；`keyFiles` 8–15 且均为真实文件、`role` 非空；`dependencies` 严格等于固定依赖表、无重复、无自环；`components` 3–8；`stats.files` 为正整数。
- A4（59 项）：`ARCH_FLOWS` 恰 8 条 F01..F08 且连续；每条 4–12 步；`from`/`to` ∈ D01..D10；`label`/`desc` 非空。
- A5（48 项）：`ARCH_META` 的 schemaVersion/generatedAt/title/subtitle/layers 正确；`domains` 10 条与数据一致且 `doc`/`data` 相对路径存在；`flows` 8 条一致；`totals = {domains:10, flows:8, files:3529}`。
- 详细分组说明另见 [VALIDATION.md](VALIDATION.md)。

## A6 index.html 无外链/module/fetch 与脚本顺序

命令与结果：

```bash
grep -nE '<(script|link|img)[^>]+(src|href)=["'\'']https?://' docs/architecture/index.html
# 无输出，退出码 1

grep -nE 'fetch\(|XMLHttpRequest|type=["'\'']module' docs/architecture/app.js docs/architecture/index.html
# 无输出，退出码 1
```

`verify.mjs` 分组 `A6 index.html: PASS 7 / FAIL 0`：可读取、无 http(s) 外链（src/href/url/import）、无 `type="module"`、无 fetch/XHR、无内联 script、无内联事件属性；脚本顺序实测（读 `index.html` 第 64–78 行）为 `data/D01-shell-ui.js` … `data/D10-build-release.js` → `data/D11-flows.js` → `data/manifest.js` → `app.js`。

## A7 app.js 特性与 DOM API

命令：

```bash
grep -nE 'function (buildLayout|renderHeader|renderCanvas|renderEdges|renderDetail|openDomain|closeDetail|renderFlowList|selectFlow|renderFlowSteps|updateStepUI|switchView|updateHighlights|updateTransform|zoomBy|init)' docs/architecture/app.js
grep -nE 'createElementNS|textContent|addEventListener\(' docs/architecture/app.js | wc -l
grep -nE 'innerHTML|fetch\(|XMLHttpRequest|import |export ' docs/architecture/app.js
```

结果：

- 命中 `buildLayout`（235）、`renderHeader`（272）、`renderCanvas`（294）、`renderEdges`（418）、`renderDetail`（478）、`buildChipRow`（602）、`openDomain`（625）、`closeDetail`（634）、`renderFlowList`（642）、`selectFlow`（669）、`renderFlowSteps`（683）、`buildStepNode`（724）、`updateStepUI`（732）、`updateFlowListState`（810）、`switchView`（835）、`updateHighlights`（904）、`updateTransform`（964）、`zoomBy`（1017）、`init`（1163）。
- `createElementNS|textContent|addEventListener(` 共 41 处。
- `innerHTML|fetch(|XMLHttpRequest|import |export ` 无匹配（退出码 1）。
- `verify.mjs` 分组 `A7 app.js: PASS 7 / FAIL 0`：无 fetch/XHR、无 `.innerHTML =`、无 import/export、使用 `createElementNS`（SVG）与 `textContent`。
- Edge 渲染 DOM 实测：`#edges` 含 5 个层色 arrow marker（`arrow-presentation/logic/runtime/native/infra`，`orient="auto"`）与逐依赖生成的三次贝塞尔 `<path class="edge" data-from="D0x" data-to="D0y">`，双向边（如 D01↔D02 端点 x=410/430 错开 20px 反向曲率）可见错开。

## A8 文档章节与真实路径

`verify.mjs` 结果：

- `A8 领域文档: PASS 54 / FAIL 0` — 11 篇文档各含 7 个固定章节标题（1 概述与职责 … 7 交互流程）；每篇引用真实仓库路径 ≥10 条且全部存在（[VALIDATION.md](VALIDATION.md) 记录最少 31 条、最多 197 条）；无 `lib/workmode`、`assets/workmode`、`docs/features/work-mode` 引用；D01–D10 每篇包含其数据中全部 `keyFiles` 路径。
- `A8 D11 流程文档: PASS 24 / FAIL 0` — F01–F08 标题名称/步数与 `data/D11-flows.js` 一致，每个步骤 `label` 与 `from → to` 在文档流程表出现。

路径存在性抽检（读各域数据 JS 与 D01 文档核对）：`lib/main.dart`、`lib/workbench.dart`、`lib/chat/chat_session.dart`、`lib/kernel/agent_kernel.dart`、`lib/ide/ide_workbench.dart`、`packages/bao_xterm/lib/common/core_terminal.dart`、`lib/remote/ssh_host.dart`、`lib/browser/browser_bridge.dart`、`lib/update/update_service.dart`、`kernels/host/src/runner.ts`、`.github/workflows/release.yml` 等均存在（`verify.mjs` 已对全部 paths/keyFiles/文档引用做 `fs.existsSync` 断言）。

## A9 架构 README 登记与链接

命令（自检 `docs/architecture/README.md` 所有非 http 相对链接存在性）：

```bash
node -e "…解析 ](…) 链接并 fs.existsSync…"
```

结果：60 条相对链接，0 条失效（包含本文件 `ACCEPTANCE.md` 与 `VALIDATION.md`）。内容涵盖：简介、HTML 打开方式（双击 `index.html` / `file://` 离线 / 命令行）、领域清单表（id/slug/层/中文名/文件数/文档链接/数据链接）、D11 流程清单 F01–F08、数据契约摘要（`ARCH_DOMAINS`/`ARCH_FLOWS`/`ARCH_META` 与脚本加载顺序）、校验命令（`node docs/architecture/tools/verify.mjs`、`node --check`、两条 grep、Edge 无头）、文档与数据文件全列表。

## A10 入口更新

- 根 [README.md](../../README.md)：在「## GitHub 更新」与「## 许可与归属」之间新增「## 架构文档」小节，链接 `docs/architecture/index.html` 与 `docs/architecture/README.md`（含 ACCEPTANCE 链接）；用 Edit 做最小增量，未覆盖既有内容。
- 根 [CHANGELOG.md](../../CHANGELOG.md)：在 `## Unreleased` 的 `### Added` 下追加一条「架构文档与离线交互式架构图」（`docs/architecture/`，20 个编排成员协作产出）。
- [AGENTS.md](../../AGENTS.md)：目录地图 `docs/` 条目后补 `docs/architecture/` — 架构文档与离线 HTML 架构图。
- 新建 [docs/README.md](../README.md)：登记 docs/ 既有文档（auto-update.md、browser-extension-store/、contributor-scoring.md、extensions.md、features/、git-idea-parity-goal.md、macos-edit-commands.md、markdown-preview-goal.md、mobile-link.md、port/、release.md、ssh-remote-goal.md、ssh-remote.md、stash.md、upstream-import.md、windows.md、workbench-architecture.md）并重点登记 `docs/architecture/` 全部入口与本次新增文档；相对链接自检 34 条，0 条失效。

注意：上述三个根文件在本次任务开始前已有未提交修改（基线中即列为 `M`），本次只做了上述插入；`git diff --stat` 相对 HEAD 显示 `AGENTS.md | 6 ++----`、`CHANGELOG.md | 11 +--------`、`README.md | 12 ++++++------` 是既有修改与本次最小增量的合计，未回滚任何既有内容。

## A11 PLAN / SPEC 落盘

- `docs/PLAN.md`（7044 字节，2026-12-29 创建）：goal、architecture、plan、T1–T14 任务表（标题/角色/依赖/交付物）、acceptance，取自批准版 v6。
- `docs/SPEC.md`（21538 字节，2026-12-29 创建）：A–H 节规格全文与 acceptance，取自批准版 v6（源：board 最后一条 `type=plan` 事件 JSON）。

## A12 git 基线核对

基线文件：`C:/Users/31702/AppData/Local/Temp/1t-arch-baseline.txt`（130 行 `git status --porcelain`，改动前保存）。

命令：

```bash
git status --porcelain > /tmp/curr-status2.txt; wc -l /tmp/curr-status2.txt
diff <(sort "C:/Users/31702/AppData/Local/Temp/1t-arch-baseline.txt") <(sort /tmp/curr-status2.txt)
comm -13 <(sort "C:/Users/31702/AppData/Local/Temp/1t-arch-baseline.txt") <(sort /tmp/curr-status2.txt) | grep -E ' (lib/|packages/|kernels/|test/)'
```

结果：

- 当前 `git status --porcelain` 共 **134 行**（基线 130 行）；diff 仅 4 行新增（行号 126–129）：
  `?? docs/PLAN.md`、`?? docs/README.md`、`?? docs/SPEC.md`、`?? docs/architecture/`。
- 基线已有的 ` M README.md`、` M CHANGELOG.md`、` M AGENTS.md` 保持为 `M`，无其他状态变化；所有基线中的 `M`/`D` 条目（含 `lib/` 既有脏改动）未被新增或回滚。
- 相对基线针对 `lib/`、`packages/`、`kernels/`、`test/` 的新增差异：**无**（`comm … | grep` 无输出，退出码 1）。
- 本次 T14 全程未执行任何 git 写操作（仅 `git status --porcelain`、`git diff --stat` 等只读命令）。

## A13 Edge 无头渲染检查

命令：

```bash
"/c/Program Files (x86)/Microsoft/Edge/Application/msedge.exe" --headless=new --disable-gpu \
  --user-data-dir="$TEMP/1t-arch-edge-check" --dump-dom \
  "file:///D:/31702/1t-code/docs/architecture/index.html" > /tmp/edge-dom.html
echo $?; wc -c /tmp/edge-dom.html
```

结果：

- 退出码 `0`，DOM 输出 26317 字节。
- 渲染出 10 个领域卡片 `class="card layer-*" data-id="D01".."D10"`，`aria-label` 分别为「D01 外壳与工作台 UI，表现层，77 个文件」「D02 对话与模型，表现层，296 个文件」…（10 个 id 唯一齐全）；10 个中文名称（外壳与工作台 UI、对话与模型、内核与协作、IDE 与编辑器、终端与原生、远程与网络、浏览器与调试、平台与数据、引擎与内核宿主、构建与发布）均出现在 DOM 中。
- `<svg id="edges" width="840" height="890" viewBox="0 0 840 890">` 内含 5 个层色 `arrow-*` marker 与全部依赖边 `<path class="edge" data-from data-to>`；卡片 `style="left:…;top:…"` 已按分层绝对定位。

## A14 全部 worker 已 [done]

命令：`board_read(status=true)`（编排事件板 `666089d2-3722-4468-97f0-f0ee73d84fde`）。

结果（检查时快照）：`active: 20`；`planner-lib`、`planner-runtime`、`planner-html`、`planner-verify`、`qa-plan`、`qa-verify`、`worker-1` … `worker-13` 的 `done` 均为 `true`，其中 worker-1..13 最后一条消息为 `@指挥官 [done]` 汇报，含各自验证命令与结果（如 worker-13 报告 verify.mjs 394 项断言 PASS、退出码 0）。`worker-14` 为本任务收尾成员，完成本报告后即以 `@指挥官 [done]` 汇报。

## 结论

A1–A14 全部核验通过（A13 实际执行未跳过）。共新增/登记：
- 架构文档总索引 [README.md](README.md)、验收报告 [ACCEPTANCE.md](ACCEPTANCE.md)、校验记录 [VALIDATION.md](VALIDATION.md)；
- 领域文档 11 篇、数据 JS 12 个、HTML 外壳 3 个、校验脚本 1 个（由 T1–T13 产出，本报告复核）；
- [../PLAN.md](../PLAN.md)、[../SPEC.md](../SPEC.md)、[../README.md](../README.md)，以及根 README.md / CHANGELOG.md / AGENTS.md 的最小增量入口。
