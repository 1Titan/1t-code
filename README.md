<p align="center">
  <img src="assets/icon/1t-icon.png" width="112" alt="1t-code" />
</p>

<h1 align="center">1t-code</h1>

<p align="center">
  用 Dart 3 编写的 TUI 优先 coding agent harness —— 在终端里读代码、改文件、跑命令、调工具。
</p>

<p align="center">
  <a href="https://github.com/1Titan/1t-code/releases/latest">下载</a> ·
  <a href="gui/README.md">桌面 GUI</a> ·
  <a href="docs/implementation-plan.md">实现文档</a> ·
  <a href="docs/BENCHMARKS.md">基准数据</a> ·
  <a href="LICENSE">开源协议</a>
</p>

---

## 这是什么

**1t-code** 是一个跑在终端里的编程代理（coding agent），能力对标 Claude Code 与 Codex：

- **多模型 Provider**：Anthropic、OpenAI Responses、OpenAI 兼容端点（DeepSeek / Qwen / Ollama / LM Studio 等），支持工具调用真流式与思考强度挡位（`/thinking`）。
- **完整 Agent 循环**：Read / Write / Edit / MultiEdit / PreciseEdit / Glob / Grep / Bash（含后台任务）/ WebFetch / WebSearch / Task 子代理 / Skill / AskUserQuestion，带审批弹窗、权限模式（default / acceptEdits / auto / plan / bypassPermissions）与沙箱探测。
- **精准编辑**：`PreciseEdit` 按行号 + 可选 SHA-256 校验直接定位替换，大文件局部修改无需把旧内容写进请求；写入/编辑过程随模型生成逐行流式展示。
- **上下文与记忆**：项目指令 `CLAUDE.md` / `AGENTS.md` / `1t.md` 自动注入，用户级记忆保存在 `~/.1t-code/1t.md` 并在每轮任务后静默更新。
- **扩展能力**：MCP 服务器（项目 `.1t-code/mcp.json` 标准配置 + settings `mcpServers`）、skills 与 `/skill` 命令、自定义命令、子代理、hooks、输出风格、插件。
- **会话与恢复**：单文件会话持久化、`/resume` 选择器、fork / rewind / 全文搜索。
- **Orchestrator 多 agent 模式**：面向许愿式编程，一句话愿望由主代理拆解并派发给多个子代理并行实现；每个子代理有独立会话、系统提示词与任务提示词；TUI 顶部标签可点击/切换查看任意子代理的实时进度并返回主会话（`/orchestrator <愿望>`）。
- **多种运行方式**：全屏 TUI、`--plain` 线性 REPL、`exec` 无交互模式、ACP 服务端（供编辑器接入）。
- **界面**：启动动画（图标、版本号、进度条）、中英文自动跟随系统、亮/暗主题、弹窗式信息展示、可选主题与快捷键配置。
- **模型列表**：`/model` 通过当前 provider 的 API Key 获取可用模型并交互选择，`/model <name>` 可直接切换。

技术栈只有 Dart 3 标准库，**零第三方运行时依赖**；支持 Windows / macOS / Linux。

## 安装

Windows 直接下载并运行发布页的 **`1t-setup.exe`**：

```powershell
.\1t-setup.exe
```

安装程序会把 `1t.exe` 复制到 `%USERPROFILE%\.local\bin\`，并把该目录加入 PATH。之后新开一个终端，在任意项目目录运行 `1t` 即可。

也可以从源码或脚本安装：

```bash
# macOS / Linux
sh scripts/install.sh

# 从源码构建
dart pub get
dart compile exe bin/1t.dart -o build/1t.exe
```

## 快速开始

```bash
1t                          # 启动 TUI（首次运行进入配置向导）
1t doctor                   # 环境自检
1t --help                   # 全部命令与选项
1t exec "修复登录 bug"       # 无交互执行
```

TUI 里常用命令：

| 命令 | 作用 |
|---|---|
| `/help` | 查看全部命令与快捷键 |
| `/thinking` | 打开思考强度磁吸挡位（off / low / medium / high / max） |
| `/mode` | 查看或切换权限模式 |
| `/model` | 从当前 API 获取模型列表并选择切换（`/model <name>` 直接指定） |
| `/resume` | 选择并恢复历史会话 |
| `/orchestrator <愿望>` | 开启多 agent 许愿式编程模式；点击顶部标签 / `Ctrl+G` 查看子代理，`Esc` 返回主会话 |
| `/stats` `/context` `/cost` | 查看会话统计、上下文与用量（弹窗展示） |
| `/mcp` | 查看 MCP 服务器与工具状态 |

## 桌面 GUI（Flutter）

`gui/` 提供 1t-code 的 Flutter/Dart 桌面界面（Material 3 Expressive，无 HTML/JS/WebView，零第三方状态库），与 TUI 共用同一引擎、事件流、会话存储与 `~/.1t-code` 配置，支持流式对话、思考与工具卡片、权限与提问、斜杠命令、模型与会话、Orchestrator 面板、设置与引导、中英文与亮/暗主题。

```bash
export PATH="/d/DevTool/flutter/bin:$PATH"
cd gui && flutter pub get && flutter run -d windows
# 发布构建：flutter build windows --release → build/windows/x64/runner/Release/one_t_code_gui.exe
```

详见 [gui/README.md](gui/README.md)（构建、快捷键、已知限制）与 [gui/docs/design/architecture.md](gui/docs/design/architecture.md)（分层与冻结契约），文档索引见 [gui/docs/README.md](gui/docs/README.md)。

## 配置

所有数据只保存在 `.1t-code` 目录下：

- 用户级：`~/.1t-code/settings.json`、`credentials.json`、`1t.md`（记忆）、`skills/`、`commands/`、`agents/`、`plugins/`、`session/`
- 项目级：`<项目>/.1t-code/settings.json`、`mcp.json`（标准 `mcpServers` 格式）、`skills/`、`commands/`、`agents/`

首次启动会进入配置向导，选择 Anthropic / OpenAI / OpenAI 兼容端点 / Mock 演示模式并填写模型与 API Key；环境变量 `ANTHROPIC_API_KEY` / `OPENAI_API_KEY` / `ONE_T_API_KEY` 始终优先。

项目引导文件（`AGENTS.md`、`CLAUDE.md`、`.agent/skills/project-*/SKILL.md`）由模型在首次处理项目任务时按规则自动检测并创建。

## 自动更新

TUI 启动后会在后台检查更新清单（仓库根目录 `manifest.json`）。发现新版本时弹窗询问「取消 / 更新」；选择更新会下载最新的自解压安装程序并显示进度条，校验 SHA-256 后启动它，由新程序等待旧进程退出、替换可执行文件并重启。可用 `ONE_T_NO_UPDATE_CHECK=1` 关闭启动检查，或设置 `updateUrl` 指向自定义清单；命令行也可运行 `1t update [--apply]`。

## 图标

深色 `assets/icon/1t-icon.{svg,png,ico}` 与浅色 `assets/icon/1t-icon-light.{svg,png,ico}`；SVG 内置 `prefers-color-scheme` 自动适配浅色模式。

## 贡献者

感谢所有为 1t-code 做出贡献的人：

- [@boxiaolanya2008](https://github.com/boxiaolanya2008)

## 开源协议

本项目采用 [**1Titan Open Source License 1.0（1TOSL-1.0）**](https://github.com/1Titan/1titan-open-source-license)，允许免费使用、修改、再分发（含商用），需保留版权与协议声明并注明来源 **1Titan** / **1t-code**。完整条款与采用说明见协议仓库：[1Titan/1titan-open-source-license](https://github.com/1Titan/1titan-open-source-license)。
