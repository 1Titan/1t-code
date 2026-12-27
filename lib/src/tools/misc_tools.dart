import '../core/models.dart';
import '../core/state.dart';
import 'tool.dart';

class TodoWriteTool extends BaseTool {
  static const maxTodos = 50;

  @override
  final ToolSpec spec = const ToolSpec(
    name: 'TodoWrite',
    description: '创建或更新当前会话的任务清单，用于规划和向用户展示进度。每次传入完整清单。',
    risk: Risk.readOnly,
    inputSchema: {
      'type': 'object',
      'properties': {
        'todos': {
          'type': 'array',
          'items': {
            'type': 'object',
            'properties': {
              'content': {'type': 'string', 'minLength': 1},
              'status': {'type': 'string', 'enum': ['pending', 'in_progress', 'completed']},
              'activeForm': {'type': 'string'},
            },
            'required': ['content', 'status'],
            'additionalProperties': false,
          },
        },
      },
      'required': ['todos'],
      'additionalProperties': false,
    },
  );

  @override
  Future<ToolResult> run(Map<String, dynamic> input, ToolContext ctx) async {
    final raw = (input['todos'] as List).cast<Map>();
    if (raw.length > maxTodos) {
      return ToolResult.error('任务清单最多 $maxTodos 项，当前 ${raw.length} 项');
    }
    final todos = raw
        .map((t) => TodoItem(
              content: t['content'] as String,
              status: t['status'] as String,
              activeForm: t['activeForm'] as String?,
            ))
        .toList();
    await ctx.setTodos?.call(todos);
    final sb = StringBuffer();
    for (final t in todos) {
      final mark = switch (t.status) {
        'completed' => '[x]',
        'in_progress' => '[~]',
        _ => '[ ]',
      };
      sb.writeln('$mark ${t.content}');
    }
    return ToolResult('Todo list updated (${todos.length} items):\n${sb.toString().trimRight()}');
  }
}

class TaskTool extends BaseTool {
  static const maxDepth = 2;

  @override
  final ToolSpec spec = const ToolSpec(
    name: 'Task',
    description: '启动一个拥有独立上下文的子代理来完成任务，只回传结果摘要。适合并行调研或边界清晰的小任务。',
    risk: Risk.delegate,
    inputSchema: {
      'type': 'object',
      'properties': {
        'prompt': {'type': 'string', 'minLength': 1, 'description': '交给子代理的完整任务说明'},
        'description': {'type': 'string', 'description': '3-5 个词的简短任务描述'},
        'agent': {'type': 'string', 'description': '可选：要使用的子代理定义名称'},
        'isolation': {'type': 'string', 'enum': ['worktree'], 'description': '设为 worktree 时在独立 git worktree 与分支中工作，不直接修改当前工作区'},
      },
      'required': ['prompt'],
      'additionalProperties': false,
    },
  );

  @override
  Future<ToolResult> run(Map<String, dynamic> input, ToolContext ctx) async {
    if (ctx.runSubagent == null) return ToolResult.error('当前运行模式不支持子代理');
    if (ctx.depth >= maxDepth) {
      return ToolResult.error('子代理嵌套深度已达上限（$maxDepth 层），请直接完成任务');
    }
    final result = await ctx.runSubagent!(
      input['prompt'] as String,
      agent: input['agent'] as String?,
      isolation: input['isolation'] as String?,
    );
    return ToolResult(result);
  }
}

class SkillTool extends BaseTool {
  @override
  final ToolSpec spec = const ToolSpec(
    name: 'Skill',
    description: '加载指定 skill 的完整说明（SKILL.md 正文）后再按说明执行任务。',
    risk: Risk.readOnly,
    inputSchema: {
      'type': 'object',
      'properties': {
        'name': {'type': 'string', 'minLength': 1, 'description': 'skill 名称'},
      },
      'required': ['name'],
      'additionalProperties': false,
    },
  );

  @override
  Future<ToolResult> run(Map<String, dynamic> input, ToolContext ctx) async {
    if (ctx.loadSkill == null) return ToolResult.error('当前运行模式不支持 skills');
    final name = input['name'] as String;
    final body = ctx.loadSkill!(name);
    if (body == null) return ToolResult.error('未找到 skill：$name');
    return ToolResult('<skill name="$name">\n$body\n</skill>');
  }
}

class AskUserQuestionTool extends BaseTool {
  @override
  final ToolSpec spec = const ToolSpec(
    name: 'AskUserQuestion',
    description: '当需求不明确且无法从代码或环境中推断时，向用户提出一个带可选项的问题。',
    risk: Risk.readOnly,
    inputSchema: {
      'type': 'object',
      'properties': {
        'question': {'type': 'string', 'minLength': 1},
        'options': {
          'type': 'array',
          'items': {'type': 'string'},
          'description': '2-4 个候选答案',
        },
      },
      'required': ['question'],
      'additionalProperties': false,
    },
  );

  @override
  Future<ToolResult> run(Map<String, dynamic> input, ToolContext ctx) async {
    if (ctx.askUser == null) {
      return ToolResult.error('当前为非交互模式，无法向用户提问。请基于已有信息做出合理假设并继续');
    }
    final answer = await ctx.askUser!(
      input['question'] as String,
      (input['options'] as List?)?.cast<String>(),
    );
    if (answer == null) return ToolResult.error('用户未回答');
    return ToolResult('User answered: $answer');
  }
}
