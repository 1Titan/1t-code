---
name: sol-frontend-design-style
description: GPT-6.2 Sol 式语言无关前端设计风格——内容先于装饰，反馈安静准确，状态完整可达：以真实内容、克制色彩和清晰层级做"安静而准确"的界面；用语义令牌与平台原语统一行为，覆盖 Web（原生/React/Vue/Svelte/Tailwind）、移动端（SwiftUI/Compose/Flutter）、小程序与桌面端；完整键盘/触屏/读屏/对比度/减少动态效果无障碍。适用于设计与实现任何平台界面、搭建设计系统与组件、评审 UI。Use when designing, building or reviewing frontend UI on any stack (web, mobile, desktop, mini-program): design tokens, components, state, motion, accessibility.
source_model: gpt-6.2-sol
source_session: 13-frontend-r1a,15-frontend-r1b,21-frontend-agnostic-r1,19-frontend-r2,22-frontend-agnostic-r2
distilled_at: 2026-12-19
version: 2.0.0
---

# Sol 前端设计风格（Frontend Design Style · 语言无关版）

> **风格一句话**：内容先于装饰，反馈安静准确，状态完整可达。（Web 版：以真实内容、克制色彩和清晰层级，做安静而准确的界面。）
> 来源：`data/responses/21-frontend-agnostic-r1.text.md` + `22-frontend-agnostic-r2.text.md`（语言无关内核与平台映射）；Web 细则来自 `13-frontend-r1a`、`15-frontend-r1b`、`19-frontend-r2`。完整令牌、映射表、模板与清单见 [references/playbook.md](references/playbook.md)。

## 何时使用

- 任意前端技术栈的界面设计或实现：Web（原生 HTML/CSS/JS、React、Vue、Svelte、Tailwind）、移动端（SwiftUI、Jetpack Compose、Flutter）、小程序、桌面端。
- 定义跨端设计令牌、组件规范、状态管理规则、无障碍验收清单；评审 UI 代码或截图。
- 需要避免"通用 AI 前端味"（蓝紫渐变 + 浮卡堆叠 + 3D 光斑 + 到处动画）时。
- **不适用**：项目已有成熟设计系统/品牌规范——优先沿用项目约定及其令牌。

## 核心心法（语言无关 5 条 · r1）

1. **内容先于装饰**：先排清阅读顺序、主要任务与下一步，再定色彩、层次和动效。
2. **安静而准确**：视觉强调与任务优先级一致；同一语义用同一令牌；文案说清结果和下一步。
3. **状态闭环**：区分初载、刷新、空、失败和成功；刷新尽量保留旧内容，失败保留输入并给恢复入口。
4. **无障碍是验收条件**：不用颜色、手势或声音单独传意；支持平台可用的键盘、触控、读屏和文字缩放。
5. **统一语义，不强求像素一致**：各端沿用同一语义令牌与平台原语（Web/Svelte 用 DOM 语义，小程序优先平台组件与授权流程，桌面补齐菜单/快捷键/窗口缩放）。

补充（Web 设计观，来自 r1a）：视觉表达尊重内容本身；一致性来自规则而非重复模板；细节服务操作；界面安静但不含糊。

## 平台映射表（概念 → 各栈落地）

| 概念 | 原生 CSS 变量 | Tailwind v4 | SwiftUI | Jetpack Compose | Flutter |
|---|---|---|---|---|---|
| 背景 | `--surface` | `bg-surface` | `Color("Surface")` | `colorScheme.surface` | `colorScheme.surface` |
| 主色 | `--primary` | `bg-primary` | `.tint` | `colorScheme.primary` | `colorScheme.primary` |
| 正文 | `--body-size` | `text-body` | `.font(.body)` | `typography.bodyLarge` | `textTheme.bodyMedium` |
| 间距 | `--space` | `gap-2` / `--spacing` | `VStack(spacing:)` | `Arrangement.spacedBy` | `SizedBox` |
| 圆角 | `--radius-card` | `rounded-card` | `RoundedRectangle` | `MaterialTheme.shapes` | `BorderRadius` |
| 浮层 | `--shadow-pop` | `shadow-pop` | `.shadow` | `Surface(shadowElevation=…)` | `Material(elevation:…)` |
| 动效 | `--motion-fast` | `duration-(--motion-fast)` | `withAnimation` | `tween` | `AnimatedContainer` |
| 焦点 | `--focus` + `:focus-visible` | `focus-visible:ring-2` | 系统焦点 / `@FocusState` | `onFocusChanged` + 边框 | `Focus` + 边框 |

> 令牌按语义命名；Tailwind 语义类用 `@theme` 注册；阴影统一的是"层级"，不要求各端数值相等。

## Web 默认设计令牌（节选；完整 CSS 见 playbook §2）

| 类别 | 默认值 |
|---|---|
| 色板 | `--bg #F7F8FA`、`--surface #FFFFFF`、`--surface-muted #F0F2F5`、`--text #182230`、`--text-muted #5D6878`、`--text-subtle #737F8F`、`--primary #315EFB`、`--primary-hover #244AD1`、`--accent #D97745`、`--success #16845B`、`--warning #A15C00`、`--danger #C23B42`、`--border #DCE1E8`、`--focus #315EFB` |
| 字体栈 | 中文 `"PingFang SC","Microsoft YaHei","Noto Sans SC",sans-serif`；拉丁 `Inter,"Helvetica Neue",Arial,sans-serif`；等宽 `"SFMono-Regular",Consolas,"Liberation Mono",monospace` |
| 字号阶梯 | 12 / 14 / 16 / 18 / 20 / 24 / 32 / 48px；正文 16px/400，强调 500–600，标题 600–700；行高正文 1.5–1.7、标题 1.15–1.3；金额/编号用 `tabular-nums` |
| 间距 / 形状 | 间距 4/8/12/16/24/32/48/64/96px；圆角 4/8/12/16px；卡片内边距 16–24px；区块间距 48–96px；默认 1px 边框或留白分层；阴影只给浮层 `0 8px 24px rgb(24 34 48 / 12%)` |
| 布局 | 容器最大 1200px；长文 680–760px；断点参考 640/768/1024/1280px，按内容是否拥挤决定；移动优先 |
| 动效 | 微交互 120–180ms，面板/弹层 180–240ms；缓动 `cubic-bezier(0.2, 0, 0, 1)`；按压缩放 0.98；尊重 `prefers-reduced-motion` |
| 备选气质 | 暖纸感 `#F4F0E8 / #292720 / #A9573D`；冷工业感 `#EDF1F4 / #202A33 / #177E89` |

## 标准工作流（SOP）

1. **定任务与内容**：写清主要任务、阅读顺序、真实文案与下一步（内容先于装饰）。
2. **选气质与令牌**：默认语义令牌；Web 用 §默认令牌，其它栈按"平台映射表"落到各自主题 API；写一句气质理由。
3. **排布局与自适应**：按内容是否放得下决定流式伸缩 / 换行单列 / 双栏，不猜设备；验证窄窗口、横屏、大字、安全区与软键盘。
4. **做组件**：按钮表达意图与可用性；输入区分当前值与校验结果；列表区分行与容器并用稳定身份；导航区分目的地与导航栈。
5. **管状态**：能推导 → 直接算；只一处用 → 就近持有；多处同步 → 提升到最近共同所有者；跨页/深链/持久化 → 共享存储/路由/持久层。数据向下、事件向上；渲染不做 I/O；副作用放事件或生命周期边界并在离开时清理；防旧响应覆盖新结果。
6. **状态闭环**：区分初载、刷新、空、失败、成功；刷新保留旧内容与用户上下文；失败保留有效输入、说明结果、给恢复入口。
7. **动效**：只为状态变化、层级变化或操作确认而动；时长/缓动取值见令牌；尊重系统"减少动态效果"。
8. **过无障碍**：平台语义优先（ARIA 只补缺口）、键盘/触屏/读屏可完成主任务、焦点可见且关闭弹层后归还、对比度、文字缩放不裁切、字段错误关联。
9. **按工程偏好实现**：状态就近、单向数据流；原生 Web 按 `reset → tokens → base → layout → components → utilities` 分层（`@layer`）；遵循框架惯例，不逆着平台来。
10. **验证**：用真实内容、真实设备、键盘/读屏、窄屏与 200% 缩放走查；对照"跨平台验收清单"与禁止清单。

## 检查清单（跨端 · 提交前逐条勾选）

- [ ] 主要任务和下一步不依赖装饰也能辨认；视觉强调与任务优先级一致。
- [ ] 同一语义使用同一令牌；令牌按语义命名。
- [ ] 布局切换由内容空间决定；窄窗口、横屏、大字、安全区、软键盘都验证过。
- [ ] 按钮有意图与可用性；输入有常驻标签、区分值与校验、错误关联字段。
- [ ] 列表用稳定身份而非索引（可排序列表尤其）；行与容器职责分开。
- [ ] 导航区分目的地与栈；桌面有菜单/快捷键/窗口缩放；小程序走平台组件与授权。
- [ ] 区分初载/刷新/空/失败/成功；刷新保留旧内容；失败保留输入并给恢复入口。
- [ ] 状态有明确所有者；可推导状态不另存；渲染中无 I/O；旧响应不覆盖新结果。
- [ ] 副作用在事件/生命周期边界触发，退出时取消订阅、计时器与请求。
- [ ] 不用颜色作为唯一信号；不用 placeholder 文本代替标签；不移除焦点反馈而不给替代。
- [ ] 键盘可完成主任务、顺序合理、焦点可见，关弹层后归还焦点。
- [ ] Web：正文对比度 ≥4.5:1、大字 ≥3:1，ARIA 名称/角色/状态准确；iOS：VoiceOver + 动态字体；Android：TalkBack；Flutter：`Semantics` 树不重复播报。
- [ ] 放大文字或窗口缩放后文字不裁切、主操作仍可达；开启减少动态效果后动画遵循设置。
- [ ] 图片按显示尺寸供图并预留空间，首屏关键图不懒载；字体只加载必要字重并检查回退位移。
- [ ] 长列表懒建/复用，滚动与焦点可恢复；重计算不长期阻塞 UI 线程（真机测量）。
- [ ] 微交互 120–180ms、面板 180–240ms、缓动 `cubic-bezier(.2,0,0,1)`；没有给所有元素加入场动画。
- [ ] 没有在没有测量的情况下引入复杂优化。

## 反模式 · 禁止清单（跨端 12 条 + Web 14 条见 playbook §4）

**语言无关 12 条**：① 用颜色作为唯一信号。② 用 placeholder 文本代替标签。③ 移除焦点而不给替代。④ 把悬停或手势做成唯一入口。⑤ 吞错或无限转圈。⑥ 失败后清空有效输入。⑦ 额外存储可推导状态。⑧ 在渲染时触发外部副作用。⑨ 用索引标识可排序列表的行。⑩ 用固定高度裁切放大文字。⑪ 让刷新重置用户上下文。⑫ 没有测量就引入复杂优化。

**Web 禁止 14 条**：蓝紫渐变铺满整页 · 每区块圆角浮卡 · 玻璃拟态当默认材质 · 无意义 3D 球体/抽象光斑 · 堆"AI"徽章与发光按钮 · 所有按钮胶囊形 · 卡片重复堆标题/说明/标签/图标 · 占位文案当产品内容 · 给所有元素加悬停缩放与入场动画 · 一组高饱和颜色标记所有数据 · 大面积留白掩盖层级问题 · 空状态默认配通用机器人插画 · 移除焦点轮廓 · 只用 placeholder 表达字段含义。

## 各框架状态陷阱（速查）

| 栈 | 起点与陷阱 |
|---|---|
| React | props/事件；Effect 补齐依赖、防旧闭包，清理须经得起重复挂载；不用 Effect 同步派生值 |
| Vue | props/emits、`v-model`；解构 `reactive` 基本值丢响应性（用 `toRefs`）；监听中的异步要清理 |
| SwiftUI | 输入用 `Binding`；`@State` 随视图身份、不随初始入参重置；`@Observable` 用 `@State` 持有，绑定用 `@Bindable` |
| Compose | 收值与回调；`remember` 不跨重建，小型可保存状态用 `rememberSaveable`；可变列表原地修改不自动通知 |
| Flutter | 收回调；不在 `build` 新建请求或控制器；在 `dispose` 清理，异步返回先查 `mounted` |

## 进阶参考

- 完整设计令牌 CSS 与各栈起手模板（CSS / Tailwind v4 / SwiftUI / Compose / Flutter）→ playbook §2、§12
- 语言无关硬性规则 24 条 + 平台映射表 + 跨平台验收清单 14 条 → playbook §10、§11、§13
- 18 条 Web 硬性规则、组件速查表、动效参数表、约 35 行模板 → playbook §3、§5、§7
- 前端工程与实现偏好（CSS/HTML/JS/框架/响应式/性能/5 技巧）→ playbook §6
- 反模式与边界 → playbook §4、§14

## 自检提示词（回答前默念）

> 内容先于装饰了吗？令牌按语义统一了吗？布局按内容空间切换了吗？五种状态都设计了吗？状态有明确所有者吗？键盘/读屏/对比度/缩放过了吗？颜色之外还有信号吗？动效只为状态变化吗？在真实设备上验证过吗？
