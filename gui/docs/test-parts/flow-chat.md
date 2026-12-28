# 真实引擎 GUI 功能集成测试报告（test-flow-chat）

- 日期：2026-12-28
- 角色：test-flow-chat（仅新增/修改 `gui/test/functional/**` 与 `gui/docs/test-parts/flow-chat.md`，未改 `gui/lib` 源码与既有测试）
- 被测对象：真实 `OneTEngineGateway`（根包 `Engine` + `SessionStore` + 真实 `Settings`/`I18n`）+ 真实 `AppController`/`ChatController`/`SessionController` + 真实 `OneTApp`/`AppShell`/`ComposerBar`/`ChatView`/`ResumePickerDialog`
- 模型提供方：脚本化 `ScriptedMockProvider`（继承根包 `MockProvider`，不访问网络、不读写真实 `~/.1t-code`）
- 运行环境：Windows 11 Pro for Workstations 10.0.26300；Flutter 3.50.4 / Dart 3.14.4；系统存在 `ANTHROPIC_API_KEY` 环境变量

## 1. 测试文件与隔离方式

| 文件 | 作用 |
|---|---|
| [`gui/test/functional/flow_support.dart`](../../test/functional/flow_support.dart) | 临时目录隔离（`Directory.systemTemp.createTemp` + `setDataHomeOverride`）、`ScriptedMockProvider`、`ForceOnboardingGateway`、`pumpRealApp` / `pumpUntil` / `waitForAssistant` / `disposeController` 等装配与等待工具 |
| [`gui/test/functional/real_engine_chat_test.dart`](../../test/functional/real_engine_chat_test.dart) | 对话主流程 widget 集成测试（6 个用例） |
| [`gui/test/functional/session_flow_test.dart`](../../test/functional/session_flow_test.dart) | 会话持久化、新建/切换/重启恢复/fork（3 个用例） |

隔离与清理策略：

- 每个测试独占 `%TEMP%\one_t_gui_flow_*`：`work/` 作为 `cwd`、`data_home/` 通过根包 `setDataHomeOverride` 重定向为 `~/.1t-code`；`I18n.setOverride(null)` 复位；GUI 翻译器绑定为根包真实翻译 `I18n.t`（与 `main.dart` 的 `bindTranslator(gateway.translate)` 等价，断言文本用 `I18n.t(key)`，不依赖系统语言）。
- 每个测试结束卸载 `OneTApp`、推进 `AppController.dispose` 与 `Engine.dispose` 的异步释放，再在 `addTearDown` 中重试删除临时目录；实测运行后 `%TEMP%\one_t_gui_flow_*` 残留为 0。
- 所有用例均通过公开 widget 交互（点击、回车、停止按钮、侧边栏、会话选择器、重试按钮）或公开控制器状态断言，不 mock 任何内部实现。
- `ScriptedMockProvider` 仅在公开 `MockProvider.stream` API 层面做了三件事：① 按 40 字符（可配）分片输出，可在首个分片后暂停以观察流式中间态；② 检查 `ModelRequest.cancel` 以模拟可取消的流；③ 拦截根包回合结束后的“记忆维护助手”辅助请求（返回空文本让记忆校验跳过，不写记忆文件，也不消耗主对话脚本）。

## 2. 验收结果

命令均在 `gui/` 下执行（`export PATH="/d/DevTool/flutter/bin:$PATH"`）：

| 命令 | 结果 |
|---|---|
| `flutter analyze test/functional` | 0 issues |
| `dart format --set-exit-if-changed test/functional` | 通过（3 files, 0 changed） |
| `flutter test test/functional` | **9 / 9 通过**（全量耗时约 25s 测试时间、命令墙钟约 30s） |

## 3. 用例清单

| # | 用例 | 断言要点 | 结果 |
|---|---|---|---|
| 1 | 真实网关：无配置时按环境变量决定是否进入首次引导 | 空数据目录启动真实 `OneTEngineGateway`：存在 API Key 环境变量时 `needsOnboarding=false` 并直接进入对话；否则 `needsOnboarding=true` 显示引导页 | 通过 |
| 2 | 首次配置：完成 Mock 向导后进入对话空状态并可发送首条消息 | `needsOnboarding=true` → 选 Mock 提供方 → 默认模型 `mock-1` → 无 API Key 步骤 → 完成 → 进入 `AppShell` 空状态（`composer-input` 存在、transcript 为空）；`Settings.load` 持久化 `provider=mock`/`model=mock-1`；空状态发送首条消息收到真实引擎回复 | 通过 |
| 3 | 输入回车后真实引擎流式渲染：先出现中间态，再定稿最终回复 | 分片 8 字符并在第 1 片后暂停：断言 `isRunning=true`、用户消息与部分助手文本（`第一段流式回复内`）可见、`markdown-streaming-cursor`、流式标记、`composer-send` 变为停止；放行后断言完整两段文本、无流式光标、回到发送态、transcript 顺序为 user→assistant、`MockProvider` 请求模型/消息正确、usage=100/50 | 通过 |
| 4 | 运行中点击停止取消回合，状态回到空闲并可再次发送 | 流式暂停期间点击 Composer 停止按钮 → 放行后收到 `cancelled`/`turnCompleted`：运行态回空闲、助手文本被截断且不含后续分片、显示“已取消当前任务”、发送按钮恢复；随后再次发送第二轮消息正常完成，脚本按轮次消费 | 通过 |
| 5 | 连续两轮消息按顺序渲染，第二轮请求携带首轮上下文 | 两轮脚本：transcript 顺序 `user:第一问 → assistant:第一轮回复 → user:第二问 → assistant:第二轮回复`；第二次 `ModelRequest` 携带首轮 user/assistant 上下文；`SessionStore` 持久化事件含 2 条 user_message、2 条 assistant_message、2 条 turn_completed | 通过 |
| 6 | Mock 抛出 ProviderError 时显示错误条目，可点击重试并恢复 | 脚本首轮 `ProviderError('模型服务暂时不可用', status: 500)`：界面显示错误标题、可读消息、重试按钮，不崩溃且 `isRunning=false`；点击重试重新提交最近用户消息，第二轮脚本成功渲染“重试成功回复”，transcript 前缀为 user→error、末尾为 assistant | 通过 |
| 7 | 新建会话需确认，会话列表出现历史会话，切换后 transcript 重放正确 | 有内容时点击新建弹出确认框（取消不改变会话；确认后进入空白新会话）；侧栏会话列表出现历史会话且标题为首条用户消息；在新会话完成一轮后点击侧栏历史会话切回，transcript 精确重放为 `user:会话一问题 → assistant:会话一回复`，另一会话回复不出现；`binding.history` 含 user_message/assistant_message | 通过 |
| 8 | 重启应用后历史会话仍在列表中，恢复后可重放并继续对话 | 关闭首个应用实例后以全新网关/控制器/`OneTApp` 重启同一隔离目录：会话列表包含上次会话；点击恢复后 transcript 重放历史；继续发送消息时真实引擎请求携带重启前的 user/assistant 消息 | 通过 |
| 9 | 从会话选择器 fork 当前会话：复制历史为新会话且与原会话相互独立 | 打开“全部会话”选择器 `ResumePickerDialog`，点击当前会话 fork 按钮：选择器关闭、新会话 id 不同于原会话且 transcript 重放复制历史、会话列表含两者；磁盘 fork 文件含 `session_forked` 事件；在 fork 会话继续对话不影响原会话（原会话仍只有 1 条 user_message） | 通过 |

## 4. 发现的问题与测试观察

未发现需要修改 `gui/lib` 的真实功能 bug（9 个用例在真实链路上全部通过，页面无异常/溢出）。以下为测试过程中观察到的行为约束与实现注意点：

1. **真实 `needsOnboarding` 受宿主环境变量影响**：本机存在 `ANTHROPIC_API_KEY`，真实 `OneTEngineGateway.needsOnboarding` 按设计返回 `false`，无法直接进入首次引导。用例 1 断言了这一真实行为；用例 2 使用 `ForceOnboardingGateway` 仅覆盖 `needsOnboarding` 判定并强制为 `true`，其余（设置读写、向导提交、凭据判定、真实引擎打开会话、发送消息）全部走真实实现并在隔离目录验证落盘。这属于测试环境限制，不是产品缺陷。
2. **根包每轮结束后的记忆维护请求会复用同一 provider**：根包 `Engine._maybeUpdateMemory` 在回合完成后 `unawaited` 调用 `updateMemoryFile`，会再发起两次模型请求（草稿+校对），若使用原始 `MockProvider` 会意外消耗脚本游标并与下一轮用户消息竞态。测试通过公开的 `MockProvider.stream` 覆写拦截“记忆维护助手”系统提示的辅助请求，主对话脚本保持确定性。
3. **原始 `MockProvider` 无延迟且不响应取消令牌**：原始 stream 以微任务一次性吐完且不检查 `ModelRequest.cancel`，无法稳定观察流式中间态与取消截断。`ScriptedMockProvider` 通过分片暂停闸门与 `request.cancel.isCancelled` 检查模拟真实可取消流，未改动根包代码。
4. **`testWidgets` 的 fakeAsync 与真实文件 I/O**：真实引擎在会话打开/落盘/关闭时进行 `dart:io` 操作，直接在 `testWidgets` body 中 `await` 这类 I/O 会挂起；测试通过 `tester.runAsync` + `pump` 交替推进（`createHarness` / `pumpUntil` / `disposeController`）。
5. **`Engine.dispose` 的 5 秒超时保护定时器**：`await _queue.timeout(const Duration(seconds: 5), ...)` 会在 fakeAsync 中留下 pending timer，若释放链未推进完毕会导致测试结束时报 “A Timer is still pending”。`disposeController` 交替让出真实事件循环并推进 6 秒虚拟时间，确保定时器到期/取消且释放链完成。
6. **加载骨架与忙碌 spinner 会让 `pumpAndSettle` 不收敛**：`LoadingState` 的骨架脉冲与对话框 fork spinner 为无限重复动画，等待真实 I/O 完成时使用 `pumpUntil(条件)` 而非 `pumpAndSettle`。
7. **停止文案在界面出现两处**：运行中 Composer 发送按钮与顶部栏停止按钮的标签本地化后均为 “Stop”，测试以 `findsWidgets` 断言文案并额外按 `composer-send` / `stop-btn` 键定位。

## 5. 未覆盖路径

- 权限审批弹窗、`askUser` 问答、工具调用（Read/Write/Bash 等）与工具卡片/审批结果在真实引擎下的完整交互（本次仅验证纯文本回复、错误与取消）。
- 斜杠命令（`/help`、`/clear`、`/model`、`/compact`、`/resume` 等）、命令面板与自定义命令展开。
- 模型/权限模式/思考强度切换、上下文自动与手动压缩、rewind 回退、Orchestrator 多代理模式。
- 真实网络 provider（Anthropic/OpenAI/兼容端点）及其 SSE 流、重试与限流退避（按要求不访问外网）。
- 首次引导中非 Mock 提供方的真实凭据保存与凭据检测分支（仅在既有 onboarding 单测覆盖，本次真实引擎链路只跑 Mock 向导）。
- 应用重启时“未完成的流式增量事件”恢复（根包对 delta 事件延迟落盘，只保证结构化事件持久化）。
- 会话搜索防抖、会话标题手动改名、多会话并发切换竞态、移动端/紧凑布局尺寸下的同一流程。
- 用户输入图片附件、复制按钮反馈、Markdown 复杂块（表格/代码块）在真实回复中的渲染。
