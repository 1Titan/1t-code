# 审计分片：acp + sandbox

- 范围：lib/src/acp/**、lib/src/sandbox/**（含两个 README.md）
- 审计人：audit-acp
- 日期：2026-12-28

## 模块概况

- 文件数与总行数：4 个文件（2 Dart + 2 README），Dart 共 288 行（acp_server.dart 172 行 / 有效代码 149 行；sandbox.dart 116 行 / 有效代码 95 行）。统计命令：
  - `wc -l lib/src/acp/* lib/src/sandbox/*` → acp README 6、acp_server.dart 172、sandbox README 5、sandbox.dart 116
  - 有效代码行（去空行、纯注释行、仅花括号行）：`grep -vE '^\s*(//|$)' <f> | grep -cvE '^\s*[{}]\s*$'` → 149 / 95
- 入口/公开导出：
  - `lib/one_t_code.dart:4` `export 'src/acp/acp_server.dart';` → `AcpServer`
  - `lib/one_t_code.dart:45` `export 'src/sandbox/sandbox.dart';` → `SandboxInfo`、`Sandbox`
  - 唯一 lib 外部消费者：`bin/1t.dart:5,15,189,547`（`AcpServer(defaultCwd: cwd)`、`Sandbox.detect()`、`sandbox.summary`）
  - 测试：`test/acp_test.dart`（子进程跑 `1t acp` 全链路）、`test/context_test.dart:286-296`（`Sandbox.detect` 基本断言）
  - 导出符号总数 3 个（≤15 阈值）。
- 依赖的本项目模块（import 目标）：
  - `acp_server.dart:5-7` → `../app/bootstrap.dart`、`../core/events.dart`、`../core/version.dart`
  - `sandbox.dart:1` → 仅 `dart:io`
  - 反向引用：`app/bootstrap.dart:20`、`engine/engine.dart:20`、`tools/tool.dart:7`、`tools/background.dart:7`（均只引用 sandbox）；无模块 import acp（只有顶层 `lib/one_t_code.dart` export 与 `bin/1t.dart` import）。
  - `dart analyze lib/src/acp lib/src/sandbox bin/1t.dart` → `No issues found!`

## 1. 死代码候选

| # | 文件:行号 / 符号 | 类型 | 置信度（可删/待确认/不可删） | 证据（全局搜索命令与结论） | 建议动作 | 优先级（P0/P1/P2/无） |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `lib/src/acp/acp_server.dart:22-23` `AcpServer.sendError` | 未被调用的公开方法 | 可删（或改为实际使用） | `grep -rn "sendError" --include='*.dart' lib bin test` → 仅命中定义行 22；`bin/1t.dart`、`test/acp_test.dart` 均未调用；类内 3 处错误响应（92-96、158-162、165-169）均手写同形 JSON | 要么删掉该方法，要么让 3 处错误响应统一调用它（首选后者） | P1 |
| 2 | `lib/src/acp/acp_server.dart:51` `_handle(..., {required ... notify})` | 未使用的参数 | 可删 | `grep -n "notify" lib/src/acp/acp_server.dart` → 仅 37 行传入 `notify: _send` 与 51 行声明，函数体 52-171 内无任何 `notify` 引用（全部直接用 `_send`） | 删除参数及调用处的 `notify: _send` | P2 |
| 3 | `lib/src/acp/acp_server.dart:48` `run()` 返回记录的 `error` 字段 | 永远为 null 的字段 | 待确认 | `grep -rn "server.run()\|\.run()" bin/1t.dart` → `bin/1t.dart:190-191` 只取 `r.code`，从未读 `r.error`；函数内唯一 return 在 48 行 `(code: 0, error: null)`，无其它返回路径 | 简化返回类型为 `Future<int>`，或 callers 预留了错误语义则补注释说明 | P2 |
| 4 | `lib/src/acp/acp_server.dart:18` `IOSink get _sink => stdout` | 无注入价值的单行包装 | 待确认 | `grep -n "_sink" lib/src/acp/acp_server.dart` → 仅 18、26 两处；getter 直接返回全局 `stdout`，未提供构造注入，无法用于测试替身 | 可内联 `stdout.writeln(...)`；若计划做可测试注入则保留 | P2 |
| 5 | `lib/src/acp/acp_server.dart:55-61` `session/cancel` 通知分支 | 疑似未测路径（非死代码） | 不可删 | `grep -rn "session/cancel" .` → 仅 `acp_server.dart:56` 与 README；`test/acp_test.dart` 未发送 cancel 通知；属 ACP 协议必需方法 | 保留；补测试 | 无 |
| 6 | `lib/src/sandbox/sandbox.dart` 全部公开成员（`platform/mechanism/available/degradedReason/wrap/summary`、`detect`、`SandboxInfo`） | 公开 API | 不可删 | `grep -rn "\.wrap\b\|\.summary\b\|\.degradedReason\|\.available\b\|\.platform\b" lib bin test` → `tools/shell_tool.dart:63-64`、`tools/background.dart:64-65` 用 `available/wrap`；`tui/app.dart:1725`、`bin/1t.dart:555` 用 `summary`；`test/context_test.dart:288-294` 用 `platform/summary/wrap/degradedReason/available`；`bootstrap.dart:140` 调 `Sandbox.detect()`。`mechanism` 仅内部 summary 使用，但作为公开字段属合理模型 | 保留 | 无 |

## 2. 复杂代码与八类模式命中

实测指标命令：逐文件行数见上；函数起止行为人工核对（`_handle` 51-171 = 121 行；`detect` 39-115 = 77 行；`run` 25-49 = 25 行；`_onPath` 24-35 = 12 行）；分支数按 `if/else if/case/&&/||/?:/catch` 计数。

| # | 位置（文件:起止行） | 指标 | 实测数值 | 模式（多余抽象/绕路逻辑/布尔开关/隐式状态/过度泛化/重复实现/死分支/命名背离） | 重构建议 | 优先级 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `lib/src/acp/acp_server.dart:51-171` `AcpServer._handle` | 函数长度 / 圈复杂度 / 嵌套深度 / 参数 | 121 行（阈值 50，超 2.4×）；圈复杂度约 16（阈值 10）；嵌套约 6 层（try→switch→case→listen 闭包→if→if，阈值 3）；参数 2（含已死 `notify`） | 多余抽象 + 绕路逻辑 + 隐式状态 | 按方法拆分为 `_handleInitialize` / `_handleSessionNew` / `_handleSessionPrompt` / `_handleCancel`，把 `session/prompt` 的事件转发抽成 `_forwardEvent(sid, event)` 独立函数 | P1 |
| 2 | `lib/src/acp/acp_server.dart:109-150` `session/prompt` 内 4 处 `session/update` 通知 | 重复实现 | 4 次手写同样的 `{'jsonrpc':'2.0','method':'session/update','params':{'sessionId':sid,'update':{...}}}` 外壳（109-119、125-137、139-150，加 111 行同形） | 重复实现 | 加 `void _notifyUpdate(String sid, Map<String, dynamic> update)` 统一外壳 | P2 |
| 3 | `lib/src/acp/acp_server.dart:92-96, 158-162, 165-169` 错误响应 | 重复实现 + 死代码联动 | 3 处手写 `{'jsonrpc':'2.0','id':id,'error':{'code':...,'message':...}}`，而 22 行已有未使用的 `sendError` | 重复实现 | 统一改调 `sendError(id, code, message)`（见第 1 节 #1） | P2 |
| 4 | `lib/src/acp/acp_server.dart:153-155` `await Future.delayed(20ms)` 后取消事件订阅 | 绕路逻辑 / 隐式状态 | 固定 20ms 睡眠等待流式事件排空，违反「无固定延时」规范；事件订阅与 `submit` 完成之间无确定性屏障，慢事件会丢通知或在取消后丢失 | 绕路逻辑 + 隐式状态 | 改为在 `engine.submit` 完成后按事件队列 flush 的确定机制（例如 `await Future<void>.delayed(Duration.zero)` 多次或引入引擎的完成事件后再 cancel），至少把延时收进注释明确的常量 | P1 |
| 5 | `lib/src/acp/acp_server.dart:29` `lineSub = stdin....listen((line) async { ... await _handle(...) })` | 隐式状态 / 并发 | `listen` 回调为 `async` 且未串行化，多条 JSON-RPC 请求可并发进入 `_handle`；`_sessions` 普通 Map 无并发保护 | 隐式状态 | 用 `await for (final line in stdin...)` 或逐条 `Future` 链串行处理请求 | P2 |
| 6 | `lib/src/acp/acp_server.dart:55-61` `id == null` 时静默丢弃非 cancel 通知 | 死分支 / 隐式行为 | 无 id 且 method 非 cancel 时直接 return，无日志 | 隐式状态 | 可保留（JSON-RPC 对未知通知应忽略），加注释说明即可 | P2 |
| 7 | `lib/src/sandbox/sandbox.dart:39-115` `Sandbox.detect` | 函数长度 / 嵌套深度 | 77 行（阈值 50）；嵌套约 5 层（isLinux→if bwrap→try→if exitCode→wrap 闭包）；圈复杂度约 9 | 过度泛化（平台分支堆叠）+ 重复实现 | 拆成 `_detectMacOs()` / `_detectLinux()` / `_degraded(platform, reason)` 三个私有函数；各平台降级构造复用 `_degraded` | P2 |
| 8 | `lib/src/sandbox/sandbox.dart:57-63, 91-97, 100-106, 108-114` 四处降级 `SandboxInfo` 构造 | 重复实现 | 4 段同构 `mechanism:'none', available:false, degradedReason:..., wrap:(cmd,_)=>cmd` | 重复实现 | 抽 `SandboxInfo._degraded(platform, reason)` 工厂构造 | P2 |
| 9 | `lib/src/sandbox/sandbox.dart:30-33` `_onPath` 两个 catch 分支 | 死分支 / 重复 | `on ProcessException { return false; } on FileSystemException { return false; }` 两分支体相同 | 重复实现 | 合并为 `on Object { return false; }` 或保留并说明两类异常来源 | P2 |
| 10 | `lib/src/sandbox/sandbox.dart:48` macOS profile 中 `cwd.replaceAll('"', r'\"')` | 隐式状态 | 仅转义双引号，未处理 backslash；路径含 `\` 时 profile 字符串可能被改写（Seatbelt 字符串内 backslash 需转义） | 隐式状态 | 同时转义 `\`（先 `\` 后 `"`） | P2 |

## 3. 循环依赖与边界违规

import 图（手工 grep `^import`）：
- `acp_server.dart` → `app/bootstrap.dart`、`core/events.dart`、`core/version.dart`
- `sandbox.dart` → 仅 `dart:io`
- `app/bootstrap.dart` → `sandbox.dart` 等（不导入 acp）
- `engine.dart`、`tools/tool.dart`、`tools/background.dart` → `sandbox.dart`
- `bin/1t.dart` → `acp_server.dart`、`sandbox.dart`

| # | 依赖链 / 违规导入 | 说明 | 修复方案 |
| --- | --- | --- | --- |
| 1 | 无环 | 从 `lib/one_t_code.dart` 所有 export 出发，acp 与 sandbox 均无指向本模块的回边；`Sandbox` 为纯底层工具（仅 `dart:io`），`AcpServer` 为顶层适配器，依赖 `app/bootstrap` 与 `headless/plain.dart`、`tui/app.dart` 同级，未发现越界分层导入 | 无需修复 |
| 2 | `app/bootstrap.dart` 等 4 处对 `sandbox` 的引用属于同层工具使用 | `engine/engine.dart:20`、`tools/*` 依赖 sandbox 是预期方向；注意 `acp_server.dart` 不直接 import `engine`（经 `bootstrap` 的 `AppBundle.engine`），无需处理 | 无需修复 |

## 4. 未核查项

- 未在真实 macOS/Linux 上运行 `Sandbox.detect()` 的 `sandbox-exec`/`bwrap` 分支（当前环境为 Windows 11），wrap 闭包仅做静态与单测基本断言核对。
- `test/acp_test.dart` 依赖 mock provider 全链路，审计未重新执行完整测试套件（仅运行 `dart analyze lib/src/acp lib/src/sandbox bin/1t.dart`）。

## 5. 分片结论

- P0：0 项；P1：3 项；P2：11 项（第 1 节 3 项 + 第 2 节 8 项，无重叠）
- 关键位置：
  - `lib/src/acp/acp_server.dart:51-171` `_handle` 超长（121 行）、复杂度约 16、嵌套约 6 层（P1）
  - `lib/src/acp/acp_server.dart:154` `Future.delayed(20ms)` 时序 hack（P1）
  - `lib/src/acp/acp_server.dart:22` `sendError` 未被调用、错误响应 3 处重复手写（P1）
  - `lib/src/acp/acp_server.dart:109-150` `session/update` 外壳重复 4 次（P2）
  - `lib/src/acp/acp_server.dart:51` 死参数 `notify`；`48` 恒 null 的 `error` 字段；`18` 无注入价值的 `_sink`（P2）
  - `lib/src/acp/acp_server.dart:29` 异步 listen 未串行化，并发请求竞态风险（P2）
  - `lib/src/sandbox/sandbox.dart:39-115` `detect()` 77 行超阈值、4 处降级构造重复（P2）
  - `lib/src/sandbox/sandbox.dart:30-33` 重复 catch 分支；`48` 转义不完整（P2）
- 无循环依赖，无边界违规。
