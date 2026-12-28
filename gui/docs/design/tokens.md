# 1t-code GUI 设计令牌（Design Tokens）v2 — Studio Ink（墨蓝工作室）

- 源文件：[tokens.json](../../design/tokens.json)（W3C DTCG Design Tokens Format Module 2025.10，单文件三层 `primitive → semantic → component`，亮/暗主题映射位于顶层 `themes.light` / `themes.dark`）
- 设计系统基线：Material 3 Expressive / Flutter Material（窗口尺寸类 `compact / medium / expanded / large / extraLarge`）
- 视觉方向 v2「Studio Ink（墨蓝工作室）」：内容优先、精致的开发者工具美学（参考 Linear / Zed / Raycast 的克制高级感）；冷蓝灰中性色阶（OKLCH H≈250–260），青蓝品牌主色（H≈207–225），无纯黑背景、无紫蓝渐变、无模板感
- 改版说明与实现清单见 [redesign-v2.md](redesign-v2.md)
- 消费规则：组件与业务代码只引用 `color.semantic.*`、基础标尺（`space / size / radius / font / typography / shadow / motion / z / breakpoint`）或 `component.*`；禁止直接引用 `color.primitive.*`，禁止字面量色值、散落像素值与魔法层级数值

## 0. 与协调者冻结色板的差异（均为 WCAG 修正，已在 §4 实测）

| 项 | 冻结稿 | v2 最终值 | 原因 |
| --- | --- | --- | --- |
| 亮色 `primary`（实体按钮） | `#0891b2` | **`#0b7d99`**（hover `#0e7490`、active `#155e75`） | `#0891b2` 配白字仅 **3.68:1**，不满足按钮文字 4.5:1；加深一档到 `#0b7d99` 达 **4.76:1**。`#0891b2` 保留为 `focusRing`（非文本 3.68:1 ≥3:1），品牌亮青蓝延续 |
| 亮色 `success`（实体色） | `#16a34a` | **`#15803d`**（hover `#166534`、active `#14532d`） | `#16a34a` 配白字仅 **3.30:1**；顺延一档后 **5.02:1** |
| 亮色 `warning` | `#d97706` | **`#cc6d05`**（hover `#f59e0b` 提亮、active `#e88a08`） | `#d97706` 对 canvas 仅 **2.94:1**（<3:1）；微调后 3.37:1，配 `warningOn` 4.60:1 |
| 亮/暗 `border` | `#dfe5ee` / `#263242` | 设计稿色值改名为 **`borderHairline`**；`border` 保留为交互控件边框 `#7c8ba0` / `#5b6b80`（≥3:1） | 原 `app_tokens.dart` 与 `component.input/button` 把 `border` 用作控件边框并承担 3:1 非文本对比；`#dfe5ee` 对白仅 1.3:1。为兼容旧字段名且不破 AA，面板细描边使用新令牌 `borderHairline` |
| 深色 `textMuted` | `#9fb0c4` | `#9fb0c4`（neutral.425） | 与冻结稿一致，对暗色 canvas 8.74:1 |

其余色值与冻结稿一致：浅色 canvas `#f4f6f9`、sidebar `#eef2f6`、surface `#ffffff`、surfaceRaised `#ffffff`、borderHairline `#dfe5ee`、borderSubtle `#ebeff5`、text `#0f172a`、textMuted `#5b6779`、textDisabled `#94a3b8`；深色 canvas `#0a0e13`、sidebar `#0d1219`、surface `#121922`、surfaceRaised `#18212c`、borderHairline `#263242`、borderSubtle `#1c2634`、text `#e7eef7`、textMuted `#9fb0c4`、textDisabled `#64748b`、primary `#22d3ee`（hover `#67e8f9`、active `#06b6d4`、on `#04222b`、subtle `#093240`）；状态色亮色 success `#15803d` / warning `#cc6d05` / danger `#dc2626` / info `#2563eb`，暗色 success `#4ade80` / warning `#fbbf24` / danger `#f87171` / info `#60a5fa`。

## 1. 主题与文件结构

| 顶层分组 | 说明 |
| --- | --- |
| `color.primitive` | 原始色阶，颜色 `$value` 为 OKLCH 对象 `{ "colorSpace": "oklch", "components": [L, C, H], "alpha": 1 }`；仅 semantic 与 theme 可引用。v2 新增 `ink` 墨蓝表面辅助色阶 |
| `color.semantic` | 语义角色（默认 = 亮色主题映射），值全部是 `{color.primitive.*}` 别名；保留 v1 全部旧字段名，新增 16 个 Studio Ink 令牌 |
| `space / size / radius / font / typography` | 间距、控件与图标尺寸（+ `size.focus`）、圆角（8/14/20/full）、字体（Segoe UI Variable Display / Cascadia Code）、排版组合 |
| `shadow` | 阴影高度层级（默认 = 亮色），暗色主题单独校准 |
| `motion / z / breakpoint` | 动效时长与缓动、层级、窗口断点（v2 未改动） |
| `component` | 组件专用令牌；所有 `$value` 均为 `{…}` 别名。v2 更新 radius/border 引用并新增 `focus / sidebar / topbar / chat / codeBlock / inspector / palette / onboarding / emptyState / settings / composer` 与 `button.ghost` |
| `themes.light` / `themes.dark` | 主题映射：只覆盖 `color.semantic.*` 与 `shadow.*`，不复制/不修改 primitive |

Flutter 侧按主题解析：`themes[theme].color.semantic[key]` 覆盖默认 `color.semantic[key]`，再解析其 `{color.primitive.*}` 别名即可得到最终 OKLCH 颜色；`shadow` 同理使用 `themes[theme].shadow.sm/md/lg`。

## 2. 颜色语义令牌表（亮色 / 暗色）

> hex 为 OKLCH 换算后的 sRGB；`overlay*` 带 alpha；无 `#000000`（最暗 `#0a0e13` / 暗色 surface 内 `#0b1118`）。

### 2.1 表面与文本

| 令牌（`color.semantic.*`） | 亮色 | 暗色 | 用途 |
| --- | --- | --- | --- |
| `canvas`（新） | `#f4f6f9` | `#0a0e13` | 页面画布底色（= 旧 `bg`） |
| `bg` | `#f4f6f9` | `#0a0e13` | 旧名，等价 `canvas` |
| `sidebar`（新） | `#eef2f6` | `#0d1219` | 左侧栏底色，与 canvas 分区 |
| `surface` | `#ffffff` | `#121922` | 卡片、设置卡、对话主区、检查器表面 |
| `surfaceRaised` | `#ffffff` | `#18212c` | 浮层：对话框、菜单、命令面板、Toast |
| `text` | `#0f172a` | `#e7eef7` | 正文、标题、标签主文本 |
| `textMuted` | `#5b6779` | `#9fb0c4` | 辅助说明、元信息、占位符、未选中页签 |
| `textDisabled` | `#94a3b8` | `#64748b` | 禁用态文本与图标 |
| `textInverse` | `#f4f6f9` | `#0a0e13` | 反色背景（深色 Tooltip）上的文本 |
| `bgDisabled` | `#e8edf4` | `#1c2634` | 禁用态控件背景 |
| `borderHairline`（新） | `#dfe5ee` | `#263242` | 面板/卡片/检查器/顶栏 1px 细描边（**不承担控件边界**） |
| `border` | `#7c8ba0` | `#5b6b80` | 交互控件边框（输入框、次按钮、芯片），≥3:1 |
| `borderSubtle` | `#ebeff5` | `#1c2634` | 最弱装饰分割线（列表内分隔、侧栏分组线） |
| `focusRing` | `#0891b2` | `#22d3ee` | 键盘 `:focus-visible` 焦点环（≥3:1；品牌亮青蓝） |
| `selection`（新） | `#bae6f5` | `#155e75` | 文本选中底色 |
| `overlay` | `#0f172a` @ 0.48 | `#02060b` @ 0.70 | 模态遮罩 |
| `overlayHover`（新） | `#0f172a` @ 0.06 | `#e7eef7` @ 0.07 | 通用 hover 叠加蒙层 |
| `overlayActive`（新） | `#0f172a` @ 0.10 | `#e7eef7` @ 0.10 | 通用按下叠加蒙层 |

### 2.2 品牌主色

| 令牌 | 亮色 | 暗色 | 用途 |
| --- | --- | --- | --- |
| `primary` | `#0b7d99` | `#22d3ee` | 主按钮背景、主色强调 |
| `primaryHover` | `#0e7490` | `#67e8f9` | hover |
| `primaryActive` | `#155e75` | `#06b6d4` | 按下/激活 |
| `primaryOn` | `#ffffff` | `#04222b` | primary 系列之上的前景 |
| `primarySubtle` | `#e0f4fa` | `#093240` | 主色弱背景（选中项、提示块、步骤激活） |

### 2.3 侧栏与对话

| 令牌 | 亮色 | 暗色 | 用途 |
| --- | --- | --- | --- |
| `sidebarText`（新） | `#0f172a` | `#e7eef7` | 侧栏主文本与品牌名 |
| `sidebarTextMuted`（新） | `#5b6779` | `#9fb0c4` | 侧栏辅助文本（目录、会话副标题、分组标题） |
| `sidebarActive`（新） | `#dff3fa` | `#0e3442` | 侧栏当前会话/入口激活底色 |
| `chatUserBubble`（新） | `#e0f4fa` | `#0f3442` | 用户消息气泡底色 |
| `chatUserText`（新） | `#0f172a` | `#e7eef7` | 用户气泡内文本 |
| `chatAssistantSurface`（新） | `#ffffff` | `#121922` | 助手消息卡片底色 |
| `codeBackground`（新） | `#f1f5f9` | `#0b1118` | 代码块/行内代码底色 |
| `codeBorder`（新） | `#dfe5ee` | `#1c2634` | 代码块描边 |
| `heroSurface`（新） | `#edf5fa` | `#0f1a24` | 引导页/空状态柔和衬底 |
| `stepInactive`（新） | `#e8edf4` | `#16212e` | 未激活步骤胶囊底色 |

### 2.4 状态色（成组：实体 / hover / active / subtle / text / on）

| 令牌 | 亮色 | 暗色 | 用途 |
| --- | --- | --- | --- |
| `success` | `#15803d` | `#4ade80` | 成功实体色（图标、边框、徽章底） |
| `successHover` | `#166534` | `#86efac` | hover |
| `successActive` | `#14532d` | `#22c55e` | active |
| `successSubtle` | `#dcfce7` | `#143323` | 成功弱背景 |
| `successText` | `#166534` | `#86efac` | 成功提示文本/图标 |
| `successOn` | `#ffffff` | `#052e16` | 实体色之上前景 |
| `warning` | `#cc6d05` | `#fbbf24` | 警告实体色 |
| `warningHover` | `#f59e0b` | `#fcd34d` | hover（亮色提亮保深字对比） |
| `warningActive` | `#e88a08` | `#f59e0b` | active |
| `warningSubtle` | `#fef3c7` | `#3a2a0a` | 警告弱背景 |
| `warningText` | `#b45309` | `#fcd34d` | 警告提示文本/图标 |
| `warningOn` | `#2b1a02` | `#2b1a02` | 警告实体之上前景（两主题深色） |
| `danger` | `#dc2626` | `#f87171` | 危险/错误实体色 |
| `dangerHover` | `#b91c1c` | `#fca5a5` | hover |
| `dangerActive` | `#991b1b` | `#ef4444` | active |
| `dangerSubtle` | `#fee2e2` | `#3b1717` | 错误弱背景 |
| `dangerText` | `#b91c1c` | `#fca5a5` | 错误提示文本/图标 |
| `dangerOn` | `#ffffff` | `#2a0505` | 实体色之上前景 |
| `info` | `#2563eb` | `#60a5fa` | 信息实体色 |
| `infoHover` | `#1d4ed8` | `#93c5fd` | hover |
| `infoActive` | `#1e40af` | `#3b82f6` | active |
| `infoSubtle` | `#dbeafe` | `#14263f` | 信息弱背景 |
| `infoText` | `#1d4ed8` | `#93c5fd` | 信息提示文本/图标 |
| `infoOn` | `#ffffff` | `#06142b` | 实体色之上前景 |

### 2.5 原始色阶（OKLCH → sRGB 参考）

| 色阶 | 步进与 hex |
| --- | --- |
| `neutral`（H≈250–266） | 0 `#ffffff` · 50 `#f4f6f9` · 100 `#eef2f6` · 150 `#ebeff5` · 175 `#e7eef7` · 200 `#dfe5ee` · 300 `#c7d0dc` · 400 `#94a3b8` · 425 `#9fb0c4` · 450 `#7c8ba0` · 500 `#64748b` · 550 `#5b6b80` · 600 `#5b6779` · 650 `#4d5d72` · 700 `#334155` · 750 `#263242` · 800 `#1c2634` · 850 `#18212c` · 900 `#121922` · 910 `#0f172a` · 920 `#0d1219` · 950 `#0a0e13` · 980 `#070a0e` |
| `ink`（H≈220–257） | 50 `#f1f5f9` · 100 `#e8edf4` · 250 `#dff3fa` · 300 `#edf5fa` · 700 `#0f1a24` · 800 `#0b1118` · 850 `#16212e` · 900 `#0f3442` |
| `primary`（H≈207–226） | 50 `#e0f4fa` · 100 `#bae6f5` · 200 `#7dd3ea` · 300 `#67e8f9` · 400 `#22d3ee` · 450 `#06b6d4` · 500 `#0891b2` · 550 `#0b7d99` · 600 `#0e7490` · 700 `#155e75` · 800 `#114b5e` · 850 `#093240` · 900 `#062a36` · 950 `#04222b` |
| `success`（H≈149–159） | 100 `#dcfce7` · 200 `#bbf7d0` · 300 `#86efac` · 400 `#4ade80` · 500 `#22c55e` · 600 `#16a34a` · 700 `#15803d` · 800 `#166534` · 850 `#14532d` · 900 `#143323` · 950 `#052e16` |
| `warning`（H≈46–96） | 100 `#fef3c7` · 200 `#fde68a` · 300 `#fcd34d` · 400 `#fbbf24` · 500 `#f59e0b` · 550 `#e88a08` · 640 `#cc6d05` · 700 `#b45309` · 800 `#92400e` · 900 `#3a2a0a` · 950 `#2b1a02` |
| `danger`（H≈18–27） | 100 `#fee2e2` · 200 `#fecaca` · 300 `#fca5a5` · 400 `#f87171` · 500 `#ef4444` · 600 `#dc2626` · 700 `#b91c1c` · 800 `#991b1b` · 900 `#3b1717` · 950 `#2a0505` |
| `info`（H≈252–266） | 100 `#dbeafe` · 200 `#bfdbfe` · 300 `#93c5fd` · 400 `#60a5fa` · 500 `#3b82f6` · 600 `#2563eb` · 700 `#1d4ed8` · 800 `#1e40af` · 900 `#14263f` · 950 `#06142b` |
| `scrim` | `base` `#0f172a` @0.48 · `strong` `#02060b` @0.70 · `hoverLight` `#0f172a` @0.06 · `activeLight` `#0f172a` @0.10 · `hoverDark` `#e7eef7` @0.07 · `activeDark` `#e7eef7` @0.10 |

## 3. 与 `app_tokens.dart` 的字段映射（实现指引）

`gui/lib/src/ui/theme/app_tokens.dart` 现有 44 个颜色字段（`bg`…`overlay`）与 3 个阴影字段**全部保留原名**，仅替换取值（见 `app_tokens_themes.dart`）；并新增 16 个字段（对应下方「新」）。建议在 `AppTokens` 构造器/`copyWith`/`lerp` 同步扩展：

| 旧字段（保留） | v2 亮色 | v2 暗色 | 说明 |
| --- | --- | --- | --- |
| `bg` | `#f4f6f9` | `#0a0e13` | = `canvas` |
| `surface` / `surfaceRaised` | `#ffffff` / `#ffffff` | `#121922` / `#18212c` | |
| `text` / `textMuted` / `textDisabled` / `textInverse` | `#0f172a` / `#5b6779` / `#94a3b8` / `#f4f6f9` | `#e7eef7` / `#9fb0c4` / `#64748b` / `#0a0e13` | |
| `bgDisabled` | `#e8edf4` | `#1c2634` | |
| `border` | `#7c8ba0` | `#5b6b80` | 交互控件边框（≥3:1），**不用于卡片细分隔** |
| `borderSubtle` | `#ebeff5` | `#1c2634` | |
| `focusRing` | `#0891b2` | `#22d3ee` | |
| `primary` / `primaryHover` / `primaryActive` / `primaryOn` / `primarySubtle` | `#0b7d99` / `#0e7490` / `#155e75` / `#ffffff` / `#e0f4fa` | `#22d3ee` / `#67e8f9` / `#06b6d4` / `#04222b` / `#093240` | |
| `success*` | `#15803d` / `#166534` / `#14532d` / `#dcfce7` / `#166534` / `#ffffff` | `#4ade80` / `#86efac` / `#22c55e` / `#143323` / `#86efac` / `#052e16` | |
| `warning*` | `#cc6d05` / `#f59e0b` / `#e88a08` / `#fef3c7` / `#b45309` / `#2b1a02` | `#fbbf24` / `#fcd34d` / `#f59e0b` / `#3a2a0a` / `#fcd34d` / `#2b1a02` | |
| `danger*` | `#dc2626` / `#b91c1c` / `#991b1b` / `#fee2e2` / `#b91c1c` / `#ffffff` | `#f87171` / `#fca5a5` / `#ef4444` / `#3b1717` / `#fca5a5` / `#2a0505` | |
| `info*` | `#2563eb` / `#1d4ed8` / `#1e40af` / `#dbeafe` / `#1d4ed8` / `#ffffff` | `#60a5fa` / `#93c5fd` / `#3b82f6` / `#14263f` / `#93c5fd` / `#06142b` | |
| `overlay` | `#0f172a` @0.48 | `#02060b` @0.70 | |
| **新字段** | 亮色 | 暗色 | |
| `canvas` | `#f4f6f9` | `#0a0e13` | 与 `bg` 同值 |
| `sidebar` | `#eef2f6` | `#0d1219` | |
| `sidebarText` / `sidebarTextMuted` / `sidebarActive` | `#0f172a` / `#5b6779` / `#dff3fa` | `#e7eef7` / `#9fb0c4` / `#0e3442` | |
| `borderHairline` | `#dfe5ee` | `#263242` | 卡片/面板/检查器/顶栏 1px 描边 |
| `overlayHover` / `overlayActive` | `#0f172a` @0.06 / @0.10 | `#e7eef7` @0.07 / @0.10 | |
| `selection` | `#bae6f5` | `#155e75` | |
| `chatUserBubble` / `chatUserText` | `#e0f4fa` / `#0f172a` | `#0f3442` / `#e7eef7` | |
| `chatAssistantSurface` | `#ffffff` | `#121922` | |
| `codeBackground` / `codeBorder` | `#f1f5f9` / `#dfe5ee` | `#0b1118` / `#1c2634` | |
| `heroSurface` / `stepInactive` | `#edf5fa` / `#e8edf4` | `#0f1a24` / `#16212e` | |

旧 getter 迁移：
- `surfaceHover` → `overlayHover`；`surfaceActive` → `overlayActive`；`borderStrong` → `border`；`primaryWeak`/`dangerWeak`/`disabledBg`/`disabledText` 含义不变。
- `radiusSm` 6→**8**、`radiusMd` 12→**14**、`radiusLg` 20（不变）、`radiusFull` 9999。
- 字号：旧 `textXs/sm/md/lg/xl/2xl/3xl` = 12/14/16/20/25/31/39 → 新 `textMeta=12`、`textCode=13`、`textBody=14`、`textSection=15`、`textTitle=20`、`textDisplay=30`；旧 getter 可保留为废弃别名（`textXs→12, textSm→14, textMd→14, textLg→15, textXl→20, text2xl→30, text3xl→30`）。
- 行高：`leadingTight=1.27`、`leadingCompact=1.40`、`leadingDense=1.42`、`leadingSnug=1.47`、`leadingCode=1.54`、`leadingNormal=1.57`、`leadingRelaxed=1.70`。
- 新增 `focusRingWidth=2`、`focusRingOffset=2`（来自 `size.focus`）。
- 高对比度变体 `highContrastLight/Dark` 从新 primitive 阶取更强档（text=neutral.0/910、textMuted=neutral.600/300、border=neutral.550/400、primary=primary.600/300、状态色顺延一档、阴影透明）。

## 4. 非颜色令牌表

### 4.1 间距 `space-1..12`（基数 4px，4..48，v2 未改动）

| 令牌 | 值 | 用途 |
| --- | --- | --- |
| `space.1` | 4px | 图标与文字、徽章内边距、最小行内间隙 |
| `space.2` | 8px | 紧凑内边距、按钮纵向内边距、标签与控件间距 |
| `space.3` | 12px | 输入框内边距、列表项内边距 |
| `space.4` | 16px | 默认内边距、按钮横向内边距、消息卡片内边距 |
| `space.5` | 20px | 紧凑卡片内边距、消息间距 |
| `space.6` | 24px | 卡片/对话框默认内边距、区块间距 |
| `space.7` | 28px | 大卡片内边距过渡档 |
| `space.8` | 32px | 大区块间距、页面分区间距 |
| `space.9` | 36px | 过渡档（窄窗口页面边距） |
| `space.10` | 40px | 宽窗口页面横向边距 |
| `space.11` | 44px | 过渡档（大分区留白） |
| `space.12` | 48px | 页面级分区间距、大屏主区块间隔 |

### 4.2 尺寸 `size`

| 令牌 | 值 | 用途 |
| --- | --- | --- |
| `size.control.sm` | 32px | 紧凑密度控件（图标按钮、小芯片） |
| `size.control.md` | 40px | 默认控件高度（按钮、输入框、选择器） |
| `size.control.lg` | 48px | 顶栏/大号控件、触控优先场景 |
| `size.icon.sm/md/lg` | 16 / 20 / 24 px | 行内图标 / 按钮与导航图标 / 空状态主图标 |
| `size.focus.width`（新） | 2px | 焦点环宽度 |
| `size.focus.offset`（新） | 2px | 焦点环偏移 |

### 4.3 圆角 `radius-sm/md/lg/full`（v2：8/14/20/full）

| 令牌 | 值 | 用途 |
| --- | --- | --- |
| `radius.sm` | 8px | 标签、徽章、行内代码、代码块、紧凑 chip |
| `radius.md` | 14px | 按钮、输入框、侧栏项、检查器/列表项、Toast |
| `radius.lg` | 20px | 卡片、对话框、抽屉、消息卡片、命令面板、输入区容器 |
| `radius.full` | 9999px | 胶囊按钮、步骤胶囊、建议芯片、开关轨道、头像 |

### 4.4 字体 `font` / `typography`（v2 字阶）

| 令牌 | 值 | 用途 |
| --- | --- | --- |
| `font.family.sans` | `Segoe UI Variable Display, Segoe UI, Microsoft YaHei UI` | 界面正文与标题（中文回退微软雅黑 UI，无 Inter 依赖） |
| `font.family.mono` | `Cascadia Code, Consolas, Microsoft YaHei UI` | 代码、终端输出、行内代码 |
| `font.size.*` | meta 12 · code 13 · body 14 · section 15 · title 20 · display 30 | 语义化字号 |
| `font.leading.*` | tight 1.27 · compact 1.40 · dense 1.42 · snug 1.47 · code 1.54 · normal 1.57 · relaxed 1.70 | 行高倍率 |
| `font.weight.*` | regular 400 · medium 500 · semibold 600 · bold 700 | 标题字重更轻（title/section 用 600，仅 display 用 700） |
| `typography.display` | 30/38 w700 ls −0.6px（−0.02em） | 引导页主标题、欢迎文案 |
| `typography.title` | 20/28 w600（设计值 650，Flutter 取 w600）ls −0.2px | 页面/对话框/空状态标题 |
| `typography.section` | 15/22 w600 | 设置分组标题、检查器区块、顶栏标题 |
| `typography.body` | 14/22 w400 | 正文、消息正文、输入框 |
| `typography.bodyStrong` | 14/22 w600 | 强调、表单标签 |
| `typography.label` | 14/20 w600 | 按钮/导航项标签（旧名保留） |
| `typography.meta` | 12/17 w500 | 时间戳、元信息、徽章、快捷键提示 |
| `typography.code` | 13/20 等宽 | 代码块、行内代码、终端 |

> Flutter 的 `FontWeight` 只有 100 步进静态常量，设计稿 `title` 的 650 在实现中统一取 `FontWeight.w600`；`Segoe UI Variable Display` 支持可变字重时亦以 600 呈现。

### 4.5 阴影 `shadow-sm/md/lg`（亮/暗各一套，v2 低透明蓝灰）

| 令牌 | 亮色 | 暗色 | 用途 |
| --- | --- | --- | --- |
| `shadow.sm` | oklch(0.28 0.037 260 / 0.08)，y 1 · blur 3 | oklch(0.124 0.019 243 / 0.45)，y 1 · blur 3 | 可拖拽/浮层卡片、聚焦轻提升（按需，禁止所有卡片都加） |
| `shadow.md` | oklch(0.28 0.037 260 / 0.12)，y 4 · blur 16 | oklch(0.124 0.019 243 / 0.55)，y 6 · blur 16 | 下拉菜单、Popover、Toast |
| `shadow.lg` | oklch(0.28 0.037 260 / 0.18)，y 12 · blur 32 | oklch(0.124 0.019 243 / 0.68)，y 16 · blur 40 | 模态对话框、命令面板、抽屉 |

暗色主题以「表面分层（canvas → sidebar → surface → surfaceRaised）+ 1px `borderHairline`」表达层级，阴影只用于浮层。

### 4.6 层级 / 动效 / 断点（v2 未改动）

| 组 | 值 |
| --- | --- |
| `z.base/dropdown/sticky/modal/toast` | 0 / 1000 / 1100 / 1300 / 1400 |
| `motion.duration.fast/base/slow` | 150 / 200 / 300 ms（必须响应 `MediaQuery.disableAnimations`） |
| `motion.easing.standard/emphasized` | `[0.2, 0, 0, 1]` / `[0.05, 0.7, 0.1, 1]` |
| `breakpoint.sm/md/lg/xl` | 600 / 900 / 1200 / 1600 px（compact / medium / expanded / large / extraLarge） |

### 4.7 组件层 `component.*`

所有 `$value` 均为别名（DTCG 校验：0 个非别名、0 个 primitive 引用、`themes.light`/`themes.dark` 与默认 `color.semantic` 键集合一致）。

| 组件组 | 关键引用 |
| --- | --- |
| `component.focus`（新） | `ring`→`focusRing` · `width`→`size.focus.width` · `offset`→`size.focus.offset` |
| `component.button.primary/secondary/danger` | 圆角 `radius.md`；secondary hover/active→`overlayHover`/`overlayActive`、border→`border` |
| `component.button.ghost`（新） | `backgroundHover`→`overlayHover` · `backgroundActive`→`overlayActive` · `foreground`→`text` · `foregroundMuted`→`textMuted` · `radius`→`radius.md` · `minHeight`→`size.control.sm` |
| `component.input` | `background`→`surface` · `border`→`border`（≥3:1） · `placeholder`→`textMuted` · `focusRing`→`focusRing` · `radius`→`radius.md` |
| `component.card` | `border`→`borderHairline` · `backgroundHover`→`overlayHover` · `radius`→`radius.lg` · `shadow`→`shadow.sm` |
| `component.dialog` | `background`→`surfaceRaised` · `border`→`borderHairline` · `radius`→`radius.lg` · `shadow`→`shadow.lg` · `title`→`typography.title` |
| `component.toast` | `border`→`borderHairline` · `radius`→`radius.md` · `shadow`→`shadow.md` |
| `component.badge` | 状态 subt/ text 对；`radius`→`radius.full` |
| `component.nav` | `background`→`sidebar` · `foreground`→`sidebarText` · `foregroundMuted`→`sidebarTextMuted` · `itemSelectedBackground`→`sidebarActive` · `itemHoverBackground`→`overlayHover` · `border`→`borderSubtle` |
| `component.sidebar`（新） | `background`→`sidebar` · `foreground`→`sidebarText` · `foregroundMuted`→`sidebarTextMuted` · `border`→`borderSubtle` · `activeBackground`→`sidebarActive` · `hoverBackground`→`overlayHover` · `itemRadius`→`radius.md` · `sectionTitle`→`typography.meta` |
| `component.topbar`（新） | `background`→`surface` · `foreground`→`text` · `foregroundMuted`→`textMuted` · `border`→`borderSubtle` · `title`→`typography.section` · `meta`→`typography.meta` · `minHeight`→`size.control.lg` |
| `component.chat`（新） | `background`→`canvas` · `userBubbleBackground`→`chatUserBubble` · `userBubbleForeground`→`chatUserText` · `userBubbleRadius`→`radius.lg` · `assistantBackground`→`chatAssistantSurface` · `assistantBorder`→`borderHairline` · `assistantRadius`→`radius.lg` · `assistantPadding`→`space.4` · `messageGap`→`space.5` · `meta`→`typography.meta` · `body`→`typography.body` · `selection`→`selection` |
| `component.codeBlock`（新） | `background`→`codeBackground` · `border`→`codeBorder` · `foreground`→`text` · `typography`→`typography.code` · `radius`→`radius.sm` · `paddingX/Y`→`space.3/2` |
| `component.inspector`（新） | `background`→`surface` · `foreground`→`text` · `foregroundMuted`→`textMuted` · `border`→`borderSubtle` · `tabActiveForeground`→`text` · `tabInactiveForeground`→`textMuted` · `tabIndicator`→`primary` · `cardBackground`→`surfaceRaised` · `cardBorder`→`borderHairline` · `radius`→`radius.md` · `padding`→`space.4` |
| `component.palette`（新） | `background`→`surfaceRaised` · `border`→`borderHairline` · `selectedBackground`→`primarySubtle` · `selectedIndicator`→`primary` · `radius`→`radius.lg` · `shadow`→`shadow.lg` · `padding`→`space.3` |
| `component.onboarding`（新） | `heroBackground`→`heroSurface` · `stepActiveBackground`→`primarySubtle` · `stepActiveForeground`→`text` · `stepActiveBorder`→`primary` · `stepInactiveBackground`→`stepInactive` · `stepInactiveForeground`→`textMuted` · `cardBackground`→`surface` · `cardBorder`→`borderHairline` · `cardSelectedBackground`→`primarySubtle` · `cardSelectedBorder`→`primary` · `title`→`typography.display` |
| `component.emptyState`（新） | `heroBackground`→`heroSurface` · `foreground`→`text` · `foregroundMuted`→`textMuted` · `suggestionBackground`→`surface` · `suggestionBorder`→`borderHairline` · `suggestionHover`→`overlayHover` · `suggestionRadius`→`radius.full` · `title`→`typography.title` |
| `component.settings`（新） | `background`→`canvas` · `cardBackground`→`surface` · `cardBorder`→`borderHairline` · `cardRadius`→`radius.lg` · `cardPadding`→`space.5` · `sectionTitle`→`typography.section` · `label`→`typography.bodyStrong` · `footerBackground`→`surface` · `footerBorder`→`borderSubtle` |
| `component.composer`（新） | `background`→`surface` · `border`→`borderHairline` · `borderFocus`→`focusRing` · `foreground`→`text` · `placeholder`→`textMuted` · `hint`→`textMuted` · `radius`→`radius.lg` · `padding`→`space.3` |

## 5. 对比度检查表

**验证方法**：纯 Dart 临时脚本（运行后已删除，不留在仓库）读取 `gui/design/tokens.json`：

1. OKLCH → Oklab → LMS 立方 → 线性 sRGB（Björn Ottosson 标准矩阵）→ sRGB 传递函数 → hex；4 位小数 L/C + 1 位小数 H 的 primitive 全部精确还原到上表 hex，且全部落在 sRGB 色域内。
2. WCAG 2.x 相对亮度：线性 sRGB 截断到 `[0,1]` 后按 `0.2126R + 0.7152G + 0.0722B` 加权；对比度 `(L_hi + 0.05) / (L_lo + 0.05)`。
3. 阈值：正文文本 ≥ 4.5:1；非文本（交互边框、焦点环、实体图标/状态色、主按钮）≥ 3:1。
4. 结构校验：JSON 合法；`component.*` 全部为别名、0 个 primitive 引用、0 个悬空引用；`themes.light` / `themes.dark` 与 `color.semantic` 键集合完全一致（各 58 个）；无 `#000000` 语义色。

### 5.1 亮色主题（全部 PASS）

| 前景 | 背景 | 实测 | 阈值 | 结果 |
| --- | --- | --- | --- | --- |
| `text` | `canvas` | 16.49:1 | ≥4.5 | PASS |
| `textMuted` | `canvas` | 5.30:1 | ≥4.5 | PASS |
| `text` | `sidebar` | 15.87:1 | ≥4.5 | PASS |
| `textMuted` | `sidebar` | 5.10:1 | ≥4.5 | PASS |
| `text` | `surface` / `surfaceRaised` | 17.85:1 | ≥4.5 | PASS |
| `textMuted` | `surface` / `surfaceRaised` | 5.74:1 | ≥4.5 | PASS |
| `sidebarText` | `sidebar` | 15.87:1 | ≥4.5 | PASS |
| `sidebarTextMuted` | `sidebar` | 5.10:1 | ≥4.5 | PASS |
| `text` | `sidebarActive` | 15.59:1 | ≥4.5 | PASS |
| `text` | `primarySubtle` | 15.72:1 | ≥4.5 | PASS |
| `chatUserText` | `chatUserBubble` | 15.72:1 | ≥4.5 | PASS |
| `text` | `chatAssistantSurface` | 17.85:1 | ≥4.5 | PASS |
| `textMuted` | `chatAssistantSurface` | 5.74:1 | ≥4.5 | PASS |
| `text` | `codeBackground` | 16.30:1 | ≥4.5 | PASS |
| `text` | `heroSurface` | 16.19:1 | ≥4.5 | PASS |
| `textMuted` | `heroSurface` | 5.20:1 | ≥4.5 | PASS |
| `textMuted` | `stepInactive` | 4.88:1 | ≥4.5 | PASS |
| `border`（交互控件） | `surface` | 3.47:1 | ≥3.0 | PASS |
| `border`（交互控件） | `canvas` | 3.20:1 | ≥3.0 | PASS |
| `focusRing` | `surface` | 3.68:1 | ≥3.0 | PASS |
| `focusRing` | `canvas` | 3.40:1 | ≥3.0 | PASS |
| `focusRing` | `sidebar` | 3.27:1 | ≥3.0 | PASS |
| `primaryOn` | `primary` | 4.76:1 | ≥4.5 | PASS |
| `primaryOn` | `primaryHover` | 5.36:1 | ≥4.5 | PASS |
| `primaryOn` | `primaryActive` | 7.27:1 | ≥4.5 | PASS |
| `primary`（非文本） | `surface` | 4.76:1 | ≥3.0 | PASS |
| `primary`（非文本） | `canvas` | 4.40:1 | ≥3.0 | PASS |
| `successOn` | `success` | 5.02:1 | ≥4.5 | PASS |
| `successOn` | `successHover` | 7.13:1 | ≥4.5 | PASS |
| `successOn` | `successActive` | 9.11:1 | ≥4.5 | PASS |
| `successText` | `successSubtle` | 6.49:1 | ≥4.5 | PASS |
| `successText` | `surface` | 7.13:1 | ≥4.5 | PASS |
| `successText` | `canvas` | 6.59:1 | ≥4.5 | PASS |
| `success`（非文本） | `surface` | 5.02:1 | ≥3.0 | PASS |
| `success`（非文本） | `canvas` | 4.63:1 | ≥3.0 | PASS |
| `warningOn` | `warning` | 4.60:1 | ≥4.5 | PASS |
| `warningOn` | `warningHover` | 7.81:1 | ≥4.5 | PASS |
| `warningOn` | `warningActive` | 6.45:1 | ≥4.5 | PASS |
| `warningText` | `warningSubtle` | 4.51:1 | ≥4.5 | PASS |
| `warningText` | `surface` | 5.02:1 | ≥4.5 | PASS |
| `warningText` | `canvas` | 4.64:1 | ≥4.5 | PASS |
| `warning`（非文本） | `surface` | 3.65:1 | ≥3.0 | PASS |
| `warning`（非文本） | `canvas` | 3.37:1 | ≥3.0 | PASS |
| `dangerOn` | `danger` | 4.83:1 | ≥4.5 | PASS |
| `dangerOn` | `dangerHover` | 6.47:1 | ≥4.5 | PASS |
| `dangerOn` | `dangerActive` | 8.31:1 | ≥4.5 | PASS |
| `dangerText` | `dangerSubtle` | 5.30:1 | ≥4.5 | PASS |
| `dangerText` | `surface` | 6.47:1 | ≥4.5 | PASS |
| `dangerText` | `canvas` | 5.98:1 | ≥4.5 | PASS |
| `danger`（非文本） | `surface` | 4.83:1 | ≥3.0 | PASS |
| `danger`（非文本） | `canvas` | 4.46:1 | ≥3.0 | PASS |
| `infoOn` | `info` | 5.17:1 | ≥4.5 | PASS |
| `infoOn` | `infoHover` | 6.70:1 | ≥4.5 | PASS |
| `infoOn` | `infoActive` | 8.72:1 | ≥4.5 | PASS |
| `infoText` | `infoSubtle` | 5.49:1 | ≥4.5 | PASS |
| `infoText` | `surface` | 6.70:1 | ≥4.5 | PASS |
| `infoText` | `canvas` | 6.19:1 | ≥4.5 | PASS |
| `info`（非文本） | `surface` | 5.17:1 | ≥3.0 | PASS |
| `info`（非文本） | `canvas` | 4.77:1 | ≥3.0 | PASS |

### 5.2 暗色主题（全部 PASS）

| 前景 | 背景 | 实测 | 阈值 | 结果 |
| --- | --- | --- | --- | --- |
| `text` | `canvas` | 16.56:1 | ≥4.5 | PASS |
| `textMuted` | `canvas` | 8.74:1 | ≥4.5 | PASS |
| `text` | `sidebar` | 16.08:1 | ≥4.5 | PASS |
| `textMuted` | `sidebar` | 8.48:1 | ≥4.5 | PASS |
| `text` | `surface` | 15.13:1 | ≥4.5 | PASS |
| `textMuted` | `surface` | 7.98:1 | ≥4.5 | PASS |
| `text` | `surfaceRaised` | 13.90:1 | ≥4.5 | PASS |
| `textMuted` | `surfaceRaised` | 7.33:1 | ≥4.5 | PASS |
| `sidebarText` | `sidebar` | 16.08:1 | ≥4.5 | PASS |
| `sidebarTextMuted` | `sidebar` | 8.48:1 | ≥4.5 | PASS |
| `text` | `sidebarActive` | 11.31:1 | ≥4.5 | PASS |
| `text` | `primarySubtle` | 11.65:1 | ≥4.5 | PASS |
| `chatUserText` | `chatUserBubble` | 11.30:1 | ≥4.5 | PASS |
| `text` | `chatAssistantSurface` | 15.13:1 | ≥4.5 | PASS |
| `textMuted` | `chatAssistantSurface` | 7.98:1 | ≥4.5 | PASS |
| `text` | `codeBackground` | 16.22:1 | ≥4.5 | PASS |
| `text` | `heroSurface` | 15.06:1 | ≥4.5 | PASS |
| `textMuted` | `heroSurface` | 7.94:1 | ≥4.5 | PASS |
| `textMuted` | `stepInactive` | 7.34:1 | ≥4.5 | PASS |
| `border`（交互控件） | `surface` | 3.25:1 | ≥3.0 | PASS |
| `border`（交互控件） | `canvas` | 3.56:1 | ≥3.0 | PASS |
| `focusRing` | `surface` | 9.78:1 | ≥3.0 | PASS |
| `focusRing` | `canvas` | 10.71:1 | ≥3.0 | PASS |
| `focusRing` | `sidebar` | 10.40:1 | ≥3.0 | PASS |
| `primaryOn` | `primary` | 9.16:1 | ≥4.5 | PASS |
| `primaryOn` | `primaryHover` | 11.42:1 | ≥4.5 | PASS |
| `primaryOn` | `primaryActive` | 6.82:1 | ≥4.5 | PASS |
| `primary`（非文本） | `surface` | 9.78:1 | ≥3.0 | PASS |
| `primary`（非文本） | `canvas` | 10.71:1 | ≥3.0 | PASS |
| `successOn` | `success` | 8.55:1 | ≥4.5 | PASS |
| `successOn` | `successHover` | 10.62:1 | ≥4.5 | PASS |
| `successOn` | `successActive` | 6.54:1 | ≥4.5 | PASS |
| `successText` | `successSubtle` | 9.79:1 | ≥4.5 | PASS |
| `successText` | `surface` | 12.59:1 | ≥4.5 | PASS |
| `successText` | `canvas` | 13.78:1 | ≥4.5 | PASS |
| `success`（非文本） | `surface` | 10.15:1 | ≥3.0 | PASS |
| `success`（非文本） | `canvas` | 11.11:1 | ≥3.0 | PASS |
| `warningOn` | `warning` | 10.05:1 | ≥4.5 | PASS |
| `warningOn` | `warningHover` | 11.64:1 | ≥4.5 | PASS |
| `warningOn` | `warningActive` | 7.81:1 | ≥4.5 | PASS |
| `warningText` | `warningSubtle` | 9.61:1 | ≥4.5 | PASS |
| `warningText` | `surface` | 12.26:1 | ≥4.5 | PASS |
| `warningText` | `canvas` | 13.42:1 | ≥4.5 | PASS |
| `warning`（非文本） | `surface` | 10.59:1 | ≥3.0 | PASS |
| `warning`（非文本） | `canvas` | 11.59:1 | ≥3.0 | PASS |
| `dangerOn` | `danger` | 6.76:1 | ≥4.5 | PASS |
| `dangerOn` | `dangerHover` | 9.86:1 | ≥4.5 | PASS |
| `dangerOn` | `dangerActive` | 4.97:1 | ≥4.5 | PASS |
| `dangerText` | `dangerSubtle` | 8.38:1 | ≥4.5 | PASS |
| `dangerText` | `surface` | 9.31:1 | ≥4.5 | PASS |
| `dangerText` | `canvas` | 10.20:1 | ≥4.5 | PASS |
| `danger`（非文本） | `surface` | 6.39:1 | ≥3.0 | PASS |
| `danger`（非文本） | `canvas` | 7.00:1 | ≥3.0 | PASS |
| `infoOn` | `info` | 7.23:1 | ≥4.5 | PASS |
| `infoOn` | `infoHover` | 10.19:1 | ≥4.5 | PASS |
| `infoOn` | `infoActive` | 5.00:1 | ≥4.5 | PASS |
| `infoText` | `infoSubtle` | 8.45:1 | ≥4.5 | PASS |
| `infoText` | `surface` | 9.80:1 | ≥4.5 | PASS |
| `infoText` | `canvas` | 10.73:1 | ≥4.5 | PASS |
| `info`（非文本） | `surface` | 6.95:1 | ≥3.0 | PASS |
| `info`（非文本） | `canvas` | 7.61:1 | ≥3.0 | PASS |

### 5.3 调色过程中的修正记录

- 亮色 `primary` 初稿 `#0891b2` 配 `#ffffff` 仅 3.68:1（<4.5）→ 实体主色改为 `primary.550` `#0b7d99`（4.76:1）；`#0891b2` 保留为 `focusRing`（对 surface 3.68:1 ≥3:1）。
- 亮色 `success` 初稿 `#16a34a` 配白字 3.30:1 → 实体顺延至 `#15803d`（5.02:1），hover/active 取 `#166534` / `#14532d`。
- 亮色 `warning` 初稿 `#d97706` 对 canvas 2.94:1（<3:1）→ 调整为 `#cc6d05`（3.37:1），配深色前景 `warningOn` `#2b1a02` 4.60:1；hover/active 提亮为 `#f59e0b` / `#e88a08` 保持深字 ≥6:1。
- 亮色 `warningText` `#b45309` 对 `warningSubtle` `#fef3c7` 为 4.51:1（贴线通过）→ 使用中若需更宽裕，实现侧可改用 `warning.800` `#92400e`（预计 6.2:1），令牌取值保持不变以对齐冻结稿。
- 深色 `textMuted` 冻结稿 `#9fb0c4` 已落入 `neutral.425`，对暗色 canvas/surface 均 ≥7.9:1（满足「暗色主要文本 ≥7」的更高目标：主文本 15.1–16.6:1、辅助文本 7.3–8.7:1）。
- 交互边框 `border` 若直接采用冻结稿 `#dfe5ee`（对白 1.3:1）将跌破非文本 3:1 → 拆分出 `borderHairline`（面板描边）与 `border`（控件边框 `#7c8ba0` / `#5b6b80`，3.25–3.56:1）。
- 所有 primitive OKLCH 以 4 位小数 L/C + 1 位小数 H 存储，脚本回算 87 个目标色与上表 hex 100% 一致，全部在 sRGB 色域内；无 `#000000`。
