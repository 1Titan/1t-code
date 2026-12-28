# 1t-code ← BaoCode v2.0.19 移植：提交前汇总（t2-commit-prep）

日期：2026-12-29 · 分支 `port/baocode` · 旧 1t-code 快照 `49b6cbe` / tag `legacy/pre-baocode`。本文件只读汇总，**未执行任何 git add/commit**。

## 1. 工作树统计（报告生成时快照）

- `git status --short | cut -c1-2 | sort | uniq -c`：**610 D / 10 M / 243 ??**（共 863 项，含本文件 FINAL.md）。
  - D：旧 1t-code 工程退役（`gui/` 315、`.claude/` 103、`lib/` 96、`test/` 28、`docs/` 24、`.agents/` 15、`tool/` 8、`assets/` 6、`.github/` 6、`scripts/` 2）。
  - M（10）：`.github/pull_request_template.md`、`.gitignore`、`AGENTS.md`、`CHANGELOG.md`、`CLAUDE.md`、`LICENSE`、`README.md`、`analysis_options.yaml`、`pubspec.lock`、`pubspec.yaml`。
  - ??：迁入的 BaoCode 工程（`lib/` 38、`test/` 79、`tool/` 46、`docs/` 40、`assets/` 13 等目录项）及 `docs/port/`、`packages/`、`windows/`、`macos/`、`linux/`、`web/`、`kernels/`、`browser_extension/`、`l10n.yaml`、`NOTICE` 等。
- `git diff --stat` 末行：**620 files changed, 1665 insertions(+), 103184 deletions(-)**。
- 磁盘文件（排除 `.git`/`build`/`.dart_tool`/`windows/flutter`）：**5608** 个；已跟踪文件 **629** 个。
- 构建产物 `build/`、`docs/port/shots*/`、`scripts/port-shots/` 未被忽略前注意：`build/` 已在 `.gitignore`；`docs/port/**` 与 `scripts/port-shots/**` 将进入提交（若不想提交截图/脚本需先移出）。

## 2. 各步骤文档结论摘要（docs/port/step-*.md）

| 文档 | 结论 |
| --- | --- |
| step-repo.md | 删除 site-redesign/site-worker/contributors/wrangler/多语 README；workflow 只留 `checks.yml`、`bao_iroh.yml`；重写 README/AGENTS/CHANGELOG、新增 NOTICE；`site/` 与 `release-notes/` 因被 `tool/build_changelog.dart` 及 `test/tool/` 引用而保留。 |
| step-build-identity.md | Windows `BINARY_NAME=1t-code`（`1t-code.exe`）、Linux `dev.onet.onet_code`、macOS `1t-code.app`/`dev.onet.onet-code`；图标换回 legacy 1t 图标；保留通道名/`baocode-browser-host`/`--baocode-*`/`baocode://`/注册表键等协议耦合名。 |
| step-datadir.md | 数据目录统一 `~/.1t-code`（Win `%USERPROFILE%\.1t-code`），指针 `config-dir.json`，环境变量 `ONE_T_DATA_DIR`（`BAOCODE_DATA_DIR` 兼容回退）；远程 server 根 `~/.1t-code-server`；Stash `~/1t-code/Stash`；不自动迁移旧 BaoCode 数据。 |
| step-l10n.md / step-l10n-verify.md | 可见文案批量 `BaoCode`→`1t-code`（en 109 / zh 105 / vi 111 key；`BảoCode` 清零）；生成物与 arb 1:1；残留仅 key 名 `menuAboutBaoCode`、`baocode.dev` URL 28 处、`baocode-relay` 名。 |
| step-services.md | 遥测彻底禁用（`platformTelemetry()==null`、defaultUrl 空）；浏览器扩展商店/Codex feed/featured upstreams/forge 设备流/插件注册表默认禁用；外链改 `github.com/1Titan/1t-code`；署名改 `1t-code <noreply@1t-code.dev>`。 |
| step-urls2.md | 诊断上传、更新清单 URL 与 Ed25519 公钥、手机下载站/push、渠道激活、VDDBashExe 下载、`bao_link` 默认 relay 全部置空/可配置，未配置不联网；崩溃报告匹配兼容 `1t-code`；`claude_sessions` 双品牌标记兼容；上述目录 grep `baocode.dev` 0 命中。 |
| step-engine.md | 旧 1t-code 引擎恢复为本地包 `packages/one_t_engine`（53 文件 ~11,200 行，零第三方依赖）；包内 `dart analyze` 无问题，`dart test` **96 passed / 0 failed**。 |
| step-kernel-adapter.md | 新增 `OneTEngineKernel`（id `one_t_engine`，显示名 `1t-code`）+ `OneTEngineCatalog`（会话目录 `~/.1t-code/session`），注册于 `KernelRegistry`（追加在 Claude Code 之后，默认内核不变）；`flutter analyze lib/kernel` 0 error/warning（8 info，含 1 条新文件同款弃用提示）。 |
| step-app-brand / settings-brand / chat-brand / ide-brand / models / net-ua / window-brand / misc-brand / web-brand / tool.md | 用户可见品牌/UA/clientInfo/外链/默认值改为 1t-code；各文件保留项与待同步点见各文档（含 `lib/remote/*` 文案、`mobile_page` 空下载站 UI、`windows/BrowserBridge/dev.baocode.browser.json` description 等残留）。 |
| step-analyze.md | 5 轮 `flutter analyze`，修复并行改动引入的 1 error（`channel_setup.dart:326` const 求值）与 4 warning；终轮 **0 error / 0 warning**，仅 669 条上游 `deprecated_member_use` info。 |
| step-build.md | `flutter build windows --release` 首次因旧 `build/windows` CMakeCache 残留失败（11s），清理后成功（289s）；产物 `build/windows/x64/runner/Release/1t-code.exe`（452KB），目录 92M；`ONE_T_DATA_DIR` 隔离冒烟 15s 存活/Responding，窗口标题 `1t-code`、1024×760，截图 `docs/port/shots/build-launch.png`；隔离目录新建 17 文件，真实 `~/.1t-code` 无变化。 |
| step-shots.md | 新增 `scripts/port-shots/capture.ps1`（PS5.1/7，`ONE_T_DATA_DIR` 隔离，PrintWindow 截图 + SendInput 交互）；`docs/port/shots-app/` 5 张 1536×1140 截图（启动/模式切换/模式菜单/命令面板/设置页）；首屏/设置页品牌均为 1t-code，署名 `1t-code <noreply@1t-code.dev>`；未验证 Ctrl+, 直接快捷键、Ctrl+.、真实发送消息。 |
| step-sweep.md | 上游 URL 152→83 行（l10n 66 行 + 测试夹具/构建脚本/注释 17 行）；可见 `BaoCode` 残留 124 行，剔除标识符/注释/legacy marker 后约 70 行建议改（browser/remote/loopback/stash/forge/update/bash_exe/link/channel/diagnostics/l10n URL/kernels 等）；身份一致性全部通过。 |
| step-tests-packages.md | 改 11 文件；`bao_websearch` 7 通过、`bao_markdown` 2 通过、`bao_screen` 15 通过、`bao_link/pairing_test` 10 通过、`bao_agent/agent_cli_test` 通过；`bao_agent/utils_test` 3 条上游既有 Windows 路径失败。 |
| step-tests-chat.md | 改 4 文件；`test/tips + test/l10n` **30/30 通过**；3 个改动 chat 测试 **21/21 通过**；`test/theme` 133 通过 3 失败（2 例 Windows tearDown 文件占用、1 例 `bao_onig.dll` 并行锁，非断言）。 |
| step-tests-misc.md | 改 25 文件（数据目录/远程 server/上游服务禁用断言 + 崩溃报告/标记会话新用例）；`flutter analyze` 改动文件 0 error/warning；`flutter test` 因并发 `bao_onig.dll` 锁未跑成。 |
| step-tests-ide.md | 改 8 文件（workspace/ide 断言同步）；"运行结果"章节仍为**待贴**（作者尚在收尾）。 |
| step-tests-run.md | **缺失**（t2-samples-tests 报告生成时仍未落盘）。 |
| step-tests-kernel.md | **缺失**（t2-tests-kernel 报告生成时仍未落盘）。 |

## 3. 最终验证证据汇总

- 静态分析：`flutter analyze` 0 error / 0 warning，669 条仅上游既有弃用 info（step-analyze.md、step-build.md）。
- 构建：Windows Release 成功，退出码 0 / 289s，`1t-code.exe`（452KB），产物目录 92M（step-build.md）。
- 启动与截图：隔离数据目录启动存活 15s、标题 `1t-code`（step-build.md）；`capture.ps1` 5 张交互截图全部渲染正常（step-shots.md）。
- 测试（分散抽样，非全量）：one_t_engine 96/96；tips+l10n 30/30；chat 3 文件 21/21；bao_websearch 7/7、bao_markdown 2/2、bao_screen 15/15、bao_link 10/10；theme 133 过 3 失败（环境锁/占用）；`bao_remote` `dart test` 52 过 / 3 跳过（step-datadir.md）。`step-tests-run.md` 未生成，整体抽样测试结论**缺失**。
- 全量 `flutter test`（BaoCode 约 7,246 用例）**未运行**；`kernels` Bun 测试、e2e/exthost/ssh-e2e/wsl-e2e 未运行。

## 4. 建议提交拆分方案（仅供协调者确认后执行）

1. **commit 1 — 迁入 BaoCode v2.0.19 基线**：所有旧的 1t-code 工程文件删除（610 D）+ BaoCode 源码/资源/测试/packages/kernels/windows/macos/linux/web/tool 的未跟踪新增 + pubspec/analysis_options/lock 等替换；`git add -A` 后以 `--allow-empty` 或单次大提交落地，并打 tag `port/baocode-base`。
2. **commit 2 — 1t-code 品牌/构建身份/数据目录/l10n**：`windows/linux/macos` runner、`assets/branding`、`lib/l10n`+生成文件、`lib/**` 各品牌/UA/文案改动、`tool/**`、`web/**`、`scripts/port-shots/**`。
3. **commit 3 — 去除上游服务与端点**：telemetry/browser store/codex feed/featured upstreams/forge/update/diagnostics/link/channel/bash_exe/bao_link relays 的禁用与可配置化（step-services.md、step-urls2.md）。
4. **commit 4 — one_t_engine 引擎与内核适配**：`packages/one_t_engine/**`、`pubspec.yaml` 依赖、`lib/kernel/kernels/one_t_engine*.dart`、`lib/kernel/one_t_engine_kernel.dart`、`kernel_registry.dart`。
5. **commit 5 — 测试同步与文档**：`test/**` 断言更新、`packages/**/test`、`README.md`/`NOTICE`/`AGENTS.md`/`CHANGELOG.md`/`.gitignore`/workflow 精简、`docs/port/**`（含各 step 报告、截图与 FINAL.md）。

> 注意：commit 2–5 的文件彼此重叠（同一文件常同时含品牌+服务改动），严格按路径拆分需 `git add -p`；若嫌复杂，可简化为 commit 1（基线）+ commit 2（全部改造+测试+文档）两次提交，或直接一次提交基线+改造。执行前建议先 `git add -A` 后用 `git status` 复核，并确认 `build/`、`.dart_tool/` 未被纳入。

## 5. 未解决项与风险登记

- **许可**：GPL-3.0-only 保留，Runner.rc / AppInfo.xcconfig / NOTICE / README 保留 BaoCode 版权与上游来源；5 个 MIT 包（bao_editor/bao_xterm/bao_pty/bao_conpty/bao_iroh）原 LICENSE 保留；`LICENSE` 未被改写。
- **内核 adapter 能力边界**（step-kernel-adapter.md）：仅支持当前 provider 内切换模型（不跨 provider）；无 FileEdited/revert/rewind/fork/session rename；无 MCP 管理 UI；后台 shell 任务与 todos 不映射；无 usage limits；引擎通知/审批原因多为中文；`Settings.load` 额外读取 `~/.1t-code` 与 `ONE_T_*` 环境变量；默认内核仍为 Claude Code（需改顺序才默认 one_t_engine）。
- **外部服务已禁用/需自建**：更新（manifest URL 与 Ed25519 公钥为空，需 `ONE_T_UPDATE_URL`/自建更新源与签名）、遥测（完全禁用）、诊断自动上传（禁用，仅本地打包）、渠道激活（`ONE_T_CHANNELS_URL` 未配置显示「在线服务未配置」）、手机推送/下载站（空）、relay（默认空，需自建）、VDD 自动下载（仅 GitHub 官方链接）、BashExe 自动下载（`ONE_T_BASH_EXE_URL` 未配置禁用）、远程 server 下载源（`lib/remote/remote_binaries.dart`/`servers.json` 待改为自建或 GitHub Releases）、插件注册表/浏览器扩展商店（默认空）、Codex 版本源/featured upstreams/forge 设备流默认禁用。
- **待后续品牌清理**（step-sweep.md §1–2）：`lib/browser/**` 工具描述与 `'BaoCode'` 记录对、`lib/remote/**` 与 `packages/bao_remote` 错误文案、`codex/loopback_login_io.dart`、`shell_command_io.dart:303` 安装目录、`lib/stash/**`、`lib/forge/**`、`lib/update/installer_io.dart`+`update_io.dart` 文案、`lib/bash_exe/bao_bash_view.dart` 标签、`lib/link/**` 与 `lib/channel/**` UA/兜底、l10n 中 28 处 `baocode.dev` 用户文案、`windows/BrowserBridge/dev.baocode.browser.json` description、`kernels/plugins/antigravity` clientInfo title；待确认项：Windows 注册表 `shell\BaoCode`/`Software\BaoCode`、`site/**` 上游快照是否删除、`CONTRIBUTING.md` 重写、安装器文件名 `tool/baocode.iss`、`pubspec.yaml` description/版本号、`lib/remote/remote_mcp_server.dart` 等注释端点。
- **测试覆盖缺口**：全量 `flutter test`、`kernels` Bun 测试、e2e/ssh/wsl 未运行；`step-tests-run.md` 缺失；`step-tests-misc.md`/`step-tests-ide.md`/`step-urls2.md` 的 `flutter test` 因 `build/native_assets/windows/bao_onig.dll` 并发锁未跑成，需在无并发构建时复跑；`test/theme` 3 例环境性失败需复跑确认；`test/ide/terminal` 的 `TERM_PROGRAM=baocode` 与 `bao_remote` 常量未改。
- **构建/运行环境**：需 PATH 含 Flutter 3.50.4 与 `/d/.cargo/bin`（native assets 需 Rust/rustup）；并行运行多实例时单实例互斥量 `Local\1t-code.SingleInstance` 会使新副本立即退出（冒烟中 5 次启动 2 次瞬退，未证实）；Linux/macOS 构建与安装包未验证；辅助二进制 `baocode-browser-host.exe`/`baocode_wer.dll`/`baocode-vdd-helper.exe`/`dev.baocode.browser.json` 保留旧名，`baocode_wer.dll` 与崩溃报告路径已兼容；主题名仍显示 `Bao Dark`；`site/`、`release-notes/` 留下游快照且与 `tool/build_changelog.dart`/`test/tool` 字节断言绑定。
- **git 风险**：工作树 863 项未提交改动全部未落盘，任何清理/checkout 前必须先提交；`docs/port/shots*/` 与 `scripts/port-shots/` 是否纳入仓库请协调者确认（否则加入 `.gitignore` 或移出）。
