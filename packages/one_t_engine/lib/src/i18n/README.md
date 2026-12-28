# i18n

界面文案国际化，语言自动跟随系统。

- `i18n.dart`：`I18n.locale`（`ONE_T_LANG` > `LC_ALL` > `LC_MESSAGES` > `LANG` > `Platform.localeName`，`zh*` → 中文，其余 → 英文）、`I18n.setOverride`、`tr(key, vars)` 变量替换与缺键回退。
- 提供中英文文案表，覆盖内置命令说明、输入栏/状态栏/欢迎页、`/help`、弹窗、会话选择器、`/thinking` 组件、侧边栏与权限模式。
