# 技术债与门禁豁免登记

> 规范：`.claude/skills/modern-2026/quality/100k-quality-spec.md`（第 8 节技术债登记、第 12 节豁免流程）；模板：`.claude/skills/modern-2026/quality/templates/tech-debt.md`。
> 首次登记：2026-12-28；审计报告：`docs/audit-report.md`。ID 单调递增、关闭后不复用；状态只能取 `open` → `done` 或 `expired`。

## 填写与流转规则

- 何时必须改：任何被延后的 `TODO`，或任何绕过 lint / 类型 / 覆盖率 / 规模阈值的豁免，必须在同一 PR 中追加一行；无记录的 `TODO` 或豁免视为违规。
- ID 单调递增、关闭后不复用：技术债用 `TD-NNN`，门禁豁免用 `EX-NNN`。
- 状态只能取：技术债 `open` → `done` 或 `expired`；豁免 `active` → `revoked` 或 `expired`。关闭时只改状态，保留原行、原内容和登记日期。
- 每条记录必须同时有负责人和到期日期；`open` / `active` 行不得留空或保留占位符。到期前必须完成偿还，或由负责人重新评审后更新偿还计划与到期日期；过期未处理改为 `expired`。
- 表格每行保持 9 列（以 `|` 分隔），列顺序与表头一致。优先级写入“内容”列前缀（`[P2]` / `[P1-待确认]`）。

## 技术债

| ID | 位置 | 内容 | 影响 | 偿还计划 | 到期日期 | 负责人 | 状态 | 登记日期 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| TD-001 | `lib/src/core/state.dart:237` | [P2] 删除无引用顶层函数 `prettyJson` | 死代码增加维护面，无功能影响 | 删除函数；复跑 `dart analyze`、`dart test test/core_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-002 | `lib/src/core/redact.dart:44-47` | [P2] 删除无引用 `Redact.applyMap` | 死代码增加维护面 | 删除方法；复跑 `dart test test/features_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-003 | `lib/src/core/models.dart:178` | [P2] 删除无引用 `CancelToken.whenCancelled` 及 `_cancelled` Completer | 死代码与冗余字段 | 删除 getter 与 Completer；复跑 `dart analyze`、`dart test` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-004 | `lib/src/core/errors.dart:43-71` | [P2] 确认 `ToolError`/`PermissionDeniedError`/`SandboxUnavailableError` 是否作为公开 API 保留 | 库 API 面冗余或破坏兼容 | 与维护者确认外部消费者；无则删除并更新导出，有则加测试/文档 | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-005 | `lib/src/acp/acp_server.dart:51` | [P2] 删除未使用参数 `notify` 及调用处传参 | 死参数误导调用 | 删除参数；复跑 `dart test test/acp_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-006 | `lib/src/acp/acp_server.dart:48` | [P2] 简化 `run()` 恒 null 的 `error` 字段 | 返回类型含无意义字段 | 改 `Future<int>` 或补注释；复跑 `dart test test/acp_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-007 | `lib/src/acp/acp_server.dart:18` | [P2] 内联 `_sink` 或改为可注入输出 | 无可测试注入缝 | 内联 `stdout` 或构造注入；复跑 `dart test test/acp_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-008 | `lib/src/app/bootstrap.dart:208-219` | [P2] 确认并处理零引用 `currentGitBranch()` | 公开 API 冗余 | 确认外部使用；无则删除并清理未用 import | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-009 | `lib/src/app/bootstrap.dart:57` | [P2] 确认 `bootstrap()` 的 `sessionId` 参数用途 | 公共签名冗余 | 无嵌入式用途则删除并保留 `SessionStore.create` 可选参数 | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-010 | `lib/src/app/bootstrap.dart:64` | [P2] 确认 `bootstrap()` 的 `worktreesRootOverride` 参数用途 | 公共签名冗余 | 无用途则删除参数及透传 | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-011 | `lib/src/app/onboarding.dart:153` | [P2] 简化恒等三元 `provider == 'openai-compatible' ? ... : provider` | 冗余表达式 | 改 `'type': provider`；复跑 `dart test test/onboarding_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-012 | `lib/src/headless/exec.dart:47-48` | [P2] 删除被 `modeOverride` 恒覆盖的 `copyWith` | 绕路逻辑 | 删除该行；复跑 `dart test test/headless_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-013 | `lib/src/config/credentials.dart:32,39` | [P2] `CredentialStore.has/remove` 仅测试使用 | 公共 API 面偏大 | 保留并标 `@visibleForTesting` 或移入测试辅助；复跑 `dart test test/onboarding_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-014 | `lib/src/config/settings.dart:157-167` | [P2] `McpServerConfig.toJson` 无调用 | 未测试的对称 API | 补单测或删除；复跑 `dart test test/context_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-015 | `lib/src/config/mcp_config.dart:18` | [P2] `mcpServerConfigFromStandardJson` 仅模块内使用 | 公开面冗余 | 改私有或补测试；复跑 `dart analyze` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-016 | `lib/src/config/mcp_config.dart:7` | [P2] `projectMcpDirName` 仅模块内使用 | 公开面冗余 | 私有化或保留；复跑 `dart analyze` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-017 | `lib/src/config/settings.dart:342` | [P2] maxTokens 注释“静默忽略”与实际警告矛盾 | 文档误导维护者 | 将 `maxTokens` 加入已知字段或修正注释 | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-018 | `lib/src/context/context.dart:22` | [P2] 删除无读取的 `dataHomeOverride` getter | 死代码 | 删除 getter，测试改断言 `stateHome`；复跑 `dart test test/context_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-019 | `lib/src/context/project_rules.dart:3,6` | [P2] 确认 `ProjectRule.id` 只写不读字段 | 死字段 | 无按 id 替换需求则删除字段与构造参数 | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-020 | `lib/src/context/memory.dart:21,33` | [P2] 确认 `TurnMemoryInput.sessionId` 只写不读 | 死字段 | 无会话区分需求则删除字段及调用方传参 | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-021 | `lib/src/context/context.dart:14,41` | [P2] `homeDir`/`projectDataDirName` 仅模块内使用 | 公开面冗余 | 改私有或从桶导出隐藏；复跑 `dart analyze` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-022 | `lib/src/context/{context,memory,project_rules}.dart` | [P2] context 12 个仅内部使用的导出符号收窄公开面 | 公共 API 契约过宽 | 用 `show` 白名单收窄 `lib/one_t_code.dart` 导出；复跑 `dart analyze` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-023 | `lib/src/engine/engine.dart:73,97,99` | [P2] 删除无读取的 `initialRules` 字段与 getter | 死字段 | 删除字段、初始化项与 getter；复跑 `dart test test/engine_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-024 | `lib/src/engine/engine.dart:142-143` | [P2] 删除无调用的 `Engine.outputStyle` getter | 死代码 | 删除 getter；复跑 `dart test` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-025 | `lib/src/engine/engine.dart:153` | [P2] 删除无调用的 `Engine.settings` getter | 死代码 | 删除 getter；复跑 `dart test` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-026 | `lib/src/engine/engine.dart:117,134,728,964` | [P2] 确认 `Engine.background` 公开字段仅内部使用 | 公开字段泄漏 | 改名私有 `_background` 或确认对外用途 | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-027 | `lib/src/engine/engine.dart:888,935` | [P2] 删除永不递增的 `counter` Map | 死状态与恒 1 结果 | 删除 map，id 改 `'sub-${c.id}'`；复跑 `dart test test/engine_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-028 | `lib/src/engine/engine.dart:500` | [P2] 删除恒假子条件 `messages.length <= 4` | 死分支 | 简化为 `if (res.summary.trim().isEmpty) return;` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-029 | `lib/src/engine/engine.dart:70-72,458` | [P1-待确认] `onTurnComplete` 返回值被丢弃，与注释承诺不符 | 记忆更新提示可能永不展示 | 确认产品意图；选择发出 info 事件或改回调为 `Future<void>` 并修注释，补测试 | 2027-03-31 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-030 | `lib/src/engine/engine.dart:773-779` | [P2] 合并两个无效果 catch | 冗余代码 | 合并为单 catch；复跑 `dart test test/engine_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-031 | `lib/src/engine/engine.dart:533,542` | [P2] 统一取消路径 `_ModelResult` 字段与用量输出 | 取消时用量统计不一致 | 去掉多余字段或统一 `turnUsage.toJson()`，补取消场景测试 | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-032 | `lib/src/engine/engine.dart:152` | [P2] 删除 `isRunning` 中不可达 `?? true` | 冗余空安全分支 | 改局部变量判空；复跑 `dart analyze` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-033 | `bin/1t.dart:77` | [P2] 移除未消费的 CLI 值选项 `session-id` 或接线 | 选项被静默丢弃 | 删除声明或接入会话创建；复跑 `dart analyze bin` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-034 | `bin/1t.dart:79` | [P2] 移除未消费的 CLI 开关 `allow-private-fetch` 或接线 | 选项被静默丢弃 | 删除或接到 `Settings.copyWith` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-035 | `bin/1t.dart:2` | [P2] 确认并删除可能冗余的 `dart:async` 导入 | 冗余导入 | 删除后跑 `dart analyze bin` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-036 | `bin/1t.dart:22` | [P2] 收敛公开顶层常量 `version` | 暴露面不一致 | 改私有 `_version` 或直接用 `appVersion` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-037 | `tool/package/make_icon.dart:211` | [P2] `encodeIconPng` 公开但参数类型私有 | 不可外部调用的假公开符号 | 改名 `_encodeIconPng`；复跑 `dart analyze tool` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-038 | `tool/bench/compare.dart`、`tool/bench/run.dart` | [P2] 工具脚本内部符号公开命名 | 公开面冗余 | 私有化脚本内部符号；复跑 `dart analyze tool` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-039 | `bin/1t.dart:192-193` | [P2] 处理不可达 `default:` 分支 | 死分支 | 删除或保留并注明防御性 | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-040 | `lib/src/extensions/plugins.dart:15-16,25-26,86-87` | [P2] 确认 `PluginInfo.hasHooks/hasMcp` 是否展示或删除 | 未消费字段 | 在插件列表展示或删除字段与赋值 | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-041 | `lib/src/extensions/hooks.dart:24` | [P2] 确认 `HookEvents.notification` 是否触发或删除 | 未触发事件常量误导插件作者 | 补触发点或在 README 标明未启用，或删除常量 | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-042 | `lib/src/extensions/commands.dart:6-16` | [P2] `CustomCommand.name/description/source` 未读 | 未用模型字段 | 删除未读字段或用于 `/help` 展示 | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-043 | `lib/src/extensions/commands.dart:35,42,100` | [P2] `AgentDef.source` 未读 | 未用模型字段 | 删除或用于 `/agents` 展示来源 | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-044 | `lib/src/extensions/hooks.dart:33` | [P2] 删除单行转发 `_hooksFor` | 多余抽象 | 删除并直接调用 `settings.hooksFor` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-045 | `lib/src/extensions/commands.dart:128-132`、`output_styles.dart:30-31` | [P2] 合并重复空 catch、去掉冗余大小写分支 | 冗余代码 | 合并 `on Object` 与简化正则；复跑 `dart test test/context_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-046 | `lib/src/mcp/client.dart:418,428` | [P2] 确认 `McpManager.clientFactory` 测试注入点是否保留 | 公开可变静态字段无使用 | 确认后删除或补注入测试并注释 | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-047 | `lib/src/permissions/permissions.dart:164,172` | [P2] 删除死字段 `extraDangerCheck` | 死字段/死参数 | 删除字段与构造参数；复跑 `dart test test/permissions_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-048 | `lib/src/permissions/permissions.dart:16-17` | [P2] 确认 `isAllowed/isDenied` 去留 | 公开 API 冗余 | 删除或让 engine 统一使用；复跑 `dart test test/permissions_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-049 | `lib/src/orchestrator/orchestrator.dart:74,384-387` | [P2] 删除永空 `_disposers` 字段与循环 | 死代码 | 删除字段与 dispose 循环；复跑 `dart test test/orchestrator_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-050 | `lib/src/permissions/permissions.dart:163,175` | [P2] 确认未使用的 `resolve` 注入参数 | 未用注入缝 | 无计划则删除参数与字段 | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-051 | `lib/src/orchestrator/orchestrator.dart:66,80` | [P2] 标注 `_providerFactory` 仅测试使用 | 生产公开面混入测试缝 | 保留并加注释或构造注入；复跑 `dart test test/orchestrator_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-052 | `lib/src/permissions/permissions.dart:45-51` | [P2] 确认 `PermissionRule.fromJson` 是否保留为公开 API | 仅测试引用的公开符号 | 保留并补测试或降级 | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-053 | `lib/src/permissions/permissions.dart:71` | [P2] 确认 `globToRegExp(caseSensitive)` 对外选项 | 未使用参数 | 保留并注明对外选项或删除参数 | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-054 | `lib/src/orchestrator/orchestrator.dart:369` | [P2] 确认 `cancelAll` 公开性 | 仅内部调用的公开方法 | 改私有或保留对外取消接口 | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-055 | `lib/src/providers/http_support.dart:9-13` | [P2] 删除未使用类 `HttpResponseHandle` | 死代码 | 删除类；复跑 `dart test test/providers_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-056 | `lib/src/providers/model_catalog.dart:135` | [P2] 确认 `modelCatalogSize` 去留 | 未用公开 getter | 删除或补测试断言；复跑 `dart test` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-057 | `lib/src/providers/anthropic.dart:160-164` | [P2] 删除空 if 分支 | 死分支 | 删除空 if 与闭包；复跑 `dart test test/providers_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-058 | `lib/src/providers/anthropic.dart:105-119` | [P2] 删除永假 `prev is String` 分支 | 死分支与误导注释 | 删除分支；复跑 `dart test test/providers_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-059 | `lib/src/sessions/store.dart:132` | [P2] 删除无引用 `legacyProjectsRoot` | 死代码 | 删除或补齐迁移提示调用；复跑 `dart test test/sessions_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-060 | `lib/src/sessions/store.dart:119` | [P2] 删除无引用 `snapshotsDir` | 死代码 | 删除 getter；复跑 `dart test test/sessions_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-061 | `lib/src/sessions/search_index.dart:52` | [P2] 删除无引用 `sessionCount` | 死代码 | 删除 getter；复跑 `dart test test/sessions_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-062 | `lib/src/sessions/store.dart:355` | [P2] 确认 `restoreCheckpoint` 公开性 | 仅内部调用的公开导出方法 | 降私有或确认公共 API 并补测试 | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-063 | `lib/src/sessions/store.dart:475` | [P2] 确认 `searchableEventText` 公开性 | 仅内部使用的公开静态方法 | 降私有或补测试 | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-064 | `lib/src/update/release.dart:43,96,123` | [P2] 确认包管理清单生成函数公开性 | 仅内部调用且无单测 | 保留并补单测或降私有；复跑 `dart test test/release_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-065 | `lib/src/sessions/store.dart:31` | [P2] 处理 `SessionMeta.copyWith` 未使用的 `model` 参数 | 死参数 | 移除参数或补模型切换场景；复跑 `dart test test/sessions_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-066 | `lib/src/sessions/search_index.dart:72` | [P2] 删除不可达 `?? {}` | 死分支 | 改 `return acc!;`；复跑 `dart test test/sessions_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-067 | `lib/src/sessions/store.dart:529` | [P2] 删除不可达 `?? meta` 回退 | 死分支 | 删除 `metaById` 回退；复跑 `dart test test/sessions_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-068 | `lib/src/sessions/worktree.dart:41-47` | [P2] 合并三个同体 catch | 重复实现 | 改为单个 `on Object`；复跑 `dart test test/features_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-069 | `lib/src/tools/shell_tool.dart:83,134` | [P2] 删除恒空 `errBuf` 及其拼接 | 死变量 | 删除声明与拼接；复跑 `dart test test/tools_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-070 | `lib/src/tools/precise_edit.dart:74-85` | [P2] 确认 `PreciseEditResult.isError` 去留 | 写入后从不读取 | 删除字段或收窄接口；复跑 `dart test test/subsystems_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-071 | `lib/src/tools/precise_edit.dart:109` | [P2] 确认 `PreciseEditEngine.invalidate` | 无调用方的缓存 API | 让写工具调用失效或删除；复跑 `dart test test/subsystems_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-072 | `lib/src/tools/builtin.dart:10` | [P2] 处理 `buildBuiltinRegistry(preciseEditEngine:)` 生产无人传参 | 公共参数无实际作用 | 删除参数或由 bootstrap 注入共享引擎 | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-073 | `lib/src/tools/shell_tool.dart:14,16,39,41` | [P2] 删除无调用 `shellOverride` | 死字段与分支 | 删除字段/参数与分支；复跑 `dart test test/tools_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-074 | `lib/src/tools/background.dart:53` | [P2] 删除无调用 `BackgroundManager.list()` | 死代码 | 删除方法；复跑 `dart test test/features_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-075 | `lib/src/tools/misc_tools.dart:86-88` | [P2] 确认 `TaskTool` 深度上限分支不可达 | 死分支与误导文案 | 透传真实 depth 或删除分支；复跑 `dart test test/engine_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-076 | `lib/src/tools/shell_tool.dart:101-107` | [P2] 修复 stderr 单块超限未置 `truncatedErr` | 输出截断标记不准确 | 复用限长读取助手统一标志；复跑 `dart test test/tools_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-077 | `lib/src/tui/input_editor.dart:16` | [P2] 删除无引用 `undoDepth` | 死代码 | 删除 getter；复跑 `dart test test/extras_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-078 | `lib/src/tui/screen.dart:9` | [P2] 删除无引用 `Ansi.inverse` | 死代码 | 删除常量；复跑 `dart test test/tui_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-079 | `lib/src/tui/screen.dart:62` | [P2] 删除无调用 `Theme.warn` | 死代码 | 删除方法或补单测；复跑 `dart test test/tui_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-080 | `lib/src/tui/screen.dart:98-106` | [P2] 删除或委托 `Screen.renderFull` | 与 FrameRenderer 重叠的重绘逻辑 | 删除或委托 FrameRenderer；复跑 `dart test test/tui_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-081 | `lib/src/tui/terminal.dart:40` | [P2] 删除无外部调用 `Terminal.colorSupported` | 死代码 | 删除 getter；复跑 `dart test test/tui_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-082 | `lib/src/tui/sixel.dart:12-16` | [P2] 删除无引用 `RgbaImage.pixelAt` | 死代码 | 删除方法；复跑 `dart test test/oauth_sixel_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-083 | `lib/src/tui/sixel.dart:147` | [P2] 删除未使用参数 `maxColors` 或实现截断 | 死参数与注释不符 | 删除参数或实现量化截断；复跑 `dart test test/oauth_sixel_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-084 | `lib/src/tui/image_protocol.dart:20` | [P2] 删除不可达 kitty 分支 | 死分支 | 删除第 20 行；复跑 `dart test test/features_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-085 | `lib/src/tui/image_protocol.dart:38-54` | [P2] 确认 `loadImageAttachment` 生产复用或测试专用 | 生产/测试逻辑重复 | 生产路径复用或降为测试专用；复跑 `dart test test/features_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-086 | `lib/src/tui/splash.dart:156-158` | [P2] 删除空 if 块 | 死代码 | 删除空 if；复跑 `dart test test/splash_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-087 | `lib/src/tui/diff.dart:157` | [P2] 合并同分支三元 | 冗余表达式 | 合并为单表达式；复跑 `dart test test/redesign_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-088 | `lib/src/tui/modal.dart:106` | [P2] 删除空三元插值 | 冗余表达式 | 删除插值；复跑 `dart test test/interaction_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-089 | `lib/src/tui/width.dart:78` | [P2] 确认冗余宽字符特判 | 边界行为待核 | 改为直接 `runeWidth(cp)` 并补边界测试；复跑 `dart test test/tui_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-090 | `lib/src/tui/app.dart:147,1881` | [P2] 删除从未赋值的 `_mcpStatus` 死分支或接入状态源 | 死字段/死分支 | 删除字段与分支或接入真实状态；复跑 `dart test test/tui_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-091 | `lib/src/tui/app.dart:1552-1554` | [P2] 注册 `/exit` 或删除不可达 case | 死分支 | 二者择一并补测试；复跑 `dart test test/tui_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-092 | `lib/src/tui/transcript.dart:165` | [P2] 确认 `partialToolSummary` 可私有化 | 公开面冗余 | 改 `_partialToolSummary`；复跑 `dart analyze` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-093 | `lib/src/extensions/skill_commands.dart` | [P2] 确认 `SkillCommand` 等是否需要从桶导出 | 整文件外部无引用 | 改 `show` 或不导出，或保留；复跑 `dart analyze` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-094 | `lib/src/tui/win_console.dart` | [P2] 确认 Windows 控制台辅助导出必要性 | 整文件外部无引用 | 收窄导出或保留；复跑 `dart test test/tui_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-095 | `lib/src/**`（95 个导出符号） | [P2] 95 个公开符号在 bin/test/tool 0 命中，评估 API 面 | 公共 API 契约过宽 | 分批用 `show` 收窄导出或补充公开 API 文档/测试；复跑 `dart analyze` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-096 | `lib/one_t_code.dart` | [P2] 确认 3 个未导出源文件（http_support/misc_tools/shell_tool）策略 | 与“新增公共符号必须同步导出”存在张力 | 确认是否有意收敛并写入 AGENTS/README，或补导出 | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-097 | `lib/src/core/logger.dart:21-22` | [P2] 删除不可达 null 检查并收紧类型 | 死分支 | 改 `final String filePath`；复跑 `dart analyze` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-098 | `lib/src/core/logger.dart:15-19` | [P2] 去除二次脱敏 | 重复正则扫描 | 拼接后仅一次 `Redact.apply`；复跑 `dart test test/features_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-099 | `lib/src/core/sha256.dart:4-72` | [P2] 拆分 `sha256Hex` 降低主函数长度 | 函数 69 行 >50 | 抽 `_compressChunk`；复跑 `dart test test/features_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-100 | `lib/src/core/models.dart:6-338` | [P2] 按职责拆分 `models.dart` 25 个导出符号 | 单文件导出超阈值 | 拆 content/tool_spec/provider 并以 barrel 导出；复跑 `dart analyze` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-101 | `lib/src/core/models.dart:247-256,136-141,277-285` | [P2] 收敛数据类构造参数（8/7/5 参） | 参数超阈值、可读性差 | `ThinkingLevel` 改命名参数，大配置分组；复跑 `dart analyze` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-102 | `lib/src/core/state.dart:175-177`、`lib/src/context/context.dart:390`、`lib/src/tui/transcript.dart:214` | [P2] 统一压缩摘要前缀常量 | 三处字面量隐式契约 | 提常量/工厂方法共用；复跑 `dart test` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-103 | `lib/src/core/redact.dart:31-41` | [P2] 简化 `Redact.apply` 自定义组替换 | 绕路逻辑 | 用 `replaceAllMapped` 或分模式处理；复跑 `dart test test/features_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-104 | `lib/src/core/errors.dart:85-89` | [P2] 修正 `asHarnessError` 注释/错误分类 | 命名背离 | 区分 `Error`/`Exception` 或修正注释；复跑 `dart analyze` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-105 | `lib/src/acp/acp_server.dart:109-150` | [P2] 统一 `session/update` 与错误响应 JSON 外壳 | 重复实现 | 抽 `_notifyUpdate` 并复用 `sendError`；复跑 `dart test test/acp_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-106 | `lib/src/acp/acp_server.dart:29` | [P2] 串行化 ACP 请求处理 | 并发竞态风险 | 改 `await for` 或 Future 链；复跑 `dart test test/acp_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-107 | `lib/src/acp/acp_server.dart:55-61` | [P2] 为静默丢弃通知补注释/日志 | 隐式行为 | 保留 JSON-RPC 忽略语义并加注释；复跑 `dart analyze` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-108 | `lib/src/sandbox/sandbox.dart:39-115` | [P2] 拆分 `Sandbox.detect` 77 行函数 | 函数超长、平台分支堆叠 | 拆 `_detectMacOs/_detectLinux/_degraded`；复跑 `dart test test/context_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-109 | `lib/src/sandbox/sandbox.dart:57-63,91-114` | [P2] 抽降级 `SandboxInfo` 工厂 | 4 处重复构造 | `SandboxInfo._degraded` 复用；复跑 `dart analyze` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-110 | `lib/src/sandbox/sandbox.dart:30-33` | [P2] 合并同体 catch | 重复实现 | 改 `on Object`；复跑 `dart analyze` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-111 | `lib/src/sandbox/sandbox.dart:48` | [P2] 补全 macOS profile 反斜杠转义 | 路径含 `\` 时 profile 可能被改写 | 先转义 `\` 再转义 `"`；复跑 `dart test test/context_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-112 | `lib/src/app/bootstrap.dart:145-158` | [P2] 提升 `completeForMemory` 闭包为纯函数 | 隐式耦合 | 提顶层私有函数显式传参；复跑 `dart test test/subsystems_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-113 | `lib/src/app/bootstrap.dart:61` | [P2] 收敛 `loadMcp` 布尔透传 | 布尔开关三层穿透 | 收进 `Settings`/`BootstrapOptions`；复跑 `dart analyze` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-114 | `lib/src/app/onboarding.dart:118-119,152-157` | [P2] 清理无实义别名与重复表达式 | 绕路逻辑 | 内联别名并抽 `_reloadSettings`；复跑 `dart test test/onboarding_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-115 | `lib/src/app/onboarding.dart:177-218` | [P2] 宽度/折行工具去重 | 与 `tui/width.dart` 功能重复 | 纯函数下沉 `core/` 或复用 `tui/width.dart`；复跑 `dart test test/onboarding_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-116 | `lib/src/headless/exec.dart:71-78,83-88` | [P2] 合并 emit 分发并消除 history/listen 竞态 | 重复实现与事件可能漏/重 | 抽 `emit`，先订阅再补发或引擎提供游标流；复跑 `dart test test/headless_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-117 | `lib/src/headless/exec.dart:139` | [P2] 去掉 20ms 魔数等待 | 隐式时序 | 等待完成信号或命名常量注释；复跑 `dart test test/headless_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-118 | `lib/src/headless/plain.dart:44,55-62,82-88` | [P2] 简化 `pendingPermission` 隐式状态 | Map 只增不删、`keys.last` 假设 | 改单个 pending 或队列，非交互不入 Map；复跑 `dart test test/extras_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-119 | `lib/src/headless/exec.dart:177-180`、`plain.dart:149-152` | [P2] 合并重复 `_short` 实现 | 重复实现 | 抽 `headless/common.dart`；复跑 `dart analyze` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-120 | `lib/src/config/settings.dart:393` | [P2] 重命名遮蔽变量 `pj` | 命名背离 | 改 `providersJson`/`projectProviders`；复跑 `dart test test/context_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-121 | `lib/src/config/settings.dart:253-284` | [P2] 收敛 `Settings.copyWith` 7 个参数 | 参数超阈值 | 拆 `withProvider/withModel` 或覆盖对象 ≤4 参；复跑 `dart test test/context_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-122 | `lib/src/config/mcp_config.dart:41-93` | [P2] 拆分 `parseStandardMcpConfig` 53 行/嵌套 | 函数超长、嵌套过深 | 抽 `_parseServerEntry` 返回 record；复跑 `dart test test/subsystems_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-123 | `lib/src/config/mcp_config.dart:26-37` | [P2] 消除 `McpServerConfig` 9 字段手工重建 | 重复实现 | 给 `McpServerConfig` 加 `copyWith({type})` 或收敛进 `fromJson`；复跑 `dart test` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-124 | `lib/src/config/mcp_config.dart:10-15,41` | [P2] 统一结果载体（class 与 record） | 多余抽象 | 统一为 record typedef 或复用 `McpConfigLoadResult`；复跑 `dart analyze` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-125 | `lib/src/i18n/i18n.dart:7` | [P2] 处理全局可变 `_override` | 隐式状态 | 保留并注明仅测试用，或改注入；复跑 `dart test test/subsystems_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-126 | `lib/src/config/settings.dart:330-339` | [P2] `known` 集合提为 `static const` | 轻微绕路逻辑 | 提常量；复跑 `dart analyze` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-127 | `lib/src/config/settings.dart:437` | [P2] 去除构造后 `copyWith(model:)` 回填 | 绕路逻辑 | 构造前计算 `model`；复跑 `dart test test/context_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-128 | `lib/src/context/context.dart:195-264` | [P2] 拆 `buildSystemPrompt` 70 行并收窄导出 | 函数超长、同文件 22 导出 | 提示词抽 `const` 段落；导出用 `show` 白名单；复跑 `dart test test/context_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-129 | `lib/src/context/context.dart:311-339` | [P2] 重构 `microCompactMessages` 嵌套 4 层/布尔开关 | 嵌套超阈值 | 抽 `_compactMessage` 与 `sublist` 分区；复跑 `dart test test/context_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-130 | `lib/src/context/context.dart:111-158` | [P2] 重构 `loadMemoryFiles` 闭包共享状态与重复路径拼接 | 隐式状态/绕路逻辑 | 返回记录、统一走 `userMemoryPath`；复跑 `dart test test/context_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-131 | `lib/src/context/context.dart:16-31` | [P2] 评估全局 `_dataHomeOverride` 注入方式 | 全局可变状态与测试时序依赖 | 保留并注明或改参数注入；复跑 `dart test` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-132 | `lib/src/context/context.dart:89-107,111-158` | [P2] 统一两套指令/记忆加载逻辑 | 行为差异（顺序、`@` 展开） | 明确分工或共用读文件辅助；复跑 `dart test test/context_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-133 | `lib/src/context/memory.dart:41`、`context.dart:45` | [P2] 统一 8000 上限常量 | 重复常量漂移 | 集中为单常量；复跑 `dart analyze` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-134 | `lib/src/context/context.dart:26-38`、`memory.dart:8-13` | [P2] 收敛路径计算四重入口 | 重复实现 | 收敛为 `configRoot({home})` 单一入口；复跑 `dart test test/context_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-135 | `lib/src/context/context.dart:35` | [P2] 统一 `dataHome`/`stateHome` 命名 | 命名背离 | 统一命名并替换调用点；复跑 `dart analyze` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-136 | `lib/src/engine/engine.dart:762-805` | [P2] 重构 `_diffPayloadFor` 嵌套 5 层与工具名硬编码 | 嵌套超阈值 | diff 生成下沉 Tool 策略；复跑 `dart test test/tools_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-137 | `lib/src/engine/engine.dart:617-639` | [P2] 提取 `parallelSafe`、批大小常量与能力标记 | 绕路逻辑/隐式状态 | 提出私有方法与常量；复跑 `dart test test/engine_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-138 | `lib/src/engine/engine.dart:47-100` | [P2] 拆分 `EngineOptions` 23 个参数 | 上帝配置对象 | 拆 `EngineRuntimeDeps`/`EngineHooks`；复跑 `dart analyze` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-139 | `lib/src/engine/engine.dart:807-815` | [P2] 收敛 `_emitToolResult` 5 个位置参数 | 参数超阈值 | 改具名参数或记录；复跑 `dart test test/engine_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-140 | `lib/src/engine/engine.dart:26-45` | [P2] 评估 `PermissionAsk` 7 参数 DTO | 参数超阈值 | 可保留，扩展时拆目标对象；复跑 `dart analyze` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-141 | `lib/src/engine/engine.dart:159-180` | [P2] 拆分 `restoreFrom` 嵌套 4 层 | 嵌套超阈值 | 抽 `_applySessionStarted`；复跑 `dart test test/sessions_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-142 | `lib/src/engine/engine.dart:379-381,425-427,431-432` | [P2] 统一三处取消结算与用量语义 | 重复实现/行为不一致 | 抽 `_emitCancelled(TokenUsage)`；复跑 `dart test test/engine_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-143 | `lib/src/engine/engine.dart:337,360` | [P2] 去除重复 `_refreshProjectInstructions` 调用 | 每 turn 多一次读盘 | 删除 `:337`；复跑 `dart test test/engine_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-144 | `lib/src/engine/engine.dart:1015-1018`、`lib/src/tools/misc_tools.dart:63` | [P2] 合并重复深度常量 `TaskToolDepth`/`maxDepth` | 常量漂移风险 | 常量迁至 `tools/tool.dart` 共用；复跑 `dart test test/engine_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-145 | `bin/1t.dart:127-199` | [P2] 拆分 `main` 73 行 | 函数超长/绕路逻辑 | 抽 `_parseCommand/_dispatch`；复跑 `dart analyze bin` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-146 | `bin/1t.dart:380-447` | [P2] 拆分 `_sessions` 68 行并抽参数校验 | 函数超长 | 抽 `_requireArg` 与子命令函数；复跑 `dart analyze bin` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-147 | `bin/1t.dart:213-250,252-274` | [P2] 统一 `_exec`/`_resume` 参数与校验 | 重复实现、子命令语义不一致 | 引入 `_RunOptions` 共享校验；复跑 `dart analyze bin` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-148 | `tool/bench/perf.dart:8-141` | [P2] 拆分 `perf.dart` `main` 134 行 | 函数超长 | 抽 `_bench(name, body)`；复跑 `dart analyze tool` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-149 | `tool/bench/soak.dart:12-151` | [P2] 拆分 `soak.dart` `main` 140 行并封装会话 | 函数超长、隐式状态 | 抽 `_parseArgs` 与 `_SoakSession`；复跑 `dart analyze tool` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-150 | `tool/bench/run.dart:188-267` | [P2] 拆分 `runTask` 80 行 | 函数超长 | 拆 `_prepareDir/_runEngine/_collectResult`；复跑 `dart analyze tool` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-151 | `tool/bench/compare.dart:234-431` | [P2] 拆分/去重 `compare.dart` 外部 harness 执行 | 函数超长、重复实现 | 抽 `_runExternalHarness` 并拆 `_parseArgs/_renderReport`；复跑 `dart analyze tool` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-152 | `tool/installer/installer.dart:20-86,131-190` | [P2] 拆分 installer `main/_install` | 函数超长、嵌套 4 层 | 拆参数解析/摘要/源定位早返回链；复跑 `dart analyze tool` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-153 | `tool/installer/installer.dart:246-269` | [P2] 用显式返回值替代基于异常消息前缀的控制流 | 隐式状态、文案改动即破坏 | 用显式标记处理校验失败与非 200；复跑 `dart analyze tool` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-154 | `tool/installer/installer.dart:283-327` | [P2] 重构 `_ensureOnPath` 三态压缩为 bool | 命名背离 | PS 脚本提常量，返回 enum/记录；复跑 `dart analyze tool` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-155 | `tool/package/build_installer.dart:14-87` | [P2] 拆分 `build_installer.dart` `main` 74 行 | 函数超长 | 拆 `_parseArgs/_writeManifest/_wrapSelfExtracting`；复跑 `dart analyze tool` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-156 | `tool/package/release.dart:7-69` | [P2] 拆分 `release.dart` `main` 63 行 | 函数超长 | 拆 `_parseArgs/_printResult`；复跑 `dart analyze tool` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-157 | `tool/package/make_icon.dart:211-240` | [P2] 降低 `encodeIconPng` 嵌套至 ≤3 | 嵌套 4 层 | 抽 `_accumulateSample`；复跑 `dart analyze tool` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-158 | `scripts/install.sh:8,12`、`scripts/install.ps1:6,10` | [P2] 消除版本硬编码与注释矛盾，建立版本一致性校验 | 发布新版本易漏改脚本 | 发布脚本校验版本或默认查 latest，修正注释；复跑 `grep -n "v0.3.0" scripts/` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-159 | `tool/package/make_icon.dart:5` | [P2] 移除注释中的本机绝对路径 | 生成器输入不可复现 | 源 SVG 放入仓库或改写注释；复跑 `dart analyze tool` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-160 | `lib/src/extensions/skills.dart:80-128` | [P2] 修正 `discover` 覆盖优先级注释并明确插件优先级 | 注释与实现相反 | 改注释/逻辑并抽共用扫描辅助；复跑 `dart test test/context_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-161 | `lib/src/extensions/skills.dart:65-67` | [P2] 缓存 `SkillRegistry.byName` 映射 | 每次查找 O(n) 重建 | 构造时缓存 `late final Map`；复跑 `dart test test/context_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-162 | `lib/src/extensions/{plugins,skills,commands,output_styles}.dart` | [P2] 抽取插件根/遍历/去后缀/基名公共小工具 | 重复实现 | 抽共享路径工具供调用；复跑 `dart test test/context_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-163 | `lib/src/extensions/hooks.dart:109-138` | [P2] 简化 `splitWindowsCommand` 双状态并补测试 | 布尔开关 | 用 `StringBuffer.isEmpty` 单一状态；复跑 `dart test test/context_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-164 | `lib/src/extensions/README.md:6-7` | [P2] 更新 extensions README 目录与优先级说明 | 文档漂移 | 补充候选目录/优先级；复跑 `dart test` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-165 | `lib/src/mcp/oauth.dart:345-362,365-379` | [P2] 合并 `accessToken`/`forceRefresh` 重复逻辑 | 重复实现 | 抽 `_tryRefresh` 或统一 `_resolve({force})`；复跑 `dart test test/oauth_sixel_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-166 | `lib/src/mcp/client.dart:111-113,323-326,165-169,368-372` | [P2] 合并 RPC 错误映射与两客户端 listTools/callTool | 重复实现 | 抽 `_rpcError` 与默认实现/mixin；复跑 `dart test test/mcp_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-167 | `lib/src/mcp/oauth.dart:115-119` | [P2] 消除 `codeChallengeFor` 十六进制往返 | 绕路逻辑 | `sha256.dart` 暴露 `sha256Bytes` 直接编码；复跑 `dart test test/oauth_sixel_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-168 | `lib/src/mcp/client.dart:355` | [P2] 替换裸 `_uri;` 表达式 | 绕路逻辑 | 改 `final _ = _uri;` 或显式校验；复跑 `dart test test/features_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-169 | `lib/src/mcp/client.dart:200-201,225,363-364,376-377` | [P2] 用单枚举替代 `_started/_stopped` 双布尔 | 隐式三态 | 改 `enum _HttpState`；复跑 `dart analyze lib/src/mcp` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-170 | `lib/src/mcp/oauth.dart:129-137,16-22`、`client.dart:206-212` | [P2] 收敛 mcp 构造器参数（7/5/5 参） | 参数超阈值 | 合并 `interactive`、测试注入改覆盖对象；复跑 `dart test test/oauth_sixel_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-171 | `lib/src/mcp/oauth.dart:336-338` | [P2] 明确非交互 + authorizationUrl 的授权策略 | 静默切换授权流风险 | 显式报配置错误或告警；复跑 `dart test test/oauth_sixel_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-172 | `lib/src/mcp/oauth.dart:250` | [P2] 复用随机源实例 | 每迭代重建 `Random.secure()` | 抽 `_randomBytes(int n)` 共用；复跑 `dart test test/oauth_sixel_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-173 | `AGENTS.md:30` | [P2] 补充 `mcp` 分层归属与依赖方向 | 文档规则缺口 | 更新 AGENTS.md 分层清单；复跑 `grep -n "mcp" AGENTS.md` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-174 | `lib/src/orchestrator/orchestrator.dart:135,138` | [P2] 去除 `name`/`role` 重复求值 | 重复实现 | 先取局部变量；复跑 `dart analyze lib/src/orchestrator` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-175 | `lib/src/orchestrator/orchestrator.dart:392-418,395-398` | [P2] 统一删除命令正则 | 重复实现 | permissions 导出公共正则，子代理叠加；复跑 `dart test test/orchestrator_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-176 | `lib/src/orchestrator/orchestrator.dart:238,266-273` | [P2] 显式化 worker 订阅生命周期 | 隐式状态 | Manager 统一持有 subscription 或显式 dispose；复跑 `dart test test/orchestrator_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-177 | `lib/src/orchestrator/orchestrator.dart:341-354` | [P2] 封装权限串行队列 | 隐式状态 | 抽 `_serialize` 显式方法；复跑 `dart test test/orchestrator_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-178 | `lib/src/permissions/README.md:6` | [P2] 修正 permissions README 沙箱复用描述 | 文档与实现不符 | 修改 README 或让沙箱复用 `isWithinDirectory`；复跑 `grep -rn "permissions" lib/src/sandbox/` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-179 | `lib/src/providers/{anthropic.dart:201-287,openai_responses.dart:138-221}` | [P2] 降低 SSE 类型分派嵌套至 ≤3 | 嵌套 4 层 | 每个 SSE type 抽私有方法；复跑 `dart test test/providers_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-180 | `lib/src/providers/{anthropic.dart:249-255,openai_chat.dart:207-213,openai_responses.dart:178-185}` | [P2] 提取工具参数 JSON 解码辅助 | 重复实现 3 份 | 抽 `decodeToolArguments`；复跑 `dart test test/providers_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-181 | `lib/src/providers/{anthropic,openai_chat,openai_responses}.dart` | [P2] 统一 `baseUrl` 去尾斜杠 | 重复 6 处 | 构造时规范化或抽 `_base`；复跑 `dart test test/providers_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-182 | `lib/src/providers/mock.dart:37-47,92-101` | [P2] 合并两 Mock 类重复的 capabilities/listModels | 重复实现 | 抽 mixin 或共享常量列表；复跑 `dart test test/providers_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-183 | `lib/src/providers/registry.dart:57-62` | [P2] 简化 `OverriddenProvider.listModels` | 重复实现/多余强转 | 删除 override 或简化委托；复跑 `dart test test/model_listing_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-184 | `lib/src/providers/registry.dart:88-96` | [P2] 收敛 `createProvider` 7 个参数 | 参数超阈值 | 引入 `ProviderBuildConfig` 或按类型拆工厂；复跑 `dart test test/providers_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-185 | `lib/src/providers/http_support.dart:16-22` | [P2] 收敛 `postJsonForStream` 5 个参数 | 参数超阈值 | 合并 `cancel/providerLabel` 为 options record；复跑 `dart test test/providers_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-186 | `lib/src/providers/registry.dart:31-48` | [P2] 去除全局可变 `_envLookup` | 隐式状态 | 改 `resolveApiKey(..., {lookup})` 参数；复跑 `dart test test/providers_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-187 | `lib/src/providers/openai_chat.dart:185,189` | [P2] 合并重复 `toolBuf.putIfAbsent` | 绕路逻辑 | 循环开头统一初始化；复跑 `dart test test/providers_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-188 | `lib/src/providers/openai_chat.dart:43,51` | [P2] 整理 `/v1/models` 404 重试的 `primary` 重赋值 | 绕路逻辑 | 抽 `_modelsPath` 或二次调用；复跑 `dart test test/model_listing_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-189 | `lib/src/providers/README.md:5-9` | [P2] 补充 `model_listing.dart` 职责说明 | 文档缺口 | 更新 README；复跑 `grep -n "model_listing" lib/src/providers/README.md` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-190 | `lib/src/sessions/store.dart:1-536` | [P2] 拆分 `SessionStore` 多职责文件 | 有效 455 行、多职责集中 | 拆 `session_store.dart`/`session_search.dart`/`session_meta.dart`；复跑 `dart test test/sessions_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-191 | `lib/src/update/release.dart:173-246` | [P2] 拆分 `buildRelease` 74 行/5 参 | 函数超长、参数超限 | 抽 `_writeGenerated`/`_writePackageManifests`；复跑 `dart test test/release_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-192 | `lib/src/update/release.dart:43-93` | [P2] 拆分 `buildHomebrewFormula` 51 行 | 函数超长、重复调用 block | 抽 `_writePlatformBlock` 并预判存在；复跑 `dart test test/release_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-193 | `lib/src/update/updater.dart:47-74,93-114,118-163` | [P2] 合并三处重复 URL 校验/客户端/错误映射 | 重复实现 | 抽 `_validateHttpUri/_openClient/_mapSocketError`；复跑 `dart test test/release_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-194 | `lib/src/sessions/store.dart:373-411` | [P2] 修复 `rewindTo` 后 `_dirty` 未复位并复用索引重建 | 隐式状态 | `_persist()` 后清脏标记，抽 `_rebuildIndex`；复跑 `dart test test/sessions_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-195 | `lib/src/sessions/store.dart:209-255` | [P2] 重构 `open` 嵌套 4 层并复用目录遍历 | 嵌套超阈值/重复实现 | 抽 `_walkSessionFiles(root)`；复跑 `dart test test/sessions_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-196 | `lib/src/sessions/store.dart:443-472` | [P2] 重构 `listSessions` 嵌套 4 层 | 嵌套超阈值 | 复用目录遍历辅助，按文件名预过滤；复跑 `dart test test/sessions_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-197 | `lib/src/sessions/store.dart:497-535` | [P2] 清理 `searchSessions` 死回退并消除 O(n²) 扫描 | 死分支/性能 | 删除 `metaById` 回退、抽 `_projectIndexFile`、按 meta 目录打开；复跑 `dart test test/sessions_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-198 | `lib/src/sessions/store.dart:172-207` | [P2] 收敛 `create` 6 个命名参数 | 参数超阈值 | 收拢 `SessionCreateOptions` 或 `SessionMeta`；复跑 `dart test test/sessions_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-199 | `lib/src/sessions/search_index.dart:6-105`、`store.dart:126` | [P2] 解决多 store 陈旧索引覆盖 | 搜索漏检/词条丢失 | 按索引路径共享实例或 merge-on-save；复跑 `dart test test/sessions_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-200 | `lib/src/update/README.md:6` | [P2] 修正 update README 产物品描述 | 文档与实现不符 | 改为二进制/校验文件/包管理清单；复跑 `grep -n "压缩包" lib/src/update/README.md` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-201 | `lib/src/tools/tool.dart:68-131` | [P2] 拆分 `validateJsonSchema` 64 行 | 函数超长 | 按类型拆私有校验函数；复跑 `dart test test/tools_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-202 | `lib/src/tools/tool.dart:11-39` | [P2] 重构 `ToolContext` 11 个字段 | 上帝上下文/参数超限 | 按关注点拆子对象；复跑 `dart test test/tools_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-203 | `lib/src/tools/web_tools.dart:79-131` | [P2] 拆分 `WebFetchTool.run` 53 行/嵌套 4 | 函数超长、嵌套超阈值 | 抽 `_resolveAndGuard`/`_readLimited`；复跑 `dart test test/tools_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-204 | `lib/src/tools/file_tools.dart:446-492` | [P2] 降低 `GrepTool.run` 嵌套至 ≤3 | 嵌套 5 层 | 抽 `_searchFile`；复跑 `dart test test/tools_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-205 | `lib/src/tools/shell_tool.dart:37-42`、`background.dart:57-65` | [P2] 统一 shell 命令构造 | 重复实现、后台不感知 shellOverride | 抽 `buildShellCommand`；复跑 `dart test test/tools_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-206 | `lib/src/tools/precise_edit.dart:74-85` | [P2] 删除 `PreciseEditResult` 统一返回 `ToolResult` | 多余抽象 | 删除类型，`editRange` 返回 `ToolResult`；复跑 `dart test test/subsystems_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-207 | `lib/src/tools/file_tools.dart:176,209`、`precise_edit.dart:168` | [P2] 提取 `countNewLines` 并统一进度约定 | 重复实现 | 抽辅助函数复用；复跑 `dart test test/tools_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-208 | `lib/src/tools/precise_edit.dart:88-107,164-167` | [P2] 修复精确编辑缓存一致性 | 隐式状态、同毫秒同大小改写可能读旧索引 | 写工具调用 `invalidate` 或内容哈希校验；复跑 `dart test test/subsystems_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-209 | `lib/src/tools/background.dart:46,68,72-75` | [P2] 限制后台任务表增长 | 长会话内存无界增长 | TTL/最大保留数清理，`killAll` 清空；复跑 `dart test test/features_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-210 | `lib/src/tui/sidebar.dart:14-68` | [P2] 拆分 `buildTodoSidebarLines` 55 行 | 函数超长 | 抽 `_layoutTodoItem`；复跑 `dart test test/tui_polish_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-211 | `lib/src/tui/splash.dart:71-117` | [P2] 重构 `_frameString` 7 参数与重复布局 | 参数超限/重复实现 | 收敛 `_SplashLayout`，一次构建内容；复跑 `dart test test/splash_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-212 | `lib/src/tui/splash.dart:119-161,171-202` | [P2] 拆分 `_logoLine`/`_renderLogo` 并降嵌套 | 嵌套 4 层、重复分支 | 抽 `_samplePixel` 与无色独立小函数；复跑 `dart test test/splash_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-213 | `lib/src/tui/stats.dart:11-46` | [P2] 收敛 `formatSessionStats` 7 个参数 | 参数超阈值 | 收敛 `StatsSnapshot` 记录；复跑 `dart test test/interaction_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-214 | `lib/src/tui/modal.dart:286-316` | [P2] 收敛 `drawUpdateProgressModal` 9 个参数 | 参数超阈值 | 收敛 `UpdateProgressSpec`；复跑 `dart test test/tweaks_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-215 | `lib/src/tui/orchestrator_panel.dart:29-39,64-77` | [P2] 去除硬编码颜色与中文文案状态判定 | 重复实现、i18n 变更即失效 | 用 `Theme` 语义令牌与状态字段判定；复跑 `dart test test/orchestrator_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-216 | `lib/src/tui/modal.dart:181,235`、`thinking_overlay.dart:63-65` | [P2] 统一选中高亮样式 | 重复实现 3 处 | 提 `Theme.highlight`；复跑 `dart test test/interaction_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-217 | `lib/src/tui/screen.dart:66` | [P2] 修正 `Theme.strike` 命名或实现 | 命名背离 | 改 SGR 9 或改名 `muted/dim`；复跑 `dart test test/redesign_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-218 | `lib/src/tui/keybindings.dart:68-104` | [P2] 修复 `matchesSpec` alt 匹配不对称 | 键绑定误命中 | 统一 `event.alt != alt` 判定并补测试；复跑 `dart test test/extras_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-219 | `lib/src/tui/splash.dart:90-106` | [P2] 去除版本/进度条 plain 与 colored 重复实现并用显示宽度居中 | 重复实现 | 抽 `_center` 与样式包装；复跑 `dart test test/splash_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-220 | `lib/src/tui/transcript.dart:1-797` | [P2] 拆分 transcript 文件（有效 726 行） | 单文件超阈值 | 拆状态模型与渲染文件；复跑 `dart analyze` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-221 | `lib/src/tui/app.dart:1222-1226,1788-1798,597,612` | [P2] 统一高亮徽章生成 4 处重复 | 重复实现 | 抽 `_chip(label, color)`；复跑 `dart test test/redesign_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-222 | `lib/src/tui/app.dart`（`_dirty` 58 处） | [P2] 收敛界面脏标记更新 | 隐式状态、漏置不刷新 | 引入 `_markDirty()` 或 `_UiState` 观察者；复跑 `dart test test/tui_test.dart test/tui_polish_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-223 | `lib/src/tui/app.dart:331-354` | [P2] 重构 `_submitOrchestrator` 自递归与隐式状态 | 绕路逻辑 | 返回 `Future<void>` 并用循环提醒；复跑 `dart test test/orchestrator_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-224 | `lib/src/tui/app.dart:180,1973-1981` | [P2] 用值对象/record 替代缓存键字符串拼接 | 隐式状态 | 固定依赖清单并改 record 键；复跑 `dart test test/tui_polish_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-225 | `lib/src/tui/app.dart:848-850,954-956,843-846` | [P2] 统一翻页/滚轮滚动实现与方向约定 | 重复实现/命名背离 | 抽 `_pageScroll` 与统一注释；复跑 `dart test test/tui_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-226 | `lib/src/tui/app.dart:1207-1217,1229,989` | [P2] 修正 `_cycleMode` 借道路由与按键处理命名 | 命名背离 | 直接调用 `_enableOrchestrator()` 并按调用点拆分/重命名；复跑 `dart test test/tui_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-227 | `lib/src/tui/app.dart:714-756,462-504` | [P2] 拆分 `_onEvent`/`_syncAgentTranscript` 隐式状态 | 隐式状态 | 拆 `_buildPermissionAsk/_applyEngineState/_seedAgentTranscript` 并明确游标不变量；复跑 `dart test test/orchestrator_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-228 | `lib/src/tui/transcript.dart:685-729,733-767` | [P2] 合并流式/实时渲染行窗口重复 | 重复实现 | 合并为 `_renderLineWindow`；复跑 `dart test test/redesign_test.dart test/tools_test.dart` | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-229 | `analysis_options.yaml`（缺失） | [P2] 显式化类型检查与严格分析配置（`strict-casts`/`strict-raw-types`） | 隐式静态分析基线不稳定 | 新建 `analysis_options.yaml` 固化 analyzer/linter 规则；复跑 `dart analyze` | 2027-03-31 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-230 | `.github/pull_request_template.md`（缺失） | [P2] 补齐 PR 模板 | PR 信息不完整 | 按 `.claude/skills/modern-2026/platforms/templates/github/pull_request_template.md` 生成 | 2027-03-31 | 项目维护者 boxiaolanya2008 | done | 2026-12-28 |
| TD-231 | `.github/ISSUE_TEMPLATE/*`（缺失） | [P2] 补齐 Issue 模板（bug/feature/question） | 问题反馈不规范 | 按 `.claude/skills/modern-2026/platforms/templates/github/ISSUE_TEMPLATE/` 复制 | 2027-03-31 | 项目维护者 boxiaolanya2008 | done | 2026-12-28 |
| TD-232 | `SECURITY.md`（缺失） | [P2] 补齐安全报告流程文档 | 漏洞上报渠道缺失 | 按 `.claude/skills/modern-2026/platforms/templates/github/SECURITY.md` 生成并填写联系方式与 SLA | 2027-03-31 | 项目维护者 boxiaolanya2008 | done | 2026-12-28 |
| TD-233 | `pubspec.yaml:5`（`sdk: ^3.6.0`） | [P2] 统一工具链版本声明（lock 要求 `>=3.13.0`，缺 `.tool-versions`） | 环境复现风险 | 收紧 `environment.sdk` 并补 `.tool-versions`（`dart 3.14.5`）；复跑 `dart pub get`、`dart analyze` | 2027-03-31 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-234 | 仓库根（无边界检查配置） | [P2] 补齐架构边界/循环依赖检查配置并接入 CI | 依赖方向回退无自动阻断 | 增加依赖检查脚本或 analyzer 插件覆盖 `lib/src/**`；复跑检查命令并确认 0 违规 | 2027-03-31 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-235 | `docs/architecture.html` | [P2] 确认无引用架构图文档的归档或引用方式 | 文档资产漂移 | 在 README 增加链接或归档/删除，更新文档索引 | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-236 | `AGENTS.md`、`README.md` | [P2] 去重两份文档中重复的安装/路径/约束描述 | 文档双源维护易漂移 | 保持 AGENTS.md 为工程规则单一来源，README 引用对应章节；复跑文档检查 | 2027-06-30 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-237 | `gui/coverage/lcov.info`、`gui/tool/check_coverage.dart` | [P2] 分支覆盖率不可度量：`flutter test --coverage` 产出的 lcov 无 BRDA 分支记录，无法校验分支 ≥75%；未取得豁免批准，已用行覆盖门槛（总体 ≥70%、domain+application ≥85%）+ 对比度/语义断言替代 | 分支逻辑回退无直接度量 | 保留行覆盖门禁与 widget 级 a11y 断言；待 Dart/Flutter 工具链支持分支覆盖后接入并重评豁免 | 2027-03-31 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-238 | `gui/test/ui/a11y_test.dart`、`.github/workflows/ci.yml` | [P1-待确认] 缺少 Windows 桌面端到端旅程测试与 CI 独立 a11y 扫描/视觉回归；当前仅 widget 级 a11y 断言（对比度、点击目标、200% 缩放）随 `flutter test` 运行 | 真实窗口集成回归无自动阻断 | 后续引入 `integration_test` + Windows 驱动与截图基线；当前以 `test/ui/a11y_test.dart` 覆盖对话页/设置页/确认对话框 | 2027-03-31 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |
| TD-239 | `gui/analysis_options.yaml`、`gui/lib/src/domain/transcript_model.dart:142,316,452` | [P2] 暂未启用 `strict-raw-types`：现有 3 处裸 `Map` 告警位于非本轮所有权文件，待修复后开启 | 泛型类型声明强度低于根包基线 | 将 `transcript_model.dart` 三处裸 `Map` 补为 `Map<String, dynamic>` 后在 `gui/analysis_options.yaml` 开启 `strict-raw-types: true` 并复跑 `flutter analyze` | 2027-03-31 | 项目维护者 boxiaolanya2008 | open | 2026-12-28 |

## 门禁豁免

无（当前未登记任何门禁豁免 `EX-*`；如需豁免必须按 `.claude/skills/modern-2026/quality/100k-quality-spec.md` 第 12 节流程在同一 PR 追加记录）。

| ID | 规则与位置 | 原因 | 影响范围 | 替代缓解措施 | 到期日期 | 负责人 | 状态 | 登记日期 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |