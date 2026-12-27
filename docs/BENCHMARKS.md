# 评测与性能基准（2026-12-27 实测）

> 环境：Windows 11 专业工作站版（Build 26300）/ Dart 3.14.5 x64。以下数字是在本机实测输出，非估算。
> 复现：`dart run tool/bench/run.dart` 与 `dart run tool/bench/perf.dart`（先 `dart compile exe bin/1t.dart -o build/1t.exe`）。

## 1. Harness 内部任务集（`tool/bench/run.dart`）

**口径**：每个任务在全新临时目录中执行，模型响应用 `MockProvider` 脚本编排（可复现），因此衡量的是 **harness 自身的循环、工具、权限、重试、子代理是否正确**，不是模型能力。用户审批由脚本自动允许。价格使用测试价目表（输入 $3/M、输出 $15/M、缓存读 $0.3/M）以便验证费用计算，不代表任何厂商真实价格。

| 任务 | 场景 | 结果 | 墙钟 | 轮次 | 工具调用 | 审批次数 | tokens | 估算费用 |
|---|---|---|---|---|---|---|---|---|
| edit-fix | 读文件定位并修复算术 bug | PASS | 440ms | 3 | 2 | 0 | 450 | $0.00315 |
| new-feature | 新建文件实现函数 | PASS | 39ms | 2 | 1 | 0 | 300 | $0.00210 |
| multi-file | 多文件编辑（MultiEdit + Edit） | PASS | 52ms | 3 | 2 | 0 | 450 | $0.00315 |
| search-answer | Grep + Glob 定位符号并回答 | PASS | 56ms | 3 | 2 | 0 | 450 | $0.00315 |
| todo-flow | TodoWrite 规划并完成 | PASS | 32ms | 2 | 1 | 0 | 300 | $0.00210 |
| shell-verify | Bash 执行命令并读回结果 | PASS | 95ms | 3 | 2 | 0 | 450 | $0.00315 |
| subagent | Task 子代理完成独立子任务 | PASS | 42ms | 2 | 1 | 1 | 300 | $0.00210 |
| error-recovery | 429 限流自动重试后成功 | PASS | 22ms | 1 | 0 | 0 | 150 | $0.00105 |

**汇总**：8/8 通过；总耗时 778ms；总 token 2850；估算费用 $0.01995。

> 说明：本任务集只覆盖本仓库自身的确定性回归；**与 Claude Code / Codex 的同任务集对比尚未执行**（需要在同一批真实仓库任务、同一模型、同一预算下运行三套 harness，属于需要真实 API Key 的人工/CI 评测，当前环境未做）。

## 2. 性能基准（`tool/bench/perf.dart`）

| 项目 | 实测 | 计划目标 | 结论 |
|---|---|---|---|
| 二进制冷启动 `1t --version`（`build/1t.exe`，7.9MB） | 86.0 ms | < 100 ms（M8） | 达标（冷启动含进程创建，首次运行可能更高） |
| Transcript 渲染（1000 条事件 → 2749 行，宽 100） | 7.8 ms / 次 | 单帧不超过 33 ms 预算 | 达标；流式输出按 30fps 合并重绘 |
| FrameRenderer 单行变化整帧 diff（120×40） | 0.044 ms / 帧 | — | — |
| 事件重放 10,000 条 → 5,000 条消息 | 63.6 ms | 10k 事件恢复 < 1 s | 达标 |
| 会话 JSONL 加载 2,000 条事件 | 32.0 ms | — | — |
| 权限评估（规则匹配 + 危险命令检测） | 0.004 ms / 次 | — | — |
| estimateTokens（112KB 中英混合） | 0.76 ms | — | — |
| displayWidth / truncate / wrap（1000 行中英混合） | 715.9 ms 总计 | — | 约 0.7 ms/次（含宽字符折行字符串构建），非热点 |
| SearchIndex.tokenize（约 100KB） | 16.2 ms | — | — |
| Glob 扫描 1,000 个文件 | 59.0 ms | — | — |
| Grep 扫描 1,000 个文件 | 148.0 ms | — | 纯 Dart 实现，未调用 ripgrep |

## 3. 自动化测试

`dart analyze` 0 issues；`dart test` 204 个测试全部通过（覆盖 core、权限、工具、provider 协议、engine、会话、上下文、扩展、MCP stdio/HTTP、headless、plain、ACP 子进程、TUI 组件、自更新、键位、插件、worktree、并行子代理、后台任务）。

## 4. 未验证项（不要从本报告推断）

- 未连接真实 Anthropic / OpenAI / 第三方 OpenAI 兼容端点。
- 未在真实 TTY 人工验收 TUI（仅组件测试 + 管道冒烟）。
- macOS / Linux 的沙箱、PTY、raw 输入未在本机验证。
- 完整的 8 小时浸泡未执行（只跑了 30s/60s 短时浸泡，见 §6；脚本支持 `--minutes 480`）。
- 竞品同任务集对比框架已就绪并跑通 1t-code 自检（见 §5），但 Claude Code / Codex 本机未安装，真实对比数据待补。

## 5. 同任务集对比框架（`tool/bench/compare.dart`）

**任务集**（每个任务在全新临时目录中运行，验收由真实子进程执行 `dart check.dart`）：
- `fix-fizzbuzz`：修复 FizzBuzz 分支顺序写反的 bug；
- `add-function`：新增 `product(List<int>)` 并让校验脚本通过；
- `rename-symbol`：跨两个文件把 `oldName` 重命名为 `newName`。

**本次实测（2026-12-27，`live=false`）**：

| Harness | 任务 | 结果 | 墙钟 | 轮次 | tokens | 说明 |
|---|---|---|---|---|---|---|
| 1t-code（mock 自检） | fix-fizzbuzz | pass | 859ms | 4 | 600 | 脚本模型驱动，衡量 harness 自身 |
| 1t-code（mock 自检） | add-function | pass | 470ms | 4 | 600 | 同上 |
| 1t-code（mock 自检） | rename-symbol | pass | 495ms | 5 | 750 | 同上 |
| Claude Code（live） | 全部 3 个 | skipped | — | — | — | 本机未检测到 `claude` 可执行文件 |
| Codex（live） | 全部 3 个 | skipped | — | — | — | 本机未检测到 `codex` 可执行文件 |

**结论**：对比框架已就绪（3/3 自检通过）。**与 Claude Code / Codex 的实测对比尚未产生数据**——需要在本机安装对应 CLI 并配置真实账号，然后运行 `dart run tool/bench/compare.dart --live`（会消耗真实额度；可用 `CLAUDE_BIN` / `CODEX_BIN` / `CLAUDE_ARGS` / `CODEX_ARGS` 覆盖可执行路径与参数；`--json --out report.json` 输出机器可读结果）。在拿到真实数据前，不对三者优劣下结论。

## 6. 内存浸泡测试（`tool/bench/soak.dart`）

**口径**：循环执行完整引擎回合（MockProvider：Read → 总结，每 40 轮换一个新会话以排除会话历史自然增长）+ 会话 JSONL 写入 + 倒排索引 + TUI transcript 渲染与帧 diff，周期采样 `ProcessInfo.currentRss`；预热阶段后的 RSS 增长不超过 40MB 视为通过。

| 时长 | 迭代轮数 | 会话轮换 | 初始 RSS | 预热后 RSS | 结束 RSS | 峰值 | 预热后增长 | 结论 |
|---|---|---|---|---|---|---|---|---|
| 30 秒 | 1728 轮（57.6 轮/秒） | 44 个 | 233MB | 237MB | 255MB | 276MB | +18MB | 通过 |
| 60 秒 | 3021 轮（50.4 轮/秒） | 76 个 | 232MB | 249MB | 255MB | 275MB | +6MB | 通过 |

两次运行在预热后的 RSS 增长从 +18MB 收敛到 +6MB，呈平台期特征，未见随迭代线性增长。

**未完成**：完整的 8 小时浸泡（`dart run tool/bench/soak.dart --minutes 480`）需要 8 小时墙钟时间，本次会话内未执行；脚本已支持该参数，并会在预热后增长超过 `--max-growth-mb`（默认 40MB）时返回退出码 1。

## 7. 发布打包（`tool/package/release.dart`）

`dart compile exe bin/1t.dart -o build/1t.exe` 后运行 `dart run tool/package/release.dart --version 0.1.0 --out dist`，实测生成：

- `dist/1t-windows-x64.exe`（7.90MB）+ `dist/1t-windows-x64.exe.sha256`
- `dist/manifest.json`（供 `1t update` 使用：version / url / sha256 / notes / files）
- `dist/homebrew/1t.rb`、`dist/scoop/1t.json`、`dist/winget/BaoCode.1tCode*.yaml`（3 份，含真实 SHA-256）

清单中的下载地址指向占位仓库 `https://github.com/example/1t-code/releases/download`，发布前需用 `--base-url` 替换并通过 `ONE_T_RELEASE_BASE` 传给安装脚本。`test/release_test.dart` 验证了“发布清单 → 本地 HTTP 服务 → `1t update --apply` 替换自身”的端到端链路。包管理器提交（Homebrew tap / Scoop bucket / winget PR）与真实签名不在本环境内执行。
