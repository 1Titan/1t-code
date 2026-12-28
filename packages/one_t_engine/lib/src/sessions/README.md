# sessions

会话持久化、搜索与 git worktree 隔离。

- `store.dart`：单文件会话 JSON，路径 `~/.1t-code/session/<project>/<timestamp>/<sessionId>.json`（`<project>` = 目录名 + 路径哈希前 8 位，`<timestamp>` = `YYYY-MM-DDTHH-mm-ss.ffffff`）；提供 `create`/`open`/`append`/`loadEvents`/`flush`/`snapshot`/`rewindTo`/`fork`/`listSessions`/`searchSessions`。
- `search_index.dart`：倒排索引（ASCII 词 + CJK 单字/二元组）。
- `worktree.dart`：子代理 `isolation: worktree` 的创建、变更检测与清理。
