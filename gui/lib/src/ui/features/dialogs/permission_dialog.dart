import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/domain.dart';
import '../../../application/application.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';
import '_dialog_common.dart';
import '_dialog_shell.dart';

part '_permission_parts.dart';

/// 权限回答回调；[always] 为 true 表示本会话始终允许。
typedef PermissionAnswerCallback = Future<void> Function(
  String id,
  bool allow, {
  bool always,
});

enum _Decision { allowOnce, allowAlways, deny }

/// 权限确认弹窗：风险提示条、工具/目标/原因、脱敏参数与三种回答，支持队列 1/N。
class PermissionDialog extends StatefulWidget {
  /// 创建权限确认弹窗。
  const PermissionDialog({
    super.key,
    required this.request,
    required this.onAnswer,
    this.currentIndex = 1,
    this.queueLength = 1,
  });

  /// 当前待确认的权限请求。
  final PermissionRequestView request;

  /// 回答回调；抛出异常时弹窗保留并内联报错。
  final PermissionAnswerCallback onAnswer;

  /// 当前请求在队列中的序号（从 1 开始）。
  final int currentIndex;

  /// 队列中待确认请求总数。
  final int queueLength;

  @override
  State<PermissionDialog> createState() => _PermissionDialogState();
}

class _PermissionDialogState extends State<PermissionDialog> {
  static const int _maxValueLength = 2048;

  bool _submitting = false;
  _Decision? _pending;
  String? _error;

  PermissionRequestView get _request => widget.request;

  Future<void> _submit(_Decision decision) async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _pending = decision;
      _error = null;
    });
    try {
      await widget.onAnswer(
        _request.id,
        decision != _Decision.deny,
        always: decision == _Decision.allowAlways,
      );
      if (!mounted) return;
      Navigator.of(context).maybePop(true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _pending = null;
        _error = tr(
          'gui.dialog.permission.submitError',
          vars: {'error': describeDialogError(error)},
        );
      });
    }
  }

  Widget _riskText(AppTokens t, Color fg, String label, String hint) {
    return Expanded(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: t.space1),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize: t.textCode,
                fontWeight: t.weightSemibold,
                height: t.leadingTight,
              ),
            ),
            SizedBox(height: 2),
            Text(
              hint,
              style: TextStyle(
                color: fg,
                fontSize: t.textXs,
                height: t.leadingNormal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _riskBanner(AppTokens t) {
    final info = _riskInfo(_request.risk);
    final colors = dialogToneColors(t, info.tone);
    final label = tr('gui.dialog.permission.risk.${info.key}');
    final hint = tr('gui.dialog.permission.risk.${info.key}.hint');
    return Semantics(
      key: const Key('permission-risk-banner'),
      container: true,
      label: hint,
      excludeSemantics: true,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: 2, child: ColoredBox(color: colors.accent)),
            SizedBox(width: t.space3),
            Padding(
              padding: EdgeInsets.symmetric(vertical: t.space1),
              child: Icon(info.icon, size: t.iconSm, color: colors.fg),
            ),
            SizedBox(width: t.space2),
            _riskText(t, colors.fg, label, hint),
          ],
        ),
      ),
    );
  }

  Widget? _queueBadge(AppTokens t) {
    if (widget.queueLength <= 1) return null;
    final queueLabel = tr(
      'gui.dialog.permission.queue',
      vars: {
        'current': '${widget.currentIndex}',
        'total': '${widget.queueLength}',
      },
    );
    return Semantics(
      key: const Key('permission-queue'),
      container: true,
      label: queueLabel,
      child: ExcludeSemantics(
        child: Text(
          queueLabel,
          style: TextStyle(
            color: t.textMuted,
            fontSize: t.textMeta,
            height: t.lineHeightMeta / t.textMeta,
            fontFeatures: AppTokens.tabularFeatures,
          ),
        ),
      ),
    );
  }

  Widget _toolRow(AppTokens t) {
    final tool = _request.tool.isEmpty ? '—' : _request.tool;
    final target = _request.target.trim().isEmpty ? '—' : _request.target;
    return Wrap(
      spacing: t.space3,
      runSpacing: t.space1,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          tool,
          style: TextStyle(
            color: t.text,
            fontSize: t.textCode,
            fontWeight: t.weightSemibold,
            fontFamily: AppTokens.fontMono.first,
            fontFamilyFallback: AppTokens.fontMono.skip(1).toList(),
            height: t.leadingTight,
          ),
        ),
        Tooltip(
          message: target,
          child: Text(
            target,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.text,
              fontSize: t.textMd,
              height: t.leadingNormal,
            ),
          ),
        ),
      ],
    );
  }

  Widget _reason(AppTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr('gui.dialog.permission.reason'),
          style: TextStyle(
            color: t.textMuted,
            fontSize: t.textMeta,
            fontWeight: t.weightMedium,
            height: t.lineHeightMeta / t.textMeta,
          ),
        ),
        SizedBox(height: t.space1),
        Text(
          _request.reason.trim().isEmpty ? '—' : _request.reason,
          style: TextStyle(
            color: t.text,
            fontSize: t.textMd,
            height: t.leadingNormal,
          ),
        ),
      ],
    );
  }

  Widget? _modelNote(AppTokens t) {
    final note = _request.modelNote?.trim() ?? '';
    if (note.isEmpty) return null;
    return Text(
      tr('gui.dialog.permission.modelNote', vars: {'note': note}),
      style: TextStyle(
        color: t.textMuted,
        fontSize: t.textXs,
        fontStyle: FontStyle.italic,
        height: t.leadingNormal,
      ),
    );
  }

  Object? _truncate(Object? value) {
    if (value is String) {
      return value.length > _maxValueLength
          ? '${value.substring(0, _maxValueLength)}…'
          : value;
    }
    if (value is Map) {
      return {
        for (final entry in value.entries)
          '${entry.key}': _truncate(entry.value),
      };
    }
    if (value is List) return [for (final item in value) _truncate(item)];
    return value;
  }

  String _prettyJson(Object? value) {
    try {
      return const JsonEncoder.withIndent('  ').convert(value);
    } on Object {
      return '$value';
    }
  }

  Widget? _inputSummary(AppTokens t) {
    final input = _request.input;
    if (input.isEmpty) return null;
    final redacted = redactSecrets(input);
    final truncated = _truncate(redacted);
    final text = _prettyJson(truncated);
    final changed = _prettyJson(input) != _prettyJson(redacted);
    return _InputSummary(
      key: const Key('permission-expansion'),
      count: input.length,
      text: text,
      redacted: changed,
    );
  }

  List<Widget> _actions() {
    final highRisk = _request.risk == RiskLevel.high;
    return [
      AppButton(
        key: const Key('permission-deny'),
        label: tr('gui.dialog.permission.deny'),
        variant: AppButtonVariant.secondary,
        loading: _pending == _Decision.deny,
        autofocus: highRisk,
        onPressed: () => _submit(_Decision.deny),
      ),
      Tooltip(
        message: tr('gui.dialog.permission.allowAlwaysHint'),
        child: AppButton(
          key: const Key('permission-allow-always'),
          label: tr('gui.dialog.permission.allowAlways'),
          variant: AppButtonVariant.secondary,
          loading: _pending == _Decision.allowAlways,
          onPressed: () => _submit(_Decision.allowAlways),
        ),
      ),
      AppButton(
        key: const Key('permission-allow-once'),
        label: tr('gui.dialog.permission.allowOnce'),
        variant: AppButtonVariant.primary,
        loading: _pending == _Decision.allowOnce,
        autofocus: !highRisk,
        onPressed: () => _submit(_Decision.allowOnce),
      ),
    ];
  }

  Widget _content(AppTokens t) {
    final note = _modelNote(t);
    final summary = _inputSummary(t);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _riskBanner(t),
        SizedBox(height: t.space4),
        _toolRow(t),
        SizedBox(height: t.space4),
        _reason(t),
        if (note != null) ...[SizedBox(height: t.space2), note],
        if (summary != null) ...[SizedBox(height: t.space3), summary],
        if (_error != null) ...[
          SizedBox(height: t.space3),
          DialogErrorBanner(message: _error!),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final info = _riskInfo(_request.risk);
    void deny() => _submit(_Decision.deny);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.digit1): () =>
            _submit(_Decision.allowOnce),
        const SingleActivator(LogicalKeyboardKey.digit2): () =>
            _submit(_Decision.allowAlways),
        const SingleActivator(LogicalKeyboardKey.digit3): deny,
        const SingleActivator(LogicalKeyboardKey.numpad1): () =>
            _submit(_Decision.allowOnce),
        const SingleActivator(LogicalKeyboardKey.numpad2): () =>
            _submit(_Decision.allowAlways),
        const SingleActivator(LogicalKeyboardKey.numpad3): deny,
      },
      child: DialogShell(
        title: tr('gui.dialog.permission.title'),
        icon: info.icon,
        iconTone: info.tone,
        onEscape: deny,
        trailing: _queueBadge(t),
        footerLeading: _escHint(t),
        actions: _actions(),
        child: _content(t),
      ),
    );
  }
}
