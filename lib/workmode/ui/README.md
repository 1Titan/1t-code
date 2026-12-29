# PPT work sidebar UI (`lib/workmode/ui`)

Dedicated sidebar panel for the PPT work surface. It talks to
`PptWorkController` (`lib/workmode/live/ppt_work_controller.dart`) and renders
the open presentation's outline, editable fields and rendered slide preview.

## Files

| File | Role |
| --- | --- |
| `ppt_sidebar.dart` | Library entry: `PptWorkSidebar` widget + state (field sync without stealing focus, debounced saves, image cache eviction, action handlers). Declares the `part` files below. |
| `ppt_sidebar_parts.dart` | Part: header, icon button, empty state, primary/secondary button styles, spinner, page chips and add/delete controls. |
| `ppt_sidebar_fields.dart` | Part: UI label constants, activity-input helpers, editable text field, typewriter preview field for model edits, live activity bar. |
| `ppt_sidebar_status.dart` | Part: rendered preview image with placeholder, save status/error row, hint footer. |
| `ppt_sidebar_dialog.dart` | Part: open-PPT dialog with path input and in-memory recent list. |

## Behavior notes

- Text fields are only overwritten from the controller outline when unfocused
  and no user typing/save is in flight, so edits never lose focus or caret.
- While `liveActivity` reports a `ppt_edit` (`update_slide` / `set_title`) for
  the selected slide, changed fields show a read-only typewriter preview with
  blinking cursor; the controller's refresh then lands the real values.
- Preview PNGs are reloaded by evicting `FileImage` when the file's
  mtime/size changes (same path is re-rendered on every save).
- All colors come from `AppColors` / `themeColors`; no hardcoded theme colors.
