import 'package:flutter/material.dart';

import '../chat/widgets/hover_builder.dart';
import '../l10n/l10n.dart';
import '../theme/app_theme.dart';
import '../workspace/workspace.dart';

/// Switches [workspace] to the work surface (PPT sidebar) or back to coding,
/// and brings every open conversation along so its prompt notes follow.
Future<void> applyWorkSurface(Workspace workspace, bool work) async {
  await workspace.setWorkSurface(work);
  syncWorkSurfaceSessions(workspace);
}

/// Copies [Workspace.isWorkSurface] onto every open [ChatSession], so a
/// conversation left on another surface follows the switch.
void syncWorkSurfaceSessions(Workspace workspace) {
  final work = workspace.isWorkSurface;
  for (final thread in workspace.threads) {
    if (!thread.isOpen) continue;
    final session = thread.session;
    if (session.workSurface != work) session.setWorkSurface(work);
  }
}

/// The "编程 | 工作" switch shown at the top of the sidebar, above New chat.
///
/// Two segments in a pill: the selected one is filled with the accent color
/// and its label is bold with an icon, so the choice reads without color.
class WorkSurfaceToggle extends StatelessWidget {
  const WorkSurfaceToggle({
    super.key,
    required this.work,
    required this.onChanged,
    this.compact = false,
  });

  /// Whether the work surface is on.
  final bool work;

  /// Called with the surface picked: `true` for work, `false` for coding.
  final ValueChanged<bool> onChanged;

  /// Rail-sized: a single icon button that toggles the surface.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (compact) {
      return Tooltip(
        message: l10n.workSurfaceToggleTooltip,
        waitDuration: const Duration(milliseconds: 500),
        child: Semantics(
          button: true,
          toggled: work,
          label: l10n.workSurfaceToggleTooltip,
          child: HoverBuilder(
            cursor: SystemMouseCursors.click,
            builder: (context, hovered) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onChanged(!work),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: work
                      ? AppColors.accent
                      : hovered
                      ? AppColors.hover
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(
                  work ? Icons.work_outline : Icons.code,
                  size: 16,
                  color: work ? _onAccent : AppColors.textMuted,
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Tooltip(
      message: l10n.workSurfaceToggleTooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: Semantics(
        container: true,
        label: l10n.workSurfaceToggleTooltip,
        child: Container(
          height: 30,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: AppColors.code,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: _ToggleSegment(
                  key: const ValueKey('workSurfaceCoding'),
                  icon: Icons.code,
                  label: l10n.workSurfaceCoding,
                  selected: !work,
                  onTap: () => _pick(false),
                ),
              ),
              Expanded(
                child: _ToggleSegment(
                  key: const ValueKey('workSurfaceWork'),
                  icon: Icons.work_outline,
                  label: l10n.workSurfaceWork,
                  selected: work,
                  onTap: () => _pick(true),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color get _onAccent =>
      ThemeData.estimateBrightnessForColor(AppColors.accent) == Brightness.dark
      ? Colors.white
      : Colors.black;

  void _pick(bool value) {
    if (value != work) onChanged(value);
  }
}

class _ToggleSegment extends StatelessWidget {
  const _ToggleSegment({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final onAccent =
        ThemeData.estimateBrightnessForColor(AppColors.accent) ==
            Brightness.dark
        ? Colors.white
        : Colors.black;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: HoverBuilder(
        cursor: SystemMouseCursors.click,
        builder: (context, hovered) {
          final foreground = selected
              ? onAccent
              : hovered
              ? AppColors.text
              : AppColors.textMuted;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                color: selected
                    ? AppColors.accent
                    : hovered
                    ? AppColors.hover
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
              ),
              alignment: Alignment.center,
              child: ExcludeSemantics(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 13, color: foreground),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: foreground,
                          fontSize: 12,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
