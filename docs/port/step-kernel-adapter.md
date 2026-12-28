# Step: 1t-code engine as a BaoCode `AgentKernel`

The legacy 1t-code engine restored in `packages/one_t_engine` (see
`docs/port/step-engine.md`) is wired into BaoCode's kernel abstraction as a
built-in kernel option: **id `one_t_engine`, display name `1t-code`**.

## Files

| File | Change |
| --- | --- |
| `lib/kernel/kernels/one_t_engine_kernel.dart` | New. `OneTEngineKernel`: full `AgentKernel` adapter (`KernelEventSource`). |
| `lib/kernel/kernels/one_t_engine_catalog.dart` | New. `OneTEngineCatalog`: `SessionCatalog` + `DeletesSessionIn` over `~/.1t-code/session`. |
| `lib/kernel/one_t_engine_kernel.dart` | New. Barrel re-exporting the two files above. |
| `lib/kernel/kernel_registry.dart` | Added the built-in descriptor `KernelRegistry.oneTEngine` and registered it in `KernelRegistry.all`. |
| `lib/kernel/kernel_types.dart` | Unchanged (no interface adaptation needed). |

No other files were modified; nothing is committed.

## Registration

```dart
static final KernelDescriptor oneTEngine = KernelDescriptor(
  id: 'one_t_engine',
  label: '1t-code',
  icon: Icons.terminal_rounded,
  description: '1t-code’s built-in Dart agent engine',
  create: (context) => OneTEngineKernel(oneTEngine, context),
  catalog: const OneTEngineCatalog(),
  isBuiltin: true,
);

static List<KernelDescriptor> _all = [claudeCode, oneTEngine];
```

- The descriptor is appended **after** Claude Code so the workspace's
  existing default (first kernel) stays Claude Code. Swap the order if
  1t-code should become the default.
- `KernelRegistry.use(...)` (used by tests with `MockKernels.all`) still
  replaces the list wholesale, unaffected.
- `catalog` is `OneTEngineCatalog`, which lists the engine's persisted
  sessions by project (`SessionStore.listSessions`) and deletes a session
  file (plus its empty timestamp folder).

## How the adapter picks the engine and its configuration

1. `prepare()` (and the first `send()`) starts a bundle lazily with
   `engine.Settings.load(cwd)`.
2. `Settings.load` layers, in order: `~/.1t-code/settings.json` (user) →
   `<cwd>/.1t-code/settings.json` (project) → `<cwd>/.1t-code/settings.local.json`
   (local) → `ONE_T_PROVIDER` / `ONE_T_MODEL` / `ONE_T_BASE_URL` /
   `ONE_T_MAX_TURNS` environment overrides. Data (sessions, credentials,
   memory, skills, commands) stays under `~/.1t-code` (`ONE_T_HOME` honoured
   by the engine).
3. `provider` chooses the engine provider: `anthropic` (Messages API),
   `openai` (Responses API), `openai-compatible` / `chat` (needs `baseUrl`),
   or `mock` (offline echo). API keys come from `apiKeyEnv`, the provider's
   default variable (`ANTHROPIC_API_KEY` / `OPENAI_API_KEY` /
   `ONE_T_API_KEY`) or `~/.1t-code/credentials.json` — resolved inside
   `engine.bootstrap` / `createProvider`.
4. `engine.bootstrap(cwd, settings, resumeSessionId, modelOverride,
   modeOverride, askUser, onStatus)` builds the engine's tool registry
   (Read/Write/Edit/MultiEdit/PreciseEdit/NotebookEdit/Glob/Grep/Bash/
   BashOutput/KillShell/WebFetch/WebSearch/TodoWrite/Task/Skill/
   AskUserQuestion), permission engine, hooks, skills/commands/output styles,
   MCP servers (settings `mcpServers` + `<cwd>/.1t-code/mcp.json`), sandbox
   detection and `SessionStore` (`~/.1t-code/session`).
5. Model choices shown in the model picker are derived from the active
   provider in settings: `model` (effective) + `providers.<name>.defaultModel`
   + keys of `providers.<name>.models` (excluding `*`) + `KernelContext.settings['model']`
   and the resumed session's model when present. Option description shows the
   provider name and context window (override or `lookupModelSpec` catalog).
6. Permission choices map the engine's `PermissionMode` enum 1:1:
   `default`, `acceptEdits`, `auto`, `plan`, `bypassPermissions` (shown as
   Default / Accept edits / Auto / Plan / Full access, the last with a
   caution badge).
7. Thinking-effort choices map the engine's `ThinkingLevel` enum 1:1:
   `off`, `low`, `medium`, `high`, `max`.

If the project folder does not exist, health fails with `missingFolder`.
If settings or provider setup throws (e.g. missing API key), health becomes
`KernelHealthStatus.failed` with the engine's `HarnessError.userMessage()`
and detail; `restart()` cancels any turn, disposes the bundle, reloads
settings and starts again.

## Capabilities

Implemented interfaces:

- `SelectsModel` — `Engine.setModel`; `model_changed` event keeps the reported
  selection in sync.
- `SelectsPermission` — `Engine.setMode`; `mode_changed` keeps it in sync.
  (`SelectsMode` is intentionally not declared: the engine has one combined
  permission/mode enum, so exposing it twice would duplicate the picker.)
- `SelectsEffort` — `Engine.setThinkingLevel` via `ModelSetting`.
- `ProvidesCommands` — `/compact` (handled by the adapter with
  `Engine.compact()`; errors appear as an error notice).
- `ReportsContext` — context window from the provider's
  `ProviderCapabilities` (fallback: model catalog, then 200 000).
- `QueuesMessages` — a message sent while a turn runs is queued in the
  adapter (shown as queued), supports cancel/move/send-now; `sendQueuedNow`
  (and `KernelTurn.now`) interrupts the running turn via `Engine.cancel()`.
- `AcceptsImages` — `KernelTurn.images` converted from bytes to base64
  `engine.ImageAttachment` and passed to `Engine.submit`.
- `LoadsHistory` — resumed sessions (`KernelContext.resume`) rebuild prior
  `ChatItem`s from the stored `AgentEvent`s and emit one
  `HistoryPrepended`; no earlier-history paging (all stored events load at
  once).
- `SessionCatalog` via descriptor catalog (`OneTEngineCatalog`).

Not implemented (UI hides these facets): `ManagesMcpServers`,
`RunsBackgroundTasks` / task list, `RevertsChanges`, `WatchesEdits`,
`RewindsConversation`, `ForksConversation`, `RenamesSession`,
`ReportsUsage` / `ReportsUsageLimit`, `ReportsModelFallback`,
`ConfirmsModelSwitch`, `StartsPlans`, `SuggestsFiles`, `DynamicCapabilities`.

## Turn and event translation

`send(turn)`:
- dedupes by `turn.id`; if idle emits `ItemUpserted` (user message) +
  `TurnStarted` and calls `Engine.submit(text, images)`;
- `turn.notes` are appended to the text sent to the engine (not shown in the
  user item);
- if busy, queues the turn and emits the user item with `queued: true`
  (`QueueReordered` when ordering changes).

Engine `AgentEvent`s → `KernelEvent`s:

| Engine event | Kernel event |
| --- | --- |
| `session_started` | updates `sessionId`, `KernelInfoChanged` |
| `turn_started` (per model round) | starts a new streaming round |
| `assistant_delta` | `ItemUpserted(streaming: true)` first, then `TextDelta` on an `AssistantTextItem` id `<turnId>:text:<round>` |
| `thinking_delta` | `ThinkingItem` streaming + `TextDelta` with estimated tokens |
| `assistant_message` | `ItemCompleted` for streamed text/thinking (or `ItemUpserted` when the provider did not stream) |
| `tool_call` | `ItemUpserted` — `TerminalItem` for `Bash`, `ToolCallItem` otherwise (built-in names mapped to `ToolKind`; `mcp__server__tool` → `ToolKind.mcp`), status `running` |
| `tool_result` | same item id updated with `succeeded` / `failed` / `denied` (permission-denied messages) and output |
| `permission_requested` | `InteractionRequested(ApprovalRequest)` with command/diff/text preview, model note + reason, "Always allow …" label |
| `permission_decided` | `InteractionResolved` for the pending approval |
| `context_compacted` | `NoticeItem(NoticeKind.compaction, compaction: CompactionNote(auto: true))` |
| `mode_changed` / `model_changed` / `thinking_level_changed` | updates reported choices + `KernelInfoChanged` |
| `turn_completed` | captures `TokenUsage` + cost (stored on `TurnEnded.usage`) |
| `cancelled` | marks the turn interrupted |
| `error` / `info` | `NoticeItem` (error / info) with id `notice:<seq>` |
| `user_message`, `tool_input_delta`, `tool_progress`, `todo_updated`, `checkpoint`, `task_started`, `task_completed`, `session_forked`, `rewound` | not forwarded |

When `Engine.submit`'s future completes (normal end, error, cancel or
`/compact`) the adapter settles open streaming items, emits `UsageReported`
with an estimated context size, emits `TurnEnded` (with worked duration and
usage), and starts the next queued turn.

`answer(requestId, answer)`:
- `ApprovalRequest` → `Engine.answerPermission(allow, always, id)`:
  `allowOnce` / `allowAlways` allow (`always` adds the session rule and
  persists it to `<cwd>/.1t-code/settings.local.json`, as the engine does),
  `deny` refuses. Resolution is emitted when `permission_decided` arrives.
- `QuestionRequest` (from the engine's `AskUserQuestion` tool via the
  `askUser` callback) → returns the picked labels (or typed text) as the tool
  answer; skipped/dismissed returns null.

`cancel()` cancels the engine's `CancelToken`, marks the turn interrupted and
dismisses pending questions; engine-side `cancel()` resolves pending
permissions as denials so the engine can finish its turn.

`release()` disposes the bundle only while idle; the next use reopens the
same session id from `SessionStore` (`restoreFrom` replays its events), so
the conversation continues. `dispose()` cancels, disposes the bundle and
completes `stopped`.

## Verification

```
export PATH="/d/DevTool/flutter/bin:$PATH"
cd /d/31702/1t-code && flutter analyze lib/kernel
```

Result: no errors; only the pre-existing `deprecated_member_use` info for
`package:flutter/material.dart` (baseline 7, plus the same import in the new
kernel file) — `8 issues found`, all `info`.

## Known limitations

- Model switching changes the model id on the current provider only; it does
  not switch provider definitions from settings. To offer more models, list
  them under `providers.<name>.models` in `~/.1t-code/settings.json` or set
  `ONE_T_MODEL`.
- Engine notices/approval reasons are whatever the engine emits (mostly
  Chinese strings); adapter-authored labels are English.
- No file-change review (`FileEdited`), revert, rewind, fork or session
  rename; no MCP server management panel; engine background shell tasks
  (`task_started`/`task_completed`) and todos are not surfaced as kernel
  tasks or items; no account usage/limits reporting.
- The engine's `Settings.load` also reads `<cwd>/.1t-code` project files and
  `ONE_T_*` env vars in addition to `~/.1t-code/settings.json`.
