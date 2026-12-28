# 审计分片：mcp

- 范围：lib/src/mcp/**（含 README.md，排除依赖目录、构建产物、生成代码）
- 审计人：audit-mcp
- 日期：2026-12-28

## 模块概况

- 文件数与总行数：3 个文件（`client.dart` 473 行、`oauth.dart` 380 行、`README.md` 7 行），源码共 853 行。
  - 有效代码行（`wc -l` 减空行与整行 `//` 注释，未剔除行内注释，为上限近似值）：`client.dart` 422 行（473-37-14），`oauth.dart` 340 行（380-28-12）。
  - 证据：`wc -l lib/src/mcp/*` → `7 README.md / 473 client.dart / 380 oauth.dart`；`grep -c '^\s*$'` 与 `grep -cE '^\s*//'` 逐文件统计如上。
- 入口/公开导出：
  - `lib/one_t_code.dart:32-33` 导出 `src/mcp/client.dart`、`src/mcp/oauth.dart`。
  - `client.dart` 公开符号 6 个：`McpToolInfo`(:13)、`McpConnection`(:21)、`McpStdioClient`(:63)、`McpHttpClient`(:194)、`McpToolAdapter`(:382)、`McpManager`(:412)；私有 `_toolsFromResult`(:31)、`_toolResultText`(:43)。
  - `oauth.dart` 公开符号 8 个：`OAuthToken`(:10)、`OAuthTokenStore`(:59)、`generateCodeVerifier`(:108)、`codeChallengeFor`(:115)、`OAuthConfig`(:121)、`defaultLaunchBrowser`(:153)、`OAuthClient`(:167)、`OAuthManager`(:320)；私有 `_b64UrlNoPad`(:106)。
  - 唯一跨模块消费者：`lib/src/app/bootstrap.dart:16` `import '../mcp/client.dart';`，使用 `McpManager`（:27、:111、:120 `McpManager.connectAll`、:121 `discoverTools`、:47 `close`）。
  - 测试引用：`test/mcp_test.dart`（50 行，`McpManager.connectAll`、`discoverTools`）、`test/features_test.dart:503,523-525`（`McpHttpClient`、`McpManager`）、`test/oauth_sixel_test.dart`（`OAuthTokenStore`、`OAuthToken`、`generateCodeVerifier`、`codeChallengeFor`、`McpHttpClient`）。`bin/`、`tool/` 无直接引用（`grep -rn "Mcp\|OAuth" bin tool` 无命中）。
- 依赖的本项目模块（import）：
  - `client.dart`（10 条 import，≤30）：`../config/settings.dart`、`../core/errors.dart`、`../core/models.dart`、`../core/version.dart`、`../providers/sse.dart`、`../tools/tool.dart`、`oauth.dart`。
  - `oauth.dart`（7 条 import，≤30）：`../context/context.dart`（`show dataHome`）、`../core/errors.dart`、`../core/sha256.dart`。

## 1. 死代码候选

| # | 文件:行号 / 符号 | 类型 | 置信度（可删/待确认/不可删） | 证据（全局搜索命令与结论） | 建议动作 | 优先级（P0/P1/P2/无） |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `lib/src/mcp/client.dart:418` `McpManager.clientFactory`（及 :428 消费点） | 未被使用的测试注入点（static 可变字段） | 待确认 | 注释称“供测试注入自定义实现”，但 `grep -rn "clientFactory" . --include=*.dart --exclude-dir=.dart_tool` 仅命中 `client.dart:418` 与 `client.dart:428`，`test/`、`tool/`、`bin/` 无任何赋值；三处 MCP 测试均直接走真实 `connectAll`。因符号经 `one_t_code.dart` 公开导出，仓库外可能有人赋值，故不标“可删”。 | 若确无外部使用则删除该字段与 :428 分支；若要保留为测试钩子，应补一条注入测试（如断言 factory 被调用）并在文档注明 | P2 |

核查过、确认**不是**死代码的符号：`_toolsFromResult`(:31)、`_toolResultText`(:43) 被 stdio/http 两客户端复用；`McpToolInfo`/`McpConnection`/`McpToolAdapter`/`McpStdioClient` 在 `client.dart` 内部及测试中实例化/实现；`OAuthToken.tokenType/scope/refreshToken` 在 `toJson/fromJson/refresh`(:30-55、:222-240) 读写；`OAuthTokenStore.clear` 在 :355、:374 调用；`OAuthConfig.canUseClientCredentials` 在 `oauth.dart:336` 使用；`defaultLaunchBrowser` 作为 `OAuthClient` 默认实现（:171）；`OAuthClient`/`OAuthManager` 由 `McpHttpClient` 构造器（`client.dart:215`）使用。README 描述（`client.dart` 三类客户端/适配器/管理器、`oauth.dart` OAuth 流程与 `~/.1t-code/oauth/`、配置来自 `.1t-code/mcp.json` 与 settings）与代码及 `bootstrap.dart:112-120` 一致，无过期描述。

## 2. 复杂代码与八类模式命中

| # | 位置（文件:起止行） | 指标 | 实测数值 | 模式（多余抽象/绕路逻辑/布尔开关/隐式状态/过度泛化/重复实现/死分支/命名背离） | 重构建议 | 优先级 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `lib/src/mcp/client.dart:1-473` | 文件有效代码行 | 422 行（>400 阈值，超 22 行）；10 条 import、6 个导出符号均在阈值内 | 多余抽象/文件职责偏多（stdio+HTTP+Adapter+Manager 四类聚在一个文件） | 把 `McpStdioClient` / `McpHttpClient` / `McpToolAdapter`+`McpManager` 拆成 `stdio_client.dart`、`http_client.dart`、`manager.dart`，`client.dart` 仅保留接口与公共解析函数并 re-export；或至少拆出 HTTP 客户端 | P1 |
| 2 | `lib/src/mcp/client.dart:82-140` `McpStdioClient.start` | 函数行数 / 嵌套深度 | 59 行（>50）；嵌套约 5 层（`listen` 闭包内 `try → if(id is num) → if(c != null && !c.isCompleted) → if(j['error'] != null)`，:105-118） | 隐式状态/绕路逻辑（在一处方法里完成进程启动、stderr 截断、stdout 行解析分发、exit 监听、initialize 握手） | 拆出 `_attachStdoutHandler()`、`_attachExitHandler()`，用辅助方法 `_handleLine(String)` 降低嵌套；stdout 解析提前 `return` 扁平化 | P1 |
| 3 | `lib/src/mcp/client.dart:251-302` `McpHttpClient._post` | 函数行数 / 嵌套深度 | 52 行（>50）；嵌套约 6 层（`try → if(2xx) → if(event-stream) → for → try → if(expectedId)`，:254-277） | 绕路逻辑/隐式状态（响应体解析 + OAuth 401 重试 + 会话头提取耦合；:294 捕获 `AuthError` 后空 catch 继续返回 401 状态，靠上层 `_mapStatus` 再映射为 AuthError） | 抽出 `_parseResponse(resp, text, expectedId)`；OAuth 刷新失败直接 `rethrow` 或显式返回标志，避免“吞错再重映射” | P1 |
| 4 | `lib/src/mcp/oauth.dart:243-316` `OAuthClient.authorizationCode` | 函数行数 | 74 行（>50） | 绕路逻辑（环回服务器监听 + HTML 回调处理 + 授权 URL 组装 + 换 token 全在一个方法） | 把回调请求处理抽为 `_handleCallback(HttpRequest, state, completer)`；授权 URL 组装抽为 `_buildAuthorizeUrl(...)` | P1 |
| 5 | `lib/src/mcp/oauth.dart:345-362` `OAuthManager.accessToken` 与 `:365-379` `OAuthManager.forceRefresh` | 重复实现 | 18 行 vs 15 行，刷新→保存→写缓存 / `AuthError` 清 store 逻辑两处几乎一致 | 重复实现 | 抽 `Future<OAuthToken?> _tryRefresh(OAuthToken? t)` 或统一为 `Future<String> _resolve({bool force})` | P2 |
| 6 | `lib/src/mcp/client.dart:111-113` 与 `:323-326`；`:165-169` 与 `:368-372` | 重复实现 | 两处 JSON-RPC `error` 对象映射为 `PlatformError` 的代码相同；两个客户端的 `listTools`/`callTool` 实现完全一致（各 2 行） | 重复实现 | 在 `McpConnection` 上提供 `mixin`/基类默认实现 `listTools`/`callTool`；错误映射抽 `PlatformError _rpcError(Object? err)` | P2 |
| 7 | `lib/src/mcp/oauth.dart:115-119` `codeChallengeFor` | 绕路逻辑 | `sha256Hex` 返回 64 位十六进制串，再 `for` 逐字节 `int.parse(substring, radix:16)` 还原为 bytes 后 base64url | 绕路逻辑 | `sha256.dart` 暴露 `sha256Bytes(List<int>)`（内部复用同一实现），`codeChallengeFor` 直接 `_b64UrlNoPad(sha256Bytes(utf8.encode(verifier)))` | P2 |
| 8 | `lib/src/mcp/client.dart:355` `_uri;` | 绕路逻辑 | 单独表达式语句调用 getter 仅作 URL 合法性校验，取到的值丢弃 | 绕路逻辑 | 改为 `final _ = _uri;` 或 `_validateUrl()` 显式函数；或构造器/`start` 中 `final uri = _uri;` 后传给请求 | P2 |
| 9 | `lib/src/mcp/client.dart:200-201、:225、:363-364、:376-377` | 隐式状态/布尔开关 | `_started` 与 `_stopped` 两个 bool 组合表达 空闲/运行/已停 三态（`isRunning => _started && !_stopped`） | 布尔开关/隐式状态 | 用 `enum _HttpState { idle, running, stopped }` 单字段替代两布尔 | P2 |
| 10 | `lib/src/mcp/oauth.dart:129-137` `OAuthConfig` 构造器（7 参）、`:16-22` `OAuthToken` 构造器（5 参）、`client.dart:206-212` `McpHttpClient` 构造器（5 参） | 参数个数 | 7 / 5 / 5，均 >4 阈值 | 过度泛化（`OAuthConfig` 同时承载配置与 `interactive` 运行参数；`McpHttpClient` 同时接收测试注入的 `oauthStore`/`launchBrowser`） | `OAuthConfig.fromJson` 合并 `interactive`；测试注入项改为可选命名对象 `McpHttpTestOverrides` 或拆工厂 `McpHttpClient.forTest` | P2 |
| 11 | `lib/src/mcp/oauth.dart:336-338` `_obtain` | 死分支/隐式状态（行为待确认） | `config.canUseClientCredentials \|\| !config.interactive ? clientCredentials() : authorizationCode()`：当配置了 `authorizationUrl` 但 `interactive=false` 时静默走 client_credentials，可能与服务器能力不匹配 | 布尔开关/死分支风险 | 明确策略：`interactive == false` 且存在 `authorizationUrl` 时抛出配置错误或记录告警，而非静默改走另一种授权流 | P2 |
| 12 | `lib/src/mcp/oauth.dart:250` | 重复实现（轻微） | `List<int>.generate(16, (_) => Random.secure().nextInt(256))` 每次迭代重建 `Random.secure()`，与 `generateCodeVerifier`(:109) 风格不一致 | 重复实现/绕路逻辑 | 复用同一个 `Random.secure()` 实例（或抽 `_randomBytes(int n)` 供 generator 与 state 共用） | P2 |

阈值核查通过项：`oauth.dart` 有效代码 340 行 ≤400；两文件 import 数 10 / 7 ≤30；导出符号 6 / 8 ≤15；其余函数（`_toolsFromResult` 10 行、`_toolResultText` 17 行、`McpStdioClient.request` 16 行、`McpHttpClient._headers` 14 行、`_mapStatus` 7 行、`McpHttpClient.request` 23 行、`McpManager.connectAll` 28 行、`discoverTools` 14 行、`OAuthClient._postToken` 36 行、`OAuthTokenStore` 各方法 ≤13 行）均在 50 行内。

## 3. 循环依赖与边界违规

| # | 依赖链 / 违规导入 | 说明 | 修复方案 |
| --- | --- | --- | --- |
| 1 | 无循环依赖 | `grep -rn "mcp/" lib bin test tool` 仅见 `lib/one_t_code.dart:32-33`（导出）和 `lib/src/app/bootstrap.dart:16`（导入）；反向检查 `client.dart` 的依赖文件 `config/settings.dart`、`core/errors.dart`、`core/models.dart`、`core/version.dart`、`providers/sse.dart`、`tools/tool.dart`、`oauth.dart` 以及 `oauth.dart` 依赖的 `context/context.dart`、`core/sha256.dart` 的 import 头部（逐文件 `grep -n "^import"`）均不含 `mcp`；`client.dart → oauth.dart` 单向，无环 | 无需修复 |
| 2 | `lib/src/mcp/client.dart:10` `import '../tools/tool.dart'`（`McpToolAdapter extends BaseTool`，:382） | 边界提示：传输层直接依赖工具抽象层并把远端工具包装为 `BaseTool`，使 `mcp` 同时承担“客户端协议”和“工具适配”两种职责（也是 #2-1 文件超行的原因之一）；无环，仅分层耦合 | 可接受现状；若拆分文件，将 `McpToolAdapter` 迁至 `tools/` 或保留在 `manager.dart` 并注明这是 mcp 对 tools 的单向依赖 |
| 3 | `lib/src/mcp/oauth.dart:6` `import '../context/context.dart' show dataHome;` | 边界提示：OAuth 持久化仅为一个路径常量依赖整个 `context` 模块（`context` 含有提示词/记忆/规则，职责较重）；无环 | 可将 `dataHome` 下沉到 `config` 或新增轻量 `core/paths.dart`，或由 `OAuthTokenStore` 构造器注入路径（已支持 `dir` 入参，:61） |
| 4 | `AGENTS.md:30` 分层清单未列出 `mcp` | 文档缺口：分层规则只列 core/config/context/engine/providers/tools/permissions/sessions/extensions/tui/update/i18n，未说明 `mcp` 归属与允许依赖方向 | 在 `AGENTS.md` 分层补充 `mcp`（MCP 传输客户端、工具适配与 OAuth），并注明可依赖 core/config/providers/tools |

## 4. 未核查项

- 未运行 `dart analyze` / `dart test`（分片任务只读静态审计，不执行构建与测试）。
- 未核查仓库外消费者对 barrel 公开符号（含 `McpManager.clientFactory`、`OAuthClient` 等）的使用情况，相关死代码结论标为“待确认”。
- 未做运行时性能与并发行为验证（如 `_post` 每次新建 `HttpClient` 的连接复用成本、stdio 并发请求的乱序/超时内存增长）。

## 5. 分片结论

- P0：0 项；P1：4 项；P2：12 项
- 关键位置：
  - P1：`lib/src/mcp/client.dart:1-473`（有效代码 422 行 >400，四类客户端聚于一文件）；`lib/src/mcp/client.dart:82-140`（`McpStdioClient.start` 59 行、嵌套 5）；`lib/src/mcp/client.dart:251-302`（`McpHttpClient._post` 52 行、嵌套 6）；`lib/src/mcp/oauth.dart:243-316`（`authorizationCode` 74 行）。
  - P2 重点：`lib/src/mcp/client.dart:418` `clientFactory` 全仓无赋值（待确认）；`lib/src/mcp/oauth.dart:345-379` `accessToken`/`forceRefresh` 重复实现；`lib/src/mcp/oauth.dart:115-119` `codeChallengeFor` 十六进制往返绕路；`lib/src/mcp/client.dart:200-201` `_started`/`_stopped` 双布尔隐式三态；`lib/src/mcp/client.dart:355` 裸 `_uri;` 语句；三个构造器参数 5/7/5 超阈值；`lib/src/mcp/oauth.dart:336` 非交互模式静默切换授权流的可疑分支。
  - 无循环依赖；边界提示：`mcp` 依赖 `tools/tool.dart` 与 `context/context.dart`（仅取 `dataHome`），`AGENTS.md:30` 分层未列 `mcp`。
