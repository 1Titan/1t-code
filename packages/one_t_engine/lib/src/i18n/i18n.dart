import 'dart:io';

import 'gui_messages.dart';

/// 轻量界面国际化：支持中文（zh）与英文（en），默认跟随系统语言。
class I18n {
  I18n._();

  static String? _override;

  /// 测试或显式切换语言：传 `zh` / `en`（或 `zh_CN` / `en_US`）；传 null 恢复跟随系统。
  static void setOverride(String? locale) => _override = locale;

  /// 当前生效语言（`zh` 或 `en`）。
  static String get locale {
    final raw = _override ?? detectSystemLocale();
    return raw.toLowerCase().startsWith('zh') ? 'zh' : 'en';
  }

  static bool get isChinese => locale == 'zh';

  /// 翻译并替换 `{name}` 占位符；缺失的键回退到中文再回退到键名。
  static String t(String key, {Map<String, String>? vars}) {
    final entry = _messages[key];
    var text = entry?[locale] ?? entry?['zh'] ?? key;
    if (vars != null) {
      vars.forEach((k, v) {
        text = text.replaceAll('{$k}', v);
      });
    }
    return text;
  }

  /// 检测系统语言：环境变量优先（ONE_T_LANG > LC_ALL > LC_MESSAGES > LANG），否则取系统 locale。
  static String detectSystemLocale() {
    final env = Platform.environment;
    for (final key in const ['ONE_T_LANG', 'LC_ALL', 'LC_MESSAGES', 'LANG']) {
      final v = env[key]?.trim();
      if (v != null && v.isNotEmpty) return v;
    }
    try {
      final name = Platform.localeName.trim();
      if (name.isNotEmpty) return name;
    } on Object {
      // 某些平台 localeName 不可用
    }
    return 'en';
  }
}

/// 顶层快捷函数：`tr('cmd.help')`。
String tr(String key, {Map<String, String>? vars}) => I18n.t(key, vars: vars);

const Map<String, Map<String, String>> _coreMessages = {
  'cmd.help': {'zh': '显示帮助', 'en': 'Show help'},
  'cmd.model': {
    'zh': '切换模型：/model 打开模型选择器（从当前 API 获取可用模型），或 /model <name> 直接切换',
    'en': 'Switch model: /model opens a picker fetched from the current API, or /model <name>'
  },
  'cmd.mode': {
    'zh': '查看或切换模式：/mode <default|acceptEdits|auto|plan|bypassPermissions|orchestrator>',
    'en': 'Show or switch mode: /mode <default|acceptEdits|auto|plan|bypassPermissions|orchestrator>'
  },
  'mode.orchestrator.desc': {
    'zh': '多 agent 许愿式编程模式：主代理拆解并派发子代理（/mode orchestrator 或 /orchestrator <愿望>）',
    'en': 'Multi-agent wish-coding mode: main agent decomposes and dispatches sub-agents'
  },
  'cmd.thinking': {'zh': '调节思考强度挡位（打开覆盖输入栏的磁吸挡位组件）', 'en': 'Adjust thinking level (opens detent selector over the input bar)'},
  'cmd.compact': {'zh': '手动压缩上下文', 'en': 'Compact context manually'},
  'cmd.context': {'zh': '查看上下文占用', 'en': 'Show context usage'},
  'cmd.cost': {'zh': '查看 token 用量与费用', 'en': 'Show token usage and cost'},
  'cmd.clear': {'zh': '清空当前屏幕上的对话记录（不删除会话文件）', 'en': 'Clear transcript on screen (keeps session file)'},
  'cmd.resume': {'zh': '打开会话选择器，用上下键选择并回车进入历史会话', 'en': 'Open session picker and resume a past session'},
  'cmd.orchestrator': {
    'zh': '多 agent 许愿式编程模式：/orchestrator <愿望>（主代理拆解派发子代理，右侧卡片可点击查看子代理会话）',
    'en': 'Multi-agent wish-coding mode: /orchestrator <wish> (main agent dispatches sub-agents; click sidebar cards to view them)'
  },
  'cmd.skills': {'zh': '列出可用 skills', 'en': 'List available skills'},
  'cmd.agents': {'zh': '列出子代理定义', 'en': 'List subagent definitions'},
  'cmd.mcp': {'zh': '查看 MCP 服务器状态', 'en': 'Show MCP server status'},
  'cmd.permissions': {'zh': '查看权限规则', 'en': 'Show permission rules'},
  'cmd.doctor': {'zh': '环境与能力自检', 'en': 'Environment and capability self-check'},
  'cmd.init': {'zh': '在当前目录生成 AGENTS.md 草案', 'en': 'Generate an AGENTS.md draft in current directory'},
  'cmd.image': {'zh': '附加图片到下一条消息：/image <path>（png/jpg/gif/webp）', 'en': 'Attach an image to the next message: /image <path> (png/jpg/gif/webp)'},
  'cmd.theme': {'zh': '切换主题：/theme [dark|noColor]', 'en': 'Switch theme: /theme [dark|noColor]'},
  'cmd.style': {'zh': '查看或切换输出风格：/style [name]', 'en': 'Show or switch output style: /style [name]'},
  'cmd.plugin': {'zh': '插件管理：/plugin list | install <目录> | remove <名称>', 'en': 'Plugin manager: /plugin list | install <dir> | remove <name>'},
  'cmd.review': {'zh': '评审当前 git diff：/review [关注点]', 'en': 'Review current git diff: /review [focus]'},
  'cmd.stats': {'zh': '查看会话统计（模型、上下文、token、费用、会话 ID 等）', 'en': 'Show session stats (model, context, tokens, cost, session id)'},
  'cmd.quit': {'zh': '退出', 'en': 'Quit'},

  'session.entered': {
    'zh': '已进入会话 {id}（{n} 条记录）。输入消息继续，或输入 /help 查看命令；Esc 中断，Shift+Tab 切换权限模式。',
    'en': 'Entered session {id} ({n} items). Type a message to continue or /help for commands; Esc interrupts, Shift+Tab cycles permission mode.'
  },
  'session.resumed': {
    'zh': '已恢复会话 {id}（{n} 条记录）。输入消息继续，或输入 /help 查看命令；Esc 中断，Shift+Tab 切换权限模式。',
    'en': 'Resumed session {id} ({n} items). Type a message to continue or /help for commands; Esc interrupts, Shift+Tab cycles permission mode.'
  },
  'input.placeholder': {'zh': '输入消息…  / 命令  @ 文件', 'en': 'Type a message…  / commands  @ files'},
  'input.hint': {
    'zh': ' Enter 发送 · Alt+Enter 换行 · Tab 补全 · Ctrl+P/N 历史 · /help 查看快捷键',
    'en': ' Enter to send · Alt+Enter newline · Tab complete · Ctrl+P/N history · /help for shortcuts'
  },
  'input.imagesPending': {'zh': ' · 待发送图片 x{n}', 'en': ' · pending images x{n}'},

  'status.running': {'zh': '运行中', 'en': 'Running'},
  'status.ready': {'zh': '就绪', 'en': 'Ready'},
  'status.scrolledUp': {'zh': '↑ 已上滚 {n} 行', 'en': '↑ scrolled up {n} lines'},
  'status.ctrlCHint': {'zh': '再按 Ctrl+C 退出', 'en': 'Press Ctrl+C again to exit'},
  'status.modeSwitched': {'zh': '✓ 已切换到 {name}', 'en': '✓ Switched to {name}'},

  'welcome.subtitle': {'zh': 'TUI coding agent', 'en': 'TUI coding agent'},
  'welcome.model': {'zh': '模型    ', 'en': 'Model   '},
  'welcome.cwd': {'zh': '工作目录', 'en': 'Workdir '},
  'welcome.mode': {'zh': '权限模式', 'en': 'Mode    '},
  'welcome.inputHint': {
    'zh': '直接输入任务开始；输入 / 查看命令，@ 引用文件',
    'en': 'Type a task to begin; press / for commands, @ to reference files'
  },
  'welcome.modeHint': {
    'zh': 'Shift+Tab 或 Ctrl+T 切换权限模式；/mode auto 让非高危操作自动通过',
    'en': 'Shift+Tab or Ctrl+T cycles permission mode; /mode auto auto-approves low-risk actions'
  },
  'welcome.orchestratorHint': {
    'zh': '多 agent：/orchestrator <愿望> 开启 Orchestrator 许愿式编程模式（或启动时加 --orchestrator）',
    'en': 'Multi-agent: /orchestrator <wish> enables Orchestrator wish-coding mode (or start with --orchestrator)'
  },

  'help.commands': {'zh': '命令：', 'en': 'Commands:'},
  'help.custom': {'zh': '（自定义）', 'en': ' (custom)'},
  'help.skill': {'zh': '（skill）', 'en': ' (skill)'},
  'help.modes': {
    'zh': '权限模式（Shift+Tab 或 Ctrl+T 循环切换，/mode <名称> 直接切换）：',
    'en': 'Permission modes (Shift+Tab or Ctrl+T cycles; /mode <name> to switch):'
  },
  'help.shortcuts': {
    'zh': '快捷键：Enter 发送 · Alt+Enter 换行 · Tab 补全 · Esc 中断/关闭补全 · Shift+Tab 或 Ctrl+T 切换模式 · 滚轮/PgUp/PgDn 滚动 · Ctrl+P/N 历史消息 · Ctrl+O 展开工具输出 · Ctrl+Z 撤销 · Ctrl+C 取消/退出 · /stats 查看会话统计',
    'en': 'Keys: Enter send · Alt+Enter newline · Tab complete · Esc interrupt/close completion · Shift+Tab or Ctrl+T cycle mode · wheel/PgUp/PgDn scroll · Ctrl+P/N history · Ctrl+O expand tool output · Ctrl+Z undo · Ctrl+C cancel/exit · /stats session stats'
  },

  'modal.permission.title': {'zh': '需要确认', 'en': 'Confirmation needed'},
  'modal.permission.dangerTitle': {'zh': '危险操作，请确认', 'en': 'Dangerous action — confirm'},
  'modal.permission.note': {'zh': '说明', 'en': 'Note'},
  'modal.permission.tool': {'zh': '工具', 'en': 'Tool'},
  'modal.permission.target': {'zh': '目标', 'en': 'Target'},
  'modal.permission.none': {'zh': '（无）', 'en': '(none)'},
  'modal.permission.allowOnce': {'zh': '允许一次', 'en': 'Allow once'},
  'modal.permission.alwaysAllow': {'zh': '始终允许（记住此类操作）', 'en': 'Always allow (remember this kind)'},
  'modal.permission.deny': {'zh': '拒绝', 'en': 'Deny'},
  'modal.permission.help': {
    'zh': '↑/↓ 选择 · Enter 确认 · y 允许 · a 始终允许 · n 拒绝 · Esc 取消',
    'en': '↑/↓ select · Enter confirm · y allow · a always allow · n deny · Esc cancel'
  },
  'modal.ask.title': {'zh': '模型提问', 'en': 'Model question'},
  'modal.ask.help': {'zh': '↑/↓ 选择 · Enter 确认 · Esc 取消', 'en': '↑/↓ select · Enter confirm · Esc cancel'},
  'modal.details.more': {'zh': '… 其余 {n} 字已省略', 'en': '… {n} more chars omitted'},

  'picker.title': {'zh': '选择要恢复的会话', 'en': 'Choose a session to resume'},
  'picker.subtitle': {'zh': '共 {n} 个 · 按更新时间排序', 'en': '{n} total · sorted by update time'},
  'picker.untitled': {'zh': '（无标题）', 'en': '(untitled)'},
  'picker.help': {
    'zh': '  ↑/↓ 或滚轮选择 · PgUp/PgDn 翻页 · Enter 进入该会话 · Esc 取消',
    'en': '  ↑/↓ or wheel select · PgUp/PgDn page · Enter open session · Esc cancel'
  },
  'picker.footer': {'zh': '  显示 {a}-{b} / {n}', 'en': '  showing {a}-{b} / {n}'},
  'picker.current': {'zh': ' 会话选择中 · 当前会话：{id}', 'en': ' Session picker · current session: {id}'},

  'modelPicker.title': {'zh': '选择模型', 'en': 'Choose a model'},
  'modelPicker.subtitle': {'zh': '共 {n} 个 · 来自当前 API', 'en': '{n} total · fetched from current API'},
  'modelPicker.current': {'zh': '（当前）', 'en': '(current)'},
  'modelPicker.help': {
    'zh': '  ↑/↓ 或滚轮选择 · PgUp/PgDn 翻页 · Enter 切换模型 · Esc 取消',
    'en': '  ↑/↓ or wheel select · PgUp/PgDn page · Enter switch model · Esc cancel'
  },
  'modelPicker.loading': {'zh': '正在获取模型列表…', 'en': 'Fetching models…'},
  'modelPicker.empty': {'zh': '当前 API 未返回任何模型', 'en': 'The current API returned no models'},
  'modelPicker.failed': {'zh': '获取模型列表失败：{msg}', 'en': 'Failed to fetch models: {msg}'},
  'modelPicker.switched': {'zh': '✓ 模型：{model}', 'en': '✓ Model: {model}'},

  'info.help': {'zh': '←/↑/↓ 或滚轮 / PgUp/PgDn 滚动 · Esc/Enter 关闭', 'en': '↑/↓ or wheel / PgUp/PgDn scroll · Esc/Enter close'},

  'thinking.title': {'zh': '思考强度', 'en': 'Thinking level'},
  'thinking.help': {
    'zh': ' ←/→ 磁吸切换挡位 · 1-{n} 直达 · Enter 确认 · Esc 取消',
    'en': ' ←/→ snap detents · 1-{n} jump · Enter confirm · Esc cancel'
  },
  'thinking.level.off': {'zh': '关闭', 'en': 'Off'},
  'thinking.level.low': {'zh': '低', 'en': 'Low'},
  'thinking.level.medium': {'zh': '中', 'en': 'Medium'},
  'thinking.level.high': {'zh': '高', 'en': 'High'},
  'thinking.level.max': {'zh': '最高', 'en': 'Max'},
  'thinking.desc.off': {'zh': '不启用扩展思考，直接作答', 'en': 'No extended thinking; answer directly'},
  'thinking.desc.low': {'zh': '轻量思考：适合简单查询与小改动', 'en': 'Light thinking: quick lookups and small edits'},
  'thinking.desc.medium': {'zh': '适度思考：日常编码任务的默认挡位', 'en': 'Balanced thinking: default for everyday coding'},
  'thinking.desc.high': {'zh': '深度思考：复杂调试、架构设计与多步重构', 'en': 'Deep thinking: complex debugging, design and multi-step refactors'},
  'thinking.desc.max': {'zh': '最大思考预算：困难问题与长链路推理', 'en': 'Maximum budget: hard problems and long reasoning chains'},
  'thinking.switched': {
    'zh': '已切换思考强度：{name}（{label}）— JSON：{json}',
    'en': 'Thinking level set: {name} ({label}) — JSON: {json}'
  },
  'thinking.toast': {
    'zh': '✓ 思考强度：{name}（{label}）',
    'en': '✓ Thinking: {name} ({label})'
  },
  'thinking.unknown': {
    'zh': '未知思考强度：{arg}（可选：{options}）',
    'en': 'Unknown thinking level: {arg} (options: {options})'
  },

  'sidebar.title': {'zh': '任务', 'en': 'Tasks'},
  'sidebar.more': {'zh': '… 还有 {n} 项', 'en': '… {n} more'},

  'mode.default.name': {'zh': 'default · 每次确认', 'en': 'default · confirm each time'},
  'mode.acceptEdits.name': {'zh': 'acceptEdits · 自动接受编辑', 'en': 'acceptEdits · auto-accept edits'},
  'mode.auto.name': {'zh': 'auto · 低风险自动通过', 'en': 'auto · auto-approve low risk'},
  'mode.plan.name': {'zh': 'plan · 只读规划', 'en': 'plan · read-only planning'},
  'mode.bypassPermissions.name': {'zh': 'bypassPermissions · 全部放行', 'en': 'bypassPermissions · allow all'},
  'mode.default.desc': {
    'zh': '只读工具自动放行；写入、命令、联网与子代理都需确认',
    'en': 'Read-only tools run automatically; writes, commands, network and subagents need confirmation'
  },
  'mode.acceptEdits.desc': {
    'zh': '工作区内文件编辑自动放行；命令、联网与子代理仍需确认',
    'en': 'Edits inside the workspace are auto-approved; commands, network and subagents still ask'
  },
  'mode.auto.desc': {
    'zh': '工作区写入、普通命令、联网读取与子代理自动放行；只有高危命令与越界写入需确认',
    'en': 'Workspace writes, normal commands, network reads and subagents are auto-approved; only dangerous commands and out-of-workspace writes ask'
  },
  'mode.plan.desc': {
    'zh': '只读调研并给出计划；任何写入与命令都被拒绝',
    'en': 'Read-only research and planning; all writes and commands are denied'
  },
  'mode.bypassPermissions.desc': {
    'zh': '除 deny 规则与高危命令外全部放行（谨慎使用）',
    'en': 'Everything except deny rules and dangerous commands is allowed (use with care)'
  },
};

const Map<String, Map<String, String>> _messages = {
  ..._coreMessages,
  ...kGuiMessages,
};
