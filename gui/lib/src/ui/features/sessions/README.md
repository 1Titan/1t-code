# sessions（会话列表与抽屉）

## 职责

展示当前目录的历史会话列表（加载/错误/空/列表态），以及 medium/compact 宽度下复用的会话抽屉（标题、关闭、搜索框、列表、新建会话）。数据来自 `SessionController`（`items`、`activeSessionId`、`isLoading`、`error`、`query`），打开/新建动作经回调交给外壳（由外壳决定运行中/草稿确认）。

## 边界（可/不可依赖）

- 可依赖：`material_ui`、`application/application.dart`（`SessionController`）、`domain/domain.dart`（`SessionSummary`、`formatRelativeTime`）、`l10n.dart`、`ui/theme/theme.dart`、`ui/shared/shared.dart`。
- 不可依赖：`infrastructure/**`、`package:one_t_code`、其他 feature 目录（`shell` 组合本目录，而不是反向依赖）；不在本目录直接调用 `AppController` 切换会话。
- 当前会话行（v3）：高 38–40 无卡片/无描边/无阴影，hover `rowHover`；选中 `rowSelected` 整行底（圆角 6）+ 左侧 2px `primary` 竖条（`Key('session-selected-bar')`）+ 14px 勾选图标 + `Semantics(selected)`，不只依赖颜色。

## 公开接口（文件→符号）

| 文件 | 符号 | 说明 |
| --- | --- | --- |
| `session_drawer.dart` | `SessionList({sessions, onOpen, onNewSession, maxItems, isRunning})` | 会话列表；`ListenableBuilder` 监听 `SessionController`；`isLoading && 空` 显示 `LoadingState(delay: Duration.zero)`，`error && 空` 内联错误 + 重试，空态显示说明 + 新建按钮；行键 `session-item-<id>`；选中 `rowSelected` + 左侧 2px primary 竖条 + 勾选图标 + `selected` 语义；`part 'session_row.dart'` |
| `session_row.dart`（part） | —（`_SessionRow`、`_RunningDot`） | 无卡片会话行：hover `rowHover`、选中竖条 `session-selected-bar`、运行点 `session-running-dot` |
| `session_drawer.dart` | `SessionDrawer({sessions, onOpen, onNewSession, onClose})` | 抽屉内容（`sidebar` 表面、圆角 0）：标题、关闭按钮 `session-drawer-close`、细线搜索框 `session-drawer-search`（调用 `sessions.setQuery` 防抖刷新）、`SessionList`、扁平新建行 `session-drawer-new`；外层遮罩/焦点/Esc 由 `shell/shell_overlays.dart` 的 `ShellDrawerOverlay` 提供 |
| `session_drawer.dart` | `sessionListTitle(session)`、`sessionListSubtitle(session, language)`、`uiLanguageOf(context)` | 列表标题/副标题格式化与当前 locale 语言码（`zh`/`en`） |

## 实现约定

- 标题优先 `session.title`，为空时回退「新对话 · MM-DD」；相对时间按 `uiLanguageOf(context)` 传 `formatRelativeTime`，副文本为「相对时间 · 模型」。
- 行高随文字缩放自适应，`textScaler 2.0` 下标题最多 1 行省略、无固定高度溢出。
- 会话切换/新建的确认逻辑与错误 Toast 由 `AppShell` 负责；本目录只回调。

## 运行与测试命令

```bash
export PATH="/d/DevTool/flutter/bin:$PATH"
cd gui
flutter analyze lib/src/ui/features/sessions
flutter test test/ui/shell_test.dart
dart format --output=none --set-exit-if-changed lib/src/ui/features/sessions
```
