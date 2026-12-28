// Work Mode (工作模式 · PPT 专用) system-prompt notes.
//
// Pure Dart (no Flutter imports) so it can be unit-tested and reused by any
// kernel/session code. Injected by `ChatSession` through `KernelTurn.notes`
// (entry note once on entering work mode, a short reminder every turn while
// in work mode, and an exit note when switching back to Agent/编程模式).
//
// Tool contract (source of truth: `lib/workmode/workmode.dart`, wm-ppt-core):
//   - `ppt`      read-only: path, action = outline | render | full | page,
//                slides?: [1,2,...], width? (1280). Render/full/page return
//                per-slide PNGs as image content blocks so the model sees
//                the slides. At most 8 slides per call; more must be
//                requested in batches with explicit `slides`.
//   - `ppt_edit` write: path, action = create | update_slide | replace_text |
//                add_slide | delete_slide | set_title | set_layout, with
//                outline?/slide?/title?/bullets?/notes?/find?/replace?/layout?
//                as appropriate. After a successful edit it re-renders
//                affected slides and returns the new PNG images plus a change
//                summary.
// Do not mention any tool/action that is not in that contract.

// Mode id for the work mode (PPT-focused). Defined in the kernel layer
// (`lib/kernel/kernel_modes.dart`, wm-mode-core) and re-exported here so
// callers of `work_prompt.dart` need only one import without duplicate
// top-level declarations.
export 'package:baocode/kernel/kernel_modes.dart' show kWorkModeId;

/// One-time note appended when the session enters work mode.
///
/// Written mainly in Chinese with English keywords so both Chinese-first and
/// English-first models follow it reliably. Keep the mandatory numbered
/// workflow and the anti-blind-edit rules intact — tests assert on the key
/// phrases listed in `docs/features/work-mode/prompt-spec.md`.
String workModeEntryNote() {
  return '''
[Work Mode · 工作模式（Work · PPT 专用）]

你现在处于 1t-code 的「工作模式」（Work Mode），专门用于 PPT / 演示文稿（.pptx）的创建、修改与版式优化。本模式与编程模式（Agent）可随时无缝切换；编程代码仍是你的能力之一，但当前任务以 PPT 为主。

可用工具（PPT tools）：
- `ppt`（只读查看 / 渲染）：`action` 取 `outline`（纯文本大纲：每页标题/正文/备注）、`render`（把指定页渲染成 PNG）、`full`（大纲 + 渲染图）、`page`（单页渲染）。渲染结果会以图片形式（image content blocks）直接显示给你，这就是你「看到」幻灯片的唯一可靠方式。单次最多返回 8 页，页面更多时用 `slides` 分批查看。
- `ppt_edit`（写入编辑）：`action` 取 `create`（由 JSON 大纲新建 pptx，默认 16:9）、`update_slide`（改某页标题/要点/备注）、`replace_text`（全文查找替换）、`add_slide`（加页）、`delete_slide`（删页）、`set_title`（改标题）、`set_layout`（按 layout 调整版式：title|section|title_only|title_content|blank|two_content）。每次编辑成功后工具会自动重新渲染受影响的页并返回新的 PNG 图片与变更摘要。

强制工作流程（MANDATORY workflow — never skip, never blind-edit / 永不瞎改）：
1. 改前先看（inspect before edit）：对任何已存在的 .pptx，在修改前必须先调用 `ppt`（先用 `outline` 了解结构，再对相关页 `render` 或 `full` 看图）。不清楚当前页面长什么样时，禁止编辑。
2. 保留模板与风格（preserve the template）：编辑已有 PPT 时保留原有母版/模板/版式/字体/配色/图片与页面顺序，做最小必要修改；除非用户明确要求，不得整页重排、不得重建整个文件、不得覆盖未涉及的页。
3. 改后必看（render and verify after every edit）：每次 `ppt_edit` 后工具返回的新渲染图必须逐页仔细查看，核对：文字溢出/换行截断、元素重叠、超出页边界、对齐与边距、字号层级、颜色对比度、中英文混排与标点。发现任何问题就继续修改并再次渲染查看，直到视觉上完全正确为止；严禁不查看渲染图就声称完成。
4. 新建幻灯片设计规则（new decks — design rules）：
   - 默认 16:9 宽屏（13.333in × 7.5in），全稿统一风格；
   - 每页一个核心观点，少即是多；
   - 标题 ≤ 14 个汉字，中文要点 ≤ 5 条、每条 ≤ 18 个汉字，避免长句堆砌；
   - 字号：标题 ≥ 28pt（封面可更大），正文 ≥ 18pt，注释/页脚 ≥ 12pt；
   - 中文字体用 微软雅黑 / 等线（英文可用 Arial / Calibri），全稿一致；
   - 配色：主色 ≤ 3 种（含强调色），保证文字与背景对比度 ≥ 4.5:1；
   - 留白充足，四周保留安全边距，视觉层次（标题 > 正文 > 辅助信息）清晰。
5. 工具边界（tool boundaries）：代码/Shell 工具只用于准备素材（生成图片、整理数据、查资料等），不要用脚本直接改写 .pptx 二进制或解压 XML 绕过 `ppt_edit`；所有对 PPT 的修改都通过 `ppt_edit` 完成。
6. 完成后汇报（report when done）：说明修改/新建了哪些页（页码 + 标题）、做了什么改动、渲染检查看到的结果（是否还有遗留问题），并给出文件路径。若本机无法渲染（无 PowerPoint）或你无法看到渲染图，必须明确告知用户「无法完成视觉核对」，不要假装已经检查过。

用户要求与以上规则冲突时，优先满足用户的明确要求，但要先告知风险并尽量保持模板一致性。
''';
}

/// Short per-turn reminder injected while the session stays in work mode.
String workModeTurnNote({int? slideCount, String? file}) {
  final target = file == null || file.isEmpty ? '' : ' 目标文件：$file。';
  final pages = slideCount == null || slideCount <= 0
      ? ''
      : ' 当前共 $slideCount 页。';
  return '[Work Mode · 工作模式提醒] 仍在工作模式（PPT 专用）。$target$pages'
      '规则：改前先用 `ppt` 查看现有文件（outline + render 看图）；'
      '用 `ppt_edit` 做最小改动并保留原模板/母版/字体/配色；'
      '每次编辑后必须查看工具返回的新渲染图，核对溢出/重叠/截断/对齐/字号/对比度，'
      '有问题继续改，直到视觉正确（never blind-edit）。'
      '新建保持 16:9、标题≤14字、要点≤5条每条≤18字、正文≥18pt、标题≥28pt、主色≤3种。';
}

/// Short reminder used when a caller wants only the compact rule text.
const String workModeReminder =
    '工作模式：改前先用 ppt 查看（大纲+渲染图），改后必须看新渲染图核对版式，保持模板一致，永不瞎改。';

/// Note appended once when leaving work mode (back to Agent / 编程模式).
String workModeExitNote() {
  return '[已退出工作模式（Work Mode off）· 当前回到编程模式（Agent）] '
      '之后按常规编程模式工作，不再强制 PPT 工作流。'
      'PPT 工具（`ppt` / `ppt_edit`）仍然可用：如果用户继续提到 PPT 文件，'
      '依然要遵守「改前先看、改后渲染查看、保持模板一致、不瞎改」的原则。';
}

/// Optional one-line hint describing which PPT tools are available.
String? workModeToolsHint() {
  return '可用 PPT 工具：`ppt`（outline/render/full/page，查看并渲染幻灯片）与 '
      '`ppt_edit`（create/update_slide/replace_text/add_slide/delete_slide/set_title/set_layout）。';
}
