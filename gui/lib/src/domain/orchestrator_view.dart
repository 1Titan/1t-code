import 'engine_contract.dart';

/// 子代理卡片的状态，映射自根包 `OrchestratorAgent.status`（见 `orchestrator.md` §2）。
enum AgentStatus { queued, working, waitingPermission, done, error, cancelled }

/// 子代理当前活动摘要：标题短语 + 明细 + 可选活动工具名。
final class AgentActivity {
  /// 创建活动摘要。
  const AgentActivity({
    required this.kicker,
    required this.detail,
    this.activeTool,
  });

  /// 活动标题（i18n key 或已翻译文本）。
  final String kicker;

  /// 活动明细，通常为工具摘要或错误首行。
  final String detail;

  /// 正在执行的工具名；没有时为 null。
  final String? activeTool;

  /// 复制并替换指定字段。
  AgentActivity copyWith({
    String? kicker,
    String? detail,
    String? activeTool,
  }) => AgentActivity(
    kicker: kicker ?? this.kicker,
    detail: detail ?? this.detail,
    activeTool: activeTool ?? this.activeTool,
  );
}

/// Orchestrator 面板中单张子代理卡片的视图数据。
final class AgentCardView {
  /// 创建子代理卡片视图。
  const AgentCardView({
    required this.agentId,
    required this.index,
    required this.name,
    required this.role,
    required this.status,
    required this.activity,
    this.durationMs,
    this.startedAtMs,
    this.files = const [],
    this.taskPromptPreview = '',
    this.errorMessage,
    this.isSelected = false,
  });

  /// 子代理 id（`a1`、`a2`…），主会话使用 `main`。
  final String agentId;

  /// 从 1 开始的展示序号。
  final int index;

  /// 子代理名称。
  final String name;

  /// 子代理角色，默认 `implementer`。
  final String role;

  /// 当前状态。
  final AgentStatus status;

  /// 耗时（毫秒）；未开始或未知时为 null。
  final int? durationMs;

  /// 开始时间（自 epoch 起的毫秒数）；未开始时为 null。
  final int? startedAtMs;

  /// 最近活动摘要。
  final AgentActivity activity;

  /// 任务声明的目标文件列表。
  final List<String> files;

  /// 任务提示词预览（前 220 字）。
  final String taskPromptPreview;

  /// 出错信息首行；无错误时为 null。
  final String? errorMessage;

  /// 是否为当前选中卡片。
  final bool isSelected;

  /// 复制并替换常用展示字段。
  AgentCardView copyWith({
    AgentStatus? status,
    int? durationMs,
    AgentActivity? activity,
    bool? isSelected,
  }) => AgentCardView(
    agentId: agentId,
    index: index,
    name: name,
    role: role,
    status: status ?? this.status,
    durationMs: durationMs ?? this.durationMs,
    startedAtMs: startedAtMs,
    activity: activity ?? this.activity,
    files: files,
    taskPromptPreview: taskPromptPreview,
    errorMessage: errorMessage,
    isSelected: isSelected ?? this.isSelected,
  );
}

/// Orchestrator 整体视图：主会话愿望、权限模式与全部子代理卡片。
final class OrchestratorView {
  /// 创建 Orchestrator 视图；默认未激活且无子代理。
  const OrchestratorView({
    this.active = false,
    this.wish = '',
    this.permissionMode = PermissionModeOption.defaultMode,
    this.agents = const [],
    this.selectedAgentId,
    this.batchSummary,
  });

  /// 是否处于 Orchestrator 模式。
  final bool active;

  /// 用户愿望原文。
  final String wish;

  /// 当前权限模式。
  final PermissionModeOption permissionMode;

  /// 子代理卡片列表，顺序即展示顺序。
  final List<AgentCardView> agents;

  /// 选中的子代理 id；null 表示主会话卡片。
  final String? selectedAgentId;

  /// 批次收尾汇总文案；批次未结束或无需提示时为 null。
  final String? batchSummary;

  /// 当前选中的子代理卡片；`selectedAgentId == null` 或未命中时为 null（主会话）。
  AgentCardView? get selected {
    final target = selectedAgentId;
    if (target == null) return null;
    for (final agent in agents) {
      if (agent.agentId == target) return agent;
    }
    return null;
  }
}
