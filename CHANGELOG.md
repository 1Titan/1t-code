# Changelog

## Unreleased

### Added

- **工作模式（Work Mode · PPT 优化）**：内核模式新增「工作模式」，与编程模式（Agent）可无缝切换
  （模式选择器与 Shift+Tab 顺序含 Work，会话设置持久化）；仅工作模式注入 PPT 专用提示词与规则
  （改前先看 → 保留模板最小改动 → 改后渲染核对，永不瞎改）。支持 OneT / Claude Code / Codex /
  插件内核，详见 `docs/features/work-mode/README.md`。
- **PPT 工具与图片回传**：新增 `ppt`（outline/render/full/page，只读，单次最多 8 页）与
  `ppt_edit`（create/update_slide/replace_text/add_slide/delete_slide/set_title/set_layout）
  工具，由 `assets/workmode/*.ps1` 驱动本机 PowerPoint COM 渲染与编辑；渲染 PNG 作为工具结果
  图片回传（one_t_engine `ToolResult.images` → tool_result → ImageBlock，Anthropic/OpenAI
  Chat/Responses 通用；Claude Code 内核经 `claudeSdkImage`），模型可真正「看到」幻灯片；
  无 PowerPoint / 非 Windows 时降级为文本大纲。
- **GitHub 自动更新与签名发布**：默认从 GitHub Releases 读取 `update-manifest.json`
  （`github.com/1Titan/1t-code`），Ed25519 签名校验（私钥 `~/.1t-code/signing.key` 不入库），
  新增 `tool/release_manifest.dart` 与 `.github/workflows/release.yml`（推送 `v*` tag 触发
  构建安装包并上传清单），`ONE_T_UPDATE_URL` 可覆盖更新源；详见 `docs/auto-update.md`。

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
