# wm-tests-modes：工作模式测试同步与新增

范围：`test/chat/**`、`test/kernel/**`、`test/workspace/**` 中与模式切换相关的测试，以及 `test/composer_test.dart` 的 Shift+Tab 期望（按任务清单指定）。未修改源码（`lib/**` 均未改动），未改 `test/update/**`、`test/workmode/**`、`packages/**`。

## 1. 既有断言同步（3 个文件，3 处）

| 文件:行 | 原断言 | 现断言 | 原因 |
|---|---|---|---|
| `test/kernel/acp_plan_mode_test.dart:631-634` | `['agent', 'ask', 'plan']` | `['agent', 'ask', 'plan', 'work']` | wm-mode-core 在 Claude 内核 `_works` 末尾追加 `kWorkModeOption` |
| `test/composer_test.dart:1414-1417` | Shift+Tab 4 次 `['Ask','Plan','Orchestrator','Agent']` | 5 次 `['Work','Ask','Plan','Orchestrator','Agent']` | `withWorkModeOption` 把 work 插到 agent 后，主 dock 顺序 `Agent→Work→Ask→Plan→Orchestrator→Agent` |
| `test/chat/orchestrator_mode_picker_test.dart:278-283` | 菜单只断言 Agent/Ask/Plan/Orchestrator | 增 `expect(find.text('工作模式'), findsOneWidget)` | fake 内核无原生 work，会话本地 overlay 追加，composer 用 `l10n.workModeName` 本地化显示 |

`test/l10n_test.dart` 未修改（不在允许范围）：内核 `localizedKernelOption` 仍原样返回 mode 选项，工作模式本地化在 composer `_localizedModeOption` 层完成，既有「模式不翻译」断言继续成立，实测 23/23 通过。

`test/composer_test.dart` 模式菜单方向键测试（`:1355-1371`）无需改：work 插在 Agent 与 Ask 之间，`Plan → Orchestrator → Agent` 两次 ArrowDown 序列不变，实测通过。

## 2. 新增测试（2 个文件，8 个用例）

### `test/chat/work_mode_test.dart`（6 个用例）

1. **编程 ↔ 工作切换不丢会话**：原生 work 内核（options `[agent, ask, plan, work]`）；`session.modes.options` 为 `[agent, work, ask, plan]`；选 work 后 `isWorkMode` 真、`selected(mode)=='work'`、内核 `mode.selected=='work'`；会话 id 与 item 数不变；切回 agent 后 `isWorkMode` 假、内核 `agent`、已发送轮次不丢。
2. **无原生 work 的内核本地 overlay**：options `[agent, ask, plan]` 时选择 work 会话 `isWorkMode==true` 且内核被拉回 `agent`；从 `plan` 选 work 同理；选 agent 清 overlay。
3. **从会话 settings 恢复本地 work overlay**：`settings['mode']=='work'` 的无 work 内核初始即 `isWorkMode==true`、选中项 work、内核仍 agent。
4. **turn.notes 注入生命周期**：agent 下无工作模式 note；进入 work 首轮 notes 含 `workModeEntryNote`（`强制工作流程`、`工作模式`、`` `ppt` ``、`` `ppt_edit` ``、`改前先看`、`改后必看`、`渲染`、`never blind-edit`）＋ `workModeTurnNote`（`工作模式提醒`）共 2 条；持续 work 第二轮仅 1 条提醒且不重复 entry；切回 agent 首轮 1 条 `已退出工作模式`；之后无 note。
5. **Orchestrator 交互**：work 下 `enterOrchestratorMode()` 清 work 且内核回 agent；Orchestrator 中选 work 自动退出 Orchestrator 并进入 work。
6. **Widget：composer 模式选择器**（zh locale，真实 `ChatScreen`）：打开模式选择器可见本地化「工作模式」；点击后 `isWorkMode==true`、内核 `work`、胶囊显示「工作模式」；再选 Agent 切回、`isWorkMode==false`、内核 `agent`。

### `test/workspace/work_mode_persistence_test.dart`（2 个用例）

1. **workspace settings 保存/恢复 work**：`Workspace(kernels:[MockKernels.claudeCode], preferences: MemoryPreferenceStore())`；在会话选 work → `store.preferences['settings']['mode']=='work'`；同 workspace 新项目新会话默认 `work` 且 `isWorkMode`；dispose 后用同一 store 重建 Workspace + load → 新会话仍从 `work` 起步。
2. **切回编程清默认**：选 work 再选 agent → store 中 `settings['mode']=='agent'`，新会话从 `agent` 起步。

## 3. 验收结果

- `flutter analyze test/chat test/kernel test/workspace 2>&1 | tail -2`：`148 issues found`，其中 `grep "error •"` 为 **0**（148 条均为既有 `package:flutter/material.dart` deprecation 等 info）。
- `flutter test test/chat/work_mode_test.dart`：**6/6 通过**。
- `flutter test test/workspace/work_mode_persistence_test.dart`：**2/2 通过**。
- `flutter test test/chat/orchestrator_mode_picker_test.dart`：**5/5 通过**。
- `flutter test test/kernel/acp_plan_mode_test.dart`：**14/14 通过**。
- `flutter test test/composer_test.dart --plain-name "Shift+Tab in the input goes through the modes"`：**1/1 通过**；整文件 58 例 **57 通过 / 1 失败**。
- `flutter test test/l10n_test.dart`：**23/23 通过**（未改文件，验证兼容）。
- `flutter test test/kernel/plugins/plugin_process_integration_test.dart`：4 例全部 skip（本机无 bun），非失败。

## 4. 失败归属与遗留

- 唯一失败：`test/composer_test.dart`「code put in the draft (Add Selection to Chat) goes in as tags of its lines」——期望 `lib/a.dart`，实际 `lib\a.dart`，属既有 Windows 路径分隔符环境差异，与工作模式改动无关（未修，沿用上游现状）。
- 曾遇一次并发编译失败：`lib/workmode/ppt/ppt_service.dart` 被 wm-ppt-core 写入中（临时语法残缺），30 秒后重试即恢复，非测试问题。
- 未覆盖：编辑器内嵌 composer（`onSubmit != null`）的 Shift+Tab 轮转仅由 `[agent, work, ask, plan]` 选项顺序单测间接保证，未做 widget 级按键测试；per-session 会话快照 `_agentSettings` 恢复 work 需要真实 session id（mock transport 异步），本次以全局默认 + 重启恢复覆盖。
- 其他子代理仍在落盘（如 workmode/update），合入后建议重跑上述 6 条测试命令确认。
