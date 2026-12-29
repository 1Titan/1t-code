# 1t-code 架构文档总索引

本目录是 1t-code 桌面版的完整架构说明：**10 个领域文档 + 跨层流程文档**，配套**离线交互式 HTML 架构图**（分层架构图 + 跨层流程图，`file://` 直接可开，无需联网、无外部依赖）。所有引用路径均经 `tools/verify.mjs` 校验为仓库中真实存在的文件或目录。

- 计划与任务：[../PLAN.md](../PLAN.md)　｜　规格全文：[../SPEC.md](../SPEC.md)
- 校验记录：[VALIDATION.md](VALIDATION.md)　｜　验收报告：[ACCEPTANCE.md](ACCEPTANCE.md)
- docs 子系统登记：[../README.md](../README.md)

## 1. 打开交互式架构图

直接用浏览器打开 **`docs/architecture/index.html`**：

- 方式一：在文件管理器里双击 `docs/architecture/index.html`（Windows 上即用默认浏览器打开 `file:///…/docs/architecture/index.html`）。
- 方式二：命令行打开（Windows）：

```bash
start "" "docs/architecture/index.html"
# 或指定浏览器
"/c/Program Files (x86)/Microsoft/Edge/Application/msedge.exe" "file:///D:/31702/1t-code/docs/architecture/index.html"
```

页面全部通过经典 `<script>` 标签按序加载同目录下的 `data/*.js` 与 `app.js`，不使用 `module`/`import`/`fetch`/XHR/CDN/外链字体或图片，因此离线可用。

功能：分层架构图（5 层 10 个领域卡片、依赖连线、双向边错开、环处理）、点击/键盘查看领域详情、搜索（领域与流程）、缩放（按钮/滚轮）与拖拽平移/重置、流程视图（F01–F08 步骤时间线、上一步/下一步/自动播放）。

## 2. 领域清单（D01–D10）

层顺序（自上而下）：`presentation` → `logic` → `runtime` → `native` → `infra`。

| id | slug | 层 | 中文名 | 文件数 | 文档 | 数据 |
|---|---|---|---|---|---|---|
| D01 | D01-shell-ui | presentation | 外壳与工作台 UI | 77 | [domains/D01-shell-ui.md](domains/D01-shell-ui.md) | [data/D01-shell-ui.js](data/D01-shell-ui.js) |
| D02 | D02-chat-models | presentation | 对话与模型 | 296 | [domains/D02-chat-models.md](domains/D02-chat-models.md) | [data/D02-chat-models.js](data/D02-chat-models.js) |
| D03 | D03-kernel-collab | logic | 内核与协作 | 203 | [domains/D03-kernel-collab.md](domains/D03-kernel-collab.md) | [data/D03-kernel-collab.js](data/D03-kernel-collab.js) |
| D04 | D04-ide-editor | logic | IDE 与编辑器 | 499 | [domains/D04-ide-editor.md](domains/D04-ide-editor.md) | [data/D04-ide-editor.js](data/D04-ide-editor.js) |
| D05 | D05-terminal-native | native | 终端与原生 | 106 | [domains/D05-terminal-native.md](domains/D05-terminal-native.md) | [data/D05-terminal-native.js](data/D05-terminal-native.js) |
| D06 | D06-remote-network | runtime | 远程与网络 | 163 | [domains/D06-remote-network.md](domains/D06-remote-network.md) | [data/D06-remote-network.js](data/D06-remote-network.js) |
| D07 | D07-browser-debug | logic | 浏览器与调试 | 88 | [domains/D07-browser-debug.md](domains/D07-browser-debug.md) | [data/D07-browser-debug.js](data/D07-browser-debug.js) |
| D08 | D08-platform-data | infra | 平台与数据 | 123 | [domains/D08-platform-data.md](domains/D08-platform-data.md) | [data/D08-platform-data.js](data/D08-platform-data.js) |
| D09 | D09-engine-host | runtime | 引擎与内核宿主 | 280 | [domains/D09-engine-host.md](domains/D09-engine-host.md) | [data/D09-engine-host.js](data/D09-engine-host.js) |
| D10 | D10-build-release | infra | 构建与发布 | 1694 | [domains/D10-build-release.md](domains/D10-build-release.md) | [data/D10-build-release.js](data/D10-build-release.js) |

合计 10 个领域、3529 个文件（各域 `stats.files` 之和）。

## 3. 跨层关键流程（D11，F01–F08）

D11 只提供流程文档与流程数据（`window.ARCH_FLOWS`），不作为领域卡片出现在分层图中。

| id | 名称 | 步数 | 说明 |
|---|---|---|---|
| F01 | 应用启动与数据目录解析 | 11 | 原生 Runner 启动 Dart `main`，解析 `~/.1t-code`，加载设置/代理/内核/工作区与后台服务 |
| F02 | Agent 对话回合与工具调用 | 9 | 输入 → KernelTurn → 选择内核 → 引擎流式调用模型与工具 → KernelEvent 渲染与持久化 |
| F03 | 编排器 Plan+QA 门禁与 Board | 9 | 编排计划 propose → QA review → approve → 派生 worker → Board 事件板 → 视图展示 |
| F04 | SSH 远程主机项目 | 8 | 打开 `ssh://` 项目，远端 `baocode-server`，文件/Git/终端/LSP 透明远程 |
| F05 | 手机配对与 Link/iroh | 8 | LinkHost + bao_link 配对，bao_iroh QUIC/中继，WorkspaceBridge 同步会话 |
| F06 | 自动更新与发布 | 7 | CI 发布签名清单 → UpdateService 校验 SHA-256/Ed25519 → 安装重启 |
| F07 | 浏览器扩展桥与网页自动化 | 7 | `browser_*` 工具 → BrowserBridge socket → native messaging host → CDP → 记录落盘 |
| F08 | 内核插件安装与 Bun 宿主 | 8 | 插件安装写入数据目录 → BunRuntime 与 kernel host → JSON-RPC → PluginKernel 代理会话 |

流程完整步骤、依赖关系与文档依据见 [domains/D11-cross-flows.md](domains/D11-cross-flows.md)，流程数据见 [data/D11-flows.js](data/D11-flows.js)。

## 4. 数据契约摘要

所有数据文件均为纯静态经典脚本（无 `export`/`import`、无模板字符串、UTF-8 无 BOM），只向 `window` 挂载以下三个全局量：

- `window.ARCH_DOMAINS`（`data/D01-shell-ui.js` … `data/D10-build-release.js`）：数组，每项 `{ id, slug, name, layer, summary, paths[], responsibilities[], keyFiles[{path, role}], dependencies[], components[{name, desc}], stats{files, lines} }`。`dependencies` 严格等于 SPEC A 的固定依赖表；`keyFiles` 8–15 条且 `path` 为真实文件；`paths` 1–8 条且真实存在。
- `window.ARCH_FLOWS`（`data/D11-flows.js`）：数组，8 条 `{ id:"F01".."F08", name, desc, steps[{from, to, fromLabel?, toLabel?, label}] }`；`from`/`to` 为 `"D01"`..`"D10"`，每条 4–12 步。
- `window.ARCH_META`（`data/manifest.js`）：`{ schemaVersion:1, generatedAt:"2026-12-29", title, subtitle, layers[5], domains[{id, slug, name, layer, files, doc, data}], flows[{id, name, stepCount}], totals{domains:10, flows:8, files:3529} }`。

`index.html` 的加载顺序固定为：`data/D01-shell-ui.js` … `data/D10-build-release.js` → `data/D11-flows.js` → `data/manifest.js` → `app.js`。

## 5. 校验命令

在仓库根目录运行：

```bash
# 主校验（纯 Node 内置模块；394 项断言，PASS 退出码 0）
node docs/architecture/tools/verify.mjs

# JS 语法检查
node --check docs/architecture/app.js && for f in docs/architecture/data/*.js; do node --check "$f" || exit 1; done

# 离线约束检查（两条均应无输出，退出码 1）
grep -nE '<(script|link|img)[^>]+(src|href)=["'\'']https?://' docs/architecture/index.html
grep -nE 'fetch\(|XMLHttpRequest|type=["'\'']module' docs/architecture/app.js docs/architecture/index.html

# 可选：Edge 无头渲染检查（输出 DOM 应含 10 个领域卡片）
"/c/Program Files (x86)/Microsoft/Edge/Application/msedge.exe" --headless=new --disable-gpu \
  --user-data-dir="$TEMP/1t-arch-edge-check" --dump-dom \
  "file:///D:/31702/1t-code/docs/architecture/index.html"
```

## 6. 文件全列表

### 顶层文件

| 文件 | 说明 |
|---|---|
| [index.html](index.html) | 离线交互式架构图入口页面 |
| [style.css](style.css) | 深色主题样式与响应式布局 |
| [app.js](app.js) | 渲染与交互逻辑（分层图、SVG 连线、详情、搜索、缩放平移、流程视图） |
| [README.md](README.md) | 本总索引 |
| [VALIDATION.md](VALIDATION.md) | 校验记录（命令、断言统计、观察项） |
| [ACCEPTANCE.md](ACCEPTANCE.md) | 验收报告（A1–A14 逐条核验结果） |

### 领域文档（`domains/`，11 篇）

[D01-shell-ui.md](domains/D01-shell-ui.md)、[D02-chat-models.md](domains/D02-chat-models.md)、[D03-kernel-collab.md](domains/D03-kernel-collab.md)、[D04-ide-editor.md](domains/D04-ide-editor.md)、[D05-terminal-native.md](domains/D05-terminal-native.md)、[D06-remote-network.md](domains/D06-remote-network.md)、[D07-browser-debug.md](domains/D07-browser-debug.md)、[D08-platform-data.md](domains/D08-platform-data.md)、[D09-engine-host.md](domains/D09-engine-host.md)、[D10-build-release.md](domains/D10-build-release.md)、[D11-cross-flows.md](domains/D11-cross-flows.md)。

### 数据文件（`data/`，12 个）

[D01-shell-ui.js](data/D01-shell-ui.js)、[D02-chat-models.js](data/D02-chat-models.js)、[D03-kernel-collab.js](data/D03-kernel-collab.js)、[D04-ide-editor.js](data/D04-ide-editor.js)、[D05-terminal-native.js](data/D05-terminal-native.js)、[D06-remote-network.js](data/D06-remote-network.js)、[D07-browser-debug.js](data/D07-browser-debug.js)、[D08-platform-data.js](data/D08-platform-data.js)、[D09-engine-host.js](data/D09-engine-host.js)、[D10-build-release.js](data/D10-build-release.js)、[D11-flows.js](data/D11-flows.js)、[manifest.js](data/manifest.js)。

### 工具（`tools/`）

- [tools/verify.mjs](tools/verify.mjs) — 校验脚本（`node:fs` / `node:path` / `node:vm` / `node:url`）。

### 相关文档（`docs/`）

- [../PLAN.md](../PLAN.md) — 批准版计划 v6（目标、架构、步骤、任务、验收）
- [../SPEC.md](../SPEC.md) — 批准版规格 v6（A–H 节与验收）
- [../README.md](../README.md) — docs 子系统登记索引
