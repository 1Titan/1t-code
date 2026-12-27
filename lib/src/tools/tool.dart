import 'dart:async';
import 'dart:io';

import '../core/errors.dart';
import '../core/models.dart';
import '../core/state.dart';
import '../sandbox/sandbox.dart';
import 'background.dart';

/// 注入给工具执行的上下文（副作用与回调显式传入）。
class ToolContext {
  final String cwd;
  final CancelToken cancel;
  final int depth;
  final SandboxInfo? sandbox;
  final FutureOr<void> Function(String absPath)? snapshot;
  final Future<void> Function(List<TodoItem> todos)? setTodos;
  final Future<String> Function(String prompt, {String? agent, String? isolation})? runSubagent;
  final Future<String?> Function(String question, List<String>? options)? askUser;
  final String? Function(String name)? loadSkill;
  final BackgroundManager? background;

  /// 执行过程中的进度回调（例如 Write/Edit 逐行写入时的当前行号），由引擎转成事件推给界面。
  final Future<void> Function(Map<String, dynamic> data)? onProgress;

  const ToolContext({
    required this.cwd,
    required this.cancel,
    this.depth = 0,
    this.sandbox,
    this.snapshot,
    this.setTodos,
    this.runSubagent,
    this.askUser,
    this.loadSkill,
    this.background,
    this.onProgress,
  });
}

/// 工具端口。
abstract class Tool {
  ToolSpec get spec;

  /// 校验并执行。输入不合法或执行失败返回 ToolResult.error，不向上抛业务错误。
  Future<ToolResult> execute(Map<String, dynamic> input, ToolContext ctx);
}

class ToolRegistry {
  final Map<String, Tool> _tools = {};

  void register(Tool tool) => _tools[tool.spec.name] = tool;
  void unregister(String name) => _tools.remove(name);
  void registerAll(Iterable<Tool> tools) {
    for (final t in tools) {
      register(t);
    }
  }

  Tool? operator [](String name) => _tools[name];
  bool has(String name) => _tools.containsKey(name);
  List<ToolSpec> specs() => _tools.values.map((t) => t.spec).toList();
  List<String> names() => _tools.keys.toList();
  Map<String, Tool> get all => Map.unmodifiable(_tools);
}

/// 轻量 JSON Schema 校验（覆盖内置工具用到的子集），返回错误列表。
List<String> validateJsonSchema(Map<String, dynamic> schema, Object? value, {String path = r'$'}) {
  final errors = <String>[];
  final type = schema['type'];
  if (type is String) {
    final ok = switch (type) {
      'object' => value is Map,
      'array' => value is List,
      'string' => value is String,
      'number' => value is num,
      'integer' => value is int || (value is num && value == value.roundToDouble()),
      'boolean' => value is bool,
      'null' => value == null,
      _ => true,
    };
    if (!ok) {
      errors.add('$path: 期望类型 $type，实际 ${value.runtimeType}');
      return errors;
    }
  }
  if (schema['enum'] is List && value != null) {
    final allowed = schema['enum'] as List;
    if (!allowed.contains(value)) errors.add('$path: 取值必须是 $allowed 之一');
  }
  if (value is String) {
    final minLen = schema['minLength'];
    if (minLen is int && value.length < minLen) errors.add('$path: 长度不能小于 $minLen');
    if (schema['pattern'] is String && !RegExp(schema['pattern'] as String).hasMatch(value)) {
      errors.add('$path: 不匹配模式 ${schema['pattern']}');
    }
  }
  if (value is num) {
    final min = schema['minimum'];
    final max = schema['maximum'];
    if (min is num && value < min) errors.add('$path: 不能小于 $min');
    if (max is num && value > max) errors.add('$path: 不能大于 $max');
  }
  if (value is Map) {
    final required = (schema['required'] as List?)?.cast<String>() ?? const [];
    for (final r in required) {
      if (!value.containsKey(r) || value[r] == null) errors.add('$path.$r: 缺少必填字段');
    }
    final props = (schema['properties'] as Map?)?.cast<String, dynamic>() ?? const {};
    final additional = schema['additionalProperties'];
    for (final entry in value.entries) {
      final key = entry.key.toString();
      if (props.containsKey(key)) {
        final subSchema = (props[key] as Map).cast<String, dynamic>();
        errors.addAll(validateJsonSchema(subSchema, entry.value, path: '$path.$key'));
      } else if (additional == false) {
        errors.add('$path.$key: 不允许的字段');
      } else if (additional is Map) {
        errors.addAll(
            validateJsonSchema(additional.cast<String, dynamic>(), entry.value, path: '$path.$key'));
      }
    }
  }
  if (value is List && schema['items'] is Map) {
    final itemSchema = (schema['items'] as Map).cast<String, dynamic>();
    for (var i = 0; i < value.length; i++) {
      errors.addAll(validateJsonSchema(itemSchema, value[i], path: '$path[$i]'));
    }
  }
  return errors;
}

/// 带 schema 校验的统一入口包装。
abstract class BaseTool implements Tool {
  @override
  Future<ToolResult> execute(Map<String, dynamic> input, ToolContext ctx) async {
    final errors = validateJsonSchema(spec.inputSchema, input);
    if (errors.isNotEmpty) {
      return ToolResult.error('参数校验失败：${errors.join('; ')}');
    }
    try {
      return await run(input, ctx);
    } on HarnessError catch (e) {
      return ToolResult.error(e.userMessage());
    } on FileSystemException catch (e) {
      return ToolResult.error('文件系统错误：${e.message} (${e.path ?? ''})');
    } on ProcessException catch (e) {
      return ToolResult.error('进程执行失败：${e.message}');
    }
  }

  Future<ToolResult> run(Map<String, dynamic> input, ToolContext ctx);
}
