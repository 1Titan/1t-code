# wm-mode-core：内核模式层实现说明

工作模式（`work`，显示名 `Work`）作为各内核 `SelectsMode` 的一个选项加入，与编程模式（`agent`，显示名 `Agent`）可无缝切换；权限轴（`SelectsPermission`）保持不变。

## 1. 公共约定：`lib/kernel/kernel_modes.dart`（新建）

- `const String kWorkModeId = 'work'`
- `const String kAgentModeId = 'agent'`
- `bool isWorkModeOption(String? id) => id == kWorkModeId`
- `const KernelOption kWorkModeOption = KernelOption('work', 'Work', Icons.work_outline_rounded, 'Work on slides and documents (PPT-first)')`
- `const KernelOption kAgentModeOption = KernelOption('agent', 'Agent', Icons.all_inclusive_rounded, 'Program as usual')`（供 OneT 的 Agent/Work 双轴使用）

`lib/kernel/kernel_modes.dart` 是 `kWorkModeId` 的单一来源；`lib/chat/work_prompt.dart` 已改为 re-export 该常量。

## 2. 各内核改动

### Claude Code（`lib/kernel/claude_code/claude_code_kernel.dart`）
- `_works` 追加 `kWorkModeOption`（`agent → ask → plan → work`）。
- `work` 不是 `plan`：`_mode` 取 `_cliApproval`（与 Agent 一样可读可写可执行），`_applyMode` 发 `set_permission_mode` 沿用当前权限；`_reported` 仅在 CLI 主动报 `plan` 时改写 `_work`，`work` 保持；`startBuilding` 仍把 `_work` 置 `agent`。
- `_write` 中 `ask` note 只对 `_work == 'ask'` 注入，`work` 不注入内核提示词；工作模式提示词由 chat 层 `turn.notes` 注入（内核不写死）。

### Codex（`lib/kernel/codex/codex_kernel.dart`）
- `_modes` 追加 `kWorkModeOption`（`agent → ask → work`）。
- `_start` 的 `readOnly = mode.selected == 'ask'` 不变，`work` 走 `approvalPolicy: on-request` + `sandboxPolicy: workspaceWrite`（等同 Agent）；提示词经 `turn.notes` 进入 `turn/start input`。

### OneT 引擎（`lib/kernel/kernels/one_t_engine_kernel.dart`）
- 新增 `SelectsMode` 实现：`mode` 为 `LocalChoice(_modeOptions, selected: ..., onChanged: _onModeSelected)`，选项 `[kAgentModeOption, kWorkModeOption]`。
- 权限选择器 `_permissionOptions`（default/acceptEdits/auto/plan/bypassPermissions）保持不变；`_onModeSelected` 只切 mode 轴，不改权限，也不调用 `setMode`。切到 `work` 时权限沿用当前选择。
- 构造时 `settings['mode']` 分流：`'work'` → mode 选 `work`，权限只取 `settings['permission']`（不再把 `'work'` 传进 `PermissionMode.parse` 被降级）；其余值沿用旧逻辑（`settings['permission'] ?? settings['mode']`）。
- 额外系统提示：`packages/one_t_engine` 的 `Engine.setExtraSystemPrompt(String?)` 已存在。`_onModeSelected` 及 `_startBundle` 同步后调用 `_applyWorkPrompt()`：`work` 时写入 `workModeEntryNote()`（来自 `lib/chat/work_prompt.dart`），`agent` 时传 `null` 清除。chat 层每轮的 `turn.notes` 仍经 `_composeText` 追加到用户消息，二者共存。

### 插件内核（`lib/kernel/plugins/plugin_kernel.dart`）
- 宿主叠加：`mode` getter 返回 `_HostModeChoice` 包装器，在插件自身选项后追加 `kWorkModeOption`（若插件自己已提供 `work` 选项则直接透传，不叠加）。
- 选中 `work`：仅在宿主记录 `_hostWorkMode = true` 并 `emitInfoChanged()`，不向插件发 `session/select`（插件保持其真实模式如 `agent`）；选其他选项则清除 `_hostWorkMode` 并按需向插件 `select`。
- `session/create` 的 `settings['mode']` 若为 `work` 改写为 `agent`，避免把未知模式发给插件。
- `plugin_claude_transport.dart` 无需改动：插件模式下只映射 plan/权限，宿主 never 下发 `work`。

## 3. 工具注册（`lib/workmode/workmode.dart`）

实际 API（wm-ppt-core 提供）：
- `List<BaseTool> oneTEngineWorkTools({required String cwd, PptService? service})`
- `List<ClaudeSdkTool> claudeSdkWorkTools({required String cwd, PptService? service})`（`ppt` / `ppt_edit`，均 `alwaysLoad: true`）

接入方式：
- **OneT**：`_startBundle` 在 `engine.bootstrap` 返回后、`_syncFromBundle` 前，调用 `bundle.engine.options.tools.registerAll(oneTEngineWorkTools(cwd: cwd))`；`ToolContext.cwd` 优先于注册时的 `cwd`。工具始终注册，由工作模式提示词引导使用。
- **Claude Code**：`ClaudeCodeKernel._ensureStarted` 首次启动前经静态守卫 `_ensureWorkToolsRegistered(_cwd)` 调 `claudeSdkWorkTools(cwd: _cwd)`，逐个 `ClaudeSdkTools.register`；`ClaudeSdkCall.cwd` 优先于注册时的 `cwd`。注册发生在 `offeredToolNamesFor(_cwd)` 计算 launch 参数之前，因此 `ppt`/`ppt_edit` 进入当次启动的 `--mcp-config`/tools 列表且常驻提示词（`alwaysLoad`）。工具不按模式开关，由工作模式提示词引导使用（工具描述含「工作模式强制流程」）。
- Codex / Plugin：不注册内核侧工具（Codex 无内核内工具表；插件由插件自身声明工具）。

## 4. 验收与测试影响

- `flutter analyze lib/kernel`：0 error / 0 warning（仅既有 deprecated material import info）。
- 因模式选项新增可能需要同步的既有测试：
  - `test/kernel/acp_plan_mode_test.dart:631` — 断言 Claude `mode.options` 为 `['agent','ask','plan']`，现多出 `'work'`。
  - `test/composer_test.dart` Shift+Tab 循环序列断言（由 wm-chat-mode / wm-tests-modes 同步）。
  - `test/l10n_test.dart:566-579` — 遍历 `kernel.mode.options` 断言 mode 不翻译；`Work` 标签若后续本地化需同步。
  - `test/chat/orchestrator_mode_picker_test.dart` — 使用自建 fake 内核选项，不受内核改动影响。
  - Plugin 内核测试若断言 `mode.options` 精确列表（`test/kernel/plugins/`），会多出 `work`。
