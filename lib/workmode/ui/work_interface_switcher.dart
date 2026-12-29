import 'dart:async';

import 'package:flutter/material.dart';

import '../../ide/terminal/terminal_colors.dart' show terminalContrast;
import '../../l10n/l10n.dart';
import '../../sidebar/work_surface_toggle.dart' show syncWorkSurfaceSessions;
import '../../theme/app_theme.dart';
import '../../workspace/workspace.dart';

/// Switches the workspace and keeps open conversations' prompt notes in sync.
Future<void> applySurface(Workspace workspace, WorkspaceSurface surface) async {
  if (workspace.surface == surface) return;
  await workspace.setSurface(surface);
  syncWorkSurfaceSessions(workspace);
}

class WorkInterfaceSwitcher extends StatelessWidget {
  const WorkInterfaceSwitcher({
    super.key,
    required this.workspace,
    this.compact = false,
  });

  final Workspace workspace;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final pill = Container(
      height: 30,
      padding: const EdgeInsets.all(2),
      decoration: ShapeDecoration(
        color: AppColors.code,
        shape: StadiumBorder(side: BorderSide(color: AppColors.border)),
      ),
      child: ListenableBuilder(
        listenable: workspace,
        builder: (context, _) {
          final current = workspace.surface;
          Widget segment(
            Key key,
            WorkspaceSurface surface,
            IconData icon,
            String label,
          ) => Flexible(
            child: _SurfaceSegment(
              key: key,
              icon: icon,
              label: label,
              compact: compact,
              selected: surface == current,
              onTap: () => unawaited(applySurface(workspace, surface)),
            ),
          );

          return Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              segment(
                const ValueKey('surfaceAgent'),
                WorkspaceSurface.agent,
                Icons.auto_awesome,
                l10n.workInterfaceAgent,
              ),
              segment(
                const ValueKey('surfaceWork'),
                WorkspaceSurface.work,
                Icons.slideshow_outlined,
                l10n.workInterfaceWork,
              ),
              segment(
                const ValueKey('surfaceIde'),
                WorkspaceSurface.ide,
                Icons.code,
                l10n.workInterfaceFastIde,
              ),
            ],
          );
        },
      ),
    );
    return Semantics(
      container: true,
      label: l10n.workInterfaceSwitcherTooltip,
      child: compact
          ? pill
          : Tooltip(
              message: l10n.workInterfaceSwitcherTooltip,
              excludeFromSemantics: true,
              child: pill,
            ),
    );
  }
}

class _SurfaceSegment extends StatelessWidget {
  const _SurfaceSegment({
    super.key,
    required this.icon,
    required this.label,
    required this.compact,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool compact;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected
        ? terminalContrast(AppColors.text, AppColors.accent)
        : AppColors.textMuted;
    final button = Material(
      color: selected ? AppColors.accent : AppColors.code,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        hoverColor: selected ? null : AppColors.hover,
        onTap: onTap,
        child: ExcludeSemantics(
          child: compact
              ? SizedBox(
                  width: 32,
                  child: Icon(icon, size: selected ? 17 : 15, color: foreground),
                )
              : Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 9),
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
      ),
    );
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: label,
      child: compact
          ? Tooltip(message: label, excludeFromSemantics: true, child: button)
          : button,
    );
  }
}
