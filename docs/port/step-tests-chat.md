# Step tests-chat：test/chat、test/theme、test/l10n、test/tips 品牌/文案断言同步

范围：仅修改 `test/chat/**`、`test/theme/**`、`test/l10n/**`、`test/tips/**` 与本文档。

## 改动清单（4 个测试文件）

1. `test/tips/feature_tips_controller_test.dart:397`
   - `'BaoCode was updated to 1.2.0. ...'` → `'1t-code was updated to 1.2.0. ...'`
   - 依据：`lib/l10n/app_en.arb` 的 `tipsUpdated` 已由 t1-l10n-brand 改为 `1t-code was updated to {version}...`。
2. `test/chat/orchestrator_mode_picker_test.dart:305,327,358`
   - `exited BaoCode Orchestrator Mode` → `exited 1t-code Orchestrator Mode`
   - `BaoCode Orchestrator Mode active` → `1t-code Orchestrator Mode active`
   - 依据：`lib/orchestrator/orchestrator_runtime.dart:2280/2292` 已改为 `1t-code Orchestrator Mode`；`lib/chat/chat_session.dart:1746-1747` 兼容新旧前缀。
3. `test/chat/reply_image_test.dart:249,590`
   - 用例标题 `'BaoCode branding'` → `'1t-code branding'`；样例标题文本 `你好 **BaoCode**` → `你好 **1t-code**`（仅样例数据，无像素断言依赖该文本）。
   - 依据：`lib/chat/widgets/reply_image.dart:515` 品牌落款已切至 `1t-code`，`bao_wordmark.dart:17` label 为 `1t-code`。
4. `test/chat/spaced_image_markdown_test.dart:62,64`
   - 路径夹具 `C:/Program Files/BaoCode/config.json` → `C:/Program Files/1t-code/config.json`（输入与期望同步）。
   - 纯路径解析夹具，非产品数据目录断言，保持格式行为等价。

## 检查后保留（非品牌/非路径断言，或断言当前实现未变）

- `test/theme/linux_code_fonts_test.dart:60`（`startsWith('BaoCodeCodeFont')`）与 `test/theme/linux_ui_fallbacks_test.dart:51`（`startsWith('BaoCodeUiFallback')`）：断言 `lib/theme/linux_code_fonts.dart` 内部字体 alias 前缀，非用户可见产品名；源码未改名，保留。
- `package:baocode/...` 导入路径：pubspec 包名未改（t1-build-identity 说明保留），所有测试导入不动。
- `MethodChannel('baocode/window')`、`BAOCODE_*` 环境变量、`@baocode/kernel-*` / `@baocode/plugin-*` 插件包名、`mcp__baocode__*` 工具名：协议/内部标识，Dart 与原生/插件侧共享，保留。
- `Directory.systemTemp.createTemp('baocode_...')` 临时目录前缀：仅测试临时命名，不涉及用户数据目录，保留。
- 路径夹具中的 `Application Support/baocode/...`、`AppData/Roaming/baocode/...`（`paste_store_test.dart`、`content_image_test.dart`、`spaced_image_markdown_test.dart`）：测试 `ClaudeLaunch.readRule` / markdown 链接解析对任意路径的纯字符串变换，与产品数据目录无关，保留。
- `parseSelectedLink('www.github.com/baocode-dev/baocode')`（`selected_link_test.dart`）、`https://baocode.dev` 链接识别夹具（`file_link_test.dart`、`side_panel_test.dart`）：通用 URL 解析/识别夹具，不依赖产品端点行为，保留。
- `test/tips/star_prompt_test.dart`：仅断言 `opened == [StarPrompt.repository]`（常量引用），随 `lib/tips/star_prompt.dart` 变动自动适配，无需修改；当前源码中的仓库 URL 仍为旧值，属 `lib/tips` 改造者范围。
- 数据目录断言：本范围测试均通过 `DataDirectory.current` / 注入临时 `DataDirectory(temp.path)`，无硬编码 `~/.baocode` 或平台 app data 目录断言；t1-datadir 将默认路径改为 `~/.1t-code` 后这些测试自动适配（静态核对 `DataDirectory.current.pastesDir` 用法；尝试补跑 `test/chat/paste_store_test.dart` 时因并行构建锁 `build/native_assets/windows/bao_onig.dll` 受阻，未取得结果）。

## 测试抽样结果

环境：`export PATH="/d/DevTool/flutter/bin:$PATH:/d/.cargo/bin"`（缺 `/d/.cargo/bin` 时 native assets 构建 `rustup` 失败，属环境依赖）。

- `flutter test test/tips test/l10n`：**30/30 全部通过**（feature_tips_controller_test、star_prompt_test、file_manager_name_test）。
- `flutter test test/chat/orchestrator_mode_picker_test.dart test/chat/spaced_image_markdown_test.dart test/chat/reply_image_test.dart`：**21/21 全部通过**。
- `flutter test test/theme`：**133 通过，3 失败**，失败项与本次改动无关：
  - `test/theme/icon_registry_test.dart` 2 例：`tearDown` 删除临时目录 `icons...` 时 Windows 报 `PathAccessException (errno 32，另一个程序正在使用此文件)`，属测试清理的环境性/Windows 文件占用问题，非断言失败，未改断言。
  - `test/theme/theme_sweep_test.dart` 1 例：首次整目录并行运行时失败；单独重跑时被其他并行子代理占用的 `build/native_assets/windows/bao_onig.dll` 文件锁阻断（`Flutter failed to delete file ... bao_onig.dll`），未取得稳定结果，归属并行构建/环境锁，非本 slice 改动导致。
