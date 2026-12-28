# ui/features/orchestrator — Orchestrator、待办与用量面板

## 1. 职责

- 提供右侧 inspector / compact 检查器页的三个公开 widget：`OrchestratorPanel`（子代理卡片、主会话卡片、空/加载/错误态）、`TodosPanel`（三态待办与进度）、`StatsPanel`（模型与权限、Token 网格、费用、会话信息）。
- 只读展示 domain 视图数据（`OrchestratorView`、`AgentCardView`、`TodoView`、`EngineSessionSnapshot`），所有交互通过回调上抛或本地复制完成。
- 文案经 `l10n.dart` 的 `tr('gui.orch.*' / 'gui.todos.*' / 'gui.stats.*' / 'gui.shared.*')` 获取；权限模式与思考挡位复用根包已有的 `mode.<label>.name`、`thinking.level.<name>`、`thinking.desc.<name>`；颜色/间距/圆角/字号全部取自 `context.tokens`。
- 视觉（Studio Ink v2）：卡片 14 圆角 + `surfaceRaised`/`surface` + `borderHairline`；选中卡左侧 3px `primary` 圆头竖条（上下内缩 8）+ `primarySubtle` 底 + 1px `primary` 边框；状态以 `StatusBadge` 药丸呈现（图标/spinner + 文字 + 语气色）；空态为 56px `primarySubtle` 圆底图标 + 标题 + 说明 + 代码样式 `/orchestrator <愿望>` 药丸（带复制按钮）。
- 响应 `MediaQuery.disableAnimationsOf`（运行中 spinner 改为静态图标）与 `MediaQuery.textScalerOf`（200% 缩放不溢出）。

## 2. 边界（可/不可依赖）

- 可依赖：`package:material_ui/material_ui.dart`、`package:flutter/services.dart`、`package:flutter/semantics.dart`、`../../../domain/domain.dart`、`../../../l10n.dart`、`../../shared/shared.dart`、`../../theme/theme.dart`、同目录 `_*.dart` 内部辅助文件。
- 不可依赖：`application/**` 控制器（数据与回调由组合层注入）、`infrastructure/**`、`package:one_t_code`、`dart:io`。
- 仅 `orchestrator_panel.dart` 对外；`_*.dart` 为同 feature 内部文件，其他 feature 不得 import。`_stats_view.dart` 与 `_stats_cards.dart` 是 `orchestrator_panel.dart` 的 part（同库共享私有符号与 import 作用域）。

## 3. 公开接口（`orchestrator_panel.dart`）

| 符号 | 构造签名 |
| --- | --- |
| `OrchestratorPanel` | `OrchestratorPanel({Key? key, required OrchestratorView view, required ValueChanged<String?> onSelectAgent, VoidCallback? onExit, VoidCallback? onStartWish, String? error, VoidCallback? onRetry, bool loading = false})` |
| `TodosPanel` | `TodosPanel({Key? key, required List<TodoView> todos, bool loading = false, String? error, VoidCallback? onRetry})` |
| `StatsPanel` | `StatsPanel({Key? key, EngineSessionSnapshot? snapshot, String? sessionPath, String? error, VoidCallback? onRetry})` |

关键 key（供测试与外壳定位）：

- `orch-exit-btn`：退出多智能体模式图标按钮（仅 `view.active && onExit != null` 时显示）。
- `orch-main-card`：主会话卡片（点击回调 `onSelectAgent(null)`）。
- `orch-agent-<agentId>`：子代理卡片（点击回调 `onSelectAgent(agentId)`）。
- `orch-empty-command`：空态命令药丸（`/orchestrator <愿望>`）；`orch-empty-copy`：复制按钮（tooltip `gui.orch.empty.copyCommand` / 复制后 `gui.shared.copied`，写入剪贴板 `Clipboard.setData`）。
- `stats-copy-session_id` / `stats-copy-cwd` / `stats-copy-session_path`：会话信息复制按钮。

### 内部辅助文件

| 文件 | 内容 |
| --- | --- |
| `_orch_common.dart` | `orchLocalize`（`gui.*` key 翻译）、`orchMonoStyle`（mono + tabularFigures）、`OrchLabeledRow`（标签列宽 56）、`OrchBusyGlyph`（spinner/静态图标） |
| `_selectable_card.dart` | `OrchSelectableCard`（可选卡片外壳：14 圆角、选中左竖条、错误边框、焦点环、按钮/选中语义） |
| `_status_indicator.dart` | 状态文字/耗时/语气映射（`orchStatusBadgeTone`）、活动色、形状图标与 `AgentStatusIndicator`（`StatusBadge` 药丸，运行中可显示 spinner） |
| `_agent_card.dart` | `AgentCardTile`（子代理卡片：标题、状态药丸、角色、活动、文件 chips、错误边框） |
| `_orch_content.dart` | `MainSessionCard`（选中显示 `gui.shared.current` 徽标）、`OrchContent`（部分失败汇总条 + 卡片列表 + 56 圆等待派发） |
| `_todos_view.dart` | `TodosContent`（标题/进度徽章/4px 进度条/三态列表：16px 图标 + 文字，分隔线） |
| `_stats_view.dart` | `StatsContent`（4 个分组：模型与权限键值行、2 列 Token 网格、费用大号 mono、会话复制行） |
| `_stats_cards.dart` | `_GroupCard`、`_KeyValueRow`、`_MetricCard`、`_TotalMetric`、`_CopyField`（复制反馈与计时器） |

## 4. 行为说明与偏离项

- 空态不再渲染「用 Orchestrator 开始」大按钮：`onStartWish` 构造参数保留（向后兼容），但空态只展示图标、标题、说明、命令药丸与权限徽章。
- 命令药丸显示 `/orchestrator <愿望>`，其中占位词取 `gui.orch.main.wish_label`（zh 愿望 / en Wish），复制内容与显示一致。
- 退出按钮 tooltip 复用 `gui.orch.exit`（已存在于 `gui_messages.dart`）。
- 权限模式/思考挡位复用根包 `mode.<label>.name`、`thinking.level.<name>`、`thinking.desc.<name>`。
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

- `test/ui/orchestrator_test.dart`：空态图标/说明/命令药丸与复制剪贴板/复制反馈、无 `onStartWish` 渲染、六种状态卡片渲染（状态文字/耗时/角色/活动/文件 chips/+N/错误消息）、卡片 14 圆角与选中竖条/`primarySubtle`/`primary`、状态药丸语气映射、等待派发、卡片点击回调、退出按钮、错误态重试、加载骨架延迟、部分失败汇总。
- `test/ui/orchestrator_a11y_test.dart`：减少动画静态图标、语义按钮/选中态/标签、200% 缩放亮暗主题不溢出、亮暗文本对比度。
- `test/ui/todos_panel_test.dart`：三态图标与文字、activeForm 回退、完成项删除线/弱化、进度徽章与进度条（轨道 `overlayHover`）、空态、加载态、错误态重试、减少动画静态图标、语义标签、200% 缩放、亮暗对比度。
- `test/ui/stats_panel_test.dart`：模型/提供方/权限/思考挡位、token/费用格式（`1,234`/`10.7k`/`$0.0123`/`$2.50`）、压缩次数、4 分组卡片与 2 列 Token 网格、mono/tabular 数值样式、复制 key 与剪贴板写入、空态、错误态、200% 缩放、亮暗对比度。
