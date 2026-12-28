/// Flutter GUI 文案表：键名按 `gui/docs/design/a11y-i18n.md` 合并清单登记，
/// 每个键 zh/en 成对且共享同一组 `{vars}` 占位符。
const Map<String, Map<String, String>> kGuiMessages = {
  'gui.app.title': {'zh': '1t-code', 'en': '1t-code'},
  'gui.app.bootError.title': {'zh': '启动失败', 'en': 'Startup failed'},
  'gui.shared.current': {'zh': '当前', 'en': 'Current'},
  'gui.shared.retry': {'zh': '重试', 'en': 'Retry'},
  'gui.shared.cancel': {'zh': '取消', 'en': 'Cancel'},
  'gui.shared.close': {'zh': '关闭', 'en': 'Close'},
  'gui.shared.copy': {'zh': '复制', 'en': 'Copy'},
  'gui.shared.copied': {'zh': '已复制', 'en': 'Copied'},
  'gui.shared.loading': {'zh': '正在加载…', 'en': 'Loading…'},
  'gui.shared.error.unknown': {
    'zh': '发生未知错误，请重试',
    'en': 'Something went wrong. Please try again.'
  },
  'gui.shared.announce.runningStarted': {'zh': '任务开始运行', 'en': 'Task started'},
  'gui.shared.announce.runningFinished': {
    'zh': '任务运行结束',
    'en': 'Task finished'
  },
  'gui.shared.announce.permissionArrived': {
    'zh': '有新的权限请求，需要你确认',
    'en': 'A new permission request needs your confirmation'
  },
  'gui.shared.announce.toolFailed': {
    'zh': '工具执行失败，请查看详情',
    'en': 'A tool failed. Check the details.'
  },
  'gui.shared.announce.copied': {'zh': '已复制到剪贴板', 'en': 'Copied to clipboard'},
  'gui.shell.brand': {'zh': '1t-code', 'en': '1t-code'},
  'gui.shell.newSession': {'zh': '新建会话', 'en': 'New session'},
  'gui.shell.sessionSearch': {'zh': '搜索会话', 'en': 'Search sessions'},
  'gui.shell.sessions': {'zh': '会话', 'en': 'Sessions'},
  'gui.shell.recentSessions': {'zh': '最近会话', 'en': 'Recent chats'},
  'gui.shell.untitledChat': {'zh': '新对话', 'en': 'New chat'},
  'gui.shell.stats.tokens': {'zh': '{tokens} Token', 'en': '{tokens} tokens'},
  'gui.shell.stats.tooltip': {
    'zh': 'Token 用量：{tokens} · 估算费用：{cost}',
    'en': 'Usage: {tokens} tokens · Estimated cost: {cost}'
  },
  'gui.shell.allSessions': {'zh': '全部会话…', 'en': 'All sessions…'},
  'gui.shell.todos': {'zh': '待办', 'en': 'To-dos'},
  'gui.shell.stats': {'zh': '用量', 'en': 'Usage'},
  'gui.shell.settings': {'zh': '设置', 'en': 'Settings'},
  'gui.shell.skipToMain': {'zh': '跳到主内容', 'en': 'Skip to main content'},
  'gui.shell.stop': {'zh': '停止', 'en': 'Stop'},
  'gui.shell.sidebar.toggle': {'zh': '折叠或展开侧栏', 'en': 'Toggle sidebar'},
  'gui.shell.inspector.toggle': {'zh': '折叠或展开检查器', 'en': 'Toggle inspector'},
  'gui.shell.inspector.title': {'zh': '工作台', 'en': 'Workspace'},
  'gui.shell.theme.label': {'zh': '主题', 'en': 'Theme'},
  'gui.shell.theme.auto': {'zh': '跟随系统', 'en': 'Follow system'},
  'gui.shell.theme.light': {'zh': '浅色', 'en': 'Light'},
  'gui.shell.theme.dark': {'zh': '深色', 'en': 'Dark'},
  'gui.shell.connection.connected': {'zh': '已连接', 'en': 'Connected'},
  'gui.shell.connection.connecting': {'zh': '连接中…', 'en': 'Connecting…'},
  'gui.shell.connection.disconnected': {'zh': '未连接引擎', 'en': 'Not connected'},
  'gui.shell.connection.error': {'zh': '连接失败', 'en': 'Connection failed'},
  'gui.shell.connection.mcpWarning': {
    'zh': '{count} 个 MCP 服务未连接',
    'en': '{count} MCP servers not connected'
  },
  'gui.shell.inspector.tabs.orchestrator': {'zh': '子代理', 'en': 'Agents'},
  'gui.shell.inspector.tabs.todos': {'zh': '待办', 'en': 'To-dos'},
  'gui.shell.inspector.tabs.stats': {'zh': '用量', 'en': 'Usage'},
  'gui.shell.empty.title': {
    'zh': '开始和 1t-code 对话',
    'en': 'Start a conversation with 1t-code'
  },
  'gui.shell.empty.body': {
    'zh': '输入问题或任务，或从最近会话继续',
    'en': 'Ask a question or describe a task, or continue from a recent session'
  },
  'gui.shell.empty.start': {'zh': '开始对话', 'en': 'Start chatting'},
  'gui.shell.empty.chooseDir': {
    'zh': '选择工作目录',
    'en': 'Choose working directory'
  },
  'gui.shell.loading.workspace': {'zh': '正在加载工作区…', 'en': 'Loading workspace…'},
  'gui.shell.loading.sessions': {'zh': '正在加载会话…', 'en': 'Loading sessions…'},
  'gui.shell.partialFailures.mcp': {
    'zh': '{count} 个 MCP 服务未连接 · 查看详情',
    'en': '{count} MCP servers not connected · View details'
  },
  'gui.shell.partialFailures.models': {
    'zh': '模型列表部分加载失败 · 查看详情',
    'en': 'Some models failed to load · View details'
  },
  'gui.shell.partialFailures.viewDetails': {'zh': '查看详情', 'en': 'View details'},
  'gui.confirm.newSession.title': {
    'zh': '放弃当前会话并新建？',
    'en': 'Discard current session and start new?'
  },
  'gui.confirm.newSession.body': {
    'zh': '未完成内容不保存；运行中则先结束任务。',
    'en': 'Unsaved content will not be kept; a running task is stopped first.'
  },
  'gui.confirm.newSession.action': {
    'zh': '放弃并新建',
    'en': 'Discard and start new'
  },
  'gui.confirm.switchSession.title': {
    'zh': '切换到其他会话？',
    'en': 'Switch to another session?'
  },
  'gui.confirm.switchSession.body': {
    'zh': '运行中的任务将结束，未发送的草稿会保留为草稿。',
    'en': 'A running task will be stopped and the unsent draft will be kept.'
  },
  'gui.confirm.switchSession.action': {
    'zh': '结束任务并切换',
    'en': 'Stop task and switch'
  },
  'gui.confirm.stopRun.title': {
    'zh': '结束当前任务？',
    'en': 'Stop the current task?'
  },
  'gui.confirm.stopRun.action': {'zh': '结束当前任务', 'en': 'Stop current task'},
  'gui.confirm.quitRunning.title': {
    'zh': '仍有任务在运行，退出 1t-code？',
    'en': 'A task is still running. Quit 1t-code?'
  },
  'gui.confirm.quitRunning.action': {
    'zh': '结束任务并退出',
    'en': 'Stop task and quit'
  },
  'gui.confirm.bypassPermissions.title': {
    'zh': '启用绕过权限检查？',
    'en': 'Enable bypassing permission checks?'
  },
  'gui.confirm.bypassPermissions.body': {
    'zh': '工具将不再逐项确认。',
    'en': 'Tools will no longer ask for confirmation one by one.'
  },
  'gui.confirm.bypassPermissions.action': {
    'zh': '启用绕过权限',
    'en': 'Enable bypass permissions'
  },
  'gui.chat.transcriptLabel': {'zh': '对话记录', 'en': 'Transcript'},
  'gui.chat.role.user': {'zh': '用户消息', 'en': 'User message'},
  'gui.chat.role.assistant': {'zh': '助手消息', 'en': 'Assistant message'},
  'gui.chat.role.info': {'zh': '提示', 'en': 'Info'},
  'gui.chat.role.error': {'zh': '错误', 'en': 'Error'},
  'gui.chat.jumpToLatest': {'zh': '跳到最新', 'en': 'Jump to latest'},
  'gui.chat.stop': {'zh': '停止生成', 'en': 'Stop generating'},
  'gui.chat.streaming': {'zh': '正在生成…', 'en': 'Generating…'},
  'gui.chat.empty.title': {'zh': '开始新的对话', 'en': 'Start a new conversation'},
  'gui.chat.empty.body': {
    'zh': '输入问题或粘贴代码，或从下方选择示例',
    'en': 'Ask a question or paste code, or pick an example below'
  },
  'gui.chat.empty.chip1': {
    'zh': '解释代码库结构',
    'en': 'Explain the codebase structure'
  },
  'gui.chat.empty.chip2': {'zh': '修复测试失败', 'en': 'Fix the failing tests'},
  'gui.chat.empty.chip3': {'zh': '总结最近改动', 'en': 'Summarize recent changes'},
  'gui.chat.empty.chip4': {'zh': '写单元测试', 'en': 'Write unit tests'},
  'gui.chat.thinking.title': {'zh': '思考过程', 'en': 'Thinking'},
  'gui.chat.thinking.active': {'zh': '思考中…', 'en': 'Thinking…'},
  'gui.chat.thinking.duration': {
    'zh': '用时 {duration}',
    'en': 'Took {duration}'
  },
  'gui.chat.thinking.expand': {'zh': '展开思考过程', 'en': 'Expand thinking'},
  'gui.chat.thinking.collapse': {'zh': '折叠思考过程', 'en': 'Collapse thinking'},
  'gui.chat.copy': {'zh': '复制', 'en': 'Copy'},
  'gui.chat.copied': {'zh': '已复制', 'en': 'Copied'},
  'gui.chat.copyMessage': {'zh': '复制消息', 'en': 'Copy message'},
  'gui.chat.copyCode': {'zh': '复制代码', 'en': 'Copy code'},
  'gui.chat.copyTool': {'zh': '复制工具详情', 'en': 'Copy tool details'},
  'gui.chat.code.language': {'zh': '文本', 'en': 'Text'},
  'gui.chat.tool.status.pending': {'zh': '等待中', 'en': 'Pending'},
  'gui.chat.tool.status.running': {'zh': '运行中', 'en': 'Running'},
  'gui.chat.tool.status.success': {'zh': '已完成', 'en': 'Done'},
  'gui.chat.tool.status.error': {'zh': '失败', 'en': 'Failed'},
  'gui.chat.tool.status.denied': {'zh': '已拒绝', 'en': 'Denied'},
  'gui.chat.tool.awaitingPermission': {
    'zh': '等待授权',
    'en': 'Awaiting permission'
  },
  'gui.chat.tool.input': {'zh': '输入', 'en': 'Input'},
  'gui.chat.tool.output': {'zh': '输出', 'en': 'Output'},
  'gui.chat.tool.emptyOutput': {'zh': '无输出', 'en': 'No output'},
  'gui.chat.tool.duration': {'zh': '耗时 {duration}', 'en': 'Took {duration}'},
  'gui.chat.tool.errorOutput': {'zh': '错误输出', 'en': 'Error output'},
  'gui.chat.tool.progress': {
    'zh': '已写入 {line}/{total} 行',
    'en': 'Wrote {line}/{total} lines'
  },
  'gui.chat.tool.newFile': {'zh': '新文件', 'en': 'New file'},
  'gui.chat.tool.diff.added': {'zh': '新增', 'en': 'Added'},
  'gui.chat.tool.diff.removed': {'zh': '删除', 'en': 'Removed'},
  'gui.chat.error.title': {'zh': '回复中断', 'en': 'Reply interrupted'},
  'gui.chat.error.retry': {'zh': '重新生成', 'en': 'Regenerate'},
  'gui.chat.error.retrying': {'zh': '正在重新生成…', 'en': 'Regenerating…'},
  'gui.chat.cancelled': {'zh': '已取消当前任务', 'en': 'Current task cancelled'},
  'gui.chat.compacted': {
    'zh': '上下文已压缩：移除 {removed} 条历史消息，保留摘要',
    'en': 'Context compacted: {removed} history messages removed, summary kept'
  },
  'gui.chat.task.started': {
    'zh': '后台任务 {id} 已启动：{command}',
    'en': 'Background task {id} started: {command}'
  },
  'gui.chat.task.completed': {
    'zh': '后台任务 {id} 已结束（退出码 {code}）',
    'en': 'Background task {id} finished (exit code {code})'
  },
  'gui.chat.task.completedKilled': {
    'zh': '后台任务 {id} 已结束（退出码 {code}，已终止）',
    'en': 'Background task {id} finished (exit code {code}, terminated)'
  },
  'gui.chat.attachmentCount': {
    'zh': '{count} 个附件',
    'en': '{count} attachments'
  },
  'gui.chat.assistantDone': {'zh': '助手回复完成', 'en': 'Assistant reply complete'},
  'gui.chat.selection.copyHint': {
    'zh': '拖选文本，按 Ctrl+C 复制',
    'en': 'Drag to select text, then press Ctrl+C to copy'
  },
  'gui.composer.placeholder': {
    'zh': '输入消息，输入 / 使用命令',
    'en': 'Type a message, or type / for commands'
  },
  'gui.composer.placeholder.orchestrator': {
    'zh': '输入任务愿望，输入 / 使用命令',
    'en': 'Describe your wish, or type / for commands'
  },
  'gui.composer.disabled.hint': {
    'zh': '请先完成配置',
    'en': 'Complete setup to start chatting'
  },
  'gui.composer.send': {'zh': '发送', 'en': 'Send'},
  'gui.composer.stop': {'zh': '停止', 'en': 'Stop'},
  'gui.composer.stopped': {'zh': '已停止生成', 'en': 'Generation stopped'},
  'gui.composer.thinkingChanged': {
    'zh': '思考强度：{name}',
    'en': 'Thinking level: {name}'
  },
  'gui.composer.error.submitFailed': {
    'zh': '消息发送失败，请检查连接后重试',
    'en': 'Failed to send the message. Check your connection and try again.'
  },
  'gui.composer.error.compactTooShort': {
    'zh': '当前上下文太短，无需压缩',
    'en': 'The context is too short to compact'
  },
  'gui.composer.error.unknownCommand': {
    'zh': '未知命令 /{name}，输入 /help 查看可用命令',
    'en': 'Unknown command /{name}. Type /help to see available commands.'
  },
  'gui.composer.error.orchestratorNeedsWish': {
    'zh': '/orchestrator 需要愿望描述，例如 /orchestrator 重构登录模块',
    'en':
        '/orchestrator needs a wish, e.g. /orchestrator refactor the login module'
  },
  'gui.composer.error.busy': {
    'zh': '任务运行中，完成后才能执行该操作',
    'en': 'A task is running. Try again when it finishes.'
  },
  'gui.composer.error.thinkingFailed': {
    'zh': '思考强度切换失败，已恢复原强度',
    'en': 'Failed to change thinking level; restored the previous one'
  },
  'gui.composer.shortcut.send': {'zh': 'Enter 发送', 'en': 'Enter to send'},
  'gui.composer.shortcut.newline': {
    'zh': 'Shift+Enter 换行',
    'en': 'Shift+Enter for a new line'
  },
  'gui.composer.shortcut.slash': {
    'zh': '按 / 查看命令',
    'en': 'Press / for commands'
  },
  'gui.composer.shortcut.palette': {
    'zh': 'Ctrl+K 命令面板',
    'en': 'Ctrl+K for command palette'
  },
  'gui.composer.confirm.clear': {
    'zh': '清空 {count} 条消息？',
    'en': 'Clear {count} messages?'
  },
  'gui.composer.confirm.exit': {'zh': '退出 1t-code？', 'en': 'Quit 1t-code?'},
  'gui.slash.empty': {
    'zh': '没有匹配的命令，按 Esc 关闭',
    'en': 'No matching commands. Press Esc to close.'
  },
  'gui.slash.source.builtin': {'zh': '内置', 'en': 'Built-in'},
  'gui.slash.source.custom': {'zh': '自定义', 'en': 'Custom'},
  'gui.slash.source.skill': {'zh': 'Skill', 'en': 'Skill'},
  'gui.palette.search': {
    'zh': '搜索命令、会话或模型…',
    'en': 'Search commands, sessions, or models…'
  },
  'gui.palette.group.builtin': {'zh': '内置命令', 'en': 'Built-in commands'},
  'gui.palette.group.custom': {'zh': '自定义命令', 'en': 'Custom commands'},
  'gui.palette.group.sessions': {'zh': '会话', 'en': 'Sessions'},
  'gui.palette.group.models': {'zh': '模型', 'en': 'Models'},
  'gui.palette.hint.navigate': {'zh': '↑↓ 选择', 'en': '↑↓ to navigate'},
  'gui.palette.hint.run': {'zh': 'Enter 执行', 'en': 'Enter to run'},
  'gui.palette.hint.close': {'zh': 'Esc 关闭', 'en': 'Esc to close'},
  'gui.thinking.label': {'zh': '思考强度', 'en': 'Thinking'},
  'gui.thinking.shortLabel': {'zh': '思考', 'en': 'Thinking'},
  'gui.thinking.off': {'zh': '不思考', 'en': 'Off'},
  'gui.thinking.low': {'zh': '低', 'en': 'Low'},
  'gui.thinking.medium': {'zh': '中', 'en': 'Medium'},
  'gui.thinking.high': {'zh': '高', 'en': 'High'},
  'gui.thinking.max': {'zh': '最高', 'en': 'Max'},
  'gui.cmd.help': {'zh': '显示帮助与快捷键', 'en': 'Show help and shortcuts'},
  'gui.cmd.clear': {
    'zh': '清空当前屏幕上的对话记录',
    'en': 'Clear the transcript on screen'
  },
  'gui.cmd.new': {'zh': '新建会话', 'en': 'Start a new session'},
  'gui.cmd.mode': {'zh': '切换权限模式', 'en': 'Switch permission mode'},
  'gui.cmd.mode.usage': {'zh': '[名称]', 'en': '[name]'},
  'gui.cmd.model': {'zh': '切换模型', 'en': 'Switch model'},
  'gui.cmd.model.usage': {'zh': '[名称]', 'en': '[name]'},
  'gui.cmd.thinking': {'zh': '调节思考强度', 'en': 'Adjust thinking level'},
  'gui.cmd.thinking.usage': {'zh': '[强度]', 'en': '[level]'},
  'gui.cmd.resume': {'zh': '恢复历史会话', 'en': 'Resume a past session'},
  'gui.cmd.resume.usage': {'zh': '[关键词]', 'en': '[keyword]'},
  'gui.cmd.compact': {'zh': '压缩上下文', 'en': 'Compact context'},
  'gui.cmd.stats': {'zh': '查看会话统计', 'en': 'Show session stats'},
  'gui.cmd.context': {'zh': '查看上下文占用', 'en': 'Show context usage'},
  'gui.cmd.cost': {'zh': '查看用量与费用', 'en': 'Show usage and cost'},
  'gui.cmd.todos': {'zh': '查看待办列表', 'en': 'Show the to-do list'},
  'gui.cmd.skills': {'zh': '列出可用 Skills', 'en': 'List available Skills'},
  'gui.cmd.agents': {'zh': '列出子代理定义', 'en': 'List subagent definitions'},
  'gui.cmd.mcp': {'zh': '查看 MCP 服务器状态', 'en': 'Show MCP server status'},
  'gui.cmd.doctor': {'zh': '环境诊断', 'en': 'Diagnostics'},
  'gui.cmd.permissions': {'zh': '查看权限规则', 'en': 'View permission rules'},
  'gui.cmd.orchestrator': {
    'zh': '多智能体许愿模式：/orchestrator <愿望>',
    'en': 'Multi-agent wish mode: /orchestrator <wish>'
  },
  'gui.cmd.orchestrator.usage': {'zh': '<愿望>', 'en': '<wish>'},
  'gui.cmd.exit': {'zh': '退出应用', 'en': 'Quit the app'},
  'gui.dialog.common.close': {'zh': '关闭', 'en': 'Close'},
  'gui.dialog.common.cancel': {'zh': '取消', 'en': 'Cancel'},
  'gui.dialog.common.retry': {'zh': '重试', 'en': 'Retry'},
  'gui.dialog.common.copy': {'zh': '复制', 'en': 'Copy'},
  'gui.dialog.common.copied': {'zh': '已复制', 'en': 'Copied'},
  'gui.dialog.common.loading': {'zh': '正在加载…', 'en': 'Loading…'},
  'gui.dialog.common.errorPrefix': {'zh': '错误：', 'en': 'Error: '},
  'gui.dialog.common.current': {'zh': '当前', 'en': 'Current'},
  'gui.dialog.common.optional': {'zh': '可选', 'en': 'Optional'},
  'gui.dialog.permission.title': {'zh': '允许执行此操作？', 'en': 'Allow this action?'},
  'gui.dialog.permission.queue': {
    'zh': '{current} / {total}',
    'en': '{current} / {total}'
  },
  'gui.dialog.permission.queue.semantics': {
    'zh': '权限请求 {current}，共 {total} 个',
    'en': 'Permission request {current} of {total}'
  },
  'gui.dialog.permission.reason': {'zh': '原因', 'en': 'Reason'},
  'gui.dialog.permission.modelNote': {
    'zh': '模型说明：{note}（模型自述，非系统校验）',
    'en':
        'Model note: {note} (reported by the model, not verified by the system)'
  },
  'gui.dialog.permission.risk.low': {'zh': '低风险', 'en': 'Low risk'},
  'gui.dialog.permission.risk.medium': {'zh': '中风险', 'en': 'Medium risk'},
  'gui.dialog.permission.risk.high': {'zh': '高风险', 'en': 'High risk'},
  'gui.dialog.permission.risk.low.hint': {
    'zh': '低风险：只读操作',
    'en': 'Low risk: read-only operations'
  },
  'gui.dialog.permission.risk.medium.hint': {
    'zh': '中风险：写入或执行命令',
    'en': 'Medium risk: writes files or runs commands'
  },
  'gui.dialog.permission.risk.high.hint': {
    'zh': '高风险：可能修改系统或绕过确认',
    'en': 'High risk: may modify the system or bypass confirmation'
  },
  'gui.dialog.permission.inputSummary': {
    'zh': '查看参数（{count} 项）',
    'en': 'View parameters ({count})'
  },
  'gui.dialog.permission.redacted': {'zh': '已脱敏', 'en': 'Redacted'},
  'gui.dialog.permission.allowOnce': {'zh': '允许一次', 'en': 'Allow once'},
  'gui.dialog.permission.allowAlways': {'zh': '始终允许', 'en': 'Always allow'},
  'gui.dialog.permission.allowAlwaysHint': {
    'zh': '选择后，此规则将保存到 .1t-code/settings.local.json',
    'en': 'Saves this rule to .1t-code/settings.local.json'
  },
  'gui.dialog.permission.deny': {'zh': '拒绝', 'en': 'Deny'},
  'gui.dialog.permission.submitError': {
    'zh': '未能提交决定：{error}，请重试',
    'en': 'Could not submit your decision: {error}. Please try again.'
  },
  'gui.dialog.question.title': {'zh': '请选择处理方式', 'en': 'Choose how to proceed'},
  'gui.dialog.question.recommended': {'zh': '推荐', 'en': 'Recommended'},
  'gui.dialog.question.other': {'zh': '其他…', 'en': 'Other…'},
  'gui.dialog.question.customPlaceholder': {
    'zh': '输入你的回答',
    'en': 'Type your answer'
  },
  'gui.dialog.question.submit': {'zh': '提交选择', 'en': 'Submit choice'},
  'gui.dialog.question.empty': {
    'zh': '没有可选项，请关闭后在输入框说明你的选择',
    'en':
        'No options. Close this dialog and describe your choice in the message box.'
  },
  'gui.dialog.info.title.help': {'zh': '帮助', 'en': 'Help'},
  'gui.dialog.info.title.stats': {'zh': '会话统计', 'en': 'Session stats'},
  'gui.dialog.info.title.context': {'zh': '上下文占用', 'en': 'Context usage'},
  'gui.dialog.info.title.cost': {'zh': '用量与费用', 'en': 'Usage and cost'},
  'gui.dialog.info.title.doctor': {'zh': '环境诊断', 'en': 'Diagnostics'},
  'gui.dialog.info.title.mcp': {'zh': 'MCP 服务器', 'en': 'MCP servers'},
  'gui.dialog.info.title.skills': {'zh': 'Skills', 'en': 'Skills'},
  'gui.dialog.info.title.agents': {'zh': '子代理', 'en': 'Agents'},
  'gui.dialog.info.title.todos': {'zh': '待办', 'en': 'To-dos'},
  'gui.dialog.info.title.permissions': {'zh': '权限规则', 'en': 'Permission rules'},
  'gui.dialog.info.empty.mcp': {
    'zh': '没有已配置的 MCP 服务器',
    'en': 'No MCP servers configured'
  },
  'gui.dialog.info.empty.skills': {
    'zh':
        '未发现 Skills（可放在 ~/.1t-code/skills、.1t-code/skills、.agent/skills、.claude/skills）',
    'en':
        'No Skills found (place them in ~/.1t-code/skills, .1t-code/skills, .agent/skills, or .claude/skills)'
  },
  'gui.dialog.info.empty.agents': {
    'zh': '未发现子代理定义（.1t-code/agents/*.md）',
    'en': 'No subagent definitions found (.1t-code/agents/*.md)'
  },
  'gui.dialog.info.empty.todos': {'zh': '当前没有待办', 'en': 'No to-dos yet'},
  'gui.dialog.info.empty.permissions': {
    'zh': '尚无权限规则',
    'en': 'No permission rules yet'
  },
  'gui.dialog.model.title': {'zh': '选择模型', 'en': 'Choose a model'},
  'gui.dialog.model.search': {'zh': '搜索模型', 'en': 'Search models'},
  'gui.dialog.model.useModel': {'zh': '使用此模型', 'en': 'Use this model'},
  'gui.dialog.model.manualPlaceholder': {
    'zh': '输入模型名',
    'en': 'Enter a model name'
  },
  'gui.dialog.model.loadError': {
    'zh': '无法获取模型列表：{error}。可直接输入模型名后使用此模型。',
    'en':
        'Could not load models: {error}. You can enter a model name and use it directly.'
  },
  'gui.dialog.model.empty': {
    'zh': '该提供方未返回模型，可在下方输入模型名',
    'en': 'No models returned. Enter a model name below.'
  },
  'gui.dialog.model.switchFailed': {
    'zh': '切换模型失败：{error}',
    'en': 'Failed to switch model: {error}'
  },
  'gui.dialog.resume.title': {'zh': '恢复会话', 'en': 'Resume a session'},
  'gui.dialog.resume.search': {'zh': '搜索会话', 'en': 'Search sessions'},
  'gui.dialog.resume.eventsCount': {
    'zh': '{count} 条事件',
    'en': '{count} events'
  },
  'gui.dialog.resume.newSession': {'zh': '新建会话', 'en': 'New session'},
  'gui.dialog.resume.empty': {
    'zh': '当前目录暂无历史会话',
    'en': 'No sessions in this directory yet'
  },
  'gui.dialog.resume.fork': {'zh': '从此会话分叉', 'en': 'Fork from this session'},
  'gui.dialog.resume.switchFailed': {
    'zh': '切换会话失败：{error}',
    'en': 'Failed to switch session: {error}'
  },
  'gui.dialog.resume.updatedJustNow': {'zh': '刚刚更新', 'en': 'Updated just now'},
  'gui.session.empty': {
    'zh': '当前目录暂无历史会话',
    'en': 'No sessions in this directory yet'
  },
  'gui.session.untitled': {'zh': '新对话', 'en': 'New chat'},
  'gui.onboarding.title': {'zh': '欢迎使用 1t-code', 'en': 'Welcome to 1t-code'},
  'gui.onboarding.tagline': {
    'zh': '在桌面上与编码代理协作',
    'en': 'Work with your coding agent on the desktop'
  },
  'gui.onboarding.point1': {
    'zh': '多个模型提供商，随时切换',
    'en': 'Multiple model providers, switch anytime'
  },
  'gui.onboarding.point2': {
    'zh': '本地工作区与会话持久化',
    'en': 'Local workspace with persistent sessions'
  },
  'gui.onboarding.point3': {
    'zh': '使用 Orchestrator 进行多智能体协作',
    'en': 'Collaborate with Orchestrator agents'
  },
  'gui.onboarding.skip': {'zh': '跳过', 'en': 'Skip'},
  'gui.onboarding.step.provider': {'zh': '选择提供方', 'en': 'Choose a provider'},
  'gui.onboarding.step.model': {'zh': '模型与端点', 'en': 'Model and endpoint'},
  'gui.onboarding.step.key': {'zh': 'API Key', 'en': 'API key'},
  'gui.onboarding.provider.anthropic': {'zh': 'Anthropic', 'en': 'Anthropic'},
  'gui.onboarding.provider.openai': {'zh': 'OpenAI', 'en': 'OpenAI'},
  'gui.onboarding.provider.compatible': {
    'zh': 'OpenAI 兼容',
    'en': 'OpenAI compatible'
  },
  'gui.onboarding.provider.mock': {'zh': 'Mock 演示', 'en': 'Mock demo'},
  'gui.onboarding.provider.anthropic.desc': {
    'zh': 'Claude Sonnet / Opus',
    'en': 'Claude Sonnet / Opus'
  },
  'gui.onboarding.provider.openai.desc': {
    'zh': 'GPT · Codex',
    'en': 'GPT · Codex'
  },
  'gui.onboarding.provider.compatible.desc': {
    'zh': 'DeepSeek · Qwen · Ollama',
    'en': 'DeepSeek · Qwen · Ollama'
  },
  'gui.onboarding.provider.mock.desc': {
    'zh': '无需 API Key',
    'en': 'No API key required'
  },
  'gui.onboarding.baseUrl': {'zh': 'Base URL', 'en': 'Base URL'},
  'gui.onboarding.baseUrlInvalid': {
    'zh': '请输入以 http:// 或 https:// 开头的地址',
    'en': 'Enter an address starting with http:// or https://'
  },
  'gui.onboarding.modelRequired': {'zh': '请输入模型名', 'en': 'Enter a model name'},
  'gui.onboarding.keyDetectedEnv': {
    'zh': '已检测到环境变量 {name}',
    'en': 'Found environment variable {name}'
  },
  'gui.onboarding.keyDetectedLocal': {
    'zh': '已检测到本地凭据',
    'en': 'Found local credentials'
  },
  'gui.onboarding.keyPlaceholder': {
    'zh': '输入 API Key（可留空跳过）',
    'en': 'API key (leave blank to skip)'
  },
  'gui.onboarding.keyShow': {'zh': '显示 API Key', 'en': 'Show API key'},
  'gui.onboarding.keyHide': {'zh': '隐藏 API Key', 'en': 'Hide API key'},
  'gui.onboarding.keySkipHint': {
    'zh': '可留空跳过，稍后在设置中填写',
    'en': 'Leave blank to skip and set it later in Settings'
  },
  'gui.onboarding.saveFailed': {
    'zh': '保存配置失败：{error}',
    'en': 'Failed to save settings: {error}'
  },
  'gui.onboarding.back': {'zh': '上一步', 'en': 'Back'},
  'gui.onboarding.next': {'zh': '下一步', 'en': 'Next'},
  'gui.onboarding.finish': {'zh': '完成', 'en': 'Finish'},
  'gui.settings.title': {'zh': '设置', 'en': 'Settings'},
  'gui.settings.subtitle': {
    'zh': '配置模型、外观与权限行为',
    'en': 'Configure models, appearance, and permissions'
  },
  'gui.settings.back': {'zh': '返回', 'en': 'Back'},
  'gui.settings.unsaved': {'zh': '有未保存的更改', 'en': 'Unsaved changes'},
  'gui.settings.loadedFrom': {'zh': '配置来源', 'en': 'Config sources'},
  'gui.settings.group.appearance': {'zh': '外观', 'en': 'Appearance'},
  'gui.settings.group.appearance.desc': {
    'zh': '主题与界面语言',
    'en': 'Theme and interface language'
  },
  'gui.settings.group.model': {'zh': '模型与提供方', 'en': 'Model and provider'},
  'gui.settings.group.model.desc': {
    'zh': '提供方、模型与 API Key',
    'en': 'Provider, model, and API key'
  },
  'gui.settings.group.behavior': {'zh': '行为', 'en': 'Behavior'},
  'gui.settings.group.behavior.desc': {
    'zh': '权限模式、上下文与沙箱',
    'en': 'Permission mode, context, and sandbox'
  },
  'gui.settings.group.update': {'zh': '更新', 'en': 'Updates'},
  'gui.settings.group.update.desc': {
    'zh': '检查新版本与更新地址',
    'en': 'Update checks and update URL'
  },
  'gui.settings.group.advanced': {'zh': '高级选项', 'en': 'Advanced options'},
  'gui.settings.group.advanced.desc': {
    'zh': '输出风格与搜索设置',
    'en': 'Output style and search settings'
  },
  'gui.settings.group.about': {'zh': '关于', 'en': 'About'},
  'gui.settings.group.about.desc': {
    'zh': '版本信息与配置来源',
    'en': 'Version and config sources'
  },
  'gui.settings.save': {'zh': '保存更改', 'en': 'Save changes'},
  'gui.settings.saved': {'zh': '已保存', 'en': 'Saved'},
  'gui.settings.advanced': {'zh': '高级', 'en': 'Advanced'},
  'gui.settings.discard.title': {
    'zh': '放弃未保存的更改？',
    'en': 'Discard unsaved changes?'
  },
  'gui.settings.discard.confirm': {'zh': '放弃更改', 'en': 'Discard changes'},
  'gui.settings.discard.keepEditing': {'zh': '继续编辑', 'en': 'Keep editing'},
  'gui.settings.reset.confirm': {
    'zh': '重置为默认值？此操作将覆盖当前自定义设置。',
    'en': 'Reset to defaults? This replaces your current custom settings.'
  },
  'gui.settings.theme': {'zh': '主题', 'en': 'Theme'},
  'gui.settings.theme.auto': {'zh': '跟随系统', 'en': 'Follow system'},
  'gui.settings.theme.light': {'zh': '浅色', 'en': 'Light'},
  'gui.settings.theme.dark': {'zh': '深色', 'en': 'Dark'},
  'gui.settings.language': {'zh': '语言', 'en': 'Language'},
  'gui.settings.language.auto': {'zh': '跟随系统', 'en': 'Follow system'},
  'gui.settings.language.zh': {'zh': '中文', 'en': 'Chinese'},
  'gui.settings.language.en': {'zh': 'English', 'en': 'English'},
  'gui.settings.provider': {'zh': '提供方', 'en': 'Provider'},
  'gui.settings.model': {'zh': '模型名', 'en': 'Model'},
  'gui.settings.baseUrl': {'zh': 'Base URL', 'en': 'Base URL'},
  'gui.settings.apiKeyEnv': {
    'zh': 'API Key 环境变量名',
    'en': 'API key environment variable'
  },
  'gui.settings.permissionMode': {'zh': '权限模式', 'en': 'Permission mode'},
  'gui.settings.maxTurns': {'zh': '最大轮数', 'en': 'Max turns'},
  'gui.settings.autoCompact': {'zh': '自动压缩上下文', 'en': 'Auto-compact context'},
  'gui.settings.compactThreshold': {
    'zh': '压缩阈值（百分比）',
    'en': 'Compact threshold (percent)'
  },
  'gui.settings.sandbox': {'zh': '沙箱', 'en': 'Sandbox'},
  'gui.settings.allowPrivateFetch': {
    'zh': '允许私有网络请求',
    'en': 'Allow private network requests'
  },
  'gui.settings.allowedDirs': {
    'zh': '附加允许目录（每行一个绝对路径）',
    'en': 'Extra allowed directories (one absolute path per line)'
  },
  'gui.settings.updateUrl': {'zh': '更新检查地址', 'en': 'Update check URL'},
  'gui.settings.outputStyle': {'zh': '输出风格', 'en': 'Output style'},
  'gui.settings.searchUrl': {'zh': '搜索地址', 'en': 'Search URL'},
  'gui.settings.fieldRequired': {'zh': '此字段必填', 'en': 'This field is required'},
  'gui.settings.fieldUrl': {
    'zh': '请输入以 http:// 或 https:// 开头的有效地址',
    'en': 'Enter a valid address starting with http:// or https://'
  },
  'gui.settings.fieldIntRange': {
    'zh': '请输入 {min}–{max} 之间的整数',
    'en': 'Enter a whole number between {min} and {max}'
  },
  'gui.settings.fieldThresholdRange': {
    'zh': '请输入 {min}–{max} 之间的数值',
    'en': 'Enter a number between {min} and {max}'
  },
  'gui.settings.saveFailed': {
    'zh': '保存失败：{error}。请检查后重试。',
    'en': 'Failed to save: {error}. Check and try again.'
  },
  'gui.permissionMode.default': {
    'zh': '标准（每次确认）',
    'en': 'Default (ask every time)'
  },
  'gui.permissionMode.acceptEdits': {'zh': '自动接受编辑', 'en': 'Accept edits'},
  'gui.permissionMode.auto': {'zh': '低风险自动通过', 'en': 'Auto-approve low risk'},
  'gui.permissionMode.plan': {'zh': '只读规划', 'en': 'Read-only planning'},
  'gui.permissionMode.bypassPermissions': {
    'zh': '绕过权限',
    'en': 'Bypass permissions'
  },
  'gui.orch.panel.title': {'zh': 'Orchestrator', 'en': 'Orchestrator'},
  'gui.orch.badge.count': {'zh': '{count} 个子代理', 'en': '{count} agents'},
  'gui.orch.main.title': {'zh': '主会话', 'en': 'Main session'},
  'gui.orch.main.wish_label': {'zh': '愿望', 'en': 'Wish'},
  'gui.orch.main.permission_label': {'zh': '权限', 'en': 'Permission'},
  'gui.orch.main.agent_count': {'zh': '{count} 个子代理', 'en': '{count} agents'},
  'gui.orch.wish.placeholder': {'zh': '等待输入愿望…', 'en': 'Waiting for a wish…'},
  'gui.orch.waiting_dispatch': {
    'zh': '等待主代理拆解并派发子代理…',
    'en': 'Waiting for the main agent to split and dispatch sub-agents…'
  },
  'gui.orch.empty.title': {
    'zh': '尚未开启多智能体模式',
    'en': 'Multi-agent mode is not active'
  },
  'gui.orch.empty.body': {
    'zh': '主代理会把愿望拆解为并行子任务，并在这里显示每个子代理的进度',
    'en':
        "The main agent splits your wish into parallel subtasks and shows each sub-agent's progress here"
  },
  'gui.orch.empty.start': {'zh': '启动 Orchestrator', 'en': 'Start Orchestrator'},
  'gui.orch.empty.copyCommand': {'zh': '复制命令', 'en': 'Copy command'},
  'gui.orch.empty.enter_wish_hint': {
    'zh': '输入 /orchestrator <愿望> 开始',
    'en': 'Type /orchestrator <wish> to start'
  },
  'gui.orch.exit': {'zh': '退出多智能体模式', 'en': 'Exit orchestrator'},
  'gui.orch.action.start': {
    'zh': '启动 Orchestrator',
    'en': 'Start Orchestrator'
  },
  'gui.orch.selected': {'zh': '已选中', 'en': 'Selected'},
  'gui.orch.tab.label': {'zh': '子代理', 'en': 'Agents'},
  'gui.orch.tab.label.count': {'zh': '子代理，{count} 个', 'en': 'Agents, {count}'},
  'gui.orch.tabs.main': {'zh': '主会话', 'en': 'Main session'},
  'gui.orch.cycle_hint': {'zh': 'Ctrl+G 切换', 'en': 'Ctrl+G to switch'},
  'gui.orch.nudge_pending': {
    'zh': '主代理尚未派发子代理，正在要求其立即派发…',
    'en':
        'The main agent has not dispatched sub-agents yet; asking it to dispatch now…'
  },
  'gui.orch.task_preview': {'zh': '任务：{text}', 'en': 'Task: {text}'},
  'gui.orch.back_to_main': {'zh': '返回主会话', 'en': 'Back to main session'},
  'gui.orch.viewing_banner': {
    'zh': '正在查看子代理 {name}（{role}）· {status}',
    'en': 'Viewing sub-agent {name} ({role}) · {status}'
  },
  'gui.orch.viewing_readonly': {
    'zh': '子代理会话只读',
    'en': 'Sub-agent sessions are read-only'
  },
  'gui.orch.perm.title': {
    'zh': '子代理「{name}」请求权限',
    'en': 'Sub-agent "{name}" requests permission'
  },
  'gui.orch.status.queued': {'zh': '排队中', 'en': 'Queued'},
  'gui.orch.status.working': {'zh': '运行中', 'en': 'Running'},
  'gui.orch.status.done': {'zh': '已完成', 'en': 'Done'},
  'gui.orch.status.done.tooltip': {
    'zh': '等待主代理验收',
    'en': 'Awaiting main agent review'
  },
  'gui.orch.status.cancelled': {'zh': '已取消', 'en': 'Cancelled'},
  'gui.orch.status.error_prefix': {'zh': '错误：', 'en': 'Error: '},
  'gui.orch.status.waiting_permission': {
    'zh': '等待权限确认',
    'en': 'Awaiting permission'
  },
  'gui.orch.activity.reading_task': {
    'zh': '读取任务提示词…',
    'en': 'Reading task prompt…'
  },
  'gui.orch.activity.thinking': {'zh': '思考中…', 'en': 'Thinking…'},
  'gui.orch.activity.generating': {'zh': '生成回复中…', 'en': 'Generating reply…'},
  'gui.orch.activity.organizing': {
    'zh': '整理下一步…',
    'en': 'Planning next steps…'
  },
  'gui.orch.activity.tool_done': {
    'zh': '已完成，继续推理中…',
    'en': 'Done, continuing reasoning…'
  },
  'gui.orch.activity.tool_failed': {'zh': '执行失败', 'en': 'Execution failed'},
  'gui.orch.activity.running': {'zh': '运行中…', 'en': 'Running…'},
  'gui.orch.card.role_label': {'zh': '角色', 'en': 'Role'},
  'gui.orch.card.activity_label': {'zh': '状态', 'en': 'Status'},
  'gui.orch.card.files_label': {'zh': '文件', 'en': 'Files'},
  'gui.orch.card.more_files': {'zh': '+{count}', 'en': '+{count}'},
  'gui.orch.card.more_agents': {
    'zh': '… 还有 {count} 个子代理',
    'en': '… {count} more agents'
  },
  'gui.orch.batch.summary': {
    'zh': '{done} 已完成 · {failed} 失败 · {cancelled} 已取消',
    'en': '{done} done · {failed} failed · {cancelled} cancelled'
  },
  'gui.orch.error.load_title': {
    'zh': '无法加载子代理面板',
    'en': 'Could not load the agent panel'
  },
  'gui.orch.error.retry': {'zh': '重试', 'en': 'Retry'},
  'gui.todos.panel.title': {'zh': '待办', 'en': 'To-dos'},
  'gui.todos.progress': {'zh': '{done}/{total}', 'en': '{done}/{total}'},
  'gui.todos.progress.semantics': {
    'zh': '已完成 {done} 项，共 {total} 项',
    'en': '{done} of {total} completed'
  },
  'gui.todos.status.pending': {'zh': '待处理', 'en': 'Pending'},
  'gui.todos.status.in_progress': {'zh': '进行中', 'en': 'In progress'},
  'gui.todos.status.completed': {'zh': '已完成', 'en': 'Completed'},
  'gui.todos.empty.title': {'zh': '暂无待办', 'en': 'No to-dos yet'},
  'gui.todos.empty.body': {
    'zh': '助手创建待办后会显示在这里',
    'en': 'To-dos created by the assistant will appear here'
  },
  'gui.todos.loading': {'zh': '正在加载待办…', 'en': 'Loading to-dos…'},
  'gui.todos.error.title': {'zh': '无法加载待办', 'en': 'Could not load to-dos'},
  'gui.todos.error.retry': {'zh': '重试', 'en': 'Retry'},
  'gui.stats.panel.title': {'zh': '上下文与用量', 'en': 'Context and usage'},
  'gui.stats.group.identity': {'zh': '模型与权限', 'en': 'Model and permissions'},
  'gui.stats.group.session': {'zh': '会话信息', 'en': 'Session info'},
  'gui.stats.model': {'zh': '模型', 'en': 'Model'},
  'gui.stats.provider': {'zh': '提供方', 'en': 'Provider'},
  'gui.stats.permission_mode': {'zh': '权限模式', 'en': 'Permission mode'},
  'gui.stats.thinking_level': {'zh': '思考强度', 'en': 'Thinking level'},
  'gui.stats.context': {'zh': '上下文', 'en': 'Context'},
  'gui.stats.context.value': {
    'zh': '{used} / {window} Token · {pct}%',
    'en': '{used} / {window} tokens · {pct}%'
  },
  'gui.stats.tokens': {'zh': 'Token 用量', 'en': 'Token usage'},
  'gui.stats.tokens.input': {'zh': '输入', 'en': 'Input'},
  'gui.stats.tokens.output': {'zh': '输出', 'en': 'Output'},
  'gui.stats.tokens.cache_read': {'zh': '缓存读', 'en': 'Cache read'},
  'gui.stats.tokens.cache_write': {'zh': '缓存写', 'en': 'Cache write'},
  'gui.stats.tokens.total': {'zh': '合计', 'en': 'Total'},
  'gui.stats.cost': {'zh': '估算费用', 'en': 'Estimated cost'},
  'gui.stats.compactions': {
    'zh': '已压缩 {count} 次',
    'en': 'Compacted {count} times'
  },
  'gui.stats.session_id': {'zh': '会话 ID', 'en': 'Session ID'},
  'gui.stats.session_path': {'zh': '会话路径', 'en': 'Session path'},
  'gui.stats.cwd': {'zh': '工作目录', 'en': 'Working directory'},
  'gui.stats.messages': {
    'zh': '消息 {messages} 条 · 工具调用 {tools} 次 · 事件 {events} 条',
    'en': 'Messages: {messages} · Tool calls: {tools} · Events: {events}'
  },
  'gui.stats.age': {'zh': '已运行 {duration}', 'en': 'Running for {duration}'},
  'gui.stats.subagent_usage': {
    'zh': '子代理用量合计（估算）',
    'en': 'Sub-agent usage total (estimated)'
  },
  'gui.stats.copy': {'zh': '复制', 'en': 'Copy'},
  'gui.stats.copied': {'zh': '已复制', 'en': 'Copied'},
  'gui.stats.empty.title': {'zh': '暂无用量数据', 'en': 'No usage data yet'},
  'gui.stats.error.title': {
    'zh': '无法加载用量数据',
    'en': 'Could not load usage data'
  },
  'gui.stats.error.retry': {'zh': '重试', 'en': 'Retry'},
};
