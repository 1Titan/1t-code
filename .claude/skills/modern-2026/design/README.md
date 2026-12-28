# design —— 界面设计（原则、令牌、布局、可访问性）

**定位**：所有界面设计的唯一定义来源（视觉方向、设计令牌、布局响应式、组件规范、表单反馈、动效、WCAG 2.2、i18n/RTL、UX 写作、数据可视化）。

## 何时读取（触发条件）

- 任务涉及页面、组件、设计系统/组件库、设计令牌、样式与布局、主题（亮/暗/高对比）、表单与反馈、动效、i18n/RTL、UX 文案、图表/数据可视化中的任一项 → 必须读本文件与 [ui-design.md](ui-design.md)。
- 任务要求做可访问性验证或界面交付前自查 → 按 [ui-design.md](ui-design.md) 第 7、11 节逐项执行。
- 任务涉及设计系统选型、DTCG 令牌同源或企业级组件 API → 读完本模块后追加读取 [frontend-design-standards.md](../bigtech/frontend-design-standards.md)。
- 任务只涉及 API 契约或服务端逻辑 → 不读本模块，改读 [backend/README.md](../backend/README.md)。

## 必读规范

- [ui-design.md](ui-design.md)：视觉方向与取值判决、三层令牌定义与命名清单、布局与响应式、组件规范、表单与反馈、动效、WCAG 2.2、i18n/RTL、UX 写作、数据可视化、交付前自查。
- [frontend-design-standards.md](../bigtech/frontend-design-standards.md)：设计系统选型、DTCG 令牌同源、企业级组件规范（只做选型与组件层，不重复本模块底线）。
- [tokens.dtcg.json](../bigtech/templates/tokens.dtcg.json)：DTCG 三层令牌示例。

## 核心强制项

1. **可访问性底线（WCAG 2.2 AA）**：文本对比度 ≥ 4.5:1（大文本 ≥ 3:1）；全部交互元素键盘可达且 `:focus-visible` 可见；禁止只用颜色传达状态；触控目标 ≥ 24×24px，优先 44×44px；无障碍自动扫描必须进 CI（配置由 [frontend/README.md](../frontend/README.md) 生成）。
2. **令牌是唯一取值来源**：颜色/间距/圆角/字体/阴影/层级/动效只能引用三层令牌（`primitive → semantic → component`），定义必须覆盖 [ui-design.md](ui-design.md) 第 2 节列出的全部令牌；新代码出现硬编码色值、散落像素或魔法 `z-index` 即未完成。
3. **双主题 + 响应式是默认**：跟随 `prefers-color-scheme` 且暗色单独校准；移动优先，360px 宽无横向滚动；满屏用 `100dvh`/`100svh`，禁止 `100vh`、固定 960/1200px 布局。
4. **状态必须齐全**：加载、空、错误、禁用、成功、部分失败、`prefers-reduced-motion` 降级，缺一不得交付；破坏性操作必须可撤销或二次确认。
5. **禁止 2019 模板感**：紫蓝渐变 + 居中大标题 + 三张等宽卡片、Bootstrap 3/4 外观、Material 1/2 默认、全屏自动轮播、不可点击的假按钮，命中即返工。

## 生成到项目的文件

本模块无独立模板（设计规范与语言无关）。按项目实际语言与框架生成：

- 条件：项目缺少令牌定义 → 动作：在全局样式入口生成令牌定义（CSS 自定义属性或 Tailwind v4 `@theme`），内容按 [ui-design.md](ui-design.md) 第 2 节写入。
- 条件：需要跨工具（设计工具 ↔ 代码）令牌文件 → 动作：从 [tokens.dtcg.json](../bigtech/templates/tokens.dtcg.json) 复制生成 `design/tokens.json` 并按项目取值替换（DTCG 三层结构，颜色用 `oklch()`）。
- 格式化、lint、类型检查、测试、模块边界检查配置**不在本模块生成**：按项目语言从 [frontend/README.md](../frontend/README.md)（客户端）或 [backend/README.md](../backend/README.md)（服务端）生成对应配置。
- 通用门禁骨架（`.editorconfig`、`lefthook.yml` 等）及可访问性自动扫描（axe 类）的 CI 接线 → 从 [quality/templates/](../quality/templates/) 与 [deployment/templates/](../deployment/templates/) 生成；生成后运行工具确认退出码为 0。

## 关联模块与边界

- 设计系统选型、DTCG 令牌同源、企业级组件 API 与状态矩阵 → 只在 [frontend-design-standards.md](../bigtech/frontend-design-standards.md) 定义。
- 布局手法、断点、令牌体系、WCAG 2.2 底线 → 只在本模块 [ui-design.md](ui-design.md) 定义；[frontend/standards.md](../frontend/standards.md) 只写实现选型，不另立标准。
- 渲染架构、框架选型、样式实现、浏览器 API、性能、构建测试 → 见 [frontend/README.md](../frontend/README.md) 与 [frontend/standards.md](../frontend/standards.md)。
- 数值阈值（文件/函数/复杂度/覆盖率）与 DoD → 见 [100k-quality-spec.md](../quality/100k-quality-spec.md)；编码风格 → 见 [coding-standards.md](../bigtech/coding-standards.md)。
