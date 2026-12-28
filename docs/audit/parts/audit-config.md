# 审计分片：config + i18n

- 范围：lib/src/config/**、lib/src/i18n/**（含各自 README.md；排除依赖目录、构建产物、生成代码）
- 审计人：audit-config
- 日期：2026-12-28

## 模块概况

- 文件数与总行数：6 个文件（4 个 Dart + 2 个 README），总 909 行；有效代码行（去空行与整行注释）：`settings.dart` 454、`mcp_config.dart` 101、`credentials.dart` 44、`i18n.dart` 210（命令：`wc -l` + `awk 'NF' $f | grep -vE "^\s*//" | wc -l`）。
- 入口/公开导出（从 lib/one_t_code.dart 导出）：`credentials.dart`、`mcp_config.dart`、`settings.dart`（`lib/one_t_code.dart:7-9`）、`i18n.dart`（`lib/one_t_code.dart:31`）。
  - settings.dart 公开符号 6 个：`ModelOverride`、`ProviderConfig`、`HookConfig`、`McpServerConfig`、`PricingConfig`、`Settings`。
  - mcp_config.dart 公开符号 6 个：`projectMcpDirName`、`projectMcpFileName`、`McpConfigLoadResult`、`mcpServerConfigFromStandardJson`、`parseStandardMcpConfig`、`loadProjectMcpConfig`。
  - credentials.dart 公开符号 1 个：`CredentialStore`。
  - i18n.dart 公开符号 3 个：`I18n`、`tr`、`_messages`（私有表）。
- 依赖的本项目模块（`grep -n "^import" lib/src/config/*.dart lib/src/i18n/*.dart`）：
  - `settings.dart` → `../context/context.dart`、`../core/errors.dart`、`../core/events.dart`、`../core/models.dart`、`../permissions/permissions.dart`
  - `credentials.dart` → `../context/context.dart`（仅 `userDataHome`）
  - `mcp_config.dart` → `settings.dart`（仅 `McpServerConfig`）
  - `i18n.dart` → 仅 `dart:io`
- 反向引用（`grep -rnE "config/(settings|credentials|mcp_config)\.dart|i18n/i18n\.dart" --include=*.dart .`）：config 被 `bin/1t.dart`、`app/bootstrap.dart`、`app/onboarding.dart`、`engine/engine.dart`、`extensions/hooks.dart`、`headless/exec.dart`、`headless/plain.dart`、`mcp/client.dart`、`providers/registry.dart` 引用；i18n 仅被 `tui/app.dart`、`tui/modal.dart`、`tui/sidebar.dart`、`tui/thinking_overlay.dart` 引用。

## 1. 死代码候选

| # | 文件:行号 / 符号 | 类型 | 置信度（可删/待确认/不可删） | 证据（全局搜索命令与结论） | 建议动作 | 优先级（P0/P1/P2/无） |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `lib/src/i18n/i18n.dart:212-216` `mode.default.name` / `mode.acceptEdits.name` / `mode.auto.name` / `mode.plan.name` / `mode.bypassPermissions.name`（5 个 key） | 未使用 i18n key | 可删 | `grep -rhoE "tr\(\s*'[^']+'" --include=*.dart lib test bin tool` 得到 85 个字面 key，与 101 个定义 key 求差（`comm -23`）后，唯一动态拼接的 mode 键是 `app.dart:1219 tr('mode.${m.label}.desc')`，`.name` 从未被 `tr` 读取；全局 `grep -rn "mode\.\$\|\.name')" --include=*.dart lib test` 只命中 `.desc`。且 `PermissionMode.displayName`（`lib/src/core/events.dart:16-22`）硬编码中文，功能上已覆盖这 5 个 key | 删除这 5 条 key，或让 `displayName` 改走 `tr('mode.${label}.name')` 以消除重复文案 | P1 |
| 2 | `lib/src/i18n/i18n.dart:196-199` `thinking.switched` | 未使用 i18n key | 可删 | `grep -rn "thinking.switched" --include=*.dart lib test` 仅命中定义处 i18n.dart:196；`app.dart:1249`/`1459` 实际使用 `thinking.toast` | 删除 | P1 |
| 3 | `lib/src/config/credentials.dart:32` `CredentialStore.has`、`:39` `CredentialStore.remove` | 生产代码未调用（仅测试） | 待确认 | `grep -rn "\.has(\|\.remove(" --include=*.dart lib test bin tool` 中与凭据相关的仅 `test/onboarding_test.dart:33 store.has(...)`、`:37 store.remove(...)`；`onboarding.dart:128-142` 只用 `get`/`save`/`path`。属于导出库 API 但生产无入口 | 保留（公开库 API）或标注 `@visibleForTesting`；若要精简可移入测试辅助 | P2 |
| 4 | `lib/src/config/settings.dart:157-167` `McpServerConfig.toJson` | 无调用者 | 待确认 | `grep -rn "toJson" --include=*.dart lib bin test tool` 全部结果中无 `McpServerConfig` 实例调用（`mcp/oauth.dart:30` 为 OAuthToken 自身 `toJson`；`bootstrap.dart:117` 仅合并 map 不序列化） | 保留为对称 API 或删除；若保留建议补单测 | P2 |
| 5 | `lib/src/config/mcp_config.dart:18` `mcpServerConfigFromStandardJson` | 仅模块内使用 | 待确认 | `grep -rn "mcpServerConfigFromStandardJson" lib bin test tool` 仅 mcp_config.dart:18 定义与 :77 自调用；`test/subsystems_test.dart` 仅测 `parseStandardMcpConfig` | 改为私有 `_mcpServerConfigFromStandardJson` 缩小公开面（或保留导出并补测试） | P2 |
| 6 | `lib/src/config/mcp_config.dart:7` `projectMcpDirName` | 仅模块内使用 | 待确认 | `grep -rn "projectMcpDirName" lib bin test tool` 仅定义 :7 与 :97 自用；`projectMcpFileName` 被 `bootstrap.dart:115` 引用 | 保持现状或私有化；属于无害常量 | P2（低） |
| 7 | `lib/src/config/settings.dart:342` 注释"旧配置里的 maxTokens 已废弃…静默忽略" | 注释与行为矛盾（死分支/假注释） | 待确认 | `known` 集合（settings.dart:330-334）不含 `maxTokens`，因此旧配置会走 :336-338 打印"未知字段 maxTokens（已忽略）"警告，并非静默 | 将 `maxTokens` 加入已知列表（或删除误导注释） | P2 |
| 8 | `lib/src/config/settings.dart:171-181` `PricingConfig` / `Settings.pricing` / `Settings.costOf` | 使用面极窄 | 不可删 | `grep -rn "pricing" lib bin test tool`：仅 `engine.dart:401 options.settings.costOf(...)`、`tool/bench/run.dart:204` 构造、`settings.dart` 内部读取 JSON；`grep -rn "PricingConfig"` 仅定义与 run.dart:204。功能有效但主要由 bench 触发 | 无需删除；README 未提及 pricing，可补文档 | 无 |

补充：i18n 中英文 key 一一对应核查——`grep -c "'zh':" lib/src/i18n/i18n.dart` = 101，`grep -c "'en':"` = 101，条目标题行 `grep -oE "^  '[^']+':"` = 101，数量一致；所有使用中的字面 key 均有定义（`comm -13` 差集为空，除测试故意用的 `no.such.key` 与 4 个动态拼接 `${...label}` 表达式），动态 key 族 `mode.<5种>.desc`、`thinking.desc.<off/low/medium/high/max>`、`thinking.level.<5种>` 均与 `PermissionMode.label` / `ThinkingLevel.label` 取值吻合。

## 2. 复杂代码与八类模式命中

| # | 位置（文件:起止行） | 指标 | 实测数值 | 模式（多余抽象/绕路逻辑/布尔开关/隐式状态/过度泛化/重复实现/死分支/命名背离） | 重构建议 | 优先级 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `lib/src/config/settings.dart:1-490` | 有效代码行 | 454（去空行/注释后；总 490 行，空行 28、整行注释 8） | 超文件阈值 400 | 拆出配置模型类（ModelOverride/ProviderConfig/HookConfig/McpServerConfig/PricingConfig → `config_models.dart`）与 `SettingsLoader`（load/saveUserSettings/persistRuleToProject） | P1 |
| 2 | `lib/src/config/settings.dart:287-439` `Settings.load` | 函数长度 / 嵌套深度 / 参数 | 153 行；最大嵌套 7 层（:366 for → :368 if → :369 for，另 :377-382 for→if→:381 map 回调）；参数 3 | 绕路逻辑 + 隐式状态（20+ 个局部可变变量逐字段赋值） | 抽出 `_applyJsonLayer(SettingsBuilder, Map, source)` 与 `_parsePermissions/_parseHooks/_parseProviders` 小函数；将 `known` 集合提为 `static const`；目标每函数 ≤50 行、嵌套 ≤3 | P1 |
| 3 | `lib/src/config/settings.dart:393` `final pj = (j['providers'] as Map?)` | 命名背离 | 与 :289 `final pj = projectDataHome(cwd)` 同名遮蔽 | 命名背离（隐式状态混淆） | 重命名为 `providersJson` / `projectProviders` | P2 |
| 4 | `lib/src/config/settings.dart:253-284` `Settings.copyWith` | 参数个数 | 7 个参数（provider/model/baseUrl/apiKeyEnv/maxTurns/permissionMode/sandbox） | 布尔开关（sandbox 为开关）+ 超参数阈值 | 拆分为 `withProvider`/`withModel` 或接受 nullable 覆盖对象；至少收敛到 ≤4 参 | P2 |
| 5 | `lib/src/config/mcp_config.dart:41-93` `parseStandardMcpConfig` | 函数长度 / 嵌套深度 | 53 行（超 50）；forEach→if 嵌套 3–4 层 | 重复校验（disabled 在 :76 与 :20 双重判断） | 将单服务器解析抽为 `_parseServerEntry(name, value)` 返回 record；≤30 行 | P2 |
| 6 | `lib/src/config/mcp_config.dart:26-37` 手工逐字段重建 `McpServerConfig` | 重复实现 | 9 个字段与 `McpServerConfig` 构造器一一抄写 | 重复实现 + 多余抽象（`McpServerConfig` 缺 `copyWith`） | 给 `McpServerConfig` 加 `copyWith({type})` 或把类型规范化收敛进 `fromJson`（注意与标准配置差异） | P2 |
| 7 | `lib/src/config/mcp_config.dart:10-15` `McpConfigLoadResult` 与 :41 `parseStandardMcpConfig` 返回 record | 重复实现 | 两套结果载体（class 用于对外，record 用于内部） | 多余抽象 | 统一为 record typedef 或复用 `McpConfigLoadResult`（path 可选） | P2 |
| 8 | `lib/src/config/settings.dart:48-108` `ProviderConfig` / :122-168 `McpServerConfig` 构造器 | 参数个数 | 各 9 个具名参数 | 过度泛化（数据类字段多，具名参数可接受） | 属数据模型可接受；仅记录，不建议拆分 | 无 |
| 9 | `lib/src/i18n/i18n.dart:7` `static String? _override` | 隐式状态 | 全局可变静态变量，仅测试通过 `setOverride` 修改 | 隐式状态 | 可接受（测试切换语言）；建议在文档注明非线程安全/仅测试用 | P2（低） |
| 10 | `lib/src/core/events.dart:16-31` 硬编码 `PermissionMode.displayName/description` 与 i18n `mode.*.name/.desc` 并存 | 重复实现 | 两处维护同一套中文文案（5 模式 × 2 字段） | 重复实现（跨模块，i18n 侧 5 个 key 因此死掉） | 让 `displayName` 走 `tr('mode.${label}.name')`，`description` 走 `tr('mode.${label}.desc')`（i18n 属本分片，events 属 core 分片需协调） | P1 |
| 11 | `lib/src/config/settings.dart:330-339` `known` 集合在文件循环内每次重建 | 绕路逻辑 | 每层配置文件重复构造同一 Set | 绕路逻辑（轻微） | 提为 `static const Set<String> _knownFields` | P2（低） |
| 12 | `lib/src/config/settings.dart:437` `s.copyWith(model: s.effectiveModel)` | 绕路逻辑 | 构造后再 copyWith 一次仅回填 model | 绕路逻辑 | 构造前直接 `model: model.isNotEmpty ? model : ...` 或在构造后一次完成 | P2（低） |

阈值核查小结（小型项目档位）：文件 ≤400 → `settings.dart` 454 超标；函数 ≤50 → `Settings.load` 153、`parseStandardMcpConfig` 53 超标；参数 ≤4 → `Settings.copyWith` 7 超标（数据类 9 参构造器为具名字段，记为无）；嵌套 ≤3 → `Settings.load` 7 超标；文件内导入 ≤30、导出符号 ≤15 均满足（settings 7 导入/6 导出）。

## 3. 循环依赖与边界违规

| # | 依赖链 / 违规导入 | 说明 | 修复方案 |
| --- | --- | --- | --- |
| 1 | config → context / permissions / core；无反向边 | 核查 `grep -n "^import" lib/src/context/context.dart lib/src/permissions/permissions.dart lib/src/core/*.dart`：context 仅依赖 core 与自身子文件；permissions 仅依赖 core；core 仅依赖 core。i18n 仅依赖 `dart:io`。**本分片无循环依赖** | 无需修复 |
| 2 | `lib/src/config/settings.dart:4` 依赖 `context/context.dart`、:8 依赖 `permissions/permissions.dart` | 配置层依赖业务层（context/permissions），而 context 目前未依赖 config，暂时无环；但若未来 context 需要读取配置会形成环。路径 home 解析工具（`userDataHome`/`projectDataHome`）放在 context 中属于层次倒置 | 将 `userDataHome`/`projectDataHome` 下沉到 `core/paths.dart`（或 config 内），让 config 只依赖 core |
| 3 | `lib/src/i18n/i18n.dart` 仅被 tui 引用，但 `headless/plain.dart`、`bin/1t.dart` 的 CLI 输出全部硬编码中文（：95/106 等） | 边界不一致：i18n 层未覆盖 CLI/headless 输出，出现两套本地化策略（非违规循环，但属边界割裂） | 后续统一由 `tr`/显式语言参数输出，当前记录不阻塞 |

## 4. 未核查项

- 未实际运行 `dart analyze` / `dart test` 验证动态拼接 key（`mode.${...}.desc`、`thinking.desc.${...}`）在运行期的全部取值覆盖，仅以 `lib/src/core/events.dart:5-31` 与 `lib/src/core/thinking.dart:9-15` 源码枚举核对。
- 未审计 `docs/audit/parts/audit-config-repo.md` 既有分片内容是否与本片重叠（非本人所有文件）。

## 5. 分片结论

- P0：0 项；P1：5 项（死代码 2 + 复杂度/重复 3）；P2：13 项（死代码 5 + 复杂度 8，其中低优先级 4 项）
- 关键位置：
  - P1：`lib/src/i18n/i18n.dart:212-216`（5 个未用 `mode.*.name` key）、`lib/src/i18n/i18n.dart:196-199`（未用 `thinking.switched`）、`lib/src/config/settings.dart:287-439`（`Settings.load` 153 行/嵌套 7 层 + 文件 454 有效行）、`lib/src/core/events.dart:16-31` 与 i18n `mode.*` 文案重复维护（跨分片协调）。
  - P2：`lib/src/config/settings.dart:253-284`（copyWith 7 参）、`:342`（maxTokens 注释与警告矛盾）、`:393`（`pj` 遮蔽）、`:330-339`/`:437` 轻微绕路；`lib/src/config/mcp_config.dart:41-93`（53 行）、`:26-37`（手工重建 McpServerConfig）、`:10-15`（结果载体重复）；`credentials.dart:32,39` 与 `settings.dart:157` 无生产调用者（保留公开 API）；`settings.dart:4,8` 层次倒置建议路径下沉到 core。
