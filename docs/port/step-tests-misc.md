# step-tests-misc：其余测试目录断言同步（t2-tests-misc）

范围：test/settings、test/remote、test/window、test/notifications、test/diagnostics、test/link、test/browser、test/channel、test/stash、test/images、test/icons、test/debug、test/base 与 test/ 根目录单文件。仅改测试断言与本文档，未 commit。

## 改动（25 个测试文件）

- 数据目录/远程 server 路径（step-datadir）：
  - `test/settings/data_dir_{page,service,startup}_test.dart`：指针 `~/.1t-code/config-dir.json`、`ONE_T_DATA_DIR`、文案 `1t-code` 的 data folder 提示。
  - `test/remote/{server_builds,ssh_launcher,ssh_resilience_e2e,remote_mcp_server,remote_plugin_mcp_e2e}_test.dart`：`.baocode-server` → `.1t-code-server`（二进制名 `baocode-server` 保留）。
- 产品显示名与 l10n 联动（step-l10n / app-brand / settings-brand / window-brand）：
  - `test/settings/about_page_test.dart`：产品名 1t-code、仓库/issue 链接 `github.com/1Titan/1t-code`、断言无 `baocode.dev`。
  - `test/settings/builtin_core_page_test.dart`：默认 agent 提示含 `built into 1t-code.`。
  - `test/settings/settings_transfer_test.dart`、`settings_wiring_test.dart`、`general_context_menu_test.dart`、`mobile_page_test.dart`（状态文案 no-relay）同步。
  - `test/settings/upstream_import_test.dart`：listed-by 文案 1t-code，join URL 改 `github.com/1Titan/1t-code/issues`。
  - `test/window/app_windows_test.dart`、`multi_window_test.dart`：窗口标题 `— 1t-code`、`Quit 1t-code?`、`Open with 1t-code`。
  - `test/claude_runtime_test.dart`、`test/kernel_test.dart`：下载状态文案、版本过旧文案、commit attribution 常量（`noreply@1t-code.dev` / GitHub 链接）。
- 上游服务禁用行为（step-services / step-urls2）：
  - `test/channel/channel_setup_test.dart`：保留并恢复完整 ChannelSetup 逻辑测试，改用构造注入测试 URL（`https://channel.example`、`https://stats.channel.example/v1/attribution/`）；新增默认静态 `configured=false`、空 URL 下 openPage/check 不发请求不开页的断言；welcome UI 断言「在线服务未配置」、隐藏打开/粘贴/重试入口，`遇到问题？` 仍可用；已设置渠道的登录流程用预置 store 保留。
  - `test/link/link_host_test.dart`：默认无内置 relay（`defaultLinkRelays` 空）断言；pinned 自定义 relay 布局/去重/回自动清空；push 默认空 endpoint 不发 postJson（token 仍保留）；self-heal 用自定义 relay 覆盖。
  - `test/settings/mobile_page_test.dart`：`phoneDownloadSite` 空断言（两个 QR data 为空、无 baocode.dev）；`_pairCode` 改为匹配 `baocode://pair`；relay 列表测试改为 Your List 空 → 自定义 relay 增删移动；状态断言 no-relay 文案。
  - `test/link/virtual_display_manager_test.dart`：新增断言驱动包 URL 仅 GitHub 官方发布、无 baocode.dev。
  - `test/browser/extension_store_test.dart`：新增默认无 store backend 断言（manifest/zip URL 空、zip 指向 1t-code 仓库、fetch 不触网返回 fallback）。
  - `test/diagnostics/diagnostics_upload_test.dart`：新增默认 `defaultUrl == ''` 时不创建客户端不发请求、返回 refused「not configured」断言（本地打包逻辑不变）。
  - 源码补齐后追加：`test/diagnostics/crash_reports_test.dart` 新增 `1t-code`/`1t_code`/`1t-code.exe` 崩溃报告命名用例；`test/remote/claude_sessions_test.dart` 新增 1t-code orchestrator worker/Design Studio 标记会话隐藏用例。
- 未改动（无旧品牌/路径断言，仅夹具或注释）：test/base、test/notifications、test/stash、test/images、test/icons、test/debug 及根目录 markdown_test 等。

## 验证

- `flutter analyze` 对改动文件：0 error / 0 warning，仅 17 条既有 `deprecated_member_use` info。
- `flutter test` 未能执行：并发 worker 占用 `build/native_assets/windows/bao_onig.dll`，多次重试 Flutter 工具无法删除/重建该文件（环境/并行构建锁，非本次断言问题）。待构建锁释放后需复跑上述测试。

## 遗留（不在本切片文件范围）

1. `test/settings/mobile_page_test.dart` 目前断言两个下载 QR 的 data 为空（UI 仍渲染空 QrView）；`lib/settings/pages/mobile_page.dart:867` 建议在 `phoneDownloadUrl` 为空时隐藏下载区或显示未配置，届时需同步该断言。
2. `test/browser/browser_bridge_test.dart:400` 仍断言 `windows/BrowserBridge/dev.baocode.browser.json` 的 description 为 `BaoCode`（文件未改；t1-upstream-services 已将 Dart 侧 installHost description 改为 `1t-code`，需 windows manifest 同步后更新测试）。
3. （已由 t2-remaining-urls 补齐并由本切片加测试）`crash_reports.dart` 兼容 1t-code 命名、`claude_sessions.dart` 识别 1t-code orchestrator 标记；`exit_watch.dart`/`diagnostics_upload.dart` 日志头与 UA 已改 1t-code。
4. `lib/remote/remote_binaries.dart`/`ssh_host.dart` 等可见错误文案仍含 `BaoCode`（`test/remote/remote_project_test.dart` 仅注入夹具错误文本，未断言源码文案），待源码侧统一。
