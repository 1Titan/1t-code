# permissions

权限规则引擎：决定工具调用是放行、询问还是拒绝。

- `permissions.dart`：`PermissionRule`（`tool(pattern)`，支持 allow/ask/deny）、`PermissionEngine.evaluate`（deny 优先、plan 只读、危险命令强制询问、工作区边界与越界写入、auto/acceptEdits/bypass 策略）；`PermissionDecision.modelNote` 透传模型 description。
- 路径解析 `resolvePath` 也在此模块，供工具与沙箱复用。
