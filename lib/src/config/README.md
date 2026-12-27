# config

配置与凭据的读写，全部使用 `.1t-code` 目录。

- `settings.dart`：`Settings` 分层加载（用户 `~/.1t-code/settings.json` → 项目 `.1t-code/settings.json` → 本地 `settings.local.json` → 环境变量），权限规则持久化到项目 `.1t-code/settings.local.json`。
- `credentials.dart`：`CredentialStore` 本地凭据文件 `~/.1t-code/credentials.json`，环境变量始终优先。
- `mcp_config.dart`：解析项目 `.1t-code/mcp.json` 标准 MCP 配置（`mcpServers` 下的 stdio/http 服务器），返回配置与告警。
