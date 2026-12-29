window.ARCH_DOMAINS = window.ARCH_DOMAINS || [];
window.ARCH_DOMAINS.push({
  id: "D01",
  slug: "D01-shell-ui",
  name: "外壳与工作台 UI",
  layer: "presentation",
  summary: "应用的组合根与展示外壳：lib/main.dart 完成启动装配与依赖注入，lib/workbench.dart 与 lib/sidebar 负责会话/项目导航、工作台布局与路由，并统一提供多窗口、主题、本地化、快捷键、引导与图标等 UI 基础设施。",
  paths: [
    "lib/main.dart",
    "lib/workbench.dart",
    "lib/sidebar",
    "lib/window",
    "lib/theme",
    "lib/l10n",
    "lib/keybindings",
    "lib/icons"
  ],
  responsibilities: [
    "在 lib/main.dart 中按序装配数据目录、日志、设置、主题、快捷键、Workspace、AppWindows、插件宿主、更新/Link/Bots 等后台服务，并以 BaoCodeApp 为每个窗口建立 MaterialApp 与生命周期管理",
    "在 lib/workbench.dart 中承载顶层工作台状态：侧边栏与对话/IDE/侧板/终端的布局切换、窄屏抽屉、标题栏与拖拽、命令面板与快捷键分发，以及各领域页面的路由与挂载",
    "通过 lib/sidebar 提供按项目/日期/状态分组的会话列表、置顶与归档、拖拽、右键菜单、待办/未读注意力聚合（SidebarAttention）与搜索/Customize/Plugins/Stash 入口",
    "通过 lib/window 管理多窗口（chat/ide/agent/stash 四类窗口）、窗口宿主抽象与平台通道、窗口几何与 code CLI 参数解析、退出确认与窗口恢复",
    "通过 lib/theme 提供 VS Code 风格颜色主题（WorkbenchThemeService/WorkbenchThemeScope）、Material 颜色快照（AppColors）、代码字体、UI 缩放、窗口模糊与光学材质样式",
    "通过 lib/l10n、lib/keybindings、lib/tips、lib/icons 提供中/英/越本地化字符串与命令标题、VS Code 兼容快捷键解析（含 when 表达式与 keymap 导入）、功能引导/欢迎页，以及项目/站点图标与 emoji 资源"
  ],
  keyFiles: [
    { path: "lib/main.dart", role: "应用入口 main() 与 BaoCodeApp：启动装配、数据目录/日志恢复、设置与主题加载、Workspace/窗口/插件/更新等服务初始化及退出清理（1401 行）" },
    { path: "lib/workbench.dart", role: "顶层 Workbench 工作台：窗口布局、侧栏与对话/IDE/终端/侧板组合、命令面板、快捷键分发与各领域视图挂载（6801 行）" },
    { path: "lib/sidebar/sidebar.dart", role: "Sidebar 会话与项目侧边栏：分组/置顶/归档/拖拽/重命名、行渲染与底部入口（6142 行）" },
    { path: "lib/sidebar/sidebar_attention.dart", role: "侧边栏注意力聚合：AttentionEntry/AttentionBucket 排序与铃铛按钮弹出层，汇总审批/提问/未读/运行中会话" },
    { path: "lib/sidebar/sidebar_menu.dart", role: "SidebarMenu 弹出菜单组件与 SidebarMenuItem 模型，用于侧栏右键与下拉菜单" },
    { path: "lib/window/app_windows.dart", role: "AppWindows 多窗口管理器：chat/ide/agent/stash 窗口创建、恢复、委托 WindowDelegate、窗口标题与关闭流程（1758 行）" },
    { path: "lib/window/window_host.dart", role: "WindowHost 抽象与 ChannelWindowHost 平台通道实现：多视图创建、聚焦、关闭、菜单与托盘事件" },
    { path: "lib/window/code_args.dart", role: "CodeArgs/CodeTarget：解析 code 命令行参数（路径、-n/-r/-g/远程位置等）并映射为窗口打开请求" },
    { path: "lib/theme/app_theme.dart", role: "AppColors/AppMetrics/AppFonts 与 buildAppTheme：从工作台颜色主题派生 Material 颜色快照与尺寸字体常量" },
    { path: "lib/theme/workbench_theme.dart", role: "WorkbenchThemeService/WorkbenchColors/WorkbenchThemeScope：VS Code 风格颜色主题选择、持久化、自动明暗与全局重绘" },
    { path: "lib/l10n/app_localizations.dart", role: "flutter gen-l10n 生成的 AppLocalizations 基类与多语言委托/支持语言列表（27095 行）" },
    { path: "lib/keybindings/keybinding_service.dart", role: "KeybindingService：合并默认/扩展/keymap/用户 keybindings.json，按平台与上下文解析按键并通知变更" },
    { path: "lib/keybindings/when_expression.dart", role: "when 子句解析与求值：支持 !/&&/||/==/!=/括号的上下文键表达式" },
    { path: "lib/tips/feature_tips_controller.dart", role: "FeatureTipsController：首次启动检查清单、升级提示、场景触发引导的通知与持久化控制" },
    { path: "lib/icons/project_icon.dart", role: "ProjectIcon 模型（emoji/codicon/图库/brand 四类）及 JSON 序列化，供项目图标选择与展示" }
  ],
  dependencies: ["D02", "D03", "D04", "D05", "D06", "D07", "D08"],
  components: [
    { name: "BaoCodeApp / main() 启动装配", desc: "组合根：解析数据目录、加载设置与主题、创建 Workspace/AppWindows/KernelPluginManager/LinkHost/Bots，为每个窗口构建 MaterialApp 与本地化、缩放、退出生命周期" },
    { name: "Workbench 工作台外壳", desc: "顶层有状态组件与 WindowDelegate 实现：侧栏宽度/抽屉、聊天网格与多窗格、IDE 内嵌切换、终端面板、侧板、标题栏、拖拽层、通知与设置对话框入口" },
    { name: "Sidebar + SidebarAttention + SidebarMenu", desc: "会话/项目导航、分组折叠、置顶归档、右键菜单与拖拽，以及按需输入/未读/运行中/置顶/最近完成聚合的注意力面板" },
    { name: "AppWindows / WindowHost 多窗口", desc: "四类窗口模型与平台通道宿主（ChannelWindowHost），处理窗口帧几何、恢复、焦点、菜单、托盘与远程 code 请求" },
    { name: "WorkbenchThemeService / AppColors", desc: "颜色主题服务与全局主题作用域、Material 派生色缓存、代码字体与 UI 缩放、窗口模糊和光学材质组件" },
    { name: "KeybindingService / KeybindingResolver / WhenExpression", desc: "快捷键默认表、命令目录、when 上下文表达式、keymap 选择与 VS Code keybindings.json 导入/编辑/同步" },
    { name: "AppLocalizations / l10n 与命令标题", desc: "由 app_en/zh/vi.arb 生成的本地化基类与三语实现、context.l10n 回退与本地化命令标题目录" },
    { name: "FeatureTips / 引导与图标资源", desc: "功能提示控制器与设置清单/通知视图、欢迎对话框、Star 提示，以及 ProjectIcon/IconLibrary/emoji 与品牌图标资源" }
  ],
  stats: { files: 77, lines: 123033 }
});
