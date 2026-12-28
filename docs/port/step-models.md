# Step models-brand：lib/models 品牌替换（t2-models-brand）

日期：2026-12-28 · 分支 `port/baocode` · 范围：`lib/models/**`（不含 `lib/models/codex/**` 与 `featured_upstreams*.dart`，由 t1-upstream-services 负责）。

## 改动清单

### 用户可见 / 对外身份
- `lib/models/secret_store_io.dart`
  - `KeychainSecretStore.service`：`BaoCode` → `1t-code`（macOS 钥匙串显示的服务名）。
  - `SecretServiceStore._attributes`：secret-tool `service` 属性 `baocode` → `1t-code`；`--label=BaoCode: $id` → `--label=1t-code: $id`（Linux 钥匙环显示名）。
  - 对应文档注释同步。
  - Windows DPAPI 存储位于数据目录 `secrets/` 下，随 `~/.1t-code` 已品牌化，无需改。
- `lib/models/upstream.dart`
  - `baoCodeUserAgent = 'BaoCode/$appVersionString'` → `'1t-code/$appVersionString'`（magpie 网关识别的应用 UA；常量名保留）。
- `lib/models/magpie.dart`
  - `Magpie.key = 'magpie-baocode'` → `'magpie-1t-code'`（magpie 按 `magpie-<app>` 统计调用方，用户可见于 magpie 侧）。

### 注释中的产品名（仅文档注释，无运行时影响）
- `lib/models/auxiliary_model_menu.dart`（1 处）
- `lib/models/launch_environment.dart`（1 处）
- `lib/models/magpie.dart`（2 处）
- `lib/models/model_icons.dart`（2 处）
- `lib/models/model_provider.dart`（1 处）
- `lib/models/model_providers.dart`（4 处）
- `lib/models/model_welcome.dart`（3 处）
- `lib/models/upstream.dart`（UA 注释 1 处）
- `lib/models/upstream_import.dart`（文件头注释：去掉 `baocode.dev/import` 外链，改写为“1t-code's import page (`site/import.js`)”）

## 保留项及原因

| 位置 | 内容 | 原因 |
| --- | --- | --- |
| `lib/models/launch_environment.dart:235` | `ClaudeEntrypoint.name = 'baocode'` | `CLAUDE_CODE_ENTRYPOINT` 环境变量值，向 Claude Code CLI 标识调用方，属协议/兼容性标识；`test/models/models_test.dart` 断言该值。 |
| `lib/models/upstream_import.dart:52` | `UpstreamImport.scheme = 'baocode'` | 系统注册的深链 URL scheme（`baocode://provider/import`），与 `macos/Runner/Info.plist`、`tool/baocode.iss`、手机端配对一致；t1-build-identity 明确保留 scheme。 |
| `lib/models/upstream_import.dart:51` | 注释中的 `tool/baocode.iss` | 实际文件名未变更。 |
| `lib/models/image_api.dart:200` | multipart boundary `----baocode…` | 内部协议分隔符，对用户不可见，且需保持稳定。 |
| `lib/models/proxy/prompt_cache_key.dart:9-10` | 哈希盐 `baocode:`、前缀 `baocode-` | 本地代理 prompt cache key 生成规则，属协议/缓存标识，且 `test/models/proxy/model_proxy_test.dart` 断言 `^baocode-[0-9a-f]{32}$`。 |
| `lib/models/upstream.dart:501` | opencode 缓存键盐 `baocode:opencode:$session` | 内部缓存键，用户不可见。 |
| `lib/models/model_welcome.dart:385` | `BaoCodeLogo(...)` | 类名/import 来自 `lib/icons/brand_logos.dart`，属标识符，按要求保留（由 `t2-brand-sweep`/图标负责方处理）。 |
| 模型 ID、厂商名（Anthropic/OpenAI/Google 等）、协议端点路径、类名、`package:baocode` import | — | 按要求保留。 |

## 需同步的其他代理
- **t2-tests-kernel**（`test/models/**`）：
  - `test/models/models_test.dart` 中 macOS 钥匙串断言 `-s BaoCode` / `'BaoCode'` 需改为 `1t-code`；`ClaudeEntrypoint` 的 `'baocode'` 断言保持。
  - `test/models/proxy/model_proxy_test.dart` 中 magpie 上游 `key: 'magpie-baocode'` 改为 `'magpie-1t-code'`。
- **t1-upstream-services**（`lib/models/featured_upstreams*.dart`、`lib/models/codex/**`）：其范围内 `baocode.dev` 拉取地址与 codex 版本探测地址未动，另行处理。

## 验证
- `dart format --output=none --set-exit-if-changed`：10 个编辑文件全部通过（0 changed）。
- `grep` 复查 `lib/models`（排除 codex/featured_upstreams）：仅剩上表保留项与 `package:baocode`。
