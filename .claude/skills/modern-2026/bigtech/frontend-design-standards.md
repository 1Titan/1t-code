# 大厂前端设计规范与设计系统（2026）

定位：**设计系统选型 + 企业级组件规范 + 落地流程**。基础设计原则、令牌分类、色彩/排版/布局/动效底线、WCAG 2.2 可访问性与内容设计以 [ui-design.md](../design/ui-design.md) 为唯一来源，本文件不重复定义，只规定各设计系统的差异、令牌同源与组件层企业规则。

标记约定：**必须 / 强制 / 禁止** = 硬约束，违反即未完成；**应当 / 优先** = 默认遵守，偏离需在交付说明写明理由（与 [SKILL.md](../SKILL.md) 第 1 节一致）。每条规则后的「验收：」是判定是否完成的依据，必须可复现（脚本、CI 检查、评审记录或可打开的产物）。

## 术语与约定

首次出现的概念以本表为准；已由 [ui-design.md](../design/ui-design.md) 定义的术语（令牌分类、断点、触控目标、WCAG 2.2 等）只引用其节号，不在此重复。

| 术语 | 简短定义 | 易误用处（反例） |
| --- | --- | --- |
| 设计系统（design system） | 一套可复用的设计规范、令牌、组件库与文档的整体，上述表格中的每一行都是完整设计系统 | 只拿来一套配色或几个按钮样式，不叫采用设计系统 |
| 设计令牌（design token） | 用有语义的名字保存一个设计决策（颜色、间距、圆角等）的最小数据单元 | `#3b82f6` 硬编码不是令牌 |
| DTCG | W3C Design Tokens Community Group 发布的 Design Tokens Format Module（当前版本 2025.10），规定令牌 JSON 的 `$type`、`$value`、别名引用 `{a.b}` 等结构 | 自造的 `{"color": {"blue": "#fff"}}` 不是 DTCG 格式 |
| primitive 令牌 | 原始值层，如 `color.primitive.brand.600`；只允许 semantic 层引用 | 组件里写 `var(--color-primitive-brand-600)` |
| semantic 令牌 | 语义角色层，如 `color.semantic.bg.surface`、`color.semantic.text.muted`；主题覆盖只能发生在这一层 | 主题里改 primitive 色阶值 |
| component 令牌 | 组件专用层，如 `component.button.primary.background`，只引用 semantic、基础标尺或其他 component 令牌 | component 层直接写 OKLCH 原始数值 |
| 主题（theme）与主题覆盖 | 一套语义令牌的取值集合（亮/暗/高对比）；覆盖 = 只替换 semantic 层的映射目标，不改结构 | 暗色主题复制一套 primitive |
| 语义属性（semantic prop） | 表达设计意图而非样式细节的组件属性，如 `variant`、`size`、`tone`、`loading`、`invalid` | `backgroundColor="#f00"`、`padding={16}` |
| 状态矩阵 | 组件在 default、hover、focus-visible、active、selected、disabled、loading、error、readonly、empty 十个交互状态下、乘以亮/暗/高对比三主题的完整对照表 | 只做 default 与 hover，其余交给浏览器默认 |
| 密度（density） | 同一组件在单位面积内承载信息量的两档预设：紧凑（compact，行高/间距更小）与舒适（comfortable，默认） | 把密度等同于“字号变小”或直接缩小控件到不可点 |
| 窗口尺寸类（window size class） | 按可用窗口宽度划分的响应档位：compact / medium / expanded，用于决定导航形态与栅格列数，不是设备型号 | 用“手机/平板/电脑”或 UA 判档 |
| 受控 / 非受控 | 受控 = 组件状态由外部 `value`/`onChange` 驱动；非受控 = 组件内部自持状态、初值由 `defaultValue` 提供 | 同时要求传入 `value` 与 `defaultValue` 才能工作 |
| ADR | Architecture Decision Record，架构决策记录，保存在项目约定目录（通常是 `docs/adr/` 或 `docs/decisions/`）的单文件决策记录 | 只在聊天里说“我们选了 XX” |
| Storybook 类工具 | 组件文档与示例的隔离渲染环境（Storybook 或等价工具） | 用一整页业务页面充当组件文档 |
| 视觉回归 | 对同一组件/页面截图并与基线图对比的自动测试（如截图对比类工具） | 只跑功能单测就认为视觉无回归 |
| 高对比主题 | 操作系统强制高对比模式（CSS `forced-colors`）下的组件外观 | 把“暗色主题”当作“高对比主题” |
| 表达性（Expressive） | Material 3 Expressive 的设计取向：以形状、色彩、动效和字体层级建立情感连接，2025-05 发布 | 把“表达性”理解为任意加动画或加大圆角 |
| 渐进增强（progressive enhancement） | 先用语义 HTML/CSS 保证基础可用，再用 JS 增强交互 | 无 JS 时页面完全空白 |

## 30 秒红线

- **红线 1：单一基线**。只选一套设计系统作基线；禁止混搭多套组件外观，禁止引入旧版体系（Material 2、Ant Design 4 及更早、Bootstrap 3/4 视觉）；选型结论必须写入 ADR。验收：依赖清单只有一套设计系统组件包；ADR 中“基线系统 + 版本”唯一且与锁文件一致。
- **红线 2：令牌三层**。令牌必须遵循 W3C DTCG 三层 `primitive → semantic → component`；主题只覆盖 semantic 层；组件只消费 semantic/component 令牌，禁止直接引用 primitive 值。验收：DTCG 校验脚本通过；组件源码扫描无 primitive 路径引用；主题文件只含 semantic 覆盖键。
- **红线 3：设计代码同源**。设计与代码令牌必须同源、自动导入导出；禁止设计与代码各维护一份色值。验收：CI 比对设计工具导出与仓库令牌，差异即失败。
- **红线 4：组件 API**。组件 API 必须语义化（`variant`/`size`/`tone`/`loading`/`disabled`/`invalid`/`readonly`），禁止布尔开关堆叠，禁止暴露样式细节。验收：组件 props 类型不含颜色值、像素值或样式对象；互斥外观用枚举属性表达。
- **红线 5：状态与主题**。组件状态矩阵必须在亮/暗/高对比三主题下齐全；禁止改组件库源码、全局 CSS 覆盖组件、复制组件后自行演化。验收：状态矩阵文档（组件 × 10 状态 × 3 主题）无空格；CI diff 不含组件库源码补丁与组件类名覆盖规则。
- **红线 6：引用不重复**。基础设计原则、布局、状态与 WCAG 2.2 以 [ui-design.md](../design/ui-design.md) 第 1、3、4、7 节为准，本文件不另立标准。验收：本文件不出现与 ui-design 冲突的对比度、断点、触控目标数值。

## 1. 主流设计系统对照与选型

选型方法：先按目标平台、技术栈、生态约束筛出所有满足条件的行，再在满足者中按团队熟悉度与组件覆盖度择一；**不存在“都满足就都引入”**，一行都不满足时按 [SKILL.md](../SKILL.md) 第 1 节“无法核实的事实”处理，不得自造体系或退回 2019 旧栈。

| 设计系统 | 归属 | 特点 | 什么时候选它（可判定条件） |
| --- | --- | --- | --- |
| Material 3 Expressive | Google | Material Design 3 的表达性版本（2025-05 发布）；动态色彩（Material You）、令牌化主题、表达性形状/字体/动效、自适应布局；官方站点 m3.material.io | 目标平台含 Android 或 Flutter，或使用 Material Web 组件；需要系统级动态取色；面向大众消费端且要求 Android 端与其他端一致 |
| Apple HIG | Apple | Apple 平台官方人机界面指南；依托 SF 字体、SF Symbols 与系统控件；强调清晰、克制、平台一致 | 目标平台为 iOS/iPadOS/macOS/watchOS/tvOS/visionOS 之一，且能以 UIKit/SwiftUI 等官方框架实现；需要满足 App Store 审核与平台一致体验 |
| Fluent 2 | Microsoft | 微软当前设计系统（Fluent 2），含 global/alias 令牌、主题、跨平台设计-开发协作规范；官方站点 fluent2.microsoft.design | 目标平台含 Windows 桌面，或产品运行在 Microsoft Teams / Microsoft 365 生态；Web 端以 Fluent UI React（`@fluentui/react-components`）实现 |
| IBM Carbon | IBM | 开源企业级设计系统；2x Grid（以 2 为基本单位的栅格）、8px 间距刻度与间距令牌、密度支持、`@carbon/react` 组件库 | 数据密集型企业后台/控制台；表格、表单、筛选为主；需要严格 8px 间距刻度与高信息密度 |
| Shopify Polaris | Shopify | Shopify 官方设计系统，覆盖 Admin、Checkout、App Home、Customer accounts、POS 等界面，含令牌包 `@shopify/polaris-tokens` 与组件 | 业务运行在 Shopify 平台：构建 Shopify 应用、主题、后台扩展、结账或 POS 体验；非 Shopify 生态不选 |
| Atlassian Design System | Atlassian | 令牌（`@atlaskit/tokens`）+ 组件（AtlassiKit）+ 内容风格三部分；官方站点 atlassian.design | 构建 Atlassian 生态应用（Jira/Confluence 扩展、Forge/Connect 应用）；或协作/项目管理产品需要沿用其设计语言 |
| Ant Design 6 | 蚂蚁集团 | 企业级 React 组件库与设计体系；Design Token 分 Seed / Map / Alias / Component 四类；v6 以 CSS Variables 支持运行时主题（当前 6.x） | React 团队做中文企业级中后台；表单、表格、弹层密集；需要中文文档与成熟生态 |
| Arco Design | 字节跳动 | 企业级设计体系与组件库，提供 React 与 Vue 实现；Design Token 以 JSON 作为设计决策唯一来源 | 团队用 React 或 Vue 做中后台；需要同一设计体系同时覆盖 React 与 Vue |
| Semi Design | 字节跳动（抖音前端与 UED 团队维护） | 易定制的现代设计系统；令牌主题定制；国际化支持 | React 中后台且需要深度品牌主题定制；多语言/国际化是硬需求 |
| TDesign | 腾讯 | 开源企业级设计体系；跨框架、多端组件（Vue、React、小程序等）；配套设计令牌 | 需要 Web + 小程序 + 移动端统一组件；腾讯生态；Vue 技术栈为主 |
| Salesforce Lightning Design System 2 | Salesforce | Salesforce 平台设计系统（SLDS 2），含主题、网格、可访问性、本地化规范与 React 组件 | 构建 Salesforce 平台应用（LWC/Aura/Experience Cloud）；界面需与 Salesforce 原生界面一致 |
| Adobe Spectrum | Adobe | Adobe 产品设计系统（当前为 Spectrum 2），含设计令牌、组件与 React Spectrum / React Aria 可访问性原语 | 创意/专业工具；需要富交互复杂控件（Picker、ComboBox、Table 等）；对键盘与读屏可访问性要求高且以 React 实现 |
| GitHub Primer | GitHub | GitHub 设计系统；含 Primitives 令牌层、Primer React 组件与主题（含深浅色） | 开发者工具、Git 协作、代码托管类产品；React 团队；需要与代码/Issue/PR 界面一致的视觉 |
| Uber Base Web | Uber | Base 设计系统的 React 实现（npm 包名 `baseui`）；组件可主题化、支持高对比 | 数据密集 React 界面且需要主题化；选用前必须评估维护风险：官方 README 声明开源维护投入有限（仍镜像内部开发） |
| USWDS / GOV.UK Design System | 美国政府 / 英国政府 | 面向公共服务的政府设计系统：USWDS（designsystem.digital.gov）强调可访问、移动友好；GOV.UK Design System（design-system.service.gov.uk）提供 styles、components、patterns，强调内容优先与渐进增强 | 面向公众的政府或公共服务站点，受政府无障碍与内容规范约束；非政府项目可借鉴其模式，但不得与商业设计系统混搭外观 |

核实依据（2026-12，均来自各系统官方站点或官方 npm 包）：Material 3 Expressive 页面标注发布日期 2025-05-13；Carbon 2x Grid 与 8px 间距见 carbon design system；Polaris 引用范围（App Home、Admin、Checkout、Customer accounts、POS）见 polaris.shopify.com；Fluent 2 令牌页见 fluent2.microsoft.design/design-tokens；DTCG 版本见 designtokens.org/tr/2025.10/format/；Ant Design 当前发布版本 6.x（`antd` 6.7.5）；Base Web 维护声明见其 GitHub README。版本号以锁文件与官方文档为准。

**选型规则（强制）**

- **R1.1 新项目基线**：新项目启动时，负责人必须从对照表中选出且仅选出一套成熟体系（或其官方组件库）作基线；品牌定制只允许覆盖 semantic/component 令牌，禁止直接改组件视觉。验收：ADR 的“基线系统”字段唯一；源码中除令牌覆盖文件外无组件视觉改写。
- **R1.2 存量项目收敛**：已有项目若存在两套及以上视觉体系，项目负责人必须先把令牌与基础组件统一，再逐页替换；禁止新旧两套视觉体系长期并存。验收：迁移清单列出旧组件及替换顺序；CI/评审禁止新增旧体系组件导入；旧组件调用数逐迭代下降。
- **R1.3 禁止混搭与旧版**：任何项目禁止在同一交付中混搭两套设计系统组件外观（反例：Ant Design 的 Table 配 Material 3 的 FAB 与 Apple 风格的开关）；禁止为新页面引入旧版体系（Material 2、Ant Design 4 及更早、Bootstrap 3/4 视觉）。验收：依赖清单仅一个设计系统组件包；依赖与源码中无禁用旧版。
- **R1.4 选型 ADR**：做出选型决定的人必须把结论写入 ADR，内容必须包含：选了什么（系统名 + 版本）、为什么（对应上表哪条可判定条件）、替代方案及否决理由、定制范围。验收：ADR 四项齐全；系统版本与锁文件一致；评审记录可查。

## 2. 令牌与设计代码同源（强制）

- **R2.1 令牌格式**：交付跨工具令牌文件的团队必须使用 W3C DTCG 格式（Design Tokens Format Module 2025.10）；结构必须为三层 `primitive → semantic → component`；主题只覆盖 semantic 层；颜色值必须用 OKLCH（DTCG color 对象 `colorSpace: "oklch"`）。正例：`"$value": { "colorSpace": "oklch", "components": [0.52, 0.18, 255] }`；反例：`"$value": "#3b82f6"`，或 component 层直接写 OKLCH 数值 / 引用 primitive 路径。验收：DTCG 结构校验通过；`component.*` 的 `$value` 全部是 `{...}` 别名且只指向 semantic、基础标尺或 component；暗色/高对比主题文件只出现 `color.semantic.*` 覆盖键。示例见 [tokens.dtcg.json](templates/tokens.dtcg.json)。
- **R2.2 设计工具同源**：使用设计工具变量（如 Figma Variables）的团队必须让设计变量与代码令牌同源，导入导出必须自动化；禁止设计与代码各维护一份色值。验收：CI 或脚本比对设计导出文件与仓库令牌，差异即失败；仓库内无手工修改的导出文件。
- **R2.3 命名语义化**：令牌维护者必须按语义命名（正例：`color.bg.surface`、`space.4`、`radius.md`、`motion.duration.fast`）；禁止按颜色或像素命名（反例：`blue500`、`padding16`、`mt-12px`、`gray-border`）。验收：令牌清单扫描无色相词（red/blue/green 等）与像素后缀名；新增令牌需通过命名评审。
- **R2.4 组件消费层级**：设计系统组件作者必须让组件只消费本系统的 semantic/component 令牌，禁止直接引用 primitive 值。验收：样式 lint 规则或评审记录确认组件样式中无 primitive 引用。
- **R2.5 令牌分类清单**：颜色/间距/圆角/字体/阴影/层级/动效/断点的分类与命名清单以 [ui-design.md](../design/ui-design.md) 第 2 节为准，本文件不重复定义。验收：本文件不新增与第 2 节冲突的令牌名。

## 3. 企业级组件规范（强制）

基础状态、语义元素、ARIA 与触控目标按 [ui-design.md](../design/ui-design.md) 第 4 节执行；本节只规定企业级 API、密度与组合规则。

- **R3.1 组件 API**：组件作者必须暴露语义属性（`variant`、`size`、`tone`、`loading`、`disabled`、`invalid`、`readonly`）；禁止暴露样式细节（`backgroundColor`、`padding`、`fontSize` 等）；禁止布尔开关堆叠（反例：`isPrimary` + `isDanger` + `isSmall` + `isLoading`；正例：`variant="primary|danger"`、`size="sm|md|lg"`、`loading`）。验收：组件 props 类型中无颜色值、像素值或样式对象；互斥外观使用枚举属性；use 文档中每个属性有语义说明。
- **R3.2 状态矩阵**：组件作者必须覆盖 default、hover、focus-visible、active、selected、disabled、loading、error、readonly、empty 十态；每个状态在亮/暗/高对比主题下都必须有令牌。反例：仅 default 有令牌，disabled 沿用浏览器默认灰。验收：Storybook 类文档中每个状态 × 3 主题均有可渲染示例；令牌表中无缺失项；高对比模式走 `forced-colors`。
- **R3.3 尺寸与密度**：控件高度必须统一为成套刻度（如 32/40/48），图标尺寸统一（16/20/24），圆角与间距必须成套；后台/数据密集界面必须支持紧凑/舒适两档密度，且两档由同一组件的 `size`/`density` 属性切换。验收：组件样式无离群尺寸（如 28px、36px 控件高度）；密度切换后行高与内边距来自同一套令牌，不作字号缩放或缩小触控目标。
- **R3.4 组合优先**：业务组件作者必须由原子组件（Button、Input、Select、Dialog、Popover、Tooltip、Toast、Tabs、Table、Menu）组合出业务组件；禁止复制修改基础组件源码。验收：业务目录无复制自组件库的组件源码；相关导入全部来自组件库包。
- **R3.5 扩展能力**：组件作者必须支持受控/非受控、`className`/样式扩展、ref 转发、插槽/children 组合；禁止以破坏组件内部状态的样式覆盖实现扩展。验收：单测覆盖受控与非受控用法；ref 指向约定的 DOM 或组件实例；扩展只通过 `className`、令牌变量或插槽。
- **R3.6 数据表格**：表格组件必须语义化（`<table>`/`<th scope>`/`<caption>` 或等价 ARIA grid），并具备固定表头、列排序、筛选、空态、批量操作、紧凑密度、键盘可达。验收：可访问性扫描通过；键盘可到达排序、筛选与行操作；空态与紧凑密度有示例和测试。
- **R3.7 反馈组件**：Dialog 必须使用原生 `<dialog>` 或具备焦点约束的等价实现；Toast 必须自动消失且可暂停，禁止承载需要用户决策的信息；确认对话框按钮必须写明动词（如“删除 3 项”）。验收：模态内 Tab 不逃逸、Esc 可关闭；Toast 有暂停交互且不出现“确定/取消”决策按钮；确认按钮文案为动词。
- **R3.8 图标**：图标必须统一一套（Material Symbols、SF Symbols、Fluent Icons、Carbon Icons、Ant Design Icons 等），尺寸与线宽一致，禁止混搭。验收：依赖与源码中只有一套图标来源；图标尺寸只取 16/20/24；无图标字体整包引入。
- **R3.9 禁止项**：任何项目禁止改组件库源码、在业务里用全局 CSS 覆盖组件、复制组件后自行演化、业务组件绕开设计系统另起一套视觉。验收：CI 差异中无组件库源码补丁文件；全局样式中无组件类名覆盖规则；无脱离组件库的自定义组件样式表。

## 4. 自适应与密度的实现约定

- **R4.1 窗口尺寸类**：窗口呈现层必须按 compact / medium / expanded 三档尺寸类分档，由档位决定导航形态（底部栏 / 导航栏 / 导航轨）与栅格列数；断点与触控目标按 [ui-design.md](../design/ui-design.md) 第 3、4 节执行，禁止按设备型号或 UA 判档。验收：三档各有渲染截图与所用导航形态记录；断点值来自断点令牌。
- **R4.2 页面骨架与间距**：页面骨架必须用 12 列栅格或流式 Grid，组件内部用 Flex/容器查询；间距只能引用 `space.*` 令牌（反例：`padding: 13px`、`margin-top: 2rem`）。验收：样式扫描无字面量像素/rem 间距（`0` 与 1px 边框除外）；间距值均为令牌引用。
- **R4.3 列表与异步态完整**：列出数据的界面必须成对交付分页、虚拟滚动、骨架屏、空状态、错误状态，缺一不得交付。验收：加载/空/错误/部分失败/超长列表五个数据态均有对应 UI 与示例或测试。

## 5. 采用与交付流程（强制）

- **R5.1 新项目流程**：新项目必须按顺序执行：确定设计系统 → 生成 DTCG 令牌 → 接入组件库 → 建立组件文档/示例（Storybook 类工具）→ 设计评审。验收：五步各有可查产物：ADR、令牌文件、组件库依赖、文档站点地址、评审记录。
- **R5.2 评审覆盖**：设计评审必须覆盖：令牌使用、组件状态、亮/暗/高对比主题、移动端与桌面端、空/错误/加载态、可访问性、文案。验收：评审清单七项逐项有结论与负责人；未通过项有阻断或整改期限。
- **R5.3 交付稿规范**：设计交付稿必须使用组件实例与变量；禁止自由散点颜色/间距；设计组件与代码组件必须一一对应。验收：设计文件无游离色值图层；组件清单与文档站点组件名一一映射，无“设计有代码无”或相反项。
- **R5.4 发布门禁**：每次发布必须运行视觉回归（截图对比类工具）与可访问性自动扫描。验收：CI 中两项均为必需检查，失败阻断合并；基线图更新需评审。

## 6. 交付前自查（强制）

- [ ] 只采用一套设计系统作为基线，选型已写 ADR。验收：ADR 四项齐全且版本与锁文件一致。
- [ ] 令牌 DTCG 三层齐全，设计与代码同源，主题覆盖完整。验收：DTCG 校验通过；同源比对 CI 通过；亮/暗/高对比三主题均有 semantic 覆盖。
- [ ] 使用到的组件状态齐全、尺寸密度统一、无样式覆盖黑科技。验收：状态矩阵无空格；无离群尺寸；无组件库源码补丁与全局类名覆盖。
- [ ] 自适应分档、触控目标、安全区按 design 规范执行。验收：compact/medium/expanded 三档各有示例；触控目标与安全区按 [ui-design.md](../design/ui-design.md) 第 3、4 节验证通过。
- [ ] 可访问性与文案按 [ui-design.md](../design/ui-design.md) 第 7、9 节通过（自动扫描 + 键盘走查 + 200% 缩放）。
- [ ] 视觉回归与 a11y 扫描进 CI。验收：CI 必需检查项可见两者，且失败会阻断合并。

## 本文件不定义

- 不定义设计原则、视觉方向、色彩/排版/布局底线：见 [ui-design.md](../design/ui-design.md) 第 1、3 节。
- 不定义令牌分类与命名清单（颜色/间距/圆角/字体/阴影/层级/动效/断点）：见 [ui-design.md](../design/ui-design.md) 第 2 节。
- 不定义组件的 ARIA、基础状态、触控目标与 WCAG 2.2 可访问性标准：见 [ui-design.md](../design/ui-design.md) 第 4、7 节。
- 不定义表单、动效、国际化与内容/UX 写作规则：见 [ui-design.md](../design/ui-design.md) 第 5、6、8、9 节。
- 不定义前端框架、样式方案、构建与性能实现选型：见 [standards.md](../frontend/standards.md)。
- 不定义 10 万行规模质量阈值与 CI 门禁清单：见 [100k-quality-spec.md](../quality/100k-quality-spec.md) 与 [deployment/standards.md](../deployment/standards.md)。
