# providers

模型 provider 适配层，实现 `ModelProvider` 端口（`stream(ModelRequest) -> Stream<ModelEvent>`）。

- `anthropic.dart`：Anthropic Messages SSE，支持 `thinking.budget_tokens`、prompt caching、工具调用。
- `openai_responses.dart`：OpenAI Responses API，支持 `reasoning.effort` 与函数调用。
- `openai_chat.dart`：OpenAI Chat Completions 兼容端点（DeepSeek / Qwen / Ollama 等），支持 `reasoning_effort` 与 `reasoning_content`。
- `model_catalog.dart` / `registry.dart` / `sse.dart` / `http_support.dart`：模型上下文目录、provider 创建与能力覆盖、SSE 解析与 HTTP 错误映射。
- `mock.dart`：`MockProvider`（脚本化测试）与 `EchoMockProvider`（演示模式）。
