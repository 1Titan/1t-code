# 工作模式提示词规格（Work Mode Prompt Spec）

实现：`lib/chat/work_prompt.dart`（纯 Dart，无 Flutter 依赖）。由 `ChatSession` 通过 `KernelTurn.notes` 注入：进入工作模式一次 entry note、停留期间每轮 turn note、退出一次 exit note（与 Orchestrator 的 coordinator reminder / exit note 同一通道，四个内核都消费 `turn.notes`）。

## 1. 导出 API

| 符号 | 用途 |
|---|---|
| `kWorkModeId = 'work'` | 工作模式 id（与内核层 `kWorkModeId` 值一致；若 `lib/kernel/kernel_modes.dart` 已定义则由该文件提供，本文件避免重名冲突） |
| `workModeEntryNote()` | 进入工作模式时的一次性完整说明（工具、6 步强制流程、设计规则、汇报要求） |
| `workModeTurnNote({slideCount, file})` | 每轮精简提醒，可带当前页数与目标文件 |
| `workModeReminder` | 单行极简提醒常量 |
| `workModeExitNote()` | 退出工作模式（回到编程模式 / Agent）的提示 |
| `workModeToolsHint()` | 可选的一行工具清单 |

## 2. 提示词全文

正文见 `lib/chat/work_prompt.dart` 的 `workModeEntryNote()`，结构为：

1. 身份声明：「工作模式（Work · PPT 专用）」，可在编程/工作模式间无缝切换。
2. 工具契约：`ppt`（只读 outline/render/full/page，渲染结果以 image content blocks 返回，单次 ≤ 8 页需分批）与 `ppt_edit`（写入 create/update_slide/replace_text/add_slide/delete_slide/set_title/set_layout，编辑后自动重渲染受影响页并返回新 PNG）。
3. 强制工作流程（MANDATORY workflow）：
   - 改前先看：任何已有 .pptx 修改前必须 `ppt` outline + render。
   - 保留模板：保留母版/版式/字体/配色/图片/页序，最小必要修改，不整页重排、不重建整份文件。
   - 改后必看：每次 `ppt_edit` 后看新渲染图，核对溢出/截断/重叠/越界/对齐/字号/对比度/中英混排；有问题继续改，永不盲改。
   - 新建设计规则：16:9；每页一个核心观点；标题 ≤ 14 字；要点 ≤ 5 条每条 ≤ 18 字；标题 ≥ 28pt、正文 ≥ 18pt、页脚 ≥ 12pt；中文字体微软雅黑/等线；主色 ≤ 3 种；对比度 ≥ 4.5:1；留白与安全边距。
   - 工具边界：Shell/代码只做素材准备，不得用脚本改 pptx 二进制绕过 `ppt_edit`。
   - 完成汇报：改了哪些页、改动内容、渲染检查结论；无法渲染时必须如实说明。
4. 冲突处理：用户明确要求优先于默认规则，但需先告知风险。

### zh / en 对照要点

| 概念 | 中文（正文主语言） | English keywords（嵌入供英文模型对齐） |
|---|---|---|
| 模式名 | 工作模式（PPT 专用） | Work Mode / PPT-first |
| 改前先看 | 任何修改前先用 `ppt` 查看大纲并渲染看图 | inspect before edit / outline + render |
| 保留模板 | 保留原模板/母版/字体/配色，不做整页重排 | preserve the template / minimal targeted edit |
| 改后必看 | 每次 `ppt_edit` 后查看新渲染图并核对版式 | render and verify after every edit / never blind-edit |
| 工具边界 | 脚本只做素材，不直接改 pptx | tool boundaries / do not bypass `ppt_edit` |
| 汇报 | 改了哪些页 + 渲染检查结论 | report when done |

## 3. 设计理由

- 中文为主 + 英文关键词：目标用户中文界面，同时主流模型（Claude/GPT/开源模型）对英文关键词的指令遵循更稳定。
- 短提醒每轮重复「改前先看/改后渲染看/保持模板」：长对话中模型会遗忘早期 system note，逐轮 reminder 维持约束。
- 三层生命周期（entry / turn / exit）与 Orchestrator 一致，避免 note 常驻刷屏（只进模型上下文，不作为用户可见消息）。
- 提示词只描述真实存在的工具与 action，不承诺不存在的参数（来源：`lib/workmode/workmode.dart` 工具定义；以该文件为准）。

## 4. 覆盖的 PPT 最佳实践

- 视觉层次：标题 ≥ 28pt > 正文 ≥ 18pt > 页脚 ≥ 12pt，每页单一核心观点。
- 排版：标题/要点字数上限、留白与安全边距、16:9 宽屏。
- 一致性：全稿统一模板/字体/配色，编辑已有文件时保留原风格。
- 可访问性：文字与背景对比度 ≥ 4.5:1，主色 ≤ 3 种，字号下限保证投影可读。

## 5. 反「瞎改」规则清单

1. 修改已有 pptx 前未 `ppt` outline/render → 禁止编辑。
2. 未保留母版/模板/字体/配色 / 整页重排（除非用户要求）→ 禁止。
3. `ppt_edit` 后未查看返回的渲染图 → 禁止宣称完成。
4. 用 Shell/脚本直接改 pptx 绕过 `ppt_edit` → 禁止。
5. 渲染图存在溢出/重叠/截断/对齐/字号/对比度问题 → 必须继续修改并复看。
6. 无法渲染或无视觉能力时 → 必须明确告知用户，不得假装检查过。
7. 未汇报修改页与检查结论 → 不算完成。

## 6. 与工具描述的配合

- 工具侧（`lib/workmode/workmode.dart`）：`ppt` 描述强调「编辑前后都要 render 查看」；`ppt_edit` 编辑后自动重渲染并返回 PNG + 变更摘要，单次渲染上限 8 页。
- 提示词侧负责流程与设计规则；工具侧负责能力与硬限制（页数上限、无 PowerPoint 降级提示），二者措辞一致不冲突。

## 7. 测试断言（关键短语）

- entry note 包含：`Work Mode`、`工作模式`、`ppt`、`ppt_edit`、`改前先看`、`保留`、`渲染`、`改后必看`、`16:9`、`28pt`、`18pt`、`微软雅黑`、`永不瞎改`、`汇报`。
- `workModeTurnNote(file: 'a.pptx', slideCount: 5)` 包含 `a.pptx`、`5 页`、`never blind-edit`。
- `workModeExitNote()` 包含 `编程模式`、`ppt_edit` 仍可用。
- `kWorkModeId == 'work'`。
- 断言提示词中不出现不存在的工具名（如 `view_image`、`pptx_script`）。
