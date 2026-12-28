part of 'engine_gateway.dart';

InfoReport _buildInfoReport(_OneTEngineBinding binding, InfoKind kind) {
  final sections = switch (kind) {
    InfoKind.help => _helpSections(binding),
    InfoKind.stats => _statsSections(binding),
    InfoKind.context => _contextSections(binding),
    InfoKind.cost => _costSections(binding),
    InfoKind.todos => _todosSections(binding),
    InfoKind.skills => _skillsSections(binding),
    InfoKind.agents => _agentsSections(binding),
    InfoKind.mcp => _mcpSections(binding),
    InfoKind.doctor => _doctorSections(binding),
    InfoKind.permissions => _permissionsSections(binding),
  };
  return InfoReport(
    kind: kind,
    titleKey: 'gui.dialog.info.title.${kind.name}',
    sections: sections,
  );
}

List<InfoSection> _helpSections(_OneTEngineBinding binding) {
  final commandLines = <String>[
    for (final command in kBuiltinSlashCommands)
      '${'  /${command.id}'.padRight(14)} ${_t(command.descriptionKey)}',
  ];
  for (final name in binding._bundle.commands.commandNames) {
    final custom = binding._bundle.commands.findCommand(name);
    if (custom == null) continue;
    commandLines.add('  /$name${_t('help.custom')}');
  }
  for (final skill in binding._skillCommands.values) {
    final suffix = skill.description.isEmpty ? '' : ' — ${skill.description}';
    commandLines.add('  /${skill.name}$suffix${_t('help.skill')}');
  }
  final modeLines = <String>[
    for (final mode in PermissionMode.values)
      '  ${mode.label.padRight(18)} ${_t('mode.${mode.label}.desc')}',
    '  ${'orchestrator'.padRight(18)} ${_t('mode.orchestrator.desc')}',
  ];
  return [
    InfoSection(heading: _t('help.commands'), lines: commandLines),
    InfoSection(heading: _t('help.modes'), lines: modeLines),
    InfoSection(lines: [_t('help.shortcuts')]),
  ];
}

List<InfoSection> _statsSections(_OneTEngineBinding binding) {
  final engine = binding._engine;
  final state = engine.state;
  final caps = engine.options.provider.capabilities(state.model);
  final contextTokens = estimateContextTokens(
    system: '',
    messages: state.messages,
    tools: engine.options.tools.specs(),
  );
  final text = formatSessionStats(
    state: state,
    caps: caps,
    contextTokens: contextTokens,
    provider: binding._bundle.settings.provider,
    createdAt: binding._bundle.store.meta.createdAt,
    toolCalls: binding._toolCalls,
  );
  final lines = text.split('\n');
  return [InfoSection(lines: lines.length > 1 ? lines.sublist(1) : lines)];
}

List<InfoSection> _contextSections(_OneTEngineBinding binding) {
  final engine = binding._engine;
  final state = engine.state;
  final caps = engine.options.provider.capabilities(state.model);
  final tokens = estimateContextTokens(
    system: '',
    messages: state.messages,
    tools: engine.options.tools.specs(),
  );
  final percent = caps.contextWindow <= 0
      ? '0.0'
      : (tokens * 100 / caps.contextWindow).toStringAsFixed(1);
  final threshold = (binding._bundle.settings.compactThreshold * 100)
      .toStringAsFixed(0);
  return [
    InfoSection(
      lines: [
        '约 $tokens / ${caps.contextWindow} tokens（$percent%）',
        '消息 ${state.messages.length} 条',
        '已压缩 ${state.compactionCount} 次',
        '压缩阈值 $threshold%',
      ],
    ),
  ];
}

List<InfoSection> _costSections(_OneTEngineBinding binding) {
  final state = binding._engine.state;
  final usage = state.usage;
  return [
    InfoSection(
      lines: [
        '输入 ${usage.inputTokens}（缓存读 ${usage.cacheReadTokens} / 写 ${usage.cacheWriteTokens}）',
        '输出 ${usage.outputTokens}',
        '合计 ${usage.total} tokens',
        '估算费用 \$${state.cost.toStringAsFixed(4)}',
      ],
    ),
  ];
}

List<InfoSection> _todosSections(_OneTEngineBinding binding) {
  final todos = binding._engine.state.todos;
  if (todos.isEmpty) {
    return [
      InfoSection(lines: [_t('gui.dialog.info.empty.todos')]),
    ];
  }
  return [
    InfoSection(lines: [for (final todo in todos) _todoLine(todo)]),
  ];
}

String _todoLine(TodoItem todo) {
  final (icon, statusKey) = switch (todo.status) {
    'completed' => ('✓', 'gui.todos.status.completed'),
    'in_progress' => ('◐', 'gui.todos.status.in_progress'),
    _ => ('○', 'gui.todos.status.pending'),
  };
  final text = todo.status == 'in_progress'
      ? (todo.activeForm ?? todo.content)
      : todo.content;
  return '$icon ${_t(statusKey)}  $text';
}

List<InfoSection> _skillsSections(_OneTEngineBinding binding) {
  final skills = binding._bundle.skills.all;
  if (skills.isEmpty) {
    return [
      InfoSection(lines: [_t('gui.dialog.info.empty.skills')]),
    ];
  }
  return [
    InfoSection(
      lines: [
        for (final skill in skills)
          '  ${skill.name} [${skill.source}] ${skill.description}',
      ],
    ),
  ];
}

List<InfoSection> _agentsSections(_OneTEngineBinding binding) {
  final names = binding._bundle.commands.agentNames;
  if (names.isEmpty) {
    return [
      InfoSection(lines: [_t('gui.dialog.info.empty.agents')]),
    ];
  }
  return [
    InfoSection(
      lines: [
        for (final name in names)
          '  $name — ${binding._bundle.commands.findAgent(name)?.description ?? ''}',
      ],
    ),
  ];
}

List<InfoSection> _mcpSections(_OneTEngineBinding binding) {
  final mcp = binding._bundle.mcp;
  if (mcp == null) {
    return [
      InfoSection(lines: [_t('gui.dialog.info.empty.mcp')]),
    ];
  }
  final lines = <String>[
    for (final client in mcp.clients)
      '● ${client.serverName}  ${client.protocolVersion}  ${client.isRunning ? _t('status.running') : '已停止'}',
    for (final error in mcp.errors) '✗ $error',
  ];
  final tools = binding._engine.options.tools
      .names()
      .where((name) => name.startsWith('mcp__'))
      .toList();
  if (tools.isNotEmpty) lines.addAll(tools);
  return [InfoSection(lines: lines)];
}

List<InfoSection> _doctorSections(_OneTEngineBinding binding) {
  final settings = binding._bundle.settings;
  final loadedFrom = settings.loadedFrom.isEmpty
      ? '（无）'
      : settings.loadedFrom.join(', ');
  return [
    InfoSection(
      lines: [
        '  provider：${settings.provider}（${settings.providerConfig.type}）  model：${binding._engine.state.model}',
        '  sandbox：${binding._bundle.sandbox?.summary ?? '已禁用'}',
        '  platform：${Platform.operatingSystem}  ${Platform.operatingSystemVersion}',
        '  配置文件：$loadedFrom',
        '  数据目录：$dataHome',
        '  skills：${binding._bundle.skills.all.length} 个；自定义命令：${binding._bundle.commands.commandNames.length} 个；子代理：${binding._bundle.commands.agentNames.length} 个',
        '  MCP：${binding._bundle.mcp?.clients.length ?? 0} 个服务器已连接',
        '  会话存储：${binding._bundle.store.eventsPath}',
      ],
    ),
  ];
}

List<InfoSection> _permissionsSections(_OneTEngineBinding binding) {
  final permissions = binding._engine.options.permissions;
  final mode = permissions.mode;
  final lines = <String>[
    '权限模式：${mode.label}（${_t('mode.${mode.label}.desc')}）',
  ];
  final rules = permissions.rules;
  if (rules.isEmpty) {
    lines.add(_t('gui.dialog.info.empty.permissions'));
  } else {
    lines.addAll(rules.map(_ruleLine));
  }
  return [InfoSection(lines: lines)];
}

String _ruleLine(PermissionRule rule) {
  final target = rule.targetPattern == null ? '' : '(${rule.targetPattern})';
  return '  ${rule.action.name} ${rule.tool}$target [${rule.source}]';
}
