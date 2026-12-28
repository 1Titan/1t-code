# 1t-code Desktop GUI 架构设计（冻结契约 v1）

> 状态：**冻结**（实现 worker 按本文创建文件，不得改名/移动；新增文件须登记到目录 README）。
> 日期：2026-12-28。基线：`main@78c958d`（1t-code v0.3.0）。GUI 包：`gui/`（pubspec name `one_t_code_gui`）。
> 配套文档：`gui/docs/design/{tokens,shell,chat,composer,dialogs,orchestrator,a11y-i18n}.md`、`gui/docs/adr/0001-flutter-desktop-gui.md`。
> 冲突裁决：分层/文件契约/i18n 命名以本文为准；界面规格以各设计稿为准；若同行设计稿与本文不一致，以本文「契约收口」条款为准。

## 1. 目标与非目标

**目标**：用 Flutter 桌面端（Windows 优先）为 1t-code 提供与 TUI 语义一致的一等桌面界面：流式对话、思考过程、工具卡片、权限确认、提问、斜杠命令、模型选择、会话恢复/fork、Orchestrator 子代理面板、设置与首次引导、中英文双语、亮/暗/跟随系统主题、键盘可达与 WCAG 2.2 AA 对比度。

**非目标**：
- 不改根包 `lib/` 的行为与 API；GUI 只通过 `package:one_t_code/one_t_code.dart` 公共入口消费引擎。
- 不实现 ACP / exec / plain 的 GUI 化；不复刻 TUI 的终端渲染（`lib/src/tui/**` 一律不导入）。
- 不支持 Web / 移动端 / macOS / Linux 构建（`windows/` 骨架保留，其他平台后续再加）。
- 不引入 `url_launcher`、`intl`、`provider`、`riverpod`、`bloc`、`go_router`、`markdown` 等第三方包；Markdown 自研、日期格式化用纯 Dart 函数、路由用 `Navigator` 2.0 以内建具名页/条件渲染完成。
- 不发送图片附件（引擎 `submit` 的 `images` 参数 GUI 传空列表；`user_message.data['images']` 仅用于展示历史）。

## 2. 技术基线（已核实锁文件）

| 项 | 版本 / 取值 | 来源 |
| --- | --- | --- |
| Flutter | 3.50.4（stable） | 本机 `flutter --version`；`gui/.metadata` |
| Dart SDK 约束 | `sdk: ^3.14.4`（`gui/pubspec.yaml`） | 根包 `pubspec.lock` 使用 Dart 3.14.5 |
| Material 组件库 | `material_ui: ^1.14.0`（锁文件 1.14.0，re-export `package:flutter/widgets.dart` + Material 3 组件，含 `SegmentedButton`、`LoadingIndicator`、`NavigationRail`、`NavigationDrawer`、`motion.dart`、`material_shapes.dart`） | `gui/pubspec.lock`、`material_ui-1.14.0/lib/material_ui.dart` |
| 本地化 | `flutter_localizations: {sdk: flutter}`（SDK 自带，非第三方；`app.dart` 的 `MaterialApp` 注册 `zh`/`en` 与 `Global*Localizations` 委派，使日期与 Material 内置文案随 `AppLanguage` 切换） | `gui/pubspec.yaml`、`gui/lib/src/app.dart` |
| 引擎依赖 | `one_t_code: {path: ../}` | 根 `pubspec.yaml` name `one_t_code`；**当前 gui/pubspec.yaml 尚未加入，实现第 1 步必须添加** |
| 状态管理 | 仅 Flutter 内置 `ChangeNotifier` + `ListenableBuilder` / `AnimatedBuilder` | 本文 §4 |
| dev 依赖 | `flutter_test`（sdk）、`flutter_lints: ^6.0.0` | 已有 |
| 移除项 | `cupertino_icons: ^1.0.8` 从 `gui/pubspec.yaml` 删除（未使用，且「除 flutter/material_ui/one_t_code 外不新增第三方依赖」；它属模板遗留） | 红线：依赖清单只保留一套设计系统组件包 |

**import 规则**：
- UI/application 层一律 `import 'package:material_ui/material_ui.dart';`，禁止 `package:flutter/material.dart`（模板已使用 material_ui；两者混用会造成同类型双份定义）。
- 仅 `infrastructure/engine_gateway.dart` 允许 `import 'package:one_t_code/one_t_code.dart';`。
- `dart:io` 只允许出现在 `infrastructure/`；`domain/` 只允许 `dart:core` / `dart:math` / `dart:convert` 等纯计算库（不 import `dart:io`、不 import Flutter）。

**pubspec 目标形态**（实现第 1 步修改）：

```yaml
dependencies:
  flutter:
    sdk: flutter
  material_ui: ^1.14.0
  one_t_code:
    path: ../
dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^6.0.0
```

`analysis_options.yaml`：保留 `include: package:flutter_lints/flutter.yaml`，不得关闭任何规则；`analyzer.language` 不放松类型。

## 3. 分层与依赖方向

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

**硬规则**（等价于 Q2.3 / Q2.5，由 `gui/test/architecture_layers_test.dart` 以源码扫描在 `flutter test` 中强制，退出码非 0 即失败）：

| 来源 | 允许 import | 禁止 import |
| --- | --- | --- |
| `domain/**` | 同层文件、`dart:core`/`dart:math`/`dart:collection`/`dart:convert` | 任何 `package:*`（含 `flutter`、`material_ui`、`one_t_code`）、`infrastructure`、`application`、`ui`、`dart:io` |
| `application/**` | `package:flutter/foundation.dart`（仅 `ChangeNotifier`）、`domain/**`（经 `domain/domain.dart`）、`infrastructure/engine_gateway.dart`（**仅端口**：`EngineGateway`/`EngineBinding`/`OrchestratorBinding` 及其请求/摘要 DTO） | `OneTEngineGateway`、`package:one_t_code`、`package:material_ui`、`dart:io`、`ui/**`、`infrastructure` 其他文件 |
| `infrastructure/**` | `package:one_t_code/one_t_code.dart`、`domain/**`、`dart:*` | `application/**`、`ui/**` |
| `ui/theme/**`、`ui/shared/**` | `material_ui`、`domain/**`、`ui/theme/**`、`ui/shared/**`、`l10n.dart` | `application/**`（纯表现基元不读 controller）、`infrastructure/**`、`package:one_t_code` |
| `ui/features/**` | `material_ui`、`application/**`、`domain/**`、`ui/theme/**`、`ui/shared/**`、`l10n.dart`、其他 feature 的公开 widget 文件（仅 `shell` 组合层需要） | `infrastructure/**`、`package:one_t_code`、任何 feature 的私有 `_` 符号 |
| `main.dart` / `app.dart` | 全部（组合根，唯一允许 new `OneTEngineGateway`、绑定 `l10n` 翻译器的地方） | — |

**端口例外说明**：协调者冻结 `EngineGateway` 抽象接口与 `OneTEngineGateway` 同处 `infrastructure/engine_gateway.dart`。为满足 `ui → application → domain ← infrastructure`，本契约规定：`application` 只依赖该文件中声明的**抽象端口与 DTO**，不得引用 `OneTEngineGateway`、`package:one_t_code` 类型或 `dart:io`；`OneTEngineGateway` 只由组合根 `main.dart` 构造并注入 `AppController`。端口签名只使用 `domain/` 类型与端口自身 DTO，不泄漏根包类型。若 `engine_gateway.dart` 有效代码超过 400 行，只允许用同库 `part 'engine_gateway_<主题>.dart';` 拆分（part 文件不写 import，因此「唯一 import `package:one_t_code` 的文件」仍成立），每个 part ≤ 400 行。

**模块公开入口（Q2.2）**：每个目录一个桶文件，跨目录只从桶文件导入：
- `lib/src/domain/domain.dart`
- `lib/src/application/application.dart`
- `lib/src/infrastructure/infrastructure.dart`
- `lib/src/ui/theme/theme.dart`
- `lib/src/ui/shared/shared.dart`
- `lib/src/l10n.dart`（ui 翻译入口，见 §10）

`ui/features/*` 不设桶文件：`shell/app_shell.dart` 作为组合层直接 import 各 feature 的公开 widget 文件；feature 之间不得互相 import（除 `shell`）。

**禁止全局可变状态（Q2.9）**：除组合根启动时的一次性绑定（`l10n.bindTranslator`、`WidgetsFlutterBinding.ensureInitialized`）外，不定义顶层可变变量、单例 service locator。控制器全部经构造函数注入，widget 通过 `InheritedNotifier`（`AppScope`，定义在 `app.dart`）读取。

## 4. 冻结的目录与文件契约

```text
gui/lib/
├── main.dart                        组合根：WidgetsFlutterBinding；构造 OneTEngineGateway；bindTranslator；runApp(OneTApp(...))
└── src/
    ├── app.dart                     OneTApp(MaterialApp) + AppScope(InheritedNotifier) + 路由（home: 按 AppController 状态切 AppShell/OnboardingScreen/SettingsPage）
    ├── l10n.dart                    翻译函数注入点：bindTranslator(Translator)、tr(key, {vars})
    ├── domain/
    │   ├── domain.dart
    │   ├── engine_contract.dart     EngineEventView / EngineEventTypes / EngineSessionSnapshot / TokenUsageView / TodoView / PermissionAnswer / PermissionModeOption / ThinkingOption / RiskLevel / InfoKind / InfoSection / InfoReport
    │   ├── transcript_item.dart     sealed TranscriptItem + ChatImage/ToolDiff/ToolStatus/InfoTone 及全部子类
    │   ├── transcript_model.dart    TranscriptModel（纯 Dart：apply / replay / seedFromMessages / items / todos / usage / cost / pendingPermissionIds / revision / running）
    │   ├── tool_summary.dart        工具摘要纯函数（移植自 tui/transcript.dart）：toolSummary / partialToolSummary / extractPartialJsonString
    │   ├── format.dart              formatTokens / formatCost / formatDuration / formatRelativeTime / formatAbsoluteTime / formatPercent / formatCount / redactSecrets / maskSecret / truncate
    │   ├── slash_commands.dart      SlashCommand + kBuiltinSlashCommands + findSlashCommand + filterSlashCommands
    │   ├── settings_view.dart       AppThemeMode / AppLanguage / GuiSettings / GuiSettingsPatch / GuiSettingsDraft / validateGuiSettings
    │   ├── orchestrator_view.dart   AgentStatus / AgentActivity / AgentCardView / OrchestratorView
    │   └── README.md
    ├── infrastructure/
    │   ├── infrastructure.dart
    │   ├── engine_gateway.dart      抽象端口 EngineGateway / EngineBinding / OrchestratorBinding + DTO（OpenSessionRequest/PermissionRequestView/AskUserPrompt/AskUserKind/SessionSummary/ModelOption/CustomCommandInfo/CredentialStatus）+ OneTEngineGateway 真实实现
    │   ├── engine_gateway_*.dart    （可选 part 文件，仅当单文件超 400 行时按主题拆分）
    │   └── README.md
    ├── application/
    │   ├── application.dart
    │   ├── app_controller.dart      AppController：组合根下游，bundle/binding 生命周期、主题/语言持久化、导航与外壳 UI 状态（侧栏/inspector）、引导判定
    │   ├── chat_controller.dart     ChatController：submit/cancel/answerPermission/answerQuestion/setMode/setModel/setThinkingLevel/compact、斜杠命令分派、事件投影、权限队列、提问队列、运行状态、对话框意图
    │   ├── session_controller.dart  SessionController：会话列表/搜索/新建/切换/fork 请求
    │   ├── orchestrator_controller.dart OrchestratorController：子代理卡片视图、选中、循环切换、退出
    │   └── README.md
    └── ui/
        ├── README.md
        ├── theme/
        │   ├── theme.dart
        │   ├── app_tokens.dart      AppTokens（ThemeExtension<AppTokens>）亮/暗/高对比三套语义令牌 + 间距/圆角/字号/动效/断点常量
        │   ├── app_theme.dart       AppTheme.light()/dark()/highContrastLight()/highContrastDark()（ThemeData，消费 AppTokens，不写死色值）
        │   └── README.md
        ├── shared/
        │   ├── shared.dart
        │   ├── app_button.dart      AppButton（variant/size/tone/loading/disabled）
        │   ├── app_dialog.dart      AppDialog 外壳 + ConfirmDialog（焦点约束、Esc、动词按钮）
        │   ├── status_badge.dart    StatusBadge（tone/icon/label/onTap）
        │   ├── surface_card.dart    SurfaceCard
        │   ├── state_views.dart     LoadingState（300ms 延迟+骨架）/ EmptyState / ErrorState / PartialFailureBanner
        │   ├── focus_ring.dart      FocusRing / FocusableAction
        │   ├── code_block.dart      CodeBlock（语言标签+复制）
        │   ├── markdown_view.dart   MarkdownView（自研解析：标题/粗斜体/行内代码/围栏代码/列表/引用/链接文本/表格降级；流式未闭合代码块）
        │   ├── tool_card.dart       ToolCard（接收 domain ToolItem）
        │   └── README.md
        └── features/
            ├── README.md
            ├── shell/
            │   ├── app_shell.dart        AppShell（尺寸类、三栏布局、全局 Shortcuts/Actions、弹层挂载、六状态）
            │   ├── sidebar_nav.dart      SidebarNav（expanded 侧栏 / rail / compact 底部导航）
            │   ├── top_bar.dart          TopBar（标题、模型/模式/思考徽章、子代理标签、停止）
            │   ├── inspector_panel.dart  InspectorPanel（子代理/待办/用量三 Tab）
            │   ├── command_palette.dart  CommandPaletteOverlay（Ctrl+K）
            │   └── README.md
            ├── chat/
            │   ├── chat_view.dart        ChatView（滚动、自动贴底、跳到最新、键盘滚动）
            │   ├── message_tile.dart     MessageTile（user/assistant/info/error）
            │   ├── thinking_panel.dart   ThinkingPanel
            │   └── README.md
            ├── composer/
            │   ├── composer_bar.dart     ComposerBar（TextEditingController/FocusNode、发送/停止、IME composing、错误内联）
            │   ├── slash_palette.dart    SlashPalette
            │   ├── thinking_selector.dart ThinkingSelector
            │   └── README.md
            ├── sessions/
            │   ├── session_drawer.dart   SessionDrawer（medium/compact 复用 SidebarNav）
            │   └── README.md
            ├── orchestrator/
            │   ├── orchestrator_panel.dart OrchestratorPanel + TodosPanel + StatsPanel（同一 feature 内三个公开 widget，读 OrchestratorView/AgentCardView/TodoView/UsageView）
            │   └── README.md
            ├── dialogs/
            │   ├── permission_dialog.dart      PermissionDialog
            │   ├── question_dialog.dart        QuestionDialog（含子代理权限变体）
            │   ├── info_dialog.dart            InfoDialog（/help /stats /context /cost /todos /skills /agents /mcp /doctor /permissions）
            │   ├── model_picker_dialog.dart    ModelPickerDialog
            │   ├── resume_picker_dialog.dart   ResumePickerDialog
            │   ├── onboarding_screen.dart      OnboardingScreen（3 步 Stepper）
            │   └── README.md
            └── settings/
                ├── settings_page.dart  SettingsPage
                └── README.md
```

**与协调者清单的增量（冻结，不改变既有文件名）**：新增 `lib/src/l10n.dart`、`domain/engine_contract.dart`、`domain/tool_summary.dart`、`domain/orchestrator_view.dart`、`ui/shared/app_dialog.dart`、`ui/shared/focus_ring.dart`、`ui/features/shell/command_palette.dart`、`ui/features/dialogs/resume_picker_dialog.dart`。理由：同行设计稿（`chat.md` §1、`dialogs.md` §0/§5、`shell.md` §3/§7）已引用这些职责；拆分后单文件导出符号与行数满足 §8 阈值。

**目录 README（Q2.10）**：`domain/`、`infrastructure/`、`application/`、`ui/`、`ui/theme/`、`ui/shared/`、`ui/features/` 及每个 feature 目录必须有 `README.md`，固定五段：职责、边界（可/不可依赖）、公开接口（文件→符号）、运行与测试命令（`cd gui && flutter analyze && flutter test`）。

## 5. 核心契约

### 5.1 domain（纯 Dart，零 Flutter）

**`engine_contract.dart`**
```dart
final class EngineEventView {
  const EngineEventView({required this.seq, required this.type, required this.data, required this.at});
  final int seq; final String type; final Map<String, dynamic> data; final DateTime at;
}

abstract final class EngineEventTypes { /* 27 个常量，与根包 lib/src/core/events.dart EventTypes 逐字一致：
  sessionStarted, userMessage, turnStarted, assistantDelta, thinkingDelta, assistantMessage,
  toolCall, toolInputDelta, toolProgress, permissionRequested, permissionDecided, toolResult,
  contextCompacted, checkpoint, modeChanged, modelChanged, thinkingLevelChanged, todoUpdated,
  error, cancelled, turnCompleted, sessionForked, rewound, info, taskStarted, taskCompleted */ }

enum RiskLevel { low, medium, high }
enum PermissionModeOption { defaultMode, acceptEdits, auto, plan, bypassPermissions } // label/parse/next
enum ThinkingOption { off, low, medium, high, max }                                      // label/effort/budgetTokens
final class TokenUsageView { int inputTokens; int outputTokens; int cacheReadTokens; int cacheWriteTokens; int get total; }
final class TodoView { String content; String status; String? activeForm; }
final class EngineSessionSnapshot {
  String sessionId; String cwd; String model; String provider; PermissionModeOption mode;
  ThinkingOption thinkingLevel; List<TodoView> todos; TokenUsageView usage; double cost;
  int compactionCount; bool running;
}
final class PermissionAnswer { String id; bool allow; bool always; }
enum InfoKind { help, stats, context, cost, todos, skills, agents, mcp, doctor, permissions }
final class InfoSection { String? heading; List<String> lines; }
final class InfoReport { InfoKind kind; String titleKey; List<InfoSection> sections; }
```

**`transcript_item.dart`**（与 `chat.md` §1 一致）
- `sealed class TranscriptItem { String get key; }`
- 子类：`UserItem(text, ChatImage images, at)`、`AssistantItem(text, isStreaming, thinking?)`、`ThinkingItem(text, isStreaming, duration?)`、`ToolItem(id, name, summary, input, status, output, durationMs, diff?, progressLine?, progressTotal?, rawInput, streamIndex?)`、`InfoItem(text, tone)`、`ErrorItem(message, canRetry)`。
- 配套：`ToolStatus { pending, running, success, error, denied }`、`ToolDiff { oldText, newText, isNewFile }`、`InfoTone { neutral, info, success, warning }`、`ChatImage { mediaType, dataBase64, name? }`。

**`transcript_model.dart`**（契约收口）
- `TranscriptModel` 是**纯 Dart 类**（不 `extends ChangeNotifier`，不 import Flutter）；`chat.md` 中「ChangeNotifier」由 `ChatController` 承担：controller 每次 `apply` 后 `notifyListeners()`，流式增量按微任务合并（同一事件循环内多次 `apply` 只通知一次）。
- 字段：`List<TranscriptItem> items`（不可变视图）、`bool running`、`int revision`、`List<TodoView> todos`、`TokenUsageView usage`、`double cost`、`Set<String> pendingPermissionIds`、`PermissionModeOption mode`、`ThinkingOption thinkingLevel`、`String? model`、`String? sessionId`、`String? cwd`、`String? provider`、`int compactionCount`、`String? lastError`。
- 方法：`void apply(EngineEventView event)`（事件→状态迁移表严格照 `chat.md` §2；与 `lib/src/tui/transcript.dart` 语义一致）、`void replay(Iterable<EngineEventView> events)`（清空后按顺序重放，用于恢复/fork；等价实现 `chat.md` 的 `seedFromMessages`，但只消费纯 Dart 的 `EngineEventView`）、`void clear()`。
- 权限拒绝终态：`permission_decided(allow=false)` 把匹配 `ToolItem` 置 `denied`，后续 `tool_result` 只回填 `output` 不改状态。

**`tool_summary.dart`**：`toolSummary(name, input)`、`partialToolSummary(name, rawInput)`、`extractPartialJsonString(raw)`，行为对照根包 `lib/src/tui/transcript.dart` 的 `toolSummary`；测试用同一组样例交叉断言。

**`format.dart`**（纯函数，全部无 I/O）：
`formatTokens(int)`（`12.3k`）、`formatCost(double)`（`$0.0123`）、`formatDuration(int ms)`（`0.8s`/`1m 05s`）、`formatRelativeTime(DateTime, {DateTime? now})`、`formatAbsoluteTime(DateTime)`（`YYYY-MM-DD HH:mm`）、`formatPercent(double)`、`formatCount(int)`、`redactSecrets(Object value)`（键名匹配 `key|token|secret|password|authorization|cookie` 递归替换 `••••••`）、`maskSecret(String)`（`abcd…wxyz`）、`truncate(String, int)`。

**`slash_commands.dart`**：
```dart
final class SlashCommand {
  final String id;              // 不含斜杠，如 'mode'
  final String descriptionKey;  // 'gui.cmd.mode'
  final String? usageKey;       // 'gui.cmd.mode.usage'（可选参数提示）
  final bool needsArg;          // true：无参数执行时报错/弹菜单由 controller 决定
  final bool runsWhileBusy;     // 运行中是否可用（help/stats/context/cost/todos/mode/model/thinking 为 true）
}
const List<SlashCommand> kBuiltinSlashCommands = [ help, clear, new, mode, model, thinking, resume, compact, stats, context, cost, todos, skills, agents, mcp, doctor, orchestrator, exit ];
SlashCommand? findSlashCommand(String id);
List<SlashCommand> filterSlashCommands(String query); // 前缀/子串匹配 id 与描述 key
```
斜杠语义以 `composer.md` §3 为准：`/mode` `/model` `/thinking` `/resume` 无参数打开弹层，有参数直接切换；未知 `/xxx` 先查自定义命令/skill 命令再报错；`/orchestrator` 需要愿望。

**`settings_view.dart`**：
```dart
enum AppThemeMode { system, light, dark }       // 映射 Settings.theme: 'auto' | 'light' | 'dark'
enum AppLanguage { system, zh, en }             // 映射 gui.language: 'auto' | 'zh' | 'en'
final class GuiSettings { /* 与 root Settings 真实字段一一对应：
  theme, language, provider, model, baseUrl, apiKeyEnv, permissionMode, maxTurns,
  autoCompact, compactThreshold, sandbox, allowPrivateFetch, allowedDirs, updateUrl,
  outputStyle, searchUrl, loadedFrom（只读展示） */ }
final class GuiSettingsPatch { /* 上述可写字段的可空补丁，toJson() → Settings.saveUserSettings 兼容的 JSON */ }
final class GuiSettingsDraft { /* 设置页表单原始字符串值，toPatch() 产出 GuiSettingsPatch */ }
Map<String, String> validateGuiSettings(GuiSettingsDraft draft); // 字段名 → 错误 key（'gui.settings.fieldUrl' 等）
```

**`orchestrator_view.dart`**（与 `orchestrator.md` §2 对齐）：
```dart
enum AgentStatus { queued, working, waitingPermission, done, error, cancelled }
final class AgentActivity { String kicker; String detail; String? activeTool; }
final class AgentCardView {
  String agentId; int index; String name; String role; AgentStatus status;
  int? durationMs; int? startedAtMs; AgentActivity activity;
  List<String> files; String taskPromptPreview; String? errorMessage; bool isSelected;
}
final class OrchestratorView {
  bool active; String wish; PermissionModeOption permissionMode;
  List<AgentCardView> agents; String? selectedAgentId; String? batchSummary;
  AgentCardView? get selected; // selectedAgentId == null 表示主会话卡片
}
```

### 5.2 infrastructure / 端口契约（`engine_gateway.dart`）

DTO（端口自有的数据记录，application 可引用；全部用 domain 类型，不暴露根包类型）：
```dart
enum AskUserKind { question, subagentPermission }
final class PermissionRequestView { String id; String tool; String target; String reason; RiskLevel risk; Map<String, dynamic> input; String? modelNote; }
final class AskUserPrompt { String id; String question; List<String>? options; bool allowCustom; AskUserKind kind; }
final class SessionSummary { String sessionId; String title; String cwd; String model; String provider; DateTime createdAt; DateTime updatedAt; int eventCount; }
final class ModelOption { String id; String label; }
final class CustomCommandInfo { String name; String description; bool isSkill; }
final class CredentialStatus { String envName; bool fromEnvironment; bool fromLocalStore; }
final class OpenSessionRequest {
  String cwd; String? resumeSessionId; String? modelOverride; PermissionModeOption? modeOverride;
  bool loadMcp; Future<String?> Function(AskUserPrompt prompt)? askUser;
  void Function(String message)? onStatus;
}
```

端口接口：
```dart
abstract interface class EngineGateway {
  Future<GuiSettings> loadSettings(String cwd);
  Future<void> saveSettings(GuiSettingsPatch patch);          // Settings.saveUserSettings
  Future<void> saveTheme(AppThemeMode theme);                 // {'theme': 'auto'|'light'|'dark'}
  Future<AppLanguage> loadLanguage();                         // settings.json 的 gui.language，缺省 system
  Future<void> saveLanguage(AppLanguage language);            // {'gui': {'language': 'auto'|'zh'|'en'}}
  Future<bool> needsOnboarding(String cwd);                   // 无用户配置且无环境变量/本地密钥（对齐 bin/1t.dart 触发条件）
  Future<CredentialStatus> credentialStatus(String envName);
  Future<void> saveCredential(String envName, String value);  // CredentialStore.save
  Future<List<SessionSummary>> listSessions({required String cwd, String? query});
  Future<List<ModelOption>> listModels();                     // listModelsForProvider(当前 provider)，失败抛 GatewayException
  Future<EngineBinding> openSession(OpenSessionRequest request); // bootstrap()；resume 时 replay 历史
  void setLanguage(AppLanguage language);                     // I18n.setOverride('zh'|'en'|null)
  String translate(String key, {Map<String, String>? vars});  // I18n.t / tr
  Future<void> dispose();
}

abstract interface class EngineBinding {
  String get sessionId;
  Stream<EngineEventView> get events;               // 广播流，转发自 engine.events
  EngineSessionSnapshot get snapshot;               // 来自 engine.state
  List<EngineEventView> get history;                // store.loadEvents()
  Future<void> submit(String text);
  void cancel();
  void answerPermission(PermissionAnswer answer);   // engine.answerPermission(allow, always: always, id: id)
  Future<void> setMode(PermissionModeOption mode);
  Future<void> setModel(String model);
  Future<void> setThinkingLevel(ThinkingOption level);
  Future<void> compact();
  Future<String> fork({int? upToSeq});              // store.fork() → 新 sessionId（调用方随后 openSession(resumeSessionId: 新 id)）
  Future<void> rewindTo(int seq);                   // store.rewindTo(seq)（调用方随后以同一 sessionId 重新 openSession）
  Future<List<ModelOption>> listModels();
  Future<List<CustomCommandInfo>> customCommands();       // bundle.commands + skills 命令
  Future<String?> expandCommand(String name, String args); // custom.expand / skill.composeMessage，未命中返回 null
  Future<InfoReport> buildInfoReport(InfoKind kind);       // 由 bundle/snapshot 生成弹窗文本（只读）
  Future<OrchestratorBinding?> startOrchestrator(String wish);
  Future<void> dispose();                           // bundle.dispose() + 取消订阅
}

abstract interface class OrchestratorBinding {
  Stream<void> get updates;                         // 转发 manager.updates
  OrchestratorView get snapshot;                    // 把 OrchestratorAgent 映射为 AgentCardView（含子代理 transcript 增量）
  void setWish(String wish);
  Future<void> exit();                              // 移除 DispatchTasks、清 extraSystemPrompt、dispose manager
  Future<void> dispose();
}
```

`OneTEngineGateway` 行为要点（全部只在 `engine_gateway.dart` 实现）：
- 构造：`OneTEngineGateway({String? cwd, MockProvider? mock})`；`cwd` 默认 `Directory.current.path`。`bootstrap()` 的 `onStatus` 透传给 `ChatController` 的连接状态/部分失败提示；`askUser` 回调把根包 `(question, options)` 转为 `AskUserPrompt` 并交给当前 `OpenSessionRequest.askUser`（由 `ChatController` 排队，`QuestionDialog` 展示；`orchestrator` 的子代理权限询问文本/选项按 `orchestrator.md` §1 识别为 `AskUserKind.subagentPermission`）。
- `openSession`：`bootstrap(cwd:, resumeSessionId:, modelOverride:, modeOverride:, settings: await Settings.load(cwd), loadMcp: request.loadMcp, askUser:, onStatus:)`；resume 时 `binding.history` 即 `store.loadEvents()`，由 `ChatController` 调 `transcript.replay(history)` 重建，不再重复触发 `engine.events`（`bootstrap` 在 resume 时先 `restoreFrom` 再 `start`，启动事件通过流到达）。
- `startOrchestrator(wish)`：新建 `OrchestratorManager(mainEngine: engine, wish: wish)`；`engine.options.tools.register(manager.dispatchTool)`；`engine.setExtraSystemPrompt(manager.systemPrompt)`；若无 `DispatchTasks` 规则则 `permissions.addSessionAllow('DispatchTasks', '*')`；订阅 `manager.updates` 生成 `OrchestratorView` 并在子代理 `events` 追加时增量消费（映射规则见 `orchestrator.md` §2-§3；`AgentCardView.durationMs` 对 `working` 状态由 controller 侧计时刷新）。
- `buildInfoReport`：用 `bundle.engine.state`、`bundle.commands/skills/mcp/permissions/sandbox`、`bundle.settings` 与对应 TUI 逻辑同源的文本生成 `InfoReport`，供 `InfoDialog` 只读渲染。
- `updateMemory`：由 `bootstrap` 内部 `onTurnComplete` 自动完成，网关不重复调用、不新增手动入口。
- `GatewayException { String message; String? detail; }`：统一端口错误（根包 `HarnessError` 在网关边界转换，保留 `userMessage()` 文本，不含堆栈）。

### 5.3 application 控制器

所有 controller `extends ChangeNotifier`，只 import `package:flutter/foundation.dart`；不持有 `BuildContext`；异步方法捕获 `GatewayException`/`Object` 并转为界面可读错误状态，不吞错。

**`AppController`**（组合根下游，持有 gateway 与当前 binding）
- 状态：`String cwd`、`AppThemeMode themeMode`、`AppLanguage language`、`AppNav nav`（`AppNav { chat, onboarding, settings }`）、`bool isBooting`、`String? bootError`、`bool needsOnboarding`、`bool sidebarCollapsed`、`bool inspectorCollapsed`、`InspectorTab inspectorTab`（`agents | todos | stats`）、`GuiSettings? settings`、`ChatController chat`、`SessionController sessions`、`OrchestratorController orchestrator`、`EngineBinding? get binding`、`bool isDisposed`。
- 方法：`Future<void> initialize()`（load settings → theme/language/translate 绑定 → needsOnboarding 判定 → `openSession`）、`Future<void> setThemeMode(AppThemeMode)`、`Future<void> setLanguage(AppLanguage)`（写盘 + `gateway.setLanguage` + notify）、`void setNav(AppNav)`、`void toggleSidebar()`、`void toggleInspector()`、`void setInspectorTab(InspectorTab)`、`Future<void> switchSession(String? sessionId, {String? modelOverride})`、`Future<void> newSession()`、`Future<void> forkCurrent()`、`Future<void> rewindTo(int seq)`、`Future<void> completeOnboarding()`（保存后 `reopen`）、`Future<void> reloadSettings()`、`Future<void> retryBootstrap()`、`Future<void> saveSettings(GuiSettingsPatch)`、`Future<void> dispose()`。
- 实现 `ChatHost`（供 `ChatController` 执行 `/new /resume /orchestrator /exit` 等跨会话动作）：`newSession()`、`switchSession(id)`、`startOrchestrator(wish)`、`requestQuit()`、`openSessionPicker(query)`。
- 生命周期：`dispose()` 顺序 `orchestrator.detach()` → `chat.detach()` → `binding.dispose()` → `gateway.dispose()` → `super.dispose()`；`initialize()` 与 `switchSession` 串行（内部 Future 链），避免并发 `bootstrap`。

**`ChatController`**（`extends ChangeNotifier implements ChatHost 调用方`，构造 `ChatController({required EngineBinding binding, required ChatHost host, OrchestratorController? orchestrator, String? sessionCwd})`）
- 状态：`TranscriptModel transcript`、`bool isRunning`、`EngineSessionSnapshot snapshot`、`List<PermissionRequestView> permissionQueue`（首个为当前展示，串行）、`List<AskUserPrompt> questionQueue`、`ChatDialogRequest? dialogRequest`（`takeDialogRequest()` 取走并清空）、`String? connectionStatus`、`List<String> partialFailures`（MCP 警告等）、`String? lastCommandError`、`bool isCompacting`、`String? draft`（可选：草稿由 ComposerBar 持有，controller 不强制）。
- 事件订阅：`binding.events.listen(_onEvent)`；`_onEvent` 顺序：`transcript.apply(event)` → 更新 `isRunning`/snapshot 相关字段 → `permission_requested` 入 `permissionQueue`（同时在 transcript 中保留 pendingPermissionIds）→ `permission_decided` 出队 → 微任务合并 `notifyListeners()`。`attach(binding)`/`detach()` 供 `AppController` 在切换会话时调用；`replay(history)` 在 attach 时执行。
- 方法：`Future<void> submit(String text)`（空文本/纯空白直接忽略；`transcript` 乐观追加由引擎 `user_message` 事件完成，不重复添加）、`void cancel()`、`Future<void> answerPermission(String id, bool allow, {bool always = false})`（出队、`binding.answerPermission`、错误保留并暴露 `permissionError`）、`void answerQuestion(String id, String? answer)`（完成 `Completer<String?>`）、`Future<void> setMode(PermissionModeOption)`、`Future<void> setModel(String)`、`Future<void> setThinkingLevel(ThinkingOption)`、`Future<void> compact()`、`Future<void> clearTranscript()`、`Future<SlashCommandResult> executeSlashCommand(String input)`（解析 `/cmd args`；内置命令按 `composer.md` §3 分派；未知命令查 `binding.customCommands()`/`expandCommand()` → 命中则 `submit(expanded)`；否则 `lastCommandError` 文案 key）、`Future<InfoReport> loadInfoReport(InfoKind)`、`Future<List<ModelOption>> loadModels()`（调 `binding.listModels()`，失败抛 `GatewayException` 供 `ModelPickerDialog` 展示）、`Future<void> startOrchestrator(String wish)`、`void requestDialog(ChatDialogRequest)`、`ChatDialogRequest? takeDialogRequest()`、`void dismissPartialFailure(String)`。
- `ChatDialogKind`：`help, stats, context, cost, todos, skills, agents, mcp, doctor, permissions, modelPicker, sessionPicker, modeMenu, thinkingSelector, quitConfirm, clearConfirm`。

**`SessionController`**（`SessionController({required EngineGateway gateway, required String cwd, required Future<void> Function(String sessionId) onOpen})`）
- 状态：`List<SessionSummary> items`、`String? activeSessionId`、`String query`、`bool isLoading`、`String? error`、`bool isSwitching`、`String? switchingTo`。
- 方法：`Future<void> refresh({String? query})`（`gateway.listSessions(cwd:, query:)`）、`void setQuery(String)`（防抖 200ms 后 refresh）、`Future<void> open(SessionSummary)`（调 `onOpen`，切中维护 `isSwitching`）、`Future<void> createNew()`（由 `AppController` 注入或 `onOpen` 空串约定：约定 `onOpen('')` 表示新建；实现更清晰：构造改为 `SessionController({required EngineGateway gateway, required String cwd, required SessionHost host})`，`SessionHost { Future<void> openSession(String id); Future<void> newSession(); }`，由 `AppController` 实现）。
- fork 不在 `SessionController` 直接执行：`AppController.forkCurrent()` 调 `binding.fork()` 后 `openSession(resumeSessionId: 新 id)` 并 `sessions.refresh()`。

**`OrchestratorController`**（`OrchestratorController({OrchestratorBinding? binding})`，`attach(binding)`/`detach()`）
- 状态：`OrchestratorView view`（默认 `active=false, agents: [], selectedAgentId: null`）、`String? selectedAgentId`、`Timer?` 计时器（仅当存在 `working` 卡片时 250ms 刷新 `durationMs`）、订阅节流 100ms（状态迁移事件立即刷新）。
- 方法：`Future<void> start(String wish)`（调 `binding.startOrchestrator(wish)` 后 `attach`）、`void selectAgent(String? id)`（`null` 选回主会话）、`void cycleSelection()`、`Future<void> exit()`、`Future<void> dispose()`。视图映射（`queued/working/waitingPermission/done/error/cancelled`、activity、files）按 `orchestrator.md` §2-§3。

### 5.4 ui/theme 与 ui/shared

- `app_tokens.dart`：`AppTokens extends ThemeExtension<AppTokens>`，令牌名取自 `gui/design/tokens.json` 的 semantic/component 层（`surface`、`surfaceRaised`、`text`、`textMuted`、`border`、`primary`、`success`、`warning`、`danger`、`info` 及 weak 背景、`focusRing`、`space1..12`、`radiusSm/Md/Lg/Full`、`textXs..3xl`、`durationFast/Base/Slow`、`easeStandard/Emphasized`、`breakpointSm/Md/Lg/Xl`）。提供 `AppTokens.light` / `AppTokens.dark` / `AppTokens.highContrastLight` / `AppTokens.highContrastDark` 与 `BuildContext.tokens` 扩展。**不直接暴露 primitive 色值**（红线 2）；`app_tokens.dart` 是唯一持有最终色值的文件，数值从 `gui/design/tokens.json` 换算（OKLCH→sRGB hex 的换算结果需与 `tokens.md` 的表格一致，由 `test/theme/tokens_test.dart` 对照）。
- `app_theme.dart`：`AppTheme.light()`/`dark()`/`highContrastLight()`/`highContrastDark()` 返回 `ThemeData(useMaterial3: true, colorScheme: ..., textTheme: ..., extensions: [AppTokens.x])`；`AppTheme.themeFor(AppThemeMode, Brightness, {bool highContrast})`。组件主题（按钮/输入/对话框/滚动条/焦点）全部用令牌构造；`highContrast` 来自 `MediaQuery.highContrastOf(context)`。
- `shared/` 组件 API 语义化（红线 4，禁止暴露 `Color`/像素参数）：`AppButton({required String label, AppButtonVariant variant = primary, AppButtonSize size = medium, IconData? icon, bool loading = false, VoidCallback? onPressed})`、`StatusBadge({required String label, BadgeTone tone, IconData? icon, VoidCallback? onTap})`、`SurfaceCard({Widget child, EdgeInsets? padding, bool selected})`、`StateViews`（`LoadingState(delay: 300ms, skeleton:)`、`EmptyState(icon,title,body,primaryAction,secondaryAction)`、`ErrorState(title,message,detail?,onRetry,secondaryAction)`、`PartialFailureBanner(items,onRetry,onDismiss)`）、`FocusRing(child)`、`CodeBlock(code, language?, onCopy?)`、`MarkdownView(markdown, {bool isStreaming})`、`ToolCard(item: ToolItem, onCopy?)`、`AppDialog/ConfirmDialog`。
- 每个组件文件导出符号 ≤ 15、有效代码 ≤ 400 行（组件 build ≤ 200 行）；过长时把子部件拆到同 feature 的私有 `_` 文件（登记 README）。

### 5.5 ui/features 职责一览

| 文件 | 公开符号 | 数据来源（只读） | 回调（写） |
| --- | --- | --- | --- |
| `shell/app_shell.dart` | `AppShell` | `AppController`（themeMode/nav/sidebar/inspector/breakpoint 由 LayoutBuilder 计算；六状态） | 全局 Shortcuts（Ctrl+K/B/Shift+B/N/,/G/.)、弹层路由（权限/提问/对话框队列） |
| `shell/sidebar_nav.dart` | `SidebarNav` | `SessionController.items/activeSessionId`、`ChatController` todos/usage/connection、`AppController.themeMode` | `AppController.newSession/setNav/toggleTheme/openSessions` |
| `shell/top_bar.dart` | `TopBar` | snapshot 的 model/mode/thinking、`OrchestratorController.view` | 打开 model/mode/thinking 选择器、停止、选子代理 |
| `shell/inspector_panel.dart` | `InspectorPanel` | `OrchestratorController`、`ChatController` todos/usage | Tab 切换、选子代理、重试/关闭告警 |
| `shell/command_palette.dart` | `CommandPaletteOverlay` | 内置/自定义命令、会话、模型 | 执行命令/切会话/切模型 |
| `chat/chat_view.dart` | `ChatView` | `ChatController.transcript`、`isRunning` | 跳到最新、滚动、`onRetry` |
| `chat/message_tile.dart` | `MessageTile` | `TranscriptItem` 子类 | 复制、重试 |
| `chat/thinking_panel.dart` | `ThinkingPanel` | `ThinkingItem` | 展开/折叠 |
| `composer/composer_bar.dart` | `ComposerBar` | `isRunning`、`disabled`、`placeholderKey` | `onSubmit`、`onCancel`、`onOpenPalette` |
| `composer/slash_palette.dart` | `SlashPalette` | `filterSlashCommands` + 自定义命令 | `onSelected` |
| `composer/thinking_selector.dart` | `ThinkingSelector` | `ThinkingOption` | `onSelected(ThinkingOption)` |
| `sessions/session_drawer.dart` | `SessionDrawer` | `SessionController` | 复用 `SidebarNav` 回调 |
| `orchestrator/orchestrator_panel.dart` | `OrchestratorPanel`、`TodosPanel`、`StatsPanel` | `OrchestratorView`、`TodoView`、`EngineSessionSnapshot` | 选中子代理、退出 orchestrator |
| `dialogs/permission_dialog.dart` | `PermissionDialog` | `PermissionRequestView`（队列 1/N） | `onAnswer(id, allow, always)` |
| `dialogs/question_dialog.dart` | `QuestionDialog` | `AskUserPrompt`（含子代理权限变体） | `onAnswer(id, String?)` |
| `dialogs/info_dialog.dart` | `InfoDialog` | `InfoReport` | 关闭/复制 |
| `dialogs/model_picker_dialog.dart` | `ModelPickerDialog` | `ChatController.loadModels()` 结果 | `onSelect(modelId)`、重试 |
| `dialogs/resume_picker_dialog.dart` | `ResumePickerDialog` | `SessionController` | `onSelect(sessionId)`、新建、fork |
| `dialogs/onboarding_screen.dart` | `OnboardingScreen` | `AppController` | `onFinish(draft)`、`onSkip` |
| `settings/settings_page.dart` | `SettingsPage` | `AppController.settings/themeMode/language` | `onSave(GuiSettingsPatch)`、`onDiscard` |

**命名对齐**：`shell.md` 中的 `SessionController.items` 即 `items`；`ChatController.todos/usage` 由 snapshot 派生 getter；`AppController.inspectorTab` 枚举 `agents/todos/stats`。

## 6. 关键流程

1. **启动**：`main.dart` → 构造 `OneTEngineGateway(cwd: Directory.current.path)` → `bindTranslator(gateway.translate)` → `runApp(OneTApp(controller: AppController(gateway: gateway, cwd: cwd)))` → `AppController.initialize()`：`gateway.loadSettings` → 设 `themeMode/language` → `gateway.setLanguage` → `needsOnboarding` ? `nav=onboarding` : `openSession(OpenSessionRequest(cwd:, askUser: chat.enqueueAskUser, onStatus: chat.onStatus))` → `chat.attach` → `sessions.refresh` → `nav=chat`。加载态 >300ms 显示骨架（`shell.md` §4）。
2. **提交与流式**：`ComposerBar` → `ChatController.submit(text)`（空白忽略）→ `binding.submit` → 引擎事件流 → `ChatController._onEvent` → `transcript.apply` → 微任务合并 `notifyListeners` → `ChatView` 增量渲染。流式期间 UI 不做「先完成后动画」。
3. **权限**：`permission_requested` → `transcript` 标记 ToolItem「等待授权」+ `permissionQueue` 入队 → `AppShell` 展示 `PermissionDialog`（队列 1/N）→ `answerPermission(id, allow, always)` → `binding.answerPermission` → `permission_decided` 出队 → `tool_result` 定稿。
4. **askUser**：`OpenSessionRequest.askUser` 由 `ChatController` 提供，把 `AskUserPrompt` 入 `questionQueue` 并返回 `Completer.future`；`QuestionDialog` 提交/取消后 `answerQuestion(id, value)` 完成 future；根包侧超时/取消由引擎 `CancelToken` 处理，GUI 在 `cancelled` 事件时清空未决队列并完成 `null`。
5. **斜杠命令**：`ComposerBar` 识别 `/` → `SlashPalette` 过滤 → 提交时 `ChatController.executeSlashCommand(input)`；需要弹层的命令设置 `dialogRequest`，`AppShell` 消费并打开对应对话框；`/new /resume /clear /compact` 运行中禁用（`composer.md` §3）。
6. **会话切换 / 恢复 / fork / rewind**：`AppController.switchSession(id)`：`chat.detach`（取消订阅、清队列）→ `orchestrator.detach` → `binding.dispose`（不删文件）→ `gateway.openSession(resumeSessionId: id)` → `chat.attach`（`transcript.replay(binding.history)`、`isRunning=false`）→ `sessions.refresh`。fork：`binding.fork()` 返回新 sessionId → `switchSession(newId)`。rewind：`binding.rewindTo(seq)` → `switchSession(同一 sessionId)`。
7. **Orchestrator**：`/mode orchestrator` 或 `/orchestrator <愿望>` → `ChatController.startOrchestrator(wish)` → `OrchestratorController.start(wish)` → `binding.startOrchestrator(wish)` → `OrchestratorBinding` → `OrchestratorController` 订阅 `updates` 并节流刷新 `view`；`/orchestrator off` 或退出 → `OrchestratorBinding.exit()` 清状态。
8. **主题/语言**：`AppController.setThemeMode` → `gateway.saveTheme` → notify → `OneTApp` 重建 `theme/darkTheme/themeMode`；语言 → `gateway.saveLanguage` + `gateway.setLanguage` + notify（所有 `tr()` 在重建后取新语言）。
9. **错误与部分失败**：`GatewayException` 在 controller 捕获写入 `bootError`/`error`/`partialFailures`/`lastCommandError`；界面按 `a11y-i18n.md` 三要素（发生了什么+原因+下一步）展示，不显示堆栈与密钥；`onStatus` 消息（MCP 警告等）进 `partialFailures` 并可由用户关闭；`retryBootstrap` 重试启动。

## 7. 规模阈值与质量门禁（小型档位，`100k-quality-spec.md` §1）

| 指标 | 阈值 | GUI 追加 |
| --- | --- | --- |
| 单文件有效代码行 | ≤ 400 | UI widget 组件（build 方法及同文件辅助）≤ 200 行 |
| 单文件导出符号 | ≤ 15 | 桶文件只做 export，不计入；`domain/engine_contract.dart`、`engine_gateway.dart` 如超限按主题拆分（网关用 part） |
| 单函数/方法长度 | ≤ 50 行 | — |
| 参数个数 | ≤ 4 | 超过用请求/补丁对象（如 `OpenSessionRequest`、`GuiSettingsPatch`） |
| 圈复杂度 | ≤ 10 | 事件投影 `TranscriptModel.apply` 按事件类型分派到私有方法，单方法 ≤ 10 |
| 嵌套深度 | ≤ 3 | 早返回 |
| 文件内 import 数 | ≤ 30 | — |

**门禁命令**：`cd gui && flutter analyze`（0 issues）、`flutter test`（全部通过）、`dart format --output=none --set-exit-if-changed lib test`（CI 必须，作为 gofmt 类基线）。无新增 lint 关闭。`test/architecture_layers_test.dart` 负责层边界，`test/theme/contrast_test.dart` 负责 WCAG 对比度。不使用 build_runner、不生成代码。

## 8. 测试战略

| 目录 | 范围 | 手段 / 必测项 |
| --- | --- | --- |
| `gui/test/architecture_layers_test.dart` | 分层与唯一入口 | 扫描 `lib/**` import：domain 零 `package:`/`dart:io`；ui 不 import infrastructure 或 `package:one_t_code`；application 不 import `OneTEngineGateway`/`one_t_code`/`material_ui`/`dart:io`；跨目录 import 只经桶文件；仅 `engine_gateway.dart` import `package:one_t_code` |
| `gui/test/support/` | 测试替身 | `FakeEngineGateway`（实现 `EngineGateway`，返回 `FakeEngineBinding`）、`FakeEngineBinding`（`StreamController<EngineEventView>` 手动注入事件、记录调用、可配置失败）、`FakeOrchestratorBinding`、事件夹具 `EventFixtures`（逐事件构造与 TUI 同语义的 `EngineEventView` 序列）、`pumpApp` 包装（包裹 `AppScope` + `MaterialApp` + 中/英/亮/暗参数） |
| `gui/test/domain/` | 纯逻辑 | `transcript_model_test.dart`：27 类事件迁移逐条断言（含流式增量合并、toolInputDelta 占位→toolCall 回填、permission denied 终态、replay 幂等、error/cancelled 定稿）；`tool_summary_test.dart` 对照 TUI 样例；`format_test.dart`（边界值、redactSecrets 键匹配、相对时间）；`slash_commands_test.dart`（18 条命令、过滤、needsArg）；`settings_view_test.dart`（draft→patch、校验规则）；`orchestrator_view` 映射测试 |
| `gui/test/application/` | 控制器 | `FakeEngineGateway` + 手动注入事件：`chat_controller_test.dart`（submit 空白忽略、cancel、权限队列串行与 answerPermission、askUser Completer、斜杠命令分派、未知命令自定义/skill、dialogRequest 消费、微任务合并通知次数）、`app_controller_test.dart`（初始化、onboarding 判定、主题/语言持久化调用、switchSession/fork/rewind 顺序与 dispose）、`session_controller_test.dart`（列表/搜索防抖/切换 loading/失败）、`orchestrator_controller_test.dart`（状态映射、选中循环、耗时刷新、退出清理） |
| `gui/test/ui/` | Widget 测试 | 每 feature 至少一组：空态/加载/错误/禁用/成功/部分失败**六状态**；键盘焦点（Tab 顺序、对话框焦点陷阱与关闭回触发元素、Enter/Shift+Enter/Esc/Ctrl+K/Ctrl+G、IME composing 不发送）；亮/暗双主题各跑一次关键页面（`pumpApp(theme: light/dark)`）；无限动画禁用（`disableAnimations: true`）；`textScaler: 2.0` 不溢出；语义标签存在性断言；`meetsGuideline(textContrastGuideline)` 与 `meetsGuideline(labeledTapTargetGuideline)`（见 `a11y-i18n.md`） |
| `gui/test/theme/` | 令牌与对比度 | `app_tokens_test.dart`（令牌名齐全、与 `tokens.md` 一致、无 primitive 直引扫描）；`contrast_test.dart`（亮/暗/高对比下 text/bg、textMuted/bg、text/surface、textMuted/surface、primary 上文字、danger/warning/success/info 文本色对底色、border 对 surface、focusRing 对 surface：正文 ≥4.5:1、大文本/非文本 ≥3:1） |

覆盖率目标：domain + application 行 ≥ 85%、分支 ≥ 75%；全 `gui/lib` 行 ≥ 70%（`flutter test --coverage`，CI 对比基线）。

## 9. i18n（新增 worker 写入根包 `lib/src/i18n/i18n.dart`）

- 所有界面文案经 `gui/lib/src/l10n.dart` 的 `tr('gui.xxx')`（委托根包 `I18n.t`，键名统一 `gui.` 前缀）；禁止硬编码中文/英文；`zh`/`en` 成对加入根包 `_messages`，缺失键回退中文再到键名。
- 命名空间：`gui.app.*`、`gui.shell.*`、`gui.chat.*`、`gui.composer.*`、`gui.slash.*`、`gui.thinking.*`、`gui.cmd.*`、`gui.confirm.*`、`gui.dialog.*`、`gui.settings.*`、`gui.onboarding.*`、`gui.orch.*`、`gui.todos.*`、`gui.stats.*`、`gui.session.*`、`gui.shared.*`。各设计稿 §文案 key 清单为完整清单（`a11y-i18n.md` 汇总去重）；**不得重命名**同行设计稿已列出的 key，实现时以 `a11y-i18n.md` 的合并清单为准。
- 语言切换：`I18n.setOverride('zh'|'en'|null)`，由 `OneTEngineGateway.setLanguage` 调用；`AppLanguage.system` 传 `null`（跟随 `ONE_T_LANG`/系统）；切换后 `AppController` notify 重建整棵树。
- 持久化：`settings.json` 的 `gui.language`（`SettingGateway.saveLanguage` 经 `Settings.saveUserSettings({'gui': {'language': ...}})`）。已知限制：根包 `Settings.load` 会把未知顶层键 `gui` 以警告写到 stderr（headless 无影响）；后续根包在 `known` 集合加入 `gui` 或 `language` 即可消除，本文不修改根包。
- 日期时间格式化用 `format.dart` 纯函数（不用 `intl`）。

**本契约最小必需 key（≥30，zh/en 必须成对加入；与同行设计稿清单合并时以已有名字为准）**：

| key | zh | en |
| --- | --- | --- |
| `gui.app.title` | 1t-code | 1t-code |
| `gui.shell.brand` | 1t-code | 1t-code |
| `gui.shell.newSession` | 新建会话 | New session |
| `gui.shell.sessions` | 会话 | Sessions |
| `gui.shell.todos` | 待办 | To-dos |
| `gui.shell.stats` | 用量 | Usage |
| `gui.shell.settings` | 设置 | Settings |
| `gui.shell.theme.auto` | 跟随系统 | Follow system |
| `gui.shell.theme.light` | 浅色 | Light |
| `gui.shell.theme.dark` | 深色 | Dark |
| `gui.shell.connection.connected` | 已连接 | Connected |
| `gui.shell.connection.connecting` | 连接中… | Connecting… |
| `gui.shell.connection.unconfigured` | 未配置 | Not configured |
| `gui.shell.skipToMain` | 跳到主内容 | Skip to main content |
| `gui.chat.empty.title` | 开始新的对话 | Start a new conversation |
| `gui.chat.jumpToLatest` | 跳到最新 | Jump to latest |
| `gui.chat.copy` | 复制 | Copy |
| `gui.chat.copied` | 已复制 | Copied |
| `gui.chat.error.retry` | 重试 | Retry |
| `gui.composer.placeholder` | 输入消息，/ 查看命令 | Type a message, / for commands |
| `gui.composer.send` | 发送 | Send |
| `gui.composer.stop` | 停止 | Stop |
| `gui.thinking.label` | 思考强度 | Thinking |
| `gui.thinking.off` | 关闭 | Off |
| `gui.thinking.low` | 低 | Low |
| `gui.thinking.medium` | 中 | Medium |
| `gui.thinking.high` | 高 | High |
| `gui.thinking.max` | 最高 | Max |
| `gui.cmd.help` | 显示帮助与快捷键 | Show help and shortcuts |
| `gui.cmd.mode` | 切换权限模式 | Switch permission mode |
| `gui.cmd.model` | 切换模型 | Switch model |
| `gui.cmd.thinking` | 调节思考强度 | Adjust thinking level |
| `gui.cmd.resume` | 恢复历史会话 | Resume a past session |
| `gui.cmd.compact` | 压缩上下文 | Compact context |
| `gui.cmd.cost` | 查看用量与费用 | Show usage and cost |
| `gui.dialog.permission.title` | 允许执行此操作？ | Allow this action? |
| `gui.dialog.permission.allowOnce` | 允许一次 | Allow once |
| `gui.dialog.permission.allowAlways` | 始终允许 | Always allow |
| `gui.dialog.permission.deny` | 拒绝 | Deny |
| `gui.dialog.common.cancel` | 取消 | Cancel |
| `gui.dialog.common.close` | 关闭 | Close |
| `gui.onboarding.title` | 欢迎使用 1t-code | Welcome to 1t-code |
| `gui.settings.title` | 设置 | Settings |
| `gui.settings.save` | 保存更改 | Save changes |
| `gui.settings.theme` | 主题 | Theme |
| `gui.settings.language` | 语言 | Language |
| `gui.orch.title` | ORCHESTRATOR | ORCHESTRATOR |
| `gui.todos.empty` | 当前没有待办 | No to-dos yet |
| `gui.stats.empty` | 暂无用量数据 | No usage data yet |
| `gui.session.empty` | 当前目录暂无历史会话 | No sessions in this directory yet |
| `gui.confirm.newSession.title` | 放弃当前会话并新建？ | Discard current session and start new? |
| `gui.confirm.newSession.confirm` | 放弃并新建 | Discard and start new |
| `gui.shared.loading` | 正在加载… | Loading… |
| `gui.shared.retry` | 重试 | Retry |
| `gui.shared.current` | 当前 | Current |

## 10. 可访问性与键盘（契约摘要）

完整规范见 `a11y-i18n.md`、`shell.md` §3、`chat.md` §5、`composer.md` §2、`dialogs.md` §0。架构侧强制点：所有可聚焦控件经 `FocusRing`；对话框 `FocusTraversalGroup` + 关闭回触发元素；颜色不作为唯一状态载体（图标+文字）；`MediaQuery.disableAnimationsOf(context)` 为真时动效时长归零；`textScaler 2.0` 下不溢出；两套主题 + `highContrast` 映射到 `AppTheme.highContrast*`；动态状态经 `SemanticsService.announce`。

## 11. 已知限制与协调项

1. **根包 Settings 无 language 字段**：GUI 偏好存 `settings.json` 的 `gui.language`，根包加载时 stderr 警告一次（不影响功能）；不在本次修改根包。
2. **子代理状态不在主事件流**：只经 `OrchestratorManager` 可见；非 Orchestrator 模式下 `Task` 子代理仅以 `info` 事件展示。`task_started/task_completed` 是后台 Bash 任务事件，不得当作子代理事件（与 `orchestrator.md` §1 一致）。
3. **删除会话/图片附件**：根包 `SessionStore` 无删除 API、GUI 不发图片；界面不提供（不臆造）。
4. **模型列表**：`listModelsForProvider` 仅对实现 `ModelLister` 的 provider 可用，其余抛 `ProviderError` → `ModelPickerDialog` 失败态 + 手动输入模型名。
5. **根包 `onTurnComplete` 记忆更新**由 `bootstrap` 内部自动执行，网关不另暴露。
6. **`TranscriptModel` 命名收口**：`chat.md` 写为 ChangeNotifier；按 Q2.5（domain 不依赖框架）由 `ChatController` 承担通知，`TranscriptModel` 保持纯 Dart（方法签名不变）。

## 12. 变更控制

- 文件路径、公开符号名、i18n key 命名空间、依赖方向为冻结契约；实现中若确需偏离，先在 board 说明并由架构负责人更新本文后再改。
- 新增文件（非改名）须在该目录 README 登记，并满足 §7 阈值与 §3 分层规则。
