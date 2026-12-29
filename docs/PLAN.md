# 1t-code 架构文档与离线交互式架构图 — PLAN

> 批准版计划 v6 定稿。SPEC 全文见 [SPEC.md](SPEC.md)，架构文档总索引见 [architecture/README.md](architecture/README.md)，验收报告见 [architecture/ACCEPTANCE.md](architecture/ACCEPTANCE.md)。

## 目标（goal）

使用 20 个编排成员（4 planner + 2 QA + 14 执行 worker）调研并列出 1t-code 项目的详细架构（docs/architecture/domains/ 下 11 篇领域文档），并用交互式离线 HTML（docs/architecture/index.html，file:// 直接可开）绘制项目分层架构图与跨层流程图。所有引用路径必须真实存在。

## 架构（architecture）

分层（5 层，无空层；D11 仅流程数据不入分层卡片）：
- presentation：D01 外壳与工作台 UI（组合根 lib/main.dart + lib/workbench.dart 装配所有领域）、D02 对话与模型（chat/workspace/models/swarm/usage）
- logic：D03 内核与协作（kernel/orchestrator/bots/customize/stash/extensions）、D04 IDE 与编辑器（ide/bao_editor/bao_markdown/search）、D07 浏览器与调试（browser/debug/diagnostics/images/browser_extension/bao_websearch）
- runtime：D06 远程与网络（remote/link/network/bao_remote/bao_link/bao_iroh）、D09 引擎与内核宿主（one_t_engine/bao_agent/kernels 全部，含 kernels/host、kernels/acp、kernels/sdk、kernels/plugins）
- native：D05 终端与原生（bao_xterm/bao_pty/bao_conpty/lib/bash_exe/bao_sampler/bao_screen）
- infra：D08 平台与数据（platform/settings/update/channel/forge/notifications/telemetry/base）、D10 构建与发布（pubspec/windows/linux/macos/web/tool/scripts/assets/.github/site）
- D11 跨层关键流程：F01–F08 流程数据（window.ARCH_FLOWS），不出现在 ARCH_DOMAINS。

团队（共 20 个 session_new）：4 只读 planner（planner-lib/runtime/html/verify）+ 2 只读 qa（qa-plan/qa-verify）+ 14 执行 worker（worker-1..14，T1–T14 一一对应）。worker 共享同一工作目录、不建 worktree、按 files_owned 互斥；禁止任何 git 写操作；git add/commit/push/PR 由指挥官统一执行，仅 `git add docs/architecture docs/PLAN.md docs/SPEC.md docs/README.md` 及 README/CHANGELOG/AGENTS 的最小增量。

## 实施步骤（plan）

1) 规划（已完成）：指挥官 v1 → planner-lib/runtime/html/verify 调研并提交 v2–v5；qa-verify 指出 v5 的 slug/数据契约冲突等问题；指挥官提交 v6 合并定稿（本版本）。
2) QA：qa-plan 与 qa-verify 对 v6 正式调用 orchestrator_plan(action:"review", score, verdict, issues)；verdict=pass 且 score>=70 后指挥官 approve。
3) 执行（14 worker 并行，W1–W12 无相互依赖，W13 依赖 T1–T12，W14 依赖 T13）：
   W1 D01 外壳UI；W2 D02 对话与模型；W3 D03 内核与协作；W4 D04 IDE 与编辑器；W5 D05 终端与原生；W6 D06 远程与网络；W7 D07 浏览器与调试；W8 D08 平台与数据；W9 D09 引擎与内核宿主；W10 D10 构建与发布；W11 D11 跨层流程；
   W12 HTML 外壳（index.html/style.css/app.js）；
   W13 manifest.js + tools/verify.mjs + VALIDATION.md；
   W14 README.md（架构索引）+ ACCEPTANCE.md + docs/PLAN.md + docs/SPEC.md + docs/README.md + 根 README/CHANGELOG/AGENTS 最小入口。
4) 集成：指挥官检查全部 [done]，运行 `node docs/architecture/tools/verify.mjs` 与 Edge 无头渲染检查，统一提交/推送/建 issue+PR，记录 ISSUES.md/PR.md。

## 任务列表（tasks）

| id | 标题 | 角色 | 依赖 | 交付物 |
|---|---|---|---|---|
| T1 | D01 外壳与工作台 UI 架构文档+数据 | worker-1 | — | docs/architecture/domains/D01-shell-ui.md；docs/architecture/data/D01-shell-ui.js |
| T2 | D02 对话与模型 架构文档+数据 | worker-2 | — | docs/architecture/domains/D02-chat-models.md；docs/architecture/data/D02-chat-models.js |
| T3 | D03 内核与协作 架构文档+数据 | worker-3 | — | docs/architecture/domains/D03-kernel-collab.md；docs/architecture/data/D03-kernel-collab.js |
| T4 | D04 IDE 与编辑器 架构文档+数据 | worker-4 | — | docs/architecture/domains/D04-ide-editor.md；docs/architecture/data/D04-ide-editor.js |
| T5 | D05 终端与原生 架构文档+数据 | worker-5 | — | docs/architecture/domains/D05-terminal-native.md；docs/architecture/data/D05-terminal-native.js |
| T6 | D06 远程与网络 架构文档+数据 | worker-6 | — | docs/architecture/domains/D06-remote-network.md；docs/architecture/data/D06-remote-network.js |
| T7 | D07 浏览器与调试 架构文档+数据 | worker-7 | — | docs/architecture/domains/D07-browser-debug.md；docs/architecture/data/D07-browser-debug.js |
| T8 | D08 平台与数据 架构文档+数据 | worker-8 | — | docs/architecture/domains/D08-platform-data.md；docs/architecture/data/D08-platform-data.js |
| T9 | D09 引擎与内核宿主 架构文档+数据 | worker-9 | — | docs/architecture/domains/D09-engine-host.md；docs/architecture/data/D09-engine-host.js |
| T10 | D10 构建与发布 架构文档+数据 | worker-10 | — | docs/architecture/domains/D10-build-release.md；docs/architecture/data/D10-build-release.js |
| T11 | D11 跨层关键流程文档+数据（F01–F08） | worker-11 | — | docs/architecture/domains/D11-cross-flows.md；docs/architecture/data/D11-flows.js |
| T12 | HTML 外壳 index.html/style.css/app.js | worker-12 | — | docs/architecture/index.html；docs/architecture/style.css；docs/architecture/app.js |
| T13 | manifest.js 汇总 + verify.mjs 校验 + VALIDATION.md | worker-13 | T1–T12 | docs/architecture/data/manifest.js；docs/architecture/tools/verify.mjs；docs/architecture/VALIDATION.md |
| T14 | 完整性核对、文档登记与验收报告 | worker-14 | T13 | docs/architecture/README.md；docs/architecture/ACCEPTANCE.md；docs/PLAN.md；docs/SPEC.md；docs/README.md；根 README.md/CHANGELOG.md/AGENTS.md 最小增量 |

## 验收（acceptance）

A1 11 篇领域文档 + 10 个领域数据 JS + D11-flows.js + manifest.js + index.html/style.css/app.js + tools/verify.mjs + README.md + VALIDATION.md + ACCEPTANCE.md 存在非空；A2 全部 JS 通过 node --check；A3 沙箱加载后 ARCH_DOMAINS 恰 10 条且字段/枚举/依赖表严格符合固定注册表，keyFiles 8–15 且路径真实存在；A4 ARCH_FLOWS 恰 8 条 F01–F08，from/to ∈ D01..D10；A5 ARCH_META 与数据一致；A6 index.html 无外链/module/fetch，脚本顺序正确；A7 app.js 含分层图/SVG 连线含环与双向错开/详情/搜索/缩放平移重置/流程视图且用 DOM API 无 innerHTML；A8 每篇文档 7 章节且≥10 条真实路径、无已删 work-mode 路径；A9 docs/architecture/README.md 登记全部文档并含打开方式与校验命令；A10 根 README/CHANGELOG/AGENTS 最小增量入口 + 新建 docs/README.md 登记；A11 docs/PLAN.md 与 docs/SPEC.md 落盘；A12 未改动 lib/packages/kernels/test；A13 可选 Edge 无头渲染出现 10 个领域卡片；A14 所有 worker [done] 报告含验证命令与结果。
