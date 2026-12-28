# 审计分片：入口与工具脚本（bin / tool / scripts / assets）

- 范围：`bin/1t.dart`、`tool/**`、`scripts/**`、`assets/**`（只读审计，未修改源码）
- 审计人：audit-entry-tool
- 日期：2026-12-28

## 模块概况

- 文件数与总行数：
  - `bin/`：1 文件，569 行（有效代码行 526，`grep -vE '^\s*$|^\s*//' bin/1t.dart | wc -l`）
  - `tool/`：8 文件，1,801 行（compare 431 / perf 141 / run 310 / soak 151 / installer 327 / build_installer 87 / make_icon 285 / release 69）；有效代码行 394+118+301+132+295+77+260+65 = 1,642
  - `scripts/`：2 文件，135 行（install.sh 77、install.ps1 58）
  - `assets/icon/`：6 个图标文件（深色/浅色 × svg/png/ico）
  - 合计源码（bin+tool+scripts）2,505 行
- 入口/公开导出：
  - `bin/1t.dart` 入口 `main(List<String>)`（127 行），另有公开顶层 `const version = appVersion`（22 行）与 `_Args` 私有类；
  - `tool/**` 8 个脚本均为独立 `main` 入口（`dart run tool/...`），不被 `lib/` 或 `bin/` 导入；被 `AGENTS.md:72-75`、`docs/BENCHMARKS.md:4/53/72/85`、`docs/implementation-plan.md:560-562/786-794` 引用；
  - `assets/icon/*` 被 `README.md:2,97`、`AGENTS.md:82`、`tool/package/make_icon.dart:6,10` 引用；`lib/`、`test/`、`pubspec.yaml` 中无 `assets/` 引用（`grep -rn "assets/" lib/ test/ pubspec.yaml` → 无输出），属文档/品牌资源而非运行时资源。
- 依赖的本项目模块（import 目标）：
  - `bin/1t.dart:5-20` 直接深层导入 16 个 `package:one_t_code/src/**` 文件（全部已被 `lib/one_t_code.dart` 桶文件再导出，见第 3 节）；
  - 8 个 `tool/**` 脚本统一 `import 'package:one_t_code/one_t_code.dart'`（公开桶），另加 `dart:io/convert/async/math/typed_data`；
  - `lib/` 无任何对 `bin/` 或 `tool/` 的导入（`grep -rn "bin/\|tool/" lib/` 仅命中 `/bin/sh` 命令字符串，非 import）。
- `dart analyze bin tool` 实测输出：`No issues found!`（Dart SDK 3.14.5）。

## 1. 死代码候选

| # | 文件:行号 / 符号 | 类型 | 置信度（可删/待确认/不可删） | 证据（全局搜索命令与结论） | 建议动作 | 优先级（P0/P1/P2/无） |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `bin/1t.dart:567-569` `_pretty(Object? v)` + `bin/1t.dart:2` `import 'dart:convert'` | 未使用私有函数 + 为其保留的导入 | 可删 | `grep -rn "_pretty\|JsonEncoder\|jsonEncode\|jsonDecode" bin/` 仅命中 567（注释）与 569（定义本身）；无任何调用点。`JsonEncoder` 在 bin 中全文仅 1 次（定义内）；注释写“jsonEncode 供未来扩展”，实际用 `JsonEncoder.withIndent` 且 `jsonEncode` 未出现——注释与实现背离。`// ignore: unused_element` 主动压制告警 | 删除 567-569 与 `import 'dart:convert'`（2 行）；`dart analyze` 不会回归 | P1 |
| 2 | `bin/1t.dart:77` `valueFlags` 中的 `'session-id'` | 已声明未消费的 CLI 值选项 | 可删 | `grep -n "args\['" bin/1t.dart` 输出 20 处取值：cwd/mode/max-turns/provider/model/output-format/timeout/resume/update-url，无 `session-id`；`grep -rn "session-id" bin/ lib/` 只命中 77 行声明与 usage 中的 `<session-id>` 占位文本；`--session-id xxx` 会被解析后静默丢弃 | 从 `valueFlags` 集合移除；若本意支持 ACP 的 session id 则接线 | P2 |
| 3 | `bin/1t.dart:79` `switches` 中的 `'allow-private-fetch'` | 已声明未消费的 CLI 开关 | 可删（或补接线） | `grep -rn "allow-private-fetch\|allowPrivateFetch" bin/ lib/`：bin 仅 79 行定义；lib 中 `Settings.allowPrivateFetch`（`lib/src/config/settings.dart:191`）仅从配置文件读取（303/347 行），CLI 无任何 `args.has('allow-private-fetch')` 或 `copyWith(allowPrivateFetch:)` | 二选一：删除该开关，或在 `_loadSettings`（201-211 行）接线到 `s.copyWith(allowPrivateFetch: true)` | P2 |
| 4 | `bin/1t.dart:2` `import 'dart:async'` | 可能冗余的导入 | 待确认 | `grep -nE "Timer\|Completer\|StreamController\|unawaited\|TimeoutException\|StreamSubscription" bin/1t.dart` → 无输出；文件只用了 `Future`（Dart 2.1+ 由 `dart:core` 再导出）。但 `dart analyze` 未报 unused_import，需人工确认后删 | 删除该导入并跑 `dart analyze` 验证（预计通过） | P2 |
| 5 | `bin/1t.dart:22` `const version = appVersion;`（公开顶层） | 暴露面过大的常量 | 待确认 | `grep -rn "version" test/` 无导入 bin/1t.dart 取 `version` 的用例（唯一 bin 引用为 `test/acp_test.dart:50` 以子进程方式执行 `bin/1t.dart acp`）；bin 内部仅 25/145/536/550 行使用 `$version`；对比 `tool/installer/installer.dart:8` 同类常量命名 `_version`（私有） | 改为私有 `const _version` 或直接统一用 `appVersion`（`lib/src/core/version.dart:1`） | P2 |
| 6 | `tool/package/make_icon.dart:211` 公开函数 `encodeIconPng(int size, _Palette palette)` | 实际不可外部调用的“公开”符号 | 待确认 | 参数类型 `_Palette` 为文件私有（30 行 `class _Palette`），外部无法构造实参；文件内仅 `_buildSet`（43/46 行）调用 3 次（`grep -o "\bencodeIconPng\b" ... | wc -l` = 3） | 改名为 `_encodeIconPng`，与其余私有函数命名一致 | P2 |
| 7 | `bin/1t.dart:79` `'no-sandbox'` 开关 | 未在 `_usage` 文档化的有效开关 | 不可删（已接线） | `args.has('no-sandbox')` 在 209 行生效；但 `_usage`（24-70 行）仅列出 `--no-mcp`、`--no-splash`、`--force` 等，`grep -n "no-sandbox" bin/1t.dart` 仅 79/209 两行，无文档行 | 在 `_usage` 通用选项补一行说明（非死代码） | 无 |
| 8 | `tool/bench/*.dart` 全部顶层符号 | 工具脚本内部函数/常量 | 不可删 | 逐文件统计标识符出现次数：`compare.dart`（`_expectHelper` 2、`_checkFile` 4、`prepareTaskDir` 4、`verifyTask` 4、`run1t` 2、`_which` 3、`findClaudeBin` 2、`findCodexBin` 2、`runClaude` 2、`runCodex` 2、`_mdRow` 2）；`make_icon.dart` 15 个私有/公开符号出现次数均 ≥2；`installer.dart` 14 个符号 ≥2（`_install` 2、`_runUpdateMode` 2 等，含声明+调用）；`run.dart`/`perf.dart`/`soak.dart`/`release.dart`/`build_installer.dart` 仅有 `main` 及被调用的辅助符号。无计数=1 的孤立函数（仅 `main` 作为入口为 1 次） | 无需删除；但 `compare.dart` 的 `CompareTask/HarnessRun/prepareTaskDir/verifyTask/run1t/findClaudeBin/findCodexBin/runClaude/runCodex`、`run.dart` 的 `BenchTask/BenchResult/runTask/tasks` 为脚本内部使用却公开命名（`installer.dart` 全私有、`make_icon.dart` 除 `encodeIconPng` 外全私有），可统一私有化，降低公开面 | P2 |
| 9 | `tool/**` 与 `scripts/**` 是否被引用 | 文档引用核查 | 不可删 | `grep -rn "tool/\|scripts/" README.md AGENTS.md docs`（排除 `docs/audit`）：`README.md:51`→install.sh；`AGENTS.md:72-75,82`→installer.dart/build_installer.dart/make_icon.dart；`docs/BENCHMARKS.md:4,6,25,53,72,85,87`→run/perf/compare/soak/release；`docs/implementation-plan.md:560-562` 同类，及 787/794 行引用 install.ps1。`install.ps1` 未被 README/AGENTS 引用，但被 `docs/implementation-plan.md:787`、`scripts/install.ps1:4` 自述及 `tool/installer/installer.dart:47` `--local` 用法场景引用 | 全部保留；README 可补 `install.ps1` 入口说明 | 无 |
| 10 | `assets/icon/1t-icon*.{svg,png,ico}`（6 文件） | 资源引用核查 | 不可删 | `grep -rn "assets/\|icon" lib bin tool scripts pubspec.yaml README.md AGENTS.md`：lib 仅 `app.dart:2067,2151,2174` 与 `modal.dart` 的 UI `icon:` 字段（非文件资源）；`pubspec.yaml` 无 `assets:` 段；实际引用来自 `README.md:2`（logo）、`README.md:97`/`AGENTS.md:82`（图标规范）、`tool/package/make_icon.dart:10`（生成目标）；`docs/implementation-plan.md:786` 提及 | 保留为仓库/README/packaging 资源；不纳入运行时 bundle 属预期 | 无 |

## 2. 复杂代码与八类模式命中

| # | 位置（文件:起止行） | 指标 | 实测数值 | 模式（多余抽象/绕路逻辑/布尔开关/隐式状态/过度泛化/重复实现/死分支/命名背离） | 重构建议 | 优先级 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `bin/1t.dart`（全文件） | 单文件有效代码行（阈值 ≤400） | 526 有效行 / 569 总行（`grep -vE '^\s*$|^\s*//' bin/1t.dart \| wc -l` = 526） | 过度泛化（单文件塞入 CLI 解析 + 全部子命令 + 自更新替换 + doctor） | 拆分：CLI 解析（`_Args`）、子命令处理（`_sessions/_plugins/_exec/_resume/_update/_doctor`）、自更新 `_finishUpdate` 迁入 `lib/src/update/updater.dart` 或 `bin/src/*.dart` 多个 part，目标 ≤400 有效行 | P1 |
| 2 | `bin/1t.dart:276-378` `_tui` | 函数长度 / 参数个数 / 嵌套深度（阈值 50 / 4 / 3） | 103 行；参数 5（`args, cwd, mode, maxTurns, {resumeSessionId}`）；最大嵌套 5（while→try→try/try→catch→if→try） | 死分支 + 绕路逻辑 + 布尔开关：313 行条件 `!args.has('plain') && ...` 中 `!args.has('plain')` 恒真——296 行 `if (args.has('plain') \|\| !interactive)` 已提前 return，故 313 行该子条件为死分支；340-358 行内层 `try/catch` 与 341-343 外层 `catch` 重复打印 `启动失败：${asHarnessError(e).userMessage()}` 两遍；313 行一个条件串起 3 个布尔开关（plain / 环境变量 / no-splash） | 抽出 `_buildTui(Settings)` 与 `_buildWithOnboard(...)` 两个私有顶层函数（各 ≤30 行）；删除 313 行恒真的 `!args.has('plain')`；合并两处 `启动失败` 分支为循环重试一次 | P1 |
| 3 | `bin/1t.dart:493-526` `_finishUpdate` 与 `tool/installer/installer.dart:194-230` `_runUpdateMode`（及 `lib/src/update/updater.dart:218-246` `applyUpdateBytes`） | 重复实现 | `_finishUpdate` 34 行、`_runUpdateMode` 37 行，两者结构逐段相同：取 `argv[1]/argv[2]/sublist(3)` → 30 秒 deadline → 复制/写入 `$target.updating` → 删旧 → `rename(target)` → 失败 `Future.delayed(250ms)` 循环 → 清理 `$target.old` → `Process.start(target, rest, detached)` → `exit(0)`（对比 `bin/1t.dart:494-525` 与 `installer.dart:195-229`） | 重复实现 / 隐式状态（`oldPid` 仅用于错误文案，替换逻辑三份拷贝，任何一份修 bug 不会同步） | 在 `lib/src/update/updater.dart` 提供单一公共函数（如 `replaceExecutableWithRetry(...)`），bin 与 installer 均调用；`applyUpdateBytes` 复用同一实现 | P1 |
| 4 | `bin/1t.dart:127-199` `main` | 函数长度（≤50） | 73 行 | 绕路逻辑（参数解析、usage 输出、命令分派、顶层异常捕获混在一起）；`192-193` 行 `default:` 分支不可达（155 行 `commands` 集合 9 项 + `tui` 共 10 个值，switch 已覆盖全部 10 个 case） | 抽出 `_parseCommand(args)` 与 `_dispatch(command, ...)`；删除不可达 `default:`（或保留并注明防御性） | P2 |
| 5 | `bin/1t.dart:380-447` `_sessions` | 函数长度（≤50） | 68 行；5 个 case 各含参数校验+读写+输出 | 绕路逻辑（5 个子命令内联在同一函数，`if (rest.isEmpty) return 64` 模板重复 4 次） | 抽 `_requireArg(rest, usage)` 与每个子命令单独函数（list/search/fork/export/rewind 各 ≤20 行） | P2 |
| 6 | `bin/1t.dart:213-250` `_exec`、`bin/1t.dart:252-274` `_resume` | 参数个数（≤4）、重复实现 | 两个函数均 5 个位置参数（`_Args, String cwd, PermissionMode?, int? maxTurns, List<String> positional`）；`_exec:219-223` 校验 `output-format ∈ {text,json,stream-json}`，而 `_resume:263` 直接 `args['output-format'] ?? 'text'` 不校验；`_exec:226-234` 支持 `--timeout`，`_resume:260-270` 不支持；`_resume:262` `positional.join(' ').trim().isEmpty ? ... : positional.join(' ')` 重复 join 两次，且未 trim 返回分支（与 `_exec:214` `.trim()` 不一致） | 重复实现 / 隐式状态（同一 CLI 选项在两个子命令语义不一致） | 引入 `_RunOptions` 值对象收拢 `cwd/mode/maxTurns/positional`（参数降到 ≤2）；把 output-format 校验与 timeout 解析提取为共享函数供 `_exec`/`_resume` 调用；`_resume:262` 先 `final prompt = positional.join(' ').trim();` 再用 | P2 |
| 7 | `tool/bench/perf.dart:8-141` `main` | 函数长度（≤50） | 134 行（8 个基准段全部内联） | 绕路逻辑（每段重复 `sw = Stopwatch()..start(); ... sw.stop(); stdout.writeln(...)` 模板 8 次，模式近似过度泛化缺失） | 抽 `_bench(String name, void Function() body)` 或每段独立 `_benchStartup/_benchTranscript/...` 函数，`main` 只编排 | P2 |
| 8 | `tool/bench/soak.dart:12-151` `main` | 函数长度（≤50）、参数解析重复 | 140 行；含 7 个可空可变状态（`engine/store/sub/iterations/engineTurns/sessions/peakRssMb/warmupRssMb`）与局部闭包 `newSession`（62-90 行，捕获并改写外层状态） | 隐式状态（闭包改写外层可变变量、采样逻辑与参数解析内联） | 抽 `_parseArgs` 与 `_SoakSession` 类（封装 engine/store/sub 的创建与 dispose），`main` 仅编排循环；目标 ≤50 行 | P2 |
| 9 | `tool/bench/run.dart:188-267` `runTask` | 函数长度（≤50） | 80 行 | 绕路逻辑（建临时目录/写文件/建 Engine/订阅权限自动应答/验证/汇总 6 步内联；`catch` 中 13 字段 `BenchResult` 构造重复） | 拆 `_prepareDir`、`_runEngine`、`_collectResult`；与 `compare.dart:167-214` `run1t` 的 Engineer 装配代码（`EngineOptions`/`listen`/`answerPermission`/`dispose`）高度相似，可共享 helper | P2 |
| 10 | `tool/bench/compare.dart:345-431` `main`、`:234-285` `runClaude`、`:287-338` `runCodex` | 函数长度（≤50）、参数个数（≤4） | `main` 87 行；`runClaude` 52 行、4 参数（=阈值上限）；`runCodex` 52 行、4 参数；文件有效行 394（距 400 阈值仅 6 行） | 重复实现（`runClaude`/`runCodex` 的 `prepareTaskDir → Stopwatch → Process.run(...).timeout → verifyTask → try/catch/finally 清理` 骨架完全重复，仅参数列表与 JSON 解析不同；`main` 中 claude 与 codex 的 skipped 分支 379-398 行结构镜像） | 抽通用 `_runExternalHarness({harnessName, bin, args, parseUsage})`；`main` 拆出 `_parseArgs` 与 `_renderReport`；同时把文件压回 ≤400 有效行 | P2 |
| 11 | `tool/installer/installer.dart:20-86` `main`、`:131-190` `_install` | 函数长度（≤50） | `main` 67 行；`_install` 60 行（3 个命名参数）、最大嵌套 4（try→if/else→else→if/else→onProgress 闭包） | 绕路逻辑（CLI 解析 + 安装 + PATH + 输出混写；`_install` 中“本地文件 / 内嵌负载 / 同目录程序 / 下载”四级分支嵌套 4 层） | `main` 抽 `_parseArgs` 与 `_printSummary`；`_install` 把源定位抽成 `_resolveSource(...)` 早返回链（扁平化到 ≤3 层） | P2 |
| 12 | `tool/installer/installer.dart:246-269` `_verifyDownloaded` | 异常控制流 / 嵌套 | 嵌套 try（外层 try→内层 try→finally）2 层，且 `265-268` 行 `if (e is ProviderError && e.message.startsWith('SHA-256')) rethrow;` 用异常消息前缀区分“校验失败”与“网络/HTTP 失败” | 隐式状态 / 死分支风险：`resp.statusCode == 200` 才校验，非 200 时静默跳过；`HttpClient` 用 try/catch 吞掉全部异常靠字符串前缀上抛，消息文案改动即破坏行为 | 用显式返回值或局部 bool 标记校验失败，禁止基于 `e.message.startsWith` 的控制流；非 200 时输出提示并返回 | P2 |
| 13 | `tool/installer/installer.dart:283-327` `_ensureOnPath` | 函数长度（≤50）、隐式状态 | 45 行；Windows 分支（284-314 行）内嵌 10 行 PowerShell 脚本（`285-294`），用退出码 0/1/其他 三态传递“已存在/已添加/失败” | 隐式状态 + 命名背离（返回 `bool` 语义为“是否修改了 PATH”，调用方 76 行以 `!changed` 推导“已包含”，三态被压成 bool） | 内嵌 PS 脚本提取为顶层常量 string；返回值改为 enum（alreadyPresent/added/failed）或记录型返回值 | P2 |
| 14 | `tool/package/build_installer.dart:14-87` `main` | 函数长度（≤50） | 74 行 | 绕路逻辑（参数解析、自解压拼接、写清单内联） | 拆 `_parseArgs`、`_writeManifest`；拼接逻辑 54-60 行可抽 `_wrapSelfExtracting(base, payload)`（与 `installer.dart:102-129` `_readEmbeddedPayload` 的魔数协议成对，建议共享常量） | P2 |
| 15 | `tool/package/release.dart:7-69` `main` | 函数长度（≤50） | 63 行 | 绕路逻辑（参数解析 + 默认二进制探测 + 输出格式化） | 拆 `_parseArgs` 与 `_printResult`，`main` 只保留调用 `buildRelease` | P2 |
| 16 | `tool/package/make_icon.dart:211-240` `encodeIconPng` | 嵌套深度（≤3） | 最大嵌套 4（`for py` → `for px` → `for sy` → `for sx`，216-229 行） | 绕路逻辑（四重循环内联超采样累加） | 抽 `_accumulateSample(px, py, scale, ss, palette, aa)` 或改用 (sy,sx) 单层索引循环，降到 ≤3 层 | P2 |
| 17 | `scripts/install.sh:8,12` 与 `scripts/install.ps1:6,10` | 版本常量硬编码 + 注释背离 | install.sh:8 注释写“默认 latest 对应的 v0.3.0；如需固定请显式设置”，但 12 行实现为 `VERSION="${ONE_T_VERSION:-v0.3.0}"`（固定版本，非 latest）；install.ps1:10 同样硬编码 `"v0.3.0"`；与 `lib/src/core/version.dart:1` `appVersion = '0.3.0'`、`pubspec.yaml:3` `version: 0.3.0` 三处独立维护 | 命名背离 / 隐式状态（发布新版本需手工改 2 个脚本，漏改即下载旧版；注释与实现矛盾） | 发布脚本 `tool/package/release.dart` 生成/校验脚本内版本，或脚本默认查询 `releases/latest`（GitHub `releases/latest/download`）而非硬编码；修正 install.sh:8 注释 | P2 |

## 3. 循环依赖与边界违规

| # | 依赖链 / 违规导入 | 说明 | 修复方案 |
| --- | --- | --- | --- |
| 1 | 无循环依赖（已验证） | `grep -rn "bin/\|tool/" lib/` 仅命中 `'/bin/sh'` 等 shell 路径字符串（context.dart:239、hooks.dart:58、background.dart:61、shell_tool.dart:11,41），无 import；`bin/1t.dart` 与 `tool/**` 只依赖 `package:one_t_code/**`；依赖方向单向：bin/tool → lib，无回边 | 无需修复 |
| 2 | `bin/1t.dart:5-20` 深层导入 16 个 `src/**` 文件 | 入口层绕过公开桶 `lib/one_t_code.dart` 直接引用内部路径（acp_server / bootstrap / onboarding / settings / errors / events / version / plugins / exec / plain / sandbox / updater / sessions/store / tui/app / tui/splash / tui/terminal）。核对 `lib/one_t_code.dart` 第 4-76 行：上述 16 个文件**全部**已被桶文件 export（grep 命中的行号 4,5,6,9,13,14,21,26,29,30,45,47,56,68,70,76 与 bin 导入一一对应）。而同仓 `tool/**` 8 个脚本统一只导入 `package:one_t_code/one_t_code.dart`，边界策略不一致；src 内部文件移动/改名会直接打断 CLI 编译 | 将 `bin/1t.dart:5-20` 合并为单行 `import 'package:one_t_code/one_t_code.dart';`，与 tool 脚本保持一致；若担心桶导出让编译变慢，可在 `lib/` 下新增 `lib/cli.dart` 导出 CLI 所需子集 |
| 3 | 版本常量三处独立维护（`scripts/install.sh:12`、`scripts/install.ps1:10`、`lib/src/core/version.dart:1` + `pubspec.yaml:3`） | 当前四处均为 `0.3.0` 一致，但无任何测试或构建校验绑定（`grep -rn "install\.sh\|install\.ps1" test/` 无输出；仅 `test/acp_test.dart:50` 引用 `bin/1t.dart`）；`docs/BENCHMARKS.md:87` 示例 `--version 0.1.0` 已是旧版本，说明手工维护已出现漂移 | 在 `tool/package/release.dart` 增加 `--check-versions` 或在测试里断言 `install.sh`/`install.ps1`/pubspec/version.dart 版本一致 |
| 4 | `tool/package/make_icon.dart:5` 注释引用本机绝对路径 `D:\下载\1t.svg` | 脚本头部文档引用开发者本地路径，不属于代码依赖，但作为生成器输入源不可复现（源 SVG 未入库） | 将源 SVG 放入仓库（如 `assets/icon/src/1t.svg`）或改写注释说明派生自仓库内 SVG（`README.md:97` 称 SVG 已存在） |

## 4. 未核查项

- 仅做静态审计 + `dart analyze bin tool`（No issues found）；**未实际运行** `tool/bench/*`、`tool/installer`、`tool/package/*`、`scripts/install.sh`（涉及基准/安装/覆盖本机文件与下载网络资源），因此其运行时正确性未验证。
- `scripts/install.ps1` 与 `scripts/install.sh` 的 PowerShell/sh 语法未用外部 linter 检查（环境仅确认有 Dart SDK）。
- `assets/icon/*` 二进制内容未逐一校验（仅确认引用关系与文件名一致）。

## 5. 分片结论

- P0：0 项；P1：4 项；P2：22 项（第 1 节 6 项：#2-#6、#8；第 2 节 14 项：#4-#17；第 3 节 2 项：#2、#3）
- 关键位置：
  - `bin/1t.dart:567-569` 死函数 `_pretty` + 冗余 `dart:convert`（P1）
  - `bin/1t.dart` 全文件 526 有效行超 400 阈值（P1）；`bin/1t.dart:276-378` `_tui` 103 行/5 参数/嵌套 5，且 313 行 `!args.has('plain')` 为恒真死分支（P1）
  - `bin/1t.dart:493-526` `_finishUpdate` 与 `tool/installer/installer.dart:194-230` `_runUpdateMode` 及 `lib/src/update/updater.dart:218-246` 自我替换逻辑三份重复（P1）
  - 死 CLI 选项：`bin/1t.dart:77` `session-id`、`bin/1t.dart:79` `allow-private-fetch`（P2）
  - 边界：`bin/1t.dart:5-20` 深层导入 16 个 src 文件，而桶文件已全部导出；tool 脚本统一走桶文件，建议统一（P2）
  - 工具脚本超长函数：`perf.dart:8-141`（134 行）、`soak.dart:12-151`（140 行）、`compare.dart:345-431`（87 行）、`run.dart:188-267`（80 行）、`build_installer.dart:14-87`（74 行）、`installer.dart:20-86`（67 行）、`release.dart:7-69`（63 行）（P2）
  - `scripts/install.sh:8,12` 注释与版本硬编码矛盾，三处版本常量无联动校验（P2）
