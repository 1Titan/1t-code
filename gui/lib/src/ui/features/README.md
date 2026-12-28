# features（功能域）

## 职责

按界面功能域组织 widget：`shell`（外壳组合、导航、顶部栏、检查器、命令面板）、`chat`（对话区）、`composer`（输入区）、`dialogs`（模态弹层与首次引导）、`sessions`（会话列表与抽屉）、`orchestrator`（子代理/待办/用量面板）、`settings`（设置页）。feature 只负责渲染与交互，把业务动作委托给注入的回调或 `application` 层控制器。

## 边界（可/不可依赖）

- 可依赖：`package:material_ui/material_ui.dart`、`application/application.dart`、`domain/domain.dart`、`l10n.dart`、`ui/theme/theme.dart`、`ui/shared/shared.dart`、`flutter/services.dart`、`flutter/semantics.dart`。
- 不可依赖：`infrastructure/**`、`package:one_t_code`、`package:flutter/material.dart`、`dart:io`、其他 feature 的私有 `_` 符号。
- 跨 feature 组合只允许 `shell` 导入其他 feature 的公开 widget 文件；其余 feature 之间不得互相导入（`sessions` 只被 `shell` 使用）。

## 公开接口（文件→符号）

- `shell/` → `AppShell`、`TopBar`、`SidebarNav` / `SidebarMode`、`InspectorPanel`、`CommandPaletteOverlay`、`showRequestedDialog`、`showShellConfirm`（文件清单见 `shell/README.md`）。
- `chat/` → `ChatView`、`MessageTile`、`ThinkingPanel`。
- `composer/` → `ComposerBar`、`SlashPalette`、`ThinkingSelector`。
- `dialogs/` → `PermissionDialog`、`QuestionDialog`、`InfoDialog`、`ModelPickerDialog`、`ResumePickerDialog`、`OnboardingScreen`、`OnboardingDraft`。
- `sessions/` → `SessionList`、`SessionDrawer`。
- `orchestrator/` → `OrchestratorPanel`、`TodosPanel`、`StatsPanel`。
- `settings/` → `SettingsPage`。

## 实现约定

- 每个目录一个 `README.md` 登记职责、边界、公开接口与测试命令；新增非私有文件必须同步登记。
- 所有视觉取值来自 `context.tokens`，文案来自 `tr('gui.*')`；按钮为动词短语，错误文案包含「发生了什么 + 原因 + 下一步」。
- 弹层使用 `ui/shared` 的 `AppDialog` / `showAppDialog`；`shell` 通过 `shell_dialogs.dart` 把控制器的 `ChatDialogRequest` 映射为对应弹窗。
- 单文件有效代码 ≤ 400 行，过长时拆为同目录辅助文件或 `part`。

## 运行与测试命令

```bash
export PATH="/d/DevTool/flutter/bin:$PATH"
cd gui
flutter analyze lib/src/ui/features test/ui
flutter test test/ui
dart format --output=none --set-exit-if-changed lib/src/ui/features test/ui
```
