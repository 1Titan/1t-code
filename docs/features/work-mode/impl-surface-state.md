# Work surface state (ss-state)

## Workspace (`lib/workspace/workspace.dart`)
- `bool get isWorkSurface` — whether the PPT work surface replaces the regular sidebar.
- `Future<void> setWorkSurface(bool value)` — updates state, `notifyListeners()`, and persists as `ui.workSurface` in the preferences JSON (`preferences['ui']['workSurface']`, read back on `load()`; legacy top-level `workSurface` also accepted). Default `false`.

## ChatSession (`lib/chat/chat_session.dart`)
- `bool get workSurface` / `void setWorkSurface(bool value)` — external switch driven by the sidebar toggle/Workbench. Notifies listeners; never selects a kernel mode. Switching on clears the legacy `_localWorkMode` overlay and keeps the kernel on `agent` (unless it natively offers `work`).
- `isWorkMode` = `workSurface || _localWorkMode || kernel.mode.selected == 'work'` (old kernel-mode / local-overlay semantics kept for compatibility).
- `_workModeNotes()` is driven purely by `isWorkMode`: `_toldWorkMode` is untouched by `setWorkSurface`, so the next send after switching on carries the entry note + turn reminder, and the next send after switching off carries the exit note; while on, each turn gets the short reminder.

## Hiding `work` from the mode picker
- `lib/chat/work_mode.dart`: new `withoutWorkModeOption(List<KernelOption>)` filters `id == kWorkModeId`.
- Composer `_buildModePicker` filters `work` out of both editor and dock pickers (even if the kernel returns it); if the session's selected mode is hidden (`work`), the picker shows `agent` (or the first visible option). Mapping back to `mode.onSelected` still uses the session's real options.
- Composer `_nextMode` (Shift+Tab) cycles only the filtered options: dock `agent → ask → plan → Orchestrator → agent`, editors `agent → ask → plan → agent`.
- `session.modes` itself still includes `work` for backward compatibility.

## Tests to sync (not changed here)
- `test/chat/work_mode_test.dart`: picker widget test expects 「工作模式」 in the picker and Shift+Tab order `agent → work → ask → plan`; switch those to `setWorkSurface` / new cycle order. Session-level mode-switching tests still pass via `modes.onSelected(work)`.
- `test/composer_test.dart`, `test/chat/orchestrator_mode_picker_test.dart`: any Shift+Tab sequence expecting `work` between `agent` and `ask`.
- `test/workspace/work_mode_persistence_test.dart`: mode picking via `modes.onSelected` remains valid; add surface persistence round-trip for `isWorkSurface` / `setWorkSurface`.
