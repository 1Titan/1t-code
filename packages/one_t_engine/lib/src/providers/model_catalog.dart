import '../core/models.dart';

/// 已知模型的上下文窗口与最大输出（token）。
/// 数据来源（2026-12 检索公开资料整理）：whizi.io 100 模型上下文目录（2026-08 快照）、openreplay 上下文窗口对照表；
/// 未收录的新模型请用配置覆盖：`providers.<名称>.models.<模型名>.contextWindow`（或 `models."*"`）。
class ModelSpec {
  final int contextWindow;
  final int maxOutputTokens;
  const ModelSpec(this.contextWindow, this.maxOutputTokens);
}

class _Entry {
  final String needle; // 模型名（小写）包含该子串即命中（按列表顺序，越具体越靠前）
  final (int, int) spec;
  const _Entry(this.needle, this.spec);
}

const _entries = <_Entry>[
  _Entry('claude-fable-5', (1000000, 64000)),
  _Entry('claude-opus-4-8', (1000000, 64000)),
  _Entry('claude-opus-4-7', (1000000, 64000)),
  _Entry('claude-opus-5', (1000000, 64000)),
  _Entry('claude-sonnet-4-6', (1000000, 64000)),
  _Entry('claude-sonnet-5', (1000000, 64000)),
  _Entry('claude-opus-4-6', (1000000, 64000)),
  _Entry('claude-opus-4-5', (200000, 64000)),
  _Entry('claude-sonnet-4-5', (200000, 64000)),
  _Entry('claude-haiku-4-5', (200000, 64000)),
  _Entry('claude', (200000, 64000)),
  _Entry('gpt-5.4-mini', (400000, 128000)),
  _Entry('gpt-5.4-nano', (400000, 128000)),
  _Entry('gpt-5.4', (1048576, 128000)),
  _Entry('gpt-5.5', (1048576, 128000)),
  _Entry('gpt-5.6', (1048576, 128000)),
  _Entry('gpt-5', (400000, 128000)), // gpt-5 / gpt-5-codex / gpt-5-mini 等
  _Entry('gpt-4.1', (1047576, 32768)),
  _Entry('gpt-4o', (128000, 16384)),
  _Entry('o4-mini', (200000, 100000)),
  _Entry('o3', (200000, 100000)),
  _Entry('o1', (200000, 100000)),
  _Entry('gpt-4-turbo', (128000, 4096)),
  _Entry('gpt-4', (128000, 4096)),
  _Entry('gpt-3.5', (16385, 4096)),
  _Entry('gemini-2.5', (1048576, 65536)),
  _Entry('gemini-3', (1048576, 65536)),
  _Entry('gemini', (1048576, 65536)),
  _Entry('deepseek-v4', (1000000, 65536)),
  _Entry('deepseek-v3.2', (163840, 32768)),
  _Entry('deepseek-v3.1', (163840, 32768)),
  _Entry('deepseek-v3', (65536, 8192)),
  _Entry('deepseek-chat', (65536, 8192)),
  _Entry('deepseek-r1', (65536, 32768)),
  _Entry('deepseek-reasoner', (65536, 32768)),
  _Entry('qwen3-coder-next', (262144, 65536)),
  _Entry('qwen3.5-plus', (1000000, 65536)),
  _Entry('qwen3.6', (1000000, 65536)),
  _Entry('qwen3.7', (1000000, 65536)),
  _Entry('qwen3.8', (1000000, 65536)),
  _Entry('qwen-plus', (1000000, 65536)),
  _Entry('qwen-flash', (1000000, 65536)),
  _Entry('qwen3-max', (262144, 65536)),
  _Entry('qwen3-coder', (262144, 65536)),
  _Entry('qwq', (131072, 32768)),
  _Entry('qwen3', (131072, 8192)),
  _Entry('qwen2.5', (131072, 8192)),
  _Entry('qwen-max', (131072, 8192)),
  _Entry('qwen-turbo', (131072, 8192)),
  _Entry('qwen', (131072, 8192)),
  _Entry('kimi-k3', (1000000, 65536)),
  _Entry('kimi-k2', (262144, 32768)),
  _Entry('moonshot-v1-128k', (131072, 4096)),
  _Entry('moonshot-v1-32k', (32768, 4096)),
  _Entry('moonshot-v1-8k', (8192, 4096)),
  _Entry('moonshot', (131072, 8192)),
  _Entry('glm-5.2', (1000000, 65536)),
  _Entry('glm-5.3', (1000000, 65536)),
  _Entry('glm-5', (200000, 32768)),
  _Entry('glm-4.7', (200000, 32768)),
  _Entry('glm-4.6', (200000, 32768)),
  _Entry('glm-4.5', (131072, 16384)),
  _Entry('glm-4', (131072, 16384)),
  _Entry('grok-4.5', (500000, 65536)),
  _Entry('grok-4.6', (500000, 65536)),
  _Entry('grok-4.3', (1000000, 65536)),
  _Entry('grok-4', (256000, 32768)),
  _Entry('grok-code', (256000, 32768)),
  _Entry('grok-3', (131072, 16384)),
  _Entry('llama-4', (1000000, 32768)),
  _Entry('llama-3.3', (131072, 8192)),
  _Entry('llama-3.1', (131072, 8192)),
  _Entry('llama-3', (8192, 4096)),
  _Entry('mistral-large-3', (262144, 65536)),
  _Entry('mistral-medium-3.5', (262144, 65536)),
  _Entry('codestral', (256000, 32768)),
  _Entry('mistral-large', (131072, 16384)),
  _Entry('mistral-medium', (131072, 16384)),
  _Entry('mistral', (32768, 8192)),
  _Entry('minimax-m3', (1000000, 65536)),
  _Entry('minimax-m2', (205000, 32768)),
  _Entry('command-a', (256000, 32768)),
  _Entry('command-r', (128000, 16384)),
  _Entry('phi-4', (16384, 4096)),
  _Entry('nova-pro', (300000, 16384)),
  _Entry('step-3.7', (262144, 32768)),
  _Entry('seed-2.0-code', (262144, 32768)),
];

/// 按模型名查找上下文规格；未知模型返回 null。
ModelSpec? lookupModelSpec(String model) {
  final m = model.toLowerCase().trim();
  if (m.isEmpty) return null;
  for (final e in _entries) {
    if (m.contains(e.needle)) return ModelSpec(e.spec.$1, e.spec.$2);
  }
  return null;
}

/// 把目录中的上下文规格应用到 provider 的基础能力上（未收录的模型原样返回 [base]）。
ProviderCapabilities capabilitiesWithCatalog(ProviderCapabilities base, String model) {
  final spec = lookupModelSpec(model);
  if (spec == null) return base;
  return ProviderCapabilities(
    contextWindow: spec.contextWindow,
    maxOutputTokens: spec.maxOutputTokens,
    supportsImages: base.supportsImages,
    supportsPromptCaching: base.supportsPromptCaching,
    supportsThinking: base.supportsThinking,
    inputPricePerMTok: base.inputPricePerMTok,
    outputPricePerMTok: base.outputPricePerMTok,
    cacheReadPricePerMTok: base.cacheReadPricePerMTok,
  );
}

/// 已收录模型条目数（供测试与文档核对）。
int get modelCatalogSize => _entries.length;
