import 'dart:convert';

import 'package:one_t_engine/one_t_engine.dart';
import 'package:test/test.dart';

void main() {
  group('核心模型与 reducer', () {
    SessionState seed() => const SessionState(
          sessionId: 's1',
          cwd: '/tmp',
          model: 'm1',
          providerName: 'mock',
        );

    test('事件序列化往返', () {
      final e = AgentEvent(7, EventTypes.userMessage, {'text': '你好'});
      final back = AgentEvent.fromJson(jsonDecode(e.toJsonLine()) as Map<String, dynamic>);
      expect(back.seq, 7);
      expect(back.type, EventTypes.userMessage);
      expect(back.data['text'], '你好');
    });

    test('reducer 追加消息、工具结果与用量', () {
      var s = seed();
      s = reduceEvent(s, AgentEvent(1, EventTypes.userMessage, {'text': 'hi'}));
      expect(s.messages.length, 1);
      expect(s.running, true);
      s = reduceEvent(s, AgentEvent(2, EventTypes.assistantMessage, {
        'blocks': [
          {'type': 'text', 'text': 'hello'},
          {'type': 'tool_use', 'id': 't1', 'name': 'Read', 'input': {'file_path': 'a'}},
        ],
      }));
      expect(s.messages.length, 2);
      expect(s.messages.last.toolUses.single.name, 'Read');
      s = reduceEvent(s, AgentEvent(3, EventTypes.toolResult, {
        'id': 't1',
        'name': 'Read',
        'content': 'x',
        'isError': false,
        'durationMs': 5,
      }));
      expect(s.messages.last.role, Role.tool);
      s = reduceEvent(s, AgentEvent(4, EventTypes.turnCompleted, {
        'usage': {'input_tokens': 10, 'output_tokens': 5},
        'cost': 0.01,
      }));
      expect(s.running, false);
      expect(s.usage.total, 15);
      expect(s.cost, 0.01);
    });

    test('contextCompacted 事件重建摘要消息并保留尾部', () {
      var s = seed();
      for (var i = 0; i < 6; i++) {
        s = reduceEvent(s, AgentEvent(i + 1, EventTypes.userMessage, {'text': 'm$i'}));
      }
      s = reduceEvent(s, AgentEvent(7, EventTypes.contextCompacted, {
        'summary': '摘要内容',
        'keepFrom': 4,
        'removed': 4,
      }));
      expect(s.messages.length, 3); // 摘要 + 2 条保留
      expect(s.messages.first.plainText, contains('摘要内容'));
      expect(s.messages[1].plainText, 'm4');
      expect(s.compactionCount, 1);
    });

    test('mode/model/todo 事件', () {
      var s = seed();
      s = reduceEvent(s, AgentEvent(1, EventTypes.modeChanged, {'mode': 'plan'}));
      expect(s.mode, PermissionMode.plan);
      s = reduceEvent(s, AgentEvent(2, EventTypes.modelChanged, {'model': 'x'}));
      expect(s.model, 'x');
      s = reduceEvent(s, AgentEvent(3, EventTypes.todoUpdated, {
        'todos': [
          {'content': 'a', 'status': 'completed'}
        ]
      }));
      expect(s.todos.single.status, 'completed');
    });

    test('权限模式循环', () {
      expect(PermissionMode.defaultMode.next, PermissionMode.acceptEdits);
      expect(PermissionMode.values.last.next, PermissionMode.defaultMode);
    });

    test('错误事件停止运行并记录错误', () {
      var s = seed().copyWith(running: true);
      s = reduceEvent(s, AgentEvent(1, EventTypes.error, {'message': 'boom'}));
      expect(s.running, false);
      expect(s.lastError, 'boom');
    });

    test('JsonSchema 校验', () {
      const schema = {
        'type': 'object',
        'properties': {
          'a': {'type': 'string', 'minLength': 2},
          'b': {'type': 'integer', 'minimum': 1},
        },
        'required': ['a'],
        'additionalProperties': false,
      };
      expect(validateJsonSchema(schema, {'a': 'ok', 'b': 3}), isEmpty);
      expect(validateJsonSchema(schema, {'b': 0}), isNotEmpty);
      expect(validateJsonSchema(schema, {'a': 'x', 'c': 1}), isNotEmpty);
      expect(validateJsonSchema(schema, {'a': 'ok', 'b': 1.5}), isNotEmpty);
    });
  });
}
