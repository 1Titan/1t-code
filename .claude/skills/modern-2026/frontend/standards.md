# 前端规范（2026，平台无关）

适用于 Web、移动端（原生与跨端）、桌面端、小程序、桌面壳（Tauri/Electron）等一切客户端界面项目；文中框架示例是当前主流选择，不要求使用某一种语言。本文件只规定**客户端实现选型**：质量阈值同时受 [100k-quality-spec.md](../quality/100k-quality-spec.md) 管辖（数值以该文件为唯一来源）；设计原则、布局手法、断点与可访问性底线以 [ui-design.md](../design/ui-design.md) 为唯一来源；设计系统选型与组件规范以 [frontend-design-standards.md](../bigtech/frontend-design-standards.md) 为准。

标记约定（与 `SKILL.md` 一致）：**必须 / 强制 / 禁止** = 硬约束，违反即未完成；**应当 / 优先** = 默认遵守，偏离须在交付说明写明理由。执行者 = 加载本 skill 并执行任务的 AI agent。文中版本号是 2026-12 参考基线，**实际版本一律以项目锁文件与官方最新稳定版为准**（核实结果见第 9 节）。

本文件首次出现的术语：

- **渲染策略**：决定页面 HTML 在何时、何地生成的方式（SSG/ISR/SSR/SPA/混合）。
- **SSG**（Static Site Generation，静态站点生成）：构建时生成 HTML。
- **ISR**（Incremental Static Regeneration，增量静态再生）：构建后按需或定时重新生成静态页面。
- **SSR**（Server-Side Rendering，服务端渲染）：每次请求在服务端生成 HTML。
- **SPA**（Single-Page Application，单页应用）：一次加载应用外壳，后续路由与视图在客户端切换。
- **服务端组件 / Islands**：在服务端渲染、默认不向客户端发送组件 JS 的组件模式（Islands 指页面以静态 HTML 为主、仅在交互孤岛内加载客户端 JS 的架构）。
- **代码分割**（code splitting）：按路由或交互边界把打包产物拆成多个按需加载的 chunk。
- **幂等**（idempotent）：同一请求执行一次或多次，服务端结果相同（GET/PUT/DELETE 通常幂等，POST 通常不幂等）。
- **CSP**（Content Security Policy，内容安全策略）：通过响应头限制脚本、样式、图片等资源来源的浏览器安全机制。
- **CORS**（Cross-Origin Resource Sharing，跨域资源共享）：服务端声明允许哪些跨源来源访问资源的机制。

## 30 秒红线

以下 6 条是任何前端交付前不可绕过的硬门禁；括号内为验收判定条件。

- **禁止 2019 旧栈与旧写法**：执行者禁止在新代码与新依赖中引入 Create React App、`react-scripts`、class 组件、`forwardRef` 包裹、`defaultProps`、`propTypes`、`React.FC` 模板、`useEffect` 里手写数据请求、Next Pages Router 新建项目、Vue 2/Options API 新建组件、Vuex 新项目、NgModule、`*ngIf`/`*ngFor`、Gatsby、Nuxt 2、Cordova、`tslint`、`node-sass`、Enzyme。（验收：对源码与依赖清单检索上述名称，命中数为 0。）
- **新代码框架基线**：新项目必须选用 React 19+ / Vue 3.5+ / Svelte 5 runes / Angular 19/20+ / Next.js 15/16 App Router / Nuxt 4 / Astro / React Router 7+ framework / TanStack Start 之一；跨端项目必须选用 React Native 新架构/Expo、Flutter 3.x 或 Tauri 2。（验收：项目锁文件主版本落在左列，选型理由写入 ADR。）
- **架构**：代码必须按 `features/<name>/` 按功能组织，共享代码必须放 `shared/`；模块依赖必须单向 `ui → application → domain → shared`；该边界必须由边界检查工具强制并进 CI；单个组件必须 ≤ 200 行、单个文件必须 ≤ 400 行（行数口径见 1.6）。（验收：边界工具 CI 退出码为 0，越界导入与深层导入报告为 0，超限组件/文件数为 0。）
- **安全**：认证令牌必须只存放于 `HttpOnly` + `Secure` + `SameSite` Cookie 或平台安全存储；禁止密钥/API Token 进入前端包；禁止用 `innerHTML` 拼接用户输入；CSP 必须收紧到必要来源。（验收：前端产物扫描无密钥与令牌；`localStorage` 无认证令牌；用户输入进入 `innerHTML` 的调用点为 0；CSP 不含 `*` 与脚本级 `unsafe-inline`/`unsafe-eval`。）
- **性能硬预算**：LCP/INP/CLS 预算必须进入 CI（Lighthouse CI 或真实用户监控），回归必须阻断合并；首屏关键路径资源必须同步加载，其余资源必须懒加载。（验收：CI 存在三项指标预算检查且超预算时阻断合并；首屏关键路径以外的 JS/图片/字体均为按需或懒加载。）
- **职责边界**：布局手法、断点与 WCAG 2.2 不在本文件定义，执行者必须按 [ui-design.md](../design/ui-design.md) 第 3、7 节执行；本文件只规定实现选型。（验收：交付说明分别引用 ui-design 与本文对应条款，未在本文重复定义布局与可访问性阈值。）

## 1. 渲染与架构

- **1.1 渲染策略按内容选择**：执行者必须按页面内容与交互密度选择渲染策略：内容站（文档、博客、营销页）优先 SSG/ISR；动态应用（登录后内容、实时数据）用 SSR + 流式输出；后台交互密集应用（管理后台、编辑器）用 SPA；同一产品含多种页面时按路由拆分策略。**反例**：管理后台全站 SSR 且每个操作都整页刷新；**正例**：内容页 SSG、账户页 SSR、后台 SPA。**验收**：路由清单中每条路由标注策略与理由；SSG/ISR 页面构建产物为静态 HTML，SPA 路由切换不触发整页刷新。
- **1.2 默认服务端组件 / Islands**：执行者必须默认采用服务端组件或 Islands 架构以减少客户端 JS；仅当组件需要状态、事件处理、浏览器 API 或依赖 `useEffect` 的客户端能力时，才把它标为客户端组件；客户端组件必须放在交互边界（按钮、表单、弹层、图表容器）。**反例**：在页面顶层写 `"use client"` 让整页进入客户端包；**正例**：页面为服务端组件，仅其内部的 `<AddToCartButton>` 是客户端组件。**验收**：客户端入口文件清单可枚举且与交互边界一致；首屏客户端 JS 不包含纯展示组件。
- **1.3 路由级代码分割与首屏关键路径**：执行者必须对每个路由做代码分割；首屏关键路径（渲染首屏所需的 HTML、关键 CSS、首屏字体、主入口 JS）必须同步加载，其余路由、弹层、折叠区、非首屏组件必须懒加载（动态 `import()` 或框架等价能力）。**验收**：构建产物按路由拆分；首屏网络请求瀑布中存在未标记 `async`/`defer`/懒加载的非关键脚本数为 0；`<link rel="preload">` 仅用于首屏高概率资源。
- **1.4 目录与依赖方向**：执行者必须按业务功能/领域组织目录（`features/<name>/`），共享 UI 与工具放 `shared/`；依赖必须单向 `ui → application → domain → shared`；模块外代码禁止跨模块深层导入，只能从每个模块的唯一公开入口导入；该边界必须由 `eslint-plugin-boundaries` 或 `dependency-cruiser` 等边界工具写入仓库配置并在 CI 强制。**正例**：`features/order/ui/OrderList.tsx` 导入 `features/order/index.ts` 或 `shared/ui/Button.tsx`；**反例**：`features/cart/ui/Cart.tsx` 直接导入 `features/order/domain/price.ts`。**验收**：边界工具 CI 退出码为 0；深层导入与反向依赖报告为 0（规则口径见 [100k-quality-spec.md](../quality/100k-quality-spec.md) Q2.2、Q2.3、Q2.6）。
- **1.5 状态分层**：执行者必须按状态来源放置状态：服务端状态交给数据请求层（查询缓存库或框架数据加载器）；全局客户端状态必须保持最小（仅主题、会话、跨页面 UI 外壳等）；表单状态必须就近放在表单组件内；可分享的界面状态（筛选、排序、分页、选中的 Tab、搜索关键词）必须写入 URL。**反例**：把接口返回的列表复制进全局 store 并手动同步；把弹窗开关写进 URL。**正例**：列表数据由查询缓存管理，`?status=open&page=2` 写入 URL，弹窗开关用组件本地 `useState`。**验收**：全局状态清单逐项写明理由；刷新页面后筛选/分页状态可从 URL 恢复。
- **1.6 模块入口与规模**：每个模块必须有且只有一个公开入口与单一职责；单个组件函数（含其 JSX/模板）的有效代码行必须 ≤ 200 行；单个源文件的有效代码行必须 ≤ 400 行（中型/大型项目按 [100k-quality-spec.md](../quality/100k-quality-spec.md) 第 1 节更严阈值 350/300 执行；有效代码行口径同该文件术语表）。**验收**：CI 或 lint 输出的组件行数、文件有效代码行超限数为 0；每个模块的公开入口在边界工具配置中登记。

## 2. 框架选型与旧习规避

**优先采用 / 必须避免 对照表**：左列是 2026 参考基线的默认答案，右列项禁止出现在新代码与新依赖中；"适用场景"列用于判断何时选该行，执行者必须按项目实际场景选 1 个主框架并写入 ADR，禁止在同一项目混用两个同类主框架（微前端按 [100k-quality-spec.md](../quality/100k-quality-spec.md) 裁决除外）。

| 维度 | 适用场景 | 优先采用（2026） | 必须避免（2019） |
| --- | --- | --- | --- |
| React | 需要最大生态、服务端组件（RSC）或与 React Native 复用团队与组件资产的 Web/跨端项目 | React 19+：Server Components、Actions、`use`、`useActionState`、`useOptimistic`、ref 直接作为 prop（函数组件不再需要 `forwardRef`） | Create React App、class 组件、`forwardRef` 包裹、`defaultProps`、`propTypes`、`React.FC` 模板、在 `useEffect` 里手写数据请求 |
| Vue | 渐进式增强、团队熟悉模板语法、中小型到中大型 SPA 与中文生态组件库需求 | Vue 3.5+：`<script setup>`、`defineModel`、`useTemplateRef`、Pinia | Vue 2、Options API 新建组件、Vuex 新项目 |
| Svelte | 追求小包体与编译期响应性的交互页面、嵌入式组件、内容为主的站点 | Svelte 5 runes（`$state`、`$derived`、`$effect`、`$props`） | Svelte 4 之前写法（隐式响应式 `$:`、`export let` 作为主要 props 写法） |
| Angular | 大型企业应用、强约束团队、需要依赖注入、RxJS、表单、路由一体化的项目 | Angular 19/20+：standalone 组件、signals、`@if`/`@for`、`inject()` | NgModule 新建项目、`*ngIf`/`*ngFor` 旧模板 |
| 元框架 | 需要路由 + 数据加载 + SSR/SSG 一体化的 Web 应用；按生态选：Next.js 15/16 App Router（React 全栈，Turbopack 构建）；Nuxt 4（Vue 全栈）；Astro（内容站/文档站，Islands）；React Router 7+ framework（React 路由中心应用）；TanStack Start（类型安全全栈、TanStack 生态） | Next.js 15/16 App Router、Nuxt 4、Astro、React Router 7+ framework、TanStack Start | Next Pages Router 新建项目、Gatsby、Nuxt 2 |
| 跨端与移动 | 一套代码多端；React Native 新架构/Expo（JS/TS 团队）；Flutter 3.x（自绘 UI、视觉一致性要求高）；Tauri 2（桌面壳、Rust 后端 + 系统 WebView、包体小）；移动 Web 优先 PWA 能力 | React Native 新架构/Expo、Flutter 3.x、Tauri 2 | Cordova |

**写法判定（正例 / 反例）**：

- `useEffect` 数据请求：反例 `useEffect(() => { fetch('/api/orders').then(setOrders) }, [])`；正例为服务端组件直接取数、路由 loader、查询缓存库或 Action。
- `forwardRef`：反例 `const Input = forwardRef((props, ref) => ...)`；正例 `function Input({ ref, ...props })`（React 19+ 直接把 `ref` 当 prop 接收）。
- `propTypes`/`defaultProps`：反例在函数组件上写 `Component.propTypes = {...}` 或 `Component.defaultProps = {...}`；正例用 TypeScript 类型声明参数，默认值写在解构参数中。
- React `React.FC` 模板：反例 `const Button: React.FC<Props> = () => ...`；正例 `function Button(props: Props) { ... }`。
- Vue 响应式模板引用：正例 `<script setup>` + `const el = useTemplateRef('el')`；反例 Options API 的 `this.$refs.el` 新建组件。
- Svelte 响应式：正例 `let count = $state(0); const doubled = $derived(count * 2);`；反例 `let count = 0; $: doubled = count * 2;` 作为新建组件写法。

**验收**：新建项目锁文件主版本落在"优先采用"列且选型理由有 ADR；对 `src/` 检索 `forwardRef`、`defaultProps`、`propTypes`、`React.FC`、`useEffect` 内直接 `fetch`、`*ngIf`/`*ngFor`、`new NgModule`、`createApp(` 搭配 `data()` 等旧写法，命中数为 0 或有豁免编号。

## 3. 样式与布局

> 布局手法、响应式断点、令牌体系与可访问性底线以 [ui-design.md](../design/ui-design.md) 为唯一来源；本节只规定前端实现选型与工具能力。以下 Baseline（浏览器跨引擎稳定可用性分级，MDN 口径）状态为 2026-12 核实值；目标浏览器低于该状态时执行者必须提供降级样式。

**优先采用**

- **3.1 样式方案**：执行者必须优先选用以下方案之一：Tailwind CSS v4 CSS-first（入口为 `@import "tailwindcss";`，主题用 `@theme {}` 定义并与 [ui-design.md](../design/ui-design.md) 第 2 节的令牌同名映射）、CSS Modules，或组件库提供的主题变量机制。**反例**：Tailwind v3 风格的 `tailwind.config.js` 作为唯一主题来源且未与设计令牌同源；**正例**：`@theme { --color-primary: var(--color-primary-semantic); }` 映射语义令牌。**验收**：入口样式存在 `@import "tailwindcss"` 或 CSS Modules 配置；主题变量名与 `tokens/` 中语义层令牌一一对应。
- **3.2 原生 CSS 能力**：执行者必须优先用原生 CSS 实现 [ui-design.md](../design/ui-design.md) 第 3 节规定的布局（以及第 1 节排版、第 5 节表单所需能力）：自定义属性、Nesting、`@layer`、`:has()`、`:is()`/`:where()`、容器查询 `@container`/`cqi`/`cqw`、`subgrid`、`clamp()`、`color-mix()`、`oklch()`、`light-dark()`、`aspect-ratio`、`text-wrap`、`field-sizing: content`、逻辑属性。其中容器查询、`subgrid`、`text-wrap`、`light-dark()` 为 Baseline 广泛可用；`field-sizing: content` 为 Baseline 2026 新增可用，目标浏览器不支持时必须以 `rows`/`size` 等属性降级。**验收**：构建产物中不引入用于替代上述能力的 polyfill 以外的重型预处理器；不支持 `field-sizing` 的浏览器中多行输入仍可完整操作。
- **3.3 布局实现与平台适配**：执行者必须用 Flexbox + Grid 流式栅格实现布局；满屏高度必须写 `min-height: 100dvh`（不用 `100vh`）；必须适配安全区 `env(safe-area-inset-*)`、滚动条槽位 `scrollbar-gutter: stable`、`prefers-reduced-motion`、`prefers-color-scheme`、`forced-colors`。**验收**：组件样式中 `100vh` 命中数为 0；存在 `scrollbar-gutter: stable` 与 `env(safe-area-inset-*)` 声明；`forced-colors: active` 与 `prefers-reduced-motion: reduce` 媒体查询存在且经走查生效。

**必须避免**

- **3.4 预处理器替代**：禁止依赖 Sass/Less 才能实现的嵌套与变量（原生 Nesting 与自定义属性已覆盖）；禁止用 CSS `@import` 串联多个 CSS 文件（应由构建工具合并或 `@layer` 组织）。**验收**：样式入口无 CSS `@import` 链；lint 或构建中不使用 Sass/Less 解析器，或仅存量迁移。
- **3.5 旧样式库**：禁止整包引入图标字体；禁止使用 Bootstrap 3/4 的 jQuery 插件；禁止通过全局覆盖旧 UI 库样式来改造其外观（组件库主题变量机制除外）。**验收**：依赖清单无图标字体包与 Bootstrap 3/4；全局样式选择器中针对旧 UI 库类名的覆盖规则数为 0。
- **3.6 布局与响应式禁止项**：以下项以 [ui-design.md](../design/ui-design.md) 第 3 节为准：float/clearfix、`table` 布局、绝对定位拼页面、固定 960/1200px 布局、只按视口写死断点（组件级适配必须用容器查询）、`100vh` 全屏、魔法 `z-index: 9999`（必须用层级令牌）、新增 `!important`（ui-design 验收为 0 处）、用 JS 计算布局替代现代 CSS。**验收**：对样式文件检索 `float:`、`display: table`、`100vh`、`!important`、`z-index: 9999`，新增代码命中数为 0；组件级样式中存在 `@container` 查询。

## 4. 交互与浏览器/平台 API

**优先采用**

- **4.1 原生弹层**：弹窗必须用 `<dialog>` + `showModal()`；下拉、提示、菜单优先用 popover API（`popover` 属性 + `popovertarget`）；需要让背景不可交互时用 `inert`；可折叠内容用 `<details>`。Baseline 状态（2026-12）：`<dialog>` 与 `inert` 广泛可用，popover API 为 Baseline 2025 新增可用。**正例**：`<button popovertarget="menu">` + `<div id="menu" popover>`；**反例**：`<div class="modal">` 加 JS 监听点击遮罩关闭。**验收**：弹窗打开后焦点进入弹窗、Esc 关闭、关闭后焦点回到触发元素；不支持 popover 的目标浏览器有降级方案。
- **4.2 原生动效与渲染**：执行者必须优先用 View Transitions API（`document.startViewTransition()`，Baseline 2025 新增可用）、CSS 滚动驱动动画（`animation-timeline`，Baseline 2026 新增可用）、`scroll-snap`（滚动吸附）、`content-visibility: auto`（Baseline 2024 新增可用，跳过屏外渲染）、`contain` 实现转场与性能优化；目标浏览器不支持时必须降级为无动画或 CSS transition（并响应 `prefers-reduced-motion`）。**验收**：源码中存在对应 API 调用或 CSS 声明处均有降级分支；开启减少动态效果后页面无位移动画。
- **4.3 观察器替代轮询监听**：执行者必须优先使用 `IntersectionObserver`/`ResizeObserver`/`MutationObserver` 处理可见性、尺寸、DOM 变化，替代直接监听 `scroll`/`resize`；确需监听 `scroll`/`resize` 时必须用 `requestAnimationFrame` 合并或节流，并附基准说明无法用观察器替代的原因。**验收**：`addEventListener('scroll'|'resize', ...)` 调用点逐一有节流/rAF 封装或豁免理由。
- **4.4 请求控制**：执行者必须优先用 `AbortController` 取消请求（组件卸载、路由切换、重复提交）；超时用 `AbortSignal.timeout`；参数编码用 `URLSearchParams`；表单与文件用 `FormData`；大响应流式处理用 Fetch 流式响应（`response.body`）。**验收**：路由切换与组件卸载时在途请求被取消（单测或 e2e 可见 `AbortError`）；请求层无手写字符串拼接 query。
- **4.5 重计算卸载**：执行者必须把重计算卸载到 Web Worker；**重计算**定义为主线程上单次同步执行超过 50ms（Long Task 阈值）的计算、解析或数据处理。**验收**：性能追踪中主线程 Long Task 无此类计算；Worker 通信有类型定义与错误处理。
- **4.6 离线与 PWA**：离线壳与资源缓存必须用 Service Worker + 明确的缓存策略（如导航请求 network-first、带哈希静态资源 cache-first）；PWA 必须提供 manifest（含 `name`、`short_name`、`start_url`、`display`、图标）；安装提示必须由用户手势触发、可关闭，禁止页面加载即弹出或每次访问重复弹出。**验收**：断网后离线壳可打开；Lighthouse PWA 可安装性检查通过；安装提示代码仅在 `beforeinstallprompt` 捕获后由按钮点击触发，且记录用户拒绝后不再自动弹出。

**必须避免**

- **4.7 框架内混写 jQuery / 直接 DOM 操作**：禁止在组件框架内引入 jQuery 或绕过框架直接操作框架管理的 DOM。**验收**：依赖清单无 jQuery；组件中 `document.querySelector`/`document.getElementById` 调用点数为 0（通过 ref 访问的除外）。
- **4.8 不安全 DOM 写入**：禁止 `document.write`、用 `innerHTML` 拼接用户输入、`eval`（含 `new Function`）。**验收**：lint/SAST 对上述 API 命中数为 0，或仅出现在经评审的清理库/豁免中。
- **4.9 浏览器原生对话框作正式交互**：禁止用 `alert()`/`confirm()`/`prompt()` 作为正式交互；必须用 4.1 的原生 `<dialog>` 或组件库。**验收**：源码检索上述调用命中数为 0。
- **4.10 JS 重造原生控件**：禁止用 `div` + JS 从零重造弹窗、下拉、提示等原生能力；组件库若已基于原生 `<dialog>`/popover/`inert` 实现，允许直接使用该组件库；仅当原生能力不满足设计/可访问性要求且已写 ADR 时才允许自定义实现。**验收**：自定义弹窗/下拉组件清单可枚举且每个都有 ADR 或基于原生元素的实现说明。
- **4.11 无节流的 scroll/resize 监听**：禁止不加节流或不用观察器的裸 `scroll`/`resize` 监听（见 4.3）。**验收**：同 4.3。
- **4.12 整页图片 / Canvas**：禁止把整页渲染成图片或全屏 Canvas（文本不可选、不可搜索、不可被辅助技术读取）。**验收**：页面主体文本存在于 DOM 中，可被选择与屏幕阅读器读取。

## 5. 数据请求与安全

- **5.1 请求层统一封装**：执行者必须通过唯一的请求层发起网络请求，该层必须内置：超时（每个请求必须有默认超时值）；重试（仅对幂等 GET 生效，采用指数退避 + 随机抖动，禁止对 POST/PATCH 自动重试）；错误归一化（所有错误统一为含 `code`、`message`、`cause`、`traceId` 的结构）；取消（透传 `AbortSignal`）；鉴权头/凭证（`credentials` 统一配置）；请求追踪 ID（每个请求带 trace ID 并在响应头/日志中可关联）。**反例**：组件内直接 `fetch` 且无超时；**正例**：`apiClient.get('/orders', { signal })` 内部设置超时、按状态码决定重试、归一化错误。**验收**：单元测试覆盖超时触发、GET 失败重试次数上限、POST 不重试、取消返回 `AbortError`、错误结构含 `traceId`；源码中请求层之外的网络调用点数为 0。
- **5.2 认证令牌与密钥**：认证令牌必须存放于 `HttpOnly` + `Secure` + `SameSite` Cookie（同站用 `Lax`/`Strict`，跨站用 `None` + `Secure` 并配套 CSRF 防护）或平台安全存储（原生 Keychain/Keystore、Tauri/Electron 安全存储）；`localStorage`/`sessionStorage` 仅允许存放非敏感偏好（主题、语言、布局设置）；禁止把密钥、API Token、服务端凭据打进前端包。**反例**：`localStorage.setItem('token', jwt)`；把带写权限的第三方 API Secret 写入 `VITE_*`/`NEXT_PUBLIC_*` 环境变量；**正例**：会话由服务端 `Set-Cookie` 下发 `HttpOnly` Cookie，前端只保存 `theme`。**验收**：浏览器中 `document.cookie` 读不到会话令牌；前端产物扫描无密钥/令牌模式；`.env` 中所有 `VITE_*`/`NEXT_PUBLIC_*` 变量逐项确认为可公开值。
- **5.3 输出转义与内容安全**：界面输出必须默认转义；确需渲染富文本/HTML 时，必须使用有维护的可信清洗库（如 DOMPurify 类库）并配置允许标签/属性白名单；CSP 必须通过响应头收紧到必要来源，禁止 `*` 与脚本级 `unsafe-inline`/`unsafe-eval`（确需内联脚本时用 nonce/hash）；CORS 必须由服务端配置白名单，前端禁止依赖宽松跨域配置；第三方脚本（统计、客服、广告）必须按需异步加载：非首屏必需且非当前交互必需的脚本必须 `async`/`defer` 或延迟到用户交互/空闲时加载。**验收**：存在 CSP 响应头且无 `*`、无脚本 `unsafe-inline`/`unsafe-eval`；清洗库用 XSS 载荷（`<img onerror>`、`<script>`、`javascript:` 链接）单测通过；首屏阻塞的第三方脚本数为 0。
- **5.4 上传校验**：文件上传前客户端必须校验类型（MIME 与扩展名）与大小并提示用户；服务端必须独立复核类型、大小与内容，禁止信任客户端校验结果。**验收**：超限/非法类型文件在客户端被拒绝且有可见错误；用例绕过客户端直接提交非法文件时服务端返回 4xx。
- **5.5 错误边界与上报**：执行者必须用错误边界（Error Boundary 或框架等价机制）覆盖每个路由与关键组件（数据展示区、表单、弹层），错误边界必须展示可恢复 UI（重试/返回）；错误上报必须脱敏，禁止携带个人敏感信息、令牌、Cookie 与完整请求体。**验收**：子组件抛错时路由级与组件级 fallback 均渲染且不白屏；上报载荷经测试确认不含 `Authorization`、Cookie、邮箱、手机号等字段。
- **5.6 接口契约边界**：API 契约、认证授权模型与数据层设计只在 [backend/standards.md](../backend/standards.md) 定义，前端必须按契约消费，禁止在前端自行拼装未在契约中声明的接口。**验收**：前端请求路径与类型与契约文件对照一致。

## 6. 性能（强制预算）

- **6.1 Web Vitals 预算进 CI**：执行者必须按 Web Vitals 设定并执行预算：LCP（Largest Contentful Paint，最大内容绘制）≤ 2.5s、INP（Interaction to Next Paint，交互到下一次绘制；2024-03-12 起替代 FID 成为核心指标）≤ 200ms、CLS（Cumulative Layout Shift，累积布局偏移）≤ 0.1，均按第 75 百分位判定；预算必须写入 CI（Lighthouse CI 或真实用户监控 RUM）并在回归时阻断合并。实验室环境无法直接测 INP 时，以 TBT（Total Blocking Time，总阻塞时间）作为 INP 的实验室代理指标，并同时接入 RUM 采集真实 INP。**验收**：CI 配置中存在三项预算阈值，超阈值时流水线失败并阻断合并；Lighthouse 或 RUM 报告输出三项指标的实际值与预算对比。
- **6.2 媒体与构建层交付**：图片与媒体交付按 [ui-design.md](../design/ui-design.md) 3.10 执行；构建层还必须：字体使用 `font-display: swap`；优先可变字体；非关键脚本必须 `defer`/`async` 或按需加载；资源预加载（`preload`/`prefetch`）只用于高概率资源（首屏或当前路由 80% 以上访问会立即请求的资源）。**验收**：构建产物 `@font-face` 均含 `font-display: swap`；首屏同步脚本仅含主入口；`preload` 清单逐项可对应首屏高概率资源。
- **6.3 代码级优化**：执行者必须做到：路由与重组件按需加载；产物为 Tree-shaking 友好的 ESM；通过依赖分析移除未使用或可被原生能力替代的大依赖；长列表（超过 100 条或高度超过视口 5 倍）必须虚拟化；高频输入驱动的更新必须用 `startTransition`/`useDeferredValue`（或框架等价能力）保持交互流畅。**验收**：打包分析报告中无首屏整包引入的图标/图表/日期库；长列表滚动时 DOM 节点数保持有界；输入时 INP 预算内。
- **6.4 缓存与传输**：带内容哈希的静态资源必须长期缓存并返回 `Cache-Control: public, max-age=31536000, immutable`；HTML 禁止长期缓存（必须 `no-cache` 或 `max-age=0, must-revalidate`，或短时长 + 重新验证）；必须使用 HTTP/2 或 HTTP/3；必须启用 Brotli 压缩。**验收**：对线上或预发响应头抽检，哈希资源与 HTML 头符合上述规则，传输协议为 h2/h3，`content-encoding` 为 `br`（客户端支持时）。
- **6.5 性能禁忌**：禁止没有基准数据（改动前后同一场景测量对比）的微优化；禁止首屏加载整包图标库或图表库（必须按需引入或只引入用到的图标/图表类型）；禁止在主线程同步执行阻塞计算（见 4.5）。**验收**：性能相关 PR 附改动前后基准数据；首屏 JS 中无整包图标/图表库；主线程无 >50ms 的此类长任务。

## 7. 构建、质量与测试（强制）

- **7.1 包管理器与锁文件**：项目必须声明包管理器与版本（`packageManager` 字段或等价文件）并提交锁文件；CI 必须使用冻结锁文件的安装命令（npm `npm ci`、pnpm `pnpm install --frozen-lockfile`、Yarn `yarn install --immutable`、Bun `bun install --frozen-lockfile` 等等价方式）。**验收**：锁文件已提交；CI 安装步骤使用冻结命令且锁文件与清单不一致时失败。
- **7.2 格式化、lint 与类型检查**：仓库必须使用一套仓库级格式化与 lint 配置（Biome 或 ESLint flat config + Prettier 等）；ESLint 10 已移除 `.eslintrc*` 支持，新建配置必须是 flat config（`eslint.config.*`），存量 legacy 配置必须迁移；类型检查必须开启严格模式（TypeScript `strict: true`）并进 CI；禁止无理由的 `any`、`@ts-ignore`、关闭 lint 规则（确需例外按 [100k-quality-spec.md](../quality/100k-quality-spec.md) 第 12 节登记）。**验收**：仓库存在唯一格式化/lint 配置且退出码为 0；类型检查严格模式通过；`any`/`@ts-ignore`/`eslint-disable` 命中逐条有理由或豁免编号。
- **7.3 测试分层**：测试必须包含：单元测试测行为（Testing Library 类工具，断言用户可见行为而非内部实现）；组件测试；E2E（Playwright 类浏览器自动化工具）覆盖关键用户旅程；可访问性自动断言（axe 类工具，如 `@axe-core/playwright`）；覆盖率门槛按 [100k-quality-spec.md](../quality/100k-quality-spec.md) 第 4 节执行。**验收**：CI 中存在单元/组件、E2E、可访问性断言步骤；E2E 覆盖 README 列出的关键旅程；覆盖率报告达到对应阈值。
- **7.4 模块边界强制**：模块边界必须由 lint 规则或依赖检查工具（`eslint-plugin-boundaries`、`dependency-cruiser` 等）在 CI 强制（规则见 1.4）。**验收**：边界检查为 CI 必需步骤，违规时退出码非 0。
- **7.5 构建与工具版本基线**：构建工具优先使用 Vite（当前基线 8.x，Rolldown 内核）或元框架内置构建器（Next.js 16 默认 Turbopack）；工具版本以项目锁文件为准（2026-12 核实基线：Biome 2.6、ESLint 10.17 flat config、Prettier 3.10、Vitest 5.1、`@vitest/coverage-v8` 5.1、Playwright 1.66、axe-core 4.14、Vite 8.4、Next.js 16.5、dependency-cruiser 18.9、eslint-plugin-boundaries 7.4）。**验收**：锁文件版本与声明一致；CI 使用同一 Node/包管理器/工具版本。
- **7.6 构建禁忌**：禁止 Create React App、`react-scripts`、Webpack 4 时代手配（从零手写 loader/plugin 链；框架或 Vite 内置能力可覆盖的禁止手配）；禁止 `tslint`、`node-sass`；新建项目禁止默认 Jest（单元/组件测试用 Vitest 等现代 runner）；禁止 Enzyme；禁止 `latest` 或浮动版本依赖；禁止全局安装 CLI 而不在项目声明版本（用 `npx`/`pnpm dlx` + 锁文件或 devDependency）；生产 sourcemap 禁止对外公开（不部署到公网，未公开时仅上传给错误监控平台）。**验收**：依赖清单无上述包名与 `latest`；`package.json` 的 `devDependencies` 声明所有构建/测试 CLI；生产站点请求 `*.map` 均返回 404。

## 8. 交付前自查

逐项勾选，任一未勾选即禁止交付；括号内为验证方式。

- [ ] 首屏关键路径与 Web Vitals 预算达标（CI 预算阈值 + 构建产物分析报告）。
- [ ] 无 2019 旧框架/旧写法；模块边界检查通过（源码检索 + 边界工具 CI 退出码 0）。
- [ ] 错误边界、加载、空、错误状态齐全；请求有超时与取消（错误边界用例、状态走查、请求层单测）。
- [ ] CSP 收紧；认证令牌不进 `localStorage`；无 `innerHTML` 拼输入（CSP 响应头检查、产物扫描、lint/SAST 结果）。
- [ ] 键盘可达、对比度、`prefers-reduced-motion`、明暗主题、RTL 按 [ui-design.md](../design/ui-design.md) 第 7、11 节验证（ui-design 第 11 节自查逐项勾选）。
- [ ] 单元/组件/E2E/无障碍测试通过；覆盖率达标（CI 测试与覆盖率报告，阈值见 [100k-quality-spec.md](../quality/100k-quality-spec.md) 第 4 节）。

## 9. 外部依据（核实日期 2026-12-28）

以下资料用于核实本文件引用的事实前提，不替代本文件规则；版本以项目锁文件为准。

- React 19 发布说明（2024-12-05，https://react.dev/blog/2024/12/05/react-19）：函数组件 `ref` 直接作为 prop、不再需要 `forwardRef`；Actions、`useActionState`、`useOptimistic`、`useFormStatus`、`use`、Server Components。React 19 升级指南（https://react.dev/blog/2024/04/25/react-19-upgrade-guide）：函数组件的 `propTypes` 与 `defaultProps` 已移除；Create React App 弃用公告（2025-02-14，https://react.dev/blog/2025/02/14/sunsetting-create-react-app）。
- MDN View Transition API / `Document.startViewTransition`：Baseline 2025 新增可用；MDN Popover API：Baseline 2025 新增可用；MDN `<dialog>` 与 `inert` 全局属性：Baseline 广泛可用；MDN `field-sizing`：Baseline 2026 新增可用；MDN `animation-timeline`（滚动驱动动画）：Baseline 2026 新增可用；MDN `content-visibility`：Baseline 2024 新增可用；MDN `text-wrap`、`light-dark()`、`subgrid`、`@container`：Baseline 广泛可用（https://developer.mozilla.org/）。
- web.dev Web Vitals（https://web.dev/articles/vitals）：核心指标为 LCP、INP、CLS，良好阈值为 ≤ 2.5 秒、≤ 200 毫秒、≤ 0.1（第 75 百分位）；INP 于 2024-03-12 正式替代 FID（https://web.dev/blog/inp-cwv-march-12）；TBT 是 INP 的实验室代理指标。
- Next.js 16 发布说明（https://nextjs.org/blog/next-16）：Turbopack 稳定、React 19.2、Cache Components、`proxy.ts` 取代 `middleware.ts`。
- Vue 3.5 发布说明（2024-09-01，https://blog.vuejs.org/posts/vue-3-5）：`useTemplateRef()`、`useId()` 等；Svelte 5 发布说明（https://svelte.dev/blog/svelte-5-is-alive）：runes 机制；Tailwind CSS v4 发布说明（https://tailwindcss.com/blog/tailwindcss-v4）：CSS-first 配置、`@import "tailwindcss"` 与 `@theme`；Vite 8 发布说明（https://vite.dev/blog/announcing-vite8）：以 Rolldown 作为统一打包器。
- ESLint v10.0.0（2026-02-06 发布，https://github.com/eslint/eslint/releases/tag/v10.0.0）：移除 eslintrc 支持（flat config 为唯一配置方式）；npm 最新为 10.17.0。
- npm registry 版本核实（2026-12-28）：React 19.3.1、Next.js 16.5.3、Vue 3.5.48、Svelte 5.63.0、Angular 22.3.4、Nuxt 4.7.1、Astro 7.5.3、React Router 8.5.5（7.x 维护线最新 7.18.8）、Tailwind CSS 4.3.5、Vite 8.4.6、Vitest 5.1.2、`@playwright/test` 1.66.1、axe-core 4.14.1、`@biomejs/biome` 2.6.12、Prettier 3.10.3、dependency-cruiser 18.9.1、eslint-plugin-boundaries 7.4.5、`@tauri-apps/api` 2.13.0、react-native 0.89.1、expo 58.1.5。

## 本文件不定义

以下主题不在本文件范围内，执行者必须按对应文件的唯一来源执行，禁止在本文件内重复定义：

- 设计原则、设计令牌、色彩排版、布局手法、响应式断点、动效规范、可访问性底线（WCAG 2.2 AA）与内容设计：见 [design/ui-design.md](../design/ui-design.md)（本文件仅引用其第 3、7、11 节）。
- 设计系统选型、企业级组件 API/状态矩阵/密度规范、令牌跨工具同源与 DTCG 文件格式：见 [bigtech/frontend-design-standards.md](../bigtech/frontend-design-standards.md)；通用编码风格、命名、提交与评审礼仪：见 [bigtech/coding-standards.md](../bigtech/coding-standards.md)。
- 10 万行规模的数值阈值（文件/函数/复杂度/嵌套/导入数）、架构边界工具与规则口径、覆盖率门槛、豁免流程与 Definition of Done：见 [quality/100k-quality-spec.md](../quality/100k-quality-spec.md)。
- CI 流水线阶段与门禁实现、IaC、发布与回滚、可观测性与供应链安全：见 [deployment/standards.md](../deployment/standards.md)。
- API 契约、认证授权模型与后端数据层设计：见 [backend/standards.md](../backend/standards.md)；主机、容器、网络与边缘（HTTP/2、HTTP/3、Brotli、CSP/CORS 响应头配置）：见 [server/standards.md](../server/standards.md)；项目审计流程：见 [audit/project-audit.md](../audit/project-audit.md)；术语歧义判定：见 [glossary.md](../glossary.md)。
