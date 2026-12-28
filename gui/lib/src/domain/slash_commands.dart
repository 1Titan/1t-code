/// 内置斜杠命令的元数据；行为语义见 `composer.md` §3。
final class SlashCommand {
  /// 创建一条内置命令描述。
  const SlashCommand({
    required this.id,
    required this.descriptionKey,
    this.usageKey,
    this.needsArg = false,
    this.runsWhileBusy = false,
  });

  /// 命令名（不含前导斜杠），如 `mode`。
  final String id;

  /// 描述文案的 i18n key，如 `gui.cmd.mode`。
  final String descriptionKey;

  /// 参数提示文案的 i18n key，如 `gui.cmd.mode.usage`；无参数时为 null。
  final String? usageKey;

  /// 是否必须携带参数（缺参由 controller 报错或弹菜单）。
  final bool needsArg;

  /// 运行中是否仍可执行；只读类命令为 true。
  final bool runsWhileBusy;
}

/// GUI 内置的 19 条斜杠命令，顺序与 `composer.md` §3 一致。
const List<SlashCommand> kBuiltinSlashCommands = [
  SlashCommand(id: 'help', descriptionKey: 'gui.cmd.help', runsWhileBusy: true),
  SlashCommand(id: 'clear', descriptionKey: 'gui.cmd.clear'),
  SlashCommand(id: 'new', descriptionKey: 'gui.cmd.new'),
  SlashCommand(
    id: 'mode',
    descriptionKey: 'gui.cmd.mode',
    usageKey: 'gui.cmd.mode.usage',
    runsWhileBusy: true,
  ),
  SlashCommand(
    id: 'model',
    descriptionKey: 'gui.cmd.model',
    usageKey: 'gui.cmd.model.usage',
    runsWhileBusy: true,
  ),
  SlashCommand(
    id: 'thinking',
    descriptionKey: 'gui.cmd.thinking',
    usageKey: 'gui.cmd.thinking.usage',
    runsWhileBusy: true,
  ),
  SlashCommand(
    id: 'resume',
    descriptionKey: 'gui.cmd.resume',
    usageKey: 'gui.cmd.resume.usage',
  ),
  SlashCommand(id: 'compact', descriptionKey: 'gui.cmd.compact'),
  SlashCommand(
    id: 'stats',
    descriptionKey: 'gui.cmd.stats',
    runsWhileBusy: true,
  ),
  SlashCommand(
    id: 'context',
    descriptionKey: 'gui.cmd.context',
    runsWhileBusy: true,
  ),
  SlashCommand(id: 'cost', descriptionKey: 'gui.cmd.cost', runsWhileBusy: true),
  SlashCommand(
    id: 'todos',
    descriptionKey: 'gui.cmd.todos',
    runsWhileBusy: true,
  ),
  SlashCommand(id: 'skills', descriptionKey: 'gui.cmd.skills'),
  SlashCommand(id: 'agents', descriptionKey: 'gui.cmd.agents'),
  SlashCommand(id: 'mcp', descriptionKey: 'gui.cmd.mcp'),
  SlashCommand(id: 'doctor', descriptionKey: 'gui.cmd.doctor'),
  SlashCommand(id: 'permissions', descriptionKey: 'gui.cmd.permissions'),
  SlashCommand(
    id: 'orchestrator',
    descriptionKey: 'gui.cmd.orchestrator',
    usageKey: 'gui.cmd.orchestrator.usage',
    needsArg: true,
  ),
  SlashCommand(id: 'exit', descriptionKey: 'gui.cmd.exit'),
];

/// 按命令名查找内置命令；忽略前导斜杠、首尾空白与大小写。
SlashCommand? findSlashCommand(String id) {
  final normalized = id.trim().toLowerCase();
  if (normalized.isEmpty) return null;
  final name = normalized.startsWith('/')
      ? normalized.substring(1)
      : normalized;
  for (final command in kBuiltinSlashCommands) {
    if (command.id == name) return command;
  }
  return null;
}

/// 按输入过滤内置命令：空前缀返回全量，前缀命中优先，其次子串命中（命令名或描述 key）。
List<SlashCommand> filterSlashCommands(String query) {
  final normalized = query.trim().toLowerCase();
  final needle = normalized.startsWith('/')
      ? normalized.substring(1)
      : normalized;
  if (needle.isEmpty) return kBuiltinSlashCommands;
  final prefix = <SlashCommand>[];
  final substring = <SlashCommand>[];
  for (final command in kBuiltinSlashCommands) {
    if (command.id.startsWith(needle)) {
      prefix.add(command);
    } else if (_matchesDescription(command, needle)) {
      substring.add(command);
    }
  }
  return [...prefix, ...substring];
}

bool _matchesDescription(SlashCommand command, String needle) =>
    command.descriptionKey.toLowerCase().contains(needle) ||
    (command.usageKey?.toLowerCase().contains(needle) ?? false);
