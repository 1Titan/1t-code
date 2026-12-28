# ui/shared — 共享组件库

## 1. 职责

- 提供跨 feature 复用的表现层基元：按钮、状态徽标、表面卡片、加载/空/错误/部分失败状态视图、焦点环与可聚焦点击表面、代码块、自研 Markdown 视图、工具卡片、弹窗外壳与确认弹窗。
- 所有颜色、间距、圆角、字号、动效取自 `context.tokens`（`AppTokens`）；所有文案经 `l10n.dart` 的 `tr('gui.*')`；组件 API 只暴露语义属性，不暴露 `Color` 或像素值。
- 组件覆盖 `gui/docs/design/a11y-i18n.md` 状态矩阵中的适用状态，并响应 `MediaQuery.disableAnimationsOf` 与 `MediaQuery.highContrastOf`。

## 2. 边界（可/不可依赖）

- 可依赖：`package:material_ui/material_ui.dart`、`package:flutter/services.dart`（剪贴板/快捷键键位）、`package:flutter/semantics.dart`（动态播报）、`../../domain/domain.dart`、`../theme/theme.dart`、`../l10n.dart`、同层 `ui/shared/**`。
- 不可依赖：`application/**`、`infrastructure/**`、`package:one_t_code`、`package:flutter/material.dart`、`dart:io`。组件不读控制器、不做 I/O。
- 跨目录只从 `shared.dart` 桶文件导入。

## 3. 公开接口（文件→符号）

| 文件 | 公开符号 |
| --- | --- |
| `shared.dart` | 桶文件，只做 `export` |
| `app_button.dart` | `AppButton`、`AppButtonVariant`、`AppButtonSize`、`AppIconButton`（v3：圆角 `radiusMd` 10，三档高度 small 32 / medium 36 / large 40；`primary`/`danger` 实心、`secondary` 为 `surface` + 1px `borderSubtle`、`ghost` 无底无框，hover 用 `rowHover`，禁用 `bgDisabled`/`textDisabled`；`AppIconButton` 为 36px 视觉 / 44px 命中区圆形图标按钮，必填 `tooltip`，可选 `color`/`iconSize`/`autofocus`） |
| `status_badge.dart` | `StatusBadge`、`BadgeTone`（v3：无描边，药丸 `radiusFull`，micro 11/15 w500；中性用 `badgeNeutralBg`/`badgeNeutralText`，状态用 `*Subtle` + `*Text`；可选 `dense` 紧凑尺寸 h18，`leading` 自定义前置如 spinner，优先于 `icon`；`borderFor` 兼容保留并返回 `transparent`） |
| `surface_card.dart` | `SurfaceCard`（v3：默认平面 `surface` 底 + `borderHairline`、无阴影、圆角 `radiusLg` 14；可选 `selected` 选中 `rowSelected` + `primary` 描边、`bordered`（默认 `true`）、`elevated` 轻阴影（仅 `bordered: false` 允许，断言禁止叠加）、`radius` 覆盖圆角） |
| `state_views.dart` | `LoadingState`（300ms 延迟 + `rowHover` 骨架条、`radiusSm`，减少动画静态）、`EmptyState`（24px 线性 muted 图标无圆底、18/26 w600 标题、13 muted 说明）、`ErrorState`（24px 线性危险图标、13 muted 说明、详情块、重试）、`PartialFailureBanner`（`warningSubtle` 底 `radiusSm` 无描边） |
| `focus_ring.dart` | `FocusRing`（键盘 focus-visible 2px `inputBorderFocus` / 高对比 3px 外环，偏移 2px，可选 `borderRadius` 贴合圆角控件，默认 `radiusMd`）、`FocusableAction`（hover `rowHover` / active + Enter/Space 激活 + 按钮语义，可选 `selected` 选中语义与 `borderRadius` 焦点环圆角） |
| `code_block.dart` | `CodeBlock`（r12 卡片、`codeBackground`/`codeBorder`、顶部等宽语言标签 + 复制按钮 + 横向滚动等宽 13/20 文本，字体取 `AppTokens.fontMono`） |
| `markdown_view.dart` | `MarkdownView`（新令牌标题/段落/行内代码 `codeBackground` + 等宽、列表/引用 2px 边 + `textMuted`、围栏代码/表格降级、未闭合围栏流式渲染；块间距 10） |
| `tool_card.dart` | `ToolCard`（r12 `surfaceRaised` 卡片、圆底工具图标 + 等宽名称摘要、五状态药丸、展开分隔线、输入脱敏、输出/diff 高低亮、primary 写入进度、耗时 meta、复制；头部 `FocusableAction` 排除子语义修复 D-10） |
| `app_dialog.dart` | `AppDialog`、`ConfirmDialog`、`ConfirmTone`、`showAppDialog`（焦点陷阱、Esc 关闭、关闭回焦；v3 浮层圆角 `radiusXl` 20、`surfaceRaised` + `shadowLg` 无描边（高对比 `borderOverlay` 2px、零阴影）、遮罩 `scrim`；`icon` 改为 20px 内联小图标且 `iconTone` 可选兼容；`trailing`、`maxWidth`、`onClose` 保留） |

说明与偏离项：

- `AppButton` 在冻结 API 基础上增加可选 `autofocus`（默认 `false`），用于 `ConfirmDialog` 默认聚焦「取消」。
- Markdown 解析器内联于 `markdown_view.dart`（未新增 `domain/markdown.dart`），以遵守本次可修改文件范围；未新增 i18n key。
- `ToolCard` 的 diff 行以 `+`/`-` 前缀与 `successSubtle`/`dangerSubtle` 底色双编码；diff 区块无独立标题 key，直接展示增删计数与行内容。
- `ToolCard` 头部 `semanticLabel` 由 `FocusableAction` 统一提供并排除子节点语义（D-10：读屏只读一次 `名称 摘要, 状态`）；复制按钮位于 `FocusableAction` 之外，保持独立可读语义与 `tool-copy` Key。
- `CodeBlock`/`MarkdownView`/`ToolCard` 等宽字体统一取 `AppTokens.fontMono`（Cascadia Code / Consolas / Microsoft YaHei UI）；行内代码因 `SelectableText.rich` 不支持 `WidgetSpan`，以 `TextStyle.backgroundColor: codeBackground` + 等宽 13 表达，不绘制圆角边框。
- 亮/暗/高对比令牌均通过 `context.tokens` 读取；对比度与可点击目标由 `test/shared/*_test.dart` 在亮/暗主题下断言。

## 4. 运行与测试命令

```bash
cd gui && flutter analyze lib/src/l10n.dart lib/src/ui/shared test/shared
cd gui && flutter test test/shared
cd gui && dart format --output=none --set-exit-if-changed lib/src/l10n.dart lib/src/ui/shared test/shared
```

## 5. 测试清单

- `test/shared/app_button_test.dart`：四变体/三尺寸/禁用/加载/键盘激活/减少动画/亮暗对比度与目标尺寸。
- `test/shared/status_badge_test.dart`：五语气图标+文字、可点击语义、亮暗对比度。
- `test/shared/state_views_test.dart`：LoadingState 300ms 延迟与静态骨架、EmptyState、ErrorState、PartialFailureBanner、亮暗对比度。
- `test/shared/markdown_view_test.dart`：标题/粗斜体/行内代码、列表/引用/链接/水平线、围栏代码复制、未闭合围栏流式、表格降级、未闭合标记字面渲染、亮暗对比度。
- `test/shared/tool_card_test.dart`：五状态徽标、展开折叠 `expanded` 语义、敏感键打码、diff/进度/耗时、复制回调、亮暗对比度。
- `test/shared/app_dialog_test.dart`：默认聚焦取消、Tab 循环不逃逸、Esc 关闭与回焦、确认/取消返回值、标题语义、亮暗对比度。
- `test/shared/l10n_test.dart`：未绑定返回 key、`bindTranslator` 与占位符替换。
