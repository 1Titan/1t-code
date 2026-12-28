# Step tests-packages：packages/** 测试与包内可见品牌字符串 → 1t-code

范围：`packages/` 下除 `bao_remote`（t1-datadir / t2-remaining-urls 锁）与 `one_t_engine`（新包）之外的所有包。`packages/bao_agent/**` 由 t2-net-ua-brand 持锁并已同步（本代理通过看板协调，未直接编辑）。

## 改动清单（本代理直接编辑：11 文件）

| 文件 | 改动 |
| --- | --- |
| `packages/bao_websearch/lib/src/federation.dart:37` | 默认 User-Agent `Mozilla/5.0 (compatible; BaoCode/1.0; +https://baocode.dev)` → `Mozilla/5.0 (compatible; 1t-code/1.0)`（与 bao_agent web_tools 新 UA 一致，去掉上游外链域名） |
| `packages/bao_websearch/NOTICE.md:25` | "The user agent is BaoCode's." → "1t-code's" |
| `packages/bao_websearch/test/federation_test.dart` | 新增断言：`WebSearch.defaultUserAgent` 含 `1t-code/1.0` 且不含 `BaoCode`（不弱化任何既有断言） |
| `packages/bao_screen/test/protocol_test.dart:268` | Unicode 文本夹具 `'Hello, BaoCode!'` → `'Hello, 1t-code!'`（往返断言不变） |
| `packages/bao_screen/lib/bao_screen.dart:2`、`pubspec.yaml:4` | 文档/描述 `for BaoCode` → `for 1t-code` |
| `packages/bao_markdown/test/md_preview_layout_test.dart:19,38` | HTML 注释夹具 `Written by BaoCode` → `Written by 1t-code`（与 lib/usage stashed marker 新品牌一致；隐藏注释断言不变） |
| `packages/bao_iroh/lib/bao_iroh.dart:1`、`pubspec.yaml:3` | 文档/描述 `BaoCode's` → `1t-code's` |
| `packages/bao_link/lib/bao_link.dart:1`、`pubspec.yaml:3-5` | 文档/描述 `BaoCode('s)` → `1t-code('s)` |

## bao_agent 测试（经 t2-net-ua-brand 持锁同步，已确认）

- `test/units/utils_test.dart:504-525`：测试名 `1t-code Bash`；bash.exe 路径夹具改为新数据目录 `C:\Users\me\.1t-code\tools\bash-exe\bash.exe`（对齐 step-datadir）。
- `test/units/utils_test.dart:701-705`：attribution 夹具 `Co-Authored-By: 1t-code` / `Generated with 1t-code`。
- `test/cli/agent_cli_test.dart:52`、`test/engine/file_tools_test.dart:13`：注释品牌 → 1t-code；'baocode' MCP SDK server 名保留为标识符夹具。
- `test/engine/request_test.dart:196,218`：身份行断言已由 t2-net-ua-brand 同步为 `built into 1t-code.`。
- 包内 lib 可见品牌已由 t2-net-ua-brand 改完（UA/clientInfo/client_name/产品名/错误文案/1t-code Bash 提示/署名）。

## 保留的 BaoCode / baocode 引用及理由

- `bao_link`：`_baocode._tcp`（Bonjour 服务类型）、`baocode-safety-v2`（安全码派生标签）、`baocode/link/2`（iroh ALPN）、`baocode://`（配对 URI scheme）、`defaultLinkRelays`（`relay-*.baocode.dev`）——协议/配对兼容与默认中继服务常量（同 step-build-identity 保留 URL scheme/Bonjour 的理由）；`test/pairing_test.dart` 相关断言同步保留。
- `bao_screen`：MethodChannel 名 `dev.baocode.bao_screen/*` 与 pubspec 插件包名 `dev.baocode.bao_screen`——平台侧协议标识，改了会与原生侧断开。
- `bao_agent`（lib 内部常量）：`CLAUDE_CODE_ENTRYPOINT='baocode-dart'`、`session_store.dart agentVersion='baocode-agent-1.0'`、`.baocode-mcp-oauth.json` 文件名、`BAOCODE_*` 环境变量（`BAOCODE_BASH`/`BAOCODE_SHELL`/`BAOCODE_RIPGREP`/`BAOCODE_CLAUDE_DATA_PATH`/`BAOCODE_FIRST_PARTY_API`）——数据/协议/环境变量名，保留兼容。
- `bao_iroh/test/iroh_test.dart:10` `alpn = 'baocode/test/1'`——测试自用 ALPN 夹具，非产品品牌。
- `bao_editor/test/.../color_registry_test.dart` `'baocode.test'` / `'baocode.missing'`——测试自造颜色 id，非产品品牌；`bao_editor` 其余仅为注释/HANDOFF/PARITY/PORTING 文档。
- `bao_editor`/`bao_xterm`/`bao_pty`/`bao_conpty`/`bao_sampler`：无用户可见品牌字符串（HANDOFF/PARITY 开发交接文档中 BaoCode/TERM_PROGRAM=baocode 等属内部说明，未改）。
- `bao_link/test/iroh_link_test.dart` `BAOCODE_RELAY`/`baocode-relay`——外部中继守护进程名与环境变量，保留。

## 测试结果（定向，按要求只跑相关测试）

- `packages/bao_websearch`: `flutter test test/federation_test.dart` → 7 通过（含新增 UA 断言）。
- `packages/bao_screen`: `flutter test test/protocol_test.dart` → 15 通过。
- `packages/bao_markdown`: `flutter test test/md_preview_layout_test.dart` → 2 通过。
- `packages/bao_agent`（t2-net-ua-brand 报告）：`agent_cli_test` 通过；`utils_test` 有 3 条与本次品牌无关的既有失败（Windows 路径分隔符 / 宿主 `~/.claude` 环境）。

## 后续同步：relays 置空（t2-remaining-urls 通知）

- `packages/bao_link/lib/src/relays.dart` 现为 `defaultLinkRelays = []`、`retiredLinkRelays = {}`（不再使用上游 `relay-*.baocode.dev`）。
- 本代理同步 `packages/bao_link/test/pairing_test.dart`：offer 夹具 relay → `https://relay.example.com/`；断言改为 `defaultLinkRelays` 为空、`retiredLinkRelays` 为空、`linkRelays()` 为空、自定义 relay 去重/校验、`filterActiveRelays` 对旧 URL 原样保留。`flutter test test/pairing_test.dart` → 10 通过。
- 根 `test/` 已由 t2-tests-misc 适配（t2-remaining-urls 确认）：`test/link/link_host_test.dart` 改用自定义 relay/空默认值，`test/settings/mobile_page_test.dart` 改用可选 `pageUrl` 等注入，`test/channel/channel_setup_test.dart` 改用可选 `pageUrl/zhPageUrl/lookUpBase`。
- `bao_link/test/iroh_link_test.dart` 的 `BAOCODE_RELAY`/`baocode-relay` 为外部中继守护进程夹具，保留。
- `bao_markdown` 等包的 HANDOFF/PARITY/PORTING 文档未改写（开发交接资料）。
