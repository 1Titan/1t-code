# ui/theme — 设计令牌与 Material 主题

## 1. 职责

- 持有并暴露 1t-code GUI 的全部设计令牌：亮/暗/高对比亮/高对比暗四套语义颜色、间距、圆角、字号、行高、字重、动效、断点、控件高度、图标尺寸、阴影与层级。
- 由令牌映射生成 Material 3 `ThemeData`（`ColorScheme`、`TextTheme`、按钮/输入/对话框/滚动条/焦点等组件主题）；组件与 feature 只消费 `context.tokens` 与 `Theme.of(context)`，不写死色值。

## 2. 边界（可/不可依赖）

- 可依赖：`package:material_ui/material_ui.dart`、`domain/domain.dart`（仅 `AppThemeMode`）、同层 `ui/theme/**`。
- 不可依赖：`application/**`、`infrastructure/**`、`package:one_t_code`、`dart:io`。本目录不读控制器、不做 I/O。
- 唯一持有最终色值的文件是 `app_tokens.dart`（及其 part：`app_tokens_themes.dart`、`app_tokens_v3.dart`、`app_tokens_lerp.dart`、`app_tokens_motion.dart`）；`app_theme.dart` 与上层代码禁止字面量色值。

## 3. 文件与公开接口

| 文件 | 公开符号 | 说明 |
| --- | --- | --- |
| `theme.dart` | —（桶文件） | 只做 `export`，跨目录仅从此文件导入 |
| `app_tokens.dart` | `AppTokens`、`AppTokensContext`（`BuildContext.tokens`） | `ThemeExtension<AppTokens>`；`AppTokens.light` / `dark` / `highContrastLight` / `highContrastDark`；77 个颜色字段（v2 的 57 个 + v3 新增 20 个通过 `AppTokensV3 v3` 转发 getter 暴露）+ 3 个阴影字段 + 标尺 getter + 状态别名；字体族常量与 `tabularFeatures` |
| `app_tokens_v3.dart` | `AppTokensV3` | v3 新增 20 个语义颜色（见下），含 `copyWith` / `lerp` |
| `app_tokens_themes.dart` | —（part） | 四套令牌最终色值与阴影（与 `gui/docs/design/tokens.md` §3 一致）；高对比变体规则见文件头注释 |
| `app_tokens_lerp.dart` | —（part） | `copyWith` / `lerp` 的字段拷贝与插值实现 |
| `app_tokens_motion.dart` | `AppTokensMotion`（`AppTokens` 扩展） | 动效时长/缓动、断点、层级 getter |
| `app_theme.dart` | `AppTheme` | `light()` / `dark()` / `highContrastLight()` / `highContrastDark()` / `themeFor(AppThemeMode, Brightness, {bool highContrast})` |
| `app_theme_buttons.dart` | —（part） | 按钮、分段按钮、输入框、文本选区组件主题 |
| `app_theme_surfaces.dart` | —（part） | 对话框、卡片、菜单、PopupMenu、Toast、Tooltip、Chip、ListTile、分割线、滚动条、进度条组件主题 |
| `app_theme_controls.dart` | —（part） | 复选框、单选框、开关、TabBar、导航栏/轨/抽屉组件主题 |

### Studio Ink v3 新增/变更（与 tokens.md §3/§4 严格同名）

- 颜色（20）：`panel`、`panelHeader`、`rowHover`、`rowSelected`、`bubbleAssist`（弃用）、`codeInlineBg`、`divider`、`scrim`、`badgeNeutralBg`、`badgeNeutralText`、`kbdBg`、`kbdBorder`、`scrollbarThumb`、`scrollbarThumbHover`、`toolbarBg`、`inputBg`、`inputBorder`、`inputBorderFocus`、`borderOverlay`、`transparent`。
- 字体族：`fontDisplay`（Segoe UI Variable Display）、`fontText`（Segoe UI Variable Text）、`fontSans`（= `fontText` 兼容别名）、`fontMono`（Cascadia Code）；`fallbackDisplay` / `fallbackText` / `fallbackMono` 为各自的回退切片。**所有 `TextStyle` 用 `fontFamily: stack.first` + `fontFamilyFallback: stack.sublist(1)`，不要 `.join(',')`。**
- 圆角：`radiusSm=6`、`radiusMd=10`、`radiusLg=14`、`radiusXl=20`、`radiusFull=9999`。
- 控件/行尺寸：`controlSm=28` / `controlMd=32` / `controlLg=40`；`rowCompact=28` / `rowStandard=36` / `rowComfortable=48`；`hitMin=40`、`kbdHeight=18`、`contentMaxWidth=760`。
- 字阶：`textMicro=11` / `textMeta=12` / `textCode=13` / `textBody=14` / `textSection=15` / `textTitle=18` / `textDisplay=26`；旧别名 `textXs=12`/`textSm=13`/`textMd=14`/`textLg=15`/`textXl=18`/`text2xl=26`/`text3xl=26`。语义行高 `lineHeightMicro=15`/`Meta=17`/`Code=20`/`Body=22`/`Section=22`/`Title=26`/`Display=34`；旧行高 `lineHeightXs=17`/`Sm=20`/`Md=22`/`Lg=22`/`Xl=26`/`2xl=34`/`3xl=34`。行高倍率 `leadingTight=1.31`/`leadingCompact=1.44`/`leadingLabel=1.43`/`leadingDense=1.42`/`leadingMicro=1.36`/`leadingSnug=1.47`/`leadingCode=1.54`/`leadingNormal=1.57`/`leadingRelaxed=1.70`。
- 字重：`weightRegular/Medium/Semibold/Bold`；v3 UI 标题封顶 w600，`weightBold` 仅兼容保留。
- 等宽数字：`AppTokens.tabularFeatures`（`[FontFeature.tabularFigures()]`），主题内全部文本样式已带 `tnum`。
- 阴影（v3，仅浮层）：亮 `shadowSm 0x0A1E293B (0,1) blur2` / `shadowMd 0x1A1E293B (0,4) blur16` / `shadowLg 0x291E293B (0,12) blur32`；暗 `0x5902070D` / `0x8002070D` / `0xA302070D`，偏移与模糊同上档；HC 透明、offset zero、blur 0。
- 主题映射要点：基础字体 `fontText`；`displayLarge/Medium` 26/34 w600 `fontDisplay`；`titleLarge` 18/26 w600；`titleMedium` 15/22 w600；`bodyLarge/Medium` 14/22 w400；`bodySmall` 12/17 w400；`labelLarge` 14/22 w600；`labelMedium` 12/17 w500；`labelSmall` 11/15 w500。按钮圆角 `radiusMd`、最小高 `controlMd`、padding `h space3 / v space1`，hover `rowHover`；输入框 `inputBg`/`inputBorder`/`inputBorderFocus` 2px；Dialog 圆角 `radiusXl`、`shadowLg`、普通无描边（HC `borderOverlay` 2px）；菜单/PopupMenu/SnackBar 圆角 `radiusLg`、`shadowMd`；Chip 圆角 full、无描边或 `borderSubtle`；Divider 用 `divider`；Scrollbar 用 `scrollbarThumb/Hover`；导航类用 `sidebar`。

### 高对比推导规则

高对比主题不改色相，只把语义角色重新映射到同一原始色阶的更高对比步进：亮色高对比正文 `neutral.980`、辅助文本 `neutral.700`、边框 `neutral.700`、主色/焦点环 `primary.600`，状态实体色加深一至三档；暗色高对比正文/侧栏文本 `neutral.0`、辅助文本 `neutral.300`、边框 `neutral.400`、主色/焦点环 `primary.300`。两套高对比均关闭阴影（`BoxShadow` 透明），`borderOverlay` 显示为 `borderHairline`（2px 描边）承担浮层边界，`transparent` 恒透明。实测正文对比度 ≥7:1、非文本 ≥4.5:1，见 `test/theme/contrast_test.dart`。

## 4. 令牌使用约定

- 取色/尺寸：`context.tokens.primary`、`context.tokens.space4`、`context.tokens.radiusMd` 等；不在 widget 中写十六进制或散落像素；透明用 `tokens.transparent`，不用 `Colors.transparent`。
- 动效：使用 `tokens.durationFast/Base/Slow`、`easeStandard/Emphasized`，并在 `MediaQuery.disableAnimationsOf(context)` 为真时把时长置 0。
- 断点：`breakpointSm/Md/Lg/Xl` 仅用于窗口尺寸类划分；组件适配使用 `LayoutBuilder`。
- 控件尺寸：`controlSm/Md/Lg`（28/32/40）、行 `rowCompact/Standard/Comfortable`（28/36/48）、热区 `hitMin`(40)、图标 `iconSm/Md/Lg`（16/20/24）；层级 `zDropdown/zSticky/zModal/zToast`。
- 新增令牌先改 `gui/design/tokens.json` 与 `tokens.md`，再同步本目录并补测试。

## 5. 运行与测试命令

```bash
cd gui && flutter pub get
cd gui && flutter analyze lib/src/ui/theme test/theme
cd gui && flutter test test/theme
```

测试文件：`app_tokens_test.dart`（77 语义色对照 tokens.md、复现/插值）、`app_tokens_scales_test.dart`（圆角/字号/字体族/尺寸/动效）、`app_theme_test.dart`（TextTheme、按钮/输入/浮层/控件主题、无字面色值）、`contrast_test.dart`（四套主题正文/非文本/新增令牌对比度）。
