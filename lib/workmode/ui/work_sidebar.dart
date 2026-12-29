import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../theme/app_theme.dart';
import '../../workspace/workspace.dart';
import '../live/ppt_work_controller.dart';
import 'ppt_sidebar.dart';
import 'work_conversation_list.dart';

class WorkSidebar extends StatelessWidget {
  const WorkSidebar({
    super.key,
    required this.workspace,
    required this.controller,
    this.onNewConversation,
    this.onSelectConversation,
    this.onOpenSettings,
  });

  final Workspace workspace;
  final PptWorkController controller;
  final VoidCallback? onNewConversation;
  final ValueChanged<AgentThread>? onSelectConversation;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      key: const ValueKey('workSidebar'),
      decoration: BoxDecoration(
        color: AppColors.sidebarSurface,
        border: Border(right: BorderSide(color: AppColors.partBorder)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _BrandHeader(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: FilledButton.icon(
              key: const ValueKey('workNewConversation'),
              onPressed: onNewConversation,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.accent.withValues(alpha: 0.14),
                foregroundColor: AppColors.textPrimary,
                iconColor: AppColors.accent,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              icon: const Icon(Icons.add, size: 18),
              label: Text(l10n.workSidebarNewChat),
            ),
          ),
          _SectionHeading(l10n.workSidebarDecks),
          Expanded(flex: 5, child: PptWorkSidebar(controller: controller)),
          _SectionHeading(l10n.workSidebarChats),
          Expanded(
            flex: 2,
            child: ListenableBuilder(
              listenable: workspace,
              builder: (context, _) => WorkConversationList(
                workspace: workspace,
                current: workspace.current,
                onSelect: onSelectConversation,
              ),
            ),
          ),
          if (onOpenSettings != null) ...[
            Divider(height: 1, color: AppColors.partBorder),
            TextButton.icon(
              key: const ValueKey('workOpenSettings'),
              onPressed: onOpenSettings,
              style: TextButton.styleFrom(
                alignment: AlignmentDirectional.centerStart,
                foregroundColor: AppColors.text,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                shape: const RoundedRectangleBorder(),
              ),
              icon: const Icon(Icons.settings_outlined, size: 17),
              label: Text(l10n.workSidebarOpenSettings),
            ),
          ],
        ],
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Icon(Icons.slideshow_outlined, size: 24, color: AppColors.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.workModeName,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  l10n.workTitleBarSubtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
        child: Text(
          label,
          style: TextStyle(
            color: AppColors.textMuted,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
