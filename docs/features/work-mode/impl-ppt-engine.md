# 工作模式 PPT：one_t_engine 工具结果图片支持（wm-ppt-engine）

范围：仅 `packages/one_t_engine/**`。使工具返回的图片进入下一轮模型请求，PPT 渲染出的幻灯片 PNG 模型可真正看到。

## 改动签名

1. `lib/src/core/models.dart` — `ToolResult` 增加可选字段：
   ```dart
   final List<ImageAttachment> images; // 默认 const []
   const ToolResult(this.content, {this.isError = false, this.metadata = const {}, this.images = const []});
   ```
   既有调用与 `ToolResult.error` 不变；未传 `images` 时行为完全一致。

2. `lib/src/core/events.dart` — `EventTypes` 文档注释补充事件 data 结构：
   `tool_result`: `{id, name, content, isError, durationMs, images?: [{media_type, data}]}`（`images` 复用 `ImageAttachment.toJson()`，与 `user_message.images` 同构；仅非空时写入 data，因此既有事件/JSONL 兼容）。
   `user_message`: `{text, images?: [{media_type, data}]}`。

3. `lib/src/engine/engine.dart` — `_emitToolResult(..., {List<ImageAttachment> images = const []})`：`images` 非空时写入 `tool_result` 事件 `data['images']`；`_runSingleTool` 在工具正常返回后传入 `result.images`。权限拒绝/取消/错误路径仍不带图片。

4. `lib/src/core/state.dart` — `reduceEvent` 的 `EventTypes.toolResult` 分支：仍先生成 `Message(Role.tool, [ToolResultBlock])`；若 `data['images']` 非空，紧随其后追加 `Message(Role.user, [ImageBlock(...)])`（按 `media_type`/`data` 解码，默认 `image/png`）。会话 JSONL 重放 `replayEvents` 与实时状态一致。

## 图片如何进入下一轮请求

- 引擎每轮请求前用 `microCompactMessages(_state.messages)` 作为出站消息；reducer 已把图片消息追加进 `_state.messages`，因此下一次 `provider.stream(req)` 的 `req.messages` 末尾自然包含「tool 消息 → user 图片消息」。
- 三家 provider 无需改动：
  - `AnthropicProvider.toAnthropicMessages`：Role.tool 映射为 user，与紧随其后的 user 图片消息合并为同一 user content，顺序 `tool_result` → `image`（Anthropic 合法）。
  - `OpenAiChatProvider.toChatMessages`：`role:tool` 消息后跟 `role:user` 的 `image_url` data URL。
  - `OpenAiResponsesProvider.toInputItems`：`function_call_output` 后跟 `role:user` 的 `input_image`。
- 历史保留：`ImageBlock` 随 `tool_result` 事件落盘进会话 JSONL，恢复/重放后仍在（`microCompactMessages` 只截断超长 `ToolResultBlock` 文本，不丢弃图片消息）。

## 测试

新增 `test/tool_images_test.dart`（5 个，使用 `EngineHarness` + `MockProvider` + 返回 1x1 PNG 的测试工具 `ppt`）：

1. 工具结果图片进入下一次模型请求：断言 `tool_result` 事件含 `images`、`requests[1].messages` 中 tool 消息后紧跟 `user` 的 `ImageBlock` 且 base64 一致、state 与 `replayEvents` 重放一致。
2. Anthropic 序列化：`toAnthropicMessages` 末尾 user 消息含 `tool_result` 后跟 `image` 块。
3. OpenAI Chat 序列化：`role:tool` 后紧跟 `role:user` 的 `image_url` data URL。
4. OpenAI Responses 序列化：`function_call_output` 后出现 `input_image`。
5. 普通 `ToolResult` 不产生 `images` 字段与图片消息（向后兼容）。

结果：
- `dart analyze`：No issues found。
- `dart test`：**101 个全部通过**（原 96 + 新增 5）。
- 根目录 `flutter analyze packages/one_t_engine`：No issues found。

## 后续接入提示（不在本次范围）

- 根 `lib/kernel/kernels/one_t_engine_kernel.dart` 的 `_onToolResult` 可从 `e.data['images']` 读取图片用于工具卡片缩略图；`ppt` 工具实现只需 `ToolResult(text, images: [...])`。
- 多工具并行批次中，图片消息紧跟在各自 tool 结果之后；Anthropic 会按顺序合并进同一 user 消息（`tool_result, image, tool_result, image`）。PPT 渲染通常为单次工具调用，不受影响。
