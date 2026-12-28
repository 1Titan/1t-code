# infrastructure

## 职责

GUI 唯一依赖根包 `package:one_t_code/one_t_code.dart` 的适配层：声明应用层使用的端口与端口 DTO，并提供 `OneTEngineGateway` 真实实现（设置、凭据、会话、信息报告、Orchestrator 与国际化）。应用层只通过本目录的抽象端口消费引擎能力。

## 边界（可/不可依赖）

- 可依赖：`package:one_t_code/one_t_code.dart`（仅 `engine_gateway.dart` 导入，part 文件不写 import）、`domain/domain.dart`、`dart:*`、同层文件。
- 不可依赖：`application/**`、`ui/**`。
- `OneTEngineGateway` 只由组合根（`main.dart`）构造；application 只引用端口与端口 DTO，不引用 `OneTEngineGateway` 或根包类型。
- 根包 `tui/transcript.dart` 与 GUI 领域层存在同名类型（`TranscriptModel`、`ToolItem`、`toolSummary`），`engine_gateway.dart` 导入根包时显式 `hide` 这些名字，统一使用 GUI 领域层实现。

## 公开接口（文件→符号）

- `infrastructure.dart` → 桶文件，导出 `engine_gateway.dart`。
- `engine_gateway.dart` → `EngineGateway`、`EngineBinding`、`OrchestratorBinding`、`OneTEngineGateway`。
- `engine_gateway_ports.dart`（part）→ `AskUserKind`、`PermissionRequestView`、`AskUserPrompt`、`SessionSummary`、`ModelOption`、`CustomCommandInfo`、`CredentialStatus`、`OpenSessionRequest`、`GatewayException`。
- `engine_gateway_events.dart`（part）→ `eventViewFromAgentEvent`、`snapshotFromState`、`permissionModeOptionFrom`、`permissionModeFromOption`、`thinkingOptionFrom`、`thinkingLevelFromOption`、`sessionSummaryFromMeta`。
- `engine_gateway_orchestrator.dart`（part）→ `agentCardFrom`（子代理状态/活动/耗时/错误映射），以及私有的 Orchestrator 绑定实现。
- `engine_gateway_info.dart`（part）→ 私有信息报告生成函数（`InfoKind` 十种报告）。
- `engine_gateway_impl.dart`（part）→ 私有的 `EngineBinding` 实现。

## 实现约定

- `EngineGateway` 所有异步方法把根包 `HarnessError` 转为 `GatewayException(message: userMessage(), detail: message)`，不泄漏堆栈。
- `loadLanguage` / `saveLanguage` 读写用户级 `~/.1t-code/settings.json` 的 `gui.language`（`auto | zh | en`）；`needsOnboarding` 在用户/项目无任何设置文件、本地凭据无 API Key 且 `ANTHROPIC_API_KEY` / `OPENAI_API_KEY` / `ONE_T_API_KEY` 均为空时为真。
- `openSession` 调根包 `bootstrap()`；`history` 取 `store.loadEvents()`，`events` 只转发打开之后的实时事件（启动事件由 `history` 重放获得）；`snapshot` 来自 `engine.state`，缺失的模型/提供方回退到设置与 provider 名。
- `listSessions` 基于 `SessionStore.listSessions(cwd:)`，`query` 在标题/sessionId/模型/提供方上做大小写不敏感子串过滤（根包无 query 参数）。
- `customCommands` 合并 `bundle.commands` 与 `<cwd>/.agent/skills/*/SKILL.md` 技能命令（同名时自定义命令优先）；`expandCommand` 对应 `CustomCommand.expand` / `SkillCommand.composeMessage`。
- `buildInfoReport` 的标题用 `gui.dialog.info.title.<kind>`；`/stats` 复用根包 `formatSessionStats`，其余条目与根包 TUI 对应弹窗文案同源（中文正文，空态与待办状态复用 `gui.dialog.info.empty.*` / `gui.todos.status.*` 文案）。
- `startOrchestrator` 新建 `OrchestratorManager(mainEngine:, wish:)`，注册 `DispatchTasks`、设置 `extraSystemPrompt`、追加会话级放行规则；`updates` 转发 `manager.updates`，`snapshot` 把 `manager.agents` 映射为 `OrchestratorView`/`AgentCardView`（`activity.kicker` 为当前语言已翻译文本，`detail` 为工具摘要/目标/错误首行；`batchSummary` 在全部子代理进入终态时按 done/error/cancelled 计数生成）；`exit`/`dispose` 反注册 `DispatchTasks`、清空附加系统提示词并销毁管理器。
- `askUser` 回调把根包 `(question, options)` 转为 `AskUserPrompt`（id 为 `ask-N`，`allowCustom` 普通提问为真；`子代理「…」请求使用 …` 或固定三选项识别为 `AskUserKind.subagentPermission` 且不允许自定义输入）。
- `translate` 委托根包 `I18n.t`（支持 `{name}` 占位符），`setLanguage` 调用 `I18n.setOverride('zh'|'en'|null)`。

## 运行与测试命令

```bash
cd gui && flutter analyze lib/src/infrastructure test/infrastructure
cd gui && flutter test test/infrastructure
cd gui && dart format --output=none --set-exit-if-changed lib/src/infrastructure
```
