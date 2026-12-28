# 工作模式 PPT 工具核心实现（wm-ppt-core）

范围：`lib/workmode/**`、`assets/workmode/*.ps1`、`pubspec.yaml`（assets + archive 直接依赖）、`test/workmode/**`。
目标：让模型「看到」PPT（渲染 PNG 作为工具结果图片），并按大纲/编辑动作安全地创建与修改演示文稿。

## 1. 公开 API（`lib/workmode/workmode.dart`）

```dart
// 服务（纯 Dart；outline 不需 PowerPoint）
class PptService {
  PptService({String? scriptsDir, Directory? tempRoot, String? powershellPath,
              bool? powerPointAvailable, Duration timeout = const Duration(seconds: 180)});
  static bool detectPowerPoint();
  bool get powerPointAvailable;
  String scriptPath(String name);                       // ppt_render.ps1 / ppt_build.ps1 / ppt_edit.ps1
  Future<PptOutline> outline(String pptxPath);          // zip+xml，按 p:sldIdLst 顺序，含标题/副标题/要点/备注/EMU 尺寸
  Future<List<PptSlideImage>> render(String pptxPath, {List<int>? slides, int width = 1280, int? height});
  Future<String> create(String outlineJsonPath, String outPptx);     // 16:9 新建，返回摘要
  Future<PptEditResult> editAction(String pptxPath, String actionJsonPath);
  Future<String> edit(String pptxPath, String actionJsonPath);       // 返回摘要文本
  Future<String> writeTempJson(Object content, {String prefix});     // 写 UTF-8 JSON 临时文件
}

// 工具工厂（供内核注册）
List<BaseTool> oneTEngineWorkTools({required String cwd, PptService? service});
List<ClaudeSdkTool> claudeSdkWorkTools({required String cwd, PptService? service});

// 工具核心（与协议无关，方便测试/复用）
Future<PptToolOutput> runPptView({required String cwd, required Map<String,Object?> input, required PptService service});
Future<PptToolOutput> runPptEdit({required String cwd, required Map<String,Object?> input, required PptService service});
```

- 工具名：`ppt`（`Risk.readOnly`，`kind: ToolKind.read`）与 `ppt_edit`（`Risk.write`，`kind: ToolKind.edit`）；Claude SDK 版 `alwaysLoad: true`。
- `oneTEngineWorkTools` 在 `one_t_engine_kernel.dart:669` 以 `options.tools.registerAll(...)` 注册；`claudeSdkWorkTools` 在 `claude_code_kernel.dart:943` 以 `ClaudeSdkTools.register` 注册，签名与调用一致。
- 模型结果：`ToolResult(content, images: [ImageAttachment(mediaType: 'image/png', base64: ...)])`（one_t_engine，由 wm-ppt-engine 提供）；Claude SDK 返回 `[claudeSdkText(...), claudeSdkImage(base64, 'image/png'), ...]`。
- 工具可见文本：大纲（每页标题/要点/备注）+ 已渲染 PNG 的绝对路径与尺寸 + 「请检查渲染图」提示。

## 2. 工具参数契约

`ppt`：`{path, action: outline|render|full|page, slides?: [int], width?: 256..2560}`；`outline` 仅文本；`render/full/page` 自动在工具结果中附带 PNG 图片；`page` 默认第 1 页且只允许 1 页。单次最多 8 页：显式 `slides` 超过 8 页报错提示分批；省略时只渲染前 8 页并注明总页数。无 PowerPoint 时 `render` 返回 `isError` 且带「PowerPoint 不可用/未安装」+ 大纲文本降级。

`ppt_edit`：`{path, action: create|update_slide|replace_text|add_slide|delete_slide|set_title|set_layout, outline?, slide?, title?, subtitle?, bullets?, notes?, find?, replace?, afterSlide?, layout?, width?}`。
- `create`：`outline` 为数组或 `{slides:[...], theme:{background,titleColor,textColor,accentColor,font}}`；`path` 无 `.pptx` 后缀自动补全；完成后自动解析大纲并渲染前 8 页。
- 其余动作走 `ppt_edit.ps1`，返回 `affectedSlides` 后自动重新渲染受影响页并附 PNG 与变更摘要；`replace_text` 无匹配时（未改文件）返回 `isError` 提示先用 outline 核对文字；`delete_slide` 返回删除后的相邻页以便查看。
- 工具描述写明强制流程：改前先看（outline + render）、保留模板最小必要修改、改后必看新渲染图核对版式；单次 8 页上限。

## 3. PowerShell 脚本（`assets/workmode/`，UTF-8 BOM，PS 5.1/7）

| 脚本 | 参数 | stdout JSON | 说明 |
|---|---|---|---|
| `ppt_render.ps1` | `-Path -OutDir [-Slides "1,3-4"] [-Width 1280] [-Height 720]` | `{"ok":true,"width":..,"height":..,"slides":[{"slide":1,"path":"..","width":..,"height":..}]}` | 导出 PNG；`Presentations.Open(..., WithWindow=msoFalse)` |
| `ppt_build.ps1` | `-OutlineFile -OutPath` | `{"ok":true,"path":"..","slides":N}` | 16:9（960×540pt）；主题色/字体/备注；标题页 `ppLayoutTitle`、内容页 `TitleOnly`+要点文本框（项目符号）；`layout: title|section|title_content|blank` |
| `ppt_edit.ps1` | `-Path -ActionFile` | `{"ok":true,"action":"..","summary":"..","affectedSlides":[..],"slideCount":N}` | update_slide / set_title / replace_text（含备注页）/ add_slide / delete_slide / set_layout（中英文版式名或 1 起序号） |

修正的原型问题：不复用 `Visible=msoFalse`（PowerPoint 拒绝），启动后可见并最小化（仅本进程启动的实例）；只打开/关闭自己的 presentation，仅当调用前无 POWERPNT 时才 `Quit()`；`finally` 中只 Kill 本次新出现的 POWERPNT PID（并释放 COM 对象 + GC）；错误写 stderr（英文）且退出码非 0（2=PowerPoint 不可用/未安装，3=COM/参数错误，4=文件不存在）；正常输出为单行 JSON 到 stdout（UTF-8）。Dart 端以 UTF-8 解码 stdout/stderr，解析退出码映射为 `PptException`（含「PowerPoint 不可用/未安装」）。

脚本定位 `scriptPath`：`BAOCODE_WORKMODE_DIR` 环境变量 → 构造 `scriptsDir` → `<exe>/data/flutter_assets/assets/workmode/`（macOS 加 `App.framework/Resources/...`）→ `cwd/assets/workmode/`（含向上 4 层查找）。`assets/workmode/` 已加入 `pubspec.yaml` 的 `flutter.assets`。

## 4. 依赖与 pubspec 改动

- `dependencies` 增加 `archive: ^4.7.1`（原为 transitive，改为直接依赖）；`flutter.assets` 增加 `- assets/workmode/`。`flutter pub get --offline` 成功。
- 实际依赖 `xml: ^7.0.1`、`archive`、`crypto`（sha1 计算渲染目录 hash，已是直接依赖）、`path`；渲染 PNG 位于 `<TEMP>/1t-code-ppt/<sha1(absPath)前12位>/slide-NN.png`。

## 5. 测试（`test/workmode/`，共 31 个用例全部通过）

- `ppt_outline_test.dart`（5）：合成 pptx 验证 `p:sldIdLst` 顺序（文件名乱序）、多 run 拼接、标题/副标题/要点/备注、尺寸 16:9；缺 presentation rels 时按 slideN.xml 回退 + 首形状作标题；缺文件/非 zip/无 ppt/ 报错；无 PowerPoint 时 outline 可用、render 报「PowerPoint 不可用/未安装」；COM 生成真实样例 pptx 后 zip 解析读回中文标题/要点/备注（无 Windows/Office 时 skip）。
- `ppt_service_test.dart`（7，COM 部分 4 个在无 Windows/PowerPoint 时 skip）：scriptPath 定位 + BOM；无 COM 下的报错路径；真实 COM：create→render（1280×720、PNG 签名、>5KB、两页字节不同、`slides:[2]` + width 960→960×540）；update_slide 后 outline 文本变化且重渲染字节不同；replace_text / add_slide / set_title / set_layout / delete_slide 全链路；非法页码/未知动作报错、replace 无匹配不改文件。
- `ppt_tools_test.dart`（19）：`runPptView`（outline/render/full/page、8 页上限、越界、width、无 PowerPoint 降级）；`runPptEdit`（create 数组/对象、update/add/delete/set_title/set_layout/replace_text、无匹配 isError、参数校验不触达 PowerPoint）；`oneTEngineWorkTools`（risk、schema 校验、`ToolResult.images` 非空且 base64 正确）；`claudeSdkWorkTools`（元数据、MCP text+image 块、异常、`ClaudeSdkTools.handle('tools/call')` 返回 image 块）。

验证命令：`flutter analyze lib/workmode test/workmode` → No issues found；`flutter test test/workmode` → 31 passed（约 64s）。COM 实测：脚本直接调用与 Dart 测试均通过，测试结束后无残留 POWERPNT 进程。

## 6. 已知限制

- 渲染/创建/编辑仅支持 Windows + 已安装 Microsoft PowerPoint；其他平台或未安装时仅 `outline` 文本模式可用。
- `replace_text` 覆盖普通文本框与备注页，不处理表格单元格与图表内文字；整形状文本替换会丢失局部 run 级格式（保留段落/字体主体）。
- `set_layout` 通过版式名（中/英文）或 CustomLayouts 序号匹配；非默认主题的版式名可能需用序号。
- 渲染图片保存在系统临时目录，由 OS 清理；单次工具调用最多 8 张 PNG（约 1500 token/张）。
