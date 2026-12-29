window.ARCH_DOMAINS = window.ARCH_DOMAINS || [];
window.ARCH_DOMAINS.push({
  id: "D08",
  slug: "D08-platform-data",
  name: "平台与数据",
  layer: "infra",
  summary: "基础设施层：解析并恢复用户数据目录（~/.1t-code），以 JSONC 持久化设置与状态，管理自动更新清单与签名校验、渠道门禁、Forge 账号、通知与遥测，并提供 lib/base 跨领域共享 UI 工具。",
  paths: [
    "lib/platform",
    "lib/settings",
    "lib/update",
    "lib/channel",
    "lib/forge",
    "lib/notifications",
    "lib/telemetry",
    "lib/base"
  ],
  responsibilities: [
    "解析与恢复用户数据目录（ONE_T_DATA_DIR、config-dir.json 指针、~/.1t-code），提供 VS Code 风格数据布局",
    "以 JSONC 读写 settings.json/argv.json/keybindings.json/state/storage.json，保留注释与格式并支持设置导入导出",
    "拉取更新清单，校验来源、SHA-256 与 Ed25519 签名，下载、安装并重启更新",
    "渠道构建门禁、渠道账号登录适配，以及 GitHub/GitLab/Gitee/GitCode 账号与 REST API 访问",
    "系统通知、托盘/Dock 注意力服务与按日聚合的可关闭遥测；向各领域提供 lib/base 共享 UI 工具"
  ],
  keyFiles: [
    { path: "lib/platform/data_dir.dart", role: "数据目录解析与布局（resolveDataDirectory、默认 ~/.1t-code、config-dir.json 指针、DataDirectorySource）" },
    { path: "lib/platform/app_paths.dart", role: "再导出 package:bao_remote/local.dart 的 AppPaths" },
    { path: "lib/platform/app_binding.dart", role: "AppBinding 自定义 Flutter binding 与 macOS 剪贴板探测" },
    { path: "lib/platform/event_log.dart", role: "EventLog 事件日志 logs/events.log（滚动归档、崩溃前后事件）" },
    { path: "lib/platform/error_log.dart", role: "ErrorLog 未处理错误日志 logs/errors.log（重复折叠、大小限制）" },
    { path: "lib/settings/user_settings.dart", role: "UserSettings、ArgvSettings、GlobalStorage 与 SettingsFiles 装配" },
    { path: "lib/settings/data_dir_startup.dart", role: "recoverDataDirectory 与 DataDirectoryRecoveryApp 数据目录恢复页" },
    { path: "lib/settings/app_settings.dart", role: "AppSettings 设置对话框能力装配" },
    { path: "lib/update/update_service.dart", role: "UpdateService 检查更新、下载、SHA-256/Ed25519 校验与状态机" },
    { path: "lib/update/update_controller.dart", role: "UpdateController 重启以更新交互、通知与退出前安装" },
    { path: "lib/update/update_manifest.dart", role: "UpdateManifest/UpdateAsset/UpdateUrlPolicy 清单解析与来源策略" },
    { path: "lib/update/update_signature.dart", role: "UpdateSignature 与内置 Ed25519 公钥 updatePublicKey" },
    { path: "lib/update/installer_io.dart", role: "platformUpdates 与各平台 UpdateInstaller 安装实现" },
    { path: "lib/channel/channel_gate.dart", role: "ChannelGate 渠道首次配置与登录门禁状态机" },
    { path: "lib/base/uri.dart", role: "移植自 VS Code 的 VsUri，跨领域共享 URI 工具" }
  ],
  dependencies: ["D02", "D03", "D06", "D10"],
  components: [
    { name: "数据目录与启动恢复", desc: "lib/platform/data_dir.dart 与 lib/settings/data_dir_service.dart、data_dir_startup.dart：解析 ~/.1t-code、校验指针、迁移与恢复" },
    { name: "设置与 JSONC 持久化", desc: "lib/settings/jsonc.dart、user_settings.dart、settings_transfer.dart 与 pages/ 设置页：保留注释的读写、单例 SettingsFiles 与导入导出" },
    { name: "自动更新", desc: "lib/update/：UpdateService 拉取清单并校验签名，UpdateController 控制重启安装，UpdateInstaller 平台落地" },
    { name: "渠道门禁与 Forge", desc: "lib/channel/ 渠道配置/账号适配器与 lib/forge/ 仓库引用解析、REST API、钥匙串令牌账号" },
    { name: "通知与注意力服务", desc: "lib/notifications/：代理提问/完成时系统通知、提示音、Dock/任务栏提醒与托盘菜单" },
    { name: "匿名遥测", desc: "lib/telemetry/：按 UTC 日聚合活跃天与随机安装 ID，存入 GlobalStorage 并可关闭" },
    { name: "共享 UI 工具", desc: "lib/base/：VsUri、CancellationToken、平滑滚动、步进时钟等跨领域通用无状态工具" }
  ],
  stats: { files: 123, lines: null }
});
