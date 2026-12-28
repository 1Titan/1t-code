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
part '_stats_cards.dart';

/// Orchestrator 面板：标题与数量徽章、主会话卡片、子代理卡片列表及空/加载/错误态。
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

  /// 选中卡片回调；`null` 表示主会话。
  final ValueChanged<String?> onSelectAgent;

  /// 退出多智能体模式回调；为空时不显示退出按钮。
  final VoidCallback? onExit;

  /// 保留的旧回调（v2 空态不再渲染大按钮，仅复制命令药丸）。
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
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: t.textCode,
                  fontWeight: t.weightSemibold,
                  letterSpacing: 0.4,
                  height: t.leadingCode,
                ),
              ),
              StatusBadge(
                label: tr(
                  'gui.orch.badge.count',
                  vars: {'count': '${view.agents.length}'},
                ),
                tone: BadgeTone.info,
                icon: Icons.hub_outlined,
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

  Widget _emptyState(AppTokens t) {
    return EmptyState(
      icon: Icons.hub_outlined,
      title: tr('gui.orch.empty.title'),
      body: tr('gui.orch.empty.body'),
      primaryAction: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _CopyCommandPill(),
          SizedBox(height: t.space2),
          StatusBadge(
            label: view.permissionMode.label,
            tone: BadgeTone.neutral,
            icon: Icons.shield_outlined,
          ),
        ],
      ),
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
    if (!view.active) return _emptyState(t);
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

/// 代码样式命令药丸：`/orchestrator <愿望>` + 复制按钮。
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
          child: Padding(
            padding: EdgeInsets.all(6),
            child: Icon(
              _copied ? Icons.check : Icons.copy,
              size: 14,
              color: _copied ? t.successText : t.textMuted,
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
        color: t.codeBackground,
        borderRadius: BorderRadius.circular(t.radiusSm),
        border: Border.all(color: t.codeBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              _command,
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

/// 待办面板：进度徽章/进度条 + 三态列表（pending / in_progress / completed）。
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

/// 用量面板：模型/提供方/权限/思考挡位、token 与费用、压缩次数、可复制的会话信息。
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
