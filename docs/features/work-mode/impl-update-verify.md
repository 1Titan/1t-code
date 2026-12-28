# wm-update-verify：GitHub Releases 更新链路离线端到端验证

日期：2026-12-29。临时目录：`%TEMP%\wm-update-verify\`（样例文件、签名清单、verify.dart）。未修改 `lib/update`、`tool/`。

## 结论

离线条件下 GitHub Releases 更新链路全部通过：真实私钥签名的 9.9.9 清单可被 `UpdatePublicKey` 验签，篡改 version/size 与随机公钥均被拒；URL 策略放行 `github.com` release 下载链接并拒绝 http/他域/相似域/端口/userinfo；默认清单地址、资产名、签名 secret 名与 `release.yml` 一致。发现 1 处文档/注释不一致（见「问题」），无代码缺陷。

## 1. 密钥与签名（真实私钥，不打印内容）

- `ls -la C:/Users/31702/.1t-code/`：`signing.key` 存在（45 字节，权限 644），未输出内容。
- `dart --packages=.dart_tool/package_config.json tool/release_manifest.dart --public-key`（不设环境变量，走默认 `~/.1t-code/signing.key`）→ 退出码 0，输出 `7zxpfmFFnWkXyLMYPtlQYMgEsvxq9CT3Yr1DVt700Ek=`，与 `lib/update/update_signature.dart:11` `updatePublicKey` 完全一致。注：`dart run tool/release_manifest.dart` 在本机被 Dart 3.14 native build hook（bao_iroh 需 rustup）拦截失败（退出码 255），改用 `dart --packages=...` 直接运行脚本等价完成，与脚本逻辑无关。
- 生成样例安装包 `%TEMP%\wm-update-verify\1t-code-9.9.9-setup.exe`（51 字节，sha256 `ed3d4e506b4fe6c8fc3f5c8548b0359c590a60efbb598c91e6e75670a80e0b6a`）。
- `dart --packages=.dart_tool/package_config.json tool/release_manifest.dart --version 9.9.9 --windows <样例> --manifest <tmp>/update-manifest.json --notes-en ... --notes-zh ...` → 退出码 0。生成清单关键字段：
  - `version: "9.9.9"`，`platforms.windows-x64.url: "https://github.com/1Titan/1t-code/releases/download/v9.9.9/1t-code-9.9.9-setup.exe?sha256=ed3d4e506b4fe6c8"`，`size: 51`，`sha256` 同上，`signature: xC/JRf4G...`。
- 用 `--version 9.9.9+99` 再签：清单 `version: "9.9.9+99"`，URL 仍为 `/v9.9.9/...`（`AppVersion.marketing` 去 build，符合 tag `v<marketing>`）。
- `ONE_T_SIGNING_KEY="$(cat signing.key)"`（base64 seed 形式，模拟 CI secret）签名 → 退出码 0，成功产出含 signature 的清单。
- 独立脚本 `dart --packages=D:/31702/1t-code/.dart_tool/package_config.json %TEMP%/wm-update-verify/verify.dart %TEMP%/wm-update-verify/update-manifest.json` → 退出码 0，32 项全 PASS（关键项）：
  - `UpdateManifest.parse(text, policy: UpdateUrlPolicy.forManifest(Uri.parse(defaultManifestUrl)))` 成功；`9.9.9 > currentAppVersion 2.0.19+52`。
  - `UpdateSignature.verify(payload, signature)`（默认 `updatePublicKey`）→ true；样例文件 size/sha256 与清单一致。
  - 篡改 `version` 为 `9.9.8` 后重新 parse 并用旧签名验签 → false；篡改 size +1 → false；随机 seed 公钥验签 → false。
  - 清单资产 URL 改为 `https://evil.example/x.exe` 后 parse，`assetFor('windows-x64')` 抛 `UpdateManifestException`（被策略拒绝）。

## 2. URL 策略（同一脚本，退出码 0）

- `defaultManifestUrl == 'https://github.com/1Titan/1t-code/releases/latest/download/update-manifest.json'` PASS；`UpdateUrlPolicy.domain == 'github.com'` PASS；`forManifest(default).extraOrigins` 为空 PASS。
- `allows(github release download url)` true；`http://github.com/...` false；`https://evil.example/...` false；`https://github.com.evil.example/x.exe` false；`https://github.com:8443/x.exe` false；`https://user@github.com/x.exe` false；空 host false。
- `ONE_T_UPDATE_URL` 语义（按源码实际行为）：`forManifest(https://updates.example.test/update-manifest.json)` 的 `extraOrigins = {'https://updates.example.test'}`（完整 origin，含 scheme）。同源 https 资产 true；同 host 但 http 资产 **false**（origin 精确匹配，不降级到 http）；其他域 false；userinfo false；同时 `github.com` 的 https 仍被放行，但 http github.com 仍拒绝。若 manifest URL 本身为 `http://127.0.0.1:8080/m.json`，则 `http://127.0.0.1:8080/x.exe` 为 true（本地自建源可用）。

## 3. 清单默认地址与资产名

- `defaultManifestUrl`（见上）末尾资产名 `update-manifest.json` 与 `.github/workflows/release.yml:123,143,154` 的 `build/installers/update-manifest.json` 一致；`tool/release_manifest.dart:159` 默认输出亦为 `update-manifest.json`。

## 4. release.yml 静态核对

- 触发（`release.yml:18-21`）：`push.tags: ['v*']` + `workflow_dispatch`，一致。
- 权限（`:23-24`）：`permissions: contents: write`，供 `gh release create/upload`，一致。
- 构建产物：`tool/build_windows.dart:283` 输出 `build\installers\1t-code-${version.marketing}-setup`（Inno 加 `.exe`）；workflow 签名输入 `:122`、上传 artifact `:142`、发布 `:153` 均为 `1t-code-<marketing>-setup.exe`，与清单 URL basename 一致。
- 签名 secret：workflow `:111` `secrets.ONE_T_SIGNING_KEY`，写入临时文件后 `:118` 设 `ONE_T_SIGNING_KEY`（路径形式），与 `tool/release_manifest.dart:84` `_keyVariable = 'ONE_T_SIGNING_KEY'` 一致，工具同时接受路径与 base64 seed（已验证两种输入）。
- 发布顺序：`:161` `gh release create ... "$setup"` 先传安装包，`:162` `gh release upload ... "$manifest" --clobber` 后传清单，与设计一致。
- 版本检查：`check` job 用 sed 比对 `pubspec.yaml` `2.0.19+52` 与 `lib/update/version.dart` `appVersionString = '2.0.19+52'`（两处当前一致），tag 需等于 `v${version%%+*}`，一致。

## 问题（均非阻塞）

1. `release.yml:13` 注释称 secret 可为「base64 seed，或指向它的路径」，但 `:117` 将 secret 内容直接写入临时 key 文件再以路径传入；若 secret 实际放的是路径字符串，工具会读到路径文本而非 seed 而失败。实际 CI 应只放 base64 seed（已用 seed 形式验证可签名）。建议改注释或在 workflow 判断。
2. `update_manifest.dart` 的 `allows` 对 `github.com` 放行任意路径及任意子域（如 `gist.github.com`），未限定 `/1Titan/1t-code/releases/`；签名是信任根，非漏洞，与 recon 备注一致。
3. `actions/checkout@v5`、`actions/upload-artifact@v6` 等 action 版本未联网确认可用性（属未验证项）。

## 未验证项与后续手动步骤

- 真实 GitHub 远端未验证：离线环境无法访问 `https://github.com/1Titan/1t-code/releases/latest/download/update-manifest.json`（需仓库公开且已发布含该资产的 release）。
- 后续手动步骤：1）在仓库 Settings→Secrets 配置 `ONE_T_SIGNING_KEY`（base64 seed）；2）提升 pubspec 与 `version.dart` 并 `git tag v2.0.20 && git push origin v2.0.20` 触发 workflow；3）`gh release view v2.0.20 --json assets` 确认先有 `1t-code-2.0.20-setup.exe`、后有 `update-manifest.json`；4）`curl -sIL https://github.com/1Titan/1t-code/releases/latest/download/update-manifest.json` 应 302 到 `release-assets.githubusercontent.com`；5）安装旧版 release 构建等待/手动检查更新，确认下载、sha256、签名校验与 Inno 安装流程。
- `flutter build windows` 及 Inno/OpenSSH/Bun 在 Actions 上的实际构建未执行。
