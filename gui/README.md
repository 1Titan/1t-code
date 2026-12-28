# 1t-code 桌面 GUI（Flutter）

**1t-code Desktop GUI** 是 [1t-code](../README.md) 的 Flutter/Dart 桌面端界面（包名 `one_t_code_gui`），与终端 TUI 共用同一套引擎、事件流、会话存储与配置：在 Windows 桌面里流式对话、查看思考过程与工具卡片、审批权限、管理会话与 Orchestrator 子代理。

- **自绘原生界面**：Flutter 3.50.4 stable（Windows 优先），**无 HTML / JS / WebView / 浏览器内核**，不使用 Electron/Tauri/WebView 壳。
- **Material 3 Expressive**：唯一设计系统组件包 `material_ui ^1.14.0`，组件只消费语义令牌（`ThemeExtension<AppTokens>`，来自 `gui/design/tokens.json`），支持亮 / 暗 / 跟随系统与高对比主题。
- **零第三方状态库**：仅用 Flutter 内置 `ChangeNotifier` + `ListenableBuilder` + 一个 `InheritedNotifier`；不引入 provider / riverpod / bloc / go_router / intl / markdown / url_launcher 等。
- **与 TUI 语义一致**：通过唯一端口 `infrastructure/engine_gateway.dart` 复用根包 `package:one_t_code` 的 `bootstrap()`、`Engine` 事件流、`SessionStore`、i18n；不改根包行为，不复制业务逻辑，不导入 `lib/src/tui/**`。

## 特性

- **流式对话**：文本/思考/工具参数增量实时渲染（无“先完成后动画”），自动贴底与“跳到最新”，失败消息可重试。
- **思考区与工具卡片**：可折叠思考面板（耗时/流式态）、逐行流式写入预览、diff 展示、工具状态（等待授权/运行中/成功/失败/拒绝）、自研 Markdown（代码块复制、表格降级）。
- **权限与提问**：权限请求队列（允许一次 / 始终允许 / 拒绝，含风险等级）、`AskUserQuestion` 提问弹窗、Orchestrator 子代理权限变体、破坏性操作确认（默认可取消、焦点不逃逸）。
- **斜杠命令**：18 条内置命令（`/help /clear /new /mode /model /thinking /resume /compact /stats /context /cost /todos /skills /agents /mcp /doctor /orchestrator /exit`），输入 `/` 打开补全面板，支持自定义命令与 skill 命令；展示类命令以只读信息弹窗呈现。
- **模型与会话**：顶栏模型/模式/思考强度徽章下拉切换；模型选择器拉取当前 provider 可用模型（失败可手动输入）；会话搜索、恢复、新会话、fork 与 rewind。
- **Orchestrator**：子代理卡片面板（状态、耗时、当前活动、负责文件）、待办（Todos）与上下文/用量（Stats）检查器、`Ctrl+G` 循环选中子代理查看实时进度。
- **设置与首次引导**：设置页覆盖主题/语言/模型/权限/更新等字段并校验；3 步引导页（选 provider、填模型与 API Key，或 Mock 演示模式）。
- **双语与主题**：中/英文跟随系统或手动切换（`tr('gui.*')`，zh/en 成对）；亮/暗/跟随系统/高对比主题；`disableAnimations` 与 `textScaler 2.0` 下不溢出。
- **键盘与无障碍**：全流程键盘可达、可见焦点环、Tab 顺序与视觉一致、对话框焦点陷阱与归还、语义标签与 WCAG 2.2 AA 对比度门禁（`test/theme/contrast_test.dart`）。

## 架构总览

分层与依赖方向（冻结契约，见 [架构设计](docs/design/architecture.md) §3）：

```mermaid
flowchart LR
  UI["ui（theme / shared / features）"] --> APP["application（4 个 ChangeNotifier）"]
  APP --> DOM["domain（纯 Dart 模型与格式化）"]
  APP -. "端口接口 EngineGateway / EngineBinding" .-> INF["infrastructure（engine_gateway.dart）"]
  INF --> DOM
  INF --> ROOT["package:one_t_code（根包 Engine / bootstrap / SessionStore）"]
  COMP["main.dart / app.dart（组合根）"] --> UI
  COMP --> APP
  COMP --> INF
```

| 层 | 位置 | 职责 |
| --- | --- | --- |
| domain | `lib/src/domain/` | 纯 Dart：事件契约、`TranscriptModel` 事件投影、工具摘要、格式化、斜杠命令表、设置视图、Orchestrator 视图（零 Flutter / 零 I/O） |
| infrastructure | `lib/src/infrastructure/` | 唯一允许 `import 'package:one_t_code/one_t_code.dart'` 的文件 `engine_gateway.dart`：抽象端口 `EngineGateway`/`EngineBinding`/`OrchestratorBinding` 与真实实现 `OneTEngineGateway` |
| application | `lib/src/application/` | 4 个控制器：`AppController`、`ChatController`、`SessionController`、`OrchestratorController` |
| ui | `lib/src/ui/` | `theme`（令牌/主题）、`shared`（按钮/弹窗/状态视图/Markdown/工具卡片等基元）、`features/{shell,chat,composer,dialogs,sessions,orchestrator,settings}` |
| 组合根 | `lib/main.dart`、`lib/src/app.dart` | 构造网关、绑定翻译器、注入控制器与 `AppScope` |

各目录 README 登记职责、边界、公开接口与测试命令；完整模块地图与文件契约见 [docs/design/architecture.md](docs/design/architecture.md) §4–§6，文档索引见 [docs/README.md](docs/README.md)。

ADR 位置说明：GUI 包的架构决策记录位于 `gui/docs/adr/0001-flutter-desktop-gui.md`（随包维护）；仓库根规范路径 `docs/adr/` 当前保留模板 `0000-template.md`，尚未迁移该 ADR。

## 目录结构

```text
gui/
├── lib/
│   ├── main.dart              # 组合根入口
│   └── src/
│       ├── app.dart           # OneTApp + AppScope + 路由
│       ├── l10n.dart          # tr() 翻译注入点
│       ├── domain/            # 纯 Dart 领域模型与投影
│       ├── infrastructure/    # OneTEngineGateway（根包唯一入口）
│       ├── application/       # 4 个 ChangeNotifier 控制器
│       └── ui/
│           ├── theme/         # AppTokens / AppTheme（亮/暗/高对比）
│           ├── shared/        # 通用组件（AppButton/AppDialog/MarkdownView/ToolCard…）
│           └── features/      # shell / chat / composer / dialogs / sessions / orchestrator / settings
├── test/                      # domain / application / infrastructure / shared / theme / ui / support
├── design/tokens.json         # W3C DTCG 三层设计令牌（唯一色值来源）
├── docs/                      # 设计稿、ADR、文档索引
├── windows/                   # Flutter Windows 桌面 runner
├── pubspec.yaml
└── analysis_options.yaml
```

## 环境要求

- **Flutter 3.50.4 stable**（Dart SDK 约束 `^3.14.4`；本机实测 Dart 3.14.5）。
- **Windows 桌面工具链**：Visual Studio 2022（含“使用 C++ 的桌面开发”工作负载）与 Windows 10/11 SDK；仅 Windows 构建当前受支持。
- 本目录通过本地路径依赖 `one_t_code: {path: ../}` 消费根包，无需单独发布或额外配置环境变量。

## 构建与运行

确保 Flutter 3.50.4（含 Dart 3.14.5）已安装并在 `PATH` 中；若 Flutter 解压到自定义目录，请先把该 SDK 的 `bin` 目录加入 `PATH`（例如 Git Bash 下 `export PATH="<flutter-sdk>/bin:$PATH"`，本机 SDK 位于非默认目录时可参照此写法，不要把个人路径写进脚本或文档）。

```bash
cd gui

flutter pub get                          # 拉取依赖
flutter run -d windows                   # 调试运行
flutter build windows --release          # 发布构建
# 产物：gui/build/windows/x64/runner/Release/one_t_code_gui.exe（窗口标题 1t-code）
```

质量门禁（CI 同款，见 `.github/workflows/ci.yml` 的 `gui` job；本地也可运行 `make verify-gui`）：

```bash
flutter analyze                          # 0 issues
dart format --output=none --set-exit-if-changed lib test tool
flutter test --coverage                  # 全量测试并生成 coverage/lcov.info
dart run tool/check_coverage.dart        # 覆盖率门禁：总体 ≥70%、domain+application ≥85%，未达标退出码 1
dart run tool/check_coverage.dart --self-test  # 门禁脚本自检（通过/未通过/空数据样例）
```

## 配置与数据位置

GUI **不新增数据目录**，与 TUI 完全共享：

- 用户级 `~/.1t-code`：`settings.json`（`theme`、`gui.language` 等）、`credentials.json`、`1t.md`、`skills/`、`commands/`、`agents/`、`plugins/`、`session/`、`logs/`、`worktrees/`。
- 项目级 `<cwd>/.1t-code`：`settings.json`、`settings.local.json`、`mcp.json`、`skills/`、`commands/`、`agents/`、`output-styles/`、`keybindings.json`。
- 环境变量 `ANTHROPIC_API_KEY` / `OPENAI_API_KEY` / `ONE_T_API_KEY` 始终优先；`ONE_T_HOME`（或根包 `setDataHomeOverride`）可隔离数据目录用于测试/冒烟。
- **首次启动**：未检测到用户配置且无环境变量/本地密钥时进入 3 步引导页（选择 provider、填写模型与 API Key，或选择 **Mock 演示模式** 离线体验），完成后保存并打开会话。
- **Mock 演示模式**：使用根包 `MockProvider`，不访问网络；可在引导页或设置中配置。
- 语言切换写 `settings.json` 的 `gui.language`（`auto`/`zh`/`en`）；根包 `Settings.load` 会对未知顶层键 `gui` 在 stderr 打印一次无害警告（见已知限制）。

## 键盘快捷键

| 快捷键 | 行为 |
| --- | --- |
| `Ctrl+K` | 打开命令面板（命令 / 会话 / 模型混合搜索） |
| `Ctrl+B` | 折叠/展开左侧栏（compact 打开会话抽屉） |
| `Ctrl+Shift+B` | 折叠/展开右侧检查器（medium/compact 打开检查器抽屉） |
| `Ctrl+N` | 新建会话（有消息或运行中先确认） |
| `Ctrl+,` | 打开设置页 |
| `Ctrl+G` | 循环选中 Orchestrator 子代理（无子代理时不响应） |
| `Ctrl+.` | 停止当前任务（先确认，不误杀长任务） |
| `Esc` | 逐层关闭最上层弹层/面板/抽屉；输入区关闭斜杠面板 |
| `Enter` / `Ctrl+Enter` | 发送消息（运行中不重复提交，输入法 composing 期间不发送） |
| `Shift+Enter` | 换行 |
| `Tab` / `Shift+Tab` | 按视觉顺序移动焦点；跳转链接「跳到主内容」为首次 Tab 落点 |
| `Ctrl+L` | 清空输入框（输入框聚焦时） |
| 斜杠面板 `↑` `↓` / `Enter` `Tab` / `Esc` | 移动高亮 / 确认选中 / 关闭面板 |
| 对话区 `PageUp` `PageDown` `Home` `End` | 滚动一屏 / 跳到顶部或底部（回贴底态） |
| `Ctrl+C` | 复制拖选文本（`SelectionArea`） |

## 已知限制

详见 [docs/design/architecture.md](docs/design/architecture.md) §11，摘要：

1. 语言偏好存 `settings.json` 的 `gui.language`，根包加载时 stderr 警告一次，不影响功能。
2. 子代理状态仅在 Orchestrator 模式下可见；非 Orchestrator 模式的 `Task` 子代理仅以 `info` 事件展示。
3. 不提供删除会话与发送图片附件（根包无删除 API，引擎 `images` 参数传空）。
4. 模型列表仅对实现 `ModelLister` 的 provider 可用，其余进入失败态并可手动输入模型名。
5. `MaterialApp` 未设 `supportedLocales`（无 `flutter_localizations`/`intl`），Material 组件本地化按默认 en 解析，业务文案由根包 `tr` 驱动。
6. 仅 Windows 构建受支持；macOS/Linux 平台目录未生成。
7. Windows runner 未注册 `SystemNavigator.pop()` 平台处理器，退出确认后仍可关闭窗口退出。

## 测试与覆盖率

最近实测（2026-12-28，`gui/` 全量验收）：

- `flutter analyze`：0 issues（`analysis_options.yaml` 启用 `strict-casts` 与 `unused_import`/`unused_local_variable`/`dead_code` 错误级别）。
- `dart format --output=none --set-exit-if-changed lib test tool`：退出码 0。
- `flutter test`：**499 passed**（含架构边界测试 `test/architecture_layers_test.dart` 与无障碍测试 `test/ui/a11y_test.dart`）。
- `flutter test --coverage` + `dart run tool/check_coverage.dart`：`lib/` 行覆盖 8640/9265 = **93.3%**；`domain + application` 核心层行覆盖 1521/1584 = **96.0%**；门禁阈值总体 ≥70%、核心层 ≥85%，退出码 0。Dart lcov 无分支覆盖数据（限制已登记 `docs/tech-debt.md` TD-237）。
- 测试覆盖：domain 事件投影（26 类事件迁移）、application 控制器、infrastructure 映射（临时目录隔离）、shared 组件、theme 令牌/对比度（WCAG 2.2 AA）、ui 六状态/主题/缩放/无障碍、亮暗双主题 widget 测试，全部基于 `FakeEngineGateway` 与本地夹具，不依赖真实 API Key 与外网。

## 开源协议

本项目采用 [**1Titan Open Source License 1.0（1TOSL-1.0）**](https://github.com/1Titan/1titan-open-source-license)，仓库根目录 [LICENSE](../LICENSE) 同步声明。完整条款与采用说明见协议仓库。
