# Flutter 桌面端界面设计与实现调研（Windows / Material 3 Expressive）

> 调研对象：1t-code GUI（Flutter 3.50.4 stable，material_ui 1.14.0，无第三方包）。
> 以下 API 均在本机 SDK / Pub 缓存中核实过路径；文档抓不到或未提及的内容明确标注。
> 本地路径前缀：`SDK=flutter/packages/flutter/lib/src`，`PKG=~/AppData/Local/Pub/Cache/hosted/pub.dev/material_ui-1.14.0/lib`。

## 1. 来源表（实际抓取，2026-12-28）

| # | URL | 结果 | 用于 |
|---|-----|------|------|
| 1 | https://docs.flutter.dev/perf/best-practices | 已抓取 | build 成本、saveLayer、Opacity/clip、惰性列表、intrinsics、16ms 预算 |
| 2 | https://docs.flutter.dev/ui/design/text/typography | 已抓取 | FontFeature/FontVariation/TextTheme；**未提 fontFamilyFallback** |
| 3 | https://learn.microsoft.com/en-us/windows/apps/design/style/typography | 已抓取 | Segoe UI Variable（wght 100–700、opsz 8–36pt 自动）、Windows 11 字阶、最小字号、CJK 字体表 |
| 4 | https://learn.microsoft.com/en-us/windows/apps/develop/title-bar | 已抓取 | 原生标题栏 simple/full 两档定制、系统 caption 按钮、Tall(48) 标题栏 |
| 5 | https://api.flutter.dev/flutter/widgets/RepaintBoundary-class.html | 已抓取 | 隔离重绘、Drawer 自动插入边界 |
| 6 | https://api.flutter.dev/flutter/widgets/BackdropFilter-class.html | 已抓取 | 高成本模糊、ClipRect、BackdropGroup 共享 key；子级过滤用 ImageFiltered |
| 7 | https://api.flutter.dev/flutter/widgets/ImageFiltered-class.html | 已抓取 | 始终生效，禁用用 `enabled:false`；无与 BackdropFilter 成本对比 |
| 8 | https://docs.flutter.dev/ui/interactivity/focus | 已抓取 | FocusNode 生命周期、FocusTraversalGroup/Order、autofocus 单实例、焦点延迟一帧 |
| 9 | https://docs.flutter.dev/ui/adaptive-responsive/best-practices | 已抓取 | 用 LayoutBuilder/MediaQuery.sizeOf 而非 orientation；桌面需支持键鼠 |
| 10 | https://docs.flutter.dev/platform-integration/windows/building | 已抓取 | runner main.cpp 窗口标题/尺寸、自绘标题栏需 bitsdojo_window 等（本项目不引包） |
| 11 | https://docs.flutter.dev/platform-integration/desktop | 已抓取 | 仅构建/插件概览，无窗口/UX 指南 |
| 12 | https://docs.flutter.dev/ui/design/material | 已抓取 | 仅落地页，转链 m3.material.io/develop/flutter |
| 13 | https://m3.material.io/styles/motion/easing-and-duration/tokens-specs | **仅标题（JS 渲染）** | 数值改从 material_ui 生成代码核实 |
| 14 | https://api.flutter.dev/flutter/widgets/SelectionArea-class.html | **404**（实际在 `$SDK/material/selection_area.dart:46`） | 本地源码核实 |

补充本地核实：本机已装字体 `Segoe UI Variable Display/Small/Text`、`Microsoft YaHei UI`（Regular/Bold/Light）、`Cascadia Mono`、`Cascadia Code`、`Consolas`。

## 2. 已核实的 Flutter / Material 3 API 清单

| API | 位置（本地核实） | 结论/用法 |
|-----|------------------|-----------|
| `Springs.expressiveFastSpatial` 等 12 个 M3 Expressive 弹簧 | `$PKG/src/motion.dart` + `src/generated/motion_defaults_m3e.g.dart`，由 `material_ui.dart:136` 导出 | 两类方案 standard/expressive × spatial/effects × fast/default/slow；`standardDefaultSpatial`(700, ζ0.9)、`expressiveDefaultSpatial`(380, ζ0.8)、`expressiveFastSpatial`(800, ζ0.6)。用 `AnimationController.animateWith(SpringSimulation(spring, 0, 1, 0))`；示例 `example/lib/motion/springs.0.dart` |
| `MaterialShapes`（Expressive 形状） | `$PKG/src/material_shapes.dart:39` | 圆角占比 0.15/0.2/0.3/0.5/1 等预设；形状形变需 `MaterialShapeBorder`（同目录）或自绘 |
| M3 Expressive 组件 | `$PKG/src/toggle_buttons.dart`、`loading_indicator.dart`、`segmented_button.dart`、`menu_anchor.dart`、`adaptive_text_selection_toolbar.dart` | 均存在；`Card` 仍为 elevated/filled/outlined 三变体（`card.dart:95`） |
| `TextStyle.fontFamily` / `fontFamilyFallback` / `fontVariations` / `fontFeatures` | `$SDK/painting/text_style.dart:396-421`；`sky_engine/lib/ui/text.dart:203(FontFeature)`、`:934(tabularFigures)`、`:1029(FontVariation)` | `fontFamily` 只能是**单个**字体族名；回退链写 `fontFamilyFallback`；OpenType `tnum` 用 `FontFeature.tabularFigures()`；可变轴用 `FontVariation('opsz', 14)` / `FontVariation('wght', 500)` |
| `SelectionArea` | `$SDK/material/selection_area.dart:46`（实为 Material 库，不是 widgets） | 创建 `SelectableRegion`，需 `MaterialLocalizations` 祖先；源码注释**没有**给出性能/成本量化说明 → 成本需自测 |
| `RepaintBoundary` | `$SDK/widgets/basic.dart:7585` | 给子树独立 Layer；文档说 `Drawer` 等已隐式插入；最佳实践页**未提** RepaintBoundary |
| `BackdropFilter` / `BackdropGroup` | `$SDK/widgets/basic.dart:650` / `:477` | 非局部模糊成本高；必须配 `ClipRect` 限制区域；多个相同滤镜共享 `BackdropKey`（`BackdropGroup`）可合并渲染；重叠滤镜勿共享 |
| `ImageFiltered` | `$SDK/widgets/image_filter.dart:39` | 过滤自身子树，BackdropFilter 文档称其「更简单且便宜得多」；禁用用 `enabled:false` |
| `Opacity` / `saveLayer` 陷阱 | 文档 #1 | 用半透明颜色替代 Opacity；`ShaderMask`、`ColorFilter`、含 `overflowShader` 的 `Text`、禁用态 `Chip` 会触发 saveLayer；动画中避免 clip 与阴影 |
| Focus 体系 | 文档 #8 | FocusNode 建在 State 并 dispose，勿在 build 分配；`FocusTraversalGroup` + `OrderedTraversalPolicy`/`FocusTraversalOrder`；每 scope 只一个 `autofocus`；焦点变更晚一帧生效 |
| ThemeData 字体入口 | `$PKG` 的 `ThemeData.fontFamily` / `fontFamilyFallback`；当前 GUI 在 `theme/app_theme.dart:63-69` 已设置 | 生效 |
| `AnimatedContainer` | `$SDK/widgets/implicit_animations.dart`（Flutter widgets） | 文档未特别讨论；但一次动画 `transform+boxShadow+color+border` 会每帧重绘阴影 |

## 3. 排版（Windows 桌面）

- **字族分工**：Microsoft 文档说明 `Segoe UI Variable` 有 `wght`(100–700) 与 `opsz`(8–36pt) 双轴，XAML/HTML 自动按字号选光学尺寸；Flutter 不走 XAML，按族名选面更稳：正文/标签用 `Segoe UI Variable Text`，≤12px 用 `Segoe UI Variable Small`，≥20px 标题用 `Segoe UI Variable Display`（本机已确认三族均安装）。若要单一族，可保留 Display 并加 `fontVariations: [FontVariation('opsz', fontSize)]`。当前 `AppTokens.fontSans` 全量用 Display（`app_tokens.dart:156`）→ 小字可读性劣化。
- **字阶对照**（Windows 11 官方 ramp，单位 epx）：12/16、14/20、18/24、20/28、28/36、40/52、68/92；最小 12 Regular / 14 Semibold；强调用 Semibold（w600）而非 Bold/Italic。当前 token 12/17、13、14/22、15/22、20/28、30/38 与之兼容；建议 body 行高向 14/20–22 收敛并补 18/24。
- **CJK 混排**：`Microsoft YaHei UI` 仅 Regular/Bold/Light，w500/w600 在中文回退时会被合成或落到 Bold；正文中文用 w400、强调用 w600 即可，避免依赖 w500 表达层级。`fontFamilyFallback: ['Segoe UI', 'Microsoft YaHei UI']` 写法正确（`app_theme.dart:15`），但需保证等宽掉回时同样带 fallback。
- **等宽数字**：仅 `features/orchestrator/_orch_common.dart:28` 设了 `FontFeature.tabularFigures()`；token/费用/耗时/消息计数等应统一加 `tnum`（Cascadia Code 支持；Consolas 亦支持，待实测确认）。
- **等宽字体 bug**：`info_dialog.dart:124`、`model_picker_dialog.dart:190`、`permission_dialog.dart:185,310`、`_onboarding_hero.dart:25`、`_onboarding_steps.dart:182,250`、`_permission_parts.dart:89` 均写 `fontFamily: AppTokens.fontMono.join(',')`——`fontFamily` 只接受一个族名，逗号串无效；应改为 `fontFamily: AppTokens.fontMono.first, fontFamilyFallback: AppTokens.fontMono.skip(1).toList()`（参照 `_orch_common.dart:25-26`）。

## 4. 层次、材质（毛玻璃/纸质/无卡片化）与动效

- **无卡片化**：已有 `SurfaceCard`（surfaceRaised + hairline，无阴影）方向正确；优先用 tonal 色差 + 1px hairline 区分层级，阴影只留给浮层（Dialog/Menu/Palette）。高对比下已有 `highContrast` 去阴影处理，保留。
- **纸质层次**：`Material`（elevation 0 + 自定义色）或 `DecoratedBox`/`Container` 即可；避免 `Card`/`Ink` 默认 elevation 与水波纹，桌面以 hover/active 色阶反馈为主（现 `_SuggestionCard` 即此模式）。`Ink` 仅在水波纹需要时使用。
- **毛玻璃**：原生只有 `BackdropFilter`（全背景模糊，贵）与 `ImageFiltered`（自身子树，便宜）。在桌面端建议：仅用于命令面板、模态遮罩等短暂浮层，且 `ClipRect` 包裹、同层多个模糊共用 `BackdropGroup` + `BackdropKey`；**不要**用在滚动列表或常驻顶栏/侧栏（每帧重采样）。侧栏"内阴影"不需要模糊：用 1px 渐变 `LinearGradient` 或 `BoxShadow(blurRadius: 0, offset: Offset(1,0))` 内描边即可，零模糊成本。`ShaderMask` 会触发 saveLayer，慎用。
- **动效**：从 `t.durationFast/base/slow` 的 150/200/300ms Cubic 升级为 M3 Expressive 弹簧：hover/press/选中 pill 用 `Springs.expressiveFastSpatial`，面板开合（Inspector/Drawer）用 `standardDefaultSpatial` 或 `standardSlowSpatial`，颜色/透明度（effects）用 `*Effects` 弹簧避免过冲；`MediaQuery.disableAnimationsOf(context)` 下直接跳到终值。`easeEmphasized` 现为 `Cubic(0.05,0.7,0.1,1)`，可用但属旧式缓动。

## 5. 性能要点

- `build()` 保持小：列表项抽成独立 `StatelessWidget`/`StatefulWidget`，不要把大子树塞进 `AnimatedBuilder` builder（用 `child:` 参数）。
- 列表：`ListView.builder` 已用于 `chat_view.dart:193` 与 `slash_palette.dart:178`，保持；不要改为 `ListView(children:)`。
- 重绘隔离：长消息 / Markdown 内容 / 代码块用 `RepaintBoundary` 包裹；hover 状态只影响自身（Stateful 局部 `setState`），避免整列表重绘。
- `AnimatedContainer` 同帧动画 `boxShadow` 成本高：阴影静态化，仅动画 `color/border`；抬升用 `Transform`/`AnimatedSlide`。
- `SelectionArea`：`chat_view.dart:227` 包住整个 `ListView.builder`，会让每个可见消息注册选择器；懒加载下仅可见项参与，但滚动时重建成本需 profile 模式实测（官方文档未给结论）。建议保留于消息列表层，外层加 `RepaintBoundary`，且勿包侧栏/顶栏。
- 字体回退链首次命中 CJK 会触发字体回退查询；确保 fallback 列表短且稳定（3 项以内）。
- 桌面密度：`visualDensity: VisualDensity.standard`（`app_theme.dart:84`）适合键鼠；可考虑 `compact` 用于列表密集区，而非全局缩小字号。

## 6. Windows 窗口 chrome 建议

- **保持原生标题栏**（推荐）：`windows/runner/win32_window.cpp:284` 已按系统深浅色设置 `DWMWA_USE_IMMERSIVE_DARK_MODE`，零维护成本且符合系统规范。应用内 `TopBar`（56px）位于客户区内，作为"第二层工具栏"，其高度接近 Windows "Tall" 标题栏（48px）交互内容指引，可接受。
- 自绘标题栏需改 C++ runner（无边框 + `WM_NCHITTEST`/`WM_NCCALCSIZE` 拖拽与命中测试，或引入第三方包如 `bitsdojo_window`，文档 #10 提及但本项目禁止第三方包）。按微软指引 full 定制必须保留系统 caption 按钮区留白、定义顶部拖拽区、窗口失焦时降低标题栏对比度；投入大，**不建议本轮做**。
- 后续若做：用 Win32 DWM API 把 Mica/backdrop 延展到标题栏属于 runner 级改动，需单独评估。

## 7. 对当前 GUI 的可执行改进（10 条）

| # | 级别 | 建议 | 位置 |
|---|------|------|------|
| 1 | P0 | 修 `fontFamily: AppTokens.fontMono.join(',')` 无效写法 → `fontFamily: fontMono.first` + `fontFamilyFallback: skip(1)` | `features/dialogs/info_dialog.dart:124`、`model_picker_dialog.dart:190`、`permission_dialog.dart:185,310`、`_onboarding_hero.dart:25`、`_onboarding_steps.dart:182,250`、`_permission_parts.dart:89` |
| 2 | P0 | 小字切到 `Segoe UI Variable Text`/`Small`，标题保持 `Display`（按 `_style` 的 size 选族，≤16 用 Text，≤12 用 Small，≥20 用 Display；fallback 仍为 `Segoe UI`、`Microsoft YaHei UI`），兼容 Win10 自动回退 | `theme/app_tokens.dart:156`、`theme/app_theme.dart:11,228-243` |
| 3 | P0 | 等宽回退统一，并确认 CJK 在等宽上下文回落 YaHei UI 不出现 tofu（当前 `_onboarding_hero` 等未带 fallback） | `theme/app_tokens.dart:161`、全部 mono 调用点 |
| 4 | P1 | token/费用/耗时/消息计数/进度加 `fontFeatures: [FontFeature.tabularFigures()]`，避免数字跳动 | 新建共享 style 或 `theme/`；参考 `_orch_common.dart:28` |
| 5 | P1 | 在 `AppTokens` 增加 M3 Expressive 弹簧 token（封装 `Springs.expressiveFastSpatial` 等，源自 `material_ui` 已导出类），hover/选中 pill/面板开合用 `animateWith`；保留 reduceMotion 分支 | `theme/app_tokens.dart:229-238`、`features/shell/inspector_panel.dart`、`features/shell/top_bar.dart` |
| 6 | P1 | `_SuggestionCard` 的 `AnimatedContainer` 不再动画 `boxShadow`/`transform` 组合，改为静态阴影 + 颜色动画 + `Transform` 抬升 | `features/chat/chat_view.dart:296-320` |
| 7 | P1 | 消息列表项（含 Markdown/代码块）包 `RepaintBoundary`；`SelectionArea` 留在消息列表层，不扩张到 shell | `features/chat/chat_view.dart:193-227`、`features/chat/message_tile.dart` |
| 8 | P1 | 列表/侧栏内阴影由 `BoxShadow`(blur) 换为 hairline/tonal 边界，阴影只留浮层（Dialog、Menu、CommandPalette）；符合"无卡片化/纸质层次" | `features/shell/inspector_panel.dart:64`、`features/chat/message_tile.dart:226`、`features/chat/thinking_panel.dart:195` |
| 9 | P1 | 为 shell 三大区域（侧栏/TopBar/主区）加 `FocusTraversalGroup`，用 `Shortcuts`+`Actions` 承载全局快捷键（替代分散的 `CallbackShortcuts`）；检查对话框 `autofocus` 唯一性 | `features/shell/app_shell.dart`、`features/dialogs/_dialog_shell.dart:213-227`、`features/chat/chat_view.dart:262` |
| 10 | P1 | 若采用毛玻璃（命令面板/模态），必须 `ClipRect`+`BackdropGroup`；若暂不采用，在 design 文档明确「以 tonal + hairline 代替 blur」，避免后续误用 `BackdropFilter` 于常驻区域 | `features/shell/command_palette.dart:603`、`shared/app_dialog.dart:181` |

## 8. 待核实/未决

- Windows 下 Flutter 对本机 `Segoe UI Variable` 可变轴（opsz 自动切换）是否生效，官方文档未说明 — 需实际截图/profile 验证后决定按族名切换还是 `FontVariation('opsz', …)`。
- `SelectionArea` 包 `ListView.builder` 的滚动帧耗时无公开数据，需 DevTools Performance 实测。
- m3.material.io 的 motion/shape 规范页为 JS 渲染无法抓取；弹簧数值已从 material_ui 生成代码核实，形状/规格以包内实现为准。
