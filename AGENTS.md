# AGENTS.md — 1t-code 桌面版

本仓库是 **1t-code 桌面版**：在 BaoCode v2.0.19 基础上移植界面与底座并深度改造的
Dart/Flutter 桌面 coding agent。旧 TUI/自研 GUI 版本保存在 git tag
`legacy/pre-baocode`，本次移植记录见 `docs/port/`。

## 目录地图

- `lib/` — 应用主体（Flutter 桌面控制面：chat、editor/workbench、remote、settings、stash、orchestrator 等）
- `packages/` — 本地 workspace 包：`one_t_engine`（1t-code 自有 Agent 引擎）、`bao_agent`、`bao_editor`、`bao_xterm`、`bao_pty`、`bao_conpty`、`bao_iroh`、`bao_remote`、`bao_link`、`bao_markdown`、`bao_sampler`、`bao_screen`、`bao_websearch`
- `kernels/` + `assets/kernel_host/` — Bun/TS 内核宿主与官方插件（兼容 Claude Code / Antigravity / Codex）
- `windows/`、`linux/`、`macos/` — 平台 runner 与构建脚本
- `browser_extension/` — 浏览器扩展
- `test/`、`packages/*/test/` — 测试
- `tool/` — 构建/资源生成脚本
- `docs/` — 上游文档；`docs/port/` — 本次移植决策、侦察与 `step-*.md` 实施记录
- `assets/` — 图标、字体、内核宿主、l10n 等运行时资源

## 本地运行与构建

```bash
export PATH="/d/DevTool/flutter/bin:$PATH:/d/.cargo/bin"   # Flutter 3.50.4 + Rust
flutter pub get
flutter build windows --release    # 产物 build/windows/x64/runner/Release/1t-code.exe
flutter test test/<相关目录>        # 只跑与改动相关的测试，勿随意跑全量
```

## 数据目录

用户数据统一在 `~/.1t-code`（Windows 为 `%USERPROFILE%\.1t-code`），远程 server
安装根为 `~/.1t-code-server`。详见 `docs/port/step-datadir.md`。

## 许可合规

- 整体以 **GPL-3.0-only** 发布，根 `LICENSE` 为上游原文，不得删除。
- 必须保留 BaoCode 版权与来源声明（见 `NOTICE`）；`packages/bao_editor`、
  `bao_xterm`、`bao_pty`、`bao_conpty`、`bao_iroh` 为 MIT，保留各自 `LICENSE`。
- 修改已有文件时保留原版权/许可头；新增文件沿用 GPL-3.0-only。

## 协作习惯

- 修改 Dart 代码直接用 Edit/Write 工具改源文件，不写批量替换脚本。
- 回复用户使用其当前语言；改完代码只跑相关测试。
- 产品显示名统一为 `1t-code`；包名 `baocode` 与内核/协议兼容标识按需保留，不要随意改动鉴权、更新地址与协议常量。

## 工作模式与更新约定

- 工作模式（id `work`）相关代码：模式常量在 `lib/kernel/kernel_modes.dart`，提示词在 `lib/chat/work_prompt.dart`（经 `turn.notes` 注入），模式选项归一化在 `lib/chat/work_mode.dart`；说明见 `docs/features/work-mode/README.md`。
- PPT 工具 `ppt` / `ppt_edit` 在 `lib/workmode/`，由 `assets/workmode/*.ps1` 驱动 Windows PowerPoint COM 渲染 PNG；改工具契约时同步 `work_prompt.dart` 提示词与测试（单次最多 8 页；无 PowerPoint 仅文本大纲降级）。
- 更新源默认 `github.com/1Titan/1t-code` Releases，Ed25519 签名公钥在 `lib/update/update_signature.dart`，私钥为本机 `~/.1t-code/signing.key`（绝不提交）；发布用 `tool/release_manifest.dart` 与推送 `v*` tag 触发 `.github/workflows/release.yml`（secret `ONE_T_SIGNING_KEY`），细节见 `docs/auto-update.md`。
