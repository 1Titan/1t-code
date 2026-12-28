# 审计分片：core

- 范围：lib/src/core/**（排除依赖目录、构建产物、生成代码）
- 审计人：audit-core
- 日期：2026-12-28

## 模块概况

- 文件数与总行数：10 个文件（9 个 .dart + README.md）；Dart 总行数 994，有效代码行（去空行/纯注释行）840：
  - `models.dart` 338 总 / 286 有效；`state.dart` 237 / 222；`events.dart` 103 / 83；`errors.dart` 89 / 72；`sha256.dart` 72 / 67；`thinking.dart` 68 / 37；`redact.dart` 48 / 40；`logger.dart` 38 / 32；`version.dart` 1 / 1
  - 统计命令：`for f in lib/src/core/*.dart; do tot=$(wc -l < "$f"); eff=$(grep -vE '^\s*$|^\s*//' "$f" | wc -l); echo "$f total=$tot effective=$eff"; done`
  - 所有文件均 < 400 有效行阈值（最大 `models.dart` 286）。
- 入口/公开导出（从 lib/one_t_code.dart 导出或被其他模块引用）：
  - `lib/one_t_code.dart:13-21` 导出 `errors.dart`、`events.dart`、`logger.dart`、`redact.dart`、`sha256.dart`、`models.dart`、`state.dart`、`thinking.dart`、`version.dart`（README.md 不导出）。
  - `bin/1t.dart:9-11` 直接 import `errors.dart`、`events.dart`、`version.dart`。
  - 被 30+ 个业务模块 import（证据：`grep -rn "core/" lib bin test tool | grep -v "^lib/src/core/"`，共 100 行命中）。
  - 代表符号引用数（`grep -rn --include='*.dart' "\bSym\b" lib bin test tool | grep -v lib/src/core/ | wc -l`）：`EventTypes` 280、`PermissionMode` 113、`ToolSpec` 44、`ModelRequest` 41、`CancelToken` 34、`TokenUsage` 30、`ThinkingLevel` 77、`ProviderCapabilities` 32、`sha256Hex` 19、`appVersion` 14、`Redact` 14、`HarnessLogger` 6。
- 依赖的本项目模块（import 目标）：
  - 模块内：`models.dart` → `errors.dart`、`thinking.dart`；`state.dart` → `events.dart`、`models.dart`、`thinking.dart`；`logger.dart` → `redact.dart`。
  - 模块外（唯一一处）：`logger.dart:3` → `../context/context.dart`（`show dataHome`）——见第 3 节边界违规。
  - 外部包：无（仅 `dart:async` / `dart:convert` / `dart:io` / `dart:typed_data`）。
  - 文件内导入数最大 3（`models.dart`、`state.dart`、`logger.dart`），远低于 30 阈值。

## 1. 死代码候选

| # | 文件:行号 / 符号 | 类型 | 置信度（可删/待确认/不可删） | 证据（全局搜索命令与结论） | 建议动作 | 优先级（P0/P1/P2/无） |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `lib/src/core/state.dart:237` `String prettyJson(Object? v)` | 顶层函数 | 可删 | `grep -rn --include='*.dart' "prettyJson" lib bin test tool` → 仅 1 行命中，即定义本身；无任何调用方（含 core 内） | 删除该函数；如确需调试用 JSON，放到 `tool/` 或调用方本地 | P2 |
| 2 | `lib/src/core/redact.dart:44-47` `Redact.applyMap` | 静态方法 | 可删 | `grep -rn --include='*.dart' "applyMap" lib bin test tool` → 仅 `redact.dart:44` 定义一行；日志脱敏走 `Redact.apply`（`logger.dart:15,18,19`、`engine.dart:199`） | 删除；`Logger` 已按字段逐个 `Redact.apply` | P2 |
| 3 | `lib/src/core/models.dart:178` `CancelToken.whenCancelled` | getter | 可删 | `grep -rn "whenCancelled" lib test tool bin` → 仅 `models.dart:178` 定义；全库取消均使用 `isCancelled`（32 处外部引用）与 `addListener/removeListener`（`engine.dart:821,890,980` 等） | 删除 getter 及随之无用的 `_cancelled` Completer（`models.dart:173,183`） | P2 |
| 4 | `lib/src/core/errors.dart:43-47,49-53,67-71` `ToolError` / `PermissionDeniedError` / `SandboxUnavailableError` | 错误子类 | 待确认（对外导出 API） | `for c in ConfigError AuthError ... SessionStorageError; do grep -rn "\b$c\b" lib bin test tool \| grep -v lib/src/core/ \| wc -l; done` → ConfigError 27、AuthError 23、RateLimitedError 12、ProviderError 54、CancelledError 11、ContextOverflowError 8、PlatformError 22、SessionStorageError 14；而 **ToolError=0、PermissionDeniedError=0、SandboxUnavailableError=0**。core 内也无引用 | 若作为公共库 API 需保留则在 README/注释标明“对外保留”；否则删除三个子类（工具错误当前统一用 `ToolResult.error` 而非抛出） | P2 |
| 5 | `lib/src/core/models.dart:110-113` `Message.copyWith` | 方法 | 不可删 | 外部命中 `lib/src/context/context.dart:336` `m.copyWith(blocks: newBlocks)` | 保留 | 无 |
| 6 | `lib/src/core/state.dart:225-231` `replayEvents` | 顶层函数 | 不可删（仅基准使用） | `grep -rn "replayEvents" lib bin test tool` → `tool/bench/perf.dart:68` 是唯一调用方；无生产路径调用 | 保留（被 `tool/` 引用，符合“tool/ 也算引用”口径） | 无 |
| 7 | `lib/src/core/events.dart:46-71` `EventTypes` 26 个常量 | 常量 | 不可删 | 逐项计数：`rewound` 1 次外部引用（`grep -rn "EventTypes.$ev" ...`），其余 4–36 次，全部 ≥1 | 保留 | 无 |
| 8 | `lib/src/core/thinking.dart:66-67` `jsonPreview` | getter | 不可删 | 外部引用 `tui/thinking_overlay.dart:76`、`test/subsystems_test.dart:44-45` | 保留 | 无 |

## 2. 复杂代码与八类模式命中

阈值（小型项目档位）：单文件有效代码行 ≤400；单函数 ≤50；参数 ≤4；圈复杂度 ≤10；认知复杂度 ≤15；嵌套深度 ≤3；文件内导入数 ≤30；单文件导出符号 ≤15。

| # | 位置（文件:起止行） | 指标 | 实测数值 | 模式（多余抽象/绕路逻辑/布尔开关/隐式状态/过度泛化/重复实现/死分支/命名背离） | 重构建议 | 优先级 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `lib/src/core/state.dart:120-222` `reduceEvent` | 函数长度 / 认知复杂度 / 嵌套深度 | 103 行（阈值 50）；16 个 switch 分支（userMessage、assistantMessage、toolResult、permissionRequested、permissionDecided、contextCompacted、modeChanged、modelChanged、thinkingLevelChanged、todoUpdated、turnCompleted、error、cancelled、default），圈复杂度 ≥17，认知复杂度约 20+；嵌套深度约 4（`case` → 列表字面量 → `for (final img ...)` → 构造） | 过度泛化（单函数吞下全部事件投影）+ 绕路逻辑（每个分支都手动重复 `lastSeq: e.seq`） | 按事件域拆为多个纯函数（消息类/权限类/配置类/回合类），顶层只做 dispatch，并统一在末尾补 `lastSeq: e.seq`；例如 `case EventTypes.userMessage: return _applyUserMessage(state, d, e.seq);` | P1 |
| 2 | `lib/src/core/state.dart:60-96` `SessionState.copyWith` + `:98-116` `copyWithSession` | 参数个数 / 重复实现 | `copyWith` **16 个命名参数**（阈值 4）；`copyWithSession` 4 个参数但整段 19 行逐字段拷贝与 `copyWith` 几乎完全相同；`SessionState` 构造器同样 16 个参数（`state.dart:41-58`） | 重复实现 + 参数过多 + 布尔开关（`clearError` / `clearPendingPermission` 用额外布尔位模拟“置空”） | 把 `sessionId`、`cwd`、`providerName` 纳入 `copyWith`，删除 `copyWithSession`（唯一调用方 `engine.dart:163` 改用 `copyWith`）；若字段继续增长考虑用 `freezed`/代码生成或拆成 `SessionMeta` + `SessionData` 两个值对象 | P1 |
| 3 | `lib/src/core/logger.dart:21-22` `final path = filePath; if (path == null) return;` | 死分支 / 命名背离 | `filePath` 声明为 `String?`（`logger.dart:8`）但构造器 `logger.dart:11` 强制赋值 `filePath ?? '$dataHome/...'`，永不为 null，因此第 22 行 `return` 不可达 | 死分支 + 类型与语义背离（可空类型掩盖非空事实） | 类型改为 `final String filePath;`，删掉局部变量与 null 检查 | P2 |
| 4 | `lib/src/core/logger.dart:15-19` `log()` | 绕路逻辑 / 重复实现 | 第 15 行 `Redact.apply(message)`、第 18 行字段逐个 `Redact.apply(...)`，第 19 行又把拼好的整行再 `Redact.apply(...)` 一遍——同一字符串被正则扫描两次（5 组正则 ×2） | 绕路逻辑 | 先拼未脱敏整行，只调用一次 `Redact.apply(line)`；或只保留字段级脱敏，去掉第 19 行外层调用 | P2 |
| 5 | `lib/src/core/sha256.dart:4-72` `sha256Hex` | 函数长度 / 嵌套深度 | 69 行（阈值 50）；嵌套深度 2（`for chunk` → `for i`；两个内层循环并列，未超 3）；圈复杂度约 3 | 命名/结构可接受，仅长度超标；算法实现属“必要复杂” | 可选抽取 `_compressChunk(List<int> msg, int offset, List<int> state, List<int> w)` 使主函数降到 ~25 行；非必须 | P2 |
| 6 | `lib/src/core/models.dart:6-338` 文件级导出 | 单文件导出符号 | 顶层公开符号 25 个（Role、ContentBlock、TextBlock、ThinkingBlock、ToolUseBlock、ToolResultBlock、ImageBlock、ImageAttachment、Message、Risk、ToolSpec、ToolResult、CancelToken、TokenUsage、ProviderCapabilities、ModelRequest、ModelEvent、TextDelta、ThinkingDelta、ToolCallEvent、ToolCallDelta、UsageEvent、DoneEvent、ModelErrorEvent、ModelProvider；阈值 15） | 过度泛化（消息模型 + 工具契约 + provider 端口混在一个文件） | 按职责拆 2–3 个文件（如 `content.dart` / `tool_spec.dart` / `provider.dart`），保持 `models.dart` 作为 barrel（`export`）以不破坏现有 import | P2 |
| 7 | `lib/src/core/models.dart:247-256,136-141,277-285` `ProviderCapabilities` / `ToolSpec` / `ModelRequest` 构造器 | 参数个数 | `ProviderCapabilities` 8 个（阈值 4）；`ModelRequest` 7 个；`ToolSpec` 4 个（合规）；`ThinkingLevel` 构造器 5 个位置参数（`thinking.dart:28`） | 数据类固有（非命名参数滥用），登记备查；但 `ThinkingLevel` 5 个位置参数可读性差 | `ThinkingLevel` 改为命名参数构造；其余两个数据类可接受，若字段继续增加改为分组配置对象 | P2 |
| 8 | `lib/src/core/state.dart:175-177` 与 `lib/src/context/context.dart:390` | 重复实现 | 压缩摘要前缀字符串 `'[此前对话已压缩，摘要如下]\n$summary'` 在 core 与 context 两处各写一遍（`grep -rn "此前对话已压缩" lib` 命中 `state.dart:176`、`context.dart:390`，且 `tui/transcript.dart:214` 还硬编码同一前缀做 `startsWith` 判断） | 重复实现 + 隐式契约（字面量三处耦合） | 在 `core/state.dart` 或 `core/events.dart` 定义常量 `const compactionSummaryPrefix = '[此前对话已压缩，摘要如下]';`（或 `Message.compactionSummary(summary)` 工厂），三处共用 | P2 |
| 9 | `lib/src/core/redact.dart:31-41` `Redact.apply` | 多余抽象 / 绕路逻辑 | 用 `replaceAllMapped` 回调手动再替换 `$1`（`p.replacement.contains(r'$1')` 分支），而第 11/23/25 行的 replacement 本就写成 `$1 ...` 形式；可用 `out.replaceAllMapped` 直接返回 `m.expandReplacement` 语义，减少自定义解析 | 绕路逻辑（自行模拟 Dart 正则组替换） | 改为 `out = out.replaceAllMapped(p.re, (m) => p.replacement.replaceAllMapped(RegExp(r'\$1'), (x) => m.group(1) ?? ''))`，或干脆对带捕获组的模式分别写两个显式处理路径，去掉 `if (contains)` 泛化 | P2 |
| 10 | `lib/src/core/errors.dart:85-89` `asHarnessError` | 命名背离（注释 vs 实现） | 注释写“把任意错误收敛为 HarnessError，**不吞掉未知错误**”，实现却把任意 `Object e` 包装为 `PlatformError(e.toString())`，原异常类型/堆栈头丢失，且 `e is Error`（编程错误）与 `Exception` 不加区分 | 命名背离 / 过度泛化 | 区分 `e is Error`（以 `Error`/`StateError` 语义处理或标 `kind: internal`）与 `Exception`；至少修正注释为“未知异常统一归为 PlatformError” | P2 |

## 3. 循环依赖与边界违规

| # | 依赖链 / 违规导入 | 说明 | 修复方案 |
| --- | --- | --- | --- |
| 1 | `lib/src/core/logger.dart:3` `import '../context/context.dart' show dataHome;` | **边界违规**：core 层反向依赖上层业务模块 context；且 `context.dart:3-4` 又 import `../core/events.dart`、`../core/models.dart`，形成 **core ↔ context 模块级循环依赖**（`core/logger.dart → context/context.dart → core/events.dart, core/models.dart`）。触发原因只是需要 `dataHome` 这一个路径 getter（`context.dart:35` 还标注“保留旧名称兼容”）。日志是所有层的底层设施，应位于依赖图最底层 | 将 `stateHome`/`dataHome`/`setDataHomeOverride` 下沉到不依赖 core 的独立文件（如 `lib/src/core/paths.dart` 或 `lib/src/platform/paths.dart`），`context.dart` 改为 `export`/转调以保持现有 API 不变；或让 `HarnessLogger` 接收 `String? filePath` 并在组合根（`app/bootstrap.dart:176`）传入 `dataHome` 拼出的路径，core 不 import context |
| 2 | core 内其他 import 检查 | `grep -rn "^import '" lib/src/core/` 结果只有：`logger.dart:4`、`models.dart:3-4`、`state.dart:3-5` 均为 core 同目录文件；`events.dart/sha256.dart/redact.dart/errors.dart/version.dart` 仅 dart: 标准库。core 内部依赖方向：`state → events, models, thinking`、`models → errors, thinking`、`logger → redact`，无环（DAG） | 无需修复 |

## 4. 未核查项

- `tool/bench/perf.dart` 对 `replayEvents` 的实际调用性能与参数（仅确认存在引用，未运行基准）。
- `lib/src/core/**` 的运行时行为未通过 `dart test` 复跑验证（本次为静态只读审计，未执行测试）。
- `Message.toJson/fromJson` 等序列化往返在与 `sessions/store.dart` 协同时的兼容性不在本分片范围。

## 5. 分片结论

- P0：0 项；P1：3 项；P2：12 项（第 1 节 4 项 + 第 2 节 8 项）
- 关键位置：
  - P1 `lib/src/core/logger.dart:3` — core 反向依赖 context 形成模块级循环（边界违规）
  - P1 `lib/src/core/state.dart:120-222` — `reduceEvent` 103 行、16 分支、认知复杂度约 20+
  - P1 `lib/src/core/state.dart:60-116` — `copyWith` 16 个参数 + `copyWithSession` 整段重复实现
  - P2 死代码：`state.dart:237` `prettyJson`、`redact.dart:44` `Redact.applyMap`、`models.dart:178` `CancelToken.whenCancelled`、`errors.dart:43/49/67` `ToolError`/`PermissionDeniedError`/`SandboxUnavailableError`（0 引用）
  - P2 `logger.dart:21-22` 不可达空检查；`logger.dart:15-19` 整行二次脱敏
  - P2 `models.dart` 单文件导出 25 符号（>15）；`sha256.dart:4-72` 69 行；压缩摘要前缀字面量在 `state.dart:176` 与 `context.dart:390` 重复
