# 工作模式（Work Mode · PPT）与 GitHub 远程更新

本目录记录 1t-code 的一次功能增量：面向 PPT / 演示文稿场景的「工作模式」，让模型通过
`ppt` / `ppt_edit` 工具「看到」幻灯片渲染图并安全编辑；同时把桌面端自动更新切到
GitHub Releases + Ed25519 签名发布。

## 功能总览

- **工作模式是什么**：内核模式选项之一（id `work`，中文显示「工作模式」，en `Work`），
  专门优化 PPT 的创建、修改与版式检查；提示词、工具与流程约束围绕 PPT 设计，但不限制
  用户继续做代码 / Shell 等普通任务。
- **与编程模式（Agent）无缝切换**：
  - 模式选择器（composer 模式胶囊）列出 `Agent / 工作模式 / Ask / Plan`（主 dock 另有
    Orchestrator）；工作模式统一插在 `agent` 之后。
  - `Shift+Tab` 顺序：主 dock `Agent → Work → Ask → Plan → Orchestrator → Agent`；
    编辑器内嵌 composer `Agent → Work → Ask → Plan → Agent`（Orchestrator 下先退回 Agent）。
  - 切换不丢会话与已发送轮次；选择会持久化（会话设置 `mode: work`，并作为新会话默认）；
    进入 Orchestrator 时自动退出工作模式、回到 `agent`。
  - 启动/切换时通过 `KernelTurn.notes` 注入提示词：进入一次性完整说明 → 停留期间每轮精简
    提醒 → 退出后一次「已回到编程模式」说明；OneT 内核另经 `extraSystemPrompt` 注入。
- **仅工作模式注入的提示词规则**（`lib/chat/work_prompt.dart`）：
  1. 改前先看：修改任何已有 `.pptx` 前必须先 `ppt` 看大纲（outline）并渲染（render）。
  2. 保留模板：保留母版/版式/字体/配色/图片/页序，最小必要改动，不整页重排、不重建文件。
  3. 改后必看：每次 `ppt_edit` 后查看新渲染图，核对溢出/重叠/截断/对齐/字号/对比度，有
     问题继续改到视觉正确；未看图不得声称完成（永不瞎改 / never blind-edit）。
  4. 新建设计规则：16:9；标题 ≤14 字，要点 ≤5 条每条 ≤18 字；标题 ≥28pt、正文 ≥18pt；
     主色 ≤3 种；对比度 ≥4.5:1。
  5. 工具边界：脚本只准备素材，不得绕过 `ppt_edit` 直接改 pptx；无法渲染时如实告知。
- 工作模式之外不注入这些规则；退出后 `ppt` / `ppt_edit` 工具仍可用，仅不再强制流程。

## PPT 工具（`lib/workmode/`）

- `ppt`（只读）：`{path, action: outline|render|full|page, slides?: [int], width?: 256..2560}`。
  `outline` 仅返回文本大纲（标题/要点/备注/页尺寸，纯 Dart 解析 zip+XML，无需 PowerPoint）；
  `render/full/page` 将幻灯片导出 PNG 并作为图片返回给模型；`page` 默认第 1 页且只允许单页。
- `ppt_edit`（写入）：`{path, action: create|update_slide|replace_text|add_slide|delete_slide|set_title|set_layout, outline?, slide?, title?, subtitle?, bullets?, notes?, find?, replace?, afterSlide?, layout?, width?}`。
  `create` 按 JSON 大纲新建 16:9 演示文稿（可带 theme），编辑类动作完成后自动重渲染受影响页
  并附 PNG 与变更摘要；`replace_text` 无匹配时报错且不改文件。
- **单次渲染上限**：每次调用最多返回 8 页 PNG；`slides` 超过 8 页报错提示分批，省略时只渲染
  前 8 页并注明总页数。
- **PowerPoint COM 要求**：渲染/创建/编辑由 `assets/workmode/*.ps1`（`ppt_build.ps1`、
  `ppt_render.ps1`、`ppt_edit.ps1`）驱动本机 Microsoft PowerPoint（Windows），启动后最小化、
  只关闭自己打开的演示文稿、清理自启的 POWERPNT 进程。无 PowerPoint 或非 Windows 时：
  `outline` 仍可用，`render` 返回「PowerPoint 不可用/未安装」错误并降级为大纲文本。
- 渲染 PNG 缓存于系统临时目录 `<TEMP>/1t-code-ppt/<hash>/`。

## 模型如何「看到」PPT

1. `ppt`/`ppt_edit` 工具结果除文本外携带 `ImageAttachment(image/png, base64)`。
2. one_t_engine：`ToolResult.images` 写入 `tool_result` 事件；状态 reducer 在 `tool` 消息后
   紧接追加一条 `user` `ImageBlock` 消息，下一轮请求自然带上（并随 JSONL 持久化/重放）。
3. 三家 provider 无需改动：Anthropic 合并为同一 user 的 `tool_result → image`；OpenAI Chat
   为 `role:tool` 后跟 `role:user` `image_url`；Responses 为 `function_call_output` 后跟
   `input_image`。
4. Claude Code 内核：同一工具以 SDK MCP 工具注册，图片经 `claudeSdkImage(base64, 'image/png')`
   作为 image content block 返回（`alwaysLoad: true`）。

## 支持内核与能力边界

| 内核 | 模式选项 | PPT 工具 | 提示词 |
|---|---|---|---|
| OneT 引擎 | Agent / Work（独立模式轴，权限不变） | `oneTEngineWorkTools` 注册 `ppt` / `ppt_edit` | `extraSystemPrompt` + `turn.notes` |
| Claude Code | agent → ask → plan → work | `claudeSdkWorkTools` 注册为 SDK MCP 工具 | `turn.notes` |
| Codex | agent → ask → work | 无（内核无内建工具表） | `turn.notes` |
| 插件内核 | 宿主追加 work（不发 `select work` 给插件） | 由插件自身声明 | `turn.notes` |

不支持原生 `work` 的旧内核/插件由聊天层以本地 overlay 呈现 `work`（底层保持 `agent`）。

## GitHub 远程更新

- **默认源**：`https://github.com/1Titan/1t-code/releases/latest/download/update-manifest.json`
  （`lib/update/update_manifest.dart`）。URL 策略 `UpdateUrlPolicy.domain = 'github.com'`，
  只校验清单初始链接；302 跳到 `release-assets.githubusercontent.com` 的资产由
  size + SHA-256 + Ed25519 签名保证。
- **签名**：Ed25519，公钥常量 `updatePublicKey` 位于 `lib/update/update_signature.dart`
  （`7zxpfmFFnWkXyLMYPtlQYMgEsvxq9CT3Yr1DVt700Ek=`）；私钥为本机
  `~/.1t-code/signing.key`（Windows `%USERPROFILE%\.1t-code\signing.key`），**永不入库**。
  `tool/release_manifest.dart` 读取顺序：`ONE_T_SIGNING_KEY`（路径或 base64 seed）→
  `BAOCODE_UPDATE_SIGNING_KEY` → 默认 `~/.1t-code/signing.key`，签名前校验公钥一致。
- **发布流程**：`tool/bump_version.dart` 同步 `pubspec.yaml` 与 `lib/update/version.dart` →
  打好并推送 tag `v<marketing>` → `.github/workflows/release.yml` 在 `windows-latest` 校验
  版本、构建 `1t-code-<ver>-setup.exe`、用 secret `ONE_T_SIGNING_KEY` 生成
  `update-manifest.json` 并 `gh release create/upload`（先传安装包，最后传清单）；
  `workflow_dispatch` 仅构建上传 artifact。仓库需公开才能匿名访问。
- **覆盖源**：环境变量 `ONE_T_UPDATE_URL`（兼容 `BAOCODE_UPDATE_URL`）可改清单地址，其
  origin 自动加入放行列表，便于本地 `http://127.0.0.1` 演练；debug 构建仅设置后才启用更新。
- 细节见 `docs/auto-update.md`。

## 文件地图

- `lib/workmode/`：`workmode.dart` 入口，`ppt/ppt_service.dart`（大纲/渲染/创建/编辑）、`ppt/ppt_tools.dart`（工具定义与核心逻辑）、`ppt/ppt_models.dart`、`ppt/ppt_zip.dart`
- `assets/workmode/`：`ppt_build.ps1`、`ppt_render.ps1`、`ppt_edit.ps1`
- `lib/chat/work_prompt.dart`（提示词 entry/turn/exit note）、`lib/chat/work_mode.dart`（模式选项归一化与本地 overlay）
- `lib/kernel/kernel_modes.dart`（`kWorkModeId` / `kWorkModeOption` 单一来源与各内核模式接入）
- `lib/update/`（清单、URL 策略、签名、控制器、安装器）、`tool/release_manifest.dart`、`.github/workflows/release.yml`、`docs/auto-update.md`
- `packages/one_t_engine/lib/src/core/{models,events,state}.dart`（工具结果图片回传）、`lib/l10n/app_{en,zh,vi}.arb`（工作模式与更新文案）
- `docs/features/work-mode/`：本 README、recon-*.md、impl-*.md、prompt-spec.md、tests-modes.md、proto/

## 测试与验证

```bash
export PATH="/d/DevTool/flutter/bin:$PATH:/d/.cargo/bin"
flutter test test/workmode                      # PPT 服务/工具（COM 用例无 PowerPoint 时跳过）
flutter test test/chat/work_mode_test.dart test/workspace/work_mode_persistence_test.dart
flutter test test/update                        # 更新清单、URL 策略、签名、安装器
flutter test packages/one_t_engine/test/tool_images_test.dart
flutter analyze lib/workmode lib/chat/work_prompt.dart lib/update tool/release_manifest.dart
```

`docs/features/work-mode/proto/` 为侦察阶段原型脚本与探针输出，不属于运行代码。

## 已知限制与未验证项

- 真实模型 API 端到端（模型实际调用 `ppt` 看图 → 修改 → 再核对）未跑，仅以 MockProvider 与工具单测覆盖。
- 真实 GitHub Release 发布链路未实跑：需管理员配置 `ONE_T_SIGNING_KEY` secret、推送 `v*` tag（≥ 当前版本），CI 构建耗时与环境未在 Actions 验证。
- PowerPoint COM 仅 Windows + 已装 Microsoft PowerPoint 可用；macOS/Linux 仅 `outline` 文本降级，无法渲染看图。
- `replace_text` 不处理表格单元格/图表文字，整形状替换会丢失局部 run 级格式；`set_layout` 对非默认主题版式可能需用序号。
- PPT 设计器能力有限（按大纲/主题生成基础版式，无复杂图表/动画/图片插入）；单次最多 8 页图片，大文件需分批。
- 插件模式下 PPT 工具依赖插件自身声明；Codex 内核不注册 PPT 工具。
- 编辑器内嵌 composer 的 Shift+Tab / 模式菜单工件级测试与 `test/workmode_e2e` 端到端目录尚未建立；`updatePublicKey` 与插件注册表/安装器共用，将来启用独立插件注册表时建议拆分。

## 更新：侧边栏 PPT 工作台（新交互）

工作模式不再从模式选择器选择，改为侧边栏「新对话」上方的「编程 | 工作」切换组件（`lib/sidebar/work_surface_toggle.dart`，持久化 `Workspace.isWorkSurface` / ui.workSurface）。切到工作后侧边栏显示独立 PPT 工作台（`lib/workmode/ui/ppt_sidebar.dart`）：新建/打开 PPT、页码切换、直接编辑标题/要点/备注（500ms 防抖自动保存）、实时渲染预览；模型调用 `ppt`/`ppt_edit` 时 `path` 可省略，默认编辑侧边栏当前打开的 PPT（`lib/workmode/live/ppt_work_bus.dart` + `ppt_work_controller.dart`），编辑过程通过活动事件实时反映在侧栏（模型编辑中的未聚焦字段以预览样式显示新内容），完成后自动刷新预览。相关文档：`impl-surface-state.md`、`impl-ppt-live.md`、`impl-ppt-sidebar-ui.md`、`impl-sidebar-wiring.md`、`impl-l10n-sidebar.md`。
