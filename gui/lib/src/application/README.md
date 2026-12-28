# application

## 职责

Flutter GUI 的状态编排层：4 个 `ChangeNotifier` 控制器（`AppController`、`ChatController`、`SessionController`、`OrchestratorController`），负责引导与设置持久化、会话生命周期（open/switch/fork/rewind）、引擎事件投影与通知合并、权限/提问队列、斜杠命令分派、Orchestrator 子代理视图与计时刷新。不持有 `BuildContext`，不依赖界面组件。

## 边界（可/不可依赖）

- 可依赖：`package:flutter/foundation.dart`（仅 `ChangeNotifier`）、`dart:async`（`StreamSubscription`/`Timer`/`Completer`/`scheduleMicrotask`/`unawaited`）、`domain/**`（经 `domain/domain.dart`）、`infrastructure/engine_gateway.dart`（仅抽象端口与 DTO）、同层文件。
- 不可依赖：`material_ui`、`ui/**`、`dart:io`、`package:one_t_code`、`OneTEngineGateway`、`infrastructure` 其他文件、`l10n.dart`。
- 跨目录导入只经 `application.dart` 桶文件。

## 公开接口（文件→符号）

- `application.dart` → 桶文件，导出下列全部文件，并转出口 `infrastructure/engine_gateway.dart` 中供 UI 使用的端口 DTO（`AskUserKind`、`AskUserPrompt`、`CredentialStatus`、`CustomCommandInfo`、`ModelOption`、`OpenSessionRequest`、`PermissionRequestView`、`SessionSummary`），不导出 `OneTEngineGateway` 实现，使 `ui/` 无需直接依赖 `infrastructure/`。
- `app_controller.dart` → `AppController`（`initialize`/`retryBootstrap`/`setThemeMode`/`setLanguage`/`setNav`/`toggleSidebar`/`toggleInspector`/`setInspectorTab`/`switchSession`/`newSession`/`forkCurrent`/`rewindTo`/`completeOnboarding`/`reloadSettings`/`saveSettings`/`credentialStatus`/`saveCredential`/`dispose`，实现 `ChatHost` 与 `SessionHost`）、`AppNav`、`InspectorTab`。
- `app_controller_session_ops.dart`（part）→ 私有串行队列、引导与打开/切换/fork/rewind/设置刷新实现。
- `chat_controller.dart` → `ChatController`（事件投影、`permissionQueue`、`questionQueue`、`dialogRequest`/`takeDialogRequest`、`submit`/`retry`/`cancel`/`answerPermission`/`answerQuestion`/`setMode`/`setModel`/`setThinkingLevel`/`compact`/`clearTranscript`/`executeSlashCommand`/`loadCustomCommands`/`runCustomCommand`/`loadInfoReport`/`loadModels`/`startOrchestrator`/`requestDialog`/`dismissPartialFailure`）、`ChatHost`。
- `chat_controller_events.dart`（part）→ 事件副作用、权限/提问队列维护、微任务合并通知。
- `chat_slash_commands.dart`（part）→ 19 条内置命令分派、自定义命令/skill 展开与错误 key；`loadCustomCommands` 按绑定缓存自定义命令，失败返回空列表；`runCustomCommand` 展开并提交自定义命令，未命中返回 false。
- `chat_contracts.dart` → `ChatDialogKind`、`ChatDialogRequest`、`SlashCommandResult`。
- `session_controller.dart` → `SessionController`（`items`/`activeSessionId`/`query`/`isLoading`/`error`/`isSwitching`/`switchingTo`、`refresh`/`setQuery` 200ms 防抖/`open`/`openById`/`createNew`/`setActiveSession`/`dispose`）、`SessionHost`。
- `orchestrator_controller.dart` → `OrchestratorController`（`attach`/`detach`/`start`/`setWish`/`selectAgent`/`cycleSelection`/`exit`/`dispose`、`view`/`selectedAgentId`/`error`）、`OrchestratorTuning`、`OrchestratorStarter`。

## 实现约定

- import 例外：`dart:async` 为端口流订阅、计时器与微任务合并所必需；其余严格按分层表。
- `ChatController` 构造参数 `binding` 可选：首启需先 `gateway.openSession` 才能拿到绑定，由 `AppController` 在打开会话后 `attach`。
- `OrchestratorController.start` 通过注入的 `OrchestratorStarter`（由 `AppController` 提供 `binding.startOrchestrator`）启动，因为 `OrchestratorBinding` 端口不含启动方法。
- `ChatController` 事件通知按微任务合并（同一事件循环内多次事件仅通知一次）；直接命令调用立即通知。`AppController.initialize` / `switchSession` / `forkCurrent` / `rewindTo` / `completeOnboarding` 经内部 Future 链串行化。
- 错误统一转为界面可读状态：`GatewayException.message` 原样写入 `bootError`/`settingsError`/`lastCommandError`/`permissionError`/`error`；未知异常回退错误 key（`gui.shared.error.unknown` 等），不展示堆栈与密钥。`loadModels` / `loadInfoReport` 失败抛出 `GatewayException` 供弹窗展示。
- 斜杠命令：`/help /stats /context /cost /todos /skills /agents /mcp /doctor /permissions` 通过 `dialogRequest`（带 `InfoKind`）；`/clear` 有内容时请求 `clearConfirm`；`/mode` `/model` `/thinking` 无参弹层、有参直接切换；`/resume` 调 `host.openSessionPicker`；`/orchestrator` 需愿望（`on` 进入待命、`off` 退出）；`/exit` 请求 `quitConfirm`；运行中仅允许领域表标记 `runsWhileBusy` 的命令，否则 `lastCommandError = gui.composer.error.busy`；未知命令先查 `customCommands()`/`expandCommand()`（支持 `/skill <名> <参数>`），命中则 `submit(expanded)`，否则 `gui.composer.error.unknownCommand`。`/compact` 失败时若错误为根包 `ContextOverflowError`（或网关包装后的「对话过短 / too short」文案）映射为 `gui.composer.error.compactTooShort`，其他 `GatewayException.message` 原样保留。
- `AppController.dispose()` 顺序：`orchestrator.detach()` → `chat.detach()` → 当前 `binding.dispose()` → `gateway.dispose()` → 子控制器 `dispose()` → `super.dispose()`。
- `OrchestratorController`：状态迁移（数量/状态/愿望/模式/汇总变化）立即刷新；其余更新 100ms 节流合并；存在 `working` 卡片时以 250ms 周期按注入时钟刷新 `durationMs`。
- 测试替身位于 `gui/test/support/`（`FakeEngineGateway`、`FakeEngineBinding`、`FakeOrchestratorBinding`、`EventFixtures`、`pumpApp`），API 稳定供 application 与后续 UI 测试复用。

## 运行与测试命令

```bash
cd gui && flutter analyze lib/src/application test/support test/application
cd gui && flutter test test/application
cd gui && dart format --output=none --set-exit-if-changed lib/src/application test/support test/application
```
