part of 'orchestrator_panel.dart';

const _dash = '—';
const _groupCardRadius = 14.0;
const _metricRadius = 10.0;
const _labelColumnWidth = 96.0;

/// StatsPanel 的内容体：分组卡片（模型与权限、Token 网格、费用、会话信息）。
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _KeyValueRow(label: tr('gui.stats.model'), value: _orDash(s.model)),
        _KeyValueRow(
          label: tr('gui.stats.provider'),
          value: _orDash(s.provider),
        ),
        _KeyValueRow(label: tr('gui.stats.permission_mode'), value: mode),
        _KeyValueRow(
          label: tr('gui.stats.thinking_level'),
          value: level,
          hint: desc,
        ),
      ],
    );
  }

  Widget _tokenPair(
    String leftLabel,
    String leftValue,
    String rightLabel,
    String rightValue,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _MetricCard(label: leftLabel, value: leftValue),
        ),
        SizedBox(width: 8),
        Expanded(
          child: _MetricCard(label: rightLabel, value: rightValue),
        ),
      ],
    );
  }

  Widget _tokens(EngineSessionSnapshot s) {
    final usage = s.usage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _tokenPair(
          tr('gui.stats.tokens.input'),
          formatTokens(usage.inputTokens),
          tr('gui.stats.tokens.output'),
          formatTokens(usage.outputTokens),
        ),
        SizedBox(height: 8),
        _tokenPair(
          tr('gui.stats.tokens.cache_read'),
          formatTokens(usage.cacheReadTokens),
          tr('gui.stats.tokens.cache_write'),
          formatTokens(usage.cacheWriteTokens),
        ),
        SizedBox(height: 8),
        _TotalMetric(
          label: tr('gui.stats.tokens.total'),
          value: formatTokens(usage.total),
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
            fontSize: t.textTitle,
            fontWeight: t.weightSemibold,
            height: t.leadingCompact,
          ),
        ),
        SizedBox(height: t.space1),
        Text(
          tr('gui.stats.compactions', vars: {'count': '${s.compactionCount}'}),
          style: TextStyle(
            color: t.textMuted,
            fontSize: t.textMeta,
            height: t.leadingCompact,
          ),
        ),
      ],
    );
  }

  Widget _session(EngineSessionSnapshot s) {
    final path = sessionPath?.trim() ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 10,
      children: [
        _CopyField(
          fieldId: 'session_id',
          label: tr('gui.stats.session_id'),
          value: s.sessionId,
        ),
        _CopyField(fieldId: 'cwd', label: tr('gui.stats.cwd'), value: s.cwd),
        if (path.isNotEmpty)
          _CopyField(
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
          _GroupCard(
            title: tr('gui.stats.group.identity'),
            child: _identity(s),
          ),
          SizedBox(height: 12),
          _GroupCard(title: tr('gui.stats.tokens'), child: _tokens(s)),
          SizedBox(height: 12),
          _GroupCard(title: tr('gui.stats.cost'), child: _cost(t, s)),
          SizedBox(height: 12),
          _GroupCard(title: tr('gui.stats.group.session'), child: _session(s)),
        ],
      ),
    );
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
          Text(
            tr('gui.stats.panel.title'),
            style: TextStyle(
              color: t.text,
              fontSize: t.textSection,
              fontWeight: t.weightSemibold,
              height: t.leadingSnug,
            ),
          ),
          SizedBox(height: t.space3),
          _body(context, t),
        ],
      ),
    );
  }
}
