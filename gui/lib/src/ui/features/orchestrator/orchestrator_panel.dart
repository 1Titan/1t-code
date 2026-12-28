import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';
import '_orch_common.dart';
import '_orch_content.dart';
import '_todos_view.dart';

part '_stats_view.dart';
part '_stats_rows.dart';

/// Orchestrator 面板：数量 meta、退出按钮、主会话行、子代理行列表及空/加载/错误态。
class OrchestratorPanel extends StatelessWidget {
  /// 创建 Orchestrator 面板。
  const OrchestratorPanel({
    super.key,
    required this.view,
    required this.onSelectAgent,
    this.onExit,
    this.onStartWish,
    this.error,
    this.onRetry,
    this.loading = false,
  });

  /// Orchestrator 当前视图。
  final OrchestratorView view;

  /// 选中行回调；`null` 表示主会话。
  final ValueChanged<String?> onSelectAgent;

  /// 退出多智能体模式回调；为空时不显示退出按钮。
  final VoidCallback? onExit;

  /// 保留的旧回调（空态仅展示命令 chip，不渲染大按钮）。
  final VoidCallback? onStartWish;

  /// 启动/加载失败消息（i18n key 或纯文本）。
  final String? error;

  /// 错误态重试回调。
  final VoidCallback? onRetry;

  /// 是否处于加载中。
  final bool loading;

  Widget _header(AppTokens t) {
    return Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: t.space2,
            runSpacing: t.space1,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                tr('gui.orch.panel.title'),
                style: orchTextStyle(
                  t,
                  fontSize: t.textMeta,
                  fontWeight: t.weightMedium,
                  color: t.textMuted,
                  height: t.leadingCompact,
                ),
              ),
              Text(
                tr(
                  'gui.orch.badge.count',
                  vars: {'count': '${view.agents.length}'},
                ),
                style: orchMonoStyle(
                  t,
                  fontSize: t.textMeta,
                  color: t.textMuted,
                ),
              ),
            ],
          ),
        ),
        if (view.active && onExit != null)
          AppIconButton(
            key: const Key('orch-exit-btn'),
            icon: Icons.power_settings_new,
            iconSize: t.iconSm,
            tooltip: tr('gui.orch.exit'),
            onPressed: onExit,
          ),
      ],
    );
  }

  Widget _body(BuildContext context, AppTokens t) {
    if (loading) {
      return LoadingState(
        label: tr('gui.shared.loading'),
        skeleton: true,
        lines: 3,
      );
    }
    if (error != null) {
      return ErrorState(
        title: tr('gui.orch.error.load_title'),
        message: orchLocalize(error!),
        onRetry: onRetry,
      );
    }
    if (!view.active) return const _OrchEmpty();
    return OrchContent(view: view, onSelectAgent: onSelectAgent);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SingleChildScrollView(
      padding: EdgeInsets.all(t.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _header(t),
          SizedBox(height: t.space3),
          _body(context, t),
        ],
      ),
    );
  }
}

/// 空态：左对齐 20px 线性图标 + 15 w600 标题 + 13 muted 说明 + 命令 chip。
class _OrchEmpty extends StatelessWidget {
  const _OrchEmpty();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.hub_outlined, size: t.iconMd, color: t.textMuted),
        SizedBox(height: t.space3),
        Text(
          tr('gui.orch.empty.title'),
          style: orchTextStyle(
            t,
            fontSize: t.textSection,
            fontWeight: t.weightSemibold,
            height: t.leadingSnug,
          ),
        ),
        SizedBox(height: t.space1),
        Text(
          tr('gui.orch.empty.body'),
          style: orchTextStyle(
            t,
            fontSize: t.textCode,
            color: t.textMuted,
            height: t.leadingNormal,
          ),
        ),
        SizedBox(height: t.space4),
        const _CopyCommandPill(),
      ],
    );
  }
}

/// 行内代码式命令 chip：`/orchestrator <愿望>` + 28×28 复制图标按钮。
class _CopyCommandPill extends StatefulWidget {
  const _CopyCommandPill();

  @override
  State<_CopyCommandPill> createState() => _CopyCommandPillState();
}

class _CopyCommandPillState extends State<_CopyCommandPill> {
  Timer? _timer;
  bool _copied = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _command => '/orchestrator <${tr('gui.orch.main.wish_label')}>';

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _command));
    if (!mounted) return;
    final message = tr('gui.shared.copied');
    SemanticsService.sendAnnouncement(
      View.of(context),
      message,
      Directionality.of(context),
    );
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
    setState(() => _copied = true);
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  Widget _copyButton(AppTokens t, String tooltip) {
    return Tooltip(
      message: tooltip,
      child: FocusableAction(
        key: const Key('orch-empty-copy'),
        semanticLabel: tooltip,
        borderRadius: BorderRadius.circular(t.radiusSm),
        onTap: _copy,
        child: ExcludeSemantics(
          child: SizedBox(
            width: 28,
            height: 28,
            child: Center(
              child: Icon(
                _copied ? Icons.check : Icons.copy,
                size: 14,
                color: _copied ? t.successText : t.textMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final tooltip = _copied
        ? tr('gui.shared.copied')
        : tr('gui.orch.empty.copyCommand');
    return Container(
      key: const Key('orch-empty-command'),
      padding: EdgeInsets.fromLTRB(10, 4, 4, 4),
      decoration: BoxDecoration(
        color: t.codeInlineBg,
        borderRadius: BorderRadius.circular(t.radiusSm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              _command,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: orchMonoStyle(
                t,
                fontSize: t.textCode,
                height: t.leadingCode,
                color: t.text,
              ),
            ),
          ),
          SizedBox(width: t.space1),
          _copyButton(t, tooltip),
        ],
      ),
    );
  }
}

/// 待办面板：进度行/细进度条 + 三态行列表（或加载/错误/空态）。
class TodosPanel extends StatelessWidget {
  /// 创建待办面板。
  const TodosPanel({
    super.key,
    required this.todos,
    this.loading = false,
    this.error,
    this.onRetry,
  });

  /// 待办列表。
  final List<TodoView> todos;

  /// 是否加载中。
  final bool loading;

  /// 错误消息（i18n key 或纯文本）。
  final String? error;

  /// 重试回调。
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return TodosContent(
      todos: todos,
      loading: loading,
      error: error,
      onRetry: onRetry,
    );
  }
}

/// 用量面板：定义列表风格的模型/权限/Token/费用/会话信息。
class StatsPanel extends StatelessWidget {
  /// 创建用量面板。
  const StatsPanel({
    super.key,
    this.snapshot,
    this.sessionPath,
    this.error,
    this.onRetry,
  });

  /// 会话快照；为 null 显示空态。
  final EngineSessionSnapshot? snapshot;

  /// 会话落盘路径（可选）。
  final String? sessionPath;

  /// 错误消息（i18n key 或纯文本）。
  final String? error;

  /// 重试回调。
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return StatsContent(
      snapshot: snapshot,
      sessionPath: sessionPath,
      error: error,
      onRetry: onRetry,
    );
  }
}
