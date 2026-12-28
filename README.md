# 1t-code 桌面版

**用 Dart / Flutter 编写的桌面 coding agent：界面与功能基于 [BaoCode](https://github.com/baocode-dev/baocode) v2.0.19（GPL-3.0-only）移植并深度改造，自带 `one_t_engine` 后端，同时兼容 Claude Code / Antigravity / Codex 内核。**

<p align="center">
  <img src="assets/branding/app_icon.png" width="96" alt="1t-code" />
</p>

> **English summary** — 1t-code Desktop is a native Flutter desktop coding agent.
> Its UI and feature set are ported from BaoCode v2.0.19 (GPL-3.0-only) and
> further developed by 1Titan: a restored `one_t_engine` backend plus
> compatibility with Claude Code / Antigravity / Codex kernels. Data lives in
> `~/.1t-code`. Licensed GPL-3.0-only; upstream notices are kept in `NOTICE`.

- 仓库：[https://github.com/1Titan/1t-code](https://github.com/1Titan/1t-code)
- 移植记录：[docs/port/overview.md](docs/port/overview.md) · 许可声明：[NOTICE](NOTICE) · [LICENSE](LICENSE)

---

## 这是什么

**1t-code 桌面版**是一个原生桌面编程代理（coding agent）工作台，把「和智能体对话」与「写代码所需的一切」放进同一个窗口：

- **Agent 模式**：多会话、多工作区、子代理与 MCP 工具调度，跨机器查看与继续对话。
- **IDE 模式**：内置文件树、代码编辑器（Monaco 移植到 Flutter）、终端与带提交图的 Git 面板。
- **自有引擎 `packages/one_t_engine`**：由旧 1t-code 的自研 Agent 引擎恢复而来；同时可驱动已安装的 Claude Code / Antigravity，以及内置 `bao_agent` 与 Codex 等内核。
- **全模型接入**：Anthropic、OpenAI Chat/Responses、Codex、Gemini 等协议由本地代理统一适配，支持自定义供应商与模型列表。
- **远程与 SSH**：直连多台 Linux/macOS/Windows 主机，文件、Git、终端、语言服务器和智能体都在远端运行。
- **用量与计费**：按模型价格统计 token、缓存命中与费用，支持峰谷/阶梯计价。
- **Stash**：随手记下想法、bug 与待办，每条一个 Markdown 文件。
- **Orchestrator**：主对话通过内置 MCP 调度其他会话与子代理，并行推进任务。
- **Bots**：把对话接入外部消息渠道，随时接管与通知。
- **其他**：逐文件保留/撤销修改、检查点、`/goal`、富文本输入与图片粘贴、插件/技能/规则/命令/hooks 管理、桌面通知与托盘常驻。

## 安装与构建

环境要求：

- **Flutter 3.50.4 stable**（Dart SDK ≥ 3.13.4）
- **Rust 工具链**（构建 `bao_iroh` 原生库），PATH 需包含 `/d/.cargo/bin`
- Windows 构建需 Visual Studio 的 C++ 桌面工具链

```bash
export PATH="/d/DevTool/flutter/bin:$PATH:/d/.cargo/bin"

flutter pub get
flutter build windows --release
```

构建产物位于 `build/windows/x64/runner/Release/`，可执行文件为 **`1t-code.exe`**（具体改名与平台元数据见 [docs/port/step-build-identity.md](docs/port/step-build-identity.md)）。

测试：

```bash
# 只跑与改动相关的测试（全量 flutter test 较慢，不建议日常随意运行）
flutter test test/<相关目录>
```

更多目录说明、内核构建与远端 server 说明见 [docs/port/overview.md](docs/port/overview.md)、[docs/port/port-log.md](docs/port/port-log.md) 与 `docs/`。

## 数据目录

用户数据统一保存在 **`~/.1t-code`**（Windows 为 `%USERPROFILE%\.1t-code`）；远程 server 的安装根为 `~/.1t-code-server`。各平台细节、环境变量与旧数据说明见 [docs/port/step-datadir.md](docs/port/step-datadir.md)。

## 工作模式与 GitHub 更新

- **工作模式（Work Mode · PPT）**：与 Agent 编程模式可无缝切换（模式选择器 / `Shift+Tab`：
  `Agent → Work → Ask → Plan → Orchestrator`）。进入后自动注入 PPT 专用规则：改前先 `ppt` 看大纲并渲染，
  用 `ppt_edit` 做最小必要修改，改后必须查看新渲染图核对版式（不瞎改）。`ppt` / `ppt_edit`
  通过本机 Microsoft PowerPoint（Windows COM）渲染 PNG 并回传给模型，让模型真正「看到」幻灯片；
  无 PowerPoint 或非 Windows 时降级为 `.pptx` 文本大纲。详见 [docs/features/work-mode/README.md](docs/features/work-mode/README.md)。
- **自动更新**：默认从 GitHub Releases
  （[1Titan/1t-code](https://github.com/1Titan/1t-code) 的 `latest/download/update-manifest.json`）
  检查新版本，安装包与清单使用 Ed25519 签名校验；发布时推送 `v<版本>` tag 触发
  `.github/workflows/release.yml` 构建并上传；可用环境变量 `ONE_T_UPDATE_URL` 覆盖更新源。
  详见 [docs/auto-update.md](docs/auto-update.md)。

## 许可与归属

- 本项目整体以 **GNU General Public License v3.0 only（GPL-3.0-only）** 发布，全文见 [LICENSE](LICENSE)（与上游 BaoCode 的 LICENSE 保持原样一致）。
- 本项目**基于 BaoCode v2.0.19**（<https://github.com/baocode-dev/baocode>）移植并修改，**保留 BaoCode 及其贡献者的版权与来源声明**。
- 本地 workspace 包 `bao_editor`、`bao_xterm`、`bao_pty`、`bao_conpty`、`bao_iroh` 以 **MIT** 许可发布，各自目录保留 `LICENSE`；第三方 Dart/Flutter 依赖及其他资源许可见 [NOTICE](NOTICE)。
- 1t-code 旧版（TUI + 自研 GUI）完整保存在 git tag `legacy/pre-baocode`。
- 本次移植的完整决策、侦察与实施记录见 [docs/port/](docs/port/)（总览 [overview.md](docs/port/overview.md)，实施日志 `docs/port/step-*.md`）。

## 致谢

感谢 BaoCode 项目及其社区贡献者，1t-code 桌面版的界面与大量底层能力源自他们的开源工作。

- 1t-code：<https://github.com/1Titan/1t-code>
- BaoCode（上游）：<https://github.com/baocode-dev/baocode>
