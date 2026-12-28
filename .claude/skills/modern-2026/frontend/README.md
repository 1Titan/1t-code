# frontend —— 前端（渲染架构、框架、样式实现、浏览器 API、性能、构建测试）

**定位**：客户端实现选型与质量的唯一定义来源；设计原则、布局手法与可访问性底线以 [ui-design.md](../design/ui-design.md) 为准，本模块只规定实现选型。

## 何时读取（触发条件）

- 任务涉及客户端框架/元框架选型、渲染模式、路由与代码分割、状态管理、样式实现、浏览器/平台 API、数据请求与安全、性能预算、构建与测试配置中的任一项 → 必须读本文件与 [standards.md](standards.md)。
- 任务要新建或修改页面、组件、样式、客户端数据请求 → 先读 [ui-design.md](../design/ui-design.md) 第 3、7 节，再按 [standards.md](standards.md) 实现。
- 任务涉及设计系统选型或组件库 API → 追加读取 [frontend-design-standards.md](../bigtech/frontend-design-standards.md)。
- 任务只涉及服务端 API/数据库 → 不读本模块，改读 [backend/README.md](../backend/README.md)。

## 必读规范

- [standards.md](standards.md)：渲染与架构、框架选型与 2019 旧习规避、样式与布局实现、交互与浏览器/平台 API、数据请求与安全、性能强制预算、构建/质量/测试、交付前自查。
- [ui-design.md](../design/ui-design.md)：布局手法、断点、令牌体系、WCAG 2.2 底线（唯一来源，本模块不重复定义）。
- [frontend-design-standards.md](../bigtech/frontend-design-standards.md)：设计系统选型与组件规范。
- [100k-quality-spec.md](../quality/100k-quality-spec.md)：规模阈值、覆盖率门槛、安全与隐私编码、DoD。

## 核心强制项

1. **禁止 2019 旧栈与旧写法**：`Create React App`/`react-scripts`、class 组件、`forwardRef` 包裹、`defaultProps`、`propTypes`、`React.FC` 模板、`useEffect` 手写数据请求、Next Pages Router 新建项目、Vue 2/Options API 新建组件、Vuex 新项目、NgModule、Gatsby、Nuxt 2、Cordova、`tslint`、`node-sass`、Enzyme、新建项目默认 Jest。新项目按 [standards.md](standards.md) 第 2 节选型（React 19+、Vue 3.5+、Svelte 5 runes、Angular 19/20+、Next.js 15/16 App Router、Nuxt 4、Astro、React Router 7 framework、TanStack Start）。
2. **按功能组织 + 依赖单向**：目录用 `features/<name>/`，共享代码放 `shared/`；依赖必须单向 `ui → application → domain → shared`，由 `eslint-plugin-boundaries` 或 `dependency-cruiser` 强制并进 CI；组件 ≤ 200 行、文件 ≤ 400 行。
3. **前端安全**：认证令牌只放 `HttpOnly` + `Secure` + `SameSite` Cookie 或平台安全存储，`localStorage` 只存非敏感偏好；禁止密钥/API Token 进前端包；禁止 `innerHTML` 拼用户输入；CSP 收紧到必要来源，CORS 白名单。
4. **性能硬预算**：LCP/INP/CLS 预算进 CI（Lighthouse CI 或真实用户监控），回归必须阻断合并；首屏关键路径同步加载，其余懒加载；重计算卸载到 Web Worker。
5. **构建与测试门禁**：包管理器必须带锁文件并声明版本，CI 用 `--frozen-lockfile` 等价方式；格式化与 lint 用一套仓库级配置；类型检查严格模式进 CI；测试必须包含单元、组件、E2E（Playwright）与可访问性自动断言（axe 类），覆盖率门槛按 [100k-quality-spec.md](../quality/100k-quality-spec.md) 执行。

## 生成到项目的文件

本模块无固定模板（避免绑定语言）。条件：项目缺少下列任一配置 → 动作：按项目实际语言与框架生成并配置对应工具，版本以项目锁文件为准（2026-12 核实基线：Biome 2.6、ESLint 10.17 flat config、Prettier 3.10、Vitest 5.1、`@vitest/coverage-v8` 5.1、Playwright 1.66、axe-core 4.14、Vite 8.4、Next.js 16.5 默认 Turbopack、dependency-cruiser 18.9、eslint-plugin-boundaries 7.4）：

- 格式化与 lint 配置：`biome.json`（Biome）或 `eslint.config.*`（ESLint flat config，ESLint 10 已移除 `.eslintrc*` 支持）+ Prettier 配置；项目存在 legacy `.eslintrc*` → 迁移到 flat config，不新建 legacy 配置。
- 类型/静态检查配置：TypeScript 项目 `tsconfig.json` 开启 `strict` 并进 CI；非 TS 项目启用对应语言的严格静态检查。
- 测试配置：单元/组件测试（Vitest + `@vitest/coverage-v8` + Testing Library 类工具）、E2E（`@playwright/test`）、可访问性自动断言（`@axe-core/playwright`/axe-core）、覆盖率门槛（数值按 [100k-quality-spec.md](../quality/100k-quality-spec.md)）。
- 包管理器锁文件与版本声明（`packageManager`/`engines`）；构建配置（Vite 8 / Next.js 16 默认 Turbopack 等当前主流工具）。
- 模块边界检查配置：`eslint-plugin-boundaries` 或 `dependency-cruiser`，规则写入仓库并进 CI。
- 通用门禁骨架：从 [quality/templates/](../quality/templates/)（`.editorconfig`、`lefthook.yml` 等）与 [deployment/templates/](../deployment/templates/)（`Makefile`、`ci.yml`）生成，替换 `<FORMAT_CHECK_COMMAND>`、`<LINT_COMMAND>`、`<TYPECHECK_COMMAND>`、`<BOUNDARY_CHECK_COMMAND>`、`<TEST_WITH_COVERAGE_COMMAND>`、`<E2E_TEST_COMMAND>`、`<BUILD_COMMAND>` 等占位符。
- 生成后动作：依次执行格式化检查、lint、类型检查、边界检查、测试、构建，退出码必须为 0。

## 关联模块与边界

- 设计原则、令牌、布局手法、可访问性底线 → 只在 [ui-design.md](../design/ui-design.md) 定义；本模块只写实现选型。
- 设计系统选型与组件规范 → 只在 [frontend-design-standards.md](../bigtech/frontend-design-standards.md) 定义。
- API 契约与数据层 → 只在 [backend/standards.md](../backend/standards.md) 定义；前端只按契约消费。
- 数值阈值、覆盖率、DoD → 只在 [100k-quality-spec.md](../quality/100k-quality-spec.md) 定义；CI 门禁清单与发布 → 见 [deployment/standards.md](../deployment/standards.md)；编码风格与提交规范 → 见 [coding-standards.md](../bigtech/coding-standards.md)。
