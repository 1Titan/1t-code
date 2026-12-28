# 1t-code → BaoCode 移植侦察：差异、影响面与落地策略

> 只读侦察产物（bc-recon-diff）。来源：`D:\31702\1t-code`（main@0b8d260，工作区含 136 项未提交改动）与 `D:\31702\baocode`（main@0154dc4f，v2.0.19+52）。
> 数字均来自 `git ls-files` / `find` / `wc -l` / `du` 实测；路径大小写以磁盘为准。

## 0. 结论摘要

- 两者**不是同一物种**：1t-code 是零依赖纯 Dart CLI/TUI agent harness（自带引擎 + Flutter GUI 壳）；BaoCode 是 GPLv3 的 Flutter 原生桌面控制面（自带编辑器、终端、SSH/移动远程、浏览器扩展、Bun kernel 插件体系，1,120 个 lib 文件 + 12 个本地包 + 原生 runner）。
- 「彻底替换现有底层代码与界面」= 1t-code 根包 78 文件（18,467 行）与 `gui/` 106 文件（25,392 行）及其测试、CI、构建脚本**全部退役**，仓库承载 BaoCode 全量工程。
- **推荐形态 A**（仓库原地改造为 BaoCode 完整移植，保留 1t-code 旧历史为分支/tag），分步执行：先原样导入跑通，再改名，再删旧码。**前提：先提交 136 项未提交改动**（否则不可恢复）。
- 身份建议默认**沿用 BaoCode 身份**（包名/可执行名/数据目录/更新签名均沿用上游），仅在 README 标注移植关系；若用户要求改为 1t-code 品牌，属于额外 +3~5 人日且更新源与安装器签名不可复用，需用户确认。
- 工作量：最小 A 方案约 **4~6 人日**（含工具链与构建约 1~2 天等待）；全量改名 **+3~5 人日**；全量测试与 CI 绿 **+2~4 人日**。

## 1. 定位能力对照表

| 维度 | 1t-code | BaoCode |
| --- | --- | --- |
| 语言/框架 | 根包 Dart 3 纯标准库（sdk ^3.6.0）；`gui/` Flutter 3.50.4 / Dart ^3.14.4 | Flutter 桌面，Dart sdk ^3.13.4，pub workspace（12 个 path 包） |
| 依赖 | 根包 0 运行时依赖，dev 仅 `test ^1.25.0`；gui 仅 `material_ui ^1.14.0` + 本地 `one_t_code` | ~20 个 pub 包（bonsoir、crypto、csslib、flutter_math_fork、flutter_svg、html、intl、markdown、mermaid_core/flutter、path、pinenacl、qr、quill_native_bridge、super_sliver_list、xml、image）；dev：flutter_lints、vector_graphics_compiler、vm_service |
| 后端引擎 | 自研 `Engine`（事件日志驱动主循环，`Engine._emit → SessionStore → reduceEvent`），工具全内置 | 控制面：调用已装 Antigravity / Claude Code CLI 作为 kernel（stream-json / ACP）；未装时用内置 `packages/bao_agent`（Dart，兼容 `claude -p` stream-json）；kernels 为 Bun/TS 插件（sdk/acp/host/plugins: antigravity、codex），产物打入 `assets/kernel_host/` |
| 模型接入 | 直连：Anthropic / OpenAI Responses / OpenAI 兼容（DeepSeek、Qwen、Ollama…），思考挡位映射；API Key 存 `~/.1t-code/credentials.json` | 本地代理统一适配 Anthropic Messages、OpenAI Chat/Responses、Codex、Gemini；密钥存系统钥匙串；用量与精确计费（峰谷/阶梯） |
| UI | 全屏 ANSI TUI（`lib/src/tui`）、`--plain` REPL、`exec`、ACP；`gui/` 为 Windows 优先 Flutter 桌面（聊天/思考/工具卡/权限/模型/会话/Orchestrator/设置/引导，中英双语），约 25k 行 | Flutter GPU 原生绘制（360FPS，Skia + 自改 `flutter_windows.dll`）：Agent 模式 + IDE 模式（workbench、侧栏、标签、命令面板、Orchestrator、Goal、Stash、Bots、通知/托盘、多语言含 vi） |
| 终端 | 无 PTY；Bash 工具走子进程 | `bao_xterm`（xterm.js Dart 移植）+ `bao_pty`（forkpty）/`bao_conpty`（Windows ConPTY） |
| 编辑器 | 无编辑器（仅工具 Read/Write/Edit/PreciseEdit） | `bao_editor`（Monaco 移植：高亮、VS Code 主题/键位、LSP、补全、diff、checkpoint 逐文件撤销） |
| 远程 | 无（仅 ACP 供本机编辑器接入） | `bao_remote` SSH 远程主机（Linux/macOS/Windows、WSL 发行版）+ `bao_link`/`bao_iroh`（Rust native assets，QUIC E2E）连接 iOS/Android |
| 浏览器 | 无扩展；仅 WebFetch/WebSearch 工具 | `browser_extension/`（Chrome/Edge/Brave/Arc）+ `BrowserBridge` 原生桥：DOM/框架 State/WebSocket/断点/剖析 |
| 扩展 | MCP 服务器（`.1t-code/mcp.json`）、skills、commands、agents、hooks、output styles、plugins | 内核插件、MCP、Skills、子代理、规则、命令、hooks、VS Code 扩展宿主（exthost）、浏览器扩展商店 |
| 会话存储 | `~/.1t-code/session/<目录哈希>/<时间>/<id>.json` 单文件 JSON（meta/events/snapshots）；配置 `~/.1t-code/*.json` + 项目 `.1t-code/` | `AppPaths.dataDir`：`%APPDATA%\baocode`、`~/Library/Application Support/baocode`、`~/.config/baocode`；兼容复用 `~/.claude` 会话/设置布局；checkpoint 存自有数据目录 |
| 更新 | `manifest.json`（raw.githubusercontent.com/1Titan/1t-code）→ `1t-setup.exe` 自解压安装器，SHA-256 校验，`~/.local/bin` + PATH | `https://dl.baocode.dev/releases/latest.json`（Ed25519 验签，Cloudflare R2），6 小时轮询/后台/手动/关闭；Inno Setup 安装包（`BaoCode-<ver>-setup.exe`），CI `v*` tag 发布 |
| 测试规模 | 根 24 文件 277 测试；gui 72 文件 648 测试（约 925）；共 567 个受跟踪文件 | test 759 文件、约 7,246 个 test/testWidgets；e2e/exthost/ssh-e2e/wsl-e2e 等 tag 默认跳过；kernels `bun test`；共有 5,494 个受跟踪文件，.git 90M |
| 许可证 | LicenseRef-1Titan-1.0（自定义，非 copyleft，要求署名） | GPL-3.0-only（应用）；packages/bao_editor、bao_xterm、bao_pty 为 MIT |

## 2. 「彻底替换」意味着什么

### 2.1 现有资产清单（受跟踪 567 文件）

| 路径 | 内容 | 处置 |
| --- | --- | --- |
| `lib/`（78 .dart，18,467 行，含 18 个模块 README） | 根包引擎/工具/TUI/ACP/MCP/update 等 | **删除** |
| `lib/one_t_code.dart`、`pubspec.yaml`(name one_t_code)、`pubspec.lock`、`analysis_options.yaml` | 根包清单 | **替换**为 BaoCode workspace pubspec / analysis_options |
| `bin/1t.dart` | 唯一 CLI 入口 | **删除**（C 方案才保留薄壳，见 §3） |
| `test/`（24 文件 277 测试 + fixtures） | 根包测试 | **删除**（被 BaoCode 759 个测试替代） |
| `gui/`（pubspec `one_t_code_gui`，lib 106 文件 25,392 行、test 72 文件 648 测试、windows runner、design/docs/screenshots、tool） | 桌面 GUI | **删除**（含 `gui/build` 137M、`gui/windows/flutter` 249M 未跟踪产物可清） |
| `tool/`（bench/installer/package）、`scripts/`（install.ps1/sh） | 1t-code 构建发布脚本 | **删除**，换 BaoCode `tool/`（78 文件） |
| `docs/`（implementation-plan、BENCHMARKS、audit、tech-debt、architecture.html、adr） | 1t-code 文档 | **删除/归档**；仅保留 `docs/port/` 本文件与迁移记录 |
| `assets/icon/`（1t-icon*.svg/png/ico 6 文件） | 图标 | **替换**为 BaoCode 品牌资产（`assets/branding`、macos/win 图标） |
| `.agents/skills/`、`.claude/skills/`（15 + 103 文件，含 modern-2026、project-1t-code、sol-*） | agent 工程规则技能 | **删除或移入 `docs/port/legacy-skills/` 归档**；若保留会与 BaoCode 规则冲突 |
| `AGENTS.md`、`CLAUDE.md`、`Makefile`、`lefthook.yml`、`.editorconfig`、`.env.example`、`SECURITY.md`、`CHANGELOG.md`、`README.md`、`LICENSE` | 工程规则/发布配置/许可证 | **替换**：LICENSE→GPL-3.0（+ packages MIT 保留）、README→BaoCode 说明、Makefile/lefthook/AGENTS 重写或删除、`.env.example` 删除 |
| `.github/`（ci.yml + CODEOWNERS/模板/dependabot） | CI | **替换**为 BaoCode 10 个 workflow（checks/release/remote/mobile/plugins/bao_iroh/bash-exe/pr_gate/contributor_score/release-retry） |
| `manifest.json`、`build/`、`dist/`（未跟踪或构建产物） | 1t-code 更新清单与发布物 | **删除** |
| `docs/port/`（本文件）、迁移分支/tag | 迁移记录 | **保留** |

BaoCode 侧需整体迁入：根 `pubspec.yaml/lock`、`analysis_options.yaml`、`dart_test.yaml`、`l10n.yaml`、`lib/`（1,120 文件 22M）、`test/`（759 文件 14M）、`packages/`（12 个，34M）、`kernels/`（2.7M）、`assets/`（1,239 文件 5.6M）、`windows/`、`linux/`、`macos/`、`web/`、`browser_extension/`、`tool/`（78 文件）、`docs/`（26 文件）、`release-notes/`、`.github/`（19 文件）、`CONTRIBUTING.md`、`CONTRIBUTORS.md`、`contributors/`、多语 README、`LICENSE`、`CLAUDE.md`；`site/`、`site-redesign/`、`site-worker/`、`wrangler.jsonc` 可选择性迁入（仅官网，不影响构建，建议迁入以保持 upstream 一致）。

### 2.2 不可逆风险与 git 可恢复性

- **最大风险：当前工作区脏**——`git status` 显示 109 M、4 D、23 ??（gui v3 改版与新增文件）；HEAD 与 origin/main 同步于 0b8d260。**移植前必须先 `git add -A && git commit` 或 `git stash -u` 并建 tag**（建议 `legacy/pre-baocode`），否则这批改动会被覆盖丢失。
- 删除旧代码后可通过 tag/分支完整恢复，但一旦强推（force push）覆盖 origin/main 则远端不可恢复；所有替换操作在新分支 `port/baocode` 进行，合并前不触碰 main。
- 未跟踪产物（`gui/build` 137M、`gui/windows/flutter` 249M、`build` 16M、`dist` 24M）删除后不可恢复但不含源码，无需保留。
- BaoCode 侧 5,494 文件 90M 历史无法用平铺复制带入；如需保留 upstream 历史用 `git subtree add --prefix=... ` 或直接以 BaoCode 仓为新基（但 1t-code 28 个提交历史将丢失），推荐保持 1t-code 仓历史并做单次 import 提交 + 在 README 注明 upstream commit。
- 1t-code 的 1TOSL 许可证与 BaoCode GPLv3 **不兼容合并**：若旧代码全删，仓库整体切 GPL-3.0-only（+MIT 三包），只需保留 `LICENSE` 与版权；若保留任 1t-code 文件（如 bin 壳），该文件仍受 1TOSL 约束（保留 1Titan 署名；不强制 GPL，但派生组合作品须满足 GPLv3 整体分发）。**全量删除最干净**。
- AGENTS.md 的强制规则（零依赖、数据路径 `~/.1t-code`、提交签名 `Signed-off-by: 1Titan` + `Co-authored-by: boxiaolanya2008`、禁 Node 脚本、release 只发 `1t-setup.exe`）与 BaoCode 工程事实全面冲突，替换后须重写，不能沿用。

## 3. 三种落地形态比较

| 维度 | A 原地改造为 BaoCode 完整移植 | B 新建 `app/` 子目录放置 BaoCode | C 保留 `bin/1t.dart` 薄壳转调 |
| --- | --- | --- | --- |
| 符合「彻底替换底层与界面」 | 完全符合 | 部分（旧 TUI/gui 仍在根目录，像并存而非替换） | 名义替换，实际依赖自研引擎 → 需对接 `bao_agent` |
| 构建/依赖 | 根秒变 Flutter 应用，`flutter pub get` 一体化 | 根包 pubspec 与 `app/` 双层，`flutter` 需 `cd app`，CI/Makefile 双轨 | 同 B，加 CLI 入口 |
| 用户入口 | BaoCode 桌面应用（同 upstream） | 同 A 但需进子目录 | 保留 `1t` 命令 = 调用 bao_agent（非 GUI），工作量约 3~5 人日新开发，非移植 |
| 1t-code 入口/图标/名称 | 需用户决定是否改 BaoCode 身份 | 同 A | 可同时保留 1t 命令 |
| git 历史 | 单仓连续历史，旧码可由 tag 恢复 | 历史更杂，根/子目录混合 | 同 B |
| 许可证冲突 | 旧 1TOSL 文件全删后仅 GPLv3/MIT，无混合 | 根 1TOSL 与 app GPLv3 并存（两套工程隔离尚可） | 混合许可，bin 壳需保持 1TOSL 署名 |
| CI/发布 | 一次性替换为 BaoCode workflows | 两套 CI 并存或禁用根 CI | 两套 |
| 工作量 | 最小（4~6 人日） | 中（+1 人日清理双轨） | 大（+3~5 人日开发 + 维护） |
| 风险 | 替换激进，但分支+tag 可回滚 | 旧码残留易造成维护困惑与规则冲突 | CLI 与 GUI 数据目录/会话不共享，体验割裂 |

**推荐 A**。理由：用户原话是「彻底替换现有底层代码与界面」；A 交付就是 BaoCode 本身，BaoCode 的 `bao_agent` 是 Dart 库而非独立 CLI，C 的「转调」实质是新写一个 CLI 前端，超出移植范围且两套数据目录（`~/.1t-code` vs `%APPDATA%\baocode`）无法互通。A 以分支 + tag 保证可回滚，风险可控。

## 4. 身份与路径决策清单

| 项 | BaoCode 上游现状 | 默认建议 | 需用户确认 |
| --- | --- | --- | --- |
| Dart/Flutter 包名 | `baocode`（workspace 根）+ 12 个 `bao_*` | 沿用 `baocode`（改包名需改 workspace 全部 `resolution: workspace` 与数百处 import） | 若用户要求包名 `one_t_code` 则确认 |
| 应用显示名 | `BaoCode`（窗口标题 `name — BaoCode`、Runner.rc ProductName、安装器 AppName） | 沿用 BaoCode | ✔ 是否改叫「1t-code」 |
| Windows 可执行文件 | `baocode.exe`（CMake `BINARY_NAME baocode`；单实例互斥量 `Local\BaoCode.SingleInstance`） | 沿用 `baocode.exe` | ✔ 若改 `1t.exe` 需改 CMake/Runner.rc/iss/上下文菜单/互斥量/注册表键 `Software\Classes\Directory\shell\BaoCode` |
| 应用 ID / 通道 | `dev.baocode.desktop.*`、`dev.baocode.browser`、`baocode/window`、`baocode/drop`、`baocode/login_window`、崩溃/通知标识 | 沿用 | ✔ |
| 数据目录 | `%APPDATA%\baocode`、`~/Library/Application Support/baocode`、`~/.config/baocode`（`baocode_remote` AppPaths） | 沿用（与 1t-code 的 `~/.1t-code` 无关，1t-code 的 TUI 数据不迁移，可留作旧版备份） | ✔ 若改 `~/.1t-code` 需改 AppPaths 及调用方 |
| 更新源 | `dl.baocode.dev/releases/latest.json`，Ed25519 公钥内置于 `lib/update/update_signature.dart`，下载域名白名单 `baocode.dev` | **默认关闭自动更新或仅用于原版签名包**；自有构建需自建 manifest+换公钥（改 `update_manifest.dart`/`update_signature.dart`、`downloadPage`） | ✔ 更新策略（自建源 / 沿用上游签名 / 关闭） |
| 图标/品牌 | `assets/branding/`、macos `Assets.xcassets`、windows runner resources、`tool/make_brand_assets.py` | 沿用 BaoCode 图标 | ✔ 是否换 1t-code 图标 |
| README/仓库名 | `baocode-dev/baocode` | 1t-code 仓库内 README 说明「基于 BaoCode 移植」并保留 upstream 链接；commit 沿用 `type(scope): summary`；是否保留 AGENTS.md 提交签名由用户定 | ✔ 提交签名规则（1Titan 署名 vs upstream 风格） |

## 5. 迁移执行阶段

> 每阶段独立提交到 `port/baocode` 分支；`git tag legacy/pre-baocode` 作为回滚锚点。

| 阶段 | 动作 | 验收命令 | 回滚 |
| --- | --- | --- | --- |
| S0 保护现场 | `git add -A && git commit -m "chore: snapshot gui v3 before port"`；`git tag legacy/pre-baocode`；`git switch -c port/baocode` | `git status --short` 为空；`git tag -l 'legacy/*'` 含锚点 | 无需回滚；直接 checkout main |
| S1 原样导入 | 将 BaoCode 全量文件（不含 baocode `.git`）复制到 1t-code 根（先放 `baocode-upstream/` 再 `git mv` 到位，保留 1t-code 旧文件待 S4 删）；安装工具链：Flutter 3.50.4、Dart≥3.13.4、rustup、Bun、Inno Setup 6.7.3、Python；`flutter pub get`；`dart run tool/bundle_kernel_host.dart --check` | `flutter pub get` 成功；`flutter analyze --fatal-infos` 0 issue；`flutter test test/update test/settings`（抽样）通过；`dart run tool/build_windows.dart --skip-build` 可出包 | `git reset --hard legacy/pre-baocode` |
| S2 改名与路径（仅当用户要求改品牌） | 全局替换包名/可执行名/通道/数据目录/图标；改 `windows/runner/main.cpp`、`Runner.rc`、`windows/CMakeLists.txt`、`tool/baocode.iss`、`lib/platform/context_menu*`、`lib/window/app_windows.dart`、`lib/browser/browser_bridge.dart`、`lib/update/*`、l10n About 文案、macos/linux runner | `flutter analyze`；`flutter build windows --release`；运行产物检查窗口标题、数据目录、通道名 | 回到 S1 提交 |
| S3 入口/图标/文档 | 按用户决定处理 `bin/1t.dart`（默认随旧码删除）与 README/AGENTS.md/许可证；保留 `docs/port/` 与 BaoCode `LICENSE`；更新 `.gitignore`（移除 1t 专属项，并入 BaoCode 规则） | `git grep -n "one_t_code\|~/.1t-code\|1t-code"` 仅剩 docs/port 与迁移说明；`flutter pub get && flutter analyze` | 回到 S1/S2 提交 |
| S4 删除旧代码 | `git rm -r lib/ bin/ test/ tool/ scripts/ gui/ assets/icon/ docs/* .github/workflows/ci.yml Makefile lefthook.yml .env.example .agents .claude manifest.json`；将 BaoCode 文件就位（`lib/`、`test/`、`packages/`、`kernels/`、`assets/`、`windows/` 等来自 S1 暂存目录）；替换 `.github/workflows/`、`README.md`、`LICENSE`、`AGENTS.md` | `flutter pub get`；`flutter analyze`；`git status` 无未跟踪残留；`git ls-files \| wc -l` ≈ 5,500 | `git reset --hard <S3 提交>` |
| S5 测试与截图验收 | `flutter test`（按改动抽测，全量 7,246 用例需 CI 长时运行）；`dart run tool/build_windows.dart` 生成 `BaoCode-2.0.19-setup.exe`（或改名后产物）；干净用户环境安装、启动、截图；`flutter test -t lsp-smoke` 可选 | 安装器存在且体积合理（~26MB 级）；应用启动无崩溃、能打开欢迎页/对话/设置；`git log --oneline` 清晰；CI（如接管）checks.yml 通过 | 回滚到 `legacy/pre-baocode` 并 `git push origin legacy/pre-baocode` 保留旧版 |

## 6. 预计工作量与难点 Top10

**工作量（人日）**：S0 0.2；S1 导入+工具链+首次构建 1.5~2.5（含 Rust 首次编译数分钟、pub 下载、Inno 安装）；S2 改名（若需要）3~5；S3 0.5~1；S4 0.5；S5 构建+安装+冒烟+截图 1~2；CI 全量测试调通另计 2~4。**合计：沿用身份 4~6 人日；全量改名 8~11 人日；CI 全绿 +2~4 人日**。

**难点 Top10**：
1. **Rust/native assets**：`packages/bao_iroh` 通过 `hook/build.dart` + `native_toolchain_rust` 构建 iroh 库，需 rustup；首次构建数分钟，交叉架构受限（x64/arm64 各自本机构建）。
2. **Bun kernel host**：`kernels/` 为 Bun TS workspace，产物预打包进 `assets/kernel_host/`（runner.js/sdk.js/acp.js/bundled.tar.gz/VERSION）；CI `tool/bundle_kernel_host.dart --check` 要求 Bun；改 kernel 需重打包。
3. **Inno Setup 与安装器脚本**：`tool/baocode.iss`、`tool/build_windows.dart` 需要 Inno Setup 6.7.3（CI 校验 SHA-256）；安装包含 engine/plugin DLL、`remote/`、上下文菜单、PATH 注册，需真实安装验证。
4. **Windows runner 与原生插件合并**：自定义 `windows/runner`（单实例互斥量、自绘标题栏、拖放、剪贴板图片、崩溃上报、hang watchdog）、`BrowserBridge`、`bao_screen`（DXGI/MediaFoundation/VDD）、`bao_wer`、以及 `tool/engine` 自改 `flutter_windows.dll`（Skia + `windows_text.patch`，x64 专用）；与 1t-code 极简 runner 差异极大，需整体替换而非合并。
5. **依赖下载与 workspace 解析**：根 `pubspec.yaml` 为 workspace，12 个包 `resolution: workspace`，依赖 ~20 个 pub 包 + lock 锁版本；离线环境或镜像不可用会卡住 `flutter pub get`；与 1t-code 根包零依赖规则彻底冲突（须废弃该规则）。
6. **测试规模与同步**：BaoCode 759 测试文件 ~7,246 用例，约 925 个旧测试将删除；全量 `flutter test` 很慢，需按模块抽测 + CI 覆盖；e2e/exthost/ssh-e2e/wsl-e2e 默认 skip，真实环境验证有限。
7. **包 import 名称**：若改包名 `baocode` 或 `bao_*`，需同步 1,120 个 lib 文件、12 个 package pubspec、`resolution: workspace`、`package:bao_xxx/...` 导入与 `l10n` 生成，回归面极大；默认不改可规避。
8. **资产路径与生成脚本**：`assets/` 1,239 文件在 pubspec 逐目录声明；部分由 `tool/generate_*.mjs`/`make_brand_assets.py` 生成，迁移后需保持相对路径与 pubspec 资产列表一致，否则运行期缺图。
9. **身份/路径/更新联动**：exe 名、窗口类/互斥量、通道名 `baocode/*`、注册表上下文菜单、数据目录 `AppPaths`、Ed25519 更新公钥与域名白名单、l10n About、官网链接耦合；改名是牵一发动全身，更新源无法使用上游签名。
10. **CI/发布/许可证切换**：删除 1t-code `ci.yml` 与 Makefile/lefthook/AGENTS.md 规则；接入 BaoCode 10 个 workflow（含 release 依赖 macOS/Ubuntu 容器、Cloudflare R2、pr_gate），本地仅能跑 checks 子集；GPLv3 与 1TOSL 不可混用需彻底删旧码并保留各包 MIT LICENSE/版权声明。
