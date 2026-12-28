# domain

## 职责

GUI 的纯 Dart 领域层：引擎事件契约、对话条目与事件投影模型、工具摘要、数字/时间/脱敏格式化、斜杠命令元数据、设置视图与 Orchestrator 视图。不包含任何界面、I/O 或框架代码。

## 边界（可/不可依赖）

- 可依赖：同层文件、`dart:core`、`dart:math`、`dart:collection`、`dart:convert`。
- 不可依赖：任何 `package:*`（含 `flutter`、`material_ui`、`one_t_code`）、`dart:io`、`infrastructure`、`application`、`ui`。
- 跨目录只能经 `domain.dart` 桶文件导入。

## 公开接口（文件→符号）

- `domain.dart` → 桶文件，导出下列全部文件。
- `engine_contract.dart` → `EngineEventView`、`EngineEventTypes`、`RiskLevel`、`PermissionModeOption`、`ThinkingOption`、`TokenUsageView`、`TodoView`、`EngineSessionSnapshot`、`PermissionAnswer`、`InfoKind`、`InfoSection`、`InfoReport`。
- `transcript_item.dart` → `TranscriptItem`、`UserItem`、`AssistantItem`、`ThinkingItem`、`ToolItem`、`ToolStatus`、`ToolDiff`、`InfoTone`、`InfoItem`、`ErrorItem`、`ChatImage`。
- `transcript_model.dart` → `TranscriptModel`（`apply` / `replay` / `clear` 与只读状态视图）。
- `tool_summary.dart` → `toolSummary`、`partialToolSummary`、`extractPartialJsonString`、`extractPartialJsonStrings`。
- `format.dart` → `formatTokens`、`formatCost`、`formatDuration`、`formatRelativeTime`、`formatAbsoluteTime`、`formatPercent`、`formatCount`、`redactSecrets`、`maskSecret`、`truncate`。
- `slash_commands.dart` → `SlashCommand`、`kBuiltinSlashCommands`、`findSlashCommand`、`filterSlashCommands`。
- `settings_view.dart` → `AppThemeMode`、`AppLanguage`、`GuiSettings`、`GuiSettingsPatch`、`GuiSettingsDraft`、`validateGuiSettings`。
- `orchestrator_view.dart` → `AgentStatus`、`AgentActivity`、`AgentCardView`、`OrchestratorView`。

## 实现约定

- `EngineEventTypes` 常量与根包 `EventTypes` 逐字一致；`TranscriptModel.apply` 按事件类型分派到私有 `_onXxx` 方法，未知事件只递增 `revision`。
- 事件投影语义与根包 `lib/src/tui/transcript.dart` 一致；`InfoItem`/`ErrorItem` 中的中文提示文案为纯 Dart 层输出（不依赖 i18n）。
- `formatTokens` 小于 10000 用千分位、其余用 `k/M/B`；`formatCost` 不足 1 美元四位小数、否则两位；`formatPercent` 接收 0–1 比例；`formatAbsoluteTime` / `formatRelativeTime` 可选 `language`（默认 `zh`，`en` 输出英文格式）。
- 迭代工具摘要与流式 JSON 提取规则与 TUI 保持一致。

## 运行与测试命令

```bash
cd gui && flutter analyze lib/src/domain test/domain
cd gui && flutter test test/domain
```
