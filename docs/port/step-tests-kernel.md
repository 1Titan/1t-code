# Step: 测试断言同步（t2-tests-kernel）

范围：`test/kernel/**`、`test/models/**`、`test/network/**`、`test/orchestrator/**`、`test/bots/**`、`test/usage/**`、`test/forge/**`。
依据：`docs/port/step-services.md`、`step-datadir.md`、`step-models.md`、`step-misc-brand.md` 及各改动后的 `lib/**` 实际行为。
未改动生产代码；测试原有 CRLF 行尾保持不变。

## 改动统计

共修改 **14 个测试文件**（约 110 行增删）：

| 文件 | 改动 |
| --- | --- |
| `test/models/models_test.dart` | macOS 钥匙串服务名断言 `BaoCode` → `1t-code`（3 处）；`ClaudeEntrypoint` 仍断言 `'baocode'`（协议标识保留，仅改测试名）；测试名品牌 |
| `test/models/codex_test.dart` | 版本源默认禁用：断言 `codexVersionFeedUrl`/`codexVersionFeed.host` 为空且不发请求；再显式设置 `codexVersionFeed = https://feed.example/codex.json` 断言新版本被采用并在 teardown 还原 |
| `test/models/featured_upstreams_io_test.dart` | 修正 Windows 路径分隔符期望（`${cache.path}/a.png`，原 `replaceAll` 误将目录分隔符也归一化）；新增“未配置 feed 不发请求、不列出”用例（`FeaturedUpstream.feedUrl` 为空）；注释/用例名改为通用 feed |
| `test/models/proxy/model_proxy_test.dart` | magpie 上游 key 夹具 `magpie-baocode` → `magpie-1t-code` |
| `test/models/kernel_models_test.dart`、`test/models/magpie_test.dart` | 仅测试名品牌 `BaoCode` → `1t-code` |
| `test/kernel/claude_haiku_test.dart` | Stash 可读目录夹具 `/Users/me/BaoCode/Stash` → `/Users/me/1t-code/Stash`；测试名品牌 |
| `test/kernel/plugins/plugin_claude_transport_test.dart` | 远程 handoff 路径夹具 `.baocode-server` → `.1t-code-server`（2 处） |
| `test/kernel/plugins/plugin_source_test.dart` | 官方源 `isOfficial` 改为 `1Titan/1t-code`（canonical/displayLabel 同步）；新增断言旧 `baocode-dev/baocode` 已非官方 |
| `test/kernel/plugins/plugin_registry_test.dart` | 签名/验签用例改用显式配置的同源 manifest URL（`https://plugins.example/...`）；新增断言默认 `defaultPluginRegistryBaseUrl` 为空、`defaultPluginRegistryIndexUrl` host 为空 |
| `test/kernel/plugins/plugin_e2e_live_test.dart` | ACP clientInfo `title` 夹具 `BaoCode` → `1t-code` |
| `test/orchestrator/orchestrator_runtime_test.dart` | 退出提示断言 `exited 1t-code Orchestrator Mode`；新增进入时 reminder 含 `1t-code Orchestrator Mode active` |
| `test/kernel/plugins/plugin_tools_test.dart` | 新增 `PluginSkill.stale()` 兼容旧 `Written by BaoCode` 标记的断言 |
| `test/usage/usage_prices_test.dart` | 技能标记断言 `Written by 1t-code`；新增旧 `Written by BaoCode` 标记仍会被重写的断言；测试名 |

`test/models/upstream_import_test.dart` 等仅注释/测试名出现 baocode.dev 且参数为本地假 feed，断言不受影响；`test/forge/**`、`test/bots/**`、`test/network/**` 无品牌/路径断言需要改（见下）。

## 测试运行结果

命令（Windows，Flutter 3.50.4，PATH 含 `/d/.cargo/bin`）：

- `flutter test test/models`：通过（688+；`antigravity_accounts_test` 并发时曾偶发 1 例超时，单跑通过）。
- `flutter test test/orchestrator/orchestrator_runtime_test.dart test/usage/usage_prices_test.dart`：通过。
- `flutter test test/kernel/claude_haiku_test.dart test/kernel/plugins/plugin_claude_transport_test.dart test/kernel/plugins/plugin_registry_test.dart`：通过。
- 其余非插件 kernel 测试（排除 e2e/fake helper）：`+114 ~1` 全通过。

## 需协调/预存在失败（非本次品牌改造引入，未弱化断言）

1. `test/kernel/plugins/plugin_source_test.dart` “parses bundled and local sources”：`file:///Users/...` 在 Windows 下解析为 `\Users\...`，原用例硬编码 POSIX 分隔符（上游即如此）。
2. `test/kernel/plugins/plugin_tools_test.dart`（2 例）、`plugin_manifest_test.dart`（1 例）：Windows 路径分隔符/入口优先级期望差异（库文件 `plugin_manifest.dart` 未改）。
3. `test/kernel/plugins/plugin_installer_test.dart`、`plugin_protocol_v2_test.dart`：Windows 无创建符号链接权限（errno 1314）。
4. `test/kernel/plugins/plugin_host_bridge_test.dart` “local ForeignBrief…”：Windows 上 `AppData\Local\Temp` 位于用户目录下，`loadPromptCommands` 向上遍历到真实 `C:\Users\31702\.claude\skills`，多出 12 个用户技能（上游测试在 Windows 的既有问题；POSIX `/tmp` 无此现象）。
5. `test/bots/**`（bots_test 多例 + bot_groups_test 3 例）：`MemoryBotFolders` 用 `package:path` 的 `p.join` 在 Windows 产生 `\bots\...`，而测试硬编码 `/bots/...`（BOT.md、WORLD.md、timeline），上游既有 Windows 不兼容，非品牌文本（已检查 bots 断言无 BaoCode 字符串）。
6. `test/usage/usage_proxy_test.dart`（5 例）：`ledger.ofSession` 为空/取消状态差异；涉及的 `lib/models/proxy/**`、`lib/usage/usage_ledger.dart`、`usage_capture.dart` 相对上游无改动，判断为本地环境/时序问题，待确认。
7. `test/network/network_proxy_test.dart` “nothing listening is refused”：Windows 中文系统报错“远程计算机拒绝网络连接。”未被英文 `refused` 分类，归为 `ProbeFailureKind.other`（lib/network 仅注释改动）。

## 遗留待确认

- `lib/kernel/plugins/plugin_skill.dart`：已由 t1-upstream-services 补齐旧标记兼容（见 step-services.md），本代理已新增回归断言并验证通过。
- `lib/kernel/codex/codex_kernel.dart:184` 的 ACP `clientInfo.name` 仍为 `baocode`（内部协议标识，如刻意保留请忽略）。
- `test/usage/usage_proxy_test.dart` 与 `test/network/network_proxy_test.dart` 失败若在 CI（Linux/macOS）也应复现，则需另派单排查上游环境依赖。
