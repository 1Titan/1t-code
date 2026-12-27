# app

应用装配与首次运行引导。

- `bootstrap.dart`：`bootstrap()` 组装一次会话所需的全部依赖（Settings、provider、工具、MCP、skills、命令、记忆、权限、沙箱、hooks、Store、Engine），并恢复历史会话；返回 `AppBundle`（`dispose()` 统一释放）。
- `onboarding.dart`：`runSetupWizard()` 首次运行配置向导，分步完成提供方/模型/API Key 设置并写入 `~/.1t-code/settings.json` 与 `credentials.json`。
