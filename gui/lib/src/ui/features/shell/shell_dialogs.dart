import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../application/application.dart';
import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';
import '../dialogs/info_dialog.dart';
import '../dialogs/model_picker_dialog.dart';
import '../dialogs/resume_picker_dialog.dart';

/// 显示统一确认弹窗并返回用户是否确认（默认焦点在取消按钮）。
Future<bool> showShellConfirm(
  BuildContext context, {
  required String title,
  String? message,
  required String confirmLabel,
  ConfirmTone tone = ConfirmTone.danger,
}) async {
  final result = await showAppDialog<bool>(
    context: context,
    builder: (dialogContext) => ConfirmDialog(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      tone: tone,
      onConfirm: () {},
    ),
  );
  return result == true;
}

class _InfoDialogHost extends StatefulWidget {
  const _InfoDialogHost({required this.chat, required this.kind});

  final ChatController chat;
  final InfoKind kind;

  @override
  State<_InfoDialogHost> createState() => _InfoDialogHostState();
}

class _InfoDialogHostState extends State<_InfoDialogHost> {
  InfoReport? _report;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final report = await widget.chat.loadInfoReport(widget.kind);
      if (!mounted) return;
      setState(() {
        _report = report;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _readableError(error);
        _loading = false;
      });
    }
  }

  String _readableError(Object error) {
    try {
      final dynamic dynamicError = error;
      final Object? message = dynamicError.message;
      if (message is String && message.trim().isNotEmpty) return message;
    } on Object {
      // 非端口异常没有 message 字段时回退到通用文案。
    }
    return 'gui.shared.error.unknown';
  }

  @override
  Widget build(BuildContext context) {
    final report =
        _report ??
        InfoReport(
          kind: widget.kind,
          titleKey: 'gui.dialog.info.title.${widget.kind.name}',
          sections: const [],
        );
    return InfoDialog(
      report: report,
      isLoading: _loading,
      error: _error,
      onRetry: _load,
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: EdgeInsets.only(bottom: t.space2),
      child: FocusableAction(
        semanticLabel: title,
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.all(t.space3),
          decoration: BoxDecoration(
            color: selected ? t.primaryWeak : t.surface,
            borderRadius: BorderRadius.circular(t.radiusMd),
            border: Border.all(color: selected ? t.primary : t.borderSubtle),
          ),
          child: Row(
            children: [
              Expanded(child: _texts(t)),
              if (selected) ...[
                SizedBox(width: t.space2),
                Icon(Icons.check, size: t.iconSm, color: t.primary),
                SizedBox(width: t.space1),
                Text(
                  tr('gui.shared.current'),
                  style: TextStyle(color: t.textMuted, fontSize: t.textXs),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _texts(AppTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: TextStyle(
            color: t.text,
            fontSize: t.textSm,
            fontWeight: t.weightMedium,
            height: t.leadingNormal,
          ),
        ),
        if (subtitle.isNotEmpty)
          Text(
            subtitle,
            style: TextStyle(
              color: t.textMuted,
              fontSize: t.textXs,
              height: t.leadingNormal,
            ),
          ),
      ],
    );
  }
}

class _ModeMenuDialog extends StatelessWidget {
  const _ModeMenuDialog({required this.current});

  final PermissionModeOption current;

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: tr('gui.cmd.mode'),
      actions: [
        AppButton(
          label: tr('gui.shared.cancel'),
          variant: AppButtonVariant.secondary,
          autofocus: true,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final option in PermissionModeOption.values)
            _ChoiceRow(
              key: Key('mode-option-${option.label}'),
              title: tr('mode.${option.label}.name'),
              subtitle: option == PermissionModeOption.bypassPermissions
                  ? tr('gui.confirm.bypassPermissions.body')
                  : '',
              selected: option == current,
              onTap: () => Navigator.of(context).maybePop(option),
            ),
        ],
      ),
    );
  }
}

class _ThinkingMenuDialog extends StatelessWidget {
  const _ThinkingMenuDialog({required this.current});

  final ThinkingOption current;

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: tr('gui.thinking.label'),
      actions: [
        AppButton(
          label: tr('gui.shared.cancel'),
          variant: AppButtonVariant.secondary,
          autofocus: true,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final option in ThinkingOption.values)
            _ChoiceRow(
              key: Key('thinking-option-${option.name}'),
              title: tr('gui.thinking.${option.name}'),
              subtitle: '',
              selected: option == current,
              onTap: () => Navigator.of(context).maybePop(option),
            ),
        ],
      ),
    );
  }
}

InfoKind _infoKindFor(ChatDialogRequest request) {
  final explicit = request.infoKind;
  if (explicit != null) return explicit;
  for (final kind in InfoKind.values) {
    if (kind.name == request.kind.name) return kind;
  }
  return InfoKind.help;
}

Future<void> _selectModel(ChatController chat, String id) async {
  chat.clearCommandError();
  await chat.setModel(id);
  final error = chat.lastCommandError;
  if (error != null) throw StateError(error);
}

/// 按 [ChatDialogRequest] 打开对应弹层（信息 / 模型 / 会话 / 模式 / 思考 / 确认）。
Future<void> showRequestedDialog({
  required BuildContext context,
  required AppController controller,
  required ChatDialogRequest request,
}) async {
  final chat = controller.chat;
  switch (request.kind) {
    case ChatDialogKind.help:
    case ChatDialogKind.stats:
    case ChatDialogKind.context:
    case ChatDialogKind.cost:
    case ChatDialogKind.todos:
    case ChatDialogKind.skills:
    case ChatDialogKind.agents:
    case ChatDialogKind.mcp:
    case ChatDialogKind.doctor:
    case ChatDialogKind.permissions:
      await showAppDialog<void>(
        context: context,
        builder: (_) =>
            _InfoDialogHost(chat: chat, kind: _infoKindFor(request)),
      );
      return;
    case ChatDialogKind.modelPicker:
      await showAppDialog<void>(
        context: context,
        builder: (_) => ModelPickerDialog(
          loadModels: chat.loadModels,
          currentModel: chat.model,
          onSelect: (id) => _selectModel(chat, id),
        ),
      );
      return;
    case ChatDialogKind.sessionPicker:
      final query = request.query;
      if (query != null) {
        await controller.sessions.refresh(query: query);
      }
      if (!context.mounted) return;
      await showAppDialog<void>(
        context: context,
        builder: (_) => ResumePickerDialog(
          sessions: controller.sessions,
          onSelect: (id) => controller.switchSession(id),
          onNew: () => unawaited(controller.newSession()),
          onFork: (_) => controller.forkCurrent(),
        ),
      );
      return;
    case ChatDialogKind.modeMenu:
      final mode = await showAppDialog<PermissionModeOption>(
        context: context,
        builder: (_) => _ModeMenuDialog(current: chat.mode),
      );
      if (mode == null || !context.mounted) return;
      if (mode == PermissionModeOption.bypassPermissions) {
        final ok = await showShellConfirm(
          context,
          title: tr('gui.confirm.bypassPermissions.title'),
          message: tr('gui.confirm.bypassPermissions.body'),
          confirmLabel: tr('gui.confirm.bypassPermissions.action'),
        );
        if (!ok) return;
      }
      await chat.setMode(mode);
      return;
    case ChatDialogKind.thinkingSelector:
      final level = await showAppDialog<ThinkingOption>(
        context: context,
        builder: (_) => _ThinkingMenuDialog(current: chat.thinkingLevel),
      );
      if (level == null) return;
      await chat.setThinkingLevel(level);
      return;
    case ChatDialogKind.quitConfirm:
      final ok = await showShellConfirm(
        context,
        title: tr('gui.composer.confirm.exit'),
        confirmLabel: tr('gui.confirm.quitRunning.action'),
      );
      if (!ok) return;
      chat.cancel();
      SystemNavigator.pop();
      return;
    case ChatDialogKind.clearConfirm:
      final count = request.count ?? 0;
      final ok = await showShellConfirm(
        context,
        title: tr('gui.composer.confirm.clear', vars: {'count': '$count'}),
        confirmLabel: tr('gui.cmd.clear'),
      );
      if (!ok) return;
      await chat.clearTranscript();
      return;
  }
}
