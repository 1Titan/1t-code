window.ARCH_DOMAINS = window.ARCH_DOMAINS || [];
window.ARCH_DOMAINS.push({
  id: "D10",
  slug: "D10-build-release",
  name: "构建与发布",
  layer: "infra",
  summary: "负责 1t-code 的清单与本地化配置、Windows/Linux/macOS/Web 原生 Runner、构建打包脚本（tool/）、Ed25519 签名更新清单、GitHub Actions 发布流水线与官网静态站点。它把各领域编译为安装包、签名发布并支撑客户端自更新与内核宿主资源打包。",
  paths: [
    "pubspec.yaml",
    "l10n.yaml",
    "windows",
    "linux",
    "macos",
    "web",
    "tool",
    "site"
  ],
  responsibilities: [
    "定义应用版本号、workspace 包、依赖、打包资源与字体清单，并驱动 gen-l10n 生成多语言类",
    "维护 Windows/Linux/macOS/Web 原生 Runner 及其浏览器原生消息宿主、错误报告模块与 Finder 扩展",
    "提供构建、打包、版本递增、发布说明、changelog、远程服务端与内核宿主资源打包等工具脚本",
    "用 Ed25519 签名产物并生成 update-manifest.json，经 GitHub Actions 发布安装包与更新清单",
    "运行 CI 静态分析、格式检查、内核测试与夜间测试，维护 Cloudflare 托管的静态官网与下载页"
  ],
  keyFiles: [
    { path: "pubspec.yaml", role: "应用清单：版本 2.0.19+52、13 个 workspace 包、依赖、assets/fonts 与 gen-l10n 开关" },
    { path: "l10n.yaml", role: "gen-l10n 配置：ARB 目录 lib/l10n、英文模板 app_en.arb、输出 AppLocalizations" },
    { path: "windows/CMakeLists.txt", role: "Windows 根 CMake：装配 runner、BrowserBridge、wer、VC++ 运行库与 flutter_assets 安装规则" },
    { path: "windows/runner/main.cpp", role: "Win32 入口 wWinMain：单实例互斥量、命令行路径转交、窗口尺寸与 DPI 放置" },
    { path: "windows/BrowserBridge/host.cpp", role: "Windows 浏览器原生消息宿主 baocode-browser-host.exe，经回环端口与 token 桥接扩展" },
    { path: "linux/CMakeLists.txt", role: "Linux GTK Runner 构建配置：可执行名 1t-code、应用 ID dev.onet.onet_code、rpath" },
    { path: "macos/Runner/MainFlutterWindow.swift", role: "macOS 多窗口宿主 BaoWindow：透明标题栏、拖放、窗口通道与多视图引擎共用" },
    { path: "macos/FinderExtension/FinderSync.swift", role: "macOS Finder 扩展 FinderExtension.appex，提供右键菜单入口" },
    { path: "web/index.html", role: "Flutter Web 启动模板：manifest、图标与 flutter_bootstrap.js" },
    { path: "tool/build_windows.dart", role: "Windows Release 构建与 Inno Setup 打包，校验必需文件并整理 build/installers 产物" },
    { path: "tool/build_macos.dart", role: "macOS 通用包按架构瘦身，生成 DMG 与更新用 zip，支持 Developer ID 签名与公证" },
    { path: "tool/release_manifest.dart", role: "计算产物 SHA-256 并用 Ed25519 签名，写出 update-manifest.json 与 downloads 字段" },
    { path: "tool/bundle_kernel_host.dart", role: "用固定 Bun 1.4.2 把 kernels/ 打包为 assets/kernel_host/ 六个产物并计算 VERSION" },
    { path: ".github/workflows/release.yml", role: "tag v* 触发的发布流水线：版本校验、Windows 构建、清单签名与 GitHub Release 发布" },
    { path: "site/README.md", role: "官网 site/ 的托管约定、页面结构、双语与生成流程说明" }
  ],
  dependencies: [
    "D01",
    "D02",
    "D03",
    "D04",
    "D05",
    "D06",
    "D07",
    "D08",
    "D09"
  ],
  components: [
    { name: "清单与本地化配置", desc: "pubspec.yaml 定义版本、workspace 包、依赖与资源字体；l10n.yaml 驱动 gen-l10n 生成多语言类。" },
    { name: "桌面与 Web 原生 Runner", desc: "windows/、linux/、macos/、web/ 四个平台壳工程，含窗口宿主、BrowserBridge 原生消息宿主、wer 与 FinderExtension。" },
    { name: "构建与打包工具链", desc: "tool/ 下 build_windows.dart、build_macos.dart、package_linux_deb.sh、build_remote_server.dart 等脚本产出安装包与远程服务端。" },
    { name: "发布签名与更新清单", desc: "tool/release_manifest.dart 以 Ed25519 签名平台产物，生成并回读校验 update-manifest.json，支持标准版与渠道版。" },
    { name: "CI 工作流", desc: ".github/workflows/ 下 release.yml 发布、checks.yml 静态分析与夜间测试、bao_iroh.yml 预编译 Rust iroh 缓存。" },
    { name: "内核宿主资源打包", desc: "tool/bundle_kernel_host.dart 用 Bun 1.4.2 生成 assets/kernel_host/（runner.js、sdk.js、acp.js、bundled.tar.gz、catalog.json、VERSION）。" },
    { name: "官网与下载页", desc: "site/ 静态站点由 Cloudflare 直接托管，download.js 展示更新清单 downloads 字段，changelog 由 release-notes 生成。" }
  ],
  stats: {
    files: 1694,
    lines: null
  }
});
