# 审计分片：tui（除 app.dart、transcript.dart 外）

- 范围：lib/src/tui/**（app.dart、transcript.dart 由 audit-tui-b 负责，本分片仅读取它们确认调用关系）
- 审计人：audit-tui-a
- 日期：2026-12-28

## 模块概况

- 文件数与总行数：本分片 17 个文件，`wc -l` 合计 3151 行（全 tui 目录 19 文件 6003 行，其中 app.dart 2224、transcript.dart 797 不在范围）。有效代码行（去空行与整行注释）如下：

| 文件 | 总行 | 有效行 | 外部引用方（lib/bin/test/tool，排除 one_t_code.dart 导出） |
| --- | --- | --- | --- |
| diff.dart | 173 | 159 | transcript.dart、test/redesign_test.dart |
| image_protocol.dart | 91 | 78 | app.dart、test/features_test.dart、test/oauth_sixel_test.dart |
| input_editor.dart | 185 | 157 | app.dart、test/tui_test.dart、test/extras_test.dart |
| keybindings.dart | 162 | 146 | app.dart、test/extras_test.dart、test/redesign_test.dart |
| keys.dart | 198 | 185 | app.dart、test/interaction_test.dart、test/orchestrator_test.dart、test/redesign_test.dart、test/subsystems_test.dart |
| markdown.dart | 227 | 201 | transcript.dart、test/redesign_test.dart |
| modal.dart | 373 | 321 | app.dart、test/interaction_test.dart、test/tweaks_test.dart、test/subsystems_test.dart、test/model_listing_test.dart |
| orchestrator_panel.dart | 256 | 225 | app.dart、test/orchestrator_test.dart |
| screen.dart | 131 | 108 | app.dart、全部 tui 渲染文件、test/* |
| sidebar.dart | 68 | 60 | app.dart、test/tui_polish_test.dart、test/subsystems_test.dart |
| sixel.dart | 259 | 241 | image_protocol.dart、test/oauth_sixel_test.dart |
| splash.dart | 338 | 307 | bin/1t.dart、test/splash_test.dart |
| stats.dart | 46 | 43 | app.dart、test/interaction_test.dart |
| terminal.dart | 122 | 95 | bin/1t.dart（SharedInput）、app.dart、splash.dart、test/subsystems_test.dart |
| thinking_overlay.dart | 104 | 87 | app.dart、test/subsystems_test.dart |
| width.dart | 144 | 127 | 全部 tui 渲染文件、test/tui_test.dart |
| win_console.dart | 105 | 87 | terminal.dart |

  证据命令：`for f in lib/src/tui/*.dart; do ... wc -l; grep -v '^\s*$' | grep -v '^\s*//' | wc -l; done`。无单文件超过 400 有效行阈值（最大 modal.dart 321、splash.dart 307）。

- 入口/公开导出（lib/one_t_code.dart 第 56–74 行导出 tui 全部 19 个文件，包括本分片全部文件）：
  - `export 'src/tui/app.dart'`、`transcript.dart`（另一分片），本分片全部 17 个文件也均被 `lib/one_t_code.dart` 显式导出（第 57–74 行）。
  - bin/1t.dart 直接 import：`src/tui/app.dart`（TuiApp）、`src/tui/splash.dart`（playStartupSplash，bin/1t.dart:315）、`src/tui/terminal.dart`（SharedInput，bin/1t.dart:324）。
  - 其余 lib/src（非 tui）无任何文件 import `tui/`：`grep -rn "tui/" lib/src --include=*.dart | grep -v "^lib/src/tui/"` → 空。
  - tool/** 仅通过 `package:one_t_code/one_t_code.dart` 桶文件引用，无直接 tui import。
- 依赖的本项目模块（import 目标，排除 dart:* 与 tui 内部）：
  - modal.dart → `../i18n/i18n.dart`、`../providers/model_listing.dart`、`../sessions/store.dart`
  - orchestrator_panel.dart → `../core/events.dart`、`../orchestrator/orchestrator.dart`、`transcript.dart`（仅 `show toolSummary`）
  - sidebar.dart → `../core/state.dart`、`../i18n/i18n.dart`
  - keybindings.dart → `../context/context.dart`（`show userDataHome, projectDataHome`）
  - stats.dart → `../core/models.dart`、`../core/state.dart`
  - thinking_overlay.dart → `../core/thinking.dart`、`../i18n/i18n.dart`
  - image_protocol.dart → `../core/models.dart`、`sixel.dart`
  - splash.dart → `../core/version.dart`、`terminal.dart`
  - terminal.dart → `screen.dart`、`win_console.dart`
  - 其他（diff/markdown/input_editor/keys/screen/sixel/width/win_console）仅依赖 tui 内部或 dart 库。

## 1. 死代码候选

| # | 文件:行号 / 符号 | 类型 | 置信度（可删/待确认/不可删） | 证据（全局搜索命令与结论） | 建议动作 | 优先级（P0/P1/P2/无） |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | lib/src/tui/input_editor.dart:16 `InputEditor.undoDepth` | 未使用公开 getter | 可删 | `grep -rn "undoDepth" lib bin test tool --include=*.dart` → 仅定义行 1 处命中（lib/one_t_code.dart 导出该文件但无调用方） | 删除 getter；如担心外部 API 兼容则保留并标注 `@Deprecated` | P2 |
| 2 | lib/src/tui/screen.dart:9 `Ansi.inverse` | 未使用常量 | 可删 | `grep -rn "inverse" lib bin test tool --include=*.dart` → 仅 screen.dart:9 定义 | 删除 | P2 |
| 3 | lib/src/tui/screen.dart:62 `Theme.warn` | 未使用方法 | 可删 | `grep -rn "\.warn(" lib bin test tool --include=*.dart` → 无 tui/测试调用（仅 core/logger.dart 有同名无关方法） | 删除，或补单测纳入覆盖 | P2 |
| 4 | lib/src/tui/screen.dart:98-106 `Screen.renderFull` | 未使用方法（与 FrameRenderer 重叠） | 可删 | `grep -rn "renderFull" lib bin test tool --include=*.dart` → 仅定义行；app.dart 实际使用 `FrameRenderer.render`/`invalidate`（app.dart:215、969、1599、1603） | 删除，或令其委托 FrameRenderer 避免两套全屏重绘逻辑 | P2 |
| 5 | lib/src/tui/terminal.dart:40 `Terminal.colorSupported` getter | 未使用公开 getter | 可删 | `grep -rn "colorSupported" lib bin test tool --include=*.dart` → 仅 terminal.dart 内部字段 `_colorSupported` 的 5 处引用，getter 无外部调用 | 删除 getter（保留私有字段） | P2 |
| 6 | lib/src/tui/sixel.dart:12-16 `RgbaImage.pixelAt` | 未使用方法 | 可删 | `grep -rn "pixelAt" lib bin test tool --include=*.dart` → 仅定义行 | 删除 | P2 |
| 7 | lib/src/tui/sixel.dart:147 `encodeSixel({int maxColors = 216})` 参数 | 未使用参数 | 可删 | 函数体 147–218 行内无 `maxColors` 引用；`grep -rn "maxColors" lib bin test tool --include=*.dart` → 仅签名处 1 处命中。注释却宣称「最多 216 色」 | 删除参数（量化本身固定 6^3=216 色），或实际实现截断 | P2 |
| 8 | lib/src/tui/image_protocol.dart:20 `if (TERM startsWith 'xterm-kitty')` | 死分支 | 可删 | 第 14 行已判断 `TERM.contains('kitty')`，`xterm-kitty` 必然命中第 2 行返回 kitty，第 20 行不可达；test/features_test.dart:301 只测 `TERM='xterm-kitty'` 走的是第 14 行 | 删除第 20 行 | P2 |
| 9 | lib/src/tui/image_protocol.dart:38-54 `loadImageAttachment` | 生产代码未调用、与 app 逻辑重复 | 待确认（可删） | `grep -rn "loadImageAttachment" lib bin test tool --include=*.dart` → 仅 image_protocol.dart:38 定义 + test/features_test.dart:316/319/321 调用；app.dart 的 `/image` 在 app.dart:1560-1590 自行同步实现绝对路径拼接 + `mediaTypeForPath` + `maxImageBytes` 校验 + base64 | 生产路径改为复用/抽取同一实现，或将其降级为测试专用并从公共导出移除 | P2 |
| 10 | lib/src/tui/splash.dart:156-158 `if (fade < 1.0) { /* 注释 */ }` | 空分支死代码 | 可删 | 块内仅有注释、无任何语句（splash.dart:156-158） | 删除空 if 及注释 | P2 |
| 11 | lib/src/tui/diff.dart:157 `k == 0 ? '  ${theme.subtle(wrapped[k])}' : '  ${theme.subtle(wrapped[k])}'` | 同分支三元（死分支） | 可删 | 两个分支字符串完全相同（diff.dart:157） | 合并为 `out.add('  ${theme.subtle(wrapped[k])}')` | P2 |
| 12 | lib/src/tui/modal.dart:106 `${k == 0 ? '' : ''}` | 空三元死代码 | 可删 | modal.dart:106 两分支均为空串 | 删除该插值 | P2 |
| 13 | lib/src/tui/width.dart:78 `len == 2 && cp >= 0x20000 ? 2 : runeWidth(cp)` | 冗余特判 | 待确认 | `_isWide`（width.dart:34-35）已覆盖 `0x20000–0x3FFFD`，`runeWidth(cp)` 对该区间已返回 2；仅 `cp > 0x3FFFD` 时两者不同（当前 Unicode 辅助平面汉字上限 0x3FFFD） | 改为直接 `runeWidth(cp)`，行为基本等价 | P2 |

## 2. 复杂代码与八类模式命中

（阈值：单文件有效代码 ≤400；单函数 ≤50 行；参数 ≤4；嵌套深度 ≤3；圈复杂度 ≤10；认知复杂度 ≤15；单文件导入数 ≤30；单文件导出符号 ≤15。行号区间为函数体起止行，行数=结束-开始+1。）

| # | 位置（文件:起止行） | 指标 | 实测数值 | 模式（多余抽象/绕路逻辑/布尔开关/隐式状态/过度泛化/重复实现/死分支/命名背离） | 重构建议 | 优先级 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | lib/src/tui/orchestrator_panel.dart:44-212 `buildOrchestratorPanel` | 函数长度、参数数 | 169 行；8 个参数（agents/wish/viewingId/permissionLabel/width/maxRows/theme/tick）；闭包 add/fg/bold/italic/bg/pill/cardRow/labelRow/styleActivity 9 个 | 过度泛化 + 绕路逻辑 | 拆分为 `_buildHeader`、`_buildMainCard`、`_buildAgentCard(agent, idx, …)` 与 `_AgentCardPainter` 类，参数收敛为对象（如 `OrchestratorPanelSpec`），每段 ≤50 行、参数 ≤4 | P1 |
| 2 | lib/src/tui/keys.dart:55-197 `KeyParser.feed` | 函数长度、嵌套深度 | 143 行；最大嵌套 5（while → if cu==0x1b → if startsWith('\x1b[<') → if m != null → if group4=='M'）；内含 27 项转义序列表每次调用重建 | 绕路逻辑 + 重复实现（常量表在方法内重建） | 把 `seqs` 提升为 `static const` 顶层映射；提取 `_parseSgrMouse`、`_parseEscapeSeq`、`_parseControl` 三个私有方法，主循环 ≤50 行，嵌套 ≤3 | P1 |
| 3 | lib/src/tui/markdown.dart:8-138 `renderMarkdown` | 函数长度、嵌套深度、圈复杂度 | 131 行；嵌套深度 4（while → if fence → while 收尾围栏 → if 闭合）；约 20 个分支/正则每次行循环重建 | 绕路逻辑（巨型状态机）+ 重复实现（多个 RegExp 每次迭代重建） | 拆成 `_renderCodeFence`、`_renderTable`、`_renderQuote`、`_renderListItem` 等，提升 RegExp 为顶层 `static final`；主循环仅做分派 | P1 |
| 4 | lib/src/tui/sixel.dart:31-144 `decodePng` | 函数长度 | 114 行；嵌套 ≤3 | 绕路逻辑（解析 + 反滤波 + 像素格式展开三段混写） | 拆分 `_parseChunks`、`_unfilterScanlines`、`_convertToRgba`，各自 ≤50 行 | P1 |
| 5 | lib/src/tui/sixel.dart:147-218 `encodeSixel` | 函数长度、嵌套深度 | 72 行；嵌套 4（for y0 → for k → for x → for dy） | 绕路逻辑 + 布尔/隐式状态（`runChar=-1` 哨兵、闭包 flush 捕获可变状态）；#7 死参数 maxColors | 拆出 `_buildPalette` 与 `_encodeBand`，用显式 `(char,len)` 游程状态代替哨兵；删除 maxColors | P1 |
| 6 | lib/src/tui/modal.dart:44-138 `drawChoiceModal` | 函数长度、参数数 | 95 行；5 个参数（screen/cols/rows/spec/theme） | 绕路逻辑（详情排版 + 选项排版 + 边框 + 居中绘制 4 件事混在一个函数） | 拆分 `_buildDetailsRows`、`_buildOptionRows`、`_drawCenteredBox`；参数合并为 `ChoiceModalSpec` 或 `ModalLayout(cols, rows)` | P1 |
| 7 | lib/src/tui/diff.dart:15-79 `lineDiff` | 函数长度 | 65 行；嵌套 ≤2 | 绕路逻辑（前缀裁剪、后缀裁剪、LCS DP、回溯、输出拼接混写） | 提取 `_lcsTable(midA, midB)`、`_backtrack(...)`，主函数 ≤40 行 | P1 |
| 8 | lib/src/tui/diff.dart:110-165 `renderDiffLines` | 函数长度、参数数、布尔开关、死分支 | 56 行；7 个参数（oldText/newText/width/theme/maxChanges/expand/newFile 两个 bool 开关）；第 157 行同分支三元（见 #1-11） | 布尔开关（expand + newFile）+ 死分支 | 引入 `DiffRenderOptions` 值对象收敛 maxChanges/expand/newFile；删除同分支三元；`lines.indexOf(l)` 改为带下标遍历（当前 O(n²) 且依赖对象身份） | P1 |
| 9 | lib/src/tui/modal.dart:150-198 `drawSessionPicker` 与 201-253 `drawModelPicker` | 函数长度、参数数、重复实现 | 各 49 / 53 行；参数 7 / 8 个；两函数窗口计算、标题、选中高亮、页脚（`picker.footer`）、底部帮助、逐行绘制约 70% 结构完全相同，仅行内容与 i18n key 不同 | 重复实现 + 参数过多 | 抽取通用 `_drawPickerList(screen, cols, rows, count, selected, top, rowBuilder, titleKey, helpKey)`，两处各留 10 行适配层 | P1 |
| 10 | lib/src/tui/thinking_overlay.dart:41-104 `drawThinkingOverlay` | 函数长度、参数数、绕路逻辑 | 64 行；5 个参数（top/height/cols/overlay/theme）；height==1..5 五段 if/else 级联 + else 第六段硬编码各高度行布局 | 绕路逻辑（按高度硬编码分支）+ 参数过多 | 行组装改为数据驱动：按 height 从候选段 `[border?, track, detail?, json?, border?, help]` 取前后行；参数收敛 | P1 |
| 11 | lib/src/tui/sidebar.dart:14-68 `buildTodoSidebarLines` | 函数长度 | 55 行；嵌套 ≤2；参数 4 | 绕路逻辑（截断预留行计算的隐式状态 `reserveForMore/shownItems/hiddenItems`） | 拆出 `_layoutTodoItem`，用一个循环状态对象；主函数 ≤40 行 | P2 |
| 12 | lib/src/tui/splash.dart:71-117 `_frameString` | 函数长度、参数数、重复实现 | 47 行；7 个参数（cols/rows/logoCols/logo/fade/progress/color）；版本号与进度条各自维护 plain/colored 两套字符串并各算一次居中偏移 | 参数过多 + 重复实现 | 参数收敛进 `_SplashLayout`；只构建一次内容再按 color 做样式包装，共用居中 helper | P2 |
| 13 | lib/src/tui/splash.dart:119-161 `_logoLine`；171-202 `_renderLogo` | 参数数、函数长度、嵌套深度 | `_logoLine` 43 行、5 参数；`_renderLogo` 32 行、嵌套 4（for py → for px → for sy → for sx），内层闭式采样 | 重复实现（彩色/无色两条平行分支）+ 嵌套过深 | 无色分支改为把 `_Pixel` 映射为字符的独立小函数；采样循环提取 `_samplePixel` | P2 |
| 14 | lib/src/tui/stats.dart:11-46 `formatSessionStats` | 参数数 | 7 个参数（state/caps/contextTokens/provider/createdAt/toolCalls/now） | 参数过多 | 收敛为 `StatsSnapshot` 记录或 `SessionState` 派生方法；参数 ≤4 | P2 |
| 15 | lib/src/tui/modal.dart:286-316 `drawUpdateProgressModal` | 参数数 | 9 个参数（screen/cols/rows/title/received/total/installing/error/theme） | 参数过多 | 收敛为 `UpdateProgressSpec` 值对象 | P2 |
| 16 | lib/src/tui/orchestrator_panel.dart:215-256 `describeAgentActivity` | 函数长度、嵌套深度 | 42 行；嵌套 3（for → switch → 内部表达式） | 绕路逻辑（按最新事件反向扫描） | 可保留；用事件类型→描述映射表简化 switch；≤50 行可接受 | P2 |
| 17 | lib/src/tui/orchestrator_panel.dart:29-39、64-77 | 重复实现 + 边界 | 10 个硬编码 256 色常量 + 本地 `fg/bold/italic/bg/pill` 闭包，与 screen.dart `Theme.fg/bold/bg`/`Ansi` 重复；绕过语义色令牌 | 重复实现（样式层重复造 Theme）+ 硬编码色值 | 使用 `Theme` 语义令牌（新增 card/pill 色令牌或用 `theme.fg(theme.surface,…)`），删除本地颜色闭包 | P2 |
| 18 | lib/src/tui/modal.dart:181、235；thinking_overlay.dart:63-65 | 重复实现 | 选中行高亮 `\x1b[48;5;${theme.accent}m\x1b[30m$text\x1b[0m` 内联手写 3 处，modal.dart:38 已有 `_bgChip` 却未被这两处复用 | 重复实现（选中高亮样式散落） | 把 `_bgChip` 提升到 screen.dart 的 `Theme.highlight(String)` 并统一调用 | P2 |
| 19 | lib/src/tui/screen.dart:66 `Theme.strike` | 命名背离 | 实现为 `Ansi.dim`（SGR 2 变暗），而非删除线 SGR 9（`\x1b[9m`） | 命名背离 | 改实现为 `\x1b[9m` 或改名 `muted`/`dim`；markdown 的 `~~删除线~~` 依赖此方法 | P2 |
| 20 | lib/src/tui/keybindings.dart:68-104 `matchesSpec` | 隐式状态（alt 匹配不对称） | 37 行；第 93 行检查 `alt && !event.alt`，仅 enter 分支（95-97）检查 `!alt && event.alt`；char 分支（98-99）未拒绝 `event.alt=true`，导致 `alt+a` 同时命中 `a` 配置；且 `event.text.toLowerCase() != key` 使 shift+字母不可表达 | 隐式状态 + 逻辑不对称 | 统一规则：`if (event.alt != alt) return false`（enter 已在 `_keyTypeOf`/KEY 区分处特判）并补测试 | P2 |
| 21 | lib/src/tui/splash.dart:90-106 `_frameString` 版本号/进度条 | 重复实现 | 同一布局两套字符串（plain 与 colored 各手写一遍 ANSI），居中偏移基于 `versionPlain.length`（按 length 而非显示宽度） | 重复实现 | 抽 `_center(text, plainLen, cols)` + 统一样式包装；用 `displayWidth` 代替 `.length`（宽度库已在 tui 内） | P2 |

阈值核查结论：17 个文件有效行均 ≤400（最大 modal.dart 321）；导入数均 ≤30（最多 modal.dart 7 条）；单文件导出符号均 ≤15（最多 modal.dart 11 个公共符号：ChoiceModalSpec/drawChoiceModal/pickerWindowTop/drawSessionPicker/drawModelPicker/InfoModalState/progressBar/formatBytes/drawUpdateProgressModal/wrapInfoLines/drawInfoModal）。

## 3. 循环依赖与边界违规

| # | 依赖链 / 违规导入 | 说明 | 修复方案 |
| --- | --- | --- | --- |
| 1 | 无循环依赖 | 证据：`grep -rn "tui/" lib/src --include=*.dart -g '!lib/src/tui/**'` → 空；`lib/src` 内无文件 import `package:one_t_code/one_t_code.dart` 桶文件（`grep -rn "one_t_code" lib/src` → 空）；tui 内部 DAG：app → {diff? 无, modal, orchestrator_panel, screen, sidebar, stats, terminal, thinking_overlay, image_protocol, input_editor, keybindings, keys, transcript}；orchestrator_panel → transcript → {diff, markdown, screen, width}；image_protocol → sixel；splash → terminal → {screen, win_console}，无回边 | 无需修复 |
| 2 | lib/src/tui/modal.dart:4-5 导入 `../providers/model_listing.dart`、`../sessions/store.dart` | 视图层直接依赖 provider 与 sessions 数据模型（单向，无环）。仅用到 `ModelInfo`、`SessionMeta` 两个 DTO，耦合面可控 | 可选：将 `ModelInfo`/`SessionMeta` 视为 DTO 保留；若严格分层，把两个绘制函数的入参改为最小记录类型 `({String id, String label})` / `({String sessionId, DateTime updatedAt, String title})` |
| 3 | lib/src/tui/keybindings.dart:4 导入 `../context/context.dart show userDataHome, projectDataHome` | 仅为拼接配置目录路径而依赖 context 层（路径工具），语义上属于配置/路径模块 | 把两个路径 helper 移到 `core`/`config` 下的独立路径模块，keybindings 仅依赖该模块 |
| 4 | lib/src/tui/orchestrator_panel.dart:29-39、64-77 | 绕过 `Theme` 语义令牌，硬编码 256 色号与自有 ANSI 闭包（与 screen.dart 样式层重复），且以 `t.contains('等待权限'/'已完成'...)` 依赖中文文案做状态着色（文案与逻辑耦合，i18n 变更即失效） | 用 `OrchestratorAgentStatus` 字段直接决定颜色而非对中文子串匹配；样式统一走 `Theme` |
| 5 | lib/one_t_code.dart:56-74 导出全部 tui 内部文件 | 公共 API 面过宽：`width.dart`、`screen.dart`、`win_console.dart`、`keys.dart`、`diff.dart`、`sixel.dart` 等渲染/终端底层原语全部成为包公开导出（24 个测试文件均通过桶文件访问它们）。非违规但不必要地扩大 API 契约，改动即破坏兼容 | 若需收敛公共 API，将测试改为直接 import `src/tui/...`（同包测试可行），桶文件只保留 app/TuiApp 等真正对外入口 |
| 6 | lib/src/tui/terminal.dart:91 `input()` 与 app.dart:212 兜底 | app 仅在未注入 `inputStream` 时调用 `terminal.input()`，bin/1t.dart 实际总是注入 `SharedInput.stream`；`SharedInput`（terminal.dart:10-31）承担跨 TUI 重建共享 stdin 的职责，而 `Terminal.input()` 是未被生产路径使用的旧入口（仅兜底） | 可保留为测试/嵌入方兜底；或让 `Terminal.input()` 直接返回 `SharedInput` 包装以统一单订阅约束 |

## 4. 未核查项

- 运行期行为与真实终端兼容性（Windows VT / Kitty / Sixel 真实渲染）未实测，仅静态核查。
- `lib/src/tui/app.dart`（2224 行）与 `lib/src/tui/transcript.dart`（797 行）不在本分片范围，仅读取其调用点确认引用关系；两者的函数复杂度、死代码由 audit-tui-b 负责。
- 未运行 `dart analyze` / 测试套件；所有结论基于 grep 与逐文件阅读。
- `tool/**` 仅检查了 import 方式（经桶文件），未逐符号检查是否引用本分片符号（grep 全符号计数已覆盖 tool/）。

## 5. 分片结论

- P0：0 项；P1：10 项；P2：24 项（死代码 13 项 + 复杂/模式 11 项；第 2 节共 21 行，其中 10 项 P1、11 项 P2）
- 关键位置：
  - 巨型函数：`buildOrchestratorPanel`（orchestrator_panel.dart:44-212，169 行/8 参数）、`KeyParser.feed`（keys.dart:55-197，143 行/嵌套 5）、`renderMarkdown`（markdown.dart:8-138，131 行/嵌套 4）、`decodePng`（sixel.dart:31-144，114 行）、`drawChoiceModal`（modal.dart:44-138，95 行/5 参数）、`encodeSixel`（sixel.dart:147-218，72 行/嵌套 4）
  - 重复实现：`drawSessionPicker` 与 `drawModelPicker` 近乎重复（modal.dart:150-253）；选中高亮内联 3 处（modal.dart:181、235；thinking_overlay.dart:63）；orchestrator_panel 自造 Theme 颜色闭包（:64-77）
  - 明确死代码：`InputEditor.undoDepth`（input_editor.dart:16）、`Ansi.inverse`（screen.dart:9）、`Theme.warn`（screen.dart:62）、`Screen.renderFull`（screen.dart:98）、`Terminal.colorSupported`（terminal.dart:40）、`RgbaImage.pixelAt`（sixel.dart:12）、`encodeSixel` 未用参数 `maxColors`（sixel.dart:147）
  - 死分支/冗余：`detectImageProtocol` 不可达 kitty 分支（image_protocol.dart:20）、splash 空 if 块（splash.dart:156-158）、diff 同分支三元（diff.dart:157）、modal 空三元（modal.dart:106）
  - 命名背离：`Theme.strike` 实为 dim（screen.dart:66）
  - 循环依赖：无
