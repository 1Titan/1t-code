# ui/features/settings — 设置页（Studio Ink v3，0 卡片）

## 1. 职责

- 展示并编辑用户级 `GuiSettings`：外观（主题/语言）、模型（provider/model/baseUrl/apiKeyEnv）、行为（权限模式、最大轮数、自动压缩与阈值、沙箱、私有网络请求、附加目录）、更新地址、高级（输出风格、搜索地址）与「关于」定义列表（版本 `v0.3.0` 与只读配置来源 `loadedFrom`）。
- 主题与语言选择即时生效并写盘（`AppController.setThemeMode` / `setLanguage`），不进入草稿、不触发保存栏；其余字段在失焦与提交时经 `validateGuiSettings` 校验，错误就近展示（图标 + 文案 + 危险边框），提交失败保留全部输入并可重试。
- 仅在 `controller.settings` 加载完成后渲染表单；未加载时显示 `LoadingState`，加载失败显示 `ErrorState` 与重试。

## 2. 边界（可/不可依赖）

- 可依赖：`package:material_ui/material_ui.dart`、`package:flutter/semantics.dart`（动态播报）、`../../../application/application.dart`、`../../../domain/domain.dart`、`../../../l10n.dart`、`../../shared/shared.dart`、`../../theme/theme.dart`。
- 不可依赖：`infrastructure/**`、`package:one_t_code`、`package:flutter/material.dart`、`dart:io`、其他 feature 目录。
- 只使用 `context.tokens` 语义令牌与 shared 组件（`AppButton`、`AppIconButton`、`FocusRing`、`FocusableAction`、`LoadingState`、`ErrorState`、`ConfirmDialog`），不出现字面色值；设置页不使用 `SurfaceCard`（0 卡片）。

## 3. 公开接口（文件→符号）

| 文件 | 公开符号 |
| --- | --- |
| `settings_page.dart` | `SettingsPage({required AppController controller, VoidCallback? onBack})`（part：`_settings_support.dart`、`_settings_fields.dart`、`_settings_nav.dart`、`_settings_widgets.dart`、`_settings_actions.dart`、`_settings_sections.dart`，均为私有 part，不对外导出） |

私有 part 说明：

- `_settings_support.dart`：布局几何常量（导航 200、内容 maxWidth 720、控件列 320、输入最小高 40、行最小高 56、组间 36）、分组定义 `_kGroups`、草稿构造/比较、校验错误文案、主题/语言/权限模式标签映射（权限模式用 v3 `gui.permissionMode.*` 本地化名，回退 `mode.*.name`）、`_maybeTr`。
- `_settings_fields.dart`：`_FieldError`、`_HoverRow`（行最小高 56 + hover `rowHover` + 圆角 6，无卡片）、`_FormRow`（label 左 / 控件右固定 320 列，窄宽 `<560` 上下排）、`_SettingsInput`（`inputBg` 底、`inputBorder` 边、聚焦 2px `inputBorderFocus`、圆角 `radiusMd`）、`_SettingsField`。
- `_settings_nav.dart`：`_NavItem`（左侧 200px，项高 36，选中 `rowSelected` 底 + 左 2px `primary` 竖条，文本主色 w600，圆角 `radiusSm`）、`_NavChip`（`<900` 顶部横向 chips，高 32，无描边）。
- `_settings_widgets.dart`：`_SegmentedControl`（无外轨无描边，选中 `rowSelected` 底 + 文本主色 w600，高 32）、`_SwitchRow`、`_ErrorBanner`（左 3px `danger` 竖线 + 图标 + 文本 + ghost 重试，非整卡）、`_PermissionPicker`（单选行列表：行高 ≥48、`divider` 分隔、选中 `rowSelected` + 左 2px `primary` 竖条、bypass 高风险行内提示）、`_DefinitionRow`、`_ReadOnlyPaths`。
- `_settings_sections.dart`：`_SettingsSection`（标题 15 w600 + 说明 12 muted，行直接铺在 canvas 上，行间 1px `divider`）+ `_SettingsPageSections` 布局（两栏 / 顶部 chips）、各分组行构造与字段包装。
- `_settings_actions.dart`：状态同步、脏检查、编辑/保存/放弃/返回流程、主题与语言即时切换、错误滚动定位、分组导航滚动（`_selectGroup` / `_scrollToSection`）、首帧/进入 `jumpTo(0)`。

## 4. 布局与滚动行为（Studio Ink v3）

- Header：`AppIconButton`（key `settings-back`，36 视觉 / 44 命中）+ 标题 `settings-title`（18/26 w600）+ 副标题 `gui.settings.subtitle`（12 muted）；底部 1px `borderHairline`；版本号不在页头，移到「关于」定义列表。
- 两栏主体（宽 ≥900）：`Row[ SizedBox(width: 200, _NavItem×6 顶部对齐，距顶 24), Expanded(scroll) ]`；宽 <900：`Column[ 横向 chips 导航, Expanded(scroll) ]`。分组导航 key `settings-nav-<id>`，选中项带 `Semantics(selected: true)`；点击切换选中并 `Scrollable.ensureVisible` 到对应 section 锚点（appearance 回到 offset 0）。
- 右侧滚动区：`SingleChildScrollView(key: settings-scroll, controller: _scroll, primary: false, padding: fromLTRB(24,24,24,48)) → Center → maxWidth 720`；每个分区 = section 标题 + 说明 + 行列表（无外框/无阴影，行间 1px `divider`，组间 36），行最小高 56。
- 初始滚动修复：State 持有显式 `ScrollController _scroll`（dispose 释放），`initState`、`didUpdateWidget` 与表单首次挂载后通过 post-frame 执行 `if (_scroll.hasClients) _scroll.jumpTo(0)`。
- 底部保存栏：**仅在 dirty（或保存中）时出现**，sticky 于页面底部；`surface` 底 + 上 1px `borderHairline`、零阴影、最小高 56；左侧「● 有未保存更改」12 `warningText`，右侧「放弃更改」ghost（`settings-discard`）+「保存更改」primary（`settings-save`，loading 时禁用）；宽度 `<600` 时改为上下排布 + `Wrap`，保证 200% 缩放不溢出。保存成功且 dirty 清除后保存栏自动消失。
- 输入框：宽 320（窄宽自适应）、最小高 40、圆角 `radiusMd`(10)、`inputBg` 底、`inputBorder` 1px 边、聚焦 2px `inputBorderFocus`、错误 `danger` 边；错误显示在控件下方（key `settings-error-<field>` 位于 `settings-field-<field>` 子树内）。
- 高级分组直接展示 `outputStyle`/`searchUrl`（无折叠开关，旧 key `settings-advanced-toggle` 已移除）。

## 5. 偏离项与缺失 key

- 分组说明 key `gui.settings.group.appearance.desc` 在 `gui_messages.dart` 中不存在：外观分组不显示说明（`_maybeTr` 缺失时返回 null，不展示 key 本身）。
- 权限模式选项标签用 v3 `gui.permissionMode.<label>` 本地化名称（不再显示 `default` 等原始 id），说明复用根包 `mode.<label>.desc`；`bypassPermissions` 高风险提示复用 `gui.dialog.permission.risk.high`。
- 「放弃更改」复用 `gui.settings.discard.confirm`；`gui.settings.fieldIntRange`/`fieldThresholdRange` 的 `{min}`/`{max}` 在页面侧填充（1–1000、0.1–0.95）。
- 版本号 `v0.3.0` 为页面内常量 `_kAppVersion`（GUI feature 不可依赖根包 `appVersion`），需与 `App.version` 同步。
- 宽屏/窄屏导航使用同一个 key `settings-nav-<id>`（任意时刻只渲染一种布局）。
- 输入框/按钮圆角采用 v3 令牌 `radiusMd`(10)（与 `AppButton` / tokens.md `component.input` 一致），行/导航/分段/选中块用 `radiusSm`(6)。

## 6. 运行与测试命令

```bash
cd gui && flutter analyze lib/src/ui/features/settings test/ui/settings_page_test.dart
cd gui && flutter test test/ui/settings_page_test.dart
cd gui && dart format --output=none --set-exit-if-changed lib/src/ui/features/settings test/ui/settings_page_test.dart
```

## 7. 测试清单（`test/ui/settings_page_test.dart`）

- 未加载 `LoadingState` 与加载失败 `ErrorState` 重试；加载成功渲染分组/字段/只读路径/当前值（版本在「关于」定义列表），无脏状态时无保存栏。
- 0 卡片断言：无 `SurfaceCard`/`Card`；分区标题 15 w600 + 说明 12 muted；行间 1px `Divider`。
- 两栏布局（6 个分组导航、导航 200px 顶部对齐距顶 24、内容列 ≤720、行式表单 label 左 320 输入框右、行高 ≥56、输入框 token 边色/聚焦 2px）、点击导航切换选中并滚动、进入初始滚动 offset 0（滚动后重建仍归零）、`<900` 顶部 chips 可切换、`=900` 保持两栏。
- 扁平分段（选中 `rowSelected` 无描边、高 32）；权限模式单选行列表（本地化名、无描边、选中态、高风险提示）。
- 保存栏：仅 dirty 出现、sticky 底栏 `surface` + 1px `borderHairline` 无阴影、放弃后消失、保存成功后消失、保存失败保留并重试成功。
- 校验：非法 URL、maxTurns 越界、阈值越界、必填空值就近显示且错误在控件下方；失焦校验；自动压缩关闭时阈值错误清除且输入禁用；高级字段直接可见。
- 主题/语言即时切换写盘且不产生保存栏；主题切换失败回滚并展示 `settingsError`。
- 放弃更改二次确认与恢复/继续编辑；返回按钮未保存确认与 `onBack`/`setNav`；Tab 可达保存按钮；亮/暗主题渲染与对比度断言（正文 ≥4.5、输入边框/焦点 ≥3）；200% 文本缩放 600×800（含 dirty 保存栏）可滚动不溢出。
