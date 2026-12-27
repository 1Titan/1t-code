# acp

Agent Client Protocol（JSON-RPC over stdio）服务端，供 Zed / JetBrains 等编辑器把 1t-code 作为外部 agent 调用。

- `acp_server.dart`：`initialize`、`session/new`、`session/prompt`、`session/cancel` 等方法，复用 `Engine` 与事件流并转换成 ACP `session/update` 通知。
- 入口：`1t acp --cwd <目录>`。
