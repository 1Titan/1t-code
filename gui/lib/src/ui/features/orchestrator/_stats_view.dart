part of 'orchestrator_panel.dart';

const _dash = '—';
const _costFontSize = 20.0;
const _sectionGap = 20.0;

/// StatsPanel 的内容体：定义列表风格的分区（身份 / Token 用量 / 费用 / 会话）。
class StatsContent extends StatelessWidget {
  /// 创建用量内容。
  const StatsContent({
    super.key,
    this.snapshot,
    this.sessionPath,
    this.error,
    this.onRetry,
  });

  /// 会话快照；为 null 时显示空态。
  final EngineSessionSnapshot? snapshot;

  /// 会话落盘路径（可选）。
  final String? sessionPath;

  /// 错误消息（i18n key 或纯文本）。
  final String? error;

  /// 重试回调。
  final VoidCallback? onRetry;

  String _orDash(String value) => value.trim().isEmpty ? _dash : value.trim();

  Widget _identity(EngineSessionSnapshot s) {
    final mode = tr('mode.${s.mode.label}.name');
    final level = tr('thinking.level.${s.thinkingLevel.name}');
    final desc = tr('thinking.desc.${s.thinkingLevel.name}');
    return _DefList(
      children: [
        _DefRow(label: tr('gui.stats.model'), value: _orDash(s.model)),
        _DefRow(label: tr('gui.stats.provider'), value: _orDash(s.provider)),
        _DefRow(label: tr('gui.stats.permission_mode'), value: mode),
        _DefRow(
          label: tr('gui.stats.thinking_level'),
          value: level,
          hint: desc,
        ),
      ],
    );
  }

  Widget _tokens(EngineSessionSnapshot s) {
    final usage = s.usage;
    return _DefList(
      children: [
        _DefRow(
          label: tr('gui.stats.tokens.input'),
          value: formatTokens(usage.inputTokens),
        ),
        _DefRow(
          label: tr('gui.stats.tokens.output'),
          value: formatTokens(usage.outputTokens),
        ),
        _DefRow(
          label: tr('gui.stats.tokens.cache_read'),
          value: formatTokens(usage.cacheReadTokens),
        ),
        _DefRow(
          label: tr('gui.stats.tokens.cache_write'),
          value: formatTokens(usage.cacheWriteTokens),
        ),
        _DefRow(
          label: tr('gui.stats.tokens.total'),
          value: formatTokens(usage.total),
          emphasized: true,
        ),
      ],
    );
  }

  Widget _cost(AppTokens t, EngineSessionSnapshot s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          formatCost(s.cost),
          style: orchMonoStyle(
            t,
            fontSize: _costFontSize,
            fontWeight: t.weightSemibold,
            height: t.leadingCompact,
          ),
        ),
        SizedBox(height: t.space1),
        Text(
          tr('gui.stats.compactions', vars: {'count': '${s.compactionCount}'}),
          style: orchTextStyle(
            t,
            fontSize: t.textMeta,
            color: t.textMuted,
            height: t.leadingCompact,
          ),
        ),
      ],
    );
  }

  Widget _session(EngineSessionSnapshot s) {
    final path = sessionPath?.trim() ?? '';
    return _DefList(
      children: [
        _CopyRow(
          fieldId: 'session_id',
          label: tr('gui.stats.session_id'),
          value: s.sessionId,
        ),
        _CopyRow(fieldId: 'cwd', label: tr('gui.stats.cwd'), value: s.cwd),
        if (path.isNotEmpty)
          _CopyRow(
            fieldId: 'session_path',
            label: tr('gui.stats.session_path'),
            value: path,
          ),
      ],
    );
  }

  Widget _body(BuildContext context, AppTokens t) {
    if (error != null) {
      return ErrorState(
        title: tr('gui.stats.error.title'),
        message: orchLocalize(error!),
        onRetry: onRetry,
      );
    }
    final s = snapshot;
    if (s == null) {
      return EmptyState(
        icon: Icons.bar_chart_outlined,
        title: tr('gui.stats.empty.title'),
      );
    }
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: tr('gui.stats.panel.title'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _Section(title: tr('gui.stats.group.identity'), child: _identity(s)),
          const SizedBox(height: _sectionGap),
          _Section(title: tr('gui.stats.tokens'), child: _tokens(s)),
          const SizedBox(height: _sectionGap),
          _Section(title: tr('gui.stats.cost'), child: _cost(t, s)),
          const SizedBox(height: _sectionGap),
          _Section(title: tr('gui.stats.group.session'), child: _session(s)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SingleChildScrollView(
      padding: EdgeInsets.all(t.space4),
      child: _body(context, t),
    );
  }
}
