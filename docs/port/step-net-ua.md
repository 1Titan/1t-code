# Step net-ua-brand：网络层与代理包用户可见身份 → 1t-code

范围：`lib/network/**`、`packages/bao_agent/**`。仅替换用户/外部可见的产品显示名与客户端标识为 `1t-code`；Dart 包名、import、类名、协议字段名、环境变量名、内部路径与 `~/.claude` 兼容逻辑全部保留。

## 改动清单

- `packages/bao_agent/lib/src/api/anthropic_client.dart`：`ApiConfig.userAgent` 默认值 `baocode-agent` → `1t-code-agent`。
- `packages/bao_agent/lib/src/engine/session.dart`
  - `EngineOptions.productName` 默认值及 `fromJson` 回退 `BaoCode` → `1t-code`。
  - `MissingCredentials.message` 中 `BaoCode's settings` → `1t-code's settings`。
  - 请求 User-Agent `baocode-agent/1.0 (dart)` → `1t-code-agent/1.0 (dart)`。
  - PR 归属行 `🤖 Generated with [${productName}](https://baocode.dev)` → `🤖 Generated with ${productName}`（去掉 baocode.dev 链接）。
- `packages/bao_agent/lib/src/engine/agent_loop.dart`：鉴权失败提示 `provider set up in BaoCode` → `provider set up in 1t-code`。
- `packages/bao_agent/lib/src/mcp/mcp_bridge.dart`：MCP `clientInfo.name` 默认值 `baocode-mcp-bridge` → `1t-code-mcp-bridge`。
- `packages/bao_agent/lib/src/mcp/mcp_manager.dart`：MCP `clientInfo.name` `baocode-agent` → `1t-code-agent`。
- `packages/bao_agent/lib/src/mcp/oauth.dart`：OAuth 动态注册 `client_name` `BaoCode` → `1t-code`；本地回调页文案 `return to BaoCode` → `return to 1t-code`。
- `packages/bao_agent/lib/src/prompts/system_prompt.dart`：`defaultCoreSystemPrompt` 默认 `productName` `BaoCode` → `1t-code`。
- `packages/bao_agent/lib/src/tools/web_tools.dart`：网页抓取 User-Agent `Mozilla/5.0 (compatible; BaoCode-Agent/1.0; +https://baocode.dev)` → `Mozilla/5.0 (compatible; 1t-code-Agent/1.0)`。
- `packages/bao_agent/lib/src/engine/context.dart`、`packages/bao_agent/lib/src/util/processes.dart`：模型可见 shell 描述 `BaoCode Bash` → `1t-code Bash`。
- `packages/bao_agent/test/engine/request_test.dart`：同步断言默认身份行 `built into 1t-code.`。
- `lib/network/proxy_settings.dart`：仅注释中的 `BaoCode` → `1t-code`。

## 保留项（兼容/内部标识，未改）

- Dart 包名 `baocode` / `bao_agent` 及所有 `package:baocode`、`package:bao_agent` import。
- 环境变量名：`BAOCODE_BASH`、`BAOCODE_SHELL`、`ANTHROPIC_API_KEY`、`ANTHROPIC_AUTH_TOKEN`、`CLAUDE_CODE_ENTRYPOINT`（值 `baocode-dart` 为内部客户端标识）、`CLAUDE_CONFIG_DIR` 等。
- `packages/bao_agent/lib/src/engine/session_store.dart`：`agentVersion = 'baocode-agent-1.0'` 为 JSONL 会话格式版本标识。
- `packages/bao_agent/lib/src/mcp/mcp_bridge.dart`、`mcp_manager.dart`：OAuth token 存储文件名 `.baocode-mcp-oauth.json`（磁盘兼容路径）。
- `packages/bao_agent/lib/src/config/paths.dart` 等对 `~/.claude`、`CLAUDE_CONFIG_DIR` 的兼容读取。
- `Shell.baoBashVariable` / `chosenVariable` 常量名、`baoBash` 字段及注释；测试中 `AppData\Roaming\BaoCode\tools\bash-exe` 为安装路径约定。
- 代码注释中残留的 `BaoCode`（非用户可见；仅 `proxy_settings.dart` 注释同步）。
- 归 Claude Code 协议/格式的字段名与默认 Claude 归属行 `Co-Authored-By: Claude <noreply@anthropic.com>`。

## 校验

- `flutter analyze lib/network packages/bao_agent`：No issues found。
- `dart test`/`flutter test test/engine/request_test.dart`（packages/bao_agent）：8 条全部通过。
