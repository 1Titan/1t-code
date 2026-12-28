# Step web-brand：web/** 品牌替换 BaoCode → 1t-code

## 现状

`web/` 为 Flutter Web 模板目录（未跟踪），含 `index.html`、`manifest.json`、`favicon.png`、`icons/Icon-{192,512}.png`、`icons/Icon-maskable-{192,512}.png`。无 service worker、无 JS 逻辑、无 `main.dart.js` 生成物。

## 改动

- `web/index.html`
  - `<title>`：`BaoCode` → `1t-code`
  - `apple-mobile-web-app-title`：`BaoCode` → `1t-code`
  - `<meta name="description">`：`A new Flutter project.` → `1t-code — AI coding agent for your terminal and desktop.`
  - 保留 Flutter 模板结构、`base href`、`favicon.png`、`icons/Icon-192.png`、`manifest.json` 引用与 `flutter_bootstrap.js` 加载逻辑。
- `web/manifest.json`
  - `name` / `short_name`：`BaoCode` → `1t-code`
  - `description`：`A new Flutter project.` → `1t-code — AI coding agent for your terminal and desktop.`
  - 保留 `start_url`、`display`、`background_color`/`theme_color`（`#0D0C08`）、图标列表。
- 图标（全部替换为 legacy 1t-code 图标 `legacy/pre-baocode:assets/icon/1t-icon.png`（256×256）生成，System.Drawing 高质量双三次缩放，颜色空间 RGBA）：
  - `web/favicon.png`：1t 图标 16×16
  - `web/icons/Icon-192.png`：1t 图标 192×192
  - `web/icons/Icon-512.png`：1t 图标 512×512
  - `web/icons/Icon-maskable-192.png`：`#0D0C08` 底色 + 居中 80% 1t 图标，192×192
  - `web/icons/Icon-maskable-512.png`：同上，512×512

## 未改动

- 未触碰、未创建任何 service worker 或生成物（`flutter_bootstrap.js`、`main.dart.js` 等构建产物不在仓库中）。
- 无 Dart 逻辑改动；不涉及测试。
- 校验：`grep -rn -i baocode web` 无结果；PNG 尺寸经 `file` 校验与 `manifest.json` 声明一致。
