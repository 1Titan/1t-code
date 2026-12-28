# GUI 截图测试（golden screenshots）

用 `flutter test` 的无头渲染管线把当前界面主要画面渲染为 1280×860（dpr 1）PNG，输出到
`gui/docs/screenshots/before/golden/`，用于设计评审与改版前后对比。

## 运行命令

在 `gui/` 目录下执行（需把 Flutter 加入 PATH，例如
`export PATH="/d/DevTool/flutter/bin:$PATH"`）：

```bash
# 生成 / 更新全部截图（PNG 写入 docs/screenshots/before/golden/）
flutter test --update-goldens test/screenshots

# 与已提交的 golden 做像素对比（需要显式开启）
SCREENSHOTS=1 flutter test test/screenshots

# 常规 flutter test 会跳过本目录（14 个 skipped），不会因设计改版失败
flutter test
```

隔离机制：`screenshot_harness.dart` 中的 `screenshotsEnabled` 仅在
`--update-goldens`（`autoUpdateGoldenFiles == true`）或环境变量 `SCREENSHOTS=1`
时为真，否则测试以 `skip` 注册（不是 `// ignore`）。因此常规模拟测试不会因为
后续 UI 改版或平台字体差异而阻断 CI；需要回归截图时用 `SCREENSHOTS=1` 显式运行。

## 图片清单

| 文件 | 画面 | 主题 |
| --- | --- | --- |
| `onboarding_light.png` | 首次引导页（选择提供方步骤） | 浅色 |
| `onboarding_dark.png` | 首次引导页（选择提供方步骤） | 深色 |
| `chat_empty_light.png` | 对话主界面空状态（侧栏 + 空态 + 输入区 + 检查器） | 浅色 |
| `chat_empty_dark.png` | 对话主界面空状态 | 深色 |
| `chat_conversation_light.png` | 对话中：用户消息、展开的思考面板、助手 Markdown | 浅色 |
| `chat_conversation_dark.png` | 对话中：用户消息、展开的思考面板、助手 Markdown | 深色 |
| `permission_dialog_light.png` | 权限确认对话框（中风险 Bash 命令） | 浅色 |
| `model_picker_light.png` | 模型选择对话框（4 个模型） | 浅色 |
| `model_picker_dark.png` | 模型选择对话框（4 个模型） | 深色 |
| `resume_picker_light.png` | 恢复会话对话框（4 条历史会话） | 浅色 |
| `settings_light.png` | 设置页（主题/语言、提供方、权限模式首屏） | 浅色 |
| `settings_dark.png` | 设置页（同上） | 深色 |
| `orchestrator_panel_light.png` | Orchestrator 子代理面板（运行中/等待权限/完成/出错/排队 5 张卡片） | 浅色 |
| `slash_palette_light.png` | 输入 `/` 后的斜杠命令面板 | 浅色 |

测试文件：

- `test/screenshots/screenshot_harness.dart`：字体加载、中文翻译绑定、`OneTApp` 泵出与
  事件/子代理夹具。
- `test/screenshots/app_screenshots_test.dart`：14 个 `testWidgets` 用例，每个用例
  通过 `expectLater(find.byType(MaterialApp), matchesGoldenFile('../../docs/screenshots/before/golden/<name>.png'))`
  输出 PNG（`matchesGoldenFile` 的相对路径以测试文件所在目录为基准）。

## 字体方案

`flutter_test` 默认使用 Ahem 方块字体，直接截图会出现方块乱码。`loadScreenshotFonts()`
在 `setUpAll` 中通过 `FontLoader` 注册真实字体：

- **拉丁字形 / 正文**：Flutter SDK 自带 `roboto-regular/medium/bold.ttf`，同时注册到
  `Inter`（`AppTheme` 的 `_fontFamily`）与 `Roboto`（Material 默认族）。SDK 路径通过
  `FLUTTER_ROOT` 或从 `Platform.resolvedExecutable` 向上查找 `bin/cache/artifacts/material_fonts`。
- **图标**：SDK 自带 `materialicons-regular.otf`，注册到 `MaterialIcons`，避免图标变方块。
- **中文 fallback**：按存在顺序尝试 `C:/Windows/Fonts/Deng.ttf`（+ `Dengb.ttf`）、
  `msyh.ttc`、`simhei.ttf`、`NotoSansSC-VF.ttf`，以及 Linux/macOS 常见中文字体路径；
  注册到 `AppTheme` 的 `fontFamilyFallback` 族名（`Segoe UI`、`Segoe UI Variable`、
  `Microsoft YaHei UI`、`PingFang SC`、`system-ui`、`sans-serif`）。拉丁字符由 Roboto
  命中，缺字回退到等线/微软雅黑。
- **等宽代码**：尝试 `consola.ttf`（+ `consolab.ttf`）、`CascadiaMono.ttf` 等，与中文字体
  一起注册到 `monospace` / `Consolas` / `Cascadia Code` / `Cascadia Mono` / `JetBrains Mono`，
  保证 Markdown 行内代码、工具卡、权限弹窗中的 `Bash`/`Esc` 与中文都能正常显示。

截图使用根包真实翻译器：`I18n.setOverride('zh')` + `bindTranslator(I18n.t)`，所有画面为
中文文案，与桌面应用 `lib/main.dart` 的接线一致。

## 已知渲染差异（golden 与真实 Windows 桌面）

- 渲染发生在 `flutter_tester` 无头引擎中，**不是**真实 Win32 窗口：没有窗口标题栏、系统
  菜单、原生滚动条样式与 GPU 阴影差异；字体为 Roboto（替代 Inter）+ 等线/微软雅黑，
  与桌面端本机安装的 `Inter` / 系统字体缩放略有差异。
- 字体依赖运行机器：Windows 上用 `C:/Windows/Fonts`，Linux/macOS 需有对应中文字体路径，
  否则中文会退回方块；因此 golden 对比只在生成机器上稳定（跨平台不保证一致）。
- 动效处于结束态：`pumpAndSettle` 等到对话框/弹层动画结束；Orchestrator 运行中卡片的
  spinner 是无限动画，用固定 `pump(100ms)` 截取一帧。
- 数据为测试夹具（`FakeEngineGateway` / `FakeEngineBinding` / `FakeOrchestratorBinding`）：
  固定 2026-01-01 事件时间、示例会话与模型列表，不含真实 API Key 或网络数据。
- `OneTApp` 未注册中文 `supportedLocales` / `localizationsDelegates`，Material 本地化与
  时间格式化（`formatAbsoluteTime` 依据 `Localizations.maybeLocaleOf` 取到 `en_US`）仍按
  英文输出，例如用户消息时间 `Jan 1, 2026 08:00`、会话列表 `2 h ago`。这是当前实现
  状态而非字体问题，修复后需重新生成 golden。
- 工具调用卡片缺失：`TranscriptModel` 会生成 `ToolItem`，但 `ChatView` / `MessageTile`
  当前只渲染 User/Assistant/Info/Error/Thinking，未调用 `ToolCard`。因此对话截图中
  注入的 `tool_call` / `tool_result` 事件不会出现工具卡片（需在 `lib` 中补齐渲染后再
  截图验证）。
