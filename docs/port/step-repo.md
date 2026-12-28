# step-repo：仓库清理与文档（t1-repo-clean）

日期：2026-12-28 · 分支 `port/baocode` · 仅改文档/非运行时文件，未改源码。

## 1. 删除目录与文件

| 删除项 | 理由 |
| --- | --- |
| `site-redesign/` | 上游官网改版稿，无任何构建/测试引用 |
| `site-worker/` | 上游 Cloudflare Worker（/dl/* 下载路由），仅被 `wrangler.jsonc` 与 showcase 注释引用 |
| `contributors/` | 上游贡献者评分台账，仅被 `contributor_score.yml` 引用 |
| `wrangler.jsonc` | 上游官网 Cloudflare 部署配置（引用 `site/`、`site-worker/`） |
| `.github/scripts/`（`pr_gate.js`、`pr_gate.test.js`） | 仅服务上游 PR gate workflow（已删） |
| `README_CN.md`、`README_ES.md`、`README_FR.md`、`README_JA.md` | 上游多语 README，已由根 `README.md` 取代 |
| `site/`（保留，13MB） | **有引用**：`tool/build_changelog.dart` 读写 `site/changelog.html`，`tool/make_download_qr.dart` 与 `test/tool/download_qr_test.dart` 读 `site/download.html`、`site/qr/*`，`test/tool/build_changelog_test.dart` 断言 `site/` 与 `release-notes/` 一致；删除会使 `test/tool/` 失败，故按任务约定保留，待后续决定是否移除对应 tool/test |
| `release-notes/`（保留，472KB） | **有引用**：`tool/draft_release_notes.dart`、`tool/build_changelog.dart` 与 `test/tool/build_changelog_test.dart` 依赖 |

未删除：`docs/`（含 `docs/port/`）、`browser_extension/`、`kernels/`、`tool/`、`test/`、
`assets/`、`packages/`、`CLAUDE.md`、`CONTRIBUTING.md`、`CONTRIBUTORS.md`（保留上游贡献者署名）、`LICENSE`（GPL-3.0 原文不动）。

## 2. 文档变更

- **README.md**（重写，中文为主 + 英文摘要）：1t-code 桌面版定位——基于 BaoCode v2.0.19（GPL-3.0-only）移植界面与底座并深度改造，自有 `one_t_engine` 后端 + 兼容 Claude Code/Antigravity/Codex 内核；功能列表、安装构建（Flutter 3.50.4、PATH 含 `/d/.cargo/bin`、`flutter pub get`、`flutter build windows --release`、产物 `build/windows/x64/runner/Release/1t-code.exe`）、测试抽样、数据目录 `~/.1t-code`、许可与致谢（上游链接与 1Titan 仓库）。
- **NOTICE**（新增）：声明衍生自 BaoCode v2.0.19（GPL-3.0-only）；列出 5 个 MIT 本地包（`bao_editor`、`bao_xterm`、`bao_pty`、`bao_conpty`、`bao_iroh`，各留原 LICENSE 与上游声明文件）；其余 workspace 包与第三方 pub 依赖许可证分类（MIT / Apache-2.0 / BSD-3-Clause，已核对 pub 缓存 LICENSE）。
- **AGENTS.md**（新增）：项目定位、目录地图、构建命令、数据目录、GPL-3.0 合规与版权保留、直接用 Edit/Write 改代码、移植记录位置。
- **CHANGELOG.md**（新增，上游无此文件）：顶部 `## 1t-code port` 条目，引用 `docs/port/step-*.md` 与 `overview.md`。
- **CLAUDE.md**：上游原样保留（中文回复、只跑相关测试）。
- **.gitignore**：已有 `build/`、`.dart_tool/`、`.flutter-plugins-dependencies`、`.pub-cache/`；补充通用 `node_modules/`，移除已不适用的 `.wrangler/` 项，保留 `.env` / `.env.*`。

## 3. GitHub workflows 处置

删除（上游发布/站点/社区类）：
- `release.yml`、`release-retry.yml` —— 构建并发布安装包到 `dl.baocode.dev`（上游更新源/签名密钥不可复用）
- `remote.yml` —— 构建远端 server 并发布到 `dl.baocode.dev`
- `bash-exe.yml` —— 构建外部 `baocode-dev/bash-exe` 并发布到 `dl.baocode.dev`
- `extension.yml`、`mobile.yml`、`plugins.yml` —— 浏览器扩展/手机 App/官方插件发布（云商店、TestFlight、R2）
- `contributor_score.yml` —— 上游贡献者评分台账（依赖已删 `contributors/`）
- `pr_gate.yml` —— 上游 PR 准入机器人（依赖已删 `.github/scripts/`）

保留：
- `checks.yml` —— lint（`flutter analyze --fatal-infos`）、Bun kernel 测试、`flutter test` 分片；其中 `paths-ignore` 仍含已删的 `contributors/**`、`site-worker/**` 与保留的 `site/**`、`release-notes/**`（无副作用，未改）。
- `bao_iroh.yml` —— 为 `bao_iroh` 预编译 Rust 缓存，`checks.yml` 的 `bao-iroh-prebuilt` action 依赖它。

## 4. 遗留

- `site/`、`release-notes/` 暂留（见上表）；若最终删除，需同步删 `tool/build_changelog.dart`、`tool/draft_release_notes.dart`、`tool/make_download_qr.dart`、`tool/showcase/` 相关发布逻辑及 `test/tool/` 两个测试。
- `CONTRIBUTING.md` 仍指向已删除的 `contributors/` 评分流程与 `CONTRIBUTORS.md`，属上游贡献指南，未改写。
- `tool/score_contributors.mjs`、`docs/contributor-scoring.md` 等上游社区工具/文档暂留。
- 可执行名与数据目录最终值分别以 `docs/port/step-build-identity.md`、`docs/port/step-datadir.md` 为准（本文件写作时 `AppPaths` 已改为 `~/.1t-code`，Windows 构建改名进行中）。
