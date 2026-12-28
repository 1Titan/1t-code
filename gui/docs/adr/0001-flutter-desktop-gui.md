# ADR-0001：使用 Flutter 桌面构建 1t-code GUI

- 状态：已接受（Accepted）—— 2026-12-28
- 决策人：design-arch（架构分片）；范围：`gui/` 新增桌面 GUI 包 `one_t_code_gui`
- 关联：`gui/docs/design/architecture.md`（冻结契约 v1）、`gui/docs/design/tokens.md`、`gui/design/tokens.json`
- 规格依据：`100k-quality-spec.md` Q0.1/Q0.2/Q0.4/Q2.3/Q2.5/Q2.6、`frontend/standards.md` §1/§2 跨端选型、`bigtech/frontend-design-standards.md` 红线 1–6

## 1. 背景

1t-code 目前以 TUI 为一等界面（`bin/1t.dart` + `lib/src/tui/**`），引擎、会话存储、工具、权限、Orchestrator 均已在纯 Dart 根包 `package:one_t_code` 中实现并导出（`lib/one_t_code.dart`，含 `bootstrap()`、`Engine` 事件流、`SessionStore`、`listModelsForProvider`、`OrchestratorManager`、`i18n`）。用户要求增加 Windows 桌面 GUI：

- 必须复用根包引擎与事件流，不复制业务逻辑、不改根包行为；
- 禁止 HTML/WebView 方案（用户明确禁止 HTML 渲染）；
- 界面需达到 2026 设计基线：Material 3 Expressive、亮/暗/跟随系统、中英文、键盘优先、WCAG 2.2 AA 对比度、可维护的 10 万行规模架构约束（小型档位阈值）；
- 约束：仓库根「零第三方运行时依赖」精神在 GUI 侧收敛为「仅 Flutter SDK + `material_ui` + 根包 path 依赖」；状态管理不引入第三方库；无法新增 `url_launcher`/`intl` 等插件。

## 2. 决策

**采用 Flutter 3.50.4（stable）Windows 桌面应用作为 GUI 实现，包名 `one_t_code_gui`，位于 `gui/`，以 `material_ui: ^1.14.0` 作为唯一 Material 3（Expressive）设计系统组件基线，状态管理仅用 Flutter 内置 `ChangeNotifier` + `ListenableBuilder`，通过单文件端口 `infrastructure/engine_gateway.dart` 复用根包 `package:one_t_code` 的 `bootstrap()`、`Engine` 事件流与 `SessionStore`。**

具体决策点：

1. **框架与平台**：Flutter 3.50.4 + Dart SDK `^3.14.4`，`flutter create --platforms=windows` 生成的骨架；仅交付 Windows 桌面构建，其他平台留待后续。
2. **设计系统基线（唯一）**：`material_ui: ^1.14.0`（锁文件 1.14.0），模板与所有 UI import 统一使用 `package:material_ui/material_ui.dart`，禁止混用 `package:flutter/material.dart`；删除模板遗留的 `cupertino_icons`。设计令牌以 W3C DTCG 三层（primitive → semantic → component）定义在 `gui/design/tokens.json`，亮/暗/高对比三套 semantic 映射编译进 `AppTokens`（`ThemeExtension`），组件只消费 semantic/component 令牌（`frontend-design-standards.md` 红线 2）。
3. **架构分层**：`ui → application → domain ← infrastructure`；`domain/` 纯 Dart（零 Flutter/IO），`application/` 四个 `ChangeNotifier` 控制器，`infrastructure/engine_gateway.dart` 是唯一 import `package:one_t_code` 的文件并定义抽象端口 `EngineGateway`/`EngineBinding`/`OrchestratorBinding` 与真实实现 `OneTEngineGateway`（组合根注入，测试用 `FakeEngineGateway` 替换）。边界由 `gui/test/architecture_layers_test.dart` 在 `flutter test` 中强制（Dart 无 import-linter，以架构测试作为 Q2.6 的等价边界检查）。
4. **事件驱动**：GUI 订阅 `Engine.events`（`AgentEvent` 广播流），由 `TranscriptModel.apply` 做纯函数投影，语义与 TUI `lib/src/tui/transcript.dart` 一致；不另造状态真源；斜杠命令、权限队列、askUser 队列、Orchestrator 子代理视图均在 application 层从事件/端口派生。
5. **状态管理**：仅 Flutter 内置 `ChangeNotifier` / `ListenableBuilder` / `AnimatedBuilder` + 一个 `InheritedNotifier`（`AppScope`）；不引入 provider / riverpod / bloc / get_it。
6. **依赖白名单**：运行时仅 `flutter`（SDK）、`material_ui`、`one_t_code`（`path: ../`）；dev 仅 `flutter_test`（SDK）、`flutter_lints`。不新增 `url_launcher`、`intl`、`markdown`、`file_picker` 等；Markdown 自研解析，日期格式化用纯 Dart 函数，链接仅文本可选复制，不打开浏览器。
7. **i18n**：复用根包 `tr('gui.xxx')` 与 `I18n.setOverride`；UI 经 `lib/src/l10n.dart` 注入的翻译函数调用（避免 ui 直接 import 根包）。新增 key 由独立 worker 成对写入 `lib/src/i18n/i18n.dart`（zh/en），统一 `gui.` 前缀。
8. **持久化**：主题写 `settings.json` 的 `theme`；语言写 `settings.json` 的 `gui.language`；配置页写用户级 `Settings.saveUserSettings`；凭据走 `CredentialStore`；会话存储只在根包 `~/.1t-code/session/**`，GUI 不新增数据目录。

## 3. 后果

**正面**：
- 自绘渲染，桌面端不依赖 WebView/系统浏览器内核，满足「禁止 HTML」约束；Windows/Linux/macOS 后续可直接加平台。
- 与根包同为 Dart，直接复用 `AppBundle`/`Engine`/事件模型/`SessionStore`/i18n，无需 FFI、IPC 或协议桥接；领域层与控制器可在无 UI 环境下单测。
- `material_ui` 提供 Material 3 Expressive 的完整组件（`SegmentedButton`、`NavigationRail`/`NavigationDrawer`、`LoadingIndicator`、动态色与令牌主题、motion/shape 体系），满足红线 1「单一基线」。
- 单一端口文件隔离根包 API，根包后续重构只影响 `OneTEngineGateway`；widget 测试可用 `FakeEngineGateway` 注入事件序列，无网络/真实 Key 依赖。
- 小型项目档位阈值（文件 ≤400 行、函数 ≤50 行、参数 ≤4、嵌套 ≤3、复杂度 ≤10、导出 ≤15）可全部通过目录拆分与 part 文件达成。

**负面 / 代价**：
- Flutter Windows 桌面产物体积较大（约 20–40MB 解压体积，取决于构建模式），冷启动比原生 Win32 慢；以 `flutter build windows --release` 交付缓解。
- 无法使用浏览器生态（无 `url_launcher`/`intl`/成熟 Markdown 包），Markdown 解析、相对时间格式化、复制/链接行为需自研并用测试兜底；表格在 Markdown 中降级为等宽文本。
- Flutter 桌面文本选择/输入法（IME composing）与键盘焦点有平台细节，需要在 widget 测试与手工走查中验证（见 `a11y-i18n.md` 走查清单）。
- 语言偏好写入未知顶层键 `gui` 会被根包 `Settings.load` 打印一次 stderr 警告；需后续根包把 `gui` 加入已知字段（本次不改根包）。
- 高对比主题需在 `AppTokens` 维护第三、四套语义映射（亮/暗 × 普通/高对比），令牌维护量为两倍；由 `test/theme/contrast_test.dart` 门禁防止回退。
- 需要开发者本机具备 Flutter Windows 桌面工具链（Visual Studio C++ 工具链）；CI 若无 Windows runner 只能跑 `flutter analyze`/`flutter test`，桌面构建在本地门禁执行。

## 4. 替代方案与否决理由

| 方案 | 描述 | 否决理由 |
| --- | --- | --- |
| 纯 Win32 + Dart FFI 自绘 | 用 Dart FFI 调 Win32 API（Direct2D/DirectWrite）或自写窗口与控件 | 需要自建整套控件、布局、输入法（IME）、可访问性（UIA）与高 DPI 支持，工作量与缺陷面远超产品需求；无法跨平台演进；与 2026 前端基线（`frontend/standards.md` §2 跨端首选 Flutter 3.x 等）不符；Dart FFI 回调/线程模型复杂，测试困难 |
| WebView 壳（Web UI 打包为桌面） | 本地 HTTP/内嵌 WebView 加载 HTML+JS 前端 | **用户明确禁止 HTML**；引入浏览器内核依赖与进程间桥接，权限/流式事件需再定义一套协议；首次加载与内存占用大；不满足「禁止 HTML 渲染」硬约束 |
| Tauri 2（Rust 后端 + 系统 WebView + JS 前端） | 以 Tauri 2 作为桌面壳 | 同属 WebView/HTML 前端，被用户禁止；后端为 Rust，与 Dart 根包需 FFI/sidecar 进程与 JSON 协议桥接，无法直接复用 `Engine`/`AppBundle`；团队与仓库语言栈为 Dart，「非 Dart」且双栈维护；`frontend-design-standards.md` 红线 1 的单一设计系统难以与 Material 3 Expressive 对齐 |
| Electron 壳 | Chromium + Node | 同 WebView/HTML 被禁止；体积与内存最大；引入 Node 运行时，与零第三方依赖原则冲突 |
| Flutter + TUI 代码复用（直接嵌入终端渲染） | 在 GUI 中运行 TUI 渲染器 | 终端转义渲染无法满足桌面可访问性、选择复制、富 Markdown 与主题令牌要求；`lib/src/tui/**` 与 `material_ui` 组件无法组合；仅作为语义参考而非实现路径 |
| 引入第三方状态库（riverpod/bloc）与组件库（shadcn 类） | 加速开发 | 违反「无第三方状态库」「除 flutter/material_ui/one_t_code 外不新增依赖」约束；`ChangeNotifier` 足以承载 4 个控制器；混搭第二套组件库违反红线 1 |

## 5. 设计系统选型表（红线 1：单一基线）

| 维度 | 候选 | 是否满足本项目约束 | 结论 |
| --- | --- | --- | --- |
| 目标平台 | Windows 桌面（后续可 macOS/Linux） | — | 需要桌面原生渲染或自绘，且禁止 HTML/WebView |
| 技术栈 | Dart / Flutter 3.50.4 | Flutter 是 2026 前端规范「跨端与移动」首选列之一（`frontend/standards.md` §2） | ✅ 采用 |
| 设计系统 | **Material 3 Expressive**（经 `material_ui` 1.14.0） | Flutter 官方 Material 体系；令牌化主题（`ColorScheme`/`ThemeExtension`/`TextTheme`）、动态取色、表达性形状/动效；单一组件包，符合 `frontend-design-standards.md` §1「目标平台含 Flutter」选型条件 | ✅ **唯一基线**（版本：`material_ui` 1.14.0，与 `gui/pubspec.lock` 一致） |
| 设计系统 | Apple HIG | 非 Apple 平台实现，需 UIKit/SwiftUI | ❌ 不采用 |
| 设计系统 | Fluent 2 | 需 Web 端 Fluent UI React，不适用于 Flutter 自绘；若引入 Material+Fluent 混搭违反红线 1 | ❌ 不采用 |
| 设计系统 | IBM Carbon / Ant Design / Arco / TDesign / Polaris / Altassian / SLDS / Spectrum / Primer / Base Web | 均为 Web（React/Vue）组件体系，无法在 Flutter 中使用；混搭违反红线 1 | ❌ 不采用 |
| 令牌方案 | W3C DTCG 三层令牌 + `ThemeExtension` | `gui/design/tokens.json` unique 来源；`AppTokens` 仅承载 semantic/component 映射，亮/暗/高对比三套；组件不直引 primitive（红线 2、3） | ✅ 采用 |
| 图标 | Material Icons（`uses-material-design: true`，模板已有） | 随 `material_ui` 自带，无新增依赖 | ✅ 采用 |
| 字体 | 系统 UI 字体栈（Windows 下 Segoe UI / Microsoft YaHei 回退），等宽用系统等宽 | 不新增字体资源文件与下载；`tokens.md` 定义 token 名与回退链 | ✅ 采用 |

**验收对照**：依赖清单仅一套设计系统组件包（`material_ui`）；ADR 基线「Material 3 Expressive / material_ui 1.14.0」与 `gui/pubspec.lock` 唯一一致；组件 API 语义化（`variant`/`size`/`tone`/`loading`/`disabled`/`invalid`，不暴露颜色与像素）；状态矩阵与高对比主题在 `a11y-i18n.md` 登记、`test/theme/contrast_test.dart` 门禁。
