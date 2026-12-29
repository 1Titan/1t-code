import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../../l10n/l10n.dart';
import '../../theme/app_theme.dart';
import '../../workspace/workspace.dart';
import '../live/ppt_work_controller.dart';

/// Adds presentation context and draft shortcuts above the existing chat.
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
  final Widget child;
  final ValueChanged<String>? onQuickPrompt;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const ValueKey('workChatBanner'),
          constraints: const BoxConstraints(minHeight: 34),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          color: AppColors.accent.withValues(alpha: 0.08),
          child: Row(
            spacing: 8,
            children: [
              Icon(Icons.slideshow_outlined, size: 16, color: AppColors.accent),
              Text(
                l10n.workModeName,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ListenableBuilder(
                    listenable: controller,
                    builder: (context, _) {
                      final path = controller.activePath;
                      if (path == null) return const SizedBox.shrink();
                      return Tooltip(
                        message: path,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            p.basename(path),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.text,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              if (!compact)
                Expanded(
                  child: Text(
                    l10n.workChatBannerHint,
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                  ),
                ),
            ],
          ),
        ),
        if (onQuickPrompt case final onPrompt?)
          _quickPrompts(context, onPrompt),
        Expanded(child: child),
      ],
    );
  }

  Widget _quickPrompts(BuildContext context, ValueChanged<String> onPrompt) {
    final l10n = context.l10n;
    final prompts = [
      l10n.workQuickPromptNewDeck,
      l10n.workQuickPromptFromOutline,
      l10n.workQuickPromptBeautify,
      l10n.workQuickPromptCheckLayout,
      l10n.workQuickPromptAddSlide,
    ];
    final style = OutlinedButton.styleFrom(
      foregroundColor: AppColors.text,
      side: BorderSide(color: AppColors.borderStrong),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      minimumSize: const Size(0, 32),
      maximumSize: Size(compact ? 180 : 240, double.infinity),
      textStyle: const TextStyle(fontSize: 12),
    );
    return SingleChildScrollView(
      key: const ValueKey('workQuickPrompts'),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        spacing: 8,
        children: [
          for (final (index, prompt) in prompts.indexed)
            Tooltip(
              message: prompt,
              excludeFromSemantics: true,
              child: OutlinedButton(
                key: ValueKey('workQuickPrompt-$index'),
                style: style,
                onPressed: () => onPrompt(prompt),
                child: Text(
                  prompt,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
