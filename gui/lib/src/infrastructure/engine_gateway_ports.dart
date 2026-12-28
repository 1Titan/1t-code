part of 'engine_gateway.dart';

/// 向用户提问的来源类型。
enum AskUserKind {
  /// 模型通过工具发起的普通提问。
  question,

  /// Orchestrator 子代理转发到主会话的权限询问。
  subagentPermission,
}

/// 权限请求的只读视图，由 `permission_requested` 事件转换而来。
final class PermissionRequestView {
  /// 创建权限请求视图。
  const PermissionRequestView({
    required this.id,
    required this.tool,
    required this.target,
    required this.reason,
    required this.risk,
    required this.input,
    this.modelNote,
  });

  /// 权限请求 id。
  final String id;

  /// 请求授权的工具名。
  final String tool;

  /// 操作目标描述。
  final String target;

  /// 请求原因。
  final String reason;

  /// 风险等级。
  final RiskLevel risk;

  /// 工具入参。
  final Map<String, dynamic> input;

  /// 模型补充说明；没有时为 null。
  final String? modelNote;
}

/// 需要用户回答的提问提示。
final class AskUserPrompt {
  /// 创建提问提示。
  const AskUserPrompt({
    required this.id,
    required this.question,
    this.options,
    this.allowCustom = true,
    this.kind = AskUserKind.question,
  });

  /// 提问 id。
  final String id;

  /// 问题文本。
  final String question;

  /// 预置选项；需要自由输入时为 null 或空。
  final List<String>? options;

  /// 是否允许用户输入自定义答案。
  final bool allowCustom;

  /// 提问来源。
  final AskUserKind kind;
}

/// 会话列表条目摘要。
final class SessionSummary {
  /// 创建会话摘要。
  const SessionSummary({
    required this.sessionId,
    required this.title,
    required this.cwd,
    required this.model,
    required this.provider,
    required this.createdAt,
    required this.updatedAt,
    required this.eventCount,
  });

  /// 会话 id。
  final String sessionId;

  /// 会话标题；空字符串表示未命名。
  final String title;

  /// 会话工作目录。
  final String cwd;

  /// 会话使用的模型。
  final String model;

  /// 会话使用的提供方。
  final String provider;

  /// 创建时间。
  final DateTime createdAt;

  /// 最近更新时间。
  final DateTime updatedAt;

  /// 已记录的事件条数。
  final int eventCount;
}

/// 模型选择器中的一个选项。
final class ModelOption {
  /// 创建模型选项。
  const ModelOption({required this.id, required this.label});

  /// 模型 id。
  final String id;

  /// 列表展示文本。
  final String label;
}

/// 自定义命令或 skill 命令的描述。
final class CustomCommandInfo {
  /// 创建命令描述。
  const CustomCommandInfo({
    required this.name,
    required this.description,
    required this.isSkill,
  });

  /// 命令名（不含前导斜杠）。
  final String name;

  /// 命令说明。
  final String description;

  /// true 表示来自 skill 命令，false 表示自定义命令。
  final bool isSkill;
}

/// 指定环境变量名称对应的凭据状态。
final class CredentialStatus {
  /// 创建凭据状态。
  const CredentialStatus({
    required this.envName,
    required this.fromEnvironment,
    required this.fromLocalStore,
  });

  /// 环境变量名。
  final String envName;

  /// 是否已从进程环境变量读取到非空值。
  final bool fromEnvironment;

  /// 是否已保存在本地凭据存储中。
  final bool fromLocalStore;
}

/// 打开（或恢复）会话时的请求参数。
final class OpenSessionRequest {
  /// 创建打开会话请求。
  const OpenSessionRequest({
    required this.cwd,
    this.resumeSessionId,
    this.modelOverride,
    this.modeOverride,
    this.loadMcp = true,
    this.askUser,
    this.onStatus,
  });

  /// 工作目录。
  final String cwd;

  /// 需要恢复的历史会话 id；新建会话时为 null。
  final String? resumeSessionId;

  /// 临时覆盖模型名。
  final String? modelOverride;

  /// 临时覆盖权限模式。
  final PermissionModeOption? modeOverride;

  /// 是否加载并连接 MCP 服务器。
  final bool loadMcp;

  /// 向用户提问的回调；返回答案文本，null 表示取消。
  final Future<String?> Function(AskUserPrompt prompt)? askUser;

  /// 启动过程中的状态消息回调（MCP 警告等）。
  final void Function(String message)? onStatus;
}

/// 端口层统一错误：根包异常在网关边界转换为此类型，不含堆栈信息。
final class GatewayException implements Exception {
  /// 创建端口异常。
  const GatewayException({required this.message, this.detail});

  /// 面向用户的错误说明。
  final String message;

  /// 原始错误细节；没有时为 null。
  final String? detail;

  @override
  String toString() => detail == null
      ? 'GatewayException: $message'
      : 'GatewayException: $message ($detail)';
}
