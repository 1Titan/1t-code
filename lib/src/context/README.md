# context

系统提示词、记忆与项目规则。

- `context.dart`：`dataHome`/`stateHome`/`projectDataHome` 路径约定；`loadMemoryFiles`、`loadProjectInstructionFiles`（含 `@path` 引用展开）、`buildSystemPrompt`、token 估算与微压缩/摘要压缩。
- `memory.dart`：用户记忆 `~/.1t-code/1t.md` 的读写（`MemoryStore`）、两阶段更新 prompt 与校验（草稿生成 + 校对），去掉病句/错误理解。
- `project_rules.dart`：五条硬性规则定义与增量注入（已有同类规则不重复插入，附回复前自检要求）。
