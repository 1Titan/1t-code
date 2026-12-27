# update

自更新与发布产物生成。

- `updater.dart`：`runUpdate` 检查清单、校验 SHA-256、`--apply` 替换当前可执行文件。
- `release.dart`：`buildRelease` 生成各平台压缩包与 Homebrew / Scoop / winget 清单。
