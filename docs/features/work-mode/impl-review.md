# wm-sweep：工作模式 / PPT / GitHub 更新 静态复核报告

只读复核（未改任何代码）。日期 2026-12-29，分支 `port/baocode`。

## 结论

| 项 | 结果 | 说明 |
|---|---|---|
| 1 模式切换无缝性 | 通过（有 1 处 P2 边界） | 四内核均提供 work；不支持 work 的内核走本地 overlay；Orchestrator 进出不残留 |
| 2 提示词注入 | 基本通过（1 P2 重复、1 文档/测试缺口） | 进入/每轮/退出生命周期正确、re-export 无冲突；OneT 内核 entry note 与 chat notes 重复注入 |
| 3 PPT 工具与模型可见 | 通过 | 两内核实际注册；图片经 tool_result→state→下一轮 messages；资源与依赖已声明 |
| 4 GitHub 更新 | 通过 | 默认清单/域名/公钥/签名工具/CI workflow/docs 均到位；无私钥入库 |
| 5 回归与遗留 | 通过（若干 P2） | 旧断言已同步；无 TODO；存在未使用 l10n key 与测试覆盖缺口 |

## 1) 模式切换无缝性

- `lib/kernel/kernel_modes.dart:7` `kWorkModeId='work'`；`:14` `isWorkModeOption`；`:18-23` `kWorkModeOption`。
- 四内核均提供 work：`lib/kernel/claude_code/claude_code_kernel.dart:5894-5914`（`_works` 末尾含 `kWorkModeOption`）、`lib/kernel/codex/codex_kernel.dart:79-93`、`lib/kernel/kernels/one_t_engine_kernel.dart:125`（`_modeOptions=[kAgentModeOption,kWorkModeOption]`）、`lib/kernel/plugins/plugin_kernel.dart:1237-1266`（`_HostModeChoice` 追加 work 并在宿主侧保留 overlay）。
- 选 work 不会退化为只读/规划：Claude `:5991` `_mode => _work=='plan' ? 'plan' : _cliApproval`，work 走 approval 轴保持可写；Codex `:193-203` 仅 `ask` 为 readOnly，work → `workspaceWrite`；OneT 权限独立轴（`:51-53`、`:125`、`:442-447`）且 `_chosenPermission` 为 null 时回落默认权限；Plugin `:875` 仅把发给插件的 `mode=work` 改写为 `agent`，插件自身保持可写。
- 兼容不支持 work 的内核：`lib/chat/work_mode.dart:45-56` `withWorkModeOption` 插到 `agent` 后（`agent→work→ask→plan`）；`lib/chat/chat_session.dart:614-657` 无原生 work 时设 `_localWorkMode` 并把内核拉回 `agent`。
- 本地化：`lib/chat/composer/composer.dart:2540-2569` 用 `workModeName/workModeDescription`；三语 arb 均存在：`lib/l10n/app_en.arb:10305-10322`、`app_zh.arb:4440-4444`、`app_vi.arb:4431-4435`，生成文件 `app_localizations_{en,zh,vi}.dart` 同步。
- Shift+Tab：`composer.dart:1431-1448` `_nextMode` 按选项顺序轮转；`test/composer_test.dart:1412-1417` 期望 `Work→Ask→Plan→Orchestrator→Agent`。
- Workspace 持久化：`lib/workspace/workspace.dart:4243-4247` 非 plan（含 work）写入 `settings.mode`；`test/workspace/work_mode_persistence_test.dart:52-115` 覆盖默认保存与重启恢复。
- Orchestrator：`chat_session.dart:626-628`（选中普通模式先 `exitOrchestratorMode`）、`:710-713` `enterOrchestratorMode` 调 `_ensureAgentKernelMode`、`:860-870` 清 `_localWorkMode` 并把内核切回 `agent`；测试 `test/chat/work_mode_test.dart:304-322`。

## 2) 提示词注入

- `lib/chat/work_prompt.dart:26` 从 `kernel_modes.dart` re-export `kWorkModeId`；`lib/chat/work_mode.dart:13-20` 再 `export work_prompt.dart show ...`，同一库同一声明经多条路径导出不构成冲突（chat_session 只 import `work_mode.dart`，one_t_engine_kernel 只 import `work_prompt.dart` + `kernel_modes.dart` 且 `kWorkModeId` 同源）。
- 生命周期：`chat_session.dart:1773-1793` `_workModeNotes`（进入首次 entry+turn，持续仅 turn，退出一次性 exit）；`:1900` 汇入 `KernelTurn.notes`；唯一 `KernelTurn(` 构造点在 `:1881`，所有发送路径都经过。
- OneT 内核：`one_t_engine_kernel.dart:452-458` `_applyWorkPrompt` 调 `engine.setExtraSystemPrompt(work=entryNote / agent=null)`，`:673`（启动后）、`:446`（切换时）调用；与 chat notes 共存无报错，但**首轮 entry note 会在 extra system prompt 与用户消息 notes 中各出现一次**（见 P2-2）。
- 提示词关键短语断言：`test/chat/work_mode_test.dart:261-301` 断言了 `强制工作流程/工作模式/ppt/ppt_edit/改前先看/改后必看/渲染/never blind-edit/工作模式提醒/已退出工作模式`（入口/提醒/退出生命周期齐全），但未覆盖 `16:9/28pt/18pt/微软雅黑/永不瞎改/汇报/ppt_edit 仍可用/无不存在工具名`（见 P2-1）。

## 3) PPT 工具与模型可见

- 工具工厂：`lib/workmode/workmode.dart:13-15` 导出 ppt_models/service/tools；`one_t_engine_kernel.dart:10,669-671` `oneTEngineWorkTools(cwd)` + `registerAll`；`claude_code_kernel.dart:41,938-946,951` `claudeSdkWorkTools(cwd)` + `ClaudeSdkTools.register`（`alwaysLoad:true`，`ppt_tools.dart:810,832`）。
- 参数/提示词一致：`ppt_tools.dart:75-102` ppt schema（path/action=outline|render|full|page/slides/width）与 `work_prompt.dart:41` 一致；`ppt_tools.dart:104+` ppt_edit 七动作、layout 枚举与 `work_prompt.dart:42` 一致；`kPptMaxRenderSlides=8`（`:12`）与提示词「单次最多 8 页」一致。
- 图片链路：`ppt_tools.dart:767-774` 返回 `ToolResult.images`；`packages/one_t_engine/lib/src/core/models.dart:164-180` 新增 `images`；`engine.dart:749-756,814-829` 写入 `tool_result.data['images']`（非空才写）；`state.dart:149-171` reducer 在 tool 消息后追加 user `ImageBlock`；`events.dart:47-49` 文档；测试 `packages/one_t_engine/test/tool_images_test.dart:33-154`、`test/workmode_e2e/ppt_e2e_test.dart`（真实 PowerPoint，含 Anthropic/OpenAI 序列化）。
- 声明：`pubspec.yaml:100` `archive: ^4.7.1`；`:152` `- assets/workmode/`；`assets/workmode/ppt_{build,edit,render}.ps1` 存在；`lib/workmode/ppt/ppt_service.dart:78-119` 解析 flutter_assets/仓库路径。
- 测试：`test/workmode/ppt_tools_test.dart:31-514` 覆盖 view/edit/8页上限/两套工厂/SDK MCP 注册。

## 4) GitHub 更新

- `lib/update/update_manifest.dart:17-18` `defaultManifestUrl=https://github.com/1Titan/1t-code/releases/latest/download/update-manifest.json`；`:58` `UpdateUrlPolicy.domain='github.com'`；`:62-76` 仅 https、无端口、无 userinfo、`github.com`/子域；`:67` extraOrigins 也拒绝 userinfo。
- `lib/update/update_signature.dart:11` `updatePublicKey='7zxpfmFFnWkXyLMYPtlQYMgEsvxq9CT3Yr1DVt700Ek='`（非空）；载荷 `baocode-update-v1\n<ver>\n<platform>\n<size>\n<sha256>\n`（`:21-28`）。
- 私钥未入库：`git grep -nE "PRIVATE KEY|BEGIN .*KEY"` 仅命中 `lib/stash/stash_forge.dart:730` 检测正则与既有测试夹具 `packages/bao_agent/test/support/tls/server.key`（TLS 自签证书，非发布签名密钥）；仓库无 `.1t-code/`、无 `*signing*` 密钥文件；工作区未跟踪文件中无 seed。
- 签名工具：`tool/release_manifest.dart:84-90` `ONE_T_SIGNING_KEY` → `BAOCODE_UPDATE_SIGNING_KEY` → `~/.1t-code/signing.key`；`:124-131` 强制公钥一致；`:333-371` 接受路径或 base64 seed；`:58` releases 下载基址 `github.com/1Titan/1t-code/releases/download/v`。
- CI：`.github/workflows/release.yml` 存在（无 tab/CRLF，顶层 `name/on/permissions/concurrency/env/jobs` 结构目视正确；本机无 yaml 解析器，未机器解析）：`on.push.tags:['v*']` + `workflow_dispatch`（`:18-21`）；`check` 校验 pubspec/version.dart/tag（`:48-73`）；`windows` 构建（`:75-136`）并 `secrets.ONE_T_SIGNING_KEY` 写临时密钥→`dart run tool/release_manifest.dart ... --manifest update-manifest.json`（`:108-132`）→删除临时密钥（`:133-136`）；发布先 `gh release create ... setup.exe`（`:146-161`）再 `gh release upload ... update-manifest.json --clobber`（`:162`）保证清单最后到；`build/installers/1t-code-<marketing>-setup.exe` 与 `tool/build_windows.dart:283` 产物名一致；`/.github/actions/bao-iroh-prebuilt`、`setup-rust` 存在。
- 文档：`docs/auto-update.md:1-90+` 已改写为 GitHub Releases 流程/URL 策略/密钥/发布步骤/清单示例。

## 5) 回归与遗留问题

- 旧断言/硬编码已同步：`test/update/update_manifest_test.dart:184-224` 改为默认 GitHub 清单与 `github.com` 白名单；`test/composer_test.dart:1412-1417`、`test/kernel/acp_plan_mode_test.dart:631-634`、`test/chat/orchestrator_mode_picker_test.dart:281` 已更新；`test/update/installer_test.dart`、`update_controller_test.dart`、`update_signature_test.dart` 均已改。仓库其余 `baocode.dev` 命中为无关旧测试（`test/bash_exe/bao_bash_test.dart`、markdown/IDE 测试使用的示例文本等），非更新 URL 断言。
- 新文件无 `TODO/FIXME/XXX/HACK` 残留。

### 问题清单（供收尾）

- **P0**：无。
- **P1**：无。
- **P2-1 提示词关键短语测试缺口 / 文档过度声明**：`docs/features/work-mode/prompt-spec.md:71-77` 声称断言 entry 的 `16:9/28pt/18pt/微软雅黑/永不瞎改/汇报`、turn note 的 `file/slideCount/never blind-edit`、exit note 的 `编程模式/ppt_edit`、`kWorkModeId=='work'`、不存在工具名排除；实际仅 `test/chat/work_mode_test.dart:261-301` 覆盖子集，无独立 `work_prompt_test.dart`。提示词正文（`work_prompt.dart:44-57`）本身已包含这些短语。
- **P2-2 OneT 内核 entry note 重复注入**：`one_t_engine_kernel.dart:452-458` 把完整 `workModeEntryNote()` 写入 extra system prompt，同时 `chat_session.dart:1782` 又把同一 entry note 注入首轮用户消息，上下文内重复约一次完整提示词（不报错，仅冗余 token；若要“不重复”，OneT 内核可只保留 chat notes 或 system prompt 二选一，或让 chat 侧在 OneT 下仅发 turn note）。
- **P2-3 `work_prompt.dart` 并非纯 Dart**：`lib/chat/work_prompt.dart:2-4` 及 `work_mode.dart:3` 声称“Pure Dart (no Flutter imports)”，但 `work_prompt.dart:26` re-export 的 `kernel_modes.dart:1` 引入 `package:flutter/material.dart`（为 `Icons`）。在 flutter_test 下无碍，但纯 `dart test`/纯 Dart 复用会失败，与文档不符。
- **P2-4 未使用 l10n key**：`workModePptToolHint`、`workModeSwitchedTo`、`workModeSwitchedBack`（三语 arb + 生成代码）与 `updateGitHubSource`（三语 arb `app_en.arb:5701` 等 + 生成代码）在 `lib/`/`test/` 中除 l10n 生成文件外无引用（切换提示 toast/hint 未接线，更新页未展示该文案）。
- **P2-5 PluginKernel 原生 work 边界**：`plugin_kernel.dart:53` 仅按 settings 置 `_hostWorkMode`、`:875` 无条件把 `settings['mode']=='work'` 改写为 `'agent'`，对「插件自身原生提供 work 选项」的假想插件会恢复成 agent；当前内置插件不提供 work，不影响现状。
- **P2-6 e2e 测试写仓库目录**：`test/workmode_e2e/ppt_e2e_test.dart`（未跟踪）运行时向 `examples/workmode/rendered/` 写 PNG 并创建 `examples/workmode/demo.pptx`，且 `examples/workmode/` 目前只有 `demo-outline.json`；提交前需决定是否 gitignore 产物或补样例文件。
- **P2-7 真实发布链路未实跑**（已在 `impl-update.md:40` 记录）：需管理员在 GitHub 配置 `ONE_T_SIGNING_KEY` secret、推 ≥ 当前版本的 `v*` tag，并提升 `pubspec.yaml`/`version.dart` 版本。
