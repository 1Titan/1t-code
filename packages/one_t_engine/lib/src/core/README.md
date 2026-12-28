# core

与界面、provider 无关的核心模型与工具。

- `models.dart`：消息/内容块、工具契约（`ToolSpec`、`ToolResult`）、`ModelRequest`/`ModelEvent`、`ModelProvider` 端口、`CancelToken`、`TokenUsage`。
- `events.dart` / `state.dart`：事件类型常量、权限模式、`AgentEvent` 与 `SessionState` 纯函数 reducer。
- `thinking.dart`：思考强度挡位（off/low/medium/high/max）与各 provider 的真实 JSON 映射。
- `errors.dart`、`redact.dart`、`sha256.dart`、`logger.dart`：错误模型、日志脱敏、纯 Dart SHA-256、结构化日志。
