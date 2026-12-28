/// 聊天控制器对外暴露的弹层意图与斜杠命令结果类型。
library;

import '../domain/domain.dart';

/// 控制器请求外壳打开的弹层种类。
enum ChatDialogKind {
  help,
  stats,
  context,
  cost,
  todos,
  skills,
  agents,
  mcp,
  doctor,
  permissions,
  modelPicker,
  sessionPicker,
  modeMenu,
  thinkingSelector,
  quitConfirm,
  clearConfirm,
}

/// 控制器发出的一次弹层请求；外壳通过 `takeDialogRequest` 取走并展示。
final class ChatDialogRequest {
  /// 创建弹层请求。
  const ChatDialogRequest({
    required this.kind,
    this.infoKind,
    this.query,
    this.count,
  });

  /// 弹层种类。
  final ChatDialogKind kind;

  /// 信息类弹层要加载的报告类型；非信息弹层时为 null。
  final InfoKind? infoKind;

  /// 会话选择器的初始搜索关键字；没有时为 null。
  final String? query;

  /// 确认类弹层附带的条目数量（例如清空的消息数）。
  final int? count;
}

/// 斜杠命令的执行结果，供输入区决定是否保留草稿或展示内联错误。
final class SlashCommandResult {
  /// 创建命令结果。
  const SlashCommandResult({
    required this.commandId,
    this.ok = true,
    this.errorKey,
    this.openedDialog = false,
    this.submitted = false,
  });

  /// 实际执行的命令名（不含斜杠）；无法解析时为 null。
  final String? commandId;

  /// 命令是否执行成功。
  final bool ok;

  /// 失败时对应的错误文案 key 或可读消息。
  final String? errorKey;

  /// 是否已请求外壳打开弹层或选择器。
  final bool openedDialog;

  /// 是否把展开后的文本作为普通消息提交。
  final bool submitted;
}
