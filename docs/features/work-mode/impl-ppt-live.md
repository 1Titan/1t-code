# Work Mode · PPT 实时总线与控制器（ss-ppt-live）

文件：`lib/workmode/live/ppt_work_bus.dart`（纯 Dart，仅 `dart:async`）、
`lib/workmode/live/ppt_work_controller.dart`（`ChangeNotifier`）、`lib/workmode/workmode.dart`（re-export `live/*`）、
`lib/workmode/ppt/ppt_tools.dart`（`path` 可省略 + 活动事件）。

## PptWorkBus（进程级单例 `PptWorkBus.instance`）

- `String? get activePath` / `void setActivePath(String? path)`（空白视为 null）
- `Stream<PptToolActivity> get activity`（broadcast）/ `reportActivity(PptToolActivity a)`
- `Stream<String> get filesChanged`（broadcast）/ `reportFilesChanged(String path)`
- `enum PptActivityPhase { started, completed }`
- `PptToolActivity { phase, tool, path, action, slide, input, ok, message, page }`

## PptWorkController

构造：`PptWorkController({PptService? service, Duration debounce = 500ms})`；自动订阅 `activity` 与
`filesChanged`，`dispose()` / `disposeBus()` 取消订阅与定时器。
状态：`activePath`、`outline`、`renderPaths`（`Map<int,String>`，1 基页号 → PNG 路径）、`selectedPage`（默认 1）、
`busy`、`error`、`liveActivity`、`isOpen`。
方法：
- `open(String path)`：校验存在 → outline + 渲染首页 → `bus.setActivePath` → notify
- `createNew({String title = '未命名演示文稿', String? savePath})`：默认存
  `~/1t-code/presentations/presentation-<时间戳>.pptx`（自动建目录）→ create → open
- `close()`：清空状态并把 `bus.activePath` 置 null
- `selectPage(int page)`：切页，未缓存时懒渲染
- `updateSlide(page, {title, bulletsText, notesText, debounce = true})`：仅保存变更字段；`bulletsText`
  按行拆为 bullets；500ms 防抖合并连续键入；`update_slide` → 重新 outline/渲染该页 → `reportFilesChanged` → notify
- `addSlide({int? after})` / `deleteSlide(int page)` / `flushPending()` / `refresh()`（重新 outline + 渲染选中页）
总线联动：`activity` 仅处理 `tool == 'ppt_edit'` 且 path 为空或等于 `activePath`：`started` → `liveActivity`；
`completed` 成功 → 清除并 `refresh()`（并渲染受影响页 `page`），失败 → `error`。`filesChanged` 外部改动当前路径时
200ms 防抖 `refresh()`；自身保存用计数抑制避免循环刷新。

## 工具默认 path 与活动事件

- `ppt` / `ppt_edit` schema：`required: ['action']`，`path` 描述注明「省略时使用侧边栏当前打开的 PPT」。
- 执行时 `path` 为空取 `PptWorkBus.instance.activePath`；仍为空返回 `kPptNoActivePathMessage`
  （「未打开 PPT：请先在侧边栏打开或新建演示文稿，或传入 path」）。
- `ppt_edit`：执行前 `reportActivity(started, tool: 'ppt_edit', path, action, slide, input)`；成功
  `completed(ok: true, page: 受影响页, message)` + `reportFilesChanged(path)`；失败（含校验/noop replace_text）
  `completed(ok: false, message)`，不发 filesChanged。`ppt` 只读不报 activity。返回类型与两个 tools 工厂签名不变。

## 验证

```bash
export PATH="/d/DevTool/flutter/bin:$PATH:/d/.cargo/bin"
cd /d/31702/1t-code
flutter analyze lib/workmode
flutter test test/workmode
```
