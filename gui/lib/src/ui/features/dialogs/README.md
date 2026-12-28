# dialogs（弹层与首次引导）

## 职责

实现 GUI 的模态弹层与首次运行引导：权限确认、askUser 提问（含子代理权限变体）、信息弹窗、模型选择、会话恢复，以及三步 Onboarding 页面。

v3 视觉约定：

- 弹层统一使用本目录 `_dialog_shell.dart` 的 `DialogShell`：`surfaceRaised` + `radiusXl`(20) + `shadowLg`（无描边，高对比主题为 `borderOverlay` 2px 且零阴影）；头部标题 18/26 w600 + 一行 meta 12 muted，图标 20 内联无圆底；底部按钮右对齐（`AppButton` medium 36 高 r10，每层 ≤1 个实心主按钮）；保留 Esc、Tab 闭环、`scopesRoute` 语义与 `showAppDialog` 回焦。
- 弹层内部为行式列表（无嵌套 `SurfaceCard`/描边药丸）：行高 44–52、hover `rowHover`、选中/当前 `rowSelected` + 左 2px `primary` 竖条 + `gui.shared.current` 微标签，hairline 分隔；搜索/输入框 40 高 r8（`inputBg` / `inputBorder`，聚焦 2px `inputBorderFocus`）；空/错/加载态无卡。
- 权限风险提示为左侧 2px 色条 + 图标 + 风险级别与 hint 文本；参数摘要为无边框折叠 + `codeBackground` 区块；队列序号为 meta 文本 `1 / N`。
- 引导页 0 卡片：整页 `canvas`，顶部字标 + 跳过，底部版本 micro；单列居中 `maxWidth 560`（窄屏自适应单列）；步骤条细线 + 20px 数字圆点（当前 `primary`、完成对勾、未完成 `stepInactive`）；标题 24 w600 + 副标题 13 muted；Provider 为单选行列表（行高 52、radio + 名称/desc、hairline 分隔、选中 `rowSelected` + 左 2px 竖条、↑↓/Tab/Enter/Space）；输入框 40 高 r8；底部按钮右对齐（上一步 ghost + 下一步/完成唯一实心主按钮）。
- 字体等宽统一 `AppTokens.fontMono.first` + `fontMono.skip(1)` fallback；数字使用 `AppTokens.tabularFeatures`；颜色只用 `context.tokens`。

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
- `_dialog_common.dart`（私有辅助）→ 行/输入框常量（`kDialogRowRadius`、`kDialogRowHeight`、`kDialogFieldHeight`）、`describeDialogError`、`dialogToneColors`、`dialogInputDecoration`、`DialogIconButton`、`DialogSkeleton`、`DialogErrorBanner`
- `_dialog_shell.dart`（私有外壳）→ `DialogShell`（内联图标头部/队列槽位/`headerAction`/`footerLeading`/`maxWidth`/`scrollable`/`onEscape`）
- `_permission_parts.dart`（`part of permission_dialog.dart`）→ `_riskInfo`、Esc 提示、可折叠脱敏参数摘要 `_InputSummary`
- `_onboarding_model.dart`（`part of onboarding_screen.dart`）→ `OnboardingProvider`、`OnboardingDraft` 与提供方映射辅助函数
- `_onboarding_hero.dart`（`part of onboarding_screen.dart` 私有部件）→ 顶部字标/跳过栏、版本 micro、细线数字步骤条
- `_onboarding_parts.dart`（`part of onboarding_screen.dart` 私有部件）→ 右对齐底部按钮、字段标签与错误、Provider 单选行、Key 显隐切换、凭据检测行
- `_onboarding_steps.dart`（`part of onboarding_screen.dart` 私有扩展）→ 三步内容构建（Provider 单选行列表、模型/Base URL、API Key）
- `_model_parts.dart`（`part of model_picker_dialog.dart`）→ 模型选项行（48 高、hover/selected、当前微标签）、当前模型行与搜索/手动输入字段构建扩展
- `_resume_parts.dart`（`part of resume_picker_dialog.dart`）→ 会话行（52 高、标题、相对时间 · 模型 · 事件数 meta、当前微标签）

## 运行与测试

```bash
export PATH="/d/DevTool/flutter/bin:$PATH"
cd gui
flutter analyze lib/src/ui/features/dialogs test/ui/dialogs_test.dart test/ui/onboarding_test.dart
flutter test test/ui/dialogs_test.dart test/ui/onboarding_test.dart \
  test/ui/permission_dialog_test.dart test/ui/model_picker_test.dart \
  test/ui/resume_picker_test.dart test/ui/info_dialog_test.dart
```
