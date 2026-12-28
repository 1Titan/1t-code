# 自动更新（GitHub Releases）

1t-code 的自动检查与升级：清单地址、URL 策略、签名密钥、发布流程、本地测试与排障。

- 默认清单：`https://github.com/1Titan/1t-code/releases/latest/download/update-manifest.json`
- 下载链接：`https://github.com/1Titan/1t-code/releases/download/v<版本>/<文件名>?sha256=<SHA-256 前 16 位>`
- 代码：`lib/update/`，测试：`test/update/`，发布工具：`tool/release_manifest.dart`
- 发布 workflow：`.github/workflows/release.yml`

## 1. 更新协议

1. `IoUpdateBackend.fetchManifest(url)` GET 清单（30 秒超时，最大 1 MB，`Accept: application/json`，必须 200）。GitHub 对 `latest/download/...` 返回 302 到 `release-assets.githubusercontent.com`（或 `objects.githubusercontent.com`），`HttpClient` 默认跟随重定向（最多 5 跳）。
2. 解析 `UpdateManifest`：
   - `version`（必填，`x.y.z+build`，比较时与当前版本按 marketing + build 排序）；
   - `pubDate`（ISO 可选）、`notes`（String 或 `{en, zh}`）、`minimumVersion`（可选，低于即强制更新）；
   - `platforms.<key>`（`windows-x64`、`windows-arm64`、`macos-arm64`、`macos-x64`、`linux-x64`、`linux-arm64`）→ `{url, size, sha256, signature}`。
   - 单个平台字段错误只让该平台不可用（`assetFor` 抛 `UpdateManifestException`），不影响其它平台。
3. 校验下载链接过 `UpdateUrlPolicy.allows`（见第 2 节）。
4. 下载到 `<数据目录>/updates/<version>/<文件名>.part`（支持 Range 续传），依次校验 size → SHA-256 → Ed25519 签名；失败删除并抛 `UpdateVerificationException`。
5. 校验通过后重命名为最终文件；`UpdateController.restartToUpdate` 下载 → `prepare` → 退出时 `launchArmed` 启动安装器 → 写入 `update.installingVersion`，下次启动检测安装是否完成。

Windows 自更新仅支持 Inno 安装版（可执行文件旁有 `unins000.exe`）：以 `WindowsUpdateInstaller.prepare` 使用 `/SILENT /SUPPRESSMSGBOXES /NORESTART /CLOSEAPPLICATIONS /RELAUNCH /MERGETASKS=!desktopicon /ALLUSERS|/CURRENTUSER /DIR=<app目录> /WAITPID=<pid> /LOG=<updatesDir>\install.log` 启动安装包。按机器安装会触发 UAC。

### 检查时机与设置

- `update.mode`：`default`（自动，启动后 `firstCheckDelay` 默认 10 秒首检、之后每 5 分钟检查）、`manual`（仅手动检查）、`none`（关闭）。
- `configured => manifestUrl.host.isNotEmpty`：release 构建默认启用；debug 构建仅在设置 `ONE_T_UPDATE_URL` 后启用。
- 自动检查失败只写日志；手动检查失败弹错误通知。

## 2. URL 策略

`UpdateUrlPolicy`（`lib/update/update_manifest.dart`）：

- `domain = 'github.com'`：允许 `https://github.com/...`（大小写不敏感，含 `*.github.com` 子域），要求无端口、无 userinfo。
- `forManifest(manifestUrl)`：当清单地址不是默认地址（即通过 `ONE_T_UPDATE_URL` 覆盖，可以是 `http://127.0.0.1:<port>` 等本地/自建源）时，把该清单的 origin 加入 `extraOrigins` 一并放行（同样要求无 userinfo）。
- **只校验清单里的初始链接**：`HttpClient` 跟随 302 后到 `release-assets.githubusercontent.com` / `objects.githubusercontent.com` 的最终 URL 不再检查；文件本身由 size + SHA-256 + Ed25519 签名信任。
- 被拒绝的例子：`http://github.com/...`、`https://github.com:8443/...`、`https://user@github.com/...`、`https://github.com.evil.example/...`、`https://notgithub.com/...`。

## 3. 签名与密钥

- 签名载荷（`UpdateSignature.payload`）：
  ```
  baocode-update-v1
  <version>
  <platform>
  <size>
  <sha256 小写 hex>
  ```
  每行以 `\n` 结尾。算法 Ed25519（`pinenacl`），签名为 base64（64 字节）。
- 公钥常量：`lib/update/update_signature.dart` 的 `updatePublicKey`
  = `7zxpfmFFnWkXyLMYPtlQYMgEsvxq9CT3Yr1DVt700Ek=`。
- 私钥：本地 `%USERPROFILE%\.1t-code\signing.key`（Windows；其它系统 `~/.1t-code/signing.key`），文件内容为一行 32 字节 seed 的 base64。**永不提交进仓库**。
- CI：GitHub Actions secret `ONE_T_SIGNING_KEY`，内容可以是私钥文件内容（base64 seed）或路径。
- `tool/release_manifest.dart` 读取顺序：`ONE_T_SIGNING_KEY` → 旧名 `BAOCODE_UPDATE_SIGNING_KEY` → 默认 `~/.1t-code/signing.key`；签名前强制校验派生公钥等于 `updatePublicKey`，不一致直接失败。
- 生成新密钥（已存在不覆盖）：
  ```sh
  dart run tool/release_manifest.dart --generate-key "$USERPROFILE/.1t-code/signing.key"
  ```
  把打印出的公钥写入 `lib/update/update_signature.dart` 的 `updatePublicKey`。
- 校验当前私钥：
  ```sh
  dart run tool/release_manifest.dart --public-key
  ```
- 注意：`updatePublicKey` 同时被插件注册表/插件安装器（`lib/kernel/plugins/`）与 `tool/publish_plugins.dart` 作为默认签名公钥复用。插件注册表默认地址为空、不联网，因此当前不影响更新；若将来启用独立插件注册表，应为插件拆出独立的公钥常量。
- 泄露后果：拿到私钥的人可以签发被所有已安装 1t-code 接受的更新。泄露后应立即更换密钥并发布新版本。

## 4. 发布流程（tag → workflow → 资产）

1. 用 `tool/bump_version.dart` 同时更新 `pubspec.yaml` 与 `lib/update/version.dart`（两者必须一致，例如 `2.0.20+53`）。版本必须比线上最新 release 高（比较包含 `+build`）。
2. 可选：在 `release-notes/<marketing>.en.md`、`release-notes/<marketing>.zh.md` 写更新说明；workflow 会自动作为 `--notes-en/--notes-zh` 写入清单，英文说明同时作为 GitHub Release 正文。
3. 提交并推送 tag：
   ```sh
   git tag v2.0.20
   git push origin v2.0.20
   ```
4. `.github/workflows/release.yml` 在 `windows-latest` 上：
   - `check`：校验 pubspec 版本 == `version.dart`，tag == `v<marketing>`；
   - 克隆 Flutter 3.47.5、安装 Inno Setup 6、Bun 1.4.2、Rust（`bao-iroh-prebuilt` / `setup-rust`）；
   - `dart run tool/build_windows.dart` 生成 `build/installers/1t-code-<marketing>-setup.exe`；
   - 将 `secrets.ONE_T_SIGNING_KEY` 写入临时文件，执行
     `dart run tool/release_manifest.dart --version <ver> --windows <setup.exe> [--notes-*] --manifest build/installers/update-manifest.json`；
   - `gh release delete v<marketing>`（若存在）后 `gh release create v<marketing> --latest <setup.exe>`，再 `gh release upload v<marketing> update-manifest.json --clobber`。
   - **顺序保证**：先上传安装包，最后上传 `update-manifest.json`，清单出现时安装包已存在。
5. `workflow_dispatch` 仅构建并上传 artifact（不发布 release），用于验证构建。
6. 仓库必须公开，客户端才能匿名访问 `latest/download/update-manifest.json` 与 release 资产。`/releases/latest` 只认非 draft、非 prerelease、创建时间最新的 release。

### 清单示例

```json
{
  "version": "2.0.20+53",
  "pubDate": "2026-12-29T00:00:00.000Z",
  "notes": { "en": "Fixes", "zh": "修复" },
  "platforms": {
    "windows-x64": {
      "url": "https://github.com/1Titan/1t-code/releases/download/v2.0.20/1t-code-2.0.20-setup.exe?sha256=0123456789abcdef",
      "size": 123456789,
      "sha256": "<64 hex>",
      "signature": "<base64 64 bytes>"
    }
  },
  "downloads": { "windows": { "url": "...", "size": 123456789, "sha256": "..." } }
}
```

`downloads` 字段客户端忽略，仅供下载页使用。

## 5. 环境变量覆盖（自建源 / 本地测试）

- `ONE_T_UPDATE_URL`（兼容旧名 `BAOCODE_UPDATE_URL`）：覆盖清单地址。debug 构建只有设置后才启用更新；release 构建默认走 GitHub。
- 当覆盖地址不等于默认地址时，清单 URL 的 origin 自动加入 `UpdateUrlPolicy.extraOrigins`，因此本地 `http://127.0.0.1:<port>/update-manifest.json` 可作为清单和下载源。
- 清单内 GitHub 链接与 `extraOrigins` 同时有效。

本地演练：

```sh
# 1. 用本地私钥为假安装包签一份清单
ONE_T_SIGNING_KEY="$USERPROFILE/.1t-code/signing.key" \
  dart run tool/release_manifest.dart --version 9.0.0+1 \
  --windows /tmp/fake-setup.exe --manifest /tmp/update-manifest.json

# 2. 把清单里的平台 url 换成本地地址
#    （origin 会被放行）
# 3. 起静态服务器并设置覆盖地址
ONE_T_UPDATE_URL=http://127.0.0.1:8080/update-manifest.json flutter run -d windows
```

## 6. 测试与排障

| 命令 | 说明 |
| --- | --- |
| `flutter test test/update` | 更新相关单元测试（离线性，不访问 GitHub） |
| `flutter analyze lib/update tool/release_manifest.dart test/update` | 静态检查 |
| `dart run tool/release_manifest.dart --public-key` | 打印本地私钥对应的公钥，应与 `updatePublicKey` 一致 |

常见问题：

- `Invalid update manifest: ... is not an https link on github.com`：清单里链接不是 `https://github.com/...` 或带端口/userinfo。
- `The signing key is not the one the app checks against`：本地/CI 私钥与源码公钥不匹配。
- 手动检查失败 `HTTP 404`：仓库私有、release 为 prerelease/draft，或该 release 未上传 `update-manifest.json`。
- 自动检查 `UpdatesDisabled`：当前是 debug 构建且未设置 `ONE_T_UPDATE_URL`。
- `ManualUpdateRequired`：应用不是 Inno 安装版（缺少 `unins000.exe`），需手动安装。

## 7. 未验证项

- 真实 GitHub Release 端到端（push tag → Actions 构建 → 客户端检出 → 下载校验 → 静默升级并重启）尚未实际运行；需要仓库管理员先配置 `ONE_T_SIGNING_KEY` secret 并发布首个包含 `update-manifest.json` 的正式 release（当前版本 `2.0.19+52`，首个可用版本需更高版本号）。
- workflow 中的 Windows 构建环境（Inno Setup / Bun / Rust / OpenSSH 下载 / 远程 server 打包）未在 GitHub Actions 上实跑。
- macOS / Linux 资产与更新未纳入本次 release workflow（仅 Windows x64 构建与发布）。
