# 审计分片：providers

- 范围：lib/src/providers/**（含 README.md；只读审计，未修改源码）
- 审计人：audit-providers
- 日期：2026-12-28

## 模块概况

- 文件数与总行数：10 个文件（9 个 .dart + README.md），共 1496 行；其中 Dart 源码 1487 行（有效代码行 ≤400 阈值，均达标）：
  - `anthropic.dart` 305 行（有效 287）、`http_support.dart` 135（124）、`mock.dart` 114（100）、`model_catalog.dart` 135（123）、`model_listing.dart` 133（117）、`openai_chat.dart` 237（223）、`openai_responses.dart` 238（228）、`registry.dart` 122（105）、`sse.dart` 68（58）。
  - 证据：`wc -l lib/src/providers/*.dart`；有效行统计命令 `grep -v '^\s*$' <f> | grep -v '^\s*//' | wc -l`。
  - 单文件 import 数：anthropic/openai_chat/openai_responses 各 8，registry 10，http_support 6，model_listing 5，mock 4，sse 2，model_catalog 1（均 ≤30）。单文件公开符号最多 5 个（model_listing.dart：ModelInfo/ModelLister/listModelsForProvider/getJson/parseOpenAiModelList，均 ≤15）。
- 入口/公开导出：全部经 `lib/one_t_code.dart:37-44` 导出 anthropic / mock / model_catalog / model_listing / openai_chat / openai_responses / registry / sse；`http_support.dart` 未进 barrel（仅包内使用）。包外引用：
  - `lib/src/app/bootstrap.dart:18-19`（mock、registry）、`lib/src/headless/exec.dart:8`、`lib/src/headless/plain.dart:9`、`lib/src/mcp/client.dart:9`（sse）、`lib/src/tui/app.dart:21`、`lib/src/tui/modal.dart:4`（model_listing）、`tool/bench/compare.dart:171`（MockProvider）。
  - 证据：`grep -rn "providers/" lib bin test tool --include="*.dart" | grep -v "^lib/src/providers/"`。
- 依赖的本项目模块（import 目标）：`../core/errors.dart`、`../core/models.dart`、`../config/credentials.dart`、`../config/settings.dart`（show ModelOverride）；模块内 `http_support.dart` → `sse.dart`；`registry.dart` → `anthropic.dart/openai_chat.dart/openai_responses.dart/mock.dart/model_listing.dart`；三个 provider 文件 → `http_support.dart/model_catalog.dart/model_listing.dart`。
- 静态分析：`dart analyze lib/src/providers` → `No issues found!`。

## 1. 死代码候选

| # | 文件:行号 / 符号 | 类型 | 置信度（可删/待确认/不可删） | 证据（全局搜索命令与结论） | 建议动作 | 优先级（P0/P1/P2/无） |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `lib/src/providers/http_support.dart:9-13` `class HttpResponseHandle` | 未使用类 | 可删 | `grep -rn "\bHttpResponseHandle\b" lib test bin tool --include="*.dart"` → 仅命中定义处 `http_support.dart:9`、`http_support.dart:12`（构造器），0 处引用；且未在 `lib/one_t_code.dart` 导出，不在公共 API 内。实际返回类型是 record `({HttpClient client, HttpClientResponse response})`（`http_support.dart:16,37`） | 删除该类 | P2 |
| 2 | `lib/src/providers/model_catalog.dart:135` `int get modelCatalogSize` | 未使用 getter（注释称“供测试与文档核对”） | 待确认 | `grep -rn "\bmodelCatalogSize\b" lib test bin tool --include="*.dart"` → 仅 `model_catalog.dart:135` 定义本身，测试/文档均未引用；经 `one_t_code.dart:39` 导出属公共符号 | 删除，或在 `test/tui_polish_test.dart` 补断言并同步文档 | P2 |
| 3 | `lib/src/providers/anthropic.dart:160-164` `buildBody` 中 `req.tools.map((t) { final j = t.toAnthropic(); if (caps.supportsPromptCaching) { /* 空块 */ } return j; })` | 死分支 / 空分支 | 可删 | 代码审阅：`if (caps.supportsPromptCaching) {}` 分支体为空（仅一行注释）；map 与直接 `req.tools.map((t) => t.toAnthropic()).toList()` 等价 | 删除空 `if` 与包装闭包 | P2 |
| 4 | `lib/src/providers/anthropic.dart:105-119` `toAnthropicMessages` 中 `if (prev is String) { ... }` 分支（108-112 行） | 死分支 | 可删 | 代码审阅：全函数仅 `out.add({'role': role, 'content': content})`（118 行）写入元素，`content` 恒为 `List<Map<String,dynamic>>`（80 行），从不写入 String，故 `prev is String` 永假；注释“若前一个是纯字符串则转成块列表”与实现不符 | 删除 `if (prev is String)`，直接 `(out.last['content'] as List).addAll(content)` | P2 |

## 2. 复杂代码与八类模式命中

阈值（小型项目档位）：单文件有效代码行 ≤400；单函数 ≤50；参数 ≤4；圈复杂度 ≤10；认知复杂度 ≤15；嵌套深度 ≤3；文件内导入数 ≤30；单文件导出符号 ≤15。

| # | 位置（文件:起止行） | 指标 | 实测数值 | 模式（多余抽象/绕路逻辑/布尔开关/隐式状态/过度泛化/重复实现/死分支/命名背离） | 重构建议 | 优先级 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `lib/src/providers/anthropic.dart:170-304` `stream` | 函数长度 | 135 行（阈值 50，超 2.7 倍） | 重复实现（与另两个 provider 的 stream 骨架重复，见 #9） | 抽出公共的「建立 SSE 请求→迭代事件→收尾」包装；把 `message_start/message_delta/content_block_*` 各自抽为私有处理函数 | P1 |
| 2 | `lib/src/providers/openai_chat.dart:117-236` `stream` | 函数长度 | 120 行（阈值 50） | 重复实现（骨架同 #9） | 同上；tool_calls 聚合并入独立 `_OpenAiToolAccumulator` | P1 |
| 3 | `lib/src/providers/openai_responses.dart:101-237` `stream` | 函数长度 | 137 行（阈值 50） | 重复实现（骨架同 #9） | 同上；按 SSE `type` 分发到私有方法 | P1 |
| 4 | `lib/src/providers/sse.dart:11-68` `parseSse` | 函数长度 / 绕路逻辑 | 58 行（阈值 50）；内部闭包 `handleLine` + `pending` 队列中转（16-27、33、54-56 行） | 绕路逻辑：因 `async*` 不能在嵌套函数里 `yield`，引入 `pending` 列表 + 两处 `while (pending.isNotEmpty) yield pending.removeAt(0)`（54-56、62-64 行） | 把行解析改成返回 `List<SseEvent>` 的纯函数（或内联 `handleLine` 的 if 链于循环内），消除 `pending` 缓冲与重复 drain 循环 | P1 |
| 5 | `lib/src/providers/openai_chat.dart:148-201`（`stream` 内 tool_calls 解析） | 嵌套深度 | 6 层：`await for`(148) > `if delta != null`(171) > `if calls is List`(177) > `for (final c in calls)`(178) > `if args is String`(188) > `if args.isNotEmpty`(190)（阈值 3） | 复杂嵌套 | 用 guard clause 提前 `continue`，把单条 tool_call 增量处理抽成 `_handleToolCallDelta(idx, cm)` | P1 |
| 6 | `lib/src/providers/anthropic.dart:201-287` 与 `lib/src/providers/openai_responses.dart:138-221` | 嵌套深度 | 4 层：`await for` > `switch(type)` > `if` > `if`（anthropic 223-243：switch > case > switch(delta type) > case > if partial.isNotEmpty；responses 151-160：case > if item type > if itemId 非空）（阈值 3） | 复杂嵌套 | 每个 SSE type 抽私有方法，减少 switch 内再嵌套 switch/if | P2 |
| 7 | `lib/src/providers/http_support.dart:71-114` `_mapHttpError` 与 `lib/src/providers/model_listing.dart:84-113` `_mapError` | 重复实现 | 两套 HTTP 错误映射：401/403→AuthError（92-93 / 100-101）、429→retry-after 解析→RateLimitedError（94-101 / 103-110）、消息截断 500 字符（90 / 99）、5xx→retryable（110 / 112） | 重复实现 | 让 `model_listing.getJson` 复用 `http_support._mapHttpError`（若需精确区分“获取模型列表失败”文案则给 `_mapHttpError` 加 `context` 参数），删除 `_mapError` | P1 |
| 8 | `lib/src/providers/http_support.dart:38-56`（`postJsonForStream` catch 链）与 `lib/src/providers/model_listing.dart:65-76`（`getJson` catch 链） | 重复实现 | 6 个 `on ... catch` 分支（SocketException/HttpException/TimeoutException/HandshakeException/TlsException 映射的 `ProviderError` 文案逐字相同；`getJson` 另加 FormatException） | 重复实现 | `http_support.mapStreamError`（60-69 行）已经实现相同映射（含 IOException 兜底），两处 catch 统一改为 `catch (e) { throw mapStreamError(e); }`（`getJson` 额外保留 FormatException 分支） | P1 |
| 9 | `anthropic.dart:170-190,200-203,288-303` / `openai_chat.dart:117-137,148-152,221-235` / `openai_responses.dart:101-127,138-142,222-236` | 重复实现 | 三份 stream 骨架：`baseUrl.replaceAll(RegExp(r'/$'), '')` + 构造 URI、`try { postJsonForStream } on HarnessError { yield ModelErrorEvent; return; }`、循环内 `if (request.cancel?.isCancelled ?? false) { yield CancelledError; return; }`、循环后 `yield UsageEvent; yield DoneEvent;`、`catch (e) { cancel? CancelledError : mapStreamError }`、`finally { client.close(force: true); }` 完全相同 | 重复实现 | 在 `http_support.dart` 提供 `Stream<ModelEvent> streamSse(...)` 模板（传入 URI、headers、body、`onEvent(j, ev)` 回调与 usage 汇总），三个 provider 只保留事件映射逻辑 | P1 |
| 10 | `anthropic.dart:249-255` / `openai_chat.dart:207-213` / `openai_responses.dart:178-185` | 重复实现 | 3 份相同的工具参数 JSON 解码 + `FormatException` 兜底 `{'__raw_invalid_json': raw}` | 重复实现 | 抽 `Map<String, dynamic> decodeToolArguments(String raw)` 到 `http_support.dart` 或独立工具文件，三处复用 | P2 |
| 11 | `anthropic.dart:42,171` / `openai_chat.dart:42,118` / `openai_responses.dart:40,102` | 重复实现 | `baseUrl.replaceAll(RegExp(r'/$'), '')` 共 6 处重复 | 重复实现 | 在构造函数中规范化 `baseUrl`（去除尾部 `/`）一次，或抽 `String _base(String url)` | P2 |
| 12 | `lib/src/providers/mock.dart:37-47`（MockProvider）与 `92-101`（EchoMockProvider） | 重复实现 | `capabilities()` 与 `listModels()` 返回值逐字相同（3 个 mock 模型） | 重复实现 | 抽公共 mixin `_MockCapabilities` 或让 EchoMockProvider 复用常量列表 | P2 |
| 13 | `lib/src/providers/registry.dart:57-62` `OverriddenProvider.listModels` | 重复实现 / 多余抽象 | 重复 `model_listing.dart:31-34` `listModelsForProvider` 的 `is! ModelLister` 检查与“不支持获取模型列表”报错文案；60 行 `(i as ModelLister)` 在 `if (i is ModelLister)` 类型提升后是多余强转 | 重复实现 | 改为 `=> (inner as ModelLister).listModels()`，或删除该 override 让调用方统一走 `listModelsForProvider`（需 `OverriddenProvider` 不再声明 `ModelLister`） | P2 |
| 14 | `lib/src/providers/registry.dart:88-96` `createProvider` | 参数个数 | 7 个命名参数（type, baseUrl, apiKey, apiKeyEnv, providerName, mock, modelOverrides；阈值 4） | 过度泛化 | 引入 `ProviderBuildConfig` 值对象或按类型拆工厂，保留 2-3 个核心参数 | P2 |
| 15 | `lib/src/providers/http_support.dart:16-22` `postJsonForStream` | 参数个数 | 5 个命名参数（uri, headers, body, cancel, providerLabel；阈值 4） | — | 可选：把 `cancel`/`providerLabel` 合并为 request options record | P2 |
| 16 | `lib/src/providers/registry.dart:31-48` `_envLookup` 顶层可变变量 + `setEnvLookup` | 隐式状态 | 全局可变函数指针，仅测试使用（`grep -rn "setEnvLookup" lib test bin tool` → `test/providers_test.dart:360,362`） | 隐式状态 | 改为 `resolveApiKey(..., {String? Function(String)? lookup})` 可选参数，或构造注入，去掉进程级全局状态 | P2 |
| 17 | `lib/src/providers/openai_chat.dart:185,189` `toolBuf.putIfAbsent(idx, () => StringBuffer())` 出现两次 | 绕路逻辑 | 同一次迭代先按 name 初始化、再在 args 分支重复初始化/写入 | 绕路逻辑 | 在 `for (final c in calls)` 开头统一 `final buf = toolBuf.putIfAbsent(idx, StringBuffer.new);` | P2 |
| 18 | `lib/src/providers/openai_chat.dart:43,51` `Uri primary` 在 catch 中重赋值 | 绕路逻辑 | 只是为 404 重试一次 `/v1/models` | 绕路逻辑 | 可接受；若改可抽 `String _modelsPath(base)` 或直接二次调用 `getJson`，非必须 | P2 |
| 19 | `lib/src/providers/anthropic.dart:105-119` | 死分支 / 命名背离 | 见 #1.4（`prev is String` 永不成立，注释与实现不符） | 死分支 | 删除该死分支 | P2 |
| 20 | `lib/src/providers/README.md:5-9` | 文档缺口 | README 列出了 anthropic/openai_responses/openai_chat/model_catalog/registry/sse/http_support/mock，未提及 `model_listing.dart`（`ModelLister`、`listModelsForProvider`、`getJson`、`ModelInfo`，且被 TUI 直接使用） | 命名背离（文档与模块不一致） | 在 README 补 `model_listing.dart` 一行职责说明 | P2 |

补充（未超阈值，仅记录）：`anthropic.dart:75-122 toAnthropicMessages` 48 行、`openai_chat.dart:57-104 toChatMessages` 48 行、`openai_responses.dart:49-98 toInputItems` 50 行（恰好等于阈值 50，不列为超限）、`http_support.dart:71-114 _mapHttpError` 44 行、`postJsonForStream` 42 行、`model_listing.dart:47-82 getJson` 36 行、`registry.dart:88-122 createProvider` 35 行；参数数 `_mapHttpError`/`_mapError` 各 4（等于阈值）。圈复杂度 / 认知复杂度未用工具实测，仅按嵌套与分支目测：anthropic `stream` 约 10+ 分支（switch 5 个 case + 嵌套 switch 3 个 case + 多个 if），提示需关注但未精确计量。

## 3. 循环依赖与边界违规

| # | 依赖链 / 违规导入 | 说明 | 修复方案 |
| --- | --- | --- | --- |
| 1 | 无循环依赖 | 证据：`grep -rn "import.*providers" lib/src --include="*.dart" | grep -v "^lib/src/providers/"` → 仅 `app/bootstrap.dart`、`headless/exec.dart`、`headless/plain.dart`、`mcp/client.dart`、`tui/app.dart`、`tui/modal.dart`；`grep -rn "import.*providers" lib/src/core lib/src/config lib/src/context lib/src/permissions` → 空输出，故 `providers → config → context → core` 单向依赖，无回边。模块内部：`registry → {anthropic, openai_chat, openai_responses, mock, model_listing}`，`{anthropic, openai_chat, openai_responses} → {http_support, model_catalog, model_listing}`，`http_support → sse`，均为 DAG。 | 无需修复 |
| 2 | `lib/src/mcp/client.dart:9` `import '../providers/sse.dart'` | 跨模块复用 provider 层协议工具 `parseSse`（`client.dart:266`）；`sse.dart` 仅依赖 `dart:async`/`dart:convert`，无反向依赖，不构成循环，但 mcp 依赖 providers 属轻微层次倒挂（sse 是协议无关工具） | 可选：将 `sse.dart` 迁至 `lib/src/core/`（或独立 `lib/src/util/`）并由 providers 反向引用；不阻塞 |
| 3 | `providers/registry.dart:3-4` → `config/credentials.dart`、`config/settings.dart` | 适配器层依赖 config 层属合理方向；未发现 providers 被 core/config/context 反向导入 | 无需修复 |

## 4. 未核查项

- 未运行 `dart test`（只读审计分片）；仅运行 `dart analyze lib/src/providers`（0 issues），测试对死代码的覆盖依据 `grep` 结果判断。
- 圈复杂度 / 认知复杂度未用专用工具（如 lizard）计量，仅按函数长度、分支与嵌套目测估算，精确复杂度值需工具复核。
- 未审计 `lib/src/providers/**` 之外模块的 provider 使用正确性（如 bootstrap/engine 如何消费 `capabilities` 覆盖）；仅核查引用关系。

## 5. 分片结论

- P0：0 项；P1：9 项（#2 复杂代码 #1-#5、#7-#9）；P2：19 项（死代码 #1-#4、复杂代码 #6、#10-#20）
- 关键位置：
  - 死代码：`lib/src/providers/http_support.dart:9-13`（`HttpResponseHandle` 0 引用）、`lib/src/providers/model_catalog.dart:135`（`modelCatalogSize` 0 引用）、`lib/src/providers/anthropic.dart:160-162`（空 if 块）、`lib/src/providers/anthropic.dart:108-112`（永假分支）
  - 超长函数：`anthropic.dart:170-304`（135 行）、`openai_responses.dart:101-237`（137 行）、`openai_chat.dart:117-236`（120 行）、`sse.dart:11-68`（58 行）
  - 最深嵌套：`openai_chat.dart:148-201`（6 层）
  - 重复实现核心：`http_support.dart:71-114` 与 `model_listing.dart:84-113`（HTTP 错误映射）、`http_support.dart:38-56` 与 `model_listing.dart:65-76`（异常映射）、三份 stream 骨架、三份 `__raw_invalid_json` 解码、`mock.dart:37-47` 与 `92-101`
  - 参数超限：`registry.dart:88-96` `createProvider`（7 参数）、`http_support.dart:16-22` `postJsonForStream`（5 参数）
  - 无循环依赖；仅 `mcp/client.dart:9` 复用 `providers/sse.dart` 属轻微层次倒挂
