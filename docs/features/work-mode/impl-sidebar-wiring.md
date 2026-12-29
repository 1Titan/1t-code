# Sidebar wiring — work surface toggle ↔ PPT sidebar

## New files
- `lib/sidebar/work_surface_toggle.dart`
  - `WorkSurfaceToggle({required bool work, required ValueChanged<bool> onChanged, bool compact = false})`:
    two-segment pill 「编程 | 工作」 (l10n `workSurfaceCoding` / `workSurfaceWork`,
    tooltip `workSurfaceToggleTooltip`). Selected segment: accent fill + bold label +
    icon + `Semantics(selected: true)` (not color alone); keys `workSurfaceCoding` /
    `workSurfaceWork`. `compact: true` renders a single rail-sized icon button.
  - `applyWorkSurface(Workspace, bool)`: calls `workspace.setWorkSurface` then
    `syncWorkSurfaceSessions`.
  - `syncWorkSurfaceSessions(Workspace)`: copies `workspace.isWorkSurface` onto every
    **open** `ChatSession` (`thread.isOpen` only, so lazy sessions are not opened
    needlessly) whose `workSurface` differs.

## Wired changes
- `lib/sidebar/sidebar.dart`
  - `Sidebar` gains optional `pptController` (`PptWorkController?`, default null) —
    existing callers unchanged.
  - `_buildContent`: `WorkSurfaceToggle` placed at the very top of the sidebar, above
    the 「新对话」 button (docked sidebar and narrow drawer share the same build; no
    sidebar rail exists in this codebase, `compact` is provided for future use).
  - Work surface (`workspace.isWorkSurface && pptController != null`): below the 「新对话」
    button the sidebar shows `Expanded(flex: 3, PptWorkSidebar(controller))`, a thin
    「智能体」 heading, then `Expanded(flex: 2, _buildList())` as the compact entry to the
    project conversations; Plugins/Search/Customize/Stash rows and grouping bar are
    hidden there. Without a controller the regular list stays (safe fallback for
    standalone Sidebar mounts).
  - Toggle handler: `unawaited(applyWorkSurface(_workspace, work))`; it never changes
    workspace selection, so the current conversation/chat stays open and usable.
  - Initial state: read directly from `_workspace.isWorkSurface` (persisted under
    `ui.workSurface` by ss-state), so startup restores the last surface.
  - `_buildWorkThreadsHeader()`: divider + 「智能体」 label.
- `lib/workbench.dart`
  - Creates one `PptWorkController` per Workbench state (`_pptController`) and
    disposes it in `dispose()`; passed to `Sidebar(pptController: _pptController)`.
  - `_scheduleWorkSurfaceSync` listener on `_workspace` (registered in `initState`,
    removed in `dispose`, called once at init): post-frame `syncWorkSurfaceSessions`,
    covering sessions opened lazily during build, conversation/page switches and
    new sessions created while the work surface is on.

## Dependencies relied on
- `Workspace.isWorkSurface` / `setWorkSurface` (ss-state, present).
- `ChatSession.workSurface` / `setWorkSurface` (ss-state, present; notes injection is
  handled by the session on next send).
- `PptWorkController` (`lib/workmode/live/ppt_work_controller.dart`, ss-ppt-live) and
  `PptWorkSidebar` (`lib/workmode/ui/ppt_sidebar.dart`, ss-ppt-sidebar).
- l10n `workSurfaceCoding` / `workSurfaceWork` / `workSurfaceToggleTooltip` (ss-l10n,
  generated and present) plus existing `sidebarAgents`.

## Verification
- `flutter analyze lib/sidebar lib/workbench.dart` → 0 errors (5 pre-existing
  `deprecated_member_use` infos on `package:flutter/material.dart` imports).

## Notes for ss-tests
- Keys `workSurfaceCoding` / `workSurfaceWork` on the two segments; labels come from
  l10n (中文「编程」「工作」).
- A standalone `Sidebar` without `pptController` still toggles `workspace.isWorkSurface`
  but keeps the coding layout; pass a `PptWorkController` to see the PPT panel.
- Work layout height split: PPT panel 3 : conversation list 2.
