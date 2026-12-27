# engine

agent 主循环：把用户消息驱动为模型-工具多轮执行，并产出事件流。

- `engine.dart`：`Engine` 与 `EngineOptions`；串行 `submit` 队列、权限询问挂起/应答、重试与取消、自动压缩、子代理（含 worktree 隔离）、后台任务、思考挡位切换、每轮结束静默更新记忆。
- 对外只通过 `events` 流与 `state` 投影暴露状态；系统提示词每次请求前刷新项目指令。
