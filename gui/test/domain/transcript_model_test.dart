import 'package:flutter_test/flutter_test.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';

int _seq = 0;

DateTime _t(int seconds) =>
    DateTime.utc(2026, 1, 1).add(Duration(seconds: seconds));

EngineEventView _ev(
  String type, [
  Map<String, dynamic> data = const {},
  int at = 0,
]) => EngineEventView(seq: ++_seq, type: type, data: data, at: _t(at));

String _describeItem(TranscriptItem item) => switch (item) {
  UserItem(:final text, :final images, :final at) =>
    'user:$text:${images.length}:${at.millisecondsSinceEpoch}',
  AssistantItem(:final text, :final isStreaming, :final thinking) =>
    'assistant:$text:$isStreaming:${thinking ?? ''}',
  ThinkingItem(:final text, :final isStreaming, :final duration) =>
    'thinking:$text:$isStreaming:${duration?.inMilliseconds}',
  ToolItem(
    :final id,
    :final name,
    :final status,
    :final summary,
    :final input,
    :final output,
  ) =>
    'tool:$id:$name:${status.name}:$summary:${input.length}:$output',
  InfoItem(:final text, :final tone) => 'info:${tone.name}:$text',
  ErrorItem(:final message, :final canRetry) => 'error:$message:$canRetry',
};

List<String> _describe(TranscriptModel model) => [
  for (final item in model.items) _describeItem(item),
];

void main() {
  group('session and state events', () {
    test('session_started binds session metadata without adding items', () {
      final model = TranscriptModel();
      model.apply(
        _ev(EngineEventTypes.sessionStarted, {
          'sessionId': 's1',
          'cwd': '/work',
          'model': 'claude',
          'provider': 'anthropic',
          'mode': 'acceptEdits',
        }),
      );
      expect(model.items, isEmpty);
      expect(model.sessionId, 's1');
      expect(model.cwd, '/work');
      expect(model.model, 'claude');
      expect(model.provider, 'anthropic');
      expect(model.mode, PermissionModeOption.acceptEdits);
      expect(model.revision, 1);
    });

    test('unknown events only bump revision', () {
      final model = TranscriptModel();
      model.apply(_ev('mystery_event', {'x': 1}));
      expect(model.items, isEmpty);
      expect(model.revision, 1);
    });

    test('user_message appends item with images and sets running', () {
      final model = TranscriptModel();
      model.apply(
        _ev(EngineEventTypes.userMessage, {
          'text': 'hello',
          'images': [
            {'media_type': 'image/png', 'data': 'abc'},
            {'data': 'xyz', 'name': 'shot.png'},
          ],
        }, 3),
      );
      final item = model.items.single as UserItem;
      expect(item.text, 'hello');
      expect(item.at, _t(3));
      expect(item.images, hasLength(2));
      expect(item.images.first.mediaType, 'image/png');
      expect(item.images.last.name, 'shot.png');
      expect(model.running, isTrue);
    });

    test('turn_started sets running', () {
      final model = TranscriptModel();
      model.apply(_ev(EngineEventTypes.turnStarted));
      expect(model.running, isTrue);
      expect(model.items, isEmpty);
    });

    test('info, checkpoint, fork and rewind handling', () {
      final model = TranscriptModel();
      model.apply(_ev(EngineEventTypes.info, {'message': 'note'}));
      model.apply(_ev(EngineEventTypes.checkpoint, {'path': 'a.txt'}));
      model.apply(_ev(EngineEventTypes.sessionForked, {'from': 's1'}));
      model.apply(_ev(EngineEventTypes.rewound, {'to': 1}));
      expect(_describe(model), ['info:neutral:note']);
      expect(model.revision, 4);
    });

    test('mode, model and thinking level changes update fields', () {
      final model = TranscriptModel();
      model.apply(_ev(EngineEventTypes.modeChanged, {'mode': 'plan'}));
      model.apply(_ev(EngineEventTypes.modelChanged, {'model': 'gpt-5'}));
      model.apply(
        _ev(EngineEventTypes.thinkingLevelChanged, {'level': 'high'}),
      );
      expect(model.mode, PermissionModeOption.plan);
      expect(model.model, 'gpt-5');
      expect(model.thinkingLevel, ThinkingOption.high);
      model.apply(_ev(EngineEventTypes.modeChanged, {'mode': 'bogus'}));
      expect(model.mode, PermissionModeOption.defaultMode);
    });

    test('todo_updated replaces the list and exposes an unmodifiable view', () {
      final model = TranscriptModel();
      model.apply(
        _ev(EngineEventTypes.todoUpdated, {
          'todos': [
            {'content': 'a', 'status': 'in_progress', 'activeForm': 'doing a'},
            {'content': 'b', 'status': 'pending'},
          ],
        }),
      );
      expect(model.todos.first.content, 'a');
      expect(model.todos.first.activeForm, 'doing a');
      expect(model.todos, hasLength(2));
      model.apply(
        _ev(EngineEventTypes.todoUpdated, {
          'todos': [
            {'content': 'b', 'status': 'completed'},
          ],
        }),
      );
      expect(model.todos.single.status, 'completed');
      expect(
        () => model.todos.add(const TodoView(content: 'x')),
        throwsUnsupportedError,
      );
      expect(
        () => model.items.add(InfoItem(text: 'x')),
        throwsUnsupportedError,
      );
    });

    test('context_compacted appends info and counts compactions', () {
      final model = TranscriptModel();
      model.apply(_ev(EngineEventTypes.contextCompacted, {'removed': 4}));
      model.apply(_ev(EngineEventTypes.contextCompacted));
      expect(_describe(model), [
        'info:neutral:上下文已压缩：移除 4 条历史消息，保留摘要',
        'info:neutral:上下文已压缩：移除 ? 条历史消息，保留摘要',
      ]);
      expect(model.compactionCount, 2);
    });

    test('background task events map to info tones', () {
      final model = TranscriptModel();
      model.apply(
        _ev(EngineEventTypes.taskStarted, {'id': 'b1', 'command': 'sleep 1'}),
      );
      model.apply(
        _ev(EngineEventTypes.taskCompleted, {'id': 'b1', 'exitCode': 0}),
      );
      model.apply(
        _ev(EngineEventTypes.taskCompleted, {
          'id': 'b2',
          'exitCode': 2,
          'killed': true,
        }),
      );
      expect(_describe(model), [
        'info:info:后台任务 b1 已启动：sleep 1',
        'info:success:后台任务 b1 已结束（退出码 0）',
        'info:warning:后台任务 b2 已结束（退出码 2，已终止）',
      ]);
    });
  });

  group('assistant streaming', () {
    test('thinking and text deltas merge into items and finalize thinking', () {
      final model = TranscriptModel();
      model.apply(_ev(EngineEventTypes.thinkingDelta, {'text': 'pon'}, 1));
      model.apply(_ev(EngineEventTypes.thinkingDelta, {'text': 'der'}, 2));
      expect(model.items.single, isA<ThinkingItem>());
      final thinking = model.items.single as ThinkingItem;
      expect(thinking.text, 'ponder');
      expect(thinking.isStreaming, isTrue);
      expect(thinking.duration, isNull);

      model.apply(_ev(EngineEventTypes.assistantDelta, {'text': 'Hel'}, 5));
      expect(thinking.isStreaming, isFalse);
      expect(thinking.duration, const Duration(seconds: 4));

      model.apply(_ev(EngineEventTypes.assistantDelta, {'text': 'lo'}, 6));
      final assistant = model.items.last as AssistantItem;
      expect(assistant.text, 'Hello');
      expect(assistant.isStreaming, isTrue);
      expect(assistant.thinking, 'ponder');
      expect(model.items, hasLength(2));
    });

    test(
      'assistant_message closes the open assistant without duplicating text',
      () {
        final model = TranscriptModel();
        model.apply(
          _ev(EngineEventTypes.assistantDelta, {'text': 'streamed'}, 1),
        );
        model.apply(
          _ev(EngineEventTypes.assistantMessage, {
            'blocks': [
              {'type': 'thinking', 'thinking': 'hmm'},
              {'type': 'text', 'text': 'final'},
            ],
          }, 2),
        );
        final assistant = model.items.singleWhere(
          (item) => item is AssistantItem,
        ) as AssistantItem;
        expect(assistant.text, 'streamed');
        expect(assistant.isStreaming, isFalse);
        expect(assistant.thinking, 'hmm');
        expect(model.items.first, isA<ThinkingItem>());
        final thinking = model.items.first as ThinkingItem;
        expect(thinking.text, 'hmm');
        expect(thinking.isStreaming, isFalse);
      },
    );

    test(
      'assistant_message fills empty streaming text and handles missing deltas',
      () {
        final model = TranscriptModel();
        model.apply(_ev(EngineEventTypes.assistantDelta, {'text': ''}, 1));
        model.apply(
          _ev(EngineEventTypes.assistantMessage, {
            'blocks': [
              {'type': 'text', 'text': 'filled'},
            ],
          }, 2),
        );
        expect((model.items.single as AssistantItem).text, 'filled');

        model.apply(_ev(EngineEventTypes.userMessage, {'text': 'next'}, 3));
        model.apply(
          _ev(EngineEventTypes.assistantMessage, {
            'blocks': [
              {'type': 'thinking', 'thinking': 'why'},
              {'type': 'text', 'text': 'answer'},
            ],
          }, 4),
        );
        expect(_describe(model).skip(2), [
          'thinking:why:false:null',
          'assistant:answer:false:why',
        ]);
      },
    );

    test('assistant_message with no deltas creates a finalized assistant', () {
      final model = TranscriptModel();
      model.apply(
        _ev(EngineEventTypes.assistantMessage, {
          'blocks': [
            {'type': 'text', 'text': 'plain'},
          ],
        }),
      );
      final assistant = model.items.single as AssistantItem;
      expect(assistant.text, 'plain');
      expect(assistant.isStreaming, isFalse);
      expect(assistant.thinking, isNull);
    });

    test('a second assistant message starts a new assistant item', () {
      final model = TranscriptModel();
      model.apply(_ev(EngineEventTypes.userMessage, {'text': 'q'}));
      model.apply(
        _ev(EngineEventTypes.assistantMessage, {
          'blocks': [
            {'type': 'text', 'text': 'one'},
          ],
        }),
      );
      model.apply(
        _ev(EngineEventTypes.assistantMessage, {
          'blocks': [
            {'type': 'text', 'text': 'two'},
          ],
        }),
      );
      expect(_describe(model), [
        'user:q:0:${_t(0).millisecondsSinceEpoch}',
        'assistant:one:false:',
        'assistant:two:false:',
      ]);
    });
  });

  group('tool lifecycle', () {
    test('tool_input_delta placeholder is backfilled by tool_call', () {
      final model = TranscriptModel();
      model.apply(
        _ev(EngineEventTypes.toolInputDelta, {
          'id': 't1',
          'name': 'Write',
          'index': 0,
          'delta': '{"file_path":"/tmp/a.dart","content":"he',
        }),
      );
      final placeholder = model.items.single as ToolItem;
      expect(placeholder.status, ToolStatus.pending);
      expect(placeholder.id, 't1');
      expect(placeholder.name, 'Write');
      expect(placeholder.summary, '/tmp/a.dart');
      expect(placeholder.rawInput, contains('content'));

      model.apply(
        _ev(EngineEventTypes.toolCall, {
          'id': 't1',
          'name': 'Write',
          'input': {'file_path': '/tmp/a.dart', 'content': 'hello'},
          'diff': {'new': 'hello', 'new_file': true},
        }),
      );
      expect(model.items, hasLength(1));
      final tool = model.items.single as ToolItem;
      expect(tool.status, ToolStatus.running);
      expect(tool.summary, '/tmp/a.dart');
      expect(tool.input['content'], 'hello');
      expect(tool.diff?.newText, 'hello');
      expect(tool.diff?.isNewFile, isTrue);
      expect(tool.hasDiff, isTrue);
    });

    test('tool_input_delta without id or name uses stream placeholder', () {
      final model = TranscriptModel();
      model.apply(
        _ev(EngineEventTypes.toolInputDelta, {
          'index': 2,
          'delta': '{"command":"ec',
        }),
      );
      model.apply(
        _ev(EngineEventTypes.toolInputDelta, {
          'index': 2,
          'name': 'Bash',
          'delta': 'ho hi"}',
        }),
      );
      model.apply(
        _ev(EngineEventTypes.toolInputDelta, {'index': 2, 'delta': ''}),
      );
      final tool = model.items.single as ToolItem;
      expect(tool.id, 'stream-2');
      expect(tool.name, 'Bash');
      expect(tool.status, ToolStatus.pending);
      expect(tool.rawInput, '{"command":"echo hi"}');
      expect(tool.summary, 'echo hi');
      expect(tool.streamIndex, 2);
    });

    test('tool_call without placeholder appends a running tool', () {
      final model = TranscriptModel();
      model.apply(
        _ev(EngineEventTypes.toolCall, {
          'id': 't2',
          'name': 'Edit',
          'input': {'file_path': '/a.dart'},
          'diff': {'old': 'a', 'new': 'b'},
        }),
      );
      final tool = model.items.single as ToolItem;
      expect(tool.id, 't2');
      expect(tool.status, ToolStatus.running);
      expect(tool.summary, '/a.dart');
      expect(tool.diff?.oldText, 'a');
      expect(tool.diff?.newText, 'b');
      expect(tool.diff?.isNewFile, isFalse);
    });

    test('placeholder named differently is not backfilled', () {
      final model = TranscriptModel();
      model.apply(
        _ev(EngineEventTypes.toolInputDelta, {
          'id': 'a',
          'name': 'Bash',
          'delta': '{',
        }),
      );
      model.apply(
        _ev(EngineEventTypes.toolCall, {
          'id': 'b',
          'name': 'Read',
          'input': {'file_path': '/x'},
        }),
      );
      expect(model.items, hasLength(2));
      expect((model.items.first as ToolItem).status, ToolStatus.pending);
      expect((model.items.last as ToolItem).status, ToolStatus.running);
    });

    test('tool_progress updates only the matching running tool', () {
      final model = TranscriptModel();
      model.apply(
        _ev(EngineEventTypes.toolCall, {
          'id': 'w1',
          'name': 'Write',
          'input': {'file_path': '/a'},
        }),
      );
      model.apply(
        _ev(EngineEventTypes.toolProgress, {
          'id': 'w1',
          'line': 3,
          'total': 10,
        }),
      );
      model.apply(
        _ev(EngineEventTypes.toolProgress, {
          'id': 'other',
          'line': 1,
          'total': 2,
        }),
      );
      final tool = model.items.single as ToolItem;
      expect(tool.progressLine, 3);
      expect(tool.progressTotal, 10);
    });

    test('tool_result finalizes success and error states', () {
      final model = TranscriptModel();
      model.apply(
        _ev(EngineEventTypes.toolCall, {
          'id': 'r1',
          'name': 'Read',
          'input': {'file_path': '/a'},
        }),
      );
      model.apply(
        _ev(EngineEventTypes.toolResult, {
          'id': 'r1',
          'content': 'ok',
          'isError': false,
          'durationMs': 12,
        }),
      );
      final tool = model.items.single as ToolItem;
      expect(tool.status, ToolStatus.success);
      expect(tool.output, 'ok');
      expect(tool.durationMs, 12);

      model.apply(
        _ev(EngineEventTypes.toolCall, {
          'id': 'r2',
          'name': 'Read',
          'input': {'file_path': '/b'},
        }),
      );
      model.apply(
        _ev(EngineEventTypes.toolResult, {
          'id': 'r2',
          'content': 'boom',
          'isError': true,
        }),
      );
      final failed = model.items.last as ToolItem;
      expect(failed.status, ToolStatus.error);
      expect(failed.output, 'boom');

      model.apply(
        _ev(EngineEventTypes.toolResult, {
          'id': 'r1',
          'content': 'late',
          'isError': true,
        }),
      );
      expect(tool.output, 'ok');
      expect(tool.status, ToolStatus.success);
    });
  });

  group('permissions', () {
    test('request and allow keep the tool running until tool_result', () {
      final model = TranscriptModel();
      model.apply(
        _ev(EngineEventTypes.toolCall, {
          'id': 'p1',
          'name': 'Bash',
          'input': {'command': 'ls'},
        }),
      );
      model.apply(
        _ev(EngineEventTypes.permissionRequested, {'id': 'p1', 'tool': 'Bash'}),
      );
      expect(model.pendingPermissionIds, {'p1'});
      expect((model.items.single as ToolItem).status, ToolStatus.running);
      model.apply(
        _ev(EngineEventTypes.permissionDecided, {
          'id': 'p1',
          'allow': true,
          'by': 'user',
        }),
      );
      expect(model.pendingPermissionIds, isEmpty);
      expect((model.items.single as ToolItem).status, ToolStatus.running);
      model.apply(
        _ev(EngineEventTypes.toolResult, {
          'id': 'p1',
          'content': 'done',
          'isError': false,
        }),
      );
      expect((model.items.single as ToolItem).status, ToolStatus.success);
    });

    test('deny is terminal and late tool_result only fills output', () {
      final model = TranscriptModel();
      model.apply(
        _ev(EngineEventTypes.toolCall, {
          'id': 'p2',
          'name': 'Bash',
          'input': {'command': 'rm'},
        }),
      );
      model.apply(
        _ev(EngineEventTypes.permissionRequested, {'id': 'p2', 'tool': 'Bash'}),
      );
      model.apply(
        _ev(EngineEventTypes.permissionDecided, {
          'id': 'p2',
          'allow': false,
          'by': 'user',
        }),
      );
      expect(model.pendingPermissionIds, isEmpty);
      final tool = model.items.single as ToolItem;
      expect(tool.status, ToolStatus.denied);

      model.apply(
        _ev(EngineEventTypes.toolResult, {
          'id': 'p2',
          'content': '用户拒绝了该操作',
          'isError': true,
          'durationMs': 99,
        }),
      );
      expect(tool.status, ToolStatus.denied);
      expect(tool.output, '用户拒绝了该操作');
      expect(tool.durationMs, 0);
    });

    test('pending placeholder can be marked denied', () {
      final model = TranscriptModel();
      model.apply(
        _ev(EngineEventTypes.toolInputDelta, {
          'id': 'p3',
          'name': 'Bash',
          'delta': '{',
        }),
      );
      model.apply(_ev(EngineEventTypes.permissionRequested, {'id': 'p3'}));
      model.apply(
        _ev(EngineEventTypes.permissionDecided, {'id': 'p3', 'allow': false}),
      );
      expect((model.items.single as ToolItem).status, ToolStatus.denied);
    });
  });

  group('error, cancel and completion', () {
    test('error finalizes streaming items and sets canRetry when a user item exists', () {
      final model = TranscriptModel();
      model.apply(_ev(EngineEventTypes.userMessage, {'text': 'hi'}, 0));
      model.apply(_ev(EngineEventTypes.thinkingDelta, {'text': 't'}, 1));
      model.apply(_ev(EngineEventTypes.assistantDelta, {'text': 'a'}, 2));
      model.apply(_ev(EngineEventTypes.thinkingDelta, {'text': 't2'}, 3));
      model.apply(_ev(EngineEventTypes.permissionRequested, {'id': 'p'}));
      model.apply(_ev(EngineEventTypes.error, {'message': 'boom'}, 4));
      expect(model.running, isFalse);
      expect(model.lastError, 'boom');
      expect(model.pendingPermissionIds, isEmpty);
      final error = model.items.last as ErrorItem;
      expect(error.message, 'boom');
      expect(error.canRetry, isTrue);
      for (final item in model.items) {
        if (item is AssistantItem) expect(item.isStreaming, isFalse);
        if (item is ThinkingItem) {
          expect(item.isStreaming, isFalse);
          expect(item.duration, const Duration(seconds: 1));
        }
      }
    });

    test('error without a user item is not retryable', () {
      final model = TranscriptModel();
      model.running = true;
      model.apply(_ev(EngineEventTypes.error, {'message': 'boot'}));
      expect((model.items.single as ErrorItem).canRetry, isFalse);
      expect(model.running, isFalse);
    });

    test('cancelled appends a warning info and finalizes streaming', () {
      final model = TranscriptModel();
      model.apply(_ev(EngineEventTypes.userMessage, {'text': 'go'}, 0));
      model.apply(_ev(EngineEventTypes.assistantDelta, {'text': 'partial'}, 1));
      model.apply(_ev(EngineEventTypes.thinkingDelta, {'text': 'more'}, 2));
      model.apply(_ev(EngineEventTypes.permissionRequested, {'id': 'p'}));
      model.apply(_ev(EngineEventTypes.cancelled, const {}, 4));
      expect(model.running, isFalse);
      expect(model.pendingPermissionIds, isEmpty);
      final assistant = model.items.whereType<AssistantItem>().single;
      expect(assistant.isStreaming, isFalse);
      final thinking = model.items.whereType<ThinkingItem>().single;
      expect(thinking.isStreaming, isFalse);
      expect(thinking.duration, const Duration(seconds: 2));
      final info = model.items.last as InfoItem;
      expect(info.text, '已取消当前任务');
      expect(info.tone, InfoTone.warning);
    });

    test(
      'turn_completed accumulates usage, updates cost and closes streams',
      () {
        final model = TranscriptModel();
        model.apply(_ev(EngineEventTypes.userMessage, {'text': 'q1'}));
        model.apply(_ev(EngineEventTypes.thinkingDelta, {'text': 'x'}, 1));
        model.apply(_ev(EngineEventTypes.assistantDelta, {'text': 'a1'}, 3));
        model.apply(_ev(EngineEventTypes.assistantDelta, {'text': 'a2'}, 4));
        model.apply(_ev(EngineEventTypes.permissionRequested, {'id': 'p'}));
        model.apply(
          _ev(EngineEventTypes.turnCompleted, {
            'usage': {
              'input_tokens': 10,
              'output_tokens': 5,
              'cache_read_tokens': 2,
              'cache_write_tokens': 1,
            },
            'cost': 0.0123,
          }, 6),
        );
        expect(model.running, isFalse);
        expect(model.pendingPermissionIds, isEmpty);
        final assistant = model.items.whereType<AssistantItem>().single;
        expect(assistant.isStreaming, isFalse);
        expect(assistant.text, 'a1a2');
        final thinking = model.items.whereType<ThinkingItem>().single;
        expect(thinking.duration, const Duration(seconds: 2));
        expect(model.usage.inputTokens, 10);
        expect(model.usage.outputTokens, 5);
        expect(model.usage.cacheReadTokens, 2);
        expect(model.usage.cacheWriteTokens, 1);
        expect(model.usage.total, 18);
        expect(model.cost, 0.0123);

        model.apply(
          _ev(EngineEventTypes.turnCompleted, {
            'usage': {'input_tokens': 1, 'output_tokens': 1},
            'cost': 0.02,
          }, 7),
        );
        expect(model.usage.total, 20);
        expect(model.cost, 0.02);
      },
    );
  });

  group('replay and clear', () {
    List<EngineEventView> scenario() => [
      _ev(EngineEventTypes.sessionStarted, {
        'sessionId': 's1',
        'cwd': '/w',
        'model': 'm1',
        'provider': 'anthropic',
        'mode': 'auto',
      }),
      _ev(EngineEventTypes.userMessage, {
        'text': 'fix it',
        'images': [
          {'media_type': 'image/png', 'data': 'abc'},
        ],
      }, 1),
      _ev(EngineEventTypes.turnStarted, const {}, 1),
      _ev(EngineEventTypes.thinkingDelta, {'text': 'plan'}, 2),
      _ev(EngineEventTypes.assistantDelta, {'text': 'doing'}, 3),
      _ev(EngineEventTypes.assistantMessage, {
        'blocks': [
          {'type': 'thinking', 'thinking': 'plan'},
          {'type': 'text', 'text': 'doing'},
        ],
      }, 4),
      _ev(EngineEventTypes.toolInputDelta, {
        'id': 't1',
        'name': 'Bash',
        'index': 0,
        'delta': '{"command":"ls"}',
      }),
      _ev(EngineEventTypes.toolCall, {
        'id': 't1',
        'name': 'Bash',
        'input': {'command': 'ls'},
      }),
      _ev(EngineEventTypes.permissionRequested, {'id': 't1'}),
      _ev(EngineEventTypes.permissionDecided, {'id': 't1', 'allow': true}),
      _ev(EngineEventTypes.toolProgress, {'id': 't1', 'line': 1, 'total': 2}),
      _ev(EngineEventTypes.toolResult, {
        'id': 't1',
        'content': 'a.txt',
        'isError': false,
        'durationMs': 8,
      }),
      _ev(EngineEventTypes.contextCompacted, {'removed': 2}),
      _ev(EngineEventTypes.modeChanged, {'mode': 'plan'}),
      _ev(EngineEventTypes.modelChanged, {'model': 'm2'}),
      _ev(EngineEventTypes.thinkingLevelChanged, {'level': 'max'}),
      _ev(EngineEventTypes.todoUpdated, {
        'todos': [
          {'content': 'done', 'status': 'completed'},
        ],
      }),
      _ev(EngineEventTypes.info, {'message': 'hi'}),
      _ev(EngineEventTypes.taskStarted, {'id': 'b1', 'command': 'sleep'}),
      _ev(EngineEventTypes.taskCompleted, {'id': 'b1', 'exitCode': 0}),
      _ev(EngineEventTypes.turnCompleted, {
        'usage': {'input_tokens': 3, 'output_tokens': 4},
        'cost': 0.5,
      }),
      _ev(EngineEventTypes.checkpoint, {'path': 'a'}),
      _ev(EngineEventTypes.sessionForked, {}),
      _ev(EngineEventTypes.rewound, {}),
    ];

    test('replay rebuilds identical state and is idempotent', () {
      final events = scenario();
      final model = TranscriptModel()..replay(events);
      final firstItems = _describe(model);
      final firstState = [
        model.running,
        model.usage.total,
        model.cost,
        model.mode.name,
        model.thinkingLevel.name,
        model.model,
        model.sessionId,
        model.cwd,
        model.provider,
        model.compactionCount,
        model.lastError,
        model.todos.length,
        model.pendingPermissionIds.length,
      ];
      final firstRevision = model.revision;
      expect(firstItems, isNotEmpty);

      model.replay(events);
      expect(_describe(model), firstItems);
      expect([
        model.running,
        model.usage.total,
        model.cost,
        model.mode.name,
        model.thinkingLevel.name,
        model.model,
        model.sessionId,
        model.cwd,
        model.provider,
        model.compactionCount,
        model.lastError,
        model.todos.length,
        model.pendingPermissionIds.length,
      ], firstState);
      expect(model.revision, greaterThan(firstRevision));
      final tool = model.items.whereType<ToolItem>().single;
      expect(tool.status, ToolStatus.success);
      expect(tool.progressLine, 1);
      expect(model.mode, PermissionModeOption.plan);
      expect(model.thinkingLevel, ThinkingOption.max);
    });

    test('clear resets items and all state', () {
      final model = TranscriptModel()..replay(scenario());
      model.apply(_ev(EngineEventTypes.error, {'message': 'bad'}));
      final before = model.revision;
      model.clear();
      expect(model.items, isEmpty);
      expect(model.todos, isEmpty);
      expect(model.pendingPermissionIds, isEmpty);
      expect(model.running, isFalse);
      expect(model.usage, const TokenUsageView());
      expect(model.cost, 0);
      expect(model.mode, PermissionModeOption.defaultMode);
      expect(model.thinkingLevel, ThinkingOption.medium);
      expect(model.model, isNull);
      expect(model.sessionId, isNull);
      expect(model.cwd, isNull);
      expect(model.provider, isNull);
      expect(model.compactionCount, 0);
      expect(model.lastError, isNull);
      expect(model.revision, before + 1);
    });

    test('items keys are unique and stable across mutations', () {
      final model = TranscriptModel();
      model.apply(_ev(EngineEventTypes.userMessage, {'text': 'a'}));
      model.apply(_ev(EngineEventTypes.userMessage, {'text': 'a'}));
      final keys = model.items.map((item) => item.key).toSet();
      expect(keys, hasLength(2));
      final first = model.items.first;
      model.apply(_ev(EngineEventTypes.info, {'message': 'x'}));
      expect(model.items.first.key, first.key);
    });
  });

  group('enum helpers', () {
    test('PermissionModeOption cycles and parses', () {
      expect(PermissionModeOption.values.map((m) => m.next).toList(), [
        PermissionModeOption.acceptEdits,
        PermissionModeOption.auto,
        PermissionModeOption.plan,
        PermissionModeOption.bypassPermissions,
        PermissionModeOption.defaultMode,
      ]);
      expect(
        PermissionModeOption.parse('bypassPermissions'),
        PermissionModeOption.bypassPermissions,
      );
      expect(
        PermissionModeOption.parse('defaultMode'),
        PermissionModeOption.defaultMode,
      );
      expect(
        PermissionModeOption.parse(null),
        PermissionModeOption.defaultMode,
      );
    });

    test('ThinkingOption parses names and efforts', () {
      expect(ThinkingOption.values.map((t) => t.label).toList(), [
        'off',
        'low',
        'medium',
        'high',
        'max',
      ]);
      expect(ThinkingOption.parse('off').budgetTokens, 0);
      expect(ThinkingOption.parse('MAX').effort, 'xhigh');
      expect(ThinkingOption.parse('low').budgetTokens, 1024);
      expect(ThinkingOption.parse('unknown'), ThinkingOption.medium);
    });
  });
}
