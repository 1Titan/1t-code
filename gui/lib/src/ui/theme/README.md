# ui/theme — 设计令牌与 Material 主题

## 1. 职责

- 持有并暴露 1t-code GUI 的全部设计令牌：亮/暗/高对比亮/高对比暗四套语义颜色、间距、圆角、字号、行高、字重、动效、断点、控件高度、图标尺寸、阴影与层级。
- 由令牌映射生成 Material 3 `ThemeData`（`ColorScheme`、`TextTheme`、按钮/输入/对话框/滚动条/焦点等组件主题）；组件与 feature 只消费 `context.tokens` 与 `Theme.of(context)`，不写死色值。

## 2. 边界（可/不可依赖）

- 可依赖：`package:material_ui/material_ui.dart`、`domain/domain.dart`（仅 `AppThemeMode`）、同层 `ui/theme/**`。
- 不可依赖：`application/**`、`infrastructure/**`、`package:one_t_code`、`dart:io`。本目录不读控制器、不做 I/O。
- 唯一持有最终色值的文件是 `app_tokens.dart`（及其 part `app_tokens_themes.dart`）；`app_theme.dart` 与上层代码禁止字面量色值。

## 3. 文件与公开接口

| 文件 | 公开符号 | 说明 |
| --- | --- | --- |
| `theme.dart` | —（桶文件） | 只做 `export`，跨目录仅从此文件导入 |
| `app_tokens.dart` | `AppTokens`、`AppTokensContext`（`BuildContext.tokens`） | `ThemeExtension<AppTokens>`；`AppTokens.light` / `dark` / `highContrastLight` / `highContrastDark`；57 个颜色字段（44 旧字段兼容 + 16 个 Studio Ink v2 新字段，见下）+ 3 个阴影字段 + 标尺 getter + 状态别名（`primaryWeak`、`dangerWeak`、`disabledBg`、`disabledText`、`surfaceHover`→`overlayHover`、`surfaceActive`→`overlayActive`、`borderStrong`→`border`）；字体族常量 `AppTokens.fontSans` / `fontMono` |
| `app_tokens_themes.dart` | —（`app_tokens.dart` 的 part） | 四套令牌的最终色值与阴影（OKLCH → sRGB 换算自 `gui/design/tokens.json`，与 `gui/docs/design/tokens.md` 表一致）；高对比变体推导规则见文件头注释 |
| `app_theme.dart` | `AppTheme` | `light()` / `dark()` / `highContrastLight()` / `highContrastDark()` / `themeFor(AppThemeMode, Brightness, {bool highContrast})` |
| `app_theme_buttons.dart` | —（`app_theme.dart` 的 part） | 按钮、分段按钮、输入框、文本选区组件主题 |
| `app_theme_surfaces.dart` | —（`app_theme.dart` 的 part） | 对话框、卡片、菜单、PopupMenu、Toast、Tooltip、Chip、ListTile、分割线、滚动条、进度条组件主题 |
| `app_theme_controls.dart` | —（`app_theme.dart` 的 part） | 复选框、单选框、开关、TabBar、导航栏/轨/抽屉组件主题 |

### Studio Ink v2 新增字段（与 tokens.md §2/§3 严格同名）

颜色：`canvas`（= `bg`）、`sidebar`、`sidebarText`、`sidebarTextMuted`、`sidebarActive`、`borderHairline`、`overlayHover`、`overlayActive`、`selection`、`chatUserBubble`、`chatUserText`、`chatAssistantSurface`、`codeBackground`、`codeBorder`、`heroSurface`、`stepInactive`。

标尺：`radiusSm=8` / `radiusMd=14` / `radiusLg=20` / `radiusFull=9999`；`space1..12`（4..48，扩展 `space13=52`、`space14=56`）；字阶 `textXs=12`/`textSm=13`/`textMd=14`/`textLg=15`/`textXl=20`/`text2xl=30`/`text3xl=36` 及语义别名 `textMeta=12`/`textCode=13`/`textBody=14`/`textSection=15`/`textTitle=20`/`textDisplay=30`，配套行高 `lineHeightXs=17`/`Sm=20`/`Md=22`/`Lg=22`/`Xl=28`/`2xl=38`/`3xl=44`；行高倍率 `leadingTight=1.27`/`leadingCompact=1.40`/`leadingDense=1.42`/`leadingSnug=1.47`/`leadingCode=1.54`/`leadingNormal=1.57`/`leadingRelaxed=1.70`；字体族 `fontSans` / `fontMono`（ThemeData `fontFamily` + `fontFamilyFallback` 中文回退）；焦点环 `focusRingWidth=2` / `focusRingOffset=2`；阴影 `shadowSm/Md/Lg` 按 tokens.md §4.5（亮 `#1e293b`、暗 `#02070d` 基准，HC 透明）。

### 高对比推导规则

高对比主题不改色相，只把语义角色重新映射到同一原始色阶的更高对比步进：亮色高对比正文 `neutral.980`、辅助文本 `neutral.700`、边框 `neutral.700`、主色/焦点环 `primary.600`，状态实体色加深一至三档（亮色警告改为深色填充 + 白色前景）；暗色高对比正文/侧栏文本 `neutral.0`、辅助文本 `neutral.300`、边框 `neutral.400`、主色/焦点环 `primary.300`，状态实体色提到 300/200 档、按下态 400 档；两套高对比均关闭阴影（`BoxShadow` 透明）改由 2px 描边区分层级。实测正文对比度 ≥7:1、非文本 ≥4.5:1，见 `test/theme/contrast_test.dart`。

## 4. 令牌使用约定

- 取色/尺寸：`context.tokens.primary`、`context.tokens.space4`、`context.tokens.radiusMd` 等；不在 widget 中写十六进制或散落像素。
- 动效：使用 `tokens.durationFast/Base/Slow`、`easeStandard/Emphasized`，并在 `MediaQuery.disableAnimationsOf(context)` 为真时把时长置 0。
- 断点：`breakpointSm/Md/Lg/Xl` 仅用于窗口尺寸类划分；组件适配使用 `LayoutBuilder`。
- 控件尺寸：`controlSm/Md/Lg`（32/40/48），图标 `iconSm/Md/Lg`（16/20/24）；层级 `zDropdown/zSticky/zModal/zToast`。
- 新增令牌先改 `gui/design/tokens.json` 与 `tokens.md`，再同步本目录并补测试。

## 5. 运行与测试命令

```bash
cd gui && flutter pub get
cd gui && flutter analyze lib/src/ui/theme test/theme
cd gui && flutter test test/theme
```
