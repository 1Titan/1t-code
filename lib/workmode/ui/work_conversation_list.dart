import 'package:flutter/material.dart';

import '../../ide/ide_list.dart';
import '../../l10n/l10n.dart';
import '../../theme/app_theme.dart';
import '../../workspace/workspace.dart';

class WorkConversationList extends StatelessWidget {
  const WorkConversationList({
    super.key,
    required this.workspace,
    this.current,
    this.onSelect,
  });

  final Workspace workspace;
  final AgentThread? current;
  final ValueChanged<AgentThread>? onSelect;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: workspace,
      builder: (context, _) {
        final threads = workspace.threads.where((t) => !t.archived).toList()
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        if (threads.isEmpty) {
          return Center(
            child: Text(
              context.l10n.workSidebarNoChats,
              style: TextStyle(color: AppColors.textMuted, fontSize: 12.5),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 4),
          itemCount: threads.length,
          itemBuilder: (context, index) {
            final thread = threads[index];
            final selected = identical(thread, current ?? workspace.current);
            return IdeListRow(
              key: ValueKey('workConversation-${thread.id}'),
              height: 32,
              selected: selected,
              keepSelectionActive: true,
              onTap: () => (onSelect ?? workspace.select)(thread),
              builder: (context, _) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        thread.localizedTitle(context.l10n),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: selected
                              ? AppColors.textPrimary
                              : AppColors.text,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    if (thread.session.isStreaming) ...[
                      const SizedBox(width: 8),
                      Icon(Icons.circle, size: 7, color: AppColors.accent),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
