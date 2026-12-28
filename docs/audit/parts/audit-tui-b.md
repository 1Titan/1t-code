# 审计分片：tui（app.dart / transcript.dart）

- 范围：`lib/src/tui/app.dart`（2224 行，非空非注释 2078 行）、`lib/src/tui/transcript.dart`（797 行，非空非注释 726 行）
- 审计人：audit-tui-b
- 日期：2026-12-28

## 模块概况

- 文件数与总行数：2 个文件，3021 行（`wc -l lib/src/tui/app.dart lib/src/tui/transcript.dart` → `2224` + `797`）
- 入口/公开导出：
  - `app.dart`：`TuiSwitch`(app.dart:67)、`builtinCommands`(app.dart:89)、`TuiApp`(app.dart:116)
  - `transcript.dart`：`TuiItem` 及 4 个子类（transcript.dart:8-59）、`toolSummary`(71)、`extractPartialJsonStrings`(98)、`extractPartialJsonString`(114)、`partialToolSummary`(165)、`TranscriptModel`(187)
- 依赖的本项目模块（import 目标）：
  - `app.dart` 共 **34 条 import 语句**（`grep -c "^import" lib/src/tui/app.dart` → `34`，超小型项目阈值 30）：`../app/bootstrap.dart`、`../context/context.dart`、`../core/{errors,events,models,state,thinking,version}.dart`、`../engine/engine.dart`、`../update/updater.dart`、`../extensions/{commands,plugins,skill_commands}.dart`、`../i18n/i18n.dart`、`../orchestrator/orchestrator.dart`、`../providers/model_listing.dart`、`../sessions/store.dart`，以及本地 `image_protocol/input_editor/keybindings/keys/modal/orchestrator_panel/stats/screen/sidebar/terminal/thinking_overlay/transcript/width`。
  - `transcript.dart` 共 6 条 import：`../core/events.dart`、`../core/models.dart`、`diff.dart`、`markdown.dart`、`screen.dart`、`width.dart`。

## 1. 死代码候选

全局校验方法：对每个私有成员统计文件内出现次数（声明计 1，`app=1` 即无引用）；同名符号跨仓库再 `grep -r` 排除本文件。结果：app.dart 的 51 个私有字段与 66 个私有方法/Getter 在文件内均 ≥2 次（`app=2` 为声明+1 处调用），除下表 `_mcpStatus` 外无“声明后从未使用”的私有成员；跨仓库 `other=0` 属正常（私有成员本不应被外部引用）。transcript.dart 的 15 个私有顶层/成员函数均 ≥2 次引用。

| # | 文件:行号 / 符号 | 类型 | 置信度（可删/待确认/不可删） | 证据（全局搜索命令与结论） | 建议动作 | 优先级（P0/P1/P2/无） |
| --- | --- | --- | --- | --- | --- | --- |
| D1 | `lib/src/tui/app.dart:147` `_mcpStatus` 字段 + `app.dart:1881` 分支 `_mcpStatus != null ? ... : ''` | 私有字段 / 死分支 | 可删 | `grep -n "_mcpStatus" lib/src/tui/app.dart` → 仅 `147:  String? _mcpStatus;` 与 `1881: ...${_mcpStatus != null ? '  $_mcpStatus' : ''}`；`grep -rn "_mcpStatus\|mcpStatus" lib test --include=*.dart` → 同样仅 2 行，**从无赋值**，条件恒假 | 删除字段与 1881 行拼接分支（或接入真实 MCP 状态源） | P2 |
| D2 | `lib/src/tui/app.dart:1552-1554` `case '/exit':` | 死分支（不可达） | 可删 | `grep -n "'/exit'" lib/src/tui/app.dart` → 仅 `1553:      case '/exit':` 1 处；`builtinCommands` 定义（app.dart:89-113）无 `/exit` 键；`_submit` 仅当 `builtinCommands.containsKey(cmd)`（app.dart:1372）才调用 `_handleBuiltin`，故该 case 永不命中。`grep -rn "/exit" lib/src/extensions/*.dart` → 无 | 要么在 `builtinCommands` 注册 `/exit`（与 `/quit` 同义），要么删除该 case | P2 |
| D3 | `lib/src/tui/app.dart:1555-1556` `default: transcript.addInfo('未实现的命令：$cmd', error: true);` | 死分支（不可达） | 可删/待确认 | `builtinCommands` 的 23 个键（89-113）在 `_handleBuiltin`（1418-1554）均有对应 case；`_submit` 只对 `builtinCommands` 内命令调用 `_handleBuiltin`（1372-1374），故 `default` 不可达 | 作为防御性分支可保留，或改为断言；至少标注不可达 | 无 |
| D4 | `lib/src/tui/transcript.dart:165` `partialToolSummary` | 顶层函数（公开但仅内部使用） | 待确认 | `grep -rn "\bpartialToolSummary\b" lib test --include=*.dart` → 仅 `transcript.dart:165`（定义）与 `transcript.dart:360`（内部调用），测试与其他模块 0 处 | 降为私有 `_partialToolSummary`（若后续测试需要再导出） | P2 |
| D5 | `lib/src/tui/transcript.dart:98,114` `extractPartialJsonStrings` / `extractPartialJsonString` | 顶层函数（公开） | 待确认 | `grep -rn "extractPartialJsonString" lib test` → 定义 2 处 + `transcript.dart:691,693,696,700` 内部使用 + `test/subsystems_test.dart:555` 直接测试，无其他 lib 模块引用 | 可保留公开（被测试覆盖）或加 `@visibleForTesting`；不建议删除 | 无 |
| D6 | `lib/src/tui/app.dart:1219-1220` `_modeDesc` / `_orchDesc`、`_orchestratorChip`、`_modeChip`、`_shorten`、`_riskLabel` | 私有方法 | 不可删 | 各符号 `grep -o "\bX\b" lib/src/tui/app.dart \| wc -l`：`_modeDesc`=5、`_orchDesc`=4、`_orchestratorChip`=3、`_modeChip`=3、`_shorten`=2、`_riskLabel`=2，均 ≥2（声明+调用） | 无 | 无 |

## 2. 复杂代码与八类模式命中

统计方法：`awk` 对每个方法做花括号配对得到精确起止行（脚本见下），行数 = 末行 − 首行 + 1（含注释/空行）。**超过 50 行的函数共 10 个**（app.dart 7 个，transcript.dart 3 个）；全部函数参数均 ≤4，无参数超阈值项。嵌套深度为结构性块嵌套（`if/for/switch/else/try` 计入，按 2 空格缩进人工核对；按缩进的机械上界已在实测列注明）。

复核命令：
```bash
wc -l lib/src/tui/app.dart lib/src/tui/transcript.dart
# → 2224 lib/src/tui/app.dart / 797 lib/src/tui/transcript.dart
grep -cvE '^\s*($|//)' lib/src/tui/app.dart   # → 2078（有效代码行，阈值 400，超 5.2 倍）
grep -cvE '^\s*($|//)' lib/src/tui/transcript.dart # → 726
grep -c "^import" lib/src/tui/app.dart         # → 34（阈值 30）
# 行号范围：awk 花括号配对脚本输出，例如 794-979 len=186  void _handleKey(KeyEvent k) {
```

| # | 位置（文件:起止行） | 指标 | 实测数值 | 模式（多余抽象/绕路逻辑/布尔开关/隐式状态/过度泛化/重复实现/死分支/命名背离） | 重构建议 | 优先级 |
| --- | --- | --- | --- | --- | --- | --- |
| C1 | `lib/src/tui/app.dart:1-2224` 整文件 | 文件有效代码行 | 2224 总行 / 2078 有效行（阈值 400，超 5.2 倍）；34 条 import（阈值 30）；单类 `TuiApp` 约 51 个字段 + 63 个方法 | 过度泛化 / 隐式状态 | 按职责拆分为多个 part/类（见下方“拆分建议”），目标单文件 ≤400 行、import ≤30 | P0 |
| C2 | `lib/src/tui/app.dart:1800-2107` `_renderNow` | 行数 / 参数 / 嵌套 | **308 行**（阈值 50，超 6.1 倍）；参数 1（`{bool full}`）；结构嵌套 5（`else`→`for`→`if i==0`→`if placeholder`；缩进上界 8） | 过度泛化 / 隐式状态（读 15+ 字段、写 `_transcriptCacheKey/_scroll/_agentCardHits`） | 拆为 `_drawHeader`、`_drawInputArea`（含 placeholder/agent 只读/overlay 三分支）、`_drawTranscript`（含缓存逻辑）、`_drawSidebar`、`_drawModalStack`、`_emitFrame`；主方法只做布局计算与编排，目标 ≤60 行 | P0 |
| C3 | `lib/src/tui/app.dart:794-979` `_handleKey` | 行数 / 参数 / 嵌套 | **186 行**；参数 1（`KeyEvent k`）；结构嵌套 2（switch case 内 if；缩进上界 5） | 绕路逻辑 / 重复实现 / 隐式状态 | 拆为 `_handleModalKey`（795-830 的弹窗优先级链，可改为表驱动）、`_handleOrchestratorKey`（831-858）、`_handleSuggestionKey`（870-901，其中 888-899 与 `_submit` 的命令解析重复）、`_handleEditorKey`（919-978，改为 `KeyType → action` 映射） | P0 |
| C4 | `lib/src/tui/app.dart:1417-1558` `_handleBuiltin` | 行数 / 参数 / 嵌套 | **142 行**；参数 2（`cmd, args`）；结构嵌套 4（switch→case `/mode` if→else for→if）；含死分支 `/exit` 与不可达 default | 绕路逻辑 / 过度泛化 / 死分支 / 重复实现 | 按命令族抽出 `_handleModelCommand`、`_handleModeCommand`、`_handleInfoCommand`（help/cost/skills/agents/mcp/permissions/context/stats/doctor）、`_handleFileCommand`（image/init/review/plugin/style/theme），或改用 `Map<String, void Function(String)>` 命令表；同时处理 D2/D3 | P0 |
| C5 | `lib/src/tui/app.dart:356-443` `_handleOrchestrator` | 行数 / 参数 / 嵌套 | **88 行**；参数 1（`args`）；结构嵌套 2（缩进上界 6） | 命名背离 / 绕路逻辑 | 方法同时做用法帮助、on/off 开关、main/agents 路由、子代理查找、愿望提交 5 件事，命名却像事件处理器；拆为 `_orchestratorUsage()`、`_enableOrchestrator()`、`_disableOrchestrator()`、`_routeOrchestratorArg()`、`_submitOrchestratorWish()` | P1 |
| C6 | `lib/src/tui/app.dart:1294-1349` `_updateSuggestions` | 行数 / 参数 / 嵌套 | **56 行**；参数 0；结构嵌套 5（`if atEnd`→`if m!=null`→`try`→`for`→`if prefix`→`if isDir`） | 过度泛化 / 重复实现 | 抽 `_slashSuggestions(text)` 与 `_fileSuggestions(text, match)` 两个纯函数，排序/截断逻辑（1317-1319 与 1341-1343）合一 | P1 |
| C7 | `lib/src/tui/app.dart:1360-1415` `_submit` | 行数 / 参数 / 嵌套 | **56 行**；参数 0；结构嵌套 3；命令名解析逻辑与 `_handleKey:888-899`、`_updateSuggestions:1302` 三处重复 | 重复实现 / 命名背离（提交却内含命令分派） | 抽出 `_resolveCommand(text) → (kind, name, args)` 供三处共用；正文提交分支合并（1390-1397 与 1407-1414 的 `_submitOrchestrator`/`engine.submit` 选路可提取 `_sendToEngine(text, images)`） | P1 |
| C8 | `lib/src/tui/app.dart:1007-1059` `_handlePermissionKey` | 行数 / 参数 / 嵌套 | **53 行**；参数 1（`KeyEvent k`）；结构嵌套 3 | 隐式状态 / 绕路逻辑（`bool? allow` + `always` 中间态在 switch 各分支手工拼装，再统一提交） | 将按键映射为枚举/记录结果 `({bool allow, bool always})?`，抽出 `_permissionDecision(k, selected)`，并用选项表（3 项）替代魔数 `3`（1014/1019/1023/1025） | P1 |
| C9 | `lib/src/tui/transcript.dart:288-440` `TranscriptModel.apply` | 行数 / 参数 / 嵌套 | **153 行**；参数 1（`AgentEvent e`）；结构嵌套 3（switch→for→if）；单个 switch 覆盖 16 种事件类型 | 过度泛化 / 隐式状态（直接改 `revision/running/items`） | 按事件族拆 `_applyAssistantEvent`、`_applyToolCall`、`_applyToolDelta`、`_applyToolResult`、`_applyLifecycle`；`toolResult`(396-403) 与 `toolProgress`(404-410) 的 `items.whereType<ToolItem>().where(...).lastOrNull` 重复查找可共用 `_runningTool(id)` | P1 |
| C10 | `lib/src/tui/transcript.dart:569-676` `_renderTool` | 行数 / 参数 / 嵌套 | **108 行**；参数 4（`t, width, theme, expandAll`，达参数上限）；结构嵌套 2；内含 5 个提前 return 分支 | 过度泛化 / 布尔开关（`expandAll` 贯穿且与 `maxChanges: expandAll ? 10000 : 8`、`limit = expandAll ? 30 : 4` 等魔数耦合） | 拆为 `_renderDiffTool`、`_renderErrorTool`、`_renderReadTool`、`_renderListTool`（Glob/Grep）、`_renderGenericTool`；把 `expandAll` 与折叠上限封装为 `RenderOptions` 记录（`maxChanges/maxLines`） | P1 |
| C11 | `lib/src/tui/transcript.dart:205-256` `seedFromMessages` | 行数 / 参数 / 嵌套 | **52 行**；参数 1（`List<Message>`）；结构嵌套 3（for→switch→if） | 绕路逻辑（与 `apply` 的 ToolItem/AssistantItem 构造重复） | 抽出 `_assistantItemFromBlocks`、`_toolItemFromUse(tu)`（`_diffFromInput` 已存在，可复用构造），降低两条状态重建路径的漂移风险 | P1 |
| C12 | `lib/src/tui/app.dart:267-298` `_handleModelPickerKey` 与 `646-675` `_handlePickerKey` | 重复实现 | 两方法 32 / 30 行，`up/down/pageUp/pageDown/home/end/enter/escape` 8 个 case 逐字相同，仅 `enter` 载荷不同 | 重复实现 / 多余抽象 | 抽 `int? applyListNav(KeyEvent k, int selected, int count)` 返回新下标（或 null 表示未处理），两个 picker 共用 | P1 |
| C13 | `lib/src/tui/app.dart:166-168, 1827` `_orchActive` 与 `_orchestrator != null` | 布尔开关 / 隐式状态 | `_orchActive && _orchestrator != null` 判等模式出现在 416、430、1390、1407、1827 共 5 处；`_orchActive` 出现 28 次、`_orchestrator` 30 次，两者须手工同步（302-318、445-460、677-693 各自维护） | 布尔开关 / 隐式状态 | 以 `_orchestrator != null` 单一事实源替代 `_orchActive`（或定义 `bool get _orchActive => _orchestrator != null`），消除 5 处冗余判断与清理时漏置位风险；`_cleanup`(684-686) 与 `_stopOrchestrator`(445-460) 清理逻辑亦重复 | P1 |
| C14 | `lib/src/tui/app.dart:1222-1226` `_orchestratorChip` 与 `1788-1798` `_modeChip` | 重复实现 | 两处均按 `theme.color ? '\x1b[48;5;${c}m\x1b[30m$label\x1b[0m' : '[$label]'` 生成高亮徽章（`_drawAgentTabs` 597/612 又重复同一模式，共 4 处） | 重复实现 | 抽 `String _chip(String label, int color)` 统一 4 处 | P2 |
| C15 | `lib/src/tui/app.dart` 全文 `_dirty = true` 散布（如 755、856、1058 等） | 隐式状态 | `grep -c "_dirty" lib/src/tui/app.dart` → 58 次出现，所有变更点手工置脏，漏置即界面不刷新（如 `_handleKey` 907-918 部分分支不置脏依赖 `_onInput` 兜底） | 隐式状态 | 引入 `void _markDirty() => _dirty = true;` 或把可渲染状态收拢到 `_UiState` 观察者；至少把 `_dirty` 设置集中到 setter 层 | P2 |
| C16 | `lib/src/tui/app.dart:331-354` `_submitOrchestrator` | 参数个数 / 绕路逻辑 | 参数 4（`text, m, {nudges = 0, images = const []}`，达上限）；内部 `unawaited(() async {...}())` 自递归重入（347），提醒逻辑与重试计数是隐式状态 | 绕路逻辑 / 隐式状态 | 改为返回 `Future<void>` 并用 `for` 循环最多 2 次提醒，`nudges` 改为局部变量；避免匿名异步闭包 + 递归 | P2 |
| C17 | `lib/src/tui/app.dart:180,1973-1981` `_transcriptCacheKey` 字符串拼接 | 隐式状态 | 缓存键 `'$viewingKey\|$width\|${theme.color}\|${theme.accent}\|$_expandTools\|${activeTranscript.revision}'` 依赖字段手工拼接，新增渲染依赖项易漏导致脏缓存 | 隐式状态 | 用值对象/record `(String, int, bool, int, bool, int)` 作键或显式 `equals/hashCode`，并在注释中固定依赖清单 | P2 |
| C18 | `lib/src/tui/app.dart:848-850, 954-956, 843-846` 翻页/滚轮滚动 | 重复实现 / 隐式状态 | `pageUp/pageDown` 的 `min(_scroll + max(1, terminal.rows ~/ 2), 100000)` 在 848-850 与 954-956 逐字重复；滚轮方向取反逻辑在 843-846 与 860-867 分布两套（`_scrollBy(3)` 正负约定与 `_scrollBy(direction)` 内部方向相反，见 773-791） | 重复实现 / 命名背离 | 抽 `_pageScroll(int dir)`；统一 `_scrollBy` 的方向约定（当前正数向下滚即回看更早内容，注释应写明） | P2 |
| C19 | `lib/src/tui/app.dart:1207-1217` `_cycleMode` 借道 `_handleOrchestrator('on')`；`1229` `_handleThinkingKey`；`989` `_handleCtrlC` | 命名背离 / 绕路逻辑 | `_cycleMode` 在 `bypassPermissions` 下 `unawaited(_handleOrchestrator('on'))`（1213）而非直接调用 `_createOrchestrator`；`_handleInterrupt` 同时处理 Esc、`_handleThinkingKey` 实为 modal 按键而非思考逻辑 | 命名背离 / 绕路逻辑 | `_cycleMode` 直接调用 `_enableOrchestrator()`；把 `_handleInterrupt` 重命名为 `_onEscapeOrInterrupt` 或按调用点拆分 | P2 |
| C20 | `lib/src/tui/app.dart:714-756` `_onEvent` 与 `462-504` `_onOrchestratorUpdate/_syncAgentTranscript` | 隐式状态 / 绕路逻辑 | `_onEvent` 43 行内混合事件投影、权限弹窗队列构造（718-731）、todo/model/mode 同步；`_syncAgentTranscript` 用 `skippedTaskMessage` 布尔标志 + 游标 Map 隐式增量同步 | 隐式状态 | `_onEvent` 拆 `_buildPermissionAsk(e)`、`_applyEngineState(e)`；`_syncAgentTranscript` 明确游标不变量并抽出 `_seedAgentTranscript(id)` | P2 |
| C21 | `lib/src/tui/transcript.dart:454-458, 442-452` `_renderUser`/`_wrapPrefixed`；`685-729` `_renderStreamingTool`；`733-767` `_renderLiveWrite` | 重复实现 | 流式工具预览（685-729）与已写入实时渲染（733-767）共享截断窗口/换行/末尾行统计逻辑（`cap = expandAll ? 10000 : 8`、`start = total > cap ? total - cap : 0`、`⋮ 前面 $start 行已折叠…`、`wrapToWidth(lines[i].replaceAll('\t','  '), avail)` 完全重复） | 重复实现 | 合并为 `_renderLineWindow({lines, windowStart, avail, width, theme, cursorOnLast})` | P2 |

### 拆分建议（针对 C1）

`app.dart` 当前单类 `TuiApp` 承担 8 类职责，建议按行区间迁出为独立文件（可用 `part` 或组合类）：

1. **输入与按键处理**（`_parser/_onInput/_handleKey/_handleInterrupt/_handleCtrlC/_scrollBy/_updateSuggestions/_acceptSuggestion`，约 762-987、1294-1358 行）→ `tui/input_controller.dart`
2. **命令分派与内置命令**（`_submit/_handleBuiltin/_attachImage/_switchTheme/_outputStyle/_plugins/_review/_showInfo/_showStats/_showContext/_showMcp/_doctor/_initProject`，约 1351-1771 行，约 420 行）→ 按命令族拆 `tui/commands/builtin_commands.dart`、`tui/commands/info_commands.dart`、`tui/commands/project_commands.dart`
3. **弹窗与选择器**（`_PermissionModal/_AskModal/_UpdatePrompt/_UpdateProgress/_SessionPicker/_ModelPicker` 及对应 `_handle*Key/_draw*`，约 37-86、267-298、619-675、1007-1205、2135-2217 行）→ `tui/modal_controller.dart` + `tui/pickers.dart`
4. **Orchestrator 视图**（`_createOrchestrator/_bindOrchestratorWish/_submitOrchestrator/_handleOrchestrator/_stopOrchestrator/_onOrchestratorUpdate/_syncAgentTranscript/_switchAgentView/_cycleAgentView/_handleAgentClick/_orchestratorSummary/_drawAgentTabs`，约 300-617 行，约 317 行）→ `tui/orchestrator_controller.dart`（可复用已有 `orchestrator_panel.dart`）
5. **渲染与布局**（`_renderNow/_welcomeLines/_modeChip/_orchestratorChip/_riskLabel/_shorten/_tickFrame`，约 1773-2224 行，约 450 行）→ `tui/app_renderer.dart`（依赖 `screen.dart`/`modal.dart`/`sidebar.dart` 已有的纯渲染函数）
6. **会话切换与生命周期**（`run/_cleanup/_quit/_switchToSession/_checkForUpdate/_startUpdate`，约 201-237、1086-1169、677-699 行）→ 留在 `app.dart` 壳类，目标 ≤300 行

## 3. 循环依赖与边界违规

核查命令：
```bash
grep -rn "^import" lib/src/tui/*.dart
# 对 app.dart 的 10 个非 tui 依赖逐个检查是否反向 import tui/：
for f in lib/src/app/bootstrap.dart lib/src/sessions/store.dart lib/src/engine/engine.dart lib/src/orchestrator/orchestrator.dart lib/src/extensions/commands.dart lib/src/extensions/plugins.dart lib/src/extensions/skill_commands.dart lib/src/providers/model_listing.dart lib/src/update/updater.dart; do grep -n "tui/" "$f"; done
# → 全部无输出（0 处反向依赖）
grep -rn "import '\.\./\|import '" lib/src/tui/*.dart | grep -E "app\.dart|transcript\.dart|..." # 除 app.dart/transcript.dart 自身外，无其他 tui 文件 import app.dart 或 transcript.dart；
# transcript.dart 仅被 orchestrator_panel.dart 以 `show toolSummary` 引用（orchestrator_panel.dart:6），而 transcript.dart 不 import orchestrator_panel，无环。
```

| # | 依赖链 / 违规导入 | 说明 | 修复方案 |
| --- | --- | --- | --- |
| B1 | 无循环依赖 | `tui/app.dart` → 9 个上层模块 + tui 子模块，均无反向 import `tui/app.dart`；`transcript.dart` → `orchestrator_panel.dart`→`transcript.dart` 仅单向（panel 引 transcript，transcript 不引 panel）；`diff/markdown/screen/width` 为叶子，无环 | 无需修复；拆分 app.dart 时保持新文件不反向 import `app.dart`（用回调或接口注入），避免拆出环 |
| B2 | `lib/src/tui/app.dart` 导入数 34 > 阈值 30 | `grep -c "^import" lib/src/tui/app.dart` → 34；边缘导入来自同时依赖 core(6)/extensions(3)/tui 子模块(13)/app/context/engine/update/i18n/orchestrator/providers/sessions | 按上节拆分后，`app.dart` 壳类只保留 bootstrap/engine/orchestrator/transcript/terminal 等核心 import，各子控制器各取所需，单文件 import 可降至 ≤15 |
| B3 | `lib/src/tui/app.dart:16-18, 22-23, 27-35` 直接依赖 `extensions/plugins.dart`、`sessions/store.dart`、`update/updater.dart`、`providers/model_listing.dart`、`tui/modal.dart` 等 12 个具体实现 | 属于“壳类直接做业务/渲染”的层内耦合，而非跨层违规（tui 层依赖 engine/extensions 是项目既有结构）；但 `TuiApp` 直接调用 `listPlugins/installPlugin/removePlugin/checkForUpdate/downloadVerifiedUpdate` 等 I/O 函数，使输入按键路径（同步、无 await）里混入网络/磁盘逻辑（`_plugins`:1629-1660、`_checkForUpdate`:1086-1105） | 拆分 controller 后把 I/O 封装到 `tui/commands/*`，`TuiApp` 仅回调；不新增依赖 |

## 4. 未核查项

- 未运行 `dart analyze`（本分片仅静态只读审查，且只允许写报告文件）。
- 圈复杂度/认知复杂度未逐分支仪器化计算，表中以“行数 + 参数 + 结构嵌套 + 分支数”近似；`_renderNow`(308 行、分支 >25)、`apply`(153 行、16 个 case)、`_handleBuiltin`(142 行、23 个 case) 明显超阈值（≤10/≤15）。
- 仅审计了 `app.dart` 与 `transcript.dart`；同目录 `modal.dart`、`orchestrator_panel.dart` 等由其他分片负责。

## 5. 分片结论

- P0：4 项（C1 文件 2224 行/2078 有效行超阈值 5.2 倍；C2 `_renderNow` 308 行；C3 `_handleKey` 186 行；C4 `_handleBuiltin` 142 行）
- P1：9 项（C5-C13：`_handleOrchestrator` 88、`_updateSuggestions` 56、`_submit` 56、`_handlePermissionKey` 53、transcript `apply` 153、`_renderTool` 108、`seedFromMessages` 52、picker 按键重复实现、`_orchActive` 双事实源）
- P2：11 项（D1 `_mcpStatus` 死字段、D2 `/exit` 死分支、D4 `partialToolSummary` 可私有化、C14-C21 重复/隐式状态/命名背离、B2 import 数 34>30）—— 注：P2 计数按表格行计为 11（D1、D2、D4、C14、C15、C16、C17、C18、C19、C20、C21），B2 并入 C1 的 import 说明
- 关键位置：
  - `lib/src/tui/app.dart:1800-2107` `_renderNow`（308 行，全文件最大热点）
  - `lib/src/tui/app.dart:794-979` `_handleKey`（186 行）
  - `lib/src/tui/app.dart:1417-1558` `_handleBuiltin`（142 行，含不可达 `/exit`）
  - `lib/src/tui/app.dart:147,1881` `_mcpStatus` 从未赋值 → 死分支
  - `lib/src/tui/app.dart:267-298` vs `646-675` 两个 picker 键处理逐字重复
  - `lib/src/tui/transcript.dart:288-440` `apply`（153 行）、`569-676` `_renderTool`（108 行）
