# 工作模式 PPT 端到端验证报告（wm-e2e-ppt）

结论：**通过**。用真实 PowerPoint COM 把 `ppt_edit create` 生成的 3 页中文演示文稿渲染为 PNG，经 one_t_engine 的 `ppt` / `ppt_edit` 工具结果进入下一轮模型请求的 `ImageBlock`（以及 Anthropic/OpenAI 线格式图片块、Claude SDK MCP image 块）；图片字节为真实 PNG（不是 mock）。

## 1. 测试用例

- 文件：`test/workmode_e2e/ppt_e2e_test.dart`（1 个用例，`skip` 条件：非 Windows 或未检测到 PowerPoint）。
- 演示素材：`examples/workmode/demo-outline.json`（3 页中文：封面 / 核心要点 / 总结 + 主题色）。
- 流程：`PptService(scriptsDir: assets/workmode)` + one_t_engine `Engine`（`MockProvider` 4 轮脚本）：
  1. `ppt_edit {action: create, outline}` → 生成 `examples/workmode/demo.pptx`（3 页，47272 字节）并自动渲染 3 页；
  2. `ppt {action: full}` → 渲染全部 3 页；
  3. `ppt_edit {action: update_slide, slide: 2, ...}` → 修改第 2 页并重渲染受影响页；
  4. 模型文本收尾。
- 断言：`tool_result` 事件 `images`、第二次请求（`ppt full` 后）`messages` 中 tool 消息后的 `Role.user` 图片消息、Anthropic `image` 块、OpenAI Chat `image_url`、更新前后 PNG 字节变化、磁盘 pptx 大纲、Claude SDK 工具返回块、测试前后 POWERPNT PID 差为空。

## 2. 实际运行结果

- `flutter analyze test/workmode_e2e` → No issues found。
- `flutter test test/workmode_e2e` → **1 passed，0 failed**，用例耗时约 **25s**（整个命令墙钟 33.6s）。
- 结束后系统无残留 POWERPNT.EXE 进程（测试内前后 PID 差为空，事后 `tasklist` 复核为空）。

## 3. 输出 PNG（真实 PowerPoint 渲染）

| 文件 | 尺寸 | 字节数 | 前 16 字节 hex |
|---|---|---|---|
| `examples/workmode/rendered/slide-01.png` | 1280×720 | 10045 | `89 50 4e 47 0d 0a 1a 0a 00 00 00 0d 49 48 44 52` |
| `examples/workmode/rendered/slide-02.png` | 1280×720 | 13976 | 同上（PNG 签名 + IHDR） |
| `examples/workmode/rendered/slide-03.png` | 1280×720 | 13645 | 同上 |
| `examples/workmode/rendered/slide-02-after-update.png` | 1280×720 | 10598 | 同上 |

- 三页字节互不相同；第 2 页 `update_slide` 后由 13976 → 10598 字节，字节内容与更新前不同。
- 已人工查看 `slide-01.png`：中文标题「工作模式：让模型看到 PPT」与副标题清晰渲染。

## 4. 第二次模型请求的图片块证据

- `provider.requests[2]`（`ppt action=full` 工具执行后的下一轮请求）：
  - 最后一条 `Role.tool` 消息为 `ToolResultBlock`，紧随其后为 `Role.user` 消息，含 **3 个 `ImageBlock`**（`mediaType: image/png`，`base64` 与磁盘 PNG 一致）。
  - 对应 `tool_result` 事件 `data['images']` 长度 = 3，每项 `{media_type: image/png, data: <base64>}`，与 `ImageBlock.base64` 完全相同。
  - `AnthropicProvider.toAnthropicMessages` 末尾 user 消息含 3 个 `{type: image, source: {type: base64, media_type: image/png, data}}`；`OpenAiChatProvider.toChatMessages` 含 `image_url: data:image/png;base64,...`。
- `requests[1]`（`create` 后）同样含 3 个 `ImageBlock`；`requests[3]`（`update_slide` 后）含 1 个更新后的 `ImageBlock`（10598 字节，与更新前不同）。
- Claude SDK 层：`claudeSdkWorkTools` 的 `ppt {action: page, slides:[2]}` 返回 `[text 块, {type: image, mimeType: image/png, data: <base64>}]`，图片字节数 10598，PNG 头/尺寸校验通过。

## 5. 演示文件路径

- 大纲：`examples/workmode/demo-outline.json`
- 生成的演示文稿：`examples/workmode/demo.pptx`（每次运行测试时重建，内容为更新第 2 页后的最终版本）
- 渲染图：`examples/workmode/rendered/slide-01.png`、`slide-02.png`、`slide-03.png`、`slide-02-after-update.png`

## 6. 未覆盖项与说明

- **未调用真实模型 API**：仅验证请求构造层（`ModelRequest.messages` 与三家 provider 序列化后的图片块）；测试使用 `MockProvider`。真实运行时 provider 会把同样的 image 块发给模型（Anthropic base64 image / OpenAI image_url 或 input_image），模型因此能「看到」幻灯片并据此检查版式。
- 未覆盖 Claude Code CLI 子进程实际经 MCP `tools/call` 接收图片的链路（已直接验证 `ClaudeSdkTool.run` 返回结构与 `ClaudeSdkTools.handle` 的既有覆盖一致）。
- 未覆盖非 Windows / 未安装 PowerPoint 环境（测试自动 skip；该环境下 `ppt` 仅提供 outline 文本降级）。
- 本次未发现 lib/** 或 packages/** 的缺陷，无需修复。
