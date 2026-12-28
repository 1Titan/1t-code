# wm-chat-mode：聊天层工作模式切换与提示词注入

范围：`lib/chat/chat_session.dart`、`lib/chat/work_mode.dart`（新）、`lib/chat/composer/composer.dart`、`lib/workspace/workspace.dart`。未改 `lib/kernel/**`、`lib/l10n/**`、`lib/chat/work_prompt.dart`、`lib/workmode/**`、`test/**`。

## 1. 模式选项与切换

- 模式选项来自 `ChatSession.modes`（`_modeChoice`），统一经 `withWorkModeOption`（`lib/chat/work_mode.dart`）处理：
  - 内核 `mode.options` 已含 `work`（wm-mode-core 的 Claude/Codex/OneT/Plugin 内核）→ 直接使用内核选项；
  - 未含（旧内核/旧插件/测试 fake）→ 本地追加 `kDefaultWorkModeOption`（id `'work'`，`Icons.work_outline`），不发给内核。
- 顺序：工作模式固定插到 `agent` 之后 → `[agent, work, ask, plan]`（无 `agent` 时排首位）。
- `_selectMode`：
  - 选 `work` 且内核原生支持 → `source.select('work')`；
  - 选 `work` 且内核不支持 → 置会话本地 overlay `_localWorkMode = true`，底层内核模式拉回 `agent`（不向不支持的内核发送 `work`）；
  - 选其他模式 → 清 `_localWorkMode` 并 `source.select(id)`；
  - 若当前是 Orchestrator 模式，`KernelChoice.onSelected` 先 `exitOrchestratorMode()` 再切模式（含切 `work`）。
  - 每次切换调用 `notifyListeners()`；内核自身切换（`emitInfoChanged`）仍经事件流通知。
- 进入 Orchestrator：`_ensureAgentKernelMode()` 同时清 `_localWorkMode` 并把内核拉回 `agent`（工作模式 note 不再注入；下一轮发送带退出 note）。
- 持久化：`ChatSession.selected(KernelChoiceKind.mode)` 返回 `modes.selected.id`（含 overlay 的 `'work'`），`workspace._keepChoices` 写入会话快照、`_settings['mode']` 作为新会话默认（仅 `plan` 被排除）；`_connect` 时若无原生 `work` 且 `kernelContext.settings['mode']=='work'`，恢复 `_localWorkMode`。worker/bot 构造强制 `mode:'agent'` 不受影响。
- 本地化：composer `_localizedModeOption` 对 id `work` 的选项统一替换 label=`l10n.workModeName`、description=`l10n.workModeDescription`（为空回退 `workModeName`），无论选项来自内核还是本地追加。

## 2. 状态接口

- `ChatSession.isWorkMode`：`_localWorkMode` 或内核 `mode.selected == 'work'`。

## 3. 提示词注入（`work_prompt.dart`）

- 复用 Orchestrator 的 `turn.notes` 通道，在所有发送路径（`_sendInternal`，含 Claude/Codex/OneT/Plugin 四内核的 `KernelTurn.notes`）合并：
  - 进入工作模式后首次发送：`workModeEntryNote()` + `workModeTurnNote()`；
  - 持续在工作模式：每轮 `workModeTurnNote()`；
  - 离开工作模式（切回 agent / 进入 Orchestrator / 选 ask/plan）后首次发送：`workModeExitNote()` 一次；
  - 状态用 `_toldWorkMode` 跟踪，仅进模型上下文（`<system-reminder>`），不进对话流、不作为用户消息显示。
- OneT 内核自身的 `extraSystemPrompt`（wm-mode-core）另行注入进入说明；chat 层 note 对所有内核统一生效。

## 4. UI

- 模式胶囊：选中 `work` 或 Orchestrator 时 `pillAccent: AppColors.accent`（沿用现有语义色，无新 token）；work 胶囊 tooltip 显示 `workModeDescription`（回退 `workModeName`）；菜单行显示本地化名称+描述，图标沿用内核/默认 `Icons.work_outline`。

## 5. Shift+Tab 顺序

- `_nextMode`（`composer.dart`）/ `Shift+Tab`（`chat_keybindings.dart` 既有 `nextMode`，未改绑定）：
  - 主 dock：`Agent → Work → Ask → Plan → Orchestrator → Agent`（从 Agent 一键到 Work）；
  - 编辑器 composer（`onSubmit != null`）：`Agent → Work → Ask → Plan → Agent`；
  - Orchestrator 下 Shift+Tab 回 `Agent`（先退出 Orchestrator）。

## 6. Analyze

`flutter analyze lib/chat lib/workspace lib/keybindings`：0 error、0 warning（仅既有 `flutter/material.dart` deprecated info，含新文件 `lib/chat/work_mode.dart:8` 一条同类 info）。

## 7. 需同步的既有测试断言（供 wm-tests-modes）

- `test/composer_test.dart:1394-1422`：Shift+Tab 期望 `['Ask','Plan','Orchestrator','Agent']` → 现为 `['Work','Ask','Plan','Orchestrator','Agent']`。
- `test/composer_test.dart:1355-1371`：模式菜单方向键注释/期望 `Plan -> Orchestrator`、`Orchestrator -> Agent`，菜单多了 `Work` 项，ArrowDown 次数/顺序需调整（Agent → Work → Ask → Plan → Orchestrator）。
- `test/chat/orchestrator_mode_picker_test.dart:279-280`：fake 内核 options 无 work，本地 overlay 会在菜单追加本地化 `Work`/`工作模式` 项（Agent/Ask/Plan/Orchestrator 断言本身仍成立；可补测 work 选择/退出）。
- `test/kernel/acp_plan_mode_test.dart:631`：内核层 mode.options 断言（由 wm-mode-core 报告归属）。
- `test/l10n_test.dart:566-579`：`localizedKernelOption` 对 mode 原样返回的断言不受影响（模式本地化在 composer 层）。
