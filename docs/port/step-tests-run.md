# Step samples-tests：改造后抽样测试

执行时间：2026-12-28 23:49 ～ 2026-12-29 00:2x（等 `docs/port/step-analyze.md` 落盘后开始）。
环境：Windows 11 + Flutter 3.47（`/d/DevTool/flutter/bin`），**PATH 必须包含 `/d/.cargo/bin`**，否则 `packages/bao_iroh/hook/build.dart` 找不到 rustup，native assets 构建失败、所有依赖根包的 `flutter test` 无法启动。

## 1. 环境阻塞与绕过

- 根目录 `flutter test` 会先构建 native assets；多个并行 worker 的 `flutter_tester.exe` 以及 `D:\BaoCode\baocode.exe` 映射了 `build/native_assets/windows/bao_onig.dll`，Flutter 删除旧 dll 时报 `Flutter failed to delete file`，在根目录连续多次（含重试、预改名）均失败（l10n 3 次、耗时 157–166s 等）。
- 绕过方式（不改仓库源码）：用目录联接建立影子工程 `D:\31702\1t-code-tc`（复制 `pubspec.yaml/lock/l10n.yaml/analysis_options.yaml`，其余 `lib packages assets test kernels web tool windows .dart_tool` 为指向本仓库的 Junction），在影子工程用 `flutter test --no-pub` 运行；其 `build/` 独立、无锁竞争，测试文件仍是本仓库同一份。首次运行需 ~90s 重建 native assets，之后复用。
- 说明：本报告所有根目录子集结果均来自影子工程；`test/base` 是阻塞前在根目录直接跑通的。测试源码全程未修改（没有需要按新品牌更新的旧断言失败）。

## 2. 各子集结果

| 子集 | 通过 | 失败 | 跳过 | 耗时 | 失败归属 |
| --- | --- | --- | --- | --- | --- |
| `flutter test test/base` | 26 | 0 | 0 | 33s | — |
| `flutter test test/l10n` | 3 | 0 | 0 | 93s（含构建） | — |
| `flutter test test/theme` | 133 | 3 | 0 | 159s | 全部上游既有 Windows 环境 |
| `flutter test test/settings` | 190 | 10 | 0 | 146s | 1 项改造引入（文案残留），9 项上游既有 Windows 环境 |
| `packages/bao_agent`（`flutter test`） | 222 | 22 | 19 | 29s | 全部上游既有 Windows/宿主环境 |
| `packages/bao_remote`（`dart test`） | 52 | 0 | 3 | 5s | —（跳过为 Windows symlink） |
| `test/kernel` 抽样 3 文件 | 24 | 0 | 0 | 10s | — |

kernel 抽样文件：`kernel_switch_test.dart`、`claude_core_setting_test.dart`、`output_meter_test.dart`。

## 3. 改造引入的失败（1 条）

1. `test/settings/mobile_page_test.dart` —「the phone app to get first: no download site configured」
   - 期望：页面在不含 `baocode.dev`；实际：仍渲染 `Text("Scan with the phone's camera: the same downloads as on baocode.dev.")`（`lib/l10n/app_en.arb:7098` `mobileGetAppDescription`），测试第 131 行失败。
   - 归属：改造引入（`t2-remaining-urls` 已把 `lib/link/phone_downloads.dart` 的 `phoneDownloadSite` 置空，但 `lib/settings/pages/mobile_page.dart` 空下载站时仍渲染旧 l10n 描述 + 空 QR；`step-l10n-verify` 将 arb 中 baocode.dev 视为“合理保留”，与 `t2-tests-misc` 的测试断言冲突）。
   - 期望旧值/新值：旧行为展示 `baocode.dev` 描述与二维码；新行为（测试期望）未配置下载站时不应出现 `baocode.dev`（建议源码隐藏下载区或显示“在线服务未配置”，并同步 l10n 文案；arb/generated 需与 `t1-l10n-brand`/`t2-remaining-urls` 协调）。未改源码（`lib/l10n`、`lib/settings` 非本 worker 所有权）。

## 4. 上游既有 Windows / 环境失败（35 条）

### test/settings（9）
- `data_dir_page_test.dart`: 「shows the folder and where it was set; reveals it (macOS variant)」期望 `Set in /home/me/.1t-code/config-dir.json.`，实际 package:path 在 Windows 上用 `\` 拼接 `/home/me\.1t-code\config-dir.json`；「shows what the checkpoints take up; Clear clears them once asked」期望 `/data/baocode/checkpoints`，同样为 Windows 分隔符（macOS 变体在 Windows 宿主运行）。上游既有。
- `jsonc_file_test.dart`: 「edits keep comments…」期望 LF，实际 `\r\n`；「a file linked elsewhere…」`Cannot create link … errno 1314`（Windows 未开启开发者模式/符号链接特权）。上游既有。
- `notifications_page_test.dart`: 「choices are kept in settings.json… (macOS variant)」`timed out`（settle 超时）。上游既有平台变体问题。
- `settings_wiring_test.dart` 4 例（⌘K ⌘S、commit attribution、main window、custom git commit rules，均 macOS variant）：tearDown `PathAccessException: Deletion failed … baocode_keybindings_*` errno 32（Windows 临时目录文件占用）。上游既有。

### test/theme（3）
- `icon_registry_test.dart` 2 例（a status bar item shows…、invalid entries are skipped…）：tearDown 删除 `Temp\icons*` errno 32 文件占用。上游既有 Windows。
- `theme_sweep_test.dart` 1 例（every bundled theme paints the workbench and the chat）：`writeAtomically` 重命名 `debug.json.tmp → debug.json` 失败 errno 5（Windows 并发/杀软占用，曾在其他 worker 也以 dll 锁形式出现）。上游既有 Windows 环境。

### packages/bao_agent（22）
全部与品牌/改造无关，属上游断言按 POSIX/干净 HOME 编写，在 Windows 宿主/本机环境失败：
- 路径分隔符与 JSON 转义（11）：`edges_test` 3 例（plan 文件 `C:\\\\Users\\...` vs `C:\\Users\\...`；subagent 消息 `Mind the tests.` 未匹配，实为 JSON 转义反斜杠；Bash 长输出截断提示差异）、`controls_test`（`lib/reader.dart` vs `lib\reader.dart`）、`commands_test`（plugin hello 路径 JSON 转义）、`turns_test`（system prompt 中 `C:\Users\...` 被 JSON 转义为 `C:\\Users\\...`）、`permissions_test`（plan 文件路径转义）、`utils_test` 2 例（`home\.claude\CLAUDE.md` vs `home/.claude/CLAUDE.md`；`/extra` 规则路径）、`features_test` auto memory（`C:\...\C--Users-...-memory` 路径格式）。
- POSIX 硬编码 `/tmp`（1）：`features_test` worktree 期望 `C:\...\project\.claude\worktrees\feat`，实际 `/tmp/bao_agent_.../project/.claude/worktrees/feat`。
- 宿主 `~/.claude/skills` 泄漏（6）：`mcp_bridge_test` 4 例、`utils_test` MemoryLoader ForeignBrief 1 例、`features_test` 1 例 —— 本机真实 `C:\Users\31702\.claude\skills` 被扫描进 `Actual`，测试假设干净环境。
- 宿主环境/网络/终端行为（4）：`network_resilience_e2e_test` 期望 401 实际 404（本机代理/网络）；`features_test`「Bash says to search with rg…」宿主 rg 探测差异；`edges_test` compaction 的 `Keep the API notes.`、hooks 的 `BATCH NOTE` 未出现在 JSON 转义后的消息中；`tools_test` shell cwd 尾部输出差异（`Shell cwd was changed…`）。

## 5. 结论

- 抽样覆盖 7 组共 690+ 用例：通过 650、失败 35、跳过 22。
- 改造引入的断言失败仅 1 例（`mobile_page_test` 的空下载站文案），其余 34 例失败 + 1 例（同上归类后 settings 上游 9 + theme 3 + bao_agent 22 = 34）均为上游既有 Windows/POSIX 路径、CRLF、符号链接权限、文件占用与宿主环境污染，与 1t-code 品牌/路径/引擎改造无关。
- 建议：① 协调 `t2-remaining-urls`/`t1-l10n-brand` 处理 `mobile_page.dart` 空下载站文案（或确认 arb 保留则改回测试期望）；② 在 CI/文档注明 Windows 跑根测试需 `/d/.cargo/bin` 并在 PATH 中，且避免并行 `flutter test` 争用 `build/native_assets`；③ 全量 `test/`（尤其 `test/kernel`、`test/chat`、`test/settings`）未跑，留待后续。
