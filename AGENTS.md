# 1t-code 项目专属规则

本文件是 1t-code 仓库的专属工程规则，只约束在本仓库内的工作。与上级通用规则冲突时以本文件更具体的条款为准。

## 一、项目定位

- **是什么**：用 Dart 3 编写的 TUI 优先 coding agent harness（对标 Claude Code / Codex），TUI 是一等界面；`--plain`、`exec`、ACP 复用同一引擎与事件流。
- **约束**：零第三方运行时依赖（只用 `dart:` 标准库），dev 依赖仅 `test`；跨平台（Windows / macOS / Linux）。
- **仓库**：`1Titan/1t-code`；协议：1Titan Open Source License 1.0（条款在独立仓库 `1Titan/1titan-open-source-license`）。

## 二、启动协议（每次动手前）

1. 检测 `.agent/skills/` 或 `.claude/skills/`：任一存在就复用；检测是否有本项目专属 skill（`project-<项目名>/SKILL.md`），没有则由你使用 Write 创建。程序启动时不会代建。
2. 检测仓库根目录 `AGENTS.md` 与 `CLAUDE.md`：存在则读取遵守；缺失则创建，`CLAUDE.md` 内容只能是 `@../AGENTS.md`。
3. 按任务加载对应 skill 与子模块 `README.md`（`lib/src/*/README.md` 说明各模块职责与接口）。
4. 寒暄/问候/确认类消息直接简短回复，不调用工具、不扫描项目。

## 三、数据与路径（硬性）

- 所有用户数据只读写 `~/.1t-code`：`settings.json`、`credentials.json`、`1t.md`（记忆）、`skills/`、`commands/`、`agents/`、`plugins/`、`session/`、`oauth/`、`logs/`、`worktrees/`。禁止再引入 `~/.1t` 回退。
- 项目级配置只读写 `<cwd>/.1t-code`：`settings.json`、`settings.local.json`、`mcp.json`、`skills/`、`commands/`、`agents/`、`output-styles/`、`keybindings.json`。
- 会话文件：`~/.1t-code/session/<目录名>-<路径哈希8位>/<YYYY-MM-DDTHH-mm-ss.ffffff>/<sessionId>.json`，单文件 JSON 含 `meta/events/snapshots`，原子写入。
- 项目技能目录显式兼容 `.agent/skills/` 与 `.claude/skills/`；不再读取旧的 `.agents/skills`、`.1t`。
- 路径统一通过 `context.dart` 的 `stateHome` / `userDataHome` / `projectDataHome` 获取；测试必须用 `setDataHomeOverride` 或 `ONE_T_HOME` 隔离，禁止污染真实 `~/.1t-code`。

## 四、架构与代码约定

- **入口**：`bin/1t.dart`（TUI 循环、`--finish-update`、`update` 等子命令）；公共导出 `lib/one_t_code.dart`（新增公共符号必须同步导出）。
- **状态真源是事件日志**：`Engine._emit` → `SessionStore.append` → `reduceEvent` → TUI `TranscriptModel.apply`。新事件同步更新 `EventTypes`、`reduceEvent`（如需）、`TranscriptModel`，高频流式事件加入 store 的免逐条落盘列表。
- **分层**：`core` 纯模型/事件/错误；`config` 配置读写；`context` 提示词/记忆/规则；`engine` 主循环；`providers` 模型协议适配；`tools` 工具与注册表；`permissions` 权限；`sessions` 持久化；`extensions` 扩展发现；`tui` 展示与输入；`update` 自更新；`i18n` 文案。
- **错误模型**：业务错误用 `HarnessError` 子类；工具失败返回 `ToolResult.error`，不向上抛业务异常；禁止吞错、空 catch 需说明原因。
- **模型请求**：`ModelRequest.maxTokens` 默认 null（不人为限制）；思考挡位用 `ThinkingLevel` 并映射真实 JSON（Anthropic `thinking.budget_tokens`、OpenAI `reasoning.effort` / `reasoning_effort`）。
- **流式**：文本 `TextDelta`、思考 `ThinkingDelta`、工具参数 `ToolCallDelta` 必须实时转发，不允许“先做完再播放动画”。高频增量（`assistantDelta` / `thinkingDelta` / `toolInputDelta` / `toolProgress`）只驻留内存，结构性事件或 `flush()` 时落盘。
- **TUI 约束**：
  - 头部 1 行（标题 + 模型 + 唯一模式徽标）；输入区为“横线 + 输入行 + 横线 + 短提示”；状态栏只放运行状态与短暂 toast。
  - 状态切换（模式/模型/思考/主题/风格）只用状态栏短暂提示，不向对话流写 `info` 消息。
  - 展示类命令（`/help` `/stats` `/context` `/cost` `/skills` `/agents` `/mcp` `/permissions` `/doctor` `/mode` 无参等）用可滚动弹窗 `drawInfoModal`，不吐进对话流。
  - `/thinking` 使用覆盖输入栏的磁吸挡位组件；`/resume` 使用整页会话选择器。
  - 所有渲染行必须满足 `displayWidth(line) <= width`；`Theme.noColor` 时不得输出 ANSI；弹窗边框严格对齐。
  - 不开启鼠标上报（保留原生拖选复制）；滚轮/方向键只滚动界面，历史消息用 `Ctrl+P/N`。
  - `/resume` 重建 TUI 必须复用 `SharedInput` 广播流，禁止重复订阅 `stdin`。
- **写入/编辑工具**：`Write` 逐行写入并回调进度；`Edit/MultiEdit` 上报进度但不加人为延迟；模型参数流式阶段由 TUI 从 `tool_input_delta` 增量解析展示。写入前统一调用 `junkCommentRejection` 拦截垃圾注释。
- **精准编辑**：`tools/precise_edit.dart` 的 `LineIndex` 缓存行号→字节偏移，`PreciseEdit` 按行号 + 可选 `expected_sha256` 替换，不做逐行文本比对。
- **i18n**：界面新增文案加入 `i18n/i18n.dart` 的 `_messages`（zh/en），通过 `tr(key)` 使用；语言自动跟随系统（`ONE_T_LANG` > `LC_ALL` > `LC_MESSAGES` > `LANG` > `Platform.localeName`）。
- **系统提示词**：`context.dart` 组装，稳定段在前；项目指令每次请求前实时读取并展开 `@相对路径`；五条硬性规则由 `project_rules.dart` 增量注入，已有同类规则不重复插入。
- **记忆**：`~/.1t-code/1t.md` 每轮任务结束由 `onTurnComplete` 调用两阶段更新（草稿 + 校对），失败保留原文件；全程静默，不写入对话流；寒暄/被拒尝试不写入记忆。

## 五、注释、README 与文档规则

- **禁止垃圾注释**：不写装饰性分隔注释（`// ---------- 分区名 ----------`、`// ==== 模块 ====`）、不写 `// 定义变量` `// 返回结果` `// 同上` 这类复述注释、不写被注释掉的废弃代码；只在解释“为什么”或复杂约束时写简短注释。工具会在写入前自动拒绝违规注释。
- **每个子模块必须有 `README.md`**：`lib/src/` 下每个目录维护职责、关键文件、对外接口；新增或大幅改动模块时同步更新对应 README。
- **文档**：每轮功能改动在 `docs/implementation-plan.md` 追加进展记录（完成项、测试数变化、未验证项）；如实标注未验证项。
- **README.md** 是项目介绍（定位、特性、安装、快速开始、配置、协议），不是文件清单与命令堆砌。

## 六、测试与验收

```bash
dart analyze                                  # 必须 0 issues
dart test                                     # 全部通过
dart compile exe bin/1t.dart -o build/1t.exe
```

- 改动 provider / 引擎 / 工具 / TUI / 存储 / 更新器必须补对应测试；测试使用 `MockProvider`、`EngineHarness` 与临时目录/本地 `HttpServer`，不依赖真实 API Key 与外网。
- 涉及会话/记忆/配置的测试必须隔离 `ONE_T_HOME` 或 `setDataHomeOverride`。
- 声称“已实现”必须有代码与测试；未在真实终端/真实 API 验证的部分明确写入“未验证项”。
- 不交付半成品：无占位实现、无 TODO 冒充实装、不拿内存替身冒充持久化保障。

## 七、构建、发布与协议

```bash
dart compile exe bin/1t.dart -o build/1t.exe
dart compile exe tool/installer/installer.dart -o build/1t-setup-base.exe
dart run tool/package/build_installer.dart --binary build/1t.exe --installer build/1t-setup-base.exe \
  --out dist/1t-setup.exe --version <x.y.z> --notes "..." --manifest manifest.json
dart run tool/package/make_icon.dart
```

- **Release 只发布自解压安装程序 `1t-setup.exe` 与 GitHub 自动生成的源代码包**，不再上传独立 exe、sha256 文件、图标或 manifest 资产。
- 自动更新清单为仓库根目录 `manifest.json`（默认地址 `raw.githubusercontent.com/1Titan/1t-code/main/manifest.json`），`url` 指向 `releases/latest/download/1t-setup.exe`。发版流程：改版本号 → 重新编译并生成自解压 `1t-setup.exe` → 提交 `manifest.json` → 更新 Release 的 `1t-setup.exe` 资产。
- 更新流程必须：提示弹窗（取消 / 更新）→ 进度条下载 → SHA-256 校验 → 启动下载的安装程序（`--update <旧exe> <旧PID>`）→ 结束旧进程并重启。
- 安装程序把 `1t.exe` 复制到 `~/.local/bin/` 并写入用户 PATH。
- 图标：`assets/icon/` 必须同时提供深色与浅色版本（SVG 内置 `prefers-color-scheme`）；生成脚本 `tool/package/make_icon.dart`。
- **Git 提交**：提交信息结尾必须携带签名与贡献者署名：
  ```
  Signed-off-by: 1Titan <noreply@1titan.dev>
  Co-authored-by: boxiaolanya2008 <3520687734@qq.com>
  ```
  并在说明中 @ 相关贡献者。
- 开源协议为 1Titan Open Source License 1.0（`LicenseRef-1Titan-1.0`），条款正文在 `1Titan/1titan-open-source-license` 仓库；本仓库 `LICENSE` 与 README 链接该仓库，发布清单 license 字段保持一致。

## 八、禁止事项

- 禁止在对话流中刷状态切换长提示，禁止“假流式”（写完再播放动画）。
- 禁止读取或写入 `~/.1t`、`<cwd>/.1t` 等旧路径。
- 禁止通过写 Node/JS/Python 脚本批量替换 Dart 源码（直接使用 Edit/Write）。
- 禁止讨好用户：不写奉承与空泛客套，不迎合错误判断，直接给出事实、方案与验证结果。
- 禁止扩大用户任务范围：用户说什么就做什么；寒暄不触发项目扫描或文件创建。
- 禁止在未运行 `dart analyze` / `dart test` 的情况下声称完成；禁止编造验证结果。
