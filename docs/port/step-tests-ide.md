# Step tests-ide：IDE / workspace / search 测试断言同步

范围：`test/ide/**`、`test/workspace/**`、`test/search/**`（`test/editor/**`、`test/terminal/**`、`test/xterm/**` 不存在；终端/编辑器测试均在 `test/ide/` 下）。

## 改动清单（8 文件）

| 文件 | 改动 | 依据 |
| --- | --- | --- |
| `test/workspace/new_chat_folder_test.dart` | Mock 项目名断言 `baocode` → `1t-code`；下拉栏文本、`Add Folder to 1t-code…`、`1t-code +1` 同步（9 处） | `lib/workspace/workspace.dart` Mock `Project('1t-code', '~/code/1t-code')`（t2-ide-brand） |
| `test/workspace/quit_confirmation_test.dart` | `Quit BaoCode?` → `Quit 1t-code?`（4 处） | l10n `quitConfirmMessage`（t1-l10n-brand） |
| `test/workspace/orchestrator_session_bridge_test.dart` | 断言改为 `1t-code Orchestrator Mode is active`（1 处） | `lib/workspace/session_tools.dart:102`（t2-ide-brand） |
| `test/workspace/session_tools_test.dart` | 非 Orchestrator 模式负向断言改为 `isNot(contains('Orchestrator Mode is active'))`（1 处，不再绑定旧品牌串且不放弱覆盖面） | 同上 |
| `test/ide/git/commit_message_test.dart` | 待清理的 attribution 夹具改为 `Co-Authored-By: 1t-code <noreply@1t-code.dev>` 与 `🤖 Generated with [1t-code](https://github.com/1Titan/1t-code)`（2 组断言未变） | `lib/kernel/commit_attribution.dart` 新常量（改后由其他代理更新为 1t-code） |
| `test/workspace/welcome_test.dart` | 夹具目录名 `BaoCode` → `1t-code`（2 处，断言逻辑不变） | `lib/workspace/welcome.dart` 默认目录 `~/1t-code` |
| `test/workspace/session_tools_e2e_test.dart` | e2e 提示词中 `BaoCode's tools` → `1t-code's tools`（非断言；`BAOCODE_E2E_*` 环境变量与 `mcp__baocode__*` 工具名保留） | 产品名 |
| `test/ide/lsp/smoke/lsp_lifecycle_real_e2e_test.dart` | 跳过用例名与日志中 `BaoCode` → `1t-code`（非断言，共 2 处） | 产品名 |

## 保留的 baocode / BaoCode 引用及理由

- `import 'package:baocode/...'`、`BaoCodeApp` 类名：Dart 包名/类名未改。
- `MethodChannel('baocode/window' | 'baocode/open')`：通道协议，与 runner 一致，t1/t2 明确保留。
- `baocode.ide.*` / `baocode.git.*` 命令 ID、`baocode.*` 设置键、`baocode/window`、`baocode-lsp://` 虚拟 URI scheme：内部标识符，t2-ide-brand 明确保留。
- 终端 `TERM_PROGRAM=baocode`（`test/ide/terminal/pty_test.dart`、`terminal_shell_test.dart`）：`packages/bao_remote/lib/src/terminal/terminal_shell.dart` 的 `terminalProgram` 尚未改，测试与实现一致；若后续改动该常量需同步。
- 临时目录前缀（`createTemp('baocode-...')`）、夹具路径/提交标题/会话名（`chat_branch_bar_test.dart` 的 `name: 'BaoCode'`、`scm_checkout_test.dart` 的 `refactor: rename monad to BaoCode`、`ide_menu_test.dart` 的 `baocode` 文件夹名、`links` 测试的 `/code/baocode`）：测试自造数据，不是产品断言。
- 上游 `BAOCODE_VUE_SMOKE` 等环境变量、`mcp__baocode__*` 工具命名空间：协议/环境兼容保留。

## 验证

- 检索：`test/ide`、`test/workspace`、`test/search` 中剩余 `BaoCode`/`baocode` 仅上述保留项（导入/通道/标识符/夹具）。
- 运行：`flutter test --no-pub test/workspace/quit_confirmation_test.dart test/workspace/new_chat_folder_test.dart test/workspace/welcome_test.dart test/workspace/session_tools_test.dart test/workspace/orchestrator_session_bridge_test.dart test/ide/git/commit_message_test.dart`
  - 结果见下方「运行结果」。
- 失败归属：见下方。

## 运行结果

命令（`PATH=/d/DevTool/flutter/bin:/d/.cargo/bin`，`CARGO_HOME=D:/.cargo`，`RUSTUP_HOME=D:/.rustup`）：

```bash
flutter test --no-pub test/workspace/quit_confirmation_test.dart \
  test/workspace/new_chat_folder_test.dart test/workspace/welcome_test.dart \
  test/workspace/session_tools_test.dart test/ide/git/commit_message_test.dart
```

- 结果：**39 通过 / 2 失败**（约 11 分钟，机器并行负载高）。
  - 通过：`quit_confirmation_test` 5/5（`Quit 1t-code?` 断言生效）、`commit_message_test` 全部、`session_tools_test` 全部（含改后的负向断言）、`new_chat_folder_test` 除 SSH 用例外全部（Mock 项目名 `1t-code` 相关断言全部通过）、`welcome_test` 除下述用例外通过。
- 另外单跑改动的 Orchestrator 用例：`flutter test --no-pub --plain-name "parallel session_new TOCTOU" test/workspace/orchestrator_session_bridge_test.dart` → **1/1 通过**。

### 失败归属（均为上游既有 Windows 环境问题，与本切片断言改动无关）

1. `test/workspace/welcome_test.dart` — `a new user starts in their folder, on the demo`：
   `picture.imageFiles` 实际为 `...\1t-code/store/boss-fight.webp`（demo 资产中的正斜杠路径），断言用 `p.join(folder, 'store', 'boss-fight.webp')` 在 Windows 生成反斜杠 `...\1t-code\store\boss-fight.webp`，路径分隔符不等。该断言未在本切片改动；改动前后都会在 Windows 失败（与 env-probe §3.1 记录的 POSIX 路径硬编码同类）。
2. `test/workspace/new_chat_folder_test.dart` — `SSH hosts are under Remote … with Open Remote Project…`（line 303）：
   点击 `Open Remote Project...` 后 `RemoteHostDialog` 未出现；该用例与相关 `lib/remote/**`、`lib/workspace/new_chat_folder_bar.dart` 均未改动（mtime 仍为迁入基线 22:54），失败与 Mock 项目名断言无关，判断为 Windows 上 `defaultWslHosts`（调用 `wsl.exe`）等真实异步/平台差异导致的既有环境失败，需在 Linux/macOS CI 或上游确认。


## 遗留 / 需协调

- `test/ide/terminal/*` 的 `TERM_PROGRAM=baocode` 断言依赖 `bao_remote` 的 `terminalProgram`，该包不在本切片权限内；若上游品牌改造决定改为 `1t-code`，需同步该常量与上述两个测试。
- 其余失败若来自并行中的 `lib/**` 编辑（如 `channel_setup.dart` 未完成改动、native assets hook 环境），已在报告区分，不属本切片测试断言问题。
