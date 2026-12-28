# shell（应用外壳）

## 职责

组合全部 feature 为完整桌面工作区：按窗口宽度分 compact（<600）/ medium（600–1199）/ expanded（≥1200）三档布局，提供全局快捷键（`Shortcuts` + `Actions` + `ShortcutRegistry`）、跳转到主内容、侧栏/检查器/会话抽屉、命令面板、权限与提问弹层的声明式挂载、`ChatDialogRequest` 弹层分发、部分失败横幅与状态播报。数据源为 `AppController` 及其子控制器（`ChatController`、`SessionController`、`OrchestratorController`）。

## 边界（可/不可依赖）

- 可依赖：`material_ui`、`flutter/services.dart`、`flutter/semantics.dart`、`application/application.dart`、`domain/domain.dart`、`l10n.dart`、`ui/theme/theme.dart`、`ui/shared/shared.dart`，以及作为组合层导入的 `chat/`、`composer/`、`dialogs/`、`orchestrator/`、`sessions/` 公开 widget 文件。
- 不可依赖：`infrastructure/**`（仅经 `application.dart` 使用端口 DTO）、`package:one_t_code`、`dart:io`、其他 feature 的私有 `_` 符号。
- 不直接创建 `EngineGateway` / `EngineBinding`；弹层写操作全部调用控制器真实 API（`answerPermission`、`answerQuestion`、`setMode`、`setModel`、`setThinkingLevel`、`switchSession`、`newSession`、`clearTranscript` 等）。

## 公开接口（文件→符号）

| 文件 | 符号 | 说明 |
| --- | --- | --- |
| `app_shell.dart` | `AppShell({required AppController controller, String appVersion = '0.3.0'})` | 外壳根组件；三档尺寸布局（侧栏 264 / 检查器 `min(30%, 320)` / 顶栏 52）、根 Focus + `OrderedTraversalPolicy` 全局快捷键、弹层与抽屉挂载；`part 'app_shell_actions.dart'` |
| `app_shell_actions.dart` / `app_shell_layout.dart`（part） | —（`_ShellActions`、`_ShellLayout` 扩展） | 快捷键动作、弹层请求消费、新建/切换确认、停止确认、Toast、抽屉/弹层构建与焦点归还；三档布局（expanded 侧栏 264 + 检查器 `min(30%, 320)`，medium 图标轨，compact 底部导航）与主列/顶栏组合 |
| `sidebar_nav.dart` | `SidebarNav({controller, mode, actions, appVersion})`、`SidebarMode` | 导航桶组件：expanded 常驻侧栏（品牌/路径、扁平新建行、细线搜索、最近 5 条会话、待办/用量/设置、主题三态图标、连接状态），其余形态委托 rail/bar；`part 'sidebar_nav_parts.dart'`、`part 'sidebar_nav_controls.dart'` |
| `sidebar_nav_parts.dart` / `sidebar_nav_controls.dart`（part） | —（`_SidebarExpanded`、`_FlatRowButton`、`_ThemeIconButton`、`_SessionSearchField`） | 侧栏展开态私有组件：无卡片、hover `rowHover`、hairline 分隔 |
| `sidebar_common.dart` | `SidebarActions`、`sidebarThemeKey/Icon/NextTheme`、`sidebarConnection`、`sidebarConnectionLabel/Color`、`permissionModeLabel/ShortLabel`、`sidebarTodosSummary`、`sidebarStatsSummary`、`sidebarStatsTooltip`、`sidebarShortPath`、`cycleSidebarTheme` | 导航共享数据与动作集合 |
| `sidebar_rail.dart` | `SidebarRail({controller, actions, appVersion})` | medium 72px 图标轨（图标 + tooltip + 可访问标签） |
| `sidebar_bar.dart` | `SidebarBar({controller, actions})` | compact 底部导航（对话/会话/检查器/设置/主题 + 连接状态） |
| `top_bar.dart` / `top_bar_agents.dart`（part） | `TopBar(...)`、`RunState`、`AgentChip` | 52px 顶栏：标题 + 副标题、圆形 32px 停止按钮、模型/权限（`gui.permissionMode.*` 本地化短标签）/思考扁平按钮（点击打开对应弹层）、检查器 AppIconButton、Orchestrator 子代理标签 |
| `inspector_panel.dart` | `InspectorPanel({controller, onClose, onCollapse})` | 44px 头「工作台」+ 折叠/关闭按钮；扁平下划线页签（子代理 / 待办 / 用量，`IndexedStack` 保留滚动位置） |
| `command_palette.dart` / `command_palette_view.dart`（part） | `CommandPaletteOverlay({controller, onClose})`、`PaletteCategory` | Ctrl+K 覆盖层（宽 `min(0.62w, 600)`，最小 560，距顶 15%，最高 60% 视口、圆角 14 + shadowLg、无描边仅 HC 用 borderOverlay）：内置/自定义命令、会话、模型分组；行高 44、内缩 8、内置不显示来源标签、右侧标签列固定 56 不裁切；↑↓/Enter/Esc，整行对齐滚动，语义化条目 |
| `shell_dialogs.dart` | `showShellConfirm(...)`、`showRequestedDialog({context, controller, request})` | `ChatDialogRequest` → `InfoDialog`（异步 `loadInfoReport` 加载/错误/重试）、`ModelPickerDialog`、`ResumePickerDialog`、模式菜单、思考强度菜单、退出/清空确认 |
| `shell_overlays.dart` | `SkipToMainLink`、`ShellDrawerOverlay`、`ShellModalOverlay`、`describeShellError` | 跳转到主内容链接（button 语义）、抽屉遮罩/FocusScope 循环/ Esc/焦点归还、模态遮罩、错误文案提取 |

## 实现约定

- 快捷键：Ctrl+K 命令面板、Ctrl+B 侧栏（medium/compact 打开会话抽屉）、Ctrl+Shift+B 检查器、Ctrl+N 新建（有消息或运行中先确认）、Ctrl+, 设置、Ctrl+G 循环子代理、Ctrl+. 停止运行（先确认）。快捷键同时注册到 `ShortcutRegistry` 并以 `Shortcuts` 包裹响应 `_ShellIntent`。
- 权限/提问弹层由 `ChatController.currentPermission` / `currentQuestion` 声明式挂载在 `ShellModalOverlay` 中（`ModalBarrier` 不可点穿），控制器队列变化即自动消失；其余弹层经 `dialogRequest` 监听 + `showAppDialog` 路由展示。
- 会话建议提示词经 `ChatView.onSuggestion` 回填 `ComposerBar(textController: ...)`；主区 `Focus` 节点 `main-content` 由跳转链接聚焦。
- 抽屉在没有模态打开时才能开关；打开命令面板前检查是否有弹层/抽屉/权限/提问占用。
- 状态播报：运行开始/结束、权限请求到达经 `SemanticsService.sendAnnouncement` 播报。

## 运行与测试命令

```bash
export PATH="/d/DevTool/flutter/bin:$PATH"
cd gui
flutter analyze lib/src/ui/features/shell test/ui/shell_test.dart
flutter test test/ui/shell_test.dart
dart format --output=none --set-exit-if-changed lib/src/ui/features/shell test/ui/shell_test.dart
```
