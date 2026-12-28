# 步骤：数据目录与持久化命名改为 1t-code

## 最终路径（统一，三平台一致）
- 用户数据目录：Windows `%USERPROFILE%\.1t-code`，macOS/Linux `~/.1t-code`（`AppPaths.dataDir` 统一返回 home 下的 `.1t-code`；仅当无 home 时 Windows 退回 `%APPDATA%\1t-code`）。
- 目录指针文件：`~/.1t-code/config-dir.json`（`{"dataDir": ..., "previousDataDir": ...}`，用于用户移动数据目录）。
- 环境变量：`ONE_T_DATA_DIR` 优先；`BAOCODE_DATA_DIR` 作为旧名兼容回退（仅新名未设置时读取）。
- 远程 server：安装根 `~/.1t-code-server/<version>/`，默认数据 `~/.1t-code-server/data`，run 目录 `~/.1t-code-server/run`，同步标记 `.1t-code-sync.json`；二进制名仍为 `baocode-server`（跨平台产物名，不在本次改名范围）。
- Bash Exe 查找顺序：`BAOCODE_SHELL` > `BAOCODE_BASH` > `<dataDir>/tools/bash-exe` > `~/.1t-code/tools/bash-exe`。
- Stash 可见目录：`~/1t-code/Stash`（原 `~/BaoCode/Stash`）。
- 测试临时目录：`1t-code-test-data-<pid>`、`1t-code-test-home-<pid>`、写探针 `.1t-code-write-probe-<pid>`。
- 不自动迁移旧 BaoCode 数据（新项目）。

## 改名清单（文件:行号）
- `packages/bao_remote/lib/src/platform/app_paths.dart:28-41` 统一 `~/.1t-code` + 顶部注释
- `lib/platform/data_dir.dart:10-14,60,180-190,203,216,295,323,338-339,444` 指针/环境变量/探针/注释
- `packages/bao_remote/lib/src/client/ssh_launcher.dart:165,1591` `serverRoot = '.1t-code-server'`
- `packages/bao_remote/lib/src/server/server_builds.dart:8,30` `_installRootName`
- `packages/bao_remote/lib/src/server/server_plugins.dart:129` `.1t-code-sync.json`
- `packages/bao_remote/lib/src/server/server_session.dart:97,105` run 目录与 /tmp socket 目录
- `packages/bao_remote/bin/baocode_server.dart:66` 默认 `~/.1t-code-server/data`
- `packages/bao_remote/lib/src/protocol.dart:235`、`lib/src/server/remote_server.dart:104` 注释
- `packages/bao_remote/lib/src/server/bash_exe.dart:533-538` APPDATA BaoCode 回退改为 `~/.1t-code/tools/bash-exe`
- `lib/settings/data_dir_service.dart:114,278-282,291-303` 注释 + `setByEnvironment` 识别新/旧环境变量
- `lib/settings/data_dir_startup.dart:31`、`lib/main.dart:427` 注释
- `lib/stash/stash_disk_io.dart:12,23`、`stash_disk.dart:20`、`stash_settings.dart:45` Stash 默认目录
- `packages/bao_remote/test/ssh_direct_download_test.dart` `.baocode-server` → `.1t-code-server`
- `packages/bao_remote/test/ssh_redial_resilience_test.dart:157`、`bash_exe_test.dart:192-250` 路径/回退断言

## 测试结果
- `cd packages/bao_remote && dart test`：52 通过，3 跳过（symlink，Windows），0 失败。
- `dart analyze lib bin`（bao_remote）：No issues found。
- `bash_exe_test.dart` 标注 `@TestOn('mac-os || linux')`，Windows 上未执行。

## 范围外待同步（根 test/，未修改）
- `test/platform/data_dir_test.dart`：`.baocode` 指针路径、`BAOCODE_DATA_DIR` 环境变量断言需改为 `.1t-code` / `ONE_T_DATA_DIR`（或依赖旧名回退的部分仍可通过）。
- `test/settings/data_dir_page_test.dart:96,227`：指针路径文案与 `BAOCODE_DATA_DIR`。
- `test/settings/data_dir_service_test.dart`、`test/settings/data_dir_startup_test.dart`。
- `test/remote/server_builds_test.dart:24`、`ssh_launcher_test.dart:312,547,628,659,1088,1151,1732,1906`、`ssh_resilience_e2e_test.dart:170,211,379`、`remote_mcp_server_test.dart`、`remote_plugin_mcp_e2e_test.dart` 中 `.baocode-server` 断言。
- `test/kernel/plugins/plugin_e2e_live_test.dart:1687` `BAOCODE_DATA_DIR`（仍可用兼容回退）。
- `test/stash/stash_skill_test.dart`、`test/kernel/claude_haiku_test.dart` 若经默认 Stash 根路径取值的断言。
