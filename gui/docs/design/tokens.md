# 1t-code GUI 设计令牌（Design Tokens）v3 — Studio Ink v3 · Linear 式紧凑工作台

- 源文件：[tokens.json](../../design/tokens.json)（W3C DTCG Design Tokens Format Module 2025.10，单文件三层 `primitive → semantic → component`，主题映射位于顶层 `themes.light` / `themes.dark` / `themes.highContrastLight` / `themes.highContrastDark`）
- 设计系统基线：Material 3 Expressive / Flutter Material（窗口尺寸类 `compact / medium / expanded / large / extraLarge`）
- 视觉方向 v3：在 v2「Studio Ink（墨蓝工作室）」上做**去卡片化增量调整**，落到 critique-v3 推荐的 **B「Linear 式紧凑工作台」**：内容区靠表面色阶 + 1px hairline + 留白分组，阴影只给浮层；助手消息去卡片（裸文本列 760）；引导/设置/空态/检查器/侧栏改行列表；圆角收敛；字体族区分 Display/Text/Mono。
- 依据：[research/benchmark.md](research/benchmark.md)、[research/flutter-desktop.md](research/flutter-desktop.md)、[research/navigation-settings.md](research/navigation-settings.md)、[critique-v3.md](critique-v3.md)、[redesign-v2.md](redesign-v2.md)
- 消费规则：组件与业务代码只引用 `color.semantic.*`、基础标尺（`space / size / radius / font / typography / shadow / motion / z / breakpoint`）或 `component.*`；禁止直接引用 `color.primitive.*`，禁止字面量色值、散落像素值与魔法层级数值。`component.*` 全部为别名（0 个非别名、0 个 primitive 引用、0 个悬空引用，已脚本校验）。

## 0. v2 → v3 变更总览

| 领域 | v2 | v3 | 说明 |
| --- | --- | --- | --- |
| 表面/层次 | 卡片（surface + borderHairline + shadow）分组 | 新增 `panel / panelHeader / rowHover / rowSelected / divider / toolbarBg / codeInlineBg / badgeNeutral* / kbd* / scrollbar* / input* / scrim / borderOverlay / transparent` | 去卡片化；行列表 + hairline + 色阶 |
| 废弃（保留兼容） | — | `chatAssistantSurface`、`heroSurface`、`bubbleAssist` 标注 v3 不使用；`component.card` 降级为仅独立对象/浮层 | 不删除字段，避免破坏 v2 兼容 |
| 阴影 | sm 8% / md 12% / lg 18%（亮），内容卡片也加 | sm 4%（y1 blur2）/ md 10% / lg 16%；**内容面板 0 阴影**，浮层只投影不描边 | 浮层 `borderOverlay` 普通透明，HC 才显示描边 |
| 圆角 | 8 / 14 / 20 / full | **6 / 10 / 14 / 20 / full**（`radiusSm=6, radiusMd=10, radiusLg=14, radiusXl=20(新)`） | 行/小控件 6；按钮/输入 10；容器/输入区 14；弹层 20 |
| 控件尺寸 | 32 / 40 / 48 | **28 / 32 / 40**；新增 `size.hit.min=40`、`size.row.compact/standard/comfortable=28/36/48`、`size.kbd.height=18`、`size.contentMaxWidth=760` | 紧凑工作台；热区 ≥40 由 padding 保证 |
| 字体族 | `sans = Segoe UI Variable Display`（全量） | `display = Segoe UI Variable Display`（仅 ≥20 大标题）、`text = Segoe UI Variable Text`（正文/控件/18 标题）、`sans` 兼容别名=text、`mono = Cascadia Code` | 修复小字用 Display 光学尺寸发虚 |
| 字阶 | 12 / 13 / 14 / 15 / 20 / 30 | **11 / 12 / 13 / 14 / 15 / 18 / 26**（新增 micro 11；title 20→18；display 30→26；section 保留 15） | 不引入低于 11px 的文字；层级 w600 封顶 |
| 对比度 | 亮/暗 + HC（Dart 内） | 全部新增/调整字段在亮/暗/高对比重算，HC 映射同步写入 `tokens.json` | 正文 ≥4.5（HC ≥7）、非文本 ≥3（HC ≥4.5） |

> 关于 section 字号：协调者建议 `section 14/22 w600`，v3 最终保留 **15/22 w600**，原因：critique-v3 §6.4 要求「字号档位中必须存在 15–16 的中间层」；14 w600 由 `bodyStrong / label` 承担。其余字阶按建议执行。`display` 设计稿建议 w650，但 Flutter `FontWeight` 只有 100 步进常量且中文回退 Microsoft YaHei UI 无 w500/w600 字面（会合成 Bold），故统一 **w600**。

## 1. 主题与文件结构

| 顶层分组 | 说明 |
| --- | --- |
| `color.primitive` | 原始色阶（OKLCH 对象 `{colorSpace, components:[L,C,H], alpha}`）；v3 仅在 `scrim` 新增 `clear`（alpha 0，RGB 基准 #1e293b，避免 #000000）。仅 semantic / themes 可引用 |
| `color.semantic` | 语义角色（默认 = 亮色映射），**77 个**键：v2 的 57 个全部保留，新增 20 个（见 §2.6） |
| `space / size / radius / font / typography` | 间距 4 基数（4..56）；尺寸（控件 28/32/40、行 28/36/48、热区 40、键帽 18、内容宽 760、图标 16/20/24、焦点 2/2）；圆角 6/10/14/20/full；字体族与字阶 |
| `shadow` | 阴影层级 v3（默认亮色；只给浮层） |
| `motion / z / breakpoint` | 未改动（150/200/300ms、1000/1100/1300/1400、600/900/1200/1600） |
| `component` | 所有 `$value` 均为 `{…}` 别名；v3 更新既有组并新增 `row` / `kbd` 组 |
| `themes` | `light` / `dark` / `highContrastLight` / `highContrastDark`：只覆盖 `color.semantic.*`（各 77 键）与 `shadow.*`，不复制/不修改 primitive |

Flutter 侧按主题解析：`themes[theme].color.semantic[key]` 覆盖默认 `color.semantic[key]`，再解析其 `{color.primitive.*}` 别名得到最终 OKLCH 颜色；`shadow` 同理取 `themes[theme].shadow.sm/md/lg`。

## 2. 颜色语义令牌表（亮色 / 暗色）

> hex 为 OKLCH → sRGB 换算结果；alpha 令牌在 §2.7 单列。v2 已有令牌的色值全部保持不变（主色/状态色仍为 v2 达标色值）。

### 2.1 表面、文本与分隔（含 v3 新增）

| 令牌（`color.semantic.*`） | 亮色 | 暗色 | 用途 |
| --- | --- | --- | --- |
| `canvas` | `#f4f6f9` | `#0a0e13` | 页面画布底色（= 旧 `bg`） |
| `bg` | `#f4f6f9` | `#0a0e13` | 等价 `canvas` |
| `sidebar` | `#eef2f6` | `#0d1219` | 左侧栏底色 |
| `surface` | `#ffffff` | `#121922` | 面板/输入区容器/浮层内控件表面 |
| `surfaceRaised` | `#ffffff` | `#18212c` | 浮层：对话框、菜单、命令面板、Toast |
| `panel` | `#ffffff` | `#121922` | **v3**：非卡片面板表面（检查器/设置内容等；与 surface 同值） |
| `panelHeader` | `#f4f6f9` | `#0a0e13` | **v3**：面板头部/工具栏退一档底色（与 canvas 同色阶） |
| `text` | `#0f172a` | `#e7eef7` | 正文、标题、标签主文本 |
| `textMuted` | `#5b6779` | `#9fb0c4` | 辅助说明、元信息、占位符、未选中页签 |
| `textDisabled` | `#94a3b8` | `#64748b` | 禁用态文本与图标 |
| `textInverse` | `#f4f6f9` | `#0a0e13` | 反色背景上的文本 |
| `bgDisabled` | `#e8edf4` | `#1c2634` | 禁用态控件背景 |
| `borderHairline` | `#dfe5ee` | `#263242` | 区域/面板 1px 边界（不承担控件边界） |
| `border` | `#7c8ba0` | `#5b6b80` | 交互控件边框（≥3:1） |
| `borderSubtle` | `#ebeff5` | `#1c2634` | 最弱装饰分割线（旧名，v3 用 `divider`） |
| `divider` | `#ebeff5` | `#1c2634` | **v3**：行内/组内 1px 分隔线（= borderSubtle 同值别名，装饰性，豁免 3:1） |
| `focusRing` | `#0891b2` | `#22d3ee` | 键盘焦点环（≥3:1） |
| `selection` | `#bae6f5` | `#155e75` | 文本选中底色 |
| `toolbarBg` | `#f4f6f9` | `#0a0e13` | **v3**：顶栏/工具栏背景（与 canvas 同色阶） |
| `inputBg` | `#f4f6f9` | `#0a0e13` | **v3**：输入框/字段 tonal 内凹底色 |
| `inputBorder` | `#7c8ba0` | `#5b6b80` | **v3**：输入框默认边框（= border 同值别名，≥3:1） |
| `inputBorderFocus` | `#0891b2` | `#22d3ee` | **v3**：输入框聚焦边框/外环（= focusRing 同值别名） |
| `codeInlineBg` | `#ebeff5` | `#1c2634` | **v3**：行内代码芯片底色（区别于代码块 `codeBackground`） |

### 2.2 品牌主色（保持不变）

| 令牌 | 亮色 | 暗色 | 用途 |
| --- | --- | --- | --- |
| `primary` | `#0b7d99` | `#22d3ee` | 主按钮背景、主色强调（亮色白字 4.76:1） |
| `primaryHover` | `#0e7490` | `#67e8f9` | hover |
| `primaryActive` | `#155e75` | `#06b6d4` | 按下/激活 |
| `primaryOn` | `#ffffff` | `#04222b` | primary 系列之上的前景 |
| `primarySubtle` | `#e0f4fa` | `#093240` | 主色弱背景 |

### 2.3 侧栏、行与对话

| 令牌 | 亮色 | 暗色 | 用途 |
| --- | --- | --- | --- |
| `sidebarText` | `#0f172a` | `#e7eef7` | 侧栏主文本与品牌名 |
| `sidebarTextMuted` | `#5b6779` | `#9fb0c4` | 侧栏辅助文本、分组标题 |
| `sidebarActive` | `#dff3fa` | `#0f3442` | 侧栏当前会话/入口激活底色 |
| `rowHover` | 见 §2.7 | 见 §2.7 | **v3**：行 hover 蒙层（= overlayHover 同值别名） |
| `rowSelected` | `#e0f4fa` | `#093240` | **v3**：列表/选择器/引导选项选中行底色（= primarySubtle 同值别名；配左侧 2px primary 条） |
| `chatUserBubble` | `#e0f4fa` | `#0f3442` | 用户消息气泡底色（v3 保留：用户气泡是合法卡片） |
| `chatUserText` | `#0f172a` | `#e7eef7` | 用户气泡内文本 |
| `chatAssistantSurface` | `#ffffff` | `#121922` | v2 助手卡片底色；**v3 不使用**（助手消息改裸文本列） |
| `bubbleAssist` | `#ffffff` | `#121922` | v3 新增但弃用：助手去卡片后无需助手气泡底；新代码勿引用 |
| `codeBackground` | `#f1f5f9` | `#0b1118` | 代码块底色 |
| `codeBorder` | `#dfe5ee` | `#1c2634` | 代码块描边 |
| `heroSurface` | `#edf5fa` | `#0f1a24` | v2 引导/空态衬底；**v3 不使用**（改用 sidebar/canvas + hairline/留白） |
| `stepInactive` | `#e8edf4` | `#16212e` | 引导未激活节点/轨道备用底色（v3 步骤条以纯文字为主） |

### 2.4 状态色（保持不变，成组：实体 / hover / active / subtle / text / on）

| 令牌 | 亮色 | 暗色 | 用途 |
| --- | --- | --- | --- |
| `success` | `#15803d` | `#4ade80` | 成功实体色 |
| `successHover` | `#166534` | `#86efac` | hover |
| `successActive` | `#14532d` | `#22c55e` | active |
| `successSubtle` | `#dcfce7` | `#143323` | 成功弱背景 |
| `successText` | `#166534` | `#86efac` | 成功提示文本/图标 |
| `successOn` | `#ffffff` | `#052e16` | 实体色之上前景 |
| `warning` | `#cc6d05` | `#fbbf24` | 警告实体色 |
| `warningHover` | `#f59e0b` | `#fcd34d` | hover |
| `warningActive` | `#e88a08` | `#f59e0b` | active |
| `warningSubtle` | `#fef3c7` | `#3a2a0a` | 警告弱背景 |
| `warningText` | `#b45309` | `#fcd34d` | 警告提示文本/图标 |
| `warningOn` | `#2b1a02` | `#2b1a02` | 警告实体之上前景 |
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

### 2.5 徽章、键帽、滚动条（v3 新增）

| 令牌 | 亮色 | 暗色 | 用途 |
| --- | --- | --- | --- |
| `badgeNeutralBg` | `#e8edf4` | `#1c2634` | 中性徽章/来源标签底色（default / 内置） |
| `badgeNeutralText` | `#5b6779` | `#9fb0c4` | 中性徽章文本 |
| `kbdBg` | `#eef2f6` | `#18212c` | 快捷键键帽底色 |
| `kbdBorder` | `#7c8ba0` | `#7c8ba0` | 键帽描边（≥3:1） |
| `scrollbarThumb` | `#7c8ba0` | `#5b6b80` | 滚动条滑块默认（≥3:1） |
| `scrollbarThumbHover` | `#5b6b80` | `#7c8ba0` | 滚动条滑块 hover/拖动 |

### 2.6 新增 20 个语义令牌清单

`panel` · `panelHeader` · `rowHover` · `rowSelected` · `bubbleAssist`（弃用） · `codeInlineBg` · `divider` · `scrim` · `badgeNeutralBg` · `badgeNeutralText` · `kbdBg` · `kbdBorder` · `scrollbarThumb` · `scrollbarThumbHover` · `toolbarBg` · `inputBg` · `inputBorder` · `inputBorderFocus` · `borderOverlay` · `transparent`

降级（保留字段，v3 不使用）：`chatAssistantSurface`、`heroSurface`、`bubbleAssist`。`component.card` 同步降级（仅独立对象/浮层可用）。

### 2.7 遮罩与半透明令牌（alpha）

| 令牌 | 亮色 | 暗色 | 说明 |
| --- | --- | --- | --- |
| `overlay` | `#0f172a` @ 0.48 | `#02060b` @ 0.70 | v2 模态遮罩（保留；新代码用 `scrim`） |
| `overlayHover` | `#0f172a` @ 0.06 | `#e7eef7` @ 0.07 | v2 通用 hover（保留；新代码可读 `rowHover`） |
| `overlayActive` | `#0f172a` @ 0.10 | `#e7eef7` @ 0.10 | 通用按下蒙层 |
| `rowHover` | `#0f172a` @ 0.06 | `#e7eef7` @ 0.07 | = overlayHover 同值别名 |
| `scrim` | `#0f172a` @ 0.48 | `#02060b` @ 0.70 | = overlay 同值别名 |
| `borderOverlay` | 透明（`#1e293b` @ 0.00） | 透明（`#1e293b` @ 0.00） | 浮层描边占位；**HC 覆盖为 `borderHairline`**（`#7c8ba0`） |
| `transparent` | 透明（`#1e293b` @ 0.00） | 透明（`#1e293b` @ 0.00） | 幽灵底/去卡片化背景占位；所有主题恒透明 |

### 2.8 原始色阶（v3 未改动，新增 `scrim.clear`）

| 色阶 | 步进与 hex |
| --- | --- |
| `neutral`（H≈250–266） | 0 `#ffffff` · 50 `#f4f6f9` · 100 `#eef2f6` · 150 `#ebeff5` · 175 `#e7eef7` · 200 `#dfe5ee` · 300 `#c7d0dc` · 400 `#94a3b8` · 425 `#9fb0c4` · 450 `#7c8ba0` · 500 `#64748b` · 550 `#5b6b80` · 600 `#5b6779` · 650 `#4d5d72` · 700 `#334155` · 750 `#263242` · 800 `#1c2634` · 850 `#18212c` · 900 `#121922` · 910 `#0f172a` · 920 `#0d1219` · 950 `#0a0e13` · 980 `#070a0e` |
| `ink`（H≈220–257） | 50 `#f1f5f9` · 100 `#e8edf4` · 250 `#dff3fa` · 300 `#edf5fa` · 700 `#0f1a24` · 800 `#0b1118` · 850 `#16212e` · 900 `#0f3442` |
| `primary`（H≈207–226） | 50 `#e0f4fa` · 100 `#bae6f5` · 200 `#7dd3ea` · 300 `#67e8f9` · 400 `#22d3ee` · 450 `#06b6d4` · 500 `#0891b2` · 550 `#0b7d99` · 600 `#0e7490` · 700 `#155e75` · 800 `#114b5e` · 850 `#093240` · 900 `#062a36` · 950 `#04222b` |
| `success`（H≈149–159） | 100 `#dcfce7` · 200 `#bbf7d0` · 300 `#86efac` · 400 `#4ade80` · 500 `#22c55e` · 600 `#16a34a` · 700 `#15803d` · 800 `#166534` · 850 `#14532d` · 900 `#143323` · 950 `#052e16` |
| `warning`（H≈46–96） | 100 `#fef3c7` · 200 `#fde68a` · 300 `#fcd34d` · 400 `#fbbf24` · 500 `#f59e0b` · 550 `#e88a08` · 640 `#cc6d05` · 700 `#b45309` · 800 `#92400e` · 900 `#3a2a0a` · 950 `#2b1a02` |
| `danger`（H≈18–27） | 100 `#fee2e2` · 200 `#fecaca` · 300 `#fca5a5` · 400 `#f87171` · 500 `#ef4444` · 600 `#dc2626` · 700 `#b91c1c` · 800 `#991b1b` · 900 `#3b1717` · 950 `#2a0505` |
| `info`（H≈252–266） | 100 `#dbeafe` · 200 `#bfdbfe` · 300 `#93c5fd` · 400 `#60a5fa` · 500 `#3b82f6` · 600 `#2563eb` · 700 `#1d4ed8` · 800 `#1e40af` · 900 `#14263f` · 950 `#06142b` |
| `scrim` | `base` `#0f172a` @0.48 · `strong` `#02060b` @0.70 · `hoverLight` `#0f172a` @0.06 · `activeLight` `#0f172a` @0.10 · `hoverDark` `#e7eef7` @0.07 · `activeDark` `#e7eef7` @0.10 · `clear`（v3）`#1e293b` @0.00 |

### 2.9 高对比主题映射（v3 写入 `tokens.json`）

与 `AppTokens.highContrastLight / highContrastDark` 一一对应；正文 ≥7:1、非文本 ≥4.5:1、阴影全透明、`borderOverlay = borderHairline`、`transparent` 恒透明。

| 令牌 | HC 亮色 | HC 暗色 |
| --- | --- | --- |
| `canvas / bg` | `#f4f6f9` | `#0a0e13` |
| `sidebar` | `#eef2f6` | `#0d1219` |
| `surface / surfaceRaised / panel` | `#ffffff` | `#121922` / `#18212c` / `#121922` |
| `panelHeader` | `#f4f6f9` | `#0a0e13` |
| `text` | `#070a0e` | `#ffffff` |
| `textMuted` | `#334155` | `#c7d0dc` |
| `sidebarText / sidebarTextMuted` | `#070a0e` / `#334155` | `#ffffff` / `#c7d0dc` |
| `border` | `#334155` | `#94a3b8` |
| `borderHairline` | `#7c8ba0` | `#7c8ba0` |
| `divider` | `#94a3b8` | `#64748b` |
| `focusRing / inputBorderFocus / primary` | `#0e7490` | `#67e8f9` |
| `rowSelected` | `#e0f4fa` | `#093240` |
| `rowHover / overlayHover` | `#0f172a` @0.06 | `#e7eef7` @0.07 |
| `codeInlineBg` | `#ebeff5` | `#263242` |
| `badgeNeutralBg / badgeNeutralText` | `#ebeff5` / `#1c2634` | `#263242` / `#ffffff` |
| `kbdBg / kbdBorder` | `#ffffff` / `#334155` | `#1c2634` / `#94a3b8` |
| `scrollbarThumb / scrollbarThumbHover` | `#5b6b80` / `#334155` | `#c7d0dc` / `#e7eef7` |
| `toolbarBg` | `#f4f6f9` | `#0a0e13` |
| `inputBg / inputBorder` | `#ffffff` / `#334155` | `#0a0e13` / `#94a3b8` |
| `borderOverlay` | `#7c8ba0` @1.0 | `#7c8ba0` @1.0 |
| `status` | 沿用现有 HC（success `#166534`/`#86efac`…，见 `tokens.json` themes） | 沿用现有 HC |

> 换算备注：`primary.800` 在 `tokens.json` 中 OKLCH 换算为 `#124b5e`，现有 Dart HC 亮色 `primaryActive` 写 `#114B5E`（差 1 级舍入），theme worker 可保留现有常量或统一按换算值。

## 3. `AppTokens` 字段 → v3 新值表（供 impl-theme 直接照抄）

`gui/lib/src/ui/theme/app_tokens.dart` 现有 57 个颜色字段**全部保留**且色值不变；新增 20 个颜色字段；3 个阴影字段取值调整；标尺 getter 按 §4 调整。构造器 / `copyWith` / `lerp` / `_semantic` 测试映射需同步扩展。

### 3.1 新增颜色字段（20 个）

| AppTokens 字段 | 亮色 | 暗色 | HC 亮色 | HC 暗色 |
| --- | --- | --- | --- | --- |
| `panel` | `0xFFFFFFFF` | `0xFF121922` | `0xFFFFFFFF` | `0xFF121922` |
| `panelHeader` | `0xFFF4F6F9` | `0xFF0A0E13` | `0xFFF4F6F9` | `0xFF0A0E13` |
| `rowHover` | `0x0F0F172A` | `0x12E7EEF7` | `0x0F0F172A` | `0x12E7EEF7` |
| `rowSelected` | `0xFFE0F4FA` | `0xFF093240` | `0xFFE0F4FA` | `0xFF093240` |
| `bubbleAssist`（弃用） | `0xFFFFFFFF` | `0xFF121922` | `0xFFFFFFFF` | `0xFF121922` |
| `codeInlineBg` | `0xFFEBEFF5` | `0xFF1C2634` | `0xFFEBEFF5` | `0xFF263242` |
| `divider` | `0xFFEBEFF5` | `0xFF1C2634` | `0xFF94A3B8` | `0xFF64748B` |
| `scrim` | `0x7A0F172A` | `0xB302060B` | `0x7A0F172A` | `0xB302060B` |
| `badgeNeutralBg` | `0xFFE8EDF4` | `0xFF1C2634` | `0xFFEBEFF5` | `0xFF263242` |
| `badgeNeutralText` | `0xFF5B6779` | `0xFF9FB0C4` | `0xFF1C2634` | `0xFFFFFFFF` |
| `kbdBg` | `0xFFEEF2F6` | `0xFF18212C` | `0xFFFFFFFF` | `0xFF1C2634` |
| `kbdBorder` | `0xFF7C8BA0` | `0xFF7C8BA0` | `0xFF334155` | `0xFF94A3B8` |
| `scrollbarThumb` | `0xFF7C8BA0` | `0xFF5B6B80` | `0xFF5B6B80` | `0xFFC7D0DC` |
| `scrollbarThumbHover` | `0xFF5B6B80` | `0xFF7C8BA0` | `0xFF334155` | `0xFFE7EEF7` |
| `toolbarBg` | `0xFFF4F6F9` | `0xFF0A0E13` | `0xFFF4F6F9` | `0xFF0A0E13` |
| `inputBg` | `0xFFF4F6F9` | `0xFF0A0E13` | `0xFFFFFFFF` | `0xFF0A0E13` |
| `inputBorder` | `0xFF7C8BA0` | `0xFF5B6B80` | `0xFF334155` | `0xFF94A3B8` |
| `inputBorderFocus` | `0xFF0891B2` | `0xFF22D3EE` | `0xFF0E7490` | `0xFF67E8F9` |
| `borderOverlay` | `0x001E293B` | `0x001E293B` | `0xFF7C8BA0` | `0xFF7C8BA0` |
| `transparent` | `0x001E293B` | `0x001E293B` | `0x001E293B` | `0x001E293B` |

> alpha 十六进制：0.06→0x0F、0.07→0x12、0.48→0x7A、0.70→0xB3；透明用 `0x001E293B`（RGB 取透明基准色 #1e293b，非 #000000，以通过「无纯黑」测试）。

### 3.2 阴影字段（3 个，取值调整）

| 字段 | 亮色 | 暗色 | HC（亮/暗） |
| --- | --- | --- | --- |
| `shadowSm` | `Color(0x0A1E293B)`，offset (0,1)，blur 2 | `Color(0x5902070D)`，offset (0,1)，blur 2 | 透明，offset zero，blur 0 |
| `shadowMd` | `Color(0x1A1E293B)`，offset (0,4)，blur 16 | `Color(0x8002070D)`，offset (0,6)，blur 16 | 透明，offset zero，blur 0 |
| `shadowLg` | `Color(0x291E293B)`，offset (0,12)，blur 32 | `Color(0xA302070D)`，offset (0,16)，blur 40 | 透明，offset zero，blur 0 |

> alpha 十六进制：0.04→0x0A、0.10→0x1A、0.16→0x29；暗色 0.35→0x59、0.50→0x80、0.64→0xA3。

### 3.3 现有 57 个颜色字段

色值全部与 v2 一致，无需改 `app_tokens_themes.dart` 中的值；仅需在构造器 / `copyWith` / `lerp` 增加 20 个新字段。测试注意事项（`gui/test/theme/app_tokens_test.dart`、`contrast_test.dart`）：
- `_parseTokenTable()` 解析 `tokens.md` 的 `| \`name\` | \`#hex\` | \`#hex\` |` 行：v3 共 **70 行 hex**（v2 54 + 新增 16 个不透明令牌）；alpha 字段列表扩为 `['overlay','overlayHover','overlayActive','rowHover','scrim','borderOverlay','transparent']`（共 77 键）。`borderOverlay` / `transparent` 的 hex 是 `#1e293b`（alpha 0/255 依据主题）。
- 阴影断言改为 §3.2 新值；圆角断言 `[6, 10, 14, 20, 9999]`；字号断言 `[11,12,13,14,15,18,26]`；控件高度 `[28,32,40]`；字体常量断言改为 `fontDisplay / fontText / fontMono`（`fontSans` 保留为 `fontText` 别名）；标题/正文行高按 §4.4 更新。
- 高对比断言「HC 颜色必须来自 primitive」：`borderOverlay` / `transparent` / `rowHover` / `scrim` 为 alpha 或透明字段，应加入 `alphaFields` 跳过集合（`rowHover`/`scrim` 已有 alpha）。

## 4. 非颜色令牌表

### 4.1 间距 `space-1..14`（基数 4px）

`space.1=4 · 2=8 · 3=12 · 4=16 · 5=20 · 6=24 · 7=28 · 8=32 · 9=36 · 10=40 · 11=44 · 12=48`（v2 未改动）+ v3 补齐 `13=52 · 14=56`（与 `AppTokens.space13/14` 对齐）。v3 节奏建议：组内 4–8、行内 12、同组行间距 0（靠 `divider`）、组间 32、页面级 48。

### 4.2 尺寸 `size`（v3 调整）

| 令牌 | v3 值 | v2 值 | 用途 |
| --- | --- | --- | --- |
| `size.control.sm` | **28** | 32 | 图标/幽灵按钮、小芯片（配 `size.hit.min` 保证热区） |
| `size.control.md` | **32** | 40 | 默认按钮、输入框、选择器、命令面板行 |
| `size.control.lg` | **40** | 48 | 顶栏、检查器页签、面板带说明行、空态建议行 |
| `size.row.compact`（新） | 28 | — | 侧栏入口/紧凑行 |
| `size.row.standard`（新） | 36 | — | 标准列表行（设置/检查器/菜单/建议） |
| `size.row.comfortable`（新） | 48 | — | 两行会话行、引导选项行、设置表单行 |
| `size.hit.min`（新） | 40 | — | 桌面可点击热区最小尺寸（视觉 28/32 控件通过 padding/InkWell 外扩） |
| `size.kbd.height`（新） | 18 | — | 键帽高度 |
| `size.contentMaxWidth`（新） | 760 | — | 对话正文/输入区最大宽度 |
| `size.icon.sm/md/lg` | 16 / 20 / 24 | 同一 | 行内 / 按钮导航 / 空态主图标 |
| `size.focus.width/offset` | 2 / 2 | 同一 | 焦点环 |

### 4.3 圆角 `radius-sm/md/lg/xl/full`（v3：6 / 10 / 14 / 20 / 9999）

| 令牌 | v3 值 | v2 值 | v3 用途 | 迁移注意 |
| --- | --- | --- | --- | --- |
| `radius.sm` | **6** | 8 | 行、侧栏项、命令面板选中行、键帽、行内代码、标签 | 原用 `radiusSm` 的 8 变小 |
| `radius.md` | **10** | 14 | 按钮、输入框、幽灵/图标按钮 | 原大量 `radiusMd=14` 变 10，紧凑感来源 |
| `radius.lg` | **14** | 20 | 输入区容器、代码块容器/用户气泡、Toast | **原用 `radiusLg=20` 的大容器会变 14**（符合去卡片化） |
| `radius.xl`（新） | 20 | — | 对话框、命令面板等弹层、引导页大容器（可选） | **弹层从 `radiusLg` 改为 `radiusXl`** |
| `radius.full` | 9999 | 9999 | 纯文字胶囊标签、状态徽章、开关轨道、头像 | 胶囊只用于纯文字标签，不与方丸混用 |

未引入 `radiusXs=4`：critique-v3 要求可见圆角档位 ≤3 + 胶囊；键帽使用 `radiusSm=6`。

### 4.4 字体族、字阶与 Flutter 正确用法（v3）

**字体族（本机已核实安装：`Segoe UI Variable Display/Text/Small`、`Microsoft YaHei UI`、`Cascadia Code`、`Cascadia Mono`、`Consolas`）**

| 令牌 | 值 | 用途 |
| --- | --- | --- |
| `font.family.display` | `Segoe UI Variable Display, Segoe UI, Microsoft YaHei UI` | 仅 `display`（26/34）等 **≥20px 大标题** |
| `font.family.text` | `Segoe UI Variable Text, Segoe UI, Microsoft YaHei UI` | 正文/控件/18px title/section/meta/micro |
| `font.family.sans` | 同 `text`（v3 兼容别名） | 旧代码迁移用；`AppTokens.fontSans` 保留指向 Text |
| `font.family.mono` | `Cascadia Code, Consolas, Microsoft YaHei UI` | 代码块、行内代码、终端、等宽数字（不需要连字时首族可换本机已装的 `Cascadia Mono`） |

**Flutter 正确用法**（已在本地 SDK 核对：`TextStyle.fontFamily` 只接受**单个**族名；回退链写 `fontFamilyFallback`，`/d/DevTool/flutter/packages/flutter/lib/src/painting/text_style.dart:569-610`；`FontFeature.tabularFigures()` 见 `sky_engine/lib/ui/text.dart:934`）：

```dart
// 正确：单个 fontFamily + 列表 fontFamilyFallback
static const List<String> fontDisplay = [
  'Segoe UI Variable Display', 'Segoe UI', 'Microsoft YaHei UI',
];
static const List<String> fontText = [
  'Segoe UI Variable Text', 'Segoe UI', 'Microsoft YaHei UI',
];
static const List<String> fontSans = fontText; // v3 兼容别名
static const List<String> fontMono = [
  'Cascadia Code', 'Consolas', 'Microsoft YaHei UI',
];

TextStyle style(List<String> stack, double size, FontWeight weight) => TextStyle(
  fontFamily: stack.first,
  fontFamilyFallback: stack.sublist(1),
  fontSize: size,
  fontWeight: weight,
);

// 错误（现有 info_dialog / model_picker_dialog / permission_dialog / onboarding 等 8 处）：
// fontFamily: AppTokens.fontMono.join(',')  ← fontFamily 不解析逗号串，实际回退到系统默认字体
```

- `ThemeData(fontFamily: ..., fontFamilyFallback: ...)` 同样有效（`app_theme.dart` 已用）；改 `AppTokens.fontText` 后主题默认字体用 `fontText.first` + `fontText.sublist(1)`，标题用 `fontDisplay`。
- **等宽数字（tabular figures）**：token/费用/耗时/消息计数/进度/表格数字全局加 `fontFeatures: const [FontFeature.tabularFigures()]`（`typography.numeric` 已标注 `$extensions.com.1tcode.flutter.fontFeatures = ["tnum"]`）。Cascadia Code / Consolas 均支持 `tnum`；中文回退（YaHei）本身是全角等宽。
- 中文混排：`Microsoft YaHei UI` 仅 Regular/Bold/Light，`w500/w600` 会被合成；层级以字号/颜色/字重 600 共同表达，正文中文用 w400、强调 w600。

**字阶（v3）**

| 令牌 | 值 | 字体族 | 用途 |
| --- | --- | --- | --- |
| `font.size.micro`（新） | 11px | Text | 最小字号下限；键帽、徽章、极小计数 |
| `font.size.meta` | 12px | Text | 时间戳、元信息、分区标题、快捷键提示 |
| `font.size.code` | 13px | Mono | 代码、终端、行内代码 |
| `font.size.body` | 14px | Text | 正文、输入、按钮/表单标签 |
| `font.size.section` | 15px | Text | 分组标题、检查器区块、顶栏标题 |
| `font.size.title` | 18px | Text | 页面/对话框/空状态标题（v2 20→18） |
| `font.size.display` | 26px | Display | 引导页主标题（v2 30→26） |

| 排版令牌 | 值 | 字体族 | 说明 |
| --- | --- | --- | --- |
| `typography.display` | 26/34 w600 ls −0.4px | Display | 引导页/欢迎主标题 |
| `typography.title` | 18/26 w600 ls −0.2px | Text | 页面/对话框/空状态标题 |
| `typography.section` | 15/22 w600 | Text | 分组/区块/顶栏标题 |
| `typography.body` | 14/22 w400 | Text | 正文、消息正文、输入框 |
| `typography.bodyStrong` | 14/22 w600 | Text | 行标题、表单标签、强调 |
| `typography.label` | 14/20 w600 | Text | 按钮/导航/表单标签 |
| `typography.meta` | 12/17 w500 | Text | 元信息、时间戳、分组标题 |
| `typography.micro`（新） | 11/15 w500 ls 0.1px | Text | 键帽、徽章、计数 |
| `typography.code` | 13/20 w400 | Mono | 代码块、行内代码、终端 |
| `typography.numeric`（新） | 14/22 w500 + tnum | Text | 用量/费用/耗时/计数等动态数字 |

行高倍率：`tight 1.31（26/34）`、`compact 1.44（18/26）`、`label 1.43（14/20，新）`、`dense 1.42（12/17）`、`micro 1.36（11/15，新）`、`snug 1.47（15/22）`、`code 1.54（13/20）`、`normal 1.57（14/22）`、`relaxed 1.70`。字重：`regular 400 / medium 500 / semibold 600 / bold 700（保留兼容，v3 UI 封顶 w600）`。

**`AppTokens` 标尺 getter 建议（theme worker 照抄）**

```dart
// 字体族常量
static const List<String> fontDisplay = ['Segoe UI Variable Display', 'Segoe UI', 'Microsoft YaHei UI'];
static const List<String> fontText    = ['Segoe UI Variable Text', 'Segoe UI', 'Microsoft YaHei UI'];
static const List<String> fontSans    = fontText; // v3 兼容别名（旧名）
static const List<String> fontMono    = ['Cascadia Code', 'Consolas', 'Microsoft YaHei UI'];

// 圆角 / 控件 / 尺寸
double get radiusSm => 6;   double get radiusMd => 10;
double get radiusLg => 14;  double get radiusXl => 20;  double get radiusFull => 9999;
double get controlSm => 28; double get controlMd => 32;  double get controlLg => 40;
double get rowCompact => 28; double get rowStandard => 36; double get rowComfortable => 48;
double get hitMin => 40; double get kbdHeight => 18; double get contentMaxWidth => 760;

// 字阶
double get textMicro => 11; double get textMeta => 12; double get textCode => 13;
double get textBody => 14;  double get textSection => 15; double get textTitle => 18;
double get textDisplay => 26;
// 旧别名：textXs 12 / textSm 13 / textMd 14 / textLg 15 / textXl 18 / text2xl 26 / text3xl 26
// 旧行高：lineHeightXs 17 / Sm 20 / Md 22 / Lg 22 / Xl 26 / 2xl 34 / 3xl 34
// 行高倍率：leadingTight 1.31 / leadingCompact 1.44 / leadingLabel 1.43 / leadingDense 1.42 /
//           leadingMicro 1.36 / leadingSnug 1.47 / leadingCode 1.54 / leadingNormal 1.57 / leadingRelaxed 1.70
```

### 4.5 阴影 `shadow-sm/md/lg`（v3）

| 令牌 | 亮色 | 暗色 | 用途（v3 纪律） |
| --- | --- | --- | --- |
| `shadow.sm` | `oklch(0.28 0.037 260 / 0.04)`，y1 blur2 | `oklch(0.124 0.019 243 / 0.35)`，y1 blur2 | 极轻浮起：下拉菜单/Popover 默认、Toast 次选、拖拽中浮起；**内容面板/卡片禁止** |
| `shadow.md` | `... / 0.10`，y4 blur16 | `... / 0.50`，y6 blur16 | 下拉菜单、Popover、Toast |
| `shadow.lg` | `... / 0.16`，y12 blur32 | `... / 0.64`，y16 blur40 | 模态对话框、命令面板、抽屉 |

纪律：**同一容器禁止同时 border + shadow**。内容面板/设置/检查器/侧栏/助手消息/空态 = 0 阴影 + 1px hairline；浮层 = 阴影 + `borderOverlay`（普通主题透明，HC 主题阴影全透明、`borderOverlay` 显示为 `borderHairline`）。

### 4.6 层级 / 动效 / 断点（未改动）

| 组 | 值 |
| --- | --- |
| `z.base/dropdown/sticky/modal/toast` | 0 / 1000 / 1100 / 1300 / 1400 |
| `motion.duration.fast/base/slow` | 150 / 200 / 300 ms（必须响应 `MediaQuery.disableAnimations`） |
| `motion.easing.standard/emphasized` | `[0.2, 0, 0, 1]` / `[0.05, 0.7, 0.1, 1]` |
| `breakpoint.sm/md/lg/xl` | 600 / 900 / 1200 / 1600 px |

### 4.7 组件层 `component.*` 关键变更

| 组件组 | v3 关键引用与变化 |
| --- | --- |
| `component.button.primary/secondary/danger` | `radius → radius.md(10)`、`paddingX → space.3(12)`、`paddingY → space.1(4)`、`minHeight → size.control.md(32)`；secondary hover → overlayHover |
| `component.button.ghost` | `background → transparent`（修正 v2 误用 overlayHover）、`backgroundHover → rowHover`、`radius → radius.md`、`minHeight → size.control.sm(28)`、新增 `hitHeight → size.hit.min(40)` |
| `component.input` | `background → inputBg`、`border → inputBorder`、`focusRing → inputBorderFocus`、`paddingY → space.1`、`minHeight → size.control.md(32)`、`radius → radius.md(10)` |
| `component.card`（**降级**） | 仅独立对象/浮层；`backgroundHover → rowHover`、`radius → radius.lg(14)`、`padding → space.4`、`gap → space.3`；border 与 shadow 二选一 |
| `component.dialog` / `toast` | `border → borderOverlay`、`overlay → scrim`；dialog `radius → radius.xl(20)`、`shadow → shadow.lg`；toast `radius → radius.lg(14)`、`shadow → shadow.md` |
| `component.badge` | 新增 `typography → typography.micro`、`neutralBackground → badgeNeutralBg`、`neutralForeground → badgeNeutralText`；`radius → radius.full` |
| `component.nav` / `sidebar` | `itemRadius → radius.sm(6)`、`itemPaddingY → space.1`、`itemSelectedIndicator/activeIndicator → primary`、hover → rowHover、`border → borderHairline`、新增 `itemMinHeight`（nav 32 / sidebar 48） |
| `component.topbar` | `background → toolbarBg`、`border → borderHairline`、`minHeight → size.control.lg(40)` |
| `component.chat`（**去卡片**） | 新增 `contentMaxWidth(760)`、`userBubblePaddingX/Y`、`toolRow*`、`inlineCodeBackground`；`assistantBackground/assistantBorder → transparent`、`assistantRadius → radius.sm`、`assistantPadding → space.1`（降级）；`messageGap → space.4`；`userBubbleRadius → radius.lg(14)` |
| `component.codeBlock` | 新增 `inlineBackground → codeInlineBg`、`inlineForeground`、`inlineRadius → radius.sm`、`inlinePaddingX → space.1`；`radius → radius.sm(6)` |
| `component.inspector` | `background → panel`、`border → borderHairline`、新增 `tabMinHeight(40)`、`rowHover`、`rowDivider → divider`、`rowMinHeight(36)`、`sectionTitle → typography.meta`；`cardBackground/cardBorder → transparent`（降级） |
| `component.palette` | `border → borderOverlay`、`radius → radius.xl(20)`、`padding → space.2(8)`、`selectionRadius → radius.sm(6)`、`selectedBackground → rowSelected`；新增 `searchBackground(search 透明)/searchForeground/placeholder/divider/rowHover/rowMinHeight(40)/kbdBackground/kbdBorder/kbdForeground/footerForeground` |
| `component.onboarding`（**0 卡片**） | `heroBackground → sidebar`、新增 `heroBorder → borderHairline`、`stepIndicator → primary`、`stepIndicatorInactive → divider`、`cardSelectedBackground → rowSelected`、`cardSelectedBorder → borderOverlay`、`cardSelectedIndicator → primary`、`optionRowMinHeight(48)`、`optionDivider → divider`、`sectionTitle/meta`；`stepActive/InactiveBackground`、`cardBackground/cardBorder` 降级为 transparent；`title → typography.display(26/34 w600)` |
| `component.emptyState`（**去卡片**） | `heroBackground → transparent`、新增 `iconForeground → textMuted`、`iconSize(24)`、`suggestionMinHeight(36)`、`suggestionForeground`、`suggestionPrefix`；`suggestionBackground/suggestionBorder → transparent`、`suggestionHover → rowHover`、`suggestionRadius → radius.sm(6)`（不再胶囊） |
| `component.settings`（**0 卡片**） | 新增 `title → title`、`sectionDescription → meta`、`rowMinHeight(48)`、`rowPaddingX(16)`、`rowDivider → divider`、`rowHover`、`fieldBackground → inputBg`、`fieldBorder → inputBorder`、`fieldBorderFocus → inputBorderFocus`；`cardBackground/cardBorder → transparent`、`footerBackground → toolbarBg`、`footerBorder → borderHairline` |
| `component.composer`（**单容器**） | 新增 `fieldBackground/fieldBorder → transparent`（修复双层边框）、`toolForeground/toolHover`、`maxWidth(760)`；`footerBackground → transparent`（降级）；`radius → radius.lg(14)`、`border → borderHairline`、`borderFocus → focusRing` |
| `component.row`（**新**） | `background → transparent`、`hoverBackground → rowHover`、`selectedBackground → rowSelected`、`selectedIndicator → primary`、`divider → divider`、`radius → radius.sm(6)`、`paddingX → space.3`、`paddingY → space.1`、`minHeight → size.row.standard(36)`、`gap → space.2` |
| `component.kbd`（**新**） | `background → kbdBg`、`border → kbdBorder`、`foreground → textMuted`、`typography → typography.micro`、`radius → radius.sm(6)`、`height → size.kbd.height(18)`、`paddingX → space.1(4)` |

## 5. 对比度检查表（亮 / 暗 / 高对比，全部 PASS）

**验证方法**：纯 Dart 临时脚本（运行后已删除，不留在仓库）读取 `gui/design/tokens.json`：

1. OKLCH → Oklab → LMS 立方 → 线性 sRGB → sRGB 传递函数 → hex；对 4 套主题（light/dark/highContrastLight/highContrastDark）解析 semantic → primitive 别名。
2. WCAG 2.x 相对亮度与对比度 `(L_hi + 0.05) / (L_lo + 0.05)`。
3. 阈值：正文文本 ≥ 4.5:1（HC ≥ 7:1）；非文本（交互边框、焦点环、滚动条滑块、键帽边框、实体图标/状态色）≥ 3:1（HC ≥ 4.5:1，沿用现有 `contrast_test` 门禁）。
4. 结构校验：JSON 合法；`component.*` 全部为别名、0 个 primitive 引用、0 个悬空引用；`typography.*` 引用可解析；4 套主题 semantic 键集合一致（各 77 个）；阴影结构合法。

### 5.1 新增/调整令牌对比度（亮 / 暗 / 高对比）

| 前景 | 背景 | 亮色 | 暗色 | HC 亮 | HC 暗 | 阈值（亮/暗 · HC） | 结果 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `text` | `panel` | 17.85 | 15.13 | 19.83 | 17.68 | ≥4.5 · ≥7 | PASS |
| `textMuted` | `panel` | 5.74 | 7.98 | 10.35 | 11.35 | ≥4.5 · ≥7 | PASS |
| `text` | `panelHeader` | 16.49 | 16.56 | 18.32 | 19.35 | ≥4.5 · ≥7 | PASS |
| `textMuted` | `panelHeader` | 5.30 | 8.74 | 9.56 | 12.43 | ≥4.5 · ≥7 | PASS |
| `text` | `rowSelected` | 15.72 | 11.65 | 17.46 | 13.62 | ≥4.5 · ≥7 | PASS |
| `textMuted` | `rowSelected` | 5.05 | 6.15 | 9.12 | 8.75 | ≥4.5 · ≥7 | PASS |
| `text` | `codeInlineBg` | 15.47 | 13.06 | 17.19 | 12.98 | ≥4.5 · ≥7 | PASS |
| `textMuted` | `codeInlineBg` | 4.97 | 6.89 | 8.97 | 8.34 | ≥4.5 · ≥7 | PASS |
| `text` | `toolbarBg` | 16.49 | 16.56 | 18.32 | 19.35 | ≥4.5 · ≥7 | PASS |
| `textMuted` | `toolbarBg` | 5.30 | 8.74 | 9.56 | 12.43 | ≥4.5 · ≥7 | PASS |
| `text` | `inputBg` | 16.49 | 16.56 | 19.83 | 19.35 | ≥4.5 · ≥7 | PASS |
| `textMuted` | `inputBg` | 5.30 | 8.74 | 10.35 | 12.43 | ≥4.5 · ≥7 | PASS |
| `text` | `canvas`（基线） | 16.49 | 16.56 | 18.32 | 19.35 | ≥4.5 · ≥7 | PASS |
| `textMuted` | `canvas`（基线） | 5.30 | 8.74 | 9.56 | 12.43 | ≥4.5 · ≥7 | PASS |
| `text` | `sidebarActive` | 15.59 | 11.30 | 17.32 | 13.21 | ≥4.5 · ≥7 | PASS |
| `sidebarText` | `sidebarActive` | 15.59 | 11.30 | 17.32 | 13.21 | ≥4.5 · ≥7 | PASS |
| `text` | `primarySubtle` | 15.72 | 11.65 | 17.46 | 13.62 | ≥4.5 · ≥7 | PASS |
| `badgeNeutralText` | `badgeNeutralBg` | 4.88 | 6.89 | 13.22 | 12.98 | ≥4.5 · ≥7 | PASS |
| `textMuted` | `kbdBg` | 5.10 | 7.33 | 10.35 | 9.80 | ≥4.5 · ≥7 | PASS |
| `text` | `kbdBg` | 15.87 | 13.90 | 19.83 | 15.26 | ≥4.5 · ≥7 | PASS |
| `text` | `rowHover`（叠 canvas 合成） | 14.66 | 14.36 | 16.29 | 16.78 | ≥4.5 · ≥7 | PASS |
| `textMuted` | `rowHover`（叠 canvas 合成） | 4.71 | 7.58 | 8.50 | 10.78 | ≥4.5 · ≥7 | PASS |
| `scrollbarThumb` | `surface` | 3.47 | 3.25 | 5.44 | 11.35 | ≥3 · ≥4.5 | PASS |
| `scrollbarThumb` | `canvas` | 3.20 | 3.56 | 5.03 | 12.43 | ≥3 · ≥4.5 | PASS |
| `scrollbarThumb` | `sidebar` | 3.08 | 3.45 | 4.84 | 12.06 | ≥3 · ≥4.5 | PASS |
| `scrollbarThumbHover` | `surface` | 5.44 | 5.10 | 10.35 | 15.13 | ≥3 · ≥4.5 | PASS |
| `scrollbarThumbHover` | `canvas` | 5.03 | 5.58 | 9.56 | 16.56 | ≥3 · ≥4.5 | PASS |
| `kbdBorder` | `kbdBg` | 3.08 | 4.69 | 10.35 | 5.95 | ≥3 · ≥4.5 | PASS |
| `kbdBorder` | `surface` | 3.47 | 5.10 | 10.35 | 6.89 | ≥3 · ≥4.5 | PASS |
| `inputBorder` | `inputBg` | 3.20 | 3.56 | 10.35 | 7.55 | ≥3 · ≥4.5 | PASS |
| `inputBorder` | `surface` / `panel` | 3.47 | 3.25 | 10.35 | 6.89 | ≥3 · ≥4.5 | PASS |
| `inputBorderFocus` | `inputBg` | 3.40 | 10.71 | 5.36 | 13.35 | ≥3 · ≥4.5 | PASS |
| `inputBorderFocus` | `surface` / `panel` | 3.68 | 9.78 | 5.36 | 12.20 | ≥3 · ≥4.5 | PASS |
| `primary`（非文本） | `panel` | 4.76 | 9.78 | 5.36 | 12.20 | ≥3 · ≥4.5 | PASS |
| `primary`（非文本） | `canvas` | 4.40 | 10.71 | 4.95 | 13.35 | ≥3 · ≥4.5 | PASS |
| `focusRing` | `surface` / `canvas` | 3.68 / 3.40 | 9.78 / 10.71 | 5.36 / 4.95 | 12.20 / 13.35 | ≥3 · ≥4.5 | PASS |

> 说明：`divider` / `borderHairline` / `borderSubtle` 是装饰性分隔线，不承担控件边界识别（WCAG 1.4.11 豁免），不设 3:1 门槛；所有交互控件边界（`border` / `inputBorder` / `focusRing` / `inputBorderFocus` / `kbdBorder` / `scrollbarThumb`）均 ≥3:1。`rowHover` 为 alpha 0.06/0.07 蒙层，表中按叠在 canvas 后的合成色计算。

### 5.2 v2 既有对比度表

v2 的 57 个语义颜色值与 §5 亮/暗/HC 的既有配对**全部未变**（主色 `primaryOn/primary` 4.76:1 亮 / 9.16:1 暗、状态色 on 配对 4.60–9.86:1、正文/辅助文本 ≥4.5、交互边框 ≥3.2），v2 表值继续有效；`chatAssistantSurface`/`heroSurface` 在 v3 不再作为容器使用。高对比既有配对（textMuted/canvas 9.56 亮 / 12.43 暗、border/surface 10.35 / 6.89 等）在本轮脚本中一并复核通过。

### 5.3 调色过程中的取舍记录

- 新增令牌全部复用 v2 既有 primitive，不新增颜色色相；仅 `scrim.clear` 为透明基准（alpha 0）。
- `kbdBorder` 初稿用 `neutral.300`（亮色对 kbdBg 仅 ~1.4:1）未达非文本 3:1 → 改为 `neutral.450`（对 kbdBg 3.08:1、对 surface 3.47:1；暗色 4.69/5.10）。
- `scrollbarThumb` 初稿考虑 `neutral.400`（对白 2.56:1 <3）→ 改用 `neutral.450` 亮 / `neutral.550` 暗（3.08–3.56:1）；HC 下 `neutral.450` 对白 3.47 < 4.5 → HC 亮色用 `neutral.550`（4.84–5.44），HC 暗色用 `neutral.300`（11.35+）。
- `badgeNeutralText` 亮色 `neutral.600` 在 `ink.100` 上 4.88:1（>4.5 通过，留 0.38 余量）；HC 亮色改用 `neutral.800`（13.22:1）。
- `textMuted` 在 `rowSelected` 上亮色 5.05:1、`codeInlineBg` 上 4.97:1，均 >4.5；`rowHover` 合成后 `textMuted` 亮色 4.71:1，仍 >4.5（余量较小，选中/悬停行上的次要文本不要再叠加更暗的 alpha）。
- `codeInlineBg` 用 `neutral.150/800` 与代码块 `codeBackground(ink.50/800)` 区分：行内芯片更贴合正文底，代码块更有「内嵌面板」感。
- HC 主题写入 `tokens.json`（v2 只在 Dart 内）：便于脚本统一校验与 theme worker 照抄；现有 Dart HC 色值经映射后仅 `primaryActive` 亮色有 1 级舍入差（`#114B5E` vs `#124B5E`）。

## 6. 迁移与去卡片化实现注意（给各 UI worker）

1. **卡片上限（验收）**：引导页 0、设置页 0、主界面空态仅 1（输入区容器）、命令面板仅 1（弹窗本身）；「圆角容器 + 边框或阴影」同时具备的可见容器数必须为 0。浮层用 `shadow` + `borderOverlay`（透明）；HC 用 `borderOverlay=borderHairline` + 透明阴影。
2. **圆角迁移**：全局替换检查 `radiusLg`：对话框/命令面板改 `radiusXl`；其余大容器（输入区、代码块、气泡、Toast）保留 `radiusLg`（现为 14）；列表行/侧栏项/键帽用 `radiusSm`（6）；按钮/输入用 `radiusMd`（10）。
3. **阴影迁移**：移除侧栏、检查器、消息、设置、引导、空态上的 `shadowSm/Md`；命令面板/对话框 `shadowLg`；下拉/Popover/Toast `shadowMd`；`shadowSm` 仅极轻浮起。
4. **输入区**：保留单一外层 `surface` + `borderHairline` 容器（`radiusLg=14`），内层 `TextField` `filled: false`、`border: InputBorder.none`、`enabledBorder/focusedBorder` 均 `InputBorder.none`（或统一用 `inputBg`/`inputBorder` 的 tonal 输入框，但禁止外框内再画第二圈描边）；聚焦时外层 2px `focusRing`。
5. **去卡片化布局**：
   - 助手消息：canvas 上裸文本列（`contentMaxWidth=760`），顶部 meta 行（线性图标 + 模型 + 时间，hover 显示复制），无背景/边框/圆角；代码块 `codeBackground + codeBorder + radiusSm`；行内代码 `codeInlineBg`。
   - 空态：图标 24 线性 `textMuted`（无圆底），标题 `typography.title`，建议项 2 列无底色行（hover `rowHover`、圆角 `radiusSm`、最小高 36–40）。
   - 设置页：分组 = `sectionTitle` + `sectionDescription` + 24 间距 + 行列表（行高 48、`rowDivider` 内缩 16、行 hover `rowHover`）；字段 tonal `inputBg`，默认无边框/仅底线，聚焦 `inputBorderFocus`；优先即时生效，`footer` 仅草稿模式出现且只用上 `borderHairline` 无阴影。
   - 引导页：左品牌区 `sidebar` + 右侧 `borderHairline`（无圆角大卡）；步骤条纯文字/节点（当前 `text` w600 + `stepIndicator`，未达 `textMuted`）；提供方单列行（高 48、行间 `divider`、选中 `rowSelected` + 左侧 2px `cardSelectedIndicator`）。
   - 检查器：`panel` 底 + 左 `borderHairline`；页签扁平（选中 text + 2px primary 下划线，高 40）；子代理/待办/用量为行列表（`rowHover`、`rowDivider`），不用卡片；用量数字 `typography.numeric`（tnum）。
   - 命令面板：宽 `min(窗宽×0.62, 640)`、`surfaceRaised + shadowLg + radiusXl`；搜索行无框（透明底），底部 `divider`；行高 40/48；选中行 `rowSelected` + 左侧 2px `primary` 条、圆角 6 且收敛在面板 padding 内；来源标签 `badgeNeutral`；键帽 `component.kbd`；右侧列固定宽度不截断。
   - 侧栏：`sidebar` 底 + 右侧 `borderHairline`；新建会话幽灵行（高 32–36，主色文字/图标，hover `rowHover`）、搜索无底行、当前会话 `sidebarActive` + 左侧 2px `sidebar.activeIndicator`；底部入口贴底并有 `divider`/hairline 分区；主题切换收进设置或单个图标按钮。
6. **字体**：全部 `fontFamily: stack.first` + `fontFamilyFallback: stack.sublist(1)`；修复 8 处 `fontMono.join(',')`；小字（≤18）用 `fontText`，仅 display 用 `fontDisplay`；数字加 `FontFeature.tabularFigures()`。
7. **热区**：视觉 28px 图标/幽灵按钮用 `size.hit.min=40` 的命中区（Flutter `IconButton` 视觉约束 + `constraints`/padding 或 `InkWell` 外扩）；焦点环 2px 不变。
8. **不要做的事**：不要用 `Colors.transparent` 字面量（用 `tokens.transparent`）；不要在 `component.*` 写 primitive 或字面量；不要新增颜色令牌以外的散落色值；不要把胶囊用于非文字元素。
