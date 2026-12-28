# ui/features/settings — 设置页

## 1. 职责

- 展示并编辑用户级 `GuiSettings`：外观（主题/语言）、模型（provider/model/baseUrl/apiKeyEnv）、行为（权限模式、最大轮数、自动压缩与阈值、沙箱、私有网络请求、附加目录）、更新地址、高级（输出风格、搜索地址）与只读配置来源 `loadedFrom` / 版本。
- 主题与语言选择即时生效并写盘（`AppController.setThemeMode` / `setLanguage`）；其余字段在失焦与提交时经 `validateGuiSettings` 校验，错误就近展示（图标 + 文案 + 危险边框），提交失败保留全部输入并可重试。
- 仅在 `controller.settings` 加载完成后渲染表单；未加载时显示 `LoadingState`，加载失败显示 `ErrorState` 与重试。

## 2. 边界（可/不可依赖）

- 可依赖：`package:material_ui/material_ui.dart`、`package:flutter/semantics.dart`（动态播报）、`../../../application/application.dart`、`../../../domain/domain.dart`、`../../../l10n.dart`、`../../shared/shared.dart`、`../../theme/theme.dart`。
- 不可依赖：`infrastructure/**`、`package:one_t_code`、`package:flutter/material.dart`、`dart:io`、其他 feature 目录。
- 只使用 `context.tokens` 语义令牌与 shared 组件（`AppButton`、`AppIconButton`、`StatusBadge`、`FocusRing`、`FocusableAction`、`LoadingState`、`ErrorState`、`ConfirmDialog`），不出现字面色值。

## 3. 公开接口（文件→符号）

| 文件 | 公开符号 |
| --- | --- |
| `settings_page.dart` | `SettingsPage({required AppController controller, VoidCallback? onBack})`（part：`_settings_support.dart`、`_settings_fields.dart`、`_settings_nav.dart`、`_settings_widgets.dart`、`_settings_actions.dart`、`_settings_cards.dart`，均为私有 part，不对外导出） |

私有 part 说明：

- `_settings_support.dart`：布局几何常量、分组定义 `_kGroups`（appearance/model/behavior/update/advanced/about）、草稿构造/比较、校验错误文案、主题/语言/权限模式标签映射、`_maybeTr`（翻译器缺 key 时返回 null）。
- `_settings_fields.dart`：`_FieldError`、`_FormRow`（静态 label 左 / 控件右，窄宽 `<600` 上下排）、`_SettingsInput`、`_SettingsField`。
- `_settings_nav.dart`：`_NavItem`（宽屏左侧 200px 导航，选中 `primarySubtle` + 左侧 3px `primary` 竖条 + 圆角 10）、`_NavChip`（`<900` 顶部横向 chips）。
- `_settings_widgets.dart`：`_SegmentedControl`（主题/语言自绘分段 pill）、`_SwitchRow`、`_ErrorBanner`、`_RadioDot`、`_PermissionPicker`（5 项单选卡片 + bypass 高风险提示）、`_ReadOnlyPaths`。
- `_settings_cards.dart`：`_SettingsSection`（分组标题 section + 说明 + `surface`/`borderHairline`/圆角 16 卡片，行间 `borderSubtle` 分隔）+ `_SettingsPageCards` 布局（两栏 / 顶部 chips、sticky 底栏）、各分组行构造与字段包装。
- `_settings_actions.dart`：状态同步、脏检查、编辑/保存/放弃/返回流程、主题与语言即时切换、错误滚动定位、分组导航滚动（`_selectGroup` / `_scrollToSection`）、首帧/进入 `jumpTo(0)`。

## 4. 布局与滚动行为（Studio Ink v2）

- Header：`AppIconButton`（key `settings-back`，36 视觉 / 44 命中）+ 标题 `settings-title`（20/28 w600）+ 副标题 `gui.settings.subtitle`（meta）+ 右侧版本号；底部 1px `borderSubtle`。
- 两栏主体（宽 ≥900）：`Row[ SizedBox(width: 200, _NavItem×6), Expanded(scroll) ]`；宽 <900：`Column[ 横向 chips 导航, Expanded(scroll) ]`。分组导航 key `settings-nav-<id>`，选中项带 `Semantics(selected: true)`；点击切换选中并 `Scrollable.ensureVisible` 到对应 section 锚点（appearance 回到 offset 0）。
- 右侧滚动区：`SingleChildScrollView(key: settings-scroll, controller: _scroll, primary: false, padding: fromLTRB(32,24,32,96)) → Center → maxWidth 760`；每组为 section 标题 + 说明 + 卡片（`surface` 底、`borderHairline`、圆角 16）；行最小高 56。
- 初始滚动修复（real-automation 问题 4）：State 持有显式 `ScrollController _scroll`（dispose 释放），`initState`、`didUpdateWidget` 与表单首次挂载后通过 post-frame 执行 `if (_scroll.hasClients) _scroll.jumpTo(0)`；无论从侧栏、`Ctrl+,` 还是重建进入都停在顶部「外观」。
- 底部 sticky 操作栏：`surface` 底 + 上 1px `borderSubtle`、最小高 64，`maxWidth 760` 对齐内容列；有未保存更改时左侧显示 `gui.settings.unsaved` 警告徽标，右侧 `settings-discard`（仅 dirty 可用）与 `settings-save`（loading 时禁用）。窄宽/200% 缩放自动换行。
- 输入框：圆角 10、最小高 44、`surfaceRaised` 底、`borderSubtle` 边、聚焦 1.5px `focusRing`，无浮动 label；错误显示在控件下方（key `settings-error-<field>` 位于 `settings-field-<field>` 子树内）。
- 高级分组直接展示 `outputStyle`/`searchUrl`（无折叠开关，旧 key `settings-advanced-toggle` 已移除）。

## 5. 偏离项与缺失 key

- 分组说明 key `gui.settings.group.appearance.desc` 在 `gui_messages.dart` 中不存在：外观分组不显示说明（`_maybeTr` 缺失时返回 null，不展示 key 本身），待 i18n 补齐后自动显示。
- 权限模式选项标签与说明复用根包 `mode.<label>.name/desc`；`bypassPermissions` 高风险提示复用 `gui.dialog.permission.risk.high`。
- 「放弃更改」复用 `gui.settings.discard.confirm`；`gui.settings.fieldIntRange`/`fieldThresholdRange` 的 `{min}`/`{max}` 在页面侧填充（1–1000、0.1–0.95）。
- 版本号 `v0.3.0` 为页面内常量 `_kAppVersion`（GUI feature 不可依赖根包 `appVersion`），需与 `App.version` 同步。
- 宽屏/窄屏导航使用同一个 key `settings-nav-<id>`（任意时刻只渲染一种布局）。

## 6. 运行与测试命令

```bash
cd gui && flutter analyze lib/src/ui/features/settings test/ui/settings_page_test.dart
cd gui && flutter test test/ui/settings_page_test.dart
cd gui && dart format --output=none --set-exit-if-changed lib/src/ui/features/settings test/ui/settings_page_test.dart
```

## 7. 测试清单（`test/ui/settings_page_test.dart`）

- 未加载 `LoadingState` 与加载失败 `ErrorState` 重试；加载成功渲染分组/字段/只读路径/当前值。
- 两栏布局（6 个分组导航、导航在左/内容在右、分组标题与说明）、点击导航切换选中并滚动、进入初始滚动 offset 0（滚动后重建仍归零）、`<900` 顶部 chips 可切换。
- 校验：非法 URL、maxTurns 越界、阈值越界、必填空值就近显示且错误在控件下方；失焦校验；自动压缩关闭时阈值错误清除且输入禁用。
- 保存：成功写盘 + SnackBar；失败保留输入、内联报错并可重试；高级分组字段直接可见并可校验。
- 主题/语言即时切换写盘；主题切换失败回滚并展示 `settingsError`。
- 权限模式：单选卡片选中态与语义、bypass 高风险提示与各选项说明；未保存提示徽标出现/放弃后消失。
- 放弃更改二次确认与恢复/继续编辑；返回按钮未保存确认与 `onBack`/`setNav`；Tab 可达保存按钮；亮/暗主题；200% 文本缩放 600×800 可滚动不溢出。
