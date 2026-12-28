# wm-update-github：远程更新走 GitHub Releases

## 结论

1t-code 的自动更新默认从 GitHub Releases 读取清单，安装包与清单由自己的 Ed25519 密钥签名，发布由新增的 `.github/workflows/release.yml` 完成。

## 改动

- `lib/update/update_manifest.dart`
  - `defaultManifestUrl = 'https://github.com/1Titan/1t-code/releases/latest/download/update-manifest.json'`。
  - `UpdateUrlPolicy.domain = 'github.com'`；`allows()` 只校验清单里的初始链接（`HttpClient` 自动跟随 302 到 `release-assets.githubusercontent.com` / `objects.githubusercontent.com`，不再校验最终域，下载内容由 size + SHA-256 + Ed25519 签名保证）。
  - `extraOrigins` 分支同样拒绝带 userinfo 的链接；`ONE_T_UPDATE_URL`（兼容 `BAOCODE_UPDATE_URL`）覆盖机制保留。
- `lib/update/update_signature.dart`
  - `updatePublicKey` 写入新生成的 Ed25519 公钥：`7zxpfmFFnWkXyLMYPtlQYMgEsvxq9CT3Yr1DVt700Ek=`。
  - 私钥私存于 `C:\Users\31702\.1t-code\signing.key`（不在仓库内，不打印内容）。
  - 插件注册表 / 插件安装器 / `publish_plugins.dart` 复用 `updatePublicKey` 作为默认公钥；注册表默认 URL 为空、不联网，`checks.yml` 的插件冒烟使用 `--no-sign`，因此不受影响。将来启用独立插件注册表时建议拆出独立常量。
- `tool/release_manifest.dart`
  - 私钥来源：`ONE_T_SIGNING_KEY`（值可为路径或 base64 seed）→ 旧名 `BAOCODE_UPDATE_SIGNING_KEY` → 默认 `%USERPROFILE%\.1t-code\signing.key`（非 Windows 为 `$HOME/.1t-code/signing.key`）。
  - 默认输出：`build/installers/update-manifest.json`（可用 `--manifest` 覆盖）。
  - 签名前仍强制校验公钥与 `updatePublicKey` 一致；资产 URL 为 `https://github.com/1Titan/1t-code/releases/download/v<marketing>/<文件名>?sha256=<前16位>`。
- `.github/workflows/release.yml`（新建）
  - 触发：push tag `v*`、`workflow_dispatch`。
  - `check`：pubspec 版本 == `lib/update/version.dart` 的 `appVersionString`，tag 必须为 `v<marketing>`。
  - `windows`：windows-latest，克隆 Flutter 3.47.5、安装 Inno Setup 6 / Bun 1.4.2 / Rust（复用 `bao-iroh-prebuilt` 与 `setup-rust` action），`dart run tool/build_windows.dart`，用 `secrets.ONE_T_SIGNING_KEY` 签名生成 `update-manifest.json`，`gh release create` 先上传 `1t-code-<ver>-setup.exe`，再 `gh release upload` 上传 `update-manifest.json`（清单最后到）。`workflow_dispatch` 仅构建并上传 artifact（也可用于验证构建）。
- 测试
  - `test/update/update_manifest_test.dart`：默认 URL、`domain`、GitHub 链接放行、非 https / 相似域名 / 端口 / userinfo 拒绝。
  - `test/update/update_signature_test.dart`：`updatePublicKey` 非空且为 32 字节 base64，随机密钥签名不被默认公钥接受，显式空公钥不验签。
  - `test/update/installer_test.dart`：`_release()` 用 `UpdateUrlPolicy.forManifest` 放行 `updates.1t-code.test` 测试源（此前依赖空 domain 的旧行为）。
  - `test/update/update_controller_test.dart`：补 `make()` 以避开重复 dispose（与更新源无关的既有用例问题）。
- 文档：`docs/auto-update.md` 改写为 GitHub Releases 方案说明。

## 验证

- `flutter analyze lib/update tool/release_manifest.dart test/update`：0 error（2 条既有 `material.dart` deprecation info）。
- `flutter test test/update`：82 通过，2 跳过，0 失败。
- `dart run tool/release_manifest.dart --generate-key C:/Users/31702/.1t-code/signing.key` 生成密钥；不带环境变量执行签名冒烟成功（默认读取 `%USERPROFILE%\.1t-code\signing.key`）。

## 未验证项

- 真实 GitHub release 端到端（push tag → workflow → 安装检出新版本 → 自动下载安装）未跑：需要仓库管理员配置 `ONE_T_SIGNING_KEY` secret、公开发布 `v2.0.20` 或更高版本，并提升 pubspec/version.dart 版本号。
- Windows 上 `flutter build windows` 的 CI 构建耗时与环境（Inno Setup 安装、OpenSSH 下载、远程 server 构建）未在 Actions 上实际跑过。
- `checks.yml`、`build_windows.dart` 无需改动，未改动。
