# ui/features/orchestrator — Orchestrator、待办与用量面板

## 1. 职责

- 提供右侧 inspector / compact 检查器页的三个公开 widget：`OrchestratorPanel`（主会话行、子代理行、空/加载/错误态）、`TodosPanel`（三态待办与进度）、`StatsPanel`（模型与权限、Token 用量、费用、会话信息）。
- 只读展示 domain 视图数据（`OrchestratorView`、`AgentCardView`、`TodoView`、`EngineSessionSnapshot`），所有交互通过回调上抛或本地复制完成。
- 文案经 `l10n.dart` 的 `tr('gui.orch.*' / 'gui.todos.*' / 'gui.stats.*' / 'gui.shared.*')` 获取；权限模式与思考强度复用根包已有的 `mode.<label>.name`、`thinking.level.<name>`、`thinking.desc.<name>`；颜色/间距/圆角/字号全部取自 `context.tokens`。
- 视觉（Studio Ink v3，Linear 式紧凑工作台，工作台 0 卡片）：
  - Orchestrator：行式列表（行高 ≥56，无卡片/无描边/无阴影）；hover `rowHover`，选中行 `rowSelected` 底（圆角 `radiusSm` 6）+ 左侧 2px `primary` 竖条，行间 1px `divider` 发丝线；左侧状态形状图标 + 编号/名称 14 w600 + 状态轻量徽标 + 等宽耗时 meta（tabular），第二行角色 + 活动（运行中 spinner）+ 负责文件 micro 文本 chips（`codeInlineBg`）；错误单独显示 danger 文本行。空态左对齐：20 线性图标 + 15 w600 标题 + 13 muted 说明 + 单行代码式命令 chip（`codeInlineBg` 圆角 6、等宽 13、28×28 复制按钮）。
  - 待办：标题 15 w600 + 等宽进度数字，4px 细进度条（轨道 `rowHover`、填充 `primary`、语义「已完成 N 项，共 M 项」）；行式列表（图标 16 + 文本 14，进行中 activeForm w600，完成项 `textMuted` 删除线，行高 36，`divider` 分隔）。
  - 用量：定义列表（分区标题 12 w500 muted；键 13 muted 左 / 等宽值 13 右、tabular；行高 ≥32；行间 1px `borderSubtle`；Token 合计行 14 w600 突出；费用 20 w600 等宽大号无卡片；会话字段可选中 + 扁平复制图标按钮）。
- 响应 `MediaQuery.disableAnimationsOf`（运行中 spinner 改为静态图标）与 `MediaQuery.textScalerOf`（200% 缩放不溢出）。

## 2. 边界（可/不可依赖）

- 可依赖：`package:material_ui/material_ui.dart`、`package:flutter/services.dart`、`package:flutter/semantics.dart`、`../../../domain/domain.dart`、`../../../l10n.dart`、`../../shared/shared.dart`、`../../theme/theme.dart`、同目录 `_*.dart` 内部辅助文件。
- 不可依赖：`application/**` 控制器（数据与回调由组合层注入）、`infrastructure/**`、`package:one_t_code`、`dart:io`。
- 仅 `orchestrator_panel.dart` 对外；`_*.dart` 为同 feature 内部文件，其他 feature 不得 import。`_stats_view.dart` 与 `_stats_rows.dart` 是 `orchestrator_panel.dart` 的 part（同库共享私有符号与 import 作用域）。

## 3. 公开接口（`orchestrator_panel.dart`）

| 符号 | 构造签名 |
| --- | --- |
| `OrchestratorPanel` | `OrchestratorPanel({Key? key, required OrchestratorView view, required ValueChanged<String?> onSelectAgent, VoidCallback? onExit, VoidCallback? onStartWish, String? error, VoidCallback? onRetry, bool loading = false})` |
| `TodosPanel` | `TodosPanel({Key? key, required List<TodoView> todos, bool loading = false, String? error, VoidCallback? onRetry})` |
| `StatsPanel` | `StatsPanel({Key? key, EngineSessionSnapshot? snapshot, String? sessionPath, String? error, VoidCallback? onRetry})` |

关键 key（供测试与外壳定位）：

- `orch-exit-btn`：退出多智能体模式扁平图标按钮（仅 `view.active && onExit != null` 时显示，tooltip `gui.orch.exit`）。
- `orch-main-card`：主会话行（点击回调 `onSelectAgent(null)`，行背景 `orch-row-bg`，选中竖条 `orch-row-indicator`）。
- `orch-agent-<agentId>`：子代理行（点击回调 `onSelectAgent(agentId)`）。
- `orch-empty-command`：空态命令 chip（`/orchestrator <愿望>`）；`orch-empty-copy`：复制按钮（tooltip `gui.orch.empty.copyCommand` / 复制后 `gui.shared.copied`，写入剪贴板 `Clipboard.setData`）。
- `stats-copy-session_id` / `stats-copy-cwd` / `stats-copy-session_path`：会话信息复制按钮。
- `v3-todo-row-<index>`：待办行（测试行高/结构定位）。

### 内部辅助文件

| 文件 | 内容 |
| --- | --- |
| `_orch_common.dart` | `orchLocalize`、`orchMonoStyle`（mono + fallback + tabular）、`orchTextStyle`、`OrchBusyGlyph`（spinner/静态图标） |
| `_orch_row.dart` | `OrchRow`（行式可选外壳：hover `rowHover`、选中 `rowSelected` + 2px `primary` 竖条、`FocusRing`、按钮/选中语义）、`OrchDivider` |
| `_status_indicator.dart` | 状态短标签/耗时汇总/语气与图标映射、`AgentStatusBadge`（轻量弱底 chip + 形状图标） |
| `_agent_row.dart` | `AgentRowTile`（子代理行：状态图标、编号/名称、徽标、耗时、角色/活动/文件 chips、danger 错误行） |
| `_orch_content.dart` | `MainSessionCard`（主会话行：标题 + 权限 meta + 愿望截断）、`OrchContent`（扁平部分失败汇总行 + 主会话行 + 子代理行列表 + 等待派发行） |
| `_todos_view.dart` | `TodosContent`（标题/等宽进度数字/4px 进度条/三态行列表） |
| `_stats_view.dart` | `StatsContent`（4 个定义列表分区：模型与权限、Token 用量、费用、会话信息） |
| `_stats_rows.dart` | `_Section`、`_DefList`、`_DefRow`（键值定义行）、`_CopyRow`（复制反馈与计时器） |

## 4. 行为说明与偏离项

- 空态不渲染「用 Orchestrator 开始」大按钮：`onStartWish` 构造参数保留（向后兼容），空态仅展示左对齐图标、标题、说明与命令 chip；权限模式不再在空态重复展示（顶栏已有）。
- 命令 chip 显示 `/orchestrator <愿望>`，占位词取 `gui.orch.main.wish_label`（zh 愿望 / en Wish），复制内容与显示一致。
- 状态徽标使用内置轻量 chip（与 `StatusBadge` 相同 `*Subtle`/`*Text` 令牌与圆角 `radiusFull`），避免共享徽标固定最小高度在小字号下的垂直亚像素定位；语义仍由行标签（`#编号 名称 状态 · 耗时`）承载。
- 主会话权限模式复用 `mode.<label>.name` 本地化名称；统计页权限/思考强度同。
- 空态自绘左对齐布局（共享 `EmptyState` 为居中 18 号标题）；加载/错误态沿用共享 `LoadingState` / `ErrorState`（无卡片）。
- `StatsPanel` 未渲染「上下文占用」行与消息/运行时长行：`EngineSessionSnapshot` 无对应字段。
- 错误消息若为 `gui.*` key 则经 `tr` 翻译，普通文本原样显示。
- 子代理超过 12 个时当前全部渲染（由 `SingleChildScrollView` 滚动），未实现折叠「还有 N 个」按钮。

## 5. 运行与测试命令

```bash
cd gui && flutter analyze lib/src/ui/features/orchestrator test/ui/orchestrator_test.dart test/ui/orchestrator_a11y_test.dart test/ui/todos_panel_test.dart test/ui/stats_panel_test.dart
cd gui && flutter test test/ui/orchestrator_test.dart test/ui/orchestrator_a11y_test.dart test/ui/todos_panel_test.dart test/ui/stats_panel_test.dart
cd gui && dart format --output=none --set-exit-if-changed lib/src/ui/features/orchestrator test/ui/orchestrator_test.dart test/ui/orchestrator_a11y_test.dart test/ui/todos_panel_test.dart test/ui/stats_panel_test.dart
```

## 6. 测试清单

- `test/ui/orchestrator_test.dart`：行式结构（`rowSelected` + 2px `primary` 竖条、透明普通行、hover `rowHover`、行高 ≥56、卡片数 0）、六种状态子代理与主会话行渲染（短状态/耗时/角色/活动/文件 chips/+N/danger 错误行）、等待派发、点击回调、退出按钮、部分失败扁平汇总行。
- `test/ui/orchestrator_a11y_test.dart`：减少动画静态图标、语义按钮/选中态/标签、`orch-row-bg` 卡片数 0、空态命令 chip 与复制（`codeInlineBg` 圆角 6 等宽 13、无卡片）、错误/加载态无卡片、200% 缩放亮暗主题不溢出、亮暗文本对比度。
- `test/ui/todos_panel_test.dart`：三态图标与文字、activeForm 回退、完成项删除线/弱化、等宽进度数字、4px 进度条（轨道 `rowHover`）、进度语义、行高 32–36、卡片数 0、空态、加载态、错误态重试、减少动画静态图标、语义标签、200% 缩放、亮暗对比度。
- `test/ui/stats_panel_test.dart`：模型/提供方/权限/思考强度、token/费用格式、压缩次数、定义列表结构（meta 分区标题、两列键值、`borderSubtle` 分隔、Token 合计突出、费用 20 w600 等宽）、卡片数 0、等宽/tabular 数值、复制 key 与剪贴板写入、空态、错误态、200% 缩放、亮暗对比度。
