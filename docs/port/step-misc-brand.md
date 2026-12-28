# Step misc-brand：其余功能模块品牌替换 BaoCode → 1t-code

范围：`lib/usage/**`、`lib/orchestrator/**`、`lib/swarm/**`、`lib/bots/**`、`lib/debug/**`、`lib/images/**`、`lib/icons/**`、`lib/customize/**`、`lib/extensions/**`、`lib/keybindings/**`、`lib/base/**`。未触碰 `lib/models/**`。

## 改动清单（仅用户/Agent/外部可见字符串）

- `lib/usage/usage_skill.dart`
  - 生成技能文档（description、标题、正文）中的 `BaoCode` → `1t-code`。
  - 技能标记注释 `<!-- Written by 1t-code ... -->`；`stale()` 同时识别旧标记（`_legacyMarker`，内容不变），已有安装的旧技能仍会被重写。
- `lib/usage/usage_tools.dart`：两个 MCP 工具描述中的 `BaoCode` → `1t-code`。
- `lib/orchestrator/orchestrator_skill.dart`
  - description、标题、正文、`serverInstructions` 中的 `BaoCode` → `1t-code`。
  - 标记注释改为 `Written by 1t-code`，`stale()` 兼容旧标记 `_legacyMarker`。
- `lib/orchestrator/orchestrator_host.dart:2040`：worker 系统提示 "shared BaoCode orchestration board" → "shared 1t-code orchestration board"。
- `lib/orchestrator/orchestrator_runtime.dart:2280,2292`：`BaoCode Orchestrator Mode active` / `exited BaoCode Orchestrator Mode` → `1t-code Orchestrator Mode`。
- `lib/orchestrator/orchestrator_tools.dart:117,898`：`BaoCode Orchestrator Mode` / `BaoCode Orchestrator team` → `1t-code`。
- `lib/bots/bot_prompt.dart:127,217,219,223` 与 `lib/bots/bot_group_prompt.dart:247`：bot 提示中的产品名 `BaoCode` → `1t-code`。
- `lib/debug/service/debug_host.dart:116`：`productName` → `'1t-code'`。
- `lib/customize/mcp_probe_io.dart:22`：MCP `clientInfo.name` → `'1t-code'`。
- `lib/extensions/gallery/gallery_http.dart:80`：Open VSX 请求默认 `User-Agent` → `'1t-code'`。
- `lib/keybindings/default_keybindings.dart:185`：命令目录显示名 `Star BaoCode on GitHub` → `Star 1t-code on GitHub`。

## 未发现/无需改动

- `lib/swarm/**`、`lib/images/**`、`lib/base/**`：无可见 BaoCode 品牌或外链；`lib/images/image_tools.dart:467` 远程临时目录 `/tmp/baocode-images` 为内部路径，保留。
- `lib/usage/usage_prices.dart:1102` 的 Anthropic 定价文档链接为第三方上游文档，保留。
- `lib/debug/service/debugger.dart:212` 的 `go.microsoft.com` launch.json 说明链接为 VS Code 协议模板，保留。
- 全部目录均无 `baocode.dev` / `baocode-dev` 外链（grep 0 结果），无需改外链。

## 保留项（标识符/内部名）

- `class BaoCodeLogo`、`assets/branding/logo.svg`（lib/icons/brand_logos.dart）：类名与资源路径，保留；跨目录引用不受影响。
- 技能名 `baocode-usage`、`baocode-orchestrator` 与目录 `<config>/skills/baocode-*`：技能标识符/路径，保留。
- MCP 工具名前缀 `mcp__baocode__*`、命令 ID `baocode.*`、`package:baocode/...` import：协议/代码标识符，保留。
- `lib/extensions/gallery/open_vsx_client.dart:448` 临时目录 `baocode-vsix`：内部缓存目录名，保留。
- 两个 `_legacyMarker` 常量：兼容旧技能文件的标记检测，保留。
- 注释中的 `BaoCode`（说明性注释）除已改文件外的其余位置未动。

## 测试同步提示

以下断言仍为旧品牌文本，由对应测试代理同步：`test/orchestrator/orchestrator_runtime_test.dart:151`、`test/chat/orchestrator_mode_picker_test.dart:305/327/358`、`test/remote/claude_sessions_test.dart:510/586`、`test/workspace/orchestrator_session_bridge_test.dart:789`、`test/workspace/session_tools_test.dart:579`（均为 Orchestrator Mode 提示文案）；`test/usage/usage_prices_test.dart` 使用 `UsageSkill.marker` 常量，不受影响。
