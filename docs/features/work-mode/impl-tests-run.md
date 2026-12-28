# 工作模式抽样回归测试报告（wm-samples-tests）

- 分支：`port/baocode`，工作目录：`D:\31702\1t-code`
- 执行时间：2026-12-29，环境：Windows 11，Flutter（`/d/DevTool/flutter/bin`）
- 进程前置检查：存在 3 个遗留 `flutter_tester.exe`（PID 36668/45528/27708）与 `baocode.exe`（PID 50644，编排器本体），等待 20s 未退出；未强杀，未阻碍本轮测试执行。

## 结果总览

| # | 命令 | 结果 | 通过 | 失败 | 跳过 | 耗时 |
|---|------|------|------|------|------|------|
| 1 | `flutter test test/workmode` | PASS | 31 | 0 | 0 | 77s |
| 2 | `flutter test test/chat/work_mode_test.dart test/workspace/work_mode_persistence_test.dart test/chat/orchestrator_mode_picker_test.dart test/kernel/acp_plan_mode_test.dart` | PASS | 27 | 0 | 0 | 13s |
| 3 | `flutter test test/update test/l10n test/l10n_test.dart` | PASS | 108 | 0 | 2 | 18s |
| 4 | `dart test packages/one_t_engine` | PASS | 101 | 0 | 0 | 5s |
| 5 | `flutter test test/workmode_e2e` | 不存在 | - | - | - | - |
| 6 | `flutter analyze` | 0 error（678 info / 2 warning） | - | - | - | 9s |

## 明细

### 1) test/workmode（31 通过）
- `ppt_outline_test.dart`（5）：含真实 PowerPoint COM 生成→zip 读取用例。
- `ppt_service_test.dart`（7）：PowerPoint COM 创建/渲染 PNG（1280x720, >5KB）、编辑（update_slide、replace_text/add_slide/delete_slide/set_layout）及错误分支，全部通过。
- `ppt_tools_test.dart`（19）：PPT 工具层用例，全部通过。

### 2) 模式相关（27 通过）
- `work_mode_test.dart`、`work_mode_persistence_test.dart`：通过。
- `orchestrator_mode_picker_test.dart`：含 mode picker 单入口、ChatSession v3 生命周期、ChatHistoryView、parent thread 解析等，全部通过。
- `acp_plan_mode_test.dart`：通过。

### 3) update + l10n（108 通过 / 2 跳过）
- `test/update`：update_manifest、update_signature、installer、update_controller、update_service 等全部通过；离线/无 shell 情况按预期报错。
- 跳过 2 条来自 `test/update/installer_test.dart:382,413` 的 `skip: Platform.isWindows`（非 Windows 专用安装分支，属预期跳过，非失败）。
- `test/l10n` 与 `test/l10n_test.dart`（含键盘快捷键中文标题、数据目录、Claude Code 审批本地化等）：全部通过。

### 4) packages/one_t_engine（101 通过）
- `dart test` 在包目录运行，101 通过（含新增 `tool_images_test.dart`），5s。

### 5) test/workmode_e2e
- 目录不存在，未执行。

### 6) flutter analyze
- 共 680 条：**error 0**，warning 2，info 678。
- warning（均位于本轮新增测试文件，属代码清洁度提示，非功能失败）：
  - `test/chat/work_mode_test.dart:40` — `unused_element_parameter`（可选参数 `sid` 未被传入）
  - `test/workspace/work_mode_persistence_test.dart:11` — `unused_import`（`package:flutter/material.dart` 未使用）
- 未修改任何源码/测试。

## 结论

- 工作模式与 GitHub 更新改动引入的测试失败：**无（0 条）**。
- 上游既有 Windows 环境失败：**无**（2 条 Windows 跳过为预期）。
- `flutter analyze`：**0 error**；仅 2 处新增测试的 unused 警告，建议后续清理（不影响构建/测试）。
- 遗留 `flutter_tester.exe` 进程非本轮产生，未处理。
