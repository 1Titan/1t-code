# 1t-code

## 项目说明
- 用 Dart 3 实现的 TUI 优先 coding agent harness（对标 Claude Code 与 Codex）。
- 技术栈：Dart SDK ^3.6.0，无第三方运行时依赖，dev 依赖仅 `test`。
- 目录结构：`bin/` 入口、`lib/src/` 核心模块、`test/` 测试、`tool/` 基准与发布脚本、`docs/` 文档、`scripts/` 安装脚本。
- 构建/测试：`dart analyze`、`dart test`、`dart compile exe bin/1t.dart -o build/1t.exe`。

## 规则
- 禁止生成无意义注释（不写“定义变量”“返回结果”这类重复代码的注释）。
- 每个子模块都要有 README.md 介绍其职责与用法（新增子模块时补齐）。
- 禁止讨好用户，直接给出事实、方案与验证结果。
