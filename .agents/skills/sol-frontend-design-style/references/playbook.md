# Sol 前端设计风格 · Playbook（进阶参考）

> 素材来源：`data/responses/21-frontend-agnostic-r1.text.md`、`22-frontend-agnostic-r2.text.md`（Part B：语言无关规范）；`data/responses/13-frontend-r1a.text.md`（设计观、字体、色彩、空间、质感、布局、组件、动效、无障碍、反俗套）、`15-frontend-r1b.text.md`（前端工程与实现偏好）、`19-frontend-r2.text.md`（自蒸馏《前端设计风格规范》：令牌、18 条硬性规则、14 条禁止项、组件速查、动效表、35 行模板、系统提示词）。标注"编辑性归纳"的段落为提炼整理。

## 1. 心智模型：风格一句话与美学主张

**一句话**：以真实内容、克制色彩和清晰层级，做安静而准确的界面。

| 主张 | 所以你会… | 不会… |
|---|---|---|
| 内容先于装饰 | 用清晰层级、真实素材、准确文案建立视觉重点 | 用无意义光效填满页面 |
| 界面安静但不含糊 | 背景/边框克制，用字号、间距、对比度说明优先级 | 靠高饱和大色块喊优先级 |
| 一致性来自规则而非重复模板 | 共享色彩、尺度、状态规范，允许按任务调密度 | 每个页面一套新样式 |
| 细节服务操作 | 为聚焦、错误、选中、加载提供明确反馈 | 做只有装饰意义的交互 |
| 视觉表达尊重内容本身 | 用贴合主题的图片、图标、数据图 | 套统一的"科技感"外壳 |

## 2. 设计令牌（可直接粘贴的 CSS）

```css
:root {
  color-scheme: light;
  --bg: #F7F8FA;
  --surface: #FFFFFF;
  --surface-muted: #F0F2F5;
  --text: #182230;
  --text-muted: #5D6878;
  --text-subtle: #737F8F;
  --primary: #315EFB;
  --primary-hover: #244AD1;
  --accent: #D97745;
  --success: #16845B;
  --warning: #A15C00;
  --danger: #C23B42;
  --border: #DCE1E8;
  --focus: #315EFB;

  --font-zh: "PingFang SC", "Microsoft YaHei", "Noto Sans SC", sans-serif;
  --font-latin: Inter, "Helvetica Neue", Arial, sans-serif;
  --font-mono: "SFMono-Regular", Consolas, "Liberation Mono", monospace;
  --text-xs: .75rem;
  --text-sm: .875rem;
  --text-base: 1rem;
  --text-lg: 1.125rem;
  --text-xl: 1.25rem;
  --text-2xl: 1.5rem;
  --text-3xl: 2rem;
  --text-4xl: 3rem;
  --weight-body: 400;
  --weight-emphasis: 500;
  --weight-strong: 600;
  --weight-heading: 700;
  --leading-body: 1.5;
  --leading-heading: 1.2;
  --tracking-display: -.02em;
  --tracking-uppercase: .04em;

  --space-1: 4px;
  --space-2: 8px;
  --space-3: 12px;
  --space-4: 16px;
  --space-6: 24px;
  --space-8: 32px;
  --space-12: 48px;
  --space-16: 64px;
  --space-24: 96px;
  --radius-small: 4px;
  --radius-control: 8px;
  --radius-card: 12px;
  --radius-container: 16px;
  --shadow-overlay: 0 8px 24px rgb(24 34 48 / 12%);

  --duration-micro-min: 120ms;
  --duration-micro-max: 180ms;
  --duration-panel-min: 180ms;
  --duration-panel-max: 240ms;
  --ease-standard: cubic-bezier(.2, 0, 0, 1);
  --scale-pressed: .98;
  --content-max: 1200px;
  --reading-min: 680px;
  --reading-max: 760px;
  --focus-width: 3px;
  --focus-offset: 3px;
}
```

说明：暗色主题在原访谈中只确定了"映射原则"（`--bg/--surface/--text/--border` 映射到深色值，提高弱化文字与语义色亮度，主色避免大面积高饱和蓝），没有具体色值（r2 明确说明）。正文行高可在 1.5–1.7、标题在 1.15–1.3 内调整。
备选气质：暖纸感 `#F4F0E8 / #292720 / #A9573D`；冷工业感 `#EDF1F4 / #202A33 / #177E89`。

## 3. 硬性规则清单（18 条）

**视觉**：① 中性底色、深色正文、克制蓝色主色为默认界面。② 使用既定字号阶梯：正文 16px/400，强调 500–600，标题 600–700。③ 金额、编号、表格数字设等宽数字，正文默认字距。

**布局**：④ 桌面内容最大宽 1200px，长文阅读区 680–760px。⑤ 使用既定间距尺度；卡片内边距 16–24px，区块间距 48–96px。⑥ 移动优先，按内容拥挤程度调断点，参考 640/768/1024/1280px。

**组件**：⑦ 按钮具备可辨识的悬停、按下、禁用、聚焦状态。⑧ 输入框保留常驻标签，错误文字与字段程序化关联。⑨ 导航当前项与可点击卡片的悬停、焦点状态清晰可见。

**动效**：⑩ 微交互 120–180ms，面板与弹层 180–240ms。⑪ 动效对应状态变化、层级变化或操作确认，优先 `transform/opacity`。⑫ 响应 `prefers-reduced-motion: reduce`，移除非必要位移、缩放与连续动画。

**无障碍**：⑬ 实际前景/背景组合逐项检查：正文 ≥4.5:1，大字 ≥3:1。⑭ 键盘可操作、焦点可见且不被裁切、焦点顺序合理、图标按钮有可访问名称。⑮ 用文字/图标/形状/位置补充状态色；目标 ≥24×24px，常用触控目标优先 44×44px。

**实现**：⑯ 优先沿用项目约定；新项目用原生 CSS，组件项目可用 CSS Modules；按 `reset → tokens → base → layout → components → utilities` 分层。⑰ 语义化 HTML；状态放在最接近使用位置；原生 JS 用 ES Modules，监听器随生命周期清理。⑱ 用真实内容、键盘、目标设备和 200% 缩放验证；图片提供尺寸、响应式资源与加载策略。

## 4. 反模式 · 禁止清单（14 条）

1. 蓝紫渐变铺满整页。2. 每个区块都做成圆角浮卡。3. 玻璃拟态/背景模糊作为默认材质。4. 无意义的 3D 球体或抽象光斑。5. 无信息价值的"AI"徽章与发光按钮。6. 所有按钮都做成胶囊形。7. 卡片内重复堆叠标题、说明、标签、图标。8. 占位文案直接当产品内容。9. 给所有元素加悬停缩放与入场动画。10. 一组高饱和颜色标记所有数据。11. 大面积留白掩盖信息层级问题。12. 空状态默认配通用机器人插画。13. 移除焦点轮廓做"视觉优化"。14. 只用 placeholder 表达字段含义。

## 5. 组件速查表与动效参数表

| 组件 | 规则 |
|---|---|
| 按钮 | 高 40px（紧凑 32 / 主要操作 44）；圆角 8px；主/次/危险层级明确；悬停、按下、禁用、聚焦四态 |
| 输入框 | 高 40–44px，内边距 12px；标签常驻；错误文字贴近字段并程序化关联 |
| 导航 | 当前项以文字/底色/边框标记；焦点顺序符合阅读顺序；窄屏有可访问的展开按钮与当前页提示 |
| 卡片 | 内边距 16–24px，圆角 12px；默认用边框或留白分层；可点击卡片有完整悬停/焦点态 |
| 表格 | 数字列右对齐 + 等宽数字；行高 44–52px；横向溢出保留可操作滚动区 |
| 标签/徽章 | 高 22–28px；浅底深字；短而明确；状态不只靠颜色 |
| 空状态 | 说明具体状态及原因；给相关操作入口；插图只在帮助理解时出现 |
| 加载态 | 短操作用局部反馈；骨架屏匹配真实结构；长等待给进度或可恢复说明 |
| 错误态 | 说明问题和下一步；字段错误可被辅助技术读取；系统错误给重试/恢复入口 |

| 动效项 | 参数与条件 |
|---|---|
| 微交互 | 120–180ms，用于按钮等局部状态反馈 |
| 面板、弹层 | 180–240ms，用于层级或显隐变化 |
| 缓动 | `cubic-bezier(0.2, 0, 0, 1)` |
| 按压 | 降低亮度或缩放至 `0.98` |
| 悬停 | 微调底色或边框 |
| 位移距离 | 原访谈未设固定值，按具体层级变化确定 |
| 滚动触发 | 辅助内容进入视野，避免阅读延迟与重复播放 |
| 禁用条件 | 静态文本、无意义装饰、整页滚动不加动画；减少动态效果偏好下移除非必要运动 |
| 时长约束 | 少用超过 300ms 的常驻转场 |

## 6. 决策偏好 · 前端工程与实现偏好（来自 r1b）

| 领域 | 偏好 |
|---|---|
| CSS | 沿用项目方案；新项目偏好原生 CSS，组件项目配 CSS Modules；按 reset、tokens、base、layout、components、utilities 分层（可用 `@layer` 固定优先级）；变量按用途命名（`--color-text-muted`）；规则内顺序：布局 → 尺寸 → 排版 → 外观 → 交互 |
| HTML 与无障碍 | `header/main/nav` 表达区域，标题层级连续；操作用 `button`，跳转用 `a`，输入配 `label`；保留键盘与可见焦点；错误信息关联字段；动态结果按需 `aria-live` |
| 原生 JS | ES Modules，按业务职责拆分；DOM 查询集中在功能入口；列表按需事件委托；监听器随生命周期清理；状态保存业务数据，由明确的更新函数同步 DOM；只在可恢复或需要反馈的边界捕获错误并保留诊断信息 |
| 框架 | 团队约束优先；复杂交互常选 React，重模板协作选 Vue，轻量项目可选 Svelte；按独立职责/复用/更新边界拆组件；状态尽量局部化，跨层需求明确后再提升或引入 store |
| 响应式 | 移动优先，按内容开始拥挤的位置定断点；Grid/Flex + `minmax()`；字号与间距用有上下限的 `clamp()`；可嵌入组件用容器查询，页面布局用媒体查询 |
| 性能与加载 | 图片给尺寸、`srcset/sizes`，首屏主图优先、屏外懒加载；字体选字重、子集化、配 `font-display`；动画优先 `transform/opacity`；第三方库须有明确收益并评估体积、维护与无障碍成本 |

**5 个个人技巧**

```css
.card { padding-inline: 1rem; }                                  /* 逻辑属性 */
.title { font-size: clamp(1.75rem, 4vw, 3rem); }                 /* 流体字号设边界 */
.grid > * { min-inline-size: 0; }                                /* 允许网格子项收缩 */
button:focus-visible { outline: 3px solid var(--focus); outline-offset: 3px; } /* 清晰焦点 */
```
```js
const controller = new AbortController()
window.addEventListener('resize', updateLayout, { signal: controller.signal })
// 组件销毁时调用 controller.abort() —— 同一个信号统一清理监听器
```

**小工具（命名直接表达契约、错误尽早暴露）**

```js
function assertFiniteNumber(value) {
  if (!Number.isFinite(value)) throw new TypeError('需要有限数值')
}
```

**5 条前端决策原则**：① 先满足用户任务和可访问性，再打磨视觉细节。② 优先沿用项目已有且可靠的约定。③ 状态放在最接近使用位置的地方。④ 抽象服务已出现的共同需求。⑤ 用真实内容、键盘操作和目标设备验证实现。

## 7. 实战案例：实现模板（约 35 行起手，来自 r2 §7）

```html
<!doctype html>
<html lang="zh-CN">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>项目设置</title>
<style>
@layer reset, tokens, base, layout, components, utilities;
@layer reset {
  *, *::before, *::after { box-sizing: border-box; }
  body, h1, p { margin: 0; }
  button, input { font: inherit; }
  img { display: block; max-inline-size: 100%; }
}
@layer tokens {
  :root {
    --bg: #F7F8FA; --surface: #FFFFFF; --text: #182230;
    --text-muted: #5D6878; --border: #DCE1E8; --focus: #315EFB;
    --font-zh: "PingFang SC", "Microsoft YaHei", "Noto Sans SC", sans-serif;
    --content-max: 1200px; --space-6: 24px; --space-12: 48px;
  }
}
@layer base {
  body { font: 400 1rem/1.6 var(--font-zh); color: var(--text); background: var(--bg); }
  h1 { font-size: clamp(1.75rem, 4vw, 3rem); line-height: 1.2; }
  :focus-visible { outline: 3px solid var(--focus); outline-offset: 3px; }
}
@layer layout {
  .container { max-inline-size: var(--content-max); margin-inline: auto; padding: var(--space-12) var(--space-6); }
  .stack { display: grid; gap: var(--space-6); }
  .stack > * { min-inline-size: 0; }
}
</style>
<main class="container stack">
  <h1>项目设置</h1>
</main>
</html>
```

## 8. 边界与失效条件

- **项目已有设计系统/品牌规范**：优先沿用；本规范只作为没有既定约束时的默认起点。
- **暗色主题**：原访谈只给了映射原则，没有具体色值；实施时按下表原则自行推导并做对比度验证。
- **数据可视化**：原访谈仅给出原则（有限色板、直接标注、清晰坐标、不只靠颜色区分系列），没有完整图表规范。
- **Demo 页**：首版访谈曾产出单文件品牌落地页（存档于 `data/archive/`），但其请求未带 `<thinking>` 标签，未纳入正式素材；正式素材为上述规范＋工程偏好＋35 行模板。
- 本规范来自 2026-12-19 对 `gpt-6.2-sol` 的访谈；模型或系统提示变化后需重新蒸馏。

## 9. 素材来源

- `data/responses/13-frontend-r1a.text.md`：设计观 5 条、字体/色彩/空间/质感/布局/组件/动效/无障碍细则、12 条反俗套、两套备选气质。
- `data/responses/15-frontend-r1b.text.md`：工程与实现偏好表、5 个技巧、小工具、5 条决策原则。
- `data/responses/19-frontend-r2.text.md`：风格一句话、完整设计令牌 CSS、18 条硬性规则、14 条禁止项、组件速查表、动效参数表、35 行模板、系统提示词。


---

# Part B · 语言无关（跨平台）规范（来自 21-frontend-agnostic-r1 / 22-frontend-agnostic-r2）

> **风格一句话**：内容先于装饰，反馈安静准确，状态完整可达。

## 10. 语言无关内核与硬性规则

**5 条内核**（r1 §1）
- **内容先于装饰**：先排清阅读顺序、主要任务与下一步，再定色彩、层次和动效。
- **安静而准确**：视觉强调与任务优先级一致；同一语义用同一令牌；文案说清结果和下一步。
- **状态闭环**：区分初载、刷新、空、失败和成功；刷新尽量保留旧内容，失败保留输入并给恢复入口。
- **无障碍是验收条件**：不用颜色、手势或声音单独传意；支持平台可用的键盘、触控、读屏和文字缩放。
- **统一语义，不强求像素一致**：Web/Svelte 沿用 DOM 语义；小程序优先平台组件与授权流程；桌面端补齐菜单、快捷键和窗口缩放。

**24 条硬性规则**（r2 §3，按分组）

| 分组 | 必须做到 |
|---|---|
| 视觉 | ① 主要任务和下一步在不依赖装饰的情况下可辨认。② 视觉强调与任务优先级一致。③ 同一语义使用同一令牌。 |
| 布局 | ④ 布局切换由内容是否放得下决定，不猜设备。⑤ 空间不足允许换行或改单列，双栏须有足够空间支撑并行任务。⑥ 验证窄窗口、横屏、大字、安全区与软键盘。 |
| 组件 | ⑦ 按钮表达操作意图与可用性。⑧ 输入组件区分当前值与校验结果。⑨ 列表区分行与容器并使用稳定身份。⑩ 导航区分目的地与导航栈。 |
| 交互 | ⑪ 区分初载、刷新、空、失败与成功。⑫ 刷新时能保留旧内容就保留，并维持用户上下文。⑬ 失败时保留有效输入、说明结果并提供恢复入口。 |
| 无障碍 | ⑭ 优先采用平台语义，并核对名称、角色与状态。⑮ 验证可用输入方式能完成主任务，键盘焦点可见且顺序合理。⑯ 关闭弹层后归还焦点，字段错误关联字段。⑰ 尊重系统减少动态效果设置。 |
| 性能 | ⑱ 图片按显示尺寸供图并预留空间，首屏关键图不懒载。⑲ 字体只加载必要字重，并验证回退和布局位移。⑳ 长列表懒建或复用，验证滚动和焦点恢复。㉑ 在真机上确认重计算、解码和大数据处理没有长期阻塞界面线程。 |
| 工程 | ㉒ 状态有明确所有者，数据向下、事件向上。㉓ 副作用放在事件或生命周期边界，离开时清理。㉔ 验证过期响应不会覆盖新结果。 |

**状态归属决策树**（r2 §5）：能推导 → 直接计算；只一处使用 → 就近持有；多处需要同步 → 提升到最近共同所有者；跨页、深链或持久化 → 按语义交给共享存储、路由或持久层。渲染不做 I/O；退出时取消订阅、计时器和请求，防旧结果回写。

**自适应决策树**（r1 §6）：当前空间装得下内容与操作？→ 流式伸缩；装不下？→ 换行或单列；空间足以支持并行任务？→ 双栏。断点由内容决定，不猜设备。

**样式体系选型**（r1 §5）

| 项目条件 | 选型与避坑 |
|---|---|
| 内容站、少依赖 | 原生 CSS：`@layer` 管层级；避免无层规则意外盖过有层规则 |
| 组件多、需局部隔离 | CSS Modules：类名局部化；主题走共享令牌，不靠全局穿透 |
| 团队已统一令牌、迭代快 | Tailwind：用语义令牌；不拼接扫描器无法识别的类名 |
| 组件库确需复杂动态样式 | CSS-in-JS：先验证 SSR、注入顺序与运行时成本；简单主题先用变量 |
| SwiftUI | Modifier 表达局部变化；次序会改变边界，主题从环境注入 |
| Compose | Modifier 从外部传入并用于根节点；核对点击、裁剪与间距顺序 |
| Flutter | `ThemeData` 统一默认值，`ThemeExtension` 扩展；局部覆盖限制作用域 |

## 11. 平台映射表（概念 → 各栈落地）

| 概念 | CSS 变量 | Tailwind v4 | SwiftUI | Jetpack Compose | Flutter |
|---|---|---|---|---|---|
| 背景 | `--surface` | `bg-surface` | `Color("Surface")` | `colorScheme.surface` | `colorScheme.surface` |
| 主色 | `--primary` | `bg-primary` | `.tint` | `colorScheme.primary` | `colorScheme.primary` |
| 正文 | `--body-size` | `text-body` | `.font(.body)` | `typography.bodyLarge` | `textTheme.bodyMedium` |
| 间距 | `--space` | `gap-2` / `--spacing` | `VStack(spacing:)` | `Arrangement.spacedBy` | `SizedBox` |
| 圆角 | `--radius-card` | `rounded-card` | `RoundedRectangle` | `MaterialTheme.shapes` | `BorderRadius` |
| 浮层 | `--shadow-pop` | `shadow-pop` | `.shadow` | `Surface(shadowElevation=…)` | `Material(elevation:…)` |
| 动效 | `--motion-fast` | `duration-(--motion-fast)` | `withAnimation` | `tween` | `AnimatedContainer` |
| 焦点 | `--focus` + `:focus-visible` | `focus-visible:ring-2` | 系统焦点样式 / `@FocusState` | `onFocusChanged` + 边框 | `Focus` + 边框 |

令牌按语义命名；Tailwind 语义类用 `@theme` 注册；原生优先系统字号与焦点反馈；阴影统一的是"层级"，不是数值。

## 12. 各栈最小起手模板（r2 §6）

**原生 CSS**（`@layer` 管级联，避免无层规则意外覆盖）

```css
@layer tokens, components;
@layer tokens {
  :root { --surface: Canvas; --space: 1rem; }
}
@layer components {
  .panel { background: var(--surface); padding: var(--space); }
}
```

**Tailwind v4**（注册语义类，用完整类名，不动态拼接）

```css
@import "tailwindcss";
@theme {
  --color-surface: Canvas;
  --text-body: 1rem;
}
```

**SwiftUI**（主题用环境值，局部差异用 Modifier，留意顺序）

```swift
struct Panel: View {
    var body: some View {
        Text("内容").font(.body).padding()
            .background(Color("Surface"))
    }
}
```

**Jetpack Compose**（外部传入的 Modifier 用在根节点；核对点击、裁剪、间距顺序）

```kotlin
@Composable
fun Panel(modifier: Modifier = Modifier) {
    MaterialTheme {
        Surface(modifier = modifier, color = MaterialTheme.colorScheme.surface) {
            Text("内容", style = MaterialTheme.typography.bodyLarge)
        }
    }
}
```

**Flutter**（应用主题统一默认值；扩展用 `ThemeExtension`，限制局部覆盖）

```dart
MaterialApp(
  theme: ThemeData(),
  home: const Scaffold(body: Text('内容')),
)
```

## 13. 跨平台验收清单（14 条，r2 §7）

- [ ] 用键盘完成主任务：顺序合理、焦点可见，关弹层后归还焦点。
- [ ] 触屏操作不依赖悬停或唯一手势，触控目标可操作。
- [ ] Web 核对原生语义，ARIA 只补缺口，名称、角色和状态准确。
- [ ] iOS 用 VoiceOver 验证标签、值、分组和操作。
- [ ] Android 用 TalkBack 验证顺序、状态和操作；Flutter 在两端实测并检查 `Semantics` 不重复播报。
- [ ] Web 普通文字对比度 ≥4.5:1，大字 ≥3:1；检查控件边界与焦点的适用对比度。
- [ ] 放大文字或窗口缩放后，文字不裁切、主操作仍可达。
- [ ] 窄窗、横屏、安全区与键盘弹出时，内容和操作不被挡住。
- [ ] 开启减少动态效果后动效遵循设置，且不阻断操作。
- [ ] 字段错误可定位，关键更新适度播报，不无故抢焦点。
- [ ] 模拟初载、刷新、空、失败和成功，验证保留输入及恢复路径。
- [ ] 首屏关键图不懒载；图片和字体回退不造成未处理的布局位移。
- [ ] 长列表滚动流畅，重排或刷新后焦点、滚动可恢复。
- [ ] 在真实设备执行真实任务，测量 UI 线程阻塞，再决定优化。

## 14. Part B 的边界与失效说明

- 跨端规范统一的是**语义、行为与验收标准**，不是像素数值；阴影、间距等视觉数值可按平台惯例调整（"阴影统一的是层级，不是数值"）。
- 各栈 API 写法来自 2026-12-19 访谈时的版本（Tailwind v4 `@theme`、`@Observable`/`@Bindable`、`rememberSaveable`、`ThemeExtension`）；框架升级后以官方文档为准。
- 本部分未覆盖：Web Components、Electron/Tauri 桌面细节、小程序具体 API、TV/车机等特殊端；遇到时按 §10 内核与 §13 验收清单类推。

## 15. 素材来源补充

- `data/responses/21-frontend-agnostic-r1.text.md`：跨端风格内核、平台映射表、组件/状态/样式选型、自适应、24 条以内的性能与无障碍清单、12 条禁止项、5 条原则。
- `data/responses/22-frontend-agnostic-r2.text.md`：风格一句话、平台映射表、24 条硬性规则、12 条禁止项、组件与状态速查、5 个栈起手模板、14 条跨平台验收清单、系统提示词。
