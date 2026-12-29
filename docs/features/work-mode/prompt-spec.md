# 工作模式提示词规格（Work Mode Prompt Spec）

实现：`lib/chat/work_prompt.dart`（纯 Dart，无 Flutter 依赖）。由 `ChatSession` 通过 `KernelTurn.notes` 注入：进入工作模式一次 entry note、停留期间每轮 turn note、退出一次 exit note（与 Orchestrator 的 coordinator reminder / exit note 同一通道，四个内核都消费 `turn.notes`）。

> 2026 工作台侧边栏改造：工作模式的定位从「PPT 专用模式」变为侧边栏 **PPT 工作台**——侧边栏显示用户当前打开的 PPT（可编辑标题/要点/备注 + 实时渲染预览），模型每次 `ppt_edit` 都会实时反映在侧边栏里，像在用户面前直接打字修改。`ppt` / `ppt_edit` 的 `path` 参数改为可选，省略时默认作用于侧边栏当前打开的 PPT（`PptWorkBus.instance.activePath`，实现见 `docs/features/work-mode/impl-ppt-live.md`）。

## 1. 导出 API（保持不变）

| 符号 | 用途 |
|---|---|
| `kWorkModeId = 'work'` | 工作模式 id（与内核层 `kWorkModeId` 值一致；re-export 自 `lib/kernel/kernel_modes.dart`） |
| `workModeEntryNote()` | 进入工作模式时的一次性完整说明（PPT 工作台上下文、工具、7 步强制流程、设计规则、汇报要求） |
| `workModeTurnNote({slideCount, file})` | 每轮精简提醒，可带当前页数与侧边栏当前 PPT 文件 |
| `workModeReminder` | 单行极简提醒常量 |
| `workModeExitNote()` | 退出工作模式（回到编程模式 / Agent）的提示（提示 path 需显式传入） |
| `workModeToolsHint()` | 可选的一行工具清单（注明 path 可省略） |

## 2. 提示词全文

正文见 `lib/chat/work_prompt.dart` 的 `workModeEntryNote()`，结构为：

1. 身份声明：「工作模式（Work · PPT 工作台）」。说明侧边栏就是 PPT 工作台：用户能看到可编辑内容与实时预览，模型的每次修改会像打字一样实时可见 → 要像坐在用户身边改稿一样，小步、逐页、每改一步看渲染图。
2. 工具契约：`path` 可选（省略时默认作用于侧边栏当前打开的 PPT）——
   - `ppt`（只读）：outline/render/full/page，渲染结果以 image content blocks 返回，单次 ≤ 8 页需分批；
   - `ppt_edit`（写入）：create/update_slide/replace_text/add_slide/delete_slide/set_title/set_layout，编辑后自动重渲染受影响页并返回新 PNG，同时侧边栏实时同步；
   - 侧边栏未打开 PPT 且未传 `path` 时工具报错 → 让用户先打开/新建，或显式传路径（不猜路径）。
3. 强制工作流程（MANDATORY workflow）：
   - 改前先看：任何已有 PPT 修改前必须 `ppt` outline + render。
   - 小步逐页修改：一次只改一页/一个字段，优先 `update_slide` / `replace_text` / `set_title` / `set_layout`；不整篇重写、不用 `create` 重建已有文件、不一次性重排所有页（除非用户明确要求）。保留模板/母版/版式/字体/配色/图片/页序。
   - 改后必看：每次 `ppt_edit` 后看新渲染图，核对溢出/截断/重叠/越界/对齐/字号/对比度/中英混排；有问题立即继续改并复看，永不盲改。
   - 实时可见：侧边栏会显示「模型正在编辑第 N 页…」；每改一页就核对这一页，不把明显版式错误停留在用户眼前。
   - 新建设计规则：16:9；每页一个核心观点；标题 ≤ 14 字；要点 ≤ 5 条每条 ≤ 18 字；标题 ≥ 28pt、正文 ≥ 18pt、页脚 ≥ 12pt；中文字体微软雅黑/等线；主色 ≤ 3 种；对比度 ≥ 4.5:1；留白与安全边距。
   - 工具边界：Shell/代码只做素材准备，不得用脚本改 pptx 二进制绕过 `ppt_edit`（否则侧边栏与用户看不到实时修改）。
   - 完成汇报：改了哪些页、改动内容、渲染检查结论；无法渲染时必须如实说明。
4. 冲突处理：用户明确要求优先于默认规则，但需先告知风险。

### zh / en 对照要点

| 概念 | 中文（正文主语言） | English keywords（嵌入供英文模型对齐） |
|---|---|---|
| 模式名 | 工作模式（PPT 工作台），侧边栏实时显示当前 PPT | Work Mode / PPT workbench |
| 默认目标 | `path` 可选，默认侧边栏当前打开的 PPT | path optional, defaults to the open sidebar deck |
| 改前先看 | 任何修改前先用 `ppt` 查看大纲并渲染看图 | inspect before edit / outline + render |
| 小步逐页改 | 一次改一页/一个字段，不整篇重写重建 | small, slide-by-slide edits |
| 保留模板 | 保留原模板/母版/字体/配色 | preserve the template / minimal targeted edit |
| 改后必看 | 每次 `ppt_edit` 后查看新渲染图并核对版式 | render and verify after every edit / never blind-edit |
| 实时可见 | 每次修改用户实时看到，改一步看一步 | live editing |
| 工具边界 | 脚本只做素材，不直接改 pptx | tool boundaries / do not bypass `ppt_edit` |
| 汇报 | 改了哪些页 + 渲染检查结论 | report when done |

## 3. 设计理由

- 中文为主 + 英文关键词：目标用户中文界面，同时主流模型（Claude/GPT/开源模型）对英文关键词的指令遵循更稳定。
- 「实时可见」写进 entry note 与 turn note：侧边栏像真人打字一样展示模型编辑，模型必须改一步看一步，避免把错误的中间状态留在用户眼前。
- 「小步逐页」限制：防止模型用 `create` 重建或缺省 `path` 时覆盖用户正在编辑的侧边栏 PPT。
- 短提醒每轮重复「默认侧边栏 PPT / 改前先看 / 改后渲染看 / 保持模板」：长对话中模型会遗忘早期 system note，逐轮 reminder 维持约束。
- 三层生命周期（entry / turn / exit）与 Orchestrator 一致，避免 note 常驻刷屏（只进模型上下文，不作为用户可见消息）。
- 提示词只描述真实存在的工具与 action，不承诺不存在的参数（来源：`lib/workmode/ppt/ppt_tools.dart`，以该文件为准）。

## 4. 覆盖的 PPT 最佳实践

- 视觉层次：标题 ≥ 28pt > 正文 ≥ 18pt > 页脚 ≥ 12pt，每页单一核心观点。
- 排版：标题/要点字数上限、留白与安全边距、16:9 宽屏。
- 一致性：全稿统一模板/字体/配色，编辑已有文件时保留原风格。
- 可访问性：文字与背景对比度 ≥ 4.5:1，主色 ≤ 3 种，字号下限保证投影可读。

## 5. 反「瞎改」规则清单

1. 修改已有 pptx 前未 `ppt` outline/render → 禁止编辑。
2. 未保留母版/模板/字体/配色 / 整页重排或重建整份文件（除非用户要求）→ 禁止。
3. `ppt_edit` 后未查看返回的渲染图 → 禁止宣称完成。
4. 用 Shell/脚本直接改 pptx 绕过 `ppt_edit` → 禁止。
5. 渲染图存在溢出/重叠/截断/对齐/字号/对比度问题 → 必须继续修改并复看，不能留到「最后统一修」。
6. 侧边栏未打开 PPT 且未传 `path` 工具报错 → 不得猜测路径，应让用户打开/新建或显式传路径。
7. 无法渲染或无视觉能力时 → 必须明确告知用户，不得假装检查过。
8. 未汇报修改页与检查结论 → 不算完成。

## 6. 与工具描述的配合

- 工具侧（`lib/workmode/ppt/ppt_tools.dart`，ss-ppt-live 改造）：`ppt` / `ppt_edit` 的 `path` 当前实现仍为 `required`，改造后变为可选、省略时取 `PptWorkBus.instance.activePath`；`ppt_edit` 执行前广播 activity started、成功后广播 completed + filesChanged，编辑后自动重渲染并返回 PNG + 变更摘要，单次渲染上限 8 页。
- 提示词侧负责流程与设计规则；工具侧负责能力与硬限制（默认目标、活动事件、页数上限、无 PowerPoint 降级提示），二者措辞一致不冲突。
- 提示词文案已按「path 可选（默认侧边栏当前 PPT）」写好，与 ss-ppt-live 落盘后的工具 schema 一致。

## 7. 测试断言（关键短语）

- entry note 包含：`Work Mode`、`工作模式`、`PPT 工作台`、`侧边栏`、`path`、`可选`、`ppt`、`ppt_edit`、`强制工作流程`、`改前先看`、`小步`、`保留`、`渲染`、`改后必看`、`实时`、`never blind-edit`、`永不瞎改`、`16:9`、`28pt`、`18pt`、`微软雅黑`、`汇报`。
- `workModeTurnNote(file: 'a.pptx', slideCount: 5)` 包含 `a.pptx`、`5 页`、`render`、`never blind-edit`、`path`、`侧边栏`，且不含 `强制工作流程`。
- `workModeReminder` 包含 `PPT 工作台`、`永不瞎改`。
- `workModeExitNote()` 包含 `编程模式`、`已退出工作模式`、`ppt_edit` 仍可用、提示显式传入 `path`。
- `kWorkModeId == 'work'`。
- 断言提示词中不出现不存在的工具名（如 `view_image`、`pptx_script`）。
