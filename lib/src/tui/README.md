# tui

全屏终端界面：事件流 → `TranscriptModel` → `Screen` → 行级 diff 输出。

- `app.dart`：`TuiApp` 主程序（输入编辑、补全、权限/提问/信息/会话选择弹窗、`/thinking` 覆盖组件、滚动与渲染循环）。
- `transcript.dart`：事件投影与渲染（Markdown、思考块与动画、工具卡片、Write/Edit 实时逐行写入视图）。
- `modal.dart`：通用选择弹窗、会话选择器、可滚动信息弹窗（自动折行与滚动位置）。
- `thinking_overlay.dart`：磁吸挡位式思考强度组件。
- `screen.dart` / `width.dart` / `diff.dart` / `markdown.dart`：屏幕缓冲与帧差异渲染、显示宽度与折行、行级 diff、Markdown 渲染。
- `input_editor.dart` / `keys.dart` / `keybindings.dart` / `terminal.dart` / `win_console.dart`：输入编辑与历史、按键解析、键位配置、终端备用屏与原始模式、Windows VT 控制台。
- `sidebar.dart` / `stats.dart` / `image_protocol.dart` / `sixel.dart`：TODO 侧边栏、会话统计文本、图片协议探测与输出。
