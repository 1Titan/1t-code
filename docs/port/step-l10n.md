# Step l10n-brand：界面文案品牌替换 BaoCode → 1t-code

## 修改统计
- `lib/l10n/app_en.arb`：109 个可见文案 key（+5 条 `@description` 元数据）中的 `BaoCode` → `1t-code`。
- `lib/l10n/app_zh.arb`：105 个可见文案 key 中的 `BaoCode` → `1t-code`。
- `lib/l10n/app_vi.arb`：111 个可见文案 key 中的 `BaoCode`/`BảoCode` → `1t-code`（3 条越南语写法 `BảoCode` 一并统一）。
- `lib/tips/builtin_tips.dart`：`contextMenuOpenWith('BaoCode')` → `contextMenuOpenWith('1t-code')`（提示文案显示名）。
- 仅替换产品显示名，key 名（如 `menuAboutBaoCode`）保持不变；句首/中文/越南语句内均写 `1t-code`，保留原有空格与标点。

## 生成物同步
- 命令：`flutter gen-l10n`（l10n.yaml 驱动）
- 退出码：0
- 生成文件 `app_localizations_en/zh/vi.dart` 已同步：分别含 110/105/112 处 `1t-code`；残留的 `BaoCode` 仅为生成方法名 `menuAboutBaoCode`（非显示文本）。
- `flutter analyze lib/l10n lib/tips`：0 error（仅 3 条既有 `deprecated_member_use` info，与本次无关）。

## 保留的 BaoCode / baocode 引用及原因
- `menuAboutBaoCode`（arb key 名）：代码标识符，不改。
- `baocode.dev`（URL，en/zh/vi 多条更新/渠道设置文案）：URL 文本，由 services 代理统一处理；同句品牌部分已改。
- `baocode-relay`（自定义中继说明中的包名）：程序包名，非品牌显示名。
- `command_titles.dart` 中的 `baocode.ide.*` / `baocode.remote.*` / `baocode.git.*` 等：命令 ID。
- `assets/welcome/demo.*.json` 中的 `/BAOCODE_WELCOME`：与 `lib/workspace/welcome.dart` 的 `folder` 常量对应的演示 cwd 路径，属内部路径而非文案品牌，未改。
- `lib/tips/star_prompt.dart` 中注释（star BaoCode on GitHub）及上游仓库 URL `github.com/baocode-dev/baocode`：注释/user-facing 链接由上游/其他代理负责，URL 保留。

## 待其他代理关注
- `lib/settings/pages/general_page.dart:1020` 仍传 `l10n.contextMenuOpenWith('BaoCode')`（非本代理文件范围）。
- `assets/welcome/demo.*.json` 其余内容无品牌显示名。
