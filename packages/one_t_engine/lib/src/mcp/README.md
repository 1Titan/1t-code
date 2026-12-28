# mcp

MCP（Model Context Protocol）客户端与 OAuth 支持。

- `client.dart`：`McpStdioClient`（newline-delimited JSON-RPC）、`McpHttpClient`（JSON/SSE 响应、`Mcp-Session-Id`）、`McpToolAdapter` 把远端工具包装为 `mcp__<server>__<tool>`、`McpManager` 并行连接与动态发现。
- `oauth.dart`：`OAuthClient`（client_credentials / authorization_code + PKCE / refresh）、`OAuthManager` 与 token 持久化 `~/.1t-code/oauth/`。
- 服务器配置来自 `.1t-code/mcp.json` 与 settings 的 `mcpServers`。
