# GUI 文档索引

本目录收录 1t-code 桌面 GUI（`gui/`）的设计稿、架构决策记录与评审材料。项目介绍见 [gui/README.md](../README.md)。

## 设计稿（`design/`）

按“架构契约 + 各界面规格”组织；冻结后实现按稿落地，冲突裁决见 `architecture.md` 开头的冲突裁决条款。

| 文档 | 范围 |
| --- | --- |
| [architecture.md](design/architecture.md) | 冻结架构契约 v1：目标/非目标、技术基线、分层与 import 规则、目录与文件契约、核心接口（domain / gateway / controllers / components）、关键流程、规模阈值、测试战略、i18n 命名空间与最小 key 清单、无障碍强制点、已知限制 |
| [tokens.md](design/tokens.md) | 设计令牌：W3C DTCG 三层（primitive → semantic → component）、亮/暗语义色表、标尺、组件令牌、WCAG 对比度实测检查表与验证方法 |
| [shell.md](design/shell.md) | 应用外壳与信息架构：窗口尺寸类（compact/medium/expanded）、侧栏/顶栏/检查器、交互与快捷键、确认弹窗、状态与错误呈现 |
| [chat.md](design/chat.md) | 对话区：`TranscriptItem` 模型、事件→状态迁移表、消息/思考面板/工具卡片/Markdown 渲染、滚动与选择、文案 key |
| [composer.md](design/composer.md) | 输入区：ComposerBar 行为与输入法 composing、斜杠命令面板与 18 条内置命令语义、思考强度选择器、文案 key |
| [dialogs.md](design/dialogs.md) | 弹层与会话管理：AppDialog 规范、权限弹窗、提问弹窗、信息弹窗、模型选择器、会话恢复选择器、首次引导 |
| [orchestrator.md](design/orchestrator.md) | Orchestrator 面板、待办与用量：子代理事件推导、`AgentCardView`/`OrchestratorView` 映射、顶部标签、Todos/Stats 面板 |
| [a11y-i18n.md](design/a11y-i18n.md) | 可访问性（WCAG 2.2 AA）、国际化、组件状态矩阵与验收清单（含人工走查清单是否已执行的说明） |

## 架构决策记录（`adr/`）

| 文档 | 结论 |
| --- | --- |
| [0001-flutter-desktop-gui.md](adr/0001-flutter-desktop-gui.md) | 采用 Flutter 3.50.4 Windows 桌面 + `material_ui ^1.14.0`（Material 3 Expressive）+ 内置 `ChangeNotifier`；否决 Win32 FFI 自绘、WebView/Tauri/Electron 壳、第三方状态库等方案 |

仓库根的通用 ADR 模板位于 `docs/adr/0000-template.md`。

## 评审（`review/`）

当前无 `review/` 目录。若后续评审产出报告，将置于 `gui/docs/review-*.md` 或 `gui/docs/review/` 并在本索引登记。

## 设计令牌源文件

- 源文件位置：[design/tokens.json](../design/tokens.json)（仓库内 `gui/design/tokens.json`），W3C DTCG 2025.10 格式，三层 `primitive → semantic → component`，亮/暗主题映射在顶层 `themes.light` / `themes.dark`。
- 消费方：`gui/lib/src/ui/theme/app_tokens.dart` 将 semantic/component 令牌编译为 `AppTokens`（`ThemeExtension`）；组件只消费语义令牌，不直引 primitive（由 `gui/test/architecture_layers_test.dart` 与 `gui/test/theme/app_tokens_test.dart` 扫描）。
- **校验方法**（`gui/` 下执行）：
  - `flutter test test/theme/app_tokens_test.dart`：解析 `docs/design/tokens.md` 的语义色表与标尺表，校验 `AppTokens` 字段齐全、亮/暗 hex、overlay alpha、圆角/字号/字重/动效/断点/控件/图标/z 层级一致，以及无 primitive 直引。
  - `flutter test test/theme/contrast_test.dart`：校验亮/暗/高对比主题下正文对背景 ≥4.5:1、大文本与非文本（边框、焦点环、状态色）≥3:1。
  - 结构校验（见 `tokens.md` §4）：JSON 合法、`component.*` 全部为别名且不指向 `color.primitive.*`、`themes.light` / `themes.dark` 与 `color.semantic` 键集合完全一致。

## 关联文档

- [gui/README.md](../README.md)：定位、特性、架构总览、构建运行与快捷键。
- [docs/audit-report.md](../../docs/audit-report.md)：本轮 modern-2026 项目审计报告（根包）。
- [docs/implementation-plan.md](../../docs/implementation-plan.md)：实施进展记录（§14.30 为本轮 GUI 与审计记录）。
- [docs/tech-debt.md](../../docs/tech-debt.md)：技术债登记。
