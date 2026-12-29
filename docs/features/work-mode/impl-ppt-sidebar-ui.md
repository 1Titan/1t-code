# PPT 侧边栏 UI（ss-ppt-sidebar）
## Widget 签名

```dart
class PptWorkSidebar extends StatefulWidget {
  const PptWorkSidebar({super.key, required PptWorkController controller, double? width});
}
```

文件：`lib/workmode/ui/ppt_sidebar.dart`（library）+ part：
`ppt_sidebar_parts.dart`（头部/按钮/空态/页码 chips）、`ppt_sidebar_fields.dart`
（常量、TextField、打字预览、活动细条）、`ppt_sidebar_status.dart`（预览图/状态
行/提示）、`ppt_sidebar_dialog.dart`（打开 Dialog）；均登记于同目录 README。

## 功能点

- 头部：「PPT 工作台」+ 截断文件名 + 新建/打开/刷新/关闭图标按钮（Tooltip +
  Semantics，busy 禁用）。
- 空态：说明 + 新建演示文稿 + 打开 PPT（路径输入 Dialog + 会话内最近列表；项目
  无现成文件选择器 API）。
- 已打开：页码 chips（1..N，accent 高亮）+ 添加/删除页；标题/要点（每行一条）/
  备注 TextField → `controller.updateSlide`（500ms 防抖）；渲染预览 `Image.file`
  （高 240、BoxFit.contain、失败占位、PNG 变化时 evict 缓存重载）。
- 状态行：保存中… / 已保存并刷新预览 / 保存失败（errorForeground 红字 + 重试）。
- 实时活动：`liveActivity.phase == started` 时顶部显示「模型正在编辑第 N 页…」
  细条（accent + spinner，200ms 淡入）；`update_slide`/`set_title` 目标为当前页
  且字段未聚焦时，变化字段替换为只读斜体「预览中的新内容」打字预览（逐字 +
  闪烁光标），completed 后由 controller refresh 落地。
- 焦点保护：刷新 outline 不覆盖聚焦/输入中（`_typing`、`busy`、error）字段；
  切页/切文件重建文本。
- 底部提示：「模型直接修改当前 PPT；每次修改会自动保存并刷新预览」。
- 颜色全部使用 `AppColors` / `themeColors`，dark/light 自适应。

## 已知限制

- 文案为内置中文常量（未接 l10n getter；ss-l10n key 生成后可直接替换）。
- 打开文件为路径输入 + 内存最近列表，未接原生文件选择器。
- 表单不含 subtitle；多页同时被模型修改时仅当前页做字段打字预览。
- 未新增测试（由 ss-tests 覆盖）；`flutter analyze lib/workmode/ui` 0 error
  （1 条仓库共有的 material deprecated info）。
