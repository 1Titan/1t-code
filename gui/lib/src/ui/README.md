# ui（界面层）

## 职责

GUI 的 Flutter 表现层，按 `theme/`（设计令牌与 `ThemeData`）、`shared/`（与业务无关的通用组件）与 `features/`（按功能域拆分的页面与弹层）三部分组织。所有颜色、间距、圆角、字号与动效取 `context.tokens` 语义令牌，所有文案经 `l10n.dart` 的 `tr('gui.*')`；不直接持有引擎或基础设施实现。

## 边界（可/不可依赖）

- 可依赖：`package:material_ui/material_ui.dart`、`application/application.dart`（控制器与转出口 DTO）、`domain/domain.dart`、`l10n.dart`、同层桶文件（`theme/theme.dart`、`shared/shared.dart`）与 `features/` 公开 widget 文件（仅 `shell` 组合层跨 feature 组合）。
- 不可依赖：`infrastructure/**`（不得直接 import `engine_gateway.dart`，需要 DTO 时从 `application.dart` 获取）、`package:one_t_code`、`domain/**` 内部实现细节（只经 `domain.dart`）、`package:flutter/material.dart`（统一使用 `material_ui`）。
- 不定义全局可变状态、单例 service locator；控制器与回调经构造函数注入，根作用域 `AppScope`（`app.dart`）仅用于把 `AppController` 传入子树。

## 公开接口（文件→符号）

- `theme/theme.dart` → `AppTheme`（`light`/`dark`/`highContrastLight`/`highContrastDark`/`themeFor`）、`AppTokens` 与 `BuildContext.tokens` 扩展。
- `shared/shared.dart` → `AppButton`、`AppDialog` / `ConfirmDialog` / `showAppDialog`、`StatusBadge`、`SurfaceCard`、`LoadingState` / `EmptyState` / `ErrorState` / `PartialFailureBanner`、`FocusRing` / `FocusableAction`、`CodeBlock`、`MarkdownView`、`ToolCard`。
- `features/shell/` → `AppShell` 及顶部栏、导航、检查器、命令面板、弹层挂载辅助（见该目录 README）。
- `features/chat/` → `ChatView`、`MessageTile`、`ThinkingPanel`。
- `features/composer/` → `ComposerBar`、`SlashPalette`、`ThinkingSelector`。
- `features/dialogs/` → `PermissionDialog`、`QuestionDialog`、`InfoDialog`、`ModelPickerDialog`、`ResumePickerDialog`、`OnboardingScreen`。
- `features/sessions/` → `SessionList`、`SessionDrawer`。
- `features/orchestrator/` → `OrchestratorPanel`、`TodosPanel`、`StatsPanel`。
- `features/settings/` → `SettingsPage`。

## 实现约定

- 对话框遵循 `a11y-i18n.md` §1：打开移入焦点、Tab 闭环、Esc 关闭、关闭后焦点回到触发元素；`disableAnimations` 时动效归零，`textScaler 2.0` 下不溢出。
- v3 外壳与列表去卡片化（`redesign-v3.md`）：侧栏 264 底色 + 右侧 1px `borderHairline`、顶栏 52 扁平按钮、检查器 `min(30%, 320)` 扁平下划线页签、命令面板宽 `min(0.62w, 600)` 圆角 14 + `shadowLg` 无描边、会话行无卡片 + 左 2px 主色竖条；启动错误页标题用 `gui.app.bootError.title`。
- 高对比模式由 `app.dart` 的 `MaterialApp.builder` 依据 `MediaQuery.highContrastOf` 切换到 `AppTheme.highContrastLight/Dark()`。
- 每个 feature 目录的私有辅助文件以 `_` 前缀或 `part` 组织，新增公开文件须登记到对应 README。

## 运行与测试命令

```bash
export PATH="/d/DevTool/flutter/bin:$PATH"
cd gui
flutter analyze lib/src/ui test/ui
flutter test test/ui
dart format --output=none --set-exit-if-changed lib/src/ui test/ui
```
