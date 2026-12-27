/// 按恢复动作分类的错误类型。
sealed class HarnessError implements Exception {
  final String message;
  final String? requestId;
  const HarnessError(this.message, {this.requestId});

  /// 用户可见信息：说明如何恢复。
  String userMessage();

  @override
  String toString() => '$runtimeType: $message';
}

class ConfigError extends HarnessError {
  const ConfigError(super.message);
  @override
  String userMessage() => '配置错误：$message（检查 .1t-code/settings.json 或环境变量）';
}

class AuthError extends HarnessError {
  const AuthError(super.message, {super.requestId});
  @override
  String userMessage() => 'API Key 无效或未设置：$message（运行 /config 检查 provider 配置）';
}

class RateLimitedError extends HarnessError {
  final Duration? retryAfter;
  const RateLimitedError(super.message, {this.retryAfter, super.requestId});
  @override
  String userMessage() => '服务繁忙或限流：$message';
}

class ProviderError extends HarnessError {
  final int? status;
  final String? code;
  final bool retryable;
  const ProviderError(super.message,
      {this.status, this.code, this.retryable = false, super.requestId});
  @override
  String userMessage() => '模型服务错误${status != null ? '（$status）' : ''}：$message';
}

class ToolError extends HarnessError {
  const ToolError(super.message);
  @override
  String userMessage() => message;
}

class PermissionDeniedError extends HarnessError {
  const PermissionDeniedError(super.message);
  @override
  String userMessage() => '权限被拒绝：$message';
}

class CancelledError extends HarnessError {
  const CancelledError([super.message = 'cancelled']);
  @override
  String userMessage() => '已取消';
}

class ContextOverflowError extends HarnessError {
  const ContextOverflowError(super.message);
  @override
  String userMessage() => '上下文已满：$message';
}

class SandboxUnavailableError extends HarnessError {
  const SandboxUnavailableError(super.message);
  @override
  String userMessage() => '沙箱不可用：$message';
}

class PlatformError extends HarnessError {
  const PlatformError(super.message);
  @override
  String userMessage() => '平台错误：$message';
}

class SessionStorageError extends HarnessError {
  const SessionStorageError(super.message);
  @override
  String userMessage() => '会话存储错误：$message';
}

/// 把任意错误收敛为 HarnessError，不吞掉未知错误。
HarnessError asHarnessError(Object e) {
  if (e is HarnessError) return e;
  return PlatformError(e.toString());
}
