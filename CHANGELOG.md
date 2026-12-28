# Changelog

## 1t-code port

1t-code 桌面版首次发布：以 BaoCode v2.0.19（GPL-3.0-only）为底座移植界面与功能，
并深度改造为 1t-code 自有产品。

### 移植与品牌

- 界面层照搬 BaoCode 桌面控制面（Agent/IDE 模式、编辑器与终端、远程、模型、用量、
  Stash、Orchestrator、Bots、设置等），详见 `docs/port/overview.md`。
- 应用身份改为 1t-code：构建/可执行名、窗口标题、图标与平台元数据
  （`docs/port/step-build-identity.md`）。
- 用户数据目录统一为 `~/.1t-code`，远程 server 根为 `~/.1t-code-server`
  （`docs/port/step-datadir.md`）。
- 界面文案与欢迎演示中的品牌名改为 1t-code（`docs/port/step-l10n.md`）。

### 底座改造

- 恢复旧 1t-code 自有引擎为本地包 `packages/one_t_engine`，接入新架构
  （`docs/port/step-engine.md` 等 `docs/port/step-*.md`）。

### 仓库清理

- 删除上游官网/营销/社区杂项（site-redesign、site-worker、contributors、
  wrangler.jsonc）、多语 README 与上游发布/社区 workflow；重写 README，新增
  NOTICE 与 AGENTS.md（`docs/port/step-repo.md`）。

### 许可

- 项目整体以 GPL-3.0-only 发布，保留 BaoCode 版权与来源声明；详见 `LICENSE`
  与 `NOTICE`。旧 1t-code 版本保存在 tag `legacy/pre-baocode`。
