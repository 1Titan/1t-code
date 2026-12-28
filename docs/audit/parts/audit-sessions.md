# 审计分片：sessions + update

- 范围：lib/src/sessions/**、lib/src/update/**（含各自 README.md）
- 审计人：audit-sessions
- 日期：2026-12-28

## 模块概况

- 文件数与总行数：7 个文件（5 个 Dart 源码 + 2 个 README），共 1257 行；Dart 源码 1244 行。
  - `wc -l lib/src/sessions/* lib/src/update/*` → `search_index.dart 106`、`store.dart 536`、`worktree.dart 78`、`release.dart 246`、`updater.dart 278`、`sessions/README.md 7`、`update/README.md 6`。
  - 有效代码行（去空行与 `//` 注释，`grep -v '^\s*$' | grep -v '^\s*//' | wc -l`）：`store.dart 455`、`search_index.dart 90`、`worktree.dart 66`、`release.dart 222`、`updater.dart 244`。
- 入口/公开导出：`lib/one_t_code.dart:46-48` 导出 `search_index.dart`/`store.dart`/`worktree.dart`；`lib/one_t_code.dart:75-76` 导出 `release.dart`/`updater.dart`。
  - 外部引用点（grep 全仓 Dart）：
    - `bin/1t.dart:16-17`（`updater.dart`、`store.dart`），使用 `SessionStore.listSessions/searchSessions/open/rewindTo/fork`、`runUpdate`、`defaultUpdateManifestUrl`。
    - `lib/src/app/bootstrap.dart:21`、`lib/src/engine/engine.dart:21-22`、`lib/src/orchestrator/orchestrator.dart:11`、`lib/src/tui/app.dart:15,22`、`lib/src/tui/modal.dart:5`。
    - `test/`：`sessions_test.dart`、`features_test.dart`、`release_test.dart`、`extras_test.dart`、`engine_test.dart`、`helpers.dart`、`orchestrator_test.dart`、`subsystems_test.dart`、`tui_polish_test.dart`、`tweaks_test.dart`。
    - `tool/`：`tool/bench/{compare,perf,run,soak}.dart`、`tool/installer/installer.dart:159`（`downloadUpdateToFile`）、`tool/package/release.dart:50`（`buildRelease`）。
- 依赖的本项目模块（import 目标）：
  - `store.dart:5-8` → `../context/context.dart`（仅 `show stateHome`）、`../core/errors.dart`、`../core/events.dart`、`search_index.dart`
  - `worktree.dart:4` → `../context/context.dart`（仅 `show dataHome`）
  - `release.dart:4-5`、`updater.dart:6-7` → `../core/errors.dart`、`../core/sha256.dart`
  - 反向：grep `sessions/|update/` 在 `lib/src/context`、`core`、`config` 中 0 命中，未形成循环。

## 1. 死代码候选

| # | 文件:行号 / 符号 | 类型 | 置信度（可删/待确认/不可删） | 证据（全局搜索命令与结论） | 建议动作 | 优先级（P0/P1/P2/无） |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `lib/src/sessions/store.dart:132` `SessionStore.legacyProjectsRoot` | 公开静态方法 | 可删 | `grep -rn "legacyProjectsRoot" . --exclude-dir=.git --exclude-dir=.dart_tool` 仅命定义行自身 1 处；`test/`、`tool/`、`bin/` 均 0 引用；注释称“仅用于提示迁移”，但全仓无迁移提示调用 | 删除；若需迁移提示，补齐调用方或删除 | P2 |
| 2 | `lib/src/sessions/store.dart:119` `SessionStore.snapshotsDir` | 公开 getter | 可删 | `grep -rn "snapshotsDir"` 全仓仅定义行 1 处；快照实际以 base64 内联存入会话 JSON（`store.dart:348,366`），不会创建 snapshots 目录 | 删除该 getter | P2 |
| 3 | `lib/src/sessions/search_index.dart:52` `SearchIndex.sessionCount` | 公开 getter | 可删 | `grep -rn "sessionCount"` 全仓仅定义行 1 处；且实现为 O(全部 posting) 展开去重，无调用方 | 删除 | P2 |
| 4 | `lib/src/sessions/store.dart:355` `SessionStore.restoreCheckpoint` | 公开方法 | 待确认 | `grep -rn "restoreCheckpoint"` 仅 `store.dart:355` 定义与 `:377` 同类内部调用；`test/`、`tool/`、`bin/` 0 引用；但经 `lib/one_t_code.dart:47` 对外导出 | 降为私有 `_restoreCheckpoint`（或确认作为公共 API 保留） | P2 |
| 5 | `lib/src/sessions/store.dart:475` `SessionStore.searchableEventText` | 公开静态方法 | 待确认 | `grep -rn "searchableEventText"` 仅 `store.dart:327,403,475,527` 全部在同文件；`test/`、`tool/`、`bin/` 0 引用；经公共库导出 | 可降为库内私有；若保留导出则补测试 | P2 |
| 6 | `lib/src/update/release.dart:43,96,123` `buildHomebrewFormula` / `buildScoopManifest` / `buildWingetManifests` | 公开函数 | 待确认 | `grep -rn "buildHomebrewFormula\|buildScoopManifest\|buildWingetManifests"` 仅 `release.dart` 内定义与 `:228,233,238` 内部调用；`test/release_test.dart` 只调用 `buildRelease`（:14,:89-92） | 保留为可测子函数并补单测，或降为私有 | P2 |
| 7 | `lib/src/sessions/store.dart:31` `SessionMeta.copyWith({..., String? model})` 的 `model` 参数 | 死参数分支 | 待确认 | `grep -rn "\.copyWith(" lib/src/sessions/store.dart` 仅 `:291`（updatedAt/eventCount/title）与 `:384`（updatedAt/eventCount/title），`model:` 从未传入；其他模块对 `SessionMeta` 无 `copyWith` 调用 | 移除 `model` 参数；或确认需要模型切换后保留 | P2 |
| 8 | `lib/src/sessions/store.dart:118` `SessionStore.eventsPath` | 兼容别名 getter | 不可删 | `grep -rn "eventsPath" --include="*.dart" .` → 定义 `store.dart:118` + `lib/src/tui/app.dart:1731`（调试信息输出） | 保留，可顺手让 app.dart 改用 `filePath` 后删别名 | 无 |
| 9 | `lib/src/update/updater.dart:30` `compareVersions` / `:81` `checkForUpdate` / `:93` `downloadUpdateBytes` / `:166` `verifyUpdateBytes` | 公开函数 | 不可删 | `test/extras_test.dart:43-48` 调用 `compareVersions`；`lib/src/tui/app.dart:1098`、`test/release_test.dart:121,124` 调用 `checkForUpdate`；`updater.dart:268` 调用 `downloadUpdateBytes`；`updater.dart:190,269` 调用 `verifyUpdateBytes` | 保留 | 无 |

## 2. 复杂代码与八类模式命中

| # | 位置（文件:起止行） | 指标 | 实测数值 | 模式（多余抽象/绕路逻辑/布尔开关/隐式状态/过度泛化/重复实现/死分支/命名背离） | 重构建议 | 优先级 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `lib/src/sessions/store.dart:1-536`（`SessionStore` 类） | 文件有效代码行 | 455（阈值 400；`wc -l`=536） | 多余抽象/多职责：单文件同时承载元数据模型、目录 slug 与哈希、原子写盘、流式脏标记、倒排索引同步、写前快照/回滚、fork、跨项目列表与全文搜索 | 拆为 `session_store.dart`（持久化）与 `session_search.dart`（`listSessions`/`searchSessions`/`searchableEventText`/`_snippet`）；`SessionMeta` 抽到 `session_meta.dart` | P2 |
| 2 | `lib/src/update/release.dart:173-246` `buildRelease` | 函数长度 / 参数个数 | 74 行（阈值 50）；5 个参数（version, outDir, binaries, baseUrl, notes，阈值 4） | 重复实现：四个清单文件写入模式（`File`+`parent.create(recursive:true)`+`writeAsString`+`generated.add`）重复 4 次（:198-201, :221-223, :226-229, :231-234, :236-243）；函数过长 | 抽出 `_writeGenerated(path, content)` 辅助；把 `byPlatform`/包管理器清单生成抽为 `_writePackageManifests(...)`，或将 `baseUrl`/`notes` 收进配置对象 | P2 |
| 3 | `lib/src/update/release.dart:43-93` `buildHomebrewFormula` | 函数长度 | 51 行（阈值 50） | 重复实现：`:62` `mac` 与 `:74` `linux` 预先调用 `block()` 仅为判断非空，随后 `:67,70,79,82` 又各调用一次 `block()`；mac/linux 两个 `on_*` 块结构完全对称 | 抽 `_writePlatformBlock(sb, os, armPlatform, x64Platform, block)`；`block` 改返回 `String?` 或先检查 `byPlatform.containsKey` | P2 |
| 4 | `lib/src/update/updater.dart:118-163` `downloadUpdateToFile` | 参数个数 / 函数长度 | 5 个参数（url, destPath, onProgress, onCancel, maxBytes，阈值 4）；46 行 | 隐式状态 + 死分支 + 命名/文档背离：`done`（:130）只在 `finally`（:160）完成，`onCancel` 回调（:131-135）关闭 client 后 `:154` 与 `:157` 的 `done.isCompleted` 恒为 false → `CancelledError` 永不抛出，取消时通常落入 `SocketException` 分支报 `ProviderError`（网络错误）而非取消；文档称“删除半截文件”（:117），实现无删除 `destPath` 的代码，取消/超限会留下半截文件 | 用 `bool cancelled = false` 显式标记，在下载循环中 `if (cancelled) { await sink.close(); delete(destPath); throw CancelledError(); }`；将 `maxBytes`/`onProgress`/`onCancel` 收进 `DownloadOptions` 对象 | P1 |
| 5 | `lib/src/sessions/search_index.dart:86-105` `SearchIndex.save` | 状态一致性 / 分支 | 3 处 `_dirty` 赋值（:87,:88,:101） | 隐式状态 + 死分支：`:88` 在写盘前就 `_dirty=false`，若 `:98` 或 `:100` 抛 `FileSystemException` 被 `:102` 吞掉，脏标记已丢失，后续 `save()` 直接 `return`，索引变更永久不落盘且无重试；`:99-100` 先 `delete` 再 `rename` 非原子（与 `store.dart:267-271` 原子替换写法不一致），中途失败旧索引丢失 | 仅在写成功后 `_dirty=false`；失败时保留脏标记；改用与 `store.dart:267-271` 一致的 `rename` 覆盖（Windows 需先 remove 时仅在 rename 失败分支处理） | P1 |
| 6 | `lib/src/update/updater.dart:47-74, 93-114, 118-163` | 重复实现 | URL 校验 3 份（:48-51,:94-97,:125-128）；`HttpClient()` 构造 3 份（:52,:98,:129）；`SocketException` 转 `ProviderError` 3 份（:69-70,:109-110,:156-158） | 重复实现：三个下载函数复制同样的校验、客户端创建、错误映射 | 抽 `_validateHttpUri(url)`、`_openClient()`、`_mapSocketError(e)`；或让 `downloadUpdateBytes` 复用 `downloadUpdateToFile` 实现 | P2 |
| 7 | `lib/src/sessions/store.dart:373-411` `rewindTo` | 状态一致性 | `_dirty` 在 `:382` 置 true，`:394` `_persist()` 后未复位 | 隐式状态：回退后 `_dirty` 永久为 true，下一次 `flush()`（即使无新事件）会多余重写整个会话文件；索引重建（:399-406）重复了 `_indexEvent`（:326-336）的 try/catch 与逻辑 | `_persist()` 成功后 `_dirty=false`；抽 `_rebuildIndex(events)` 复用 | P2 |
| 8 | `lib/src/sessions/store.dart:209-255` `open` | 嵌套深度 | 4（`await for proj` :215 → `await for ts` :217 → `for raw in events` :225 → `if (raw is Map)` :226）；函数 47 行（≤50） | 重复实现 + 嵌套过深：与 `listSessions`（:448-469）、`searchSessions`（:507-516）重复实现 `session/<project>/<timestamp>/` 三层目录遍历；`:240` 从路径反推 timestamp 易错 | 抽 `_eachSessionFile(root, void Function(File f, String projectDir, String ts))` 或 `Iterable<_SessionEntry> _walkSessionFiles(root)` 供三处复用，减少嵌套 | P2 |
| 9 | `lib/src/sessions/store.dart:443-472` `listSessions` | 嵌套深度 | 4（`await for proj` :448 → `await for ts` :450 → `await for f` :452 → `if` :453 / `if (metaRaw is Map)` :457） | 重复实现（同 #8 目录遍历）；每个文件整份 `readAsString` 仅取 `meta` | 复用目录遍历辅助；可先按 `updatedAt` 文件名或大小过滤 | P2 |
| 10 | `lib/src/sessions/store.dart:497-535` `searchSessions` | 循环/死分支 | `metaById` 在 :503 构建，:529 `metaById[meta.sessionId] ?? meta` 中左值恒存在（`ordered` 来自 `metas` 的子集） | 死分支 + 重复实现：`?? meta` 回退永不触发；`:510` 内联拼 `_index.json` 路径与 `store.dart:124 indexPath` 重复；对每个候选会话调用 `SessionStore.open` 会全量遍历所有 project 目录（O(n²) 文件扫描） | 删除 `metaById`（直接用 `meta`）；抽 `_projectIndexFile(projectDir)` 复用 `indexPath` 规则；候选会话按 `meta` 中已记录的目录直接打开单个文件 | P2 |
| 11 | `lib/src/sessions/search_index.dart:72` `search` | 分支 | `return acc ?? {};`（`tokens.isEmpty` 已于 :65 返回，循环至少执行一次，`acc` 恒非空） | 死分支：不可达的 `?? {}` 回退 | 改为 `return acc!;` 或提前赋初值避免可空 | P2 |
| 12 | `lib/src/sessions/store.dart:172-207` `create` | 参数个数 | 6 个命名参数（cwd, model, provider, sessionId, home, title，阈值 4） | 过度泛化/参数过多 | 收拢为 `SessionCreateOptions` 或 `SessionMeta` 入参 | P2 |
| 13 | `lib/src/sessions/worktree.dart:41-47` `createWorktree` | 嵌套/分支 | `on ProcessException` / `on FileSystemException` / `on Object` 三个分支均 `return null` | 死分支/多余捕获：`on Object` 已覆盖前两者，三分支行为相同 | 合并为单个 `on Object { return null; }` | P2 |
| 14 | `lib/src/sessions/search_index.dart:6-105` + `store.dart:126` `_openIndex` | 隐式状态 | 每个 `SessionStore` 缓存独立 `SearchIndex` 实例并整文件重写 | 隐式状态：同一 project 目录下多个 store（如 `fork` 产生的新旧 store、`bin/1t.dart:414-415`）各自持有陈旧内存索引，任一 `save()` 用自身 postings 整份覆盖，会丢掉另一 store 新增的 session 词条；`searchSessions:518` 仅在 `indexTermCount==0` 才回退扫描，陈旧索引会导致漏检 | 按索引文件路径共享进程内 `SearchIndex` 实例（静态缓存 Map）；或写入时合并磁盘最新内容再替换（merge-on-save） | P2 |
| 15 | `lib/src/update/README.md:6` | 文档背离 | 文档称 `buildRelease` 生成“各平台压缩包”，但 `release.dart:190-209` 实际直写二进制副本 + `.sha256` + `manifest.json` + 包管理清单，无压缩包 | 命名背离（文档与实现不一致） | 修正 README 为“各平台二进制、校验文件与包管理清单” | P2 |

## 3. 循环依赖与边界违规

| # | 依赖链 / 违规导入 | 说明 | 修复方案 |
| --- | --- | --- | --- |
| 1 | 无循环依赖 | grep 反向导入：`lib/src/context`、`lib/src/core`、`lib/src/config` 均未导入 `sessions/` 或 `update/`；`sessions/store.dart:5` 与 `worktree.dart:4` 单向依赖 `context/context.dart`（仅 `stateHome`/`dataHome`），`update/*` 仅依赖 `core/errors.dart`、`core/sha256.dart`，依赖图无环 | 无需修复 |
| 2 | `lib/src/sessions/store.dart:5`、`worktree.dart:4` → `../context/context.dart` | 分层边界偏重：sessions 为底层存储，仅需主目录路径函数，却依赖包含记忆/项目规则/压缩逻辑的 `context` 模块；且 `context.dart:35` `dataHome` 本身只是 `stateHome` 的兼容别名，`worktree.dart:4` 用旧名 | 将 `stateHome`（及 `userDataHome`）下沉到 `core`（如 `core/paths.dart`），sessions/update 改依赖 core；`worktree.dart` 直接用 `stateHome` | 
| 3 | 导出面集中 | `lib/one_t_code.dart` 用裸 `export` 导出 `sessions/*` 与 `update/*` 全部符号，导致内部辅助方法（如 `restoreCheckpoint`、`searchableEventText`、`buildHomebrewFormula`）成为公共 API 却无外部调用者 | 用 `show` 限定公共 API，或把内部辅助改私有 | 

## 4. 未核查项

- 无。动态反射/字符串拼接调用已通过全仓符号 grep 覆盖（`lib/`、`bin/`、`test/`、`tool/`），未发现遗漏引用点。

## 5. 分片结论

- P0：0 项；P1：2 项；P2：20 项（死代码表 7 项 + 复杂度表 13 项；另有“不可删/无优先级”确认项 2 项）
- 关键位置：
  - P1：`lib/src/update/updater.dart:118-163`（取消逻辑死分支，`CancelledError` 不可达 + 半截文件未清理，与文档不符）
  - P1：`lib/src/sessions/search_index.dart:86-105`（`_dirty` 提前复位致写入失败后索引变更静默丢失 + 非原子替换）
  - P2 死代码：`lib/src/sessions/store.dart:132`（`legacyProjectsRoot`）、`:119`（`snapshotsDir`）、`lib/src/sessions/search_index.dart:52`（`sessionCount`）全仓 0 引用
  - P2 复杂度：`lib/src/sessions/store.dart:497-535`（`searchSessions` 死回退 + O(n²) 重开）、`:443-472` / `:209-255`（嵌套 4 层 + 三次重复目录遍历）、`lib/src/update/release.dart:173-246`（74 行/5 参）
