# dialogs（弹层与首次引导）

## 职责

实现 GUI 的模态弹层与首次运行引导：权限确认、askUser 提问（含子代理权限变体）、信息弹窗、模型选择、会话恢复，以及三步 Onboarding 页面。弹层统一使用本目录 `_dialog_shell.dart` 的 `DialogShell`（raised 卡片、r20、hairline、shadowLg、图标头部、右对齐按钮、Esc、Tab 闭环、关闭回焦触发元素，经 `ui/shared` 的 `showAppDialog` 展示），按钮与状态药丸复用 `ui/shared` 的 `AppButton` / `StatusBadge`，视觉只用 `context.tokens` 表达。

## 边界

- 可依赖：`package:material_ui/material_ui.dart`、`application/application.dart`（经其转出口的端口 DTO：`PermissionRequestView`、`AskUserPrompt`、`AskUserKind`、`SessionSummary`、`ModelOption`、`CredentialStatus` 等）、`domain/domain.dart`、`ui/theme/theme.dart`、`ui/shared/shared.dart`、`l10n.dart`。
- 不可依赖：`infrastructure/`（不再直接导入 `engine_gateway.dart`）、`package:one_t_code`（根包）、其他 feature 目录（`shell` 等由外壳组合）。
- 不持有全局状态；只读 DTO/控制器，写操作全部经构造注入的回调。

## 公开接口

- `permission_dialog.dart` → `PermissionDialog(request, onAnswer, currentIndex, queueLength)`、`PermissionAnswerCallback`
- `question_dialog.dart` → `QuestionDialog(prompt, onAnswer)`、`QuestionAnswerCallback`
- `info_dialog.dart` → `InfoDialog(report, onRetry, isLoading, error)`
- `model_picker_dialog.dart` → `ModelPickerDialog(loadModels, onSelect, currentModel)`
- `resume_picker_dialog.dart` → `ResumePickerDialog(sessions, onSelect, onNew, onFork)`
- `onboarding_screen.dart` → `OnboardingScreen(onSubmit, onSkip, checkCredential)`、`OnboardingDraft`、`OnboardingProvider`
- `_dialog_common.dart`（私有辅助）→ `describeDialogError`、`dialogToneColors`、`dialogInputDecoration`、`DialogIconButton`、`DialogSkeleton`、`DialogErrorBanner`
- `_dialog_shell.dart`（私有外壳）→ `DialogShell`（图标头部/队列槽位/`headerAction`/`footerLeading`/`maxWidth`/`scrollable`/`onEscape`）
- `_permission_parts.dart`（`part of permission_dialog.dart`）→ 可折叠脱敏参数摘要 `_InputSummary`
- `_onboarding_model.dart`（`part of onboarding_screen.dart`）→ `OnboardingProvider`、`OnboardingDraft` 与提供方映射辅助函数
- `_onboarding_hero.dart`（`part of onboarding_screen.dart` 私有部件）→ 左侧 hero 面板（字标/标题/定位句/要点/版本）与数字圆点连线步骤条
- `_onboarding_parts.dart`（`part of onboarding_screen.dart` 私有部件）→ 底部按钮、字段标签与错误、2×2 Provider 卡片、Key 显隐切换、凭据检测行
- `_onboarding_steps.dart`（`part of onboarding_screen.dart` 私有扩展）→ 三步内容构建（Provider 网格、模型/Base URL、API Key）
- `_model_parts.dart`（`part of model_picker_dialog.dart`）→ 模型选项行（44 高、r10、当前徽标）
- `_resume_parts.dart`（`part of resume_picker_dialog.dart`）→ 会话行（标题、相对时间 tooltip 绝对时间、模型、事件数、当前徽标）

## 运行与测试

```bash
export PATH="/d/DevTool/flutter/bin:$PATH"
cd gui
flutter analyze lib/src/ui/features/dialogs test/ui/dialogs_test.dart test/ui/onboarding_test.dart
flutter test test/ui/dialogs_test.dart test/ui/onboarding_test.dart \
  test/ui/permission_dialog_test.dart test/ui/model_picker_test.dart \
  test/ui/resume_picker_test.dart test/ui/info_dialog_test.dart
```
