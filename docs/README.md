# docs/ 文档索引

本目录存放 1t-code 桌面版的说明、移植记录、目标文档与架构文档。本页为 `docs/` 子系统登记索引：先登记既有文档，再重点登记本次新增的 `docs/architecture/`。

## 重点：架构文档（`docs/architecture/`）

完整架构调研与离线交互式架构图，入口如下：

- **离线交互式架构图**：[architecture/index.html](architecture/index.html) — 直接用浏览器打开（`file://` 离线可用，无外链、无 `module`/`fetch`）。展示 5 层 10 个领域的分层架构图与 F01–F08 跨层流程图。
- **架构文档总索引**：[architecture/README.md](architecture/README.md) — 简介、打开方式、领域清单表、D11 流程清单、数据契约摘要、校验命令与文件全列表。
- **领域文档**（11 篇）：`architecture/domains/` 下 `D01-shell-ui.md` … `D10-build-release.md` 与 `D11-cross-flows.md`。
- **数据文件**（12 个）：`architecture/data/` 下 `D01-shell-ui.js` … `D10-build-release.js`、`D11-flows.js`、`manifest.js`，提供 `window.ARCH_DOMAINS` / `window.ARCH_FLOWS` / `window.ARCH_META`。
- **HTML 外壳**：`architecture/index.html`、`architecture/style.css`、`architecture/app.js`。
- **校验工具与记录**：[architecture/tools/verify.mjs](architecture/tools/verify.mjs)（`node docs/architecture/tools/verify.mjs`，394 项断言）、[architecture/VALIDATION.md](architecture/VALIDATION.md)、[architecture/ACCEPTANCE.md](architecture/ACCEPTANCE.md)。
- **计划与规格**：[PLAN.md](PLAN.md)（批准版 v6 目标/架构/步骤/任务/验收）、[SPEC.md](SPEC.md)（批准版 v6 规格全文 A–H 与验收）。

本次架构文档由 20 个编排成员（4 planner + 2 QA + 14 执行 worker，T1–T14）协作产出。

## 既有文档登记

| 路径 | 说明 |
|---|---|
| [auto-update.md](auto-update.md) | GitHub 自动更新与 Ed25519 签名发布说明 |
| [browser-extension-store/](browser-extension-store/) | 浏览器扩展商店相关说明与素材 |
| [contributor-scoring.md](contributor-scoring.md) | 贡献者评分规则 |
| [extensions.md](extensions.md) | VS Code 扩展支持说明 |
| [features/](features/) | 功能文档目录（历史归档，旧 work-mode 文档已移除） |
| [git-idea-parity-goal.md](git-idea-parity-goal.md) | Git 功能对齐目标 |
| [macos-edit-commands.md](macos-edit-commands.md) | macOS 编辑命令说明 |
| [markdown-preview-goal.md](markdown-preview-goal.md) | Markdown 预览目标 |
| [mobile-link.md](mobile-link.md) | 手机配对与 Link 说明 |
| [port/](port/) | BaoCode v2.0.19 移植：总览 `overview.md`、决策与 `step-*.md` 实施记录、`FINAL.md` |
| [release.md](release.md) | 发布流程说明 |
| [ssh-remote-goal.md](ssh-remote-goal.md) | SSH 远程目标文档 |
| [ssh-remote.md](ssh-remote.md) | SSH 远程主机项目说明 |
| [stash.md](stash.md) | Stash 功能说明 |
| [upstream-import.md](upstream-import.md) | 上游导入记录 |
| [windows.md](windows.md) | Windows 平台说明 |
| [workbench-architecture.md](workbench-architecture.md) | 工作台（Workbench）架构说明 |

## 本次新增文档

| 路径 | 说明 |
|---|---|
| [PLAN.md](PLAN.md) | 批准版计划 v6（goal / architecture / plan / tasks / acceptance） |
| [SPEC.md](SPEC.md) | 批准版规格 v6（A–H 节与验收） |
| [README.md](README.md) | 本页，docs 子系统登记索引 |
| [architecture/README.md](architecture/README.md) | 架构文档总索引 |
| [architecture/ACCEPTANCE.md](architecture/ACCEPTANCE.md) | 验收报告（A1–A14） |
| [architecture/VALIDATION.md](architecture/VALIDATION.md) | 校验记录 |
| [architecture/index.html](architecture/index.html) | 离线交互式架构图 |
| [architecture/domains/](architecture/domains/) | 11 篇领域文档（D01–D11） |
| [architecture/data/](architecture/data/) | 12 个数据 JS（D01–D10、D11-flows、manifest） |
| [architecture/tools/verify.mjs](architecture/tools/verify.mjs) | 校验脚本 |
