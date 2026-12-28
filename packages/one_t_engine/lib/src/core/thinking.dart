/// 思考强度挡位：每个挡位都对应真实发送给模型的 JSON 值。
///
/// - Anthropic：`thinking: {"type":"enabled","budget_tokens":N}`（关闭时为 `{"type":"disabled"}`）
/// - OpenAI Responses：`reasoning: {"effort":"..."}`
/// - OpenAI Chat Completions 兼容端点：`reasoning_effort: "..."`
enum ThinkingLevel {
  off('off', '关闭', 'none', 0, '不启用扩展思考，直接作答'),
  low('low', '低', 'low', 1024, '轻量思考：适合简单查询与小改动'),
  medium('medium', '中', 'medium', 4096, '适度思考：日常编码任务的默认挡位'),
  high('high', '高', 'high', 12000, '深度思考：复杂调试、架构设计与多步重构'),
  max('max', '最高', 'xhigh', 24000, '最大思考预算：困难问题与长链路推理');

  /// 稳定标识（配置/事件/CLI 使用）。
  final String label;

  /// 中文短名（界面展示）。
  final String displayName;

  /// OpenAI Responses `reasoning.effort` 与 Chat `reasoning_effort` 的真实取值。
  final String effort;

  /// Anthropic `thinking.budget_tokens`（0 表示关闭）。
  final int budgetTokens;

  /// 挡位说明。
  final String description;

  const ThinkingLevel(this.label, this.displayName, this.effort, this.budgetTokens, this.description);

  static ThinkingLevel? tryParse(String? s) {
    if (s == null) return null;
    final v = s.trim().toLowerCase();
    if (v.isEmpty) return null;
    for (final l in ThinkingLevel.values) {
      if (l.label == v || l.name == v || l.displayName == v) return l;
    }
    return null;
  }

  static ThinkingLevel parse(String? s) => tryParse(s) ?? ThinkingLevel.medium;

  /// 该档位是否为“关闭”。
  bool get isOff => this == ThinkingLevel.off;

  /// Anthropic 请求体中的 `thinking` 对象。
  Map<String, dynamic> get anthropicJson => budgetTokens <= 0
      ? const {'type': 'disabled'}
      : {'type': 'enabled', 'budget_tokens': budgetTokens};

  /// Anthropic 在限定 max_tokens 时使用的安全预算（必须小于 max_tokens 且 ≥1024）。
  /// 返回 0 表示无法启用。
  int anthropicBudgetFor(int maxTokens) {
    if (budgetTokens <= 0 || maxTokens <= 1024) return 0;
    final cap = maxTokens - 1;
    final b = budgetTokens < cap ? budgetTokens : cap;
    return b >= 1024 ? b : 0;
  }

  /// OpenAI Responses 请求体中的 `reasoning` 对象。
  Map<String, dynamic> get openAiReasoningJson => {'effort': effort};

  /// OpenAI Chat Completions 兼容端点使用的 `reasoning_effort` 值。
  String get chatReasoningEffort => effort;

  /// 用于界面与 /thinking 提示的 JSON 摘要。
  String get jsonPreview =>
      'thinking.budget_tokens=$budgetTokens · reasoning.effort="$effort"';
}
