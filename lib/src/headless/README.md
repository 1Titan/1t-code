# headless

无 TUI 的运行模式，复用同一 `Engine` 与事件流。

- `exec.dart`：`runHeadless` 单次任务执行，支持 `text`/`json` 输出与超时、退出码 0/1/2/3，可 `--resume` 续接会话。
- `plain.dart`：`runPlainRepl` 线性 REPL（`--plain`），无光标控制与备用屏，支持基础命令、权限 y/n 询问与 skill 命令。
