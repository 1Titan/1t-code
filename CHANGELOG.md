# Changelog

本文件记录 1t-code 的重要变更，格式遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)，版本号遵循 [Semantic Versioning](https://semver.org/lang/zh-CN/)。

## [Unreleased]

### Added

- Flutter 桌面 GUI 包 `gui/`（包名 `one_t_code_gui`，feat(gui)）：Dart/Flutter 3.50.4 自绘原生 Windows 桌面界面，**无 HTML/JS/WebView**；按 `ui → application → domain ← infrastructure` 分层，经唯一端口 `infrastructure/engine_gateway.dart` 复用根包 `package:one_t_code` 的引擎、事件流、会话存储与配置；含 W3C DTCG 设计令牌（亮/暗/高对比主题）、中英双语、键盘可达与无障碍、Orchestrator 子代理面板、设置校验与首次引导。依赖仅 `flutter`、`material_ui ^1.14.0`、`package:one_t_code`（本地路径）；架构决策见 `gui/docs/adr/0001-flutter-desktop-gui.md`；仓库工程配置与 ADR 路径说明见 `gui/README.md`
- GUI 质量门禁：`gui/analysis_options.yaml` 启用 `strict-casts` 与严格错误级别；`gui/tool/check_coverage.dart` 解析 `gui/coverage/lcov.info`（总体行覆盖 ≥70%、domain+application 核心层 ≥85%），已接入 `.github/workflows/ci.yml` 的 `gui` job 与 `Makefile` 的 `gui-test`/`verify-gui`；`gui/test/ui/a11y_test.dart` 覆盖对话页、设置页、确认对话框的对比度/点击目标/语义与 200% 缩放断言
- 根包新增 `lib/src/i18n/gui_messages.dart`（`gui.*` 中英文文案）与 `test/i18n_gui_test.dart`
- 仓库级标准配置：`.editorconfig`、`.env.example`、`analysis_options.yaml`（`strict-casts` 与零告警 lint 规则集）、`Makefile`、`lefthook.yml`
- GitHub 配置：`.github/workflows/ci.yml`（Dart 根包与 Flutter `gui/`）、`.github/dependabot.yml`、`.github/pull_request_template.md`、`.github/CODEOWNERS`、`.github/ISSUE_TEMPLATE/*`、`SECURITY.md`、`docs/adr/0000-template.md`

### Changed

- `.gitignore` 补充 Dart/Flutter 构建产物、环境密钥、编辑器临时文件与项目本地配置忽略项

## [0.3.0] - 2026-12-27

### Added

- Orchestrator 许愿式编程多 agent 模式：主代理/子代理/任务提示词、`DispatchTasks` 工具、隔离会话的并行工作引擎、可点击且展示实时活动的侧边栏代理卡片、子代理自动权限模式（仅删除类命令询问）以及主代理未派发子代理时的自动提醒
- 启动动画（图标、版本号、进度条）
- 通过 provider API Key 获取可用模型列表与 `/model` 选择器；`/mode orchestrator`
- `/resume` 只列出当前工作区的会话

### Changed

- 记忆更新改为后台静默执行

### Fixed

- 修复思考内容重复渲染
- 重试瞬态 TLS/网络错误

## [0.2.0] - 2026-12-27

### Changed

- `/resume` 只列出当前目录的会话
- 版本号升至 0.2.0，重新构建二进制与 `1t-setup.exe`，更新 `manifest.json`

## [0.1.0] - 2026-12-27

### Added

- 基于 Dart 3 的 TUI 优先 coding agent harness（零第三方运行时依赖）：多 provider 流式输出、思考挡位、记忆、精准编辑、MCP、i18n
- 自解压安装程序 `1t-setup.exe` 与带进度对话框的自动更新
- 自适应深色/浅色图标与 1Titan Open Source License 1.0
- 项目介绍型 README
