# 真实引擎 GUI 命令 / 设置 / 模型 / Orchestrator 功能集成测试报告（test-flow-commands）

- 日期：2026-12-28
- 角色：test-flow-commands（仅新增 `gui/test/functional_commands/**` 与本报告，未修改 `gui/lib` 源码与既有测试）
- 被测对象：真实 `OneTEngineGateway`（根包 `Engine` + `SessionStore` + 真实 `Settings`/`I18n`/`CommandRegistry`/`OrchestratorManager`）+ 真实 `AppController`/`ChatController`/`OrchestratorController` + 真实 `OneTApp`/`AppShell`/`ComposerBar`/`InfoDialog`/`ModelPickerDialog`/`SettingsPage`/`OrchestratorPanel`
- 模型提供方：根包 `MockProvider`（脚本化响应；不访问网络、不读写真实 `~/.1t-code`）
- 运行环境：Windows 11 Pro for Workstations 10.0.26300；Flutter 3.50.4 / Dart 3.14.4

说明：测试环境未设置 `gui.language`，`AppController.initialize` 会把根包语言恢复为 `system`，在测试宿主下解析为英文；界面断言均使用真实 `tr(key)` / `I18n.t` 结果，不写死中文或英文文案。

## 1. 测试文件与隔离方式

| 文件 | 作用 |
|---|---|
| [`gui/test/functional_commands/_harness.dart`](../../test/functional_commands/_harness.dart) | 临时目录隔离（`Directory.systemTemp.createTempSync` + `setDataHomeOverride` + 同步写入 `settings.json`）、`FunctionalEnv`、真实网关装配、`pumpRealApp` / `pumpReal` / `waitForCondition` / `unmountRealApp` / `enterComposer` |
| [`gui/test/functional_commands/slash_commands_test.dart`](../../test/functional_commands/slash_commands_test.dart) | 斜杠命令真实链路（控制器级 + 真实引擎）：信息命令报告、模式/思考/模型切换、压缩、清空、退出、未知命令、自定义命令、Orchestrator 开关（12 个用例） |
| [`gui/test/functional_commands/ui_slash_dialogs_test.dart`](../../test/functional_commands/ui_slash_dialogs_test.dart) | 斜杠命令真实 UI 链路（`OneTApp` + `AppShell`）：输入区提交 → 弹层 → `InfoDialog`/确认框、错误提示、自定义命令面板（8 个用例） |
| [`gui/test/functional_commands/model_picker_test.dart`](../../test/functional_commands/model_picker_test.dart) | 模型选择器：真实 `listModels`、真实点选/搜索切模型、Fake 失败态重试与手动输入（4 个用例） |
| [`gui/test/functional_commands/settings_flow_test.dart`](../../test/functional_commands/settings_flow_test.dart) | 设置页真实链路：保存落盘 + 重新 `AppController.initialize` 一致、非法输入校验不落盘、主题即时生效（2 个用例） |
| [`gui/test/functional_commands/orchestrator_flow_test.dart`](../../test/functional_commands/orchestrator_flow_test.dart) | Orchestrator 真实链路：启动 → `OrchestratorView.active` → 脚本化 `DispatchTasks` 派发子代理 → 卡片出现 → 退出清理（2 个用例） |

隔离与推进策略：

- 每个用例独占 `%TEMP%\one_t_gui_flow_*`：`work/` 为 `cwd`，`data_home/` 通过根包 `setDataHomeOverride` 重定向为 `~/.1t-code`；初始 `settings.json` 同步写入 `{"provider":"mock","model":"mock-1"}`；`tearDown` 复位 `I18n`/翻译器/目录覆盖并清理临时目录（Windows 偶发文件占用时忽略删除异常）。
- `testWidgets` 运行在 fakeAsync 区，真实引擎的文件 I/O 通过 `pumpReal` 交替 `tester.runAsync(delay)` 与 `pump(16ms)` 推进；`unmountRealApp` 交替推进真实事件循环与虚拟时钟，确保 `Engine.dispose` 的 5 秒超时定时器被取消/过期，避免 pending timer 报错。
- Orchestrator 激活但尚未派发时 `OrchContent` 显示无限动画的等待指示器，`pumpReal(..., settle: false)` 只按条件等待而不调用 `pumpAndSettle`。
- 根包 `Engine` 每轮结束后会在后台发起“记忆维护助手”请求并复用同一个 `MockProvider` 脚本游标；涉及多轮对话的用例（如 `/compact` 长对话成功路径）在脚本中为每轮预留一次无效记忆输出，并等待 `mock.requests.length` 达标后再提交下一轮，保证确定性。

## 2. 验收结果

命令均在 `gui/` 下执行（`export PATH="/d/DevTool/flutter/bin:$PATH"`）：

| 命令 | 结果 |
|---|---|
| `flutter analyze test/functional_commands` | **No issues found**（0 issues） |
| `dart format --set-exit-if-changed test/functional_commands` | 通过（6 files, 0 changed） |
| `flutter test test/functional_commands` | **28 / 28 通过**（全量约 23–28s；连续多次复跑均通过） |

## 3. 用例清单

### 3.1 斜杠命令（控制器级，真实网关，`slash_commands_test.dart`）

| # | 用例 | 断言要点 | 结果 |
|---|---|---|---|
| 1 | 9 条信息命令均触发 `dialogRequest` 且真实报告非空 | `/help /stats /context /cost /todos /skills /agents /mcp /doctor`：`SlashCommandResult.ok/openedDialog/commandId`、`dialogRequest.kind` 与 `infoKind` 对应、`loadInfoReport` 各分区行拼接非空、`takeDialogRequest` 后清空 | 通过 |
| 2 | 已知缺陷：`/permissions` 未注册为内置命令 | `InfoKind.permissions` 真实报告非空可生成；但 `/permissions` 返回 `unknownCommand` 且不产生 `dialogRequest`（详见 §4.1） | 通过 |
| 3 | `/mode auto` 切换真实引擎模式 | `chat.mode` 与 `binding.snapshot.mode` 变为 `auto`；非法参数返回 `unknownCommand` 且模式不变 | 通过 |
| 4 | `/thinking high` 切换思考强度 | `chat.thinkingLevel` 与 `binding.snapshot.thinkingLevel` 变为 `high`；非法参数不改变状态 | 通过 |
| 5 | `/model mock-2` 切换模型 | `chat.model` / `binding.snapshot.model` 为 `mock-2`；随后 `submit` 的首个 `ModelRequest.model == mock-2` | 通过 |
| 6 | `/compact` 短对话由真实引擎抛错 | `ok=false`，`lastCommandError` 含“对话过短”（真实为根包 `userMessage`，非 GUI 键，见 §4.2），`compactionCount` 仍为 0 | 通过 |
| 7 | `/compact` 长对话（3 轮 6 条消息）真实摘要压缩成功 | `ok=true`，真实引擎调用摘要请求并发出 `context_compacted`，`chat.compactionCount == 1` 且 `binding.snapshot.compactionCount == 1` | 通过 |
| 8 | `/clear` 空对话直接清空；非空时请求确认 | 空对话无弹层；有内容时 `dialogRequest.kind == clearConfirm` 且 `count == items.length`，确认前条目保留，`clearTranscript()` 后清空 | 通过 |
| 9 | `/exit` 请求退出确认 | `dialogRequest.kind == quitConfirm`，不直接改变 `sessionId` / `isAttached` | 通过 |
| 10 | 未知命令与空斜杠报错 | `/no-such cmd` → `commandId=no-such`、`errorKey=unknownCommand`；`/` 同样报错且无弹层 | 通过 |
| 11 | 临时 `cwd/.1t-code/commands/review.md`：`/review foo bar` 展开并提交产生对话 | `loadCustomCommands` 含非 skill 的 `review`（description 正确）；`expandCommand` 得到 `Review: foo bar`；`ok/submitted` 正确；`MockProvider` 请求中出现 `Review: foo bar`；transcript 出现该 `UserItem` 与助手回复；`/help` 报告含 `/review` | 通过 |
| 12 | `/orchestrator` 缺愿望报错；`on`/`off`/`/mode orchestrator` 切换视图 | 缺参数返回 `orchestratorNeedsWish`；`on` 后视图 `active=true, wish=''`；`off` 后 `active=false, agents` 为空；未激活时再次 `off` 不报错；`/mode orchestrator` 进入待命 | 通过 |

### 3.2 斜杠命令（真实 UI 链路，`ui_slash_dialogs_test.dart`）

| # | 用例 | 断言要点 | 结果 |
|---|---|---|---|
| 13 | 9 条信息命令经输入区提交后打开非空 `InfoDialog` 且可关闭 | 逐个在 `composer-input` 输入并点击发送 → 弹窗加载完成、`InfoDialog.error == null`、`report.kind` 正确、分区文本非空、标题与正文 `SelectableText` 可见（`help` 含 `/help` 与 `/orchestrator`、`stats` 含真实 `sessionId`、`doctor` 含 `mock`）→ 点击 `info-close` 后弹窗消失且 `dialogRequest` 为空 | 通过 |
| 14 | `InfoKind.permissions` 弹窗可渲染并关闭（当前无斜杠入口） | 通过 `requestDialog(ChatDialogKind.permissions, infoKind: InfoKind.permissions)` 打开：正文含 `default`、非空，可关闭 | 通过 |
| 15 | `/mode auto` 与 `/thinking high` 经输入区提交后顶栏即时更新 | `chat.mode`/`binding.snapshot.mode` 为 `auto` 且 `badge-mode` 文案为 `tr('mode.auto.name')`；`chat.thinkingLevel`/`binding.snapshot.thinkingLevel` 为 `high` 且 `badge-thinking` 为 `tr('gui.thinking.high')` | 通过 |
| 16 | `/compact` 短对话在输入区显示真实引擎错误并可关闭 | `composer-error` 出现，文本含“对话过短”，`compactionCount == 0`；点击 `composer-error-dismiss` 后错误消失且 `lastCommandError` 清空 | 通过 |
| 17 | `/clear` 非空对话需确认：取消保留条目，确认后清空 | 先经输入区发送“你好”并收到脚本回复；`/clear` 弹出标题为 `tr('gui.composer.confirm.clear', count)` 的确认框；点取消后条目数不变；再次 `/clear` 确认后 `items` 为空且弹窗关闭 | 通过 |
| 18 | `/exit` 需确认：取消不退出，确认调用 `SystemNavigator.pop` | 拦截 `SystemChannels.platform` 记录 `SystemNavigator.pop`：取消后调用次数 0 且 `isAttached`；再次 `/exit` 确认后调用次数 1 | 通过 |
| 19 | 未知命令显示内联错误、恢复草稿并可关闭 | `composer-error` 文案为 `tr('gui.composer.error.unknownCommand', name: 'nope')`，输入框草稿恢复为 `/nope arg`，`dialogRequest` 为空；关闭错误后提示消失 | 通过 |
| 20 | 自定义命令 `/review foo`：面板可见、展开模板并提交产生对话 | 输入 `/rev` 斜杠面板出现 `slash-tile-review` 与描述 `Review changes`；输入 `/review foo` 发送后收到脚本回复 `评审回复：通过`，`UserItem` 与引擎首个用户消息均为 `Review: foo` | 通过 |

### 3.3 模型选择器（`model_picker_test.dart`）

| # | 用例 | 断言要点 | 结果 |
|---|---|---|---|
| 21 | 真实 `OneTEngineGateway.listModels` 返回 `mock-1..3` | 未开会话时经设置构造 provider 返回 `mock-1/2/3`；`openSession` 后 `binding.listModels()` 同样返回 `mock-1/2/3` | 通过 |
| 22 | 真实网关 `listModels` 失败转换为 `GatewayException` | `provider=openai-compatible` 且无 `baseUrl` 时 `listModels` 抛 `GatewayException`，`message` 含 `baseUrl` | 通过 |
| 23 | 真实模型选择器列出 `mock-1..3`，点选 `mock-2` 切换并用于后续请求 | 经输入区 `/model` 打开真实 `ModelPickerDialog`，三个选项完整、标签含 `mock-2  —  Mock 演示模型 2`、`currentModel == mock-1`；点击 `model-option-mock-2` 后弹窗关闭、`chat.model`/`binding.snapshot.model`/顶栏 `badge-model` 均为 `mock-2`；随后发送消息的首个请求 `model == mock-2`；再次打开用搜索 `mock-3` 过滤并点击 `model-use` 切到 `mock-3` | 通过 |
| 24 | 模型选择器失败态（Fake 网关） | `listModels` 失败时显示 `Failed to load models: mock list failure`、重试按钮与手动输入框；清除失败重试后列表为空显示空态；手动输入 `mock-x` 切换失败（`setModel` 抛错）显示 `Switch failed: cannot switch` 且弹窗不关、`modelSelections` 为空；清除失败后再次点击使用成功关闭并记录 `mock-x` | 通过 |

### 3.4 设置页真实链路（`settings_flow_test.dart`）

| # | 用例 | 断言要点 | 结果 |
|---|---|---|---|
| 25 | 修改 `model`/`theme`/`permissionMode`/`maxTurns` 保存落盘，重新 `initialize` 读取一致 | 进入设置页：点主题“深色”后 `controller.themeMode == dark`、`MaterialApp.themeMode == ThemeMode.dark`、页面 `Theme.brightness == dark` 且 `settings.json` 的 `theme == dark`；输入模型 `mock-3`、选权限 `auto`、最大轮数 `12`，点击保存后 `controller.settings` 更新且弹出“已保存”；`settings.json` 含 `model=mock-3/theme=dark/permissionMode=auto/maxTurns=12`；卸载应用后用全新网关 + 新 `AppController.initialize` 读取四字段与主题模式一致 | 通过 |
| 26 | 非法输入校验失败：显示字段错误且不写盘 | 输入 `maxTurns=0`、`baseUrl=not-a-url` 保存：显示 `settings-error-maxTurns` / `settings-error-baseUrl` 及对应 i18n 文案、无“已保存”、`settings.json` 字节不变、`controller.settings` 保持原值；再输入 `compactThreshold=0.99` 同样拦截且文件不变 | 通过 |

### 3.5 Orchestrator 真实链路（`orchestrator_flow_test.dart`）

| # | 用例 | 断言要点 | 结果 |
|---|---|---|---|
| 27 | 真实链路：`/orchestrator` 启动 → `DispatchTasks` 派发 → 子代理视图完成 → `off` 清理 | 脚本化 `MockProvider` 首轮返回 `DispatchTasks`（alpha/implementer、beta/tester）→ `/orchestrator <wish>` 后 `view.active=true, wish=<wish>, agents` 空 → `submit(wish)` 后真实 `OrchestratorManager` 派发两个独立子代理会话：视图出现 2 张卡片且均 `done`、角色/文件范围正确、`batchSummary` 非空；主代理两次请求带“Orchestrator 主代理”系统提示与愿望，第二轮工具结果含两个子代理汇报；两个子代理请求带各自“子代理「…」”系统提示；`/orchestrator off` 后视图 `active=false, agents` 为空 | 通过 |
| 28 | 真实 UI 链路：子代理卡片出现在面板，退出按钮清理 | 经输入区 `/orchestrator <wish>` 启动后 `orch-main-card` 出现；发送愿望消息后 `orch-agent-a1`/`orch-agent-a2` 卡片、`#1 alpha`/`#2 beta`、`2 子代理` 徽标、顶栏 `agent-chip-a1/a2` 均出现；点击 `orch-exit-btn` 后卡片与列表清空、视图 `active=false` | 通过 |

## 4. 发现的问题（真实 bug / 缺陷）

### 4.1 `/permissions` 未注册为内置斜杠命令（功能缺口）

- `gui/docs/design/dialogs.md` §3 要求 `InfoDialog` 统一展示 `/help /stats /context /cost /doctor /mcp /skills /agents /todos /permissions`，`InfoKind.permissions`、`InfoDialog` 空态与 `ChatDialogKind.permissions` 弹层分支均已实现，但 `gui/lib/src/domain/slash_commands.dart` 的 `kBuiltinSlashCommands`（18 条）不包含 `permissions`，`ChatController._dispatchSlash` 走自定义命令分支后返回 `unknownCommand`，`ChatDialogKind.permissions` 在 `gui/lib` 中没有任何调用方（仅 `engine_gateway_info.dart`、`info_dialog.dart`、`shell_dialogs.dart` 的 switch 分支）。
- 实测：`/permissions` → `ok=false, errorKey=gui.composer.error.unknownCommand`，不打开 `InfoDialog`；权限报告本身可经 `buildInfoReport(InfoKind.permissions)`（或直接 `requestDialog`）正常渲染。
- 用例 2 与用例 14 固化了当前行为与可用部分，修复后需将用例 2 改为期望 `dialogRequest(kind/infoKind=permissions)` 并移除用例 14 的说明。

### 4.2 `/compact` 短对话错误绕过 GUI i18n key（国际化不一致）

- `ChatController.compact()` 捕获异常后调用 `_readableError(error, 'gui.composer.error.compactTooShort')`；真实 `EngineGateway` 的 `_guardGateway` 会把根包 `ContextOverflowError` 包装成 `GatewayException(message: error.userMessage())`，而 `_readableError` 对非空 `GatewayException.message` 直接返回，因此 `lastCommandError` 是根包中文文案 `上下文已满：对话过短，无法继续压缩`，`gui.composer.error.compactTooShort`（“当前上下文太短，无需压缩”）不会生效。界面在英文语言下也会显示中文错误。用例 6 与用例 16 断言当前真实文案。

### 4.3 设置保存写入 `gui` 字段触发根包配置警告（集成契约不一致）

- 设置页任意保存（`GuiSettingsDraft.toPatch()` 总是携带 `language`）都会把 `{"gui":{"language":"auto"}}` 合并写入用户 `settings.json`；根包 `Settings.load` 的已知字段列表不包含 `gui`，因此之后每次加载都会向 stderr 打印：`[1t] 配置警告：<...>/settings.json 含未知字段 "gui"（已忽略）`（网关单独用 `_readLanguage` 读取该字段，功能不受影响，但每次启动/重载都会产生噪音警告）。用例 25 运行时可见 4 次该警告。建议根包 `known` 集合加入 `gui`，或 GUI 仅在语言实际改变时写 `gui`。

### 4.4 顶栏徽标在测试字体/较窄可用宽度下布局溢出（次要布局健壮性）

- 在 1400 逻辑宽度（Expanded 布局）下，模式徽标切换为较长英文文案 `auto · auto-approve low risk` 时，`StatusBadge` 内 `Row`（`gui/lib/src/ui/shared/status_badge.dart:104`）在顶栏 `Flexible` 分配的半宽内溢出 5px（Ahem 测试字体每字符 1em，真实字体下通常可容纳；大字体缩放/更窄窗口可能复现）。用例 15 改用 1600 宽度避免该次生首屏溢出；未修改 `gui/lib`，记录供布局后续加固（如徽标 `Text` 增加省略/换行约束）。

### 4.5 测试侧观察（非产品缺陷）

- `FakeEngineGateway.translate` 对未配置的 key 原样返回 key；若用于整页 `OneTApp`，未翻译的长 key 会进入 `StatusBadge` 并超出侧栏宽度。用例 24 显式提供短译文规避，不涉及真实网关（真实网关始终委派根包 `I18n.t`，有中文回退）。
- `/orchestrator <wish>` 斜杠命令只负责启动并把愿望写入 `OrchestratorView.wish`，不会自动提交愿望文本；实际派发需用户继续发送一条消息（或 `/mode orchestrator` 待命后首条消息自动写入愿望），这与 `_attachWishIfNeeded` 的设计一致。

## 5. 未覆盖路径

- `/new` 与 `/resume` 斜杠命令的真实会话切换/恢复链路（由 `test-flow-chat` 的会话流程覆盖，本切片未重复）。
- `/mode` 无参数模式菜单弹层、`/thinking` 无参数思考选择器弹层、权限 `bypassPermissions` 二次确认弹层的真实 UI 交互（控制器级/参数路径已覆盖，菜单弹层 UI 已有既有组件测试）。
- 模型选择器的真实网络失败路径：离线环境中无法用真实 provider 构造“会话已建立但 `listModels` 失败”的场景，故失败态（加载失败重试、手动输入、切换失败回显）使用 `FakeEngineGateway` + `FakeEngineBinding.fail(...)`；真实 `OneTEngineGateway.listModels` 的失败转换（`GatewayException`）已单独用例覆盖（用例 22）。
- 子代理转发权限弹窗（`AskUserPrompt` 子代理删除命令询问）在 GUI 中的真实弹层交互（根包 `orchestrator_test.dart` 已覆盖 manager 层，本切片 Orchestrator 脚本未触发工具/权限）。
- `/orchestrator off` 后引擎工具注册表中 `DispatchTasks` 是否移除无法通过 `EngineBinding` 端口直接观测，仅断言了视图清理与后续关闭正常；根包层无对应查询接口。
- 设置页其他字段（`allowedDirs`/`sandbox`/`allowPrivateFetch`/`updateUrl`/`outputStyle`/`searchUrl`/`autoCompact` 开关、语言切换与放弃修改确认弹窗）的 UI 链路由既有 `settings_page_test.dart` 覆盖，本切片只覆盖要求中的 4 个字段、主题即时生效与 3 类非法校验。
- 退出确认后的真实进程终止（`SystemNavigator.pop` 已在测试中通过平台通道拦截计数，不实际退出应用）。
