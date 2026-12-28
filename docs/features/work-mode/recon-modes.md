# wm-recon-modes：模式机制侦察与「工作模式」设计

结论：模式是每个内核的 `SelectsMode` 能力（`KernelChoiceSource`：`options/selected/select`），UI 只消费 `session.modes`。新增工作模式 = 在各内核 mode 选项里加 `id: 'work'` + 在 `ChatSession` 发送链路注入工作模式 system-reminder（对所有内核统一生效，不破坏权限语义）。「编程模式」即现有 `agent`（Agent）。Orchestrator 是宿主叠加选项，不是内核模式。

## 1. 现有模式数据流

- 契约 `lib/kernel/agent_kernel.dart:213-248`：`KernelChoiceSource{List<KernelOption> options; String? selected; void select(String id)}`；`SelectsMode{mode}`；`LocalChoice`（`:632-652`）给内核自带选项列表；`KernelOption(id,label,icon,description,{caution,iconBuilder,group})` 在 `lib/kernel/kernel_types.dart:5-49`；`KernelChoiceKind{model,mode,permission,effort,context,fast}`（`agent_kernel.dart:219`）。`KernelDescriptor(id,label,icon,description,create)` `agent_kernel.dart:566-606`。
- 内置内核（`lib/kernel/kernel_registry.dart:47` `_all=[claudeCode, oneTEngine]`；插件内核由 `KernelPluginManager` 动态提供）：

| 内核 | 模式选项（id/显示名） | 切换效果 |
|---|---|---|
| ClaudeCodeKernel `lib/kernel/claude_code/claude_code_kernel.dart:5878-5897` `_works` | `agent` Agent / `ask` Ask / `plan` Plan | `_work` 字段（`:793`，由 `settings['mode']` 初始化 `:204`）；`_mode` getter `:5974`：`plan`→CLI `plan`，其余→`_cliApproval`（approval 独立选择）；`_applyMode` `:6007` 发 `set_permission_mode`；`_reported` `:6026` 内核回传 mode 时同步 `_work/_approval`；`ask` 在 `_write` `:1841-1848` 注入 `_askNote/_askEndedNote`（`:5935-5948`）；`select` 在 `_Choice` `:6060-6067` 设 `_work` 后 `_applyMode()`。插件型 Claude 传输 `plugin_claude_transport.dart:752-760,1850-1886` 只认 `plan`/权限映射。 |
| CodexKernel `lib/kernel/codex/codex_kernel.dart:78-88` `_modes` | `agent` Agent / `ask` Ask | `mode.selected=='ask'`→`approvalPolicy:'never'`+`sandboxPolicy:readOnly`，否则 `on-request`+`workspaceWrite`（`_start` `:183-200`）；`LocalChoice` 仅通知 UI。 |
| OneTEngineKernel `lib/kernel/kernels/one_t_engine_kernel.dart` | **未实现 SelectsMode**；只有 `SelectsPermission` `_permissionOptions` `:110-142`：`default/acceptEdits/auto/plan/bypassPermissions` | `_onPermissionSelected` `:420-430` → `engine.setMode(PermissionMode.parse(id))`；`modeChanged` 事件 `:805-810` 回写 `_permission.reported`；`settings['mode']` 被当 permission 兜底 `:48`。引擎 `PermissionMode` 在 `packages/one_t_engine/lib/src/core/events.dart:5-42`。 |
| PluginKernel `lib/kernel/plugins/plugin_kernel.dart:136-140,336-339` | 选项由插件状态补丁 `patch.mode` 下发（`PluginEventCodec.decodeOption`），宿主不写死；ACP 插件默认 `agent/ask/plan`（`plugin_skill.dart:203`） | `_select('mode',id)` `:372-386` → `process.request('session/select',{kind:'mode',id})`；`_applyChoice(_mode, patch.mode)` `:992`；`_syncPermissionMode` `plugin_claude_transport.dart:1850-1886` 做 plan 与权限映射；`turn.notes` 经 `encodeTurn` `plugin_event_codec.dart:23-27` 转发（第三方插件须遵守 skill 契约才会消费 notes）。 |

- 会话/UI 层 `lib/chat/chat_session.dart`：
  - `KernelChoice{options,selected,onSelected}` `:88-102`；`modes` getter `:580-602`（取 `_modeChoice(kernel.mode)`，选中项按 id 匹配、找不到回退首项）；`_modeChoice.onSelected` 选模式前若 `isOrchestratorMode` 先 `exitOrchestratorMode()` 再 `source.select(id)`。`permissions` `:860-863`、`selected(KernelChoiceKind.mode)` `:890-894`。
  - `enterOrchestratorMode` `:655-658`（先 `_ensureAgentKernelMode()` `:806-814` 把模式拉回 `agent` 再 `orchestrator.enter()`）、`exitOrchestratorMode` `:661-663`、`isOrchestratorMode` `:626`。
- 输入区 `lib/chat/composer/composer.dart`：
  - 工具栏 `_buildToolbar` `:2355-2450`：`kernel`（仅主 dock `onSubmit==null` 可选内核）、`mode`→`_buildModePicker`、`permission`（经 `localizedKernelOption` 本地化）、`SessionModelPicker`。
  - `_buildModePicker` `:2528-2575`：主 dock 额外在末尾拼一个 `_orchestratorModeId='__orchestrator__'` 选项（`_orchestratorModeOption` `:2519-2526`，"Orchestrator" 含中文描述硬编码），选中走 `session.enterOrchestratorMode()`；非 dock 只是 `ComposerPicker(options: mode.options)`。模式胶囊=模式选择器选中项（`emphasized: true`），没有独立徽标；`ComposerPicker` `composer_picker.dart:28+` 渲染 `option.label/description/icon`，不走 l10n（`kernel_option_text.dart:7` 注释：模式各语言同名，`l10n_test.dart:566-579` 断言 mode 不被翻译）。`composerSetMode`（"设置模式"）tooltip 三语已有。
  - Shift+Tab 循环：`composer.dart:1425-1443` `_nextMode`（绑定 `chat_keybindings.dart:633-637`，命令 `ChatCommandIds.nextMode='baocode.chat.nextMode'`，`ctrl+.`/`cmd+.` 打开模式选择器 `openModePicker` `:627-633`）；主 dock：`agent→ask→plan→Orchestrator→agent`（`orchestrator_mode_picker_test.dart`、`composer_test.dart:1394-1422` 断言该序列）。
- 持久化（`lib/workspace/workspace.dart`）：每会话快照 `_keepChoices` `:4055-4075` 把 `mode/permission/model/...` 存入 `_agentSettings[id]`；全局默认 `:4244-4246` `if (snapshot.mode != 'plan') remember(mode, before.mode, snapshot.mode)` 写 `_settings['mode']`，新会话经 `_preferredSettingsFor` `:1697-1703` → `KernelContext.settings` `agent_kernel.dart:55-76` → 内核构造时 `_pick(settings['mode'], _works, 'agent')`。载入时 `:3747-3751` 仅清除遗留 `plan`，**`work` 会自然持久化为每会话 + 全局默认**（若不想默认新会话进入工作模式，在 `remember` 加排除或载入时清除）。恢复时 `:4705/4884/4997` 等 worker/bot 构造会强制 `mode:'agent'`（noQuestions/worker 不受影响）。远程手机桥 `lib/link/workspace_bridge.dart:383` 透传 `selected(mode)`，新 id 自动带过去。

## 2.「工作模式」设计

- 模式 id：`work`；显示名：`Work`（建议与 Agent/Ask/Plan 一样保持英文、不改 `l10n_test`）；可选本地化方案：在 `_buildModePicker`/`composer_picker` 层按 locale 替换 `Work`→`工作模式`/`Chế độ làm việc`（`app_zh.arb`/`app_en.arb`/`app_vi.arb` 新增 `composerModeWork` 等），须同步改 `l10n_test.dart:566-579`。
- 编程模式 = `agent`（Agent）。切到工作模式只改 `id='work'`，权限（`permission` 选择器）与 CLI 权限保持原样；切回 `agent` 恢复编程语义。进入 Orchestrator 仍会把模式强制拉回 `agent`（`_ensureAgentKernelMode`），退出不回工作模式（可在 `workspace`/`chat_session` 记住前值，非必需）。
- 选择路径：① 模式选择器（`_buildModePicker` 自动多一项 `Work`）；② Shift+Tab（`_nextMode` 自动纳入循环：`agent→ask→plan→work→Orchestrator→agent`，仅 dock；非 dock `agent→ask→plan→work→agent`）；③ 命令面板 `nextMode`/`openModePicker` 已存在，`command_titles.dart:182-183` 无需新增命令。模式胶囊当前选中即显示 `Work`。

### 各内核改动点（文件:函数/位置级）

1. `lib/kernel/claude_code/claude_code_kernel.dart`：
   - `_works`（`:5878`）追加 `KernelOption('work','Work',Icons.work_outline,'Work on slides and documents (PPT-first)',caution:false)`，放在 `plan` 后（或 `agent` 后；影响 Shift+Tab 顺序）。
   - 无需改 `_mode/_applyMode/_reported`：`work` 非 `plan`→CLI 权限仍取 `_cliApproval`；`_reported` 看到非 plan 不覆盖 `_work`；`startBuilding` 仍改回 `agent`。
   - 可选核内注入：仿 `_askNote` 在 `_write`（`:1843` 附近）追加 `_workNote`；**推荐统一由 ChatSession 注入**（见下），内核侧可不改。
2. `lib/kernel/kernels/one_t_engine_kernel.dart`：
   - 新增 `SelectsMode`：`implement SelectsMode` + `late final LocalChoice _mode = LocalChoice(_modes, selected: context.settings['mode']=='work'?'work':'agent', onChanged: _onModeSelected)` 与 `KernelChoiceSource get mode => _mode`；`_modes` 至少 `[agent(编程模式，保持现有权限模式行为), work(工作模式)]`（不要把 permission 的 plan 混进来，避免双源）。
   - `_onModeSelected(id)`：`work`→保留 `_chosenPermission`，可选 `bundle.engine.setExtraSystemPrompt(workPrompt)`（引擎已有钩子 `packages/one_t_engine/lib/src/engine/engine.dart:144-148`）；`agent`→`setExtraSystemPrompt(null)`；`emitInfoChanged()`。
   - 构造时兼容：`settings['mode']=='work'` 不应再传给 `_chosenPermission`（`:48` 附近分流），resume 时同步设置 work prompt。
3. `lib/kernel/codex/codex_kernel.dart`：`_modes`（`:78`）加 `KernelOption('work','Work',...)`；`_start` 的 `readOnly = mode.selected == 'ask'` 不变，`work` 落 `workspaceWrite/on-request`；可选在 `turn/start` input 前追加 work note（或由 ChatSession notes 注入，`send` 已把 `turn.notes` 塞进 `input` 数组）。
4. `lib/kernel/plugins/plugin_kernel.dart`：插件 mode 选项宿主不可控 → 在 `mode` getter 外包一层 `KernelChoiceSource` 叠加器：返回 `[...pluginOptions, workOption]`（若插件未自带 `work`）；`select('work')` 只记本地 `_workMode=true`、不向插件发 `session/select`（插件保持原 mode 如 `agent`）；选任一真实插件选项则清 `_workMode` 并 `_select('mode',id)`；`selected` 在 `_workMode` 时返回 `'work'`；收到 `patch.mode` 时若仍在 `_workMode` 保留显示 `work`。`turn.notes` 已转发，插件若忽略 notes 则降级为纯 UI 选项（风险见 §4）。
5. `lib/chat/chat_session.dart`（核心，PPT 提示词注入）：
   - 新增 `String? get currentModeId => selected(KernelChoiceKind.mode);`（或直接 switch `_kernel is SelectsMode` 同时感知 `isOrchestratorMode`）。
   - 仿 `_placeNotes/_editorNotes`（`:1674-1712`）新增 `_workModeNotes()`：维护 `bool _toldWorkMode`（初值按构造时当前 mode 判断）：进入 `work` 时返回完整工作模式 note；离开时返回一行退出 note；持续在 `work` 时返回精简 per-turn 提醒（参考 orchestrator `buildCoordinatorReminder` `orchestrator_runtime.dart:2272-2287`）。在 `_sendInternal` `:1810-1820` 的 `turn.notes` 中合并（对所有内核生效：Claude `_write:1844`、OneT `_composeText:449-452`、Codex `turn/start input`、Plugin `encodeTurn` 均消费 `turn.notes`）。
   - Note 内容（英文 system-reminder，放入独立常量文件如 `lib/chat/work_mode.dart` 便于测试与多语言）："Work Mode (PPT): before changing any .pptx/.ppt file you MUST inspect it — list slides, read text/notes/layout/theme/relationships (python-pptx / unzip OOXML ppt/slides/*.xml, slideLayouts, slideMasters, media) or render it to images/PDF and actually view them (LibreOffice/soffice --convert-to pdf/png); never overwrite or regenerate a deck blindly; make minimal targeted OOXML/python-pptx edits preserving existing slides, masters, media, IDs; after every edit re-open/render and verify the result; if you cannot inspect it, stop and tell the user. Prefer editing the existing file over rewriting from scratch; keep original file safe." 退出 note 说明回到编程模式。
6. 可选工具/白名单钩子（仅在内核确有需要时）：
   - Claude：`--tools`/`permissions.allow|deny` 在 launch 时由 `KernelWorkspace.tools/allowedTools/disallowedTools` 传入（`claude_code_kernel.dart:1113-1120`，`claude_code_transport.dart:98-112,433`），**动态切换只能 `apply_flag_settings` 重发 permissions 或重启进程**；工作模式不建议在 launch 时差异化（模式可随时切换），靠 note + 权限选择器即可；若确需动态收紧可在 `_applyMode` 加 `_change([('apply_flag_settings', ...)])`（参考 `ExtensionSwitches` `_applySwitches:1580-1591`）。
   - OneT：引擎工具来自 settings/`options.tools`（`one_t_engine_kernel.dart:572`），`extraSystemPrompt` 是唯一动态钩子。
   - 通用通道：`KernelWorkspace.instructions/ownPrompt`（launch 时写系统提示，`claude_code_kernel.dart:1113`）不适合动态模式；工作模式一律走 per-turn notes。
7. 测试更新：`test/composer_test.dart:1394-1422` Shift+Tab 期望改为 `['Ask','Plan','Work','Orchestrator','Agent']`；`test/kernel/acp_plan_mode_test.dart:631` 期望 `['agent','ask','plan','work']`（按插入位置）；`test/l10n_test.dart:536-590` 若保持英文 mode 不改；`test/workspace_test.dart` 新增/确认 `work` 可持久化；`test/chat/orchestrator_mode_picker_test.dart` 的假内核可加 work 选项验证选择与退出。

## 3. Orchestrator 作为「模式专属注入」参考

- 入口 `chat_session.dart:655-664`；运行时 `lib/orchestrator/orchestrator_runtime.dart:2272-2298` `buildCoordinatorReminder()`（每轮精简 reminder）与 `takeExitNote()`（一次性退出提示）；`send()` `:1746-1759` 把 `trailingNotes: [?orchestratorNote]` 传入 `_sendInternal`，随 `turn.notes` 走所有内核。
- 工具/技能：`lib/orchestrator/orchestrator_skill.dart`（内置 `baocode-orchestrator` SKILL.md + `ClaudeSdkTools.instructFor` server instructions）、`orchestrator_tools.dart`（MCP 工具 `session_new/board_post/...` 注册）；worker 的 `KernelWorkspace` 限制（`approvesAll/noQuestions/disallowedTools`）在 `lib/workspace/workspace.dart:4700-4750,4880-4970,4990-5020` 与 `lib/workspace/orchestrator_session_bridge.dart`；host 侧 `orchestrator_host.dart:2351-2352,2421-2422`。
- 对工作模式的可借鉴：① 模式本身是内核 `mode` 选项（不是宿主叠加项，便于持久化/Shift+Tab/手机桥）；② 提示词统一在 `ChatSession` 的 `turn.notes` 注入，内核零改动也能生效；③ 一次性进入/退出 note + 每轮精简 reminder 的双层模式与 Orchestrator 一致；④ 若后续要专用 PPT 工具，可仿 `ClaudeSdkTools`/MCP 注册（但属于实现后续阶段，不在模式层）。

## 4. 后续实现 worker 文件所有权建议与风险

- 拆分建议：
  - `impl-kernel-modes`：`lib/kernel/claude_code/claude_code_kernel.dart`、`lib/kernel/kernels/one_t_engine_kernel.dart`、`lib/kernel/codex/codex_kernel.dart`、`lib/kernel/plugins/plugin_kernel.dart`（只加选项/映射）。
  - `impl-chat-workmode`：新建 `lib/chat/work_mode.dart`（note 文案常量）+ `lib/chat/chat_session.dart`（`_workModeNotes`/`currentModeId` 接入 `_sendInternal`）。
  - `impl-ui-workmode`（可选）：`lib/chat/composer/composer.dart`（若需本地化标签/图标/顺序）、`lib/l10n/app_{en,zh,vi}.arb`（+ 重新生成 `app_localizations*.dart` 与 `l10n_test`）。
  - `tests-workmode`：`test/composer_test.dart`、`test/kernel/acp_plan_mode_test.dart`、`test/workspace_test.dart`、`test/chat/work_mode_note_test.dart`（新）。
- 风险：
  - 第三方插件/ACP 内核：模式来自插件，宿主叠加的 `work` 是纯本地态，`notes` 可能被不遵守契约的插件丢弃；需在测试里用 ACP fake 验证。
  - OneT 双源冲突：`settings['mode']` 既可能是 permission 旧值也可能是 `work`，需在 `OneTEngineKernel` 构造与 `_onPermissionSelected` 中理清，避免 `work` 被 `PermissionMode.parse` 降级成 `default`。
  - Claude `_reported`：插件/CLI 主动上报 `default`/`acceptEdits` 时 `_work` 不回落（仅 `plan` 改 `_work`），符合预期但需单测锁定；`startBuilding` 会重置为 `agent`。
  - Orchestrator 回退：进入 orchestrator 强制 `agent`，退出不恢复 `work`；`_nextMode` 在 orchestrator 状态下直接跳 `options.first`（agent）。
  - 持久化外溢：`work` 会被 `workspace.dart:4244` 记为全局默认，新会话都起步于工作模式；若产品不期望，需在 `remember` 排除 `work` 或改为仅 per-session（参照 `plan` 的处理 `:3747`）。
  - 文案/测试：Shift+Tab 顺序、`mode.options` 精确断言、l10n 测试「模式不翻译」三处会因新选项变化；三语 arb 改动后须重新生成 l10n。
  - 模式切换不影响进行中 turn：`work` 的 note 只在用户下一轮发送时生效（与 orchestrator 相同）；Claude 的 `set_permission_mode` 也不会因 work 变化发请求。
  - 「让模型看到 PPT」是提示词级保证而非硬约束：模型仍可能不调用解析/渲染工具；后续可加 PPT 预览/渲染工具或在对 .pptx 写入前加权限确认（`permissions` 规则）作为增强，但超出模式层。
