# Work Interface contract (standalone 工作界面)

User decision: work mode is NOT an agent-mode option. It is a third top-level
interface beside **Agent** (chat) and **Fast Ide** (IDE). The Work interface
reuses the agent chat (ChatScreen / composer / side panel) under a completely
work-branded shell (own title bar, own sidebar, work chat chrome, work quick
prompts), and keeps the PPT workbench.

## Surfaces

`lib/workspace/workspace.dart`:

```dart
enum WorkspaceSurface { agent, work, ide }

// on Workspace:
WorkspaceSurface get surface;              // layout==ide ? ide : isWorkSurface ? work : agent
Future<void> setSurface(WorkspaceSurface s); // work -> layout=chat + workSurface=true; agent -> layout=chat + workSurface=false; ide -> layout=ide (keeps isWorkSurface as return memory)
```

Existing `isWorkSurface` / `setWorkSurface` (persisted `ui.workSurface`) and
`layout` (persisted `layout`) stay. `setSurface` persists through them and
notifies. `ChatSession.workSurface` keeps driving prompt notes; sessions are
synced by `syncWorkSurfaceSessions(workspace)`.

## New files (all under `lib/workmode/ui/`)

### `work_interface_switcher.dart`

```dart
Future<void> applySurface(Workspace workspace, WorkspaceSurface surface) async; // setSurface + syncWorkSurfaceSessions

class WorkInterfaceSwitcher extends StatelessWidget {
  const WorkInterfaceSwitcher({super.key, required this.workspace, this.compact = false});
  final Workspace workspace;
  final bool compact; // compact: icon-only segments with tooltips
}
```

- Three segments in a pill: Agent (`Icons.auto_awesome`), Work
  (`Icons.slideshow_outlined`), Fast Ide (`Icons.code`).
- Labels from l10n `workInterfaceAgent` / `workInterfaceWork` /
  `workInterfaceFastIde`; tooltip `workInterfaceSwitcherTooltip`.
- Keys: `ValueKey('surfaceAgent')`, `ValueKey('surfaceWork')`,
  `ValueKey('surfaceIde')`. Each segment: `Semantics(button: true,
  selected: surface == current, label: ...)`. Selected = accent fill + bold
  label + icon (not color alone). ListenableBuilder on `workspace`.
- Tap calls `unawaited(applySurface(workspace, surface))` (no-op if same).

### `work_title_bar.dart`

```dart
class WorkTitleBar extends StatelessWidget {
  const WorkTitleBar({
    super.key,
    required this.workspace,
    required this.controller,
    this.onToggleSidebar,
    this.sidebarShown = true,
    this.pinned = false,
    this.onTogglePin,
    this.onOpenSettings,
    this.onNewConversation,
    this.trafficLightsInset = 0,
    this.compact = false,
  });
  final Workspace workspace;
  final PptWorkController controller;
  final VoidCallback? onToggleSidebar;
  final bool sidebarShown;
  final bool pinned;
  final ValueChanged<bool>? onTogglePin;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onNewConversation;
  final double trafficLightsInset; // left padding for macOS traffic lights (0 on Windows)
  final bool compact;
}
```

- 40px work-branded strip, `AppColors.sidebarSurface` background, bottom
  `AppColors.partBorder` border, key `ValueKey('workTitleBar')`.
- Left: `trafficLightsInset` padding, `Icons.slideshow_outlined` accent icon,
  brand title `l10n.workModeName`, subtitle `l10n.workTitleBarSubtitle`
  (subtitle hidden when compact).
- Deck chip: ListenableBuilder(controller) → filename of
  `controller.activePath` (basename) or `l10n.workTitleBarSubtitle` fallback,
  key `ValueKey('workTitleBarDeck')`.
- Center/right: `WorkInterfaceSwitcher(workspace: workspace, compact: compact)`.
- Right: new conversation icon button (key `workTitleBarNewChat`, tooltip
  `l10n.workSidebarNewChat`), settings gear (key `workTitleBarSettings`,
  `l10n.workSidebarOpenSettings`), pin toggle (when `onTogglePin != null`,
  `Icons.push_pin_outlined` / `push_pin`), sidebar toggle (when
  `onToggleSidebar != null`, tooltip windowHideSidebar/windowShowSidebar from
  l10n, key `workTitleBarToggleSidebar`).
- All colors via `AppColors` / `themeColors`. No hardcoded theme colors.

### `work_conversation_list.dart`

```dart
class WorkConversationList extends StatelessWidget {
  const WorkConversationList({super.key, required this.workspace, this.current, this.onSelect});
  final Workspace workspace;
  final AgentThread? current;
  final ValueChanged<AgentThread>? onSelect;
}
```

- ListenableBuilder(workspace): lists `workspace.threads` that are not
  archived (`!thread.archived`), sorted by `updatedAt` desc.
- Row key `ValueKey('workConversation-${thread.id}')`; title
  `thread.localizedTitle(context.l10n)`; selected styling when
  `identical(thread, current ?? workspace.current)`; shows a small running
  dot when `thread.session.isStreaming`.
- Tap → `(onSelect ?? workspace.select)(thread)`.
- Empty: centered `l10n.workSidebarNoChats`.

### `work_sidebar.dart`

```dart
class WorkSidebar extends StatelessWidget {
  const WorkSidebar({
    super.key,
    required this.workspace,
    required this.controller,
    this.onNewConversation,
    this.onSelectConversation,
    this.onOpenSettings,
  });
}
```

- Key `ValueKey('workSidebar')`, background `AppColors.sidebarSurface`,
  right border `AppColors.partBorder`.
- Column top→bottom:
  1. Brand header: slideshow icon + `l10n.workModeName` + smaller
     `l10n.workTitleBarSubtitle`.
  2. New work chat button (key `ValueKey('workNewConversation')`,
     `l10n.workSidebarNewChat`, accent-styled, invokes onNewConversation).
  3. Section heading `l10n.workSidebarDecks`; `Expanded(flex: 5,
     PptWorkSidebar(controller: controller))`.
  4. Section heading `l10n.workSidebarChats`; `Expanded(flex: 2,
     WorkConversationList(workspace: workspace, current: workspace.current,
     onSelect: onSelectConversation))`.
  5. Footer settings row (key `ValueKey('workOpenSettings')`, label
     `l10n.workSidebarOpenSettings`, invokes onOpenSettings) when non-null.

### `work_chat.dart`

```dart
class WorkChatFrame extends StatelessWidget {
  const WorkChatFrame({
    super.key,
    required this.workspace,
    required this.controller,
    required this.child,
    this.onQuickPrompt,
    this.compact = false,
  });
  final Workspace workspace;
  final PptWorkController controller;
  final Widget child;               // the reused agent chat
  final ValueChanged<String>? onQuickPrompt; // fills the composer draft
  final bool compact;
}
```

- Column:
  1. Banner (key `ValueKey('workChatBanner')`, height ~34): accent-tinted
     container, slideshow icon, `l10n.workModeName` bold, deck filename chip
     (listens to controller), right-aligned `l10n.workChatBannerHint` (hidden
     when compact).
  2. Quick prompts bar (key `ValueKey('workQuickPrompts')`) when
     `onQuickPrompt != null`: horizontal `SingleChildScrollView` of outlined
     chips/buttons for the 5 l10n prompts:
     `workQuickPromptNewDeck`, `workQuickPromptFromOutline`,
     `workQuickPromptBeautify`, `workQuickPromptCheckLayout`,
     `workQuickPromptAddSlide`; each tap calls `onQuickPrompt(prompt)`. Chips
     keys `ValueKey('workQuickPrompt-0'..'4')`.
  3. `Expanded(child: child)`.
- All colors via `AppColors` / `themeColors`.

### `work_interface.dart`

```dart
class WorkInterface extends StatefulWidget {
  const WorkInterface({
    super.key,
    required this.workspace,
    required this.controller,
    required this.chat,
    this.onSelectConversation,
    this.onNewConversation,
    this.onQuickPrompt,
    this.onOpenSettings,
    this.pinned = false,
    this.onTogglePin,
    this.onToggleSidebar,       // null: WorkInterface's own sidebar toggle is local
    this.showTitleBar = true,
    this.titleBarInset = 0,
  });
  final Workspace workspace;
  final PptWorkController controller;
  final Widget chat;
  final ValueChanged<AgentThread>? onSelectConversation;
  final VoidCallback? onNewConversation;
  final ValueChanged<String>? onQuickPrompt;
  final VoidCallback? onOpenSettings;
  final bool pinned;
  final ValueChanged<bool>? onTogglePin;
  final VoidCallback? onToggleSidebar;
  final bool showTitleBar;
  final double titleBarInset;
}
```

- Key `ValueKey('workInterface')`.
- Owns sidebar visibility/width: default shown, width 300 (min 240, max 420),
  drag handle between sidebar and chat (MouseRegion resizeColumn + GestureDetector
  horizontal drag). Narrow (< 720): sidebar becomes an overlay drawer with
  scrim, closed by default; toggled by the title bar's sidebar button.
- Column: [`if (showTitleBar) WorkTitleBar(...)`, `Expanded(body)`].
  - Wide body: `Row([AnimatedContainer(width: shown ? width : 0, child:
    ClipRect(WorkSidebar)), drag handle, Expanded(WorkChatFrame(child: chat))])`.
  - Narrow body: `Stack([Positioned.fill(WorkChatFrame(...)), if drawerOpen
    scrim + Positioned(left:0, top:0, bottom:0, width: width, child: WorkSidebar)])`.
- Uses `AppColors.windowCanvas` background.

## l10n keys (three ARB files + generated `app_localizations*.dart`)

| key | zh | en | vi |
| --- | --- | --- | --- |
| workInterfaceAgent | 智能体 | Agent | Tác nhân |
| workInterfaceWork | 工作 | Work | Làm việc |
| workInterfaceFastIde | Fast Ide | Fast Ide | Fast Ide |
| workInterfaceSwitcherTooltip | 切换界面 | Switch interface | Chuyển giao diện |
| workTitleBarSubtitle | 演示文稿与文档工作台 | Presentation & document workspace | Không gian làm việc trình chiếu và tài liệu |
| workSidebarDecks | 演示文稿 | Presentation | Bản trình chiếu |
| workSidebarChats | 工作对话 | Work chats | Hội thoại làm việc |
| workSidebarNewChat | 新建工作对话 | New work chat | Cuộc trò chuyện làm việc mới |
| workSidebarNoChats | 还没有工作对话 | No work chats yet | Chưa có hội thoại làm việc nào |
| workSidebarOpenSettings | 设置 | Settings | Cài đặt |
| workChatBannerHint | 先看再改 · 改后核对渲染 | Inspect first · verify the render after edits | Xem trước khi sửa · kiểm tra bản render sau khi sửa |
| workQuickPromptNewDeck | 新建一份 16:9 的演示文稿，先给出 5 页大纲，再逐页生成。 | Create a new 16:9 presentation: outline 5 slides first, then build them one by one. | Tạo bài trình chiếu 16:9 mới: lập dàn ý 5 trang trước rồi dựng từng trang. |
| workQuickPromptFromOutline | 按下述大纲生成 PPT： | Build a PPT from this outline: | Tạo PPT theo dàn ý sau: |
| workQuickPromptBeautify | 美化当前演示文稿：统一配色与字号，精简要点，改善版式。 | Polish the current deck: unify colors and font sizes, tighten bullets, improve layout. | Làm đẹp bản trình chiếu hiện tại: thống nhất màu sắc và cỡ chữ, gọn ý chính, cải thiện bố cục. |
| workQuickPromptCheckLayout | 检查当前 PPT 的每一页，找出并修复溢出、重叠和截断问题。 | Check every slide of the current PPT and fix overflow, overlap and truncation. | Kiểm tra từng trang PPT hiện tại, tìm và sửa lỗi tràn, chồng lấn, cắt chữ. |
| workQuickPromptAddSlide | 在当前 PPT 末尾添加一页总结页。 | Add a summary slide at the end of the current PPT. | Thêm một trang tóm tắt vào cuối PPT hiện tại. |

Add `@key` description metadata in `app_en.arb` only (matching existing
convention). Run `flutter gen-l10n` (PATH=/d/DevTool/flutter/bin:$PATH).

## Integration (wave B)

- `lib/workbench.dart`:
  - `_workInterface = _workspace.isWorkSurface && !_showsIde && !_agentWindow && !_ideWindow`.
  - When true, `_buildContent(narrow)` returns a `WorkInterface` with
    `chat: _buildPanes(showToggle: false)` (reused agent chat), callbacks:
    onSelectConversation `_openAgent`, onNewConversation `_newAgent`,
    onQuickPrompt fills the current thread's draft and focuses input,
    onOpenSettings `openSettings`, pinned `_pinned`/`_setPinned`.
  - `_buildHeader()` passes `surfaceSwitcher: WorkInterfaceSwitcher(workspace: _workspace, compact: _narrow)` (and work-friendly params).
  - macOS `_buildMacChatTitleBar` also shows `WorkInterfaceSwitcher`.
- `lib/sidebar/sidebar.dart`: regular agent sidebar only — remove the
  `WorkSurfaceToggle` row and the work-surface branch (`PptWorkSidebar` +
  work thread list); drop `pptController` dependency.
- `lib/workspace/window_header/window_header.dart`: add
  `final Widget? surfaceSwitcher;` and render it in the centre of the strip
  (chat/work layouts, not over IDE, not under settings).
