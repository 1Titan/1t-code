import 'package:flutter_test/flutter_test.dart';
import 'package:one_t_code/one_t_code.dart'
    hide TranscriptModel, ToolItem, toolSummary;
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/infrastructure/engine_gateway.dart';

OrchestratorAgent _agent({
  List<String> files = const [],
  String taskPrompt = 'do it',
}) => OrchestratorAgent(
  id: 'a1',
  name: 'core-engine',
  role: 'implementer',
  taskPrompt: taskPrompt,
  fullTaskPrompt: 'full $taskPrompt',
  files: files,
  index: 1,
);

AgentEvent _event(int seq, String type, Map<String, dynamic> data) =>
    AgentEvent(seq, type, data);

void main() {
  setUp(() {
    I18n.setOverride('zh');
  });

  tearDown(() {
    I18n.setOverride(null);
  });

  group('事件与状态映射', () {
    test('AgentEvent 转为 EngineEventView 保留字段', () {
      final at = DateTime.utc(2026, 1, 2, 3, 4, 5);
      final view = eventViewFromAgentEvent(
        AgentEvent(7, EventTypes.info, {'message': 'hi'}, at: at),
      );
      expect(view.seq, 7);
      expect(view.type, EventTypes.info);
      expect(view.data['message'], 'hi');
      expect(view.at, at);
    });

    test('SessionState 转为 EngineSessionSnapshot', () {
      const state = SessionState(
        sessionId: 's1',
        cwd: 'C:/work',
        model: '',
        providerName: '',
        mode: PermissionMode.plan,
        thinkingLevel: ThinkingLevel.high,
        todos: [
          TodoItem(content: 'a', status: 'in_progress', activeForm: 'doing a'),
        ],
        usage: TokenUsage(
          inputTokens: 10,
          outputTokens: 5,
          cacheReadTokens: 2,
          cacheWriteTokens: 1,
        ),
        cost: 0.25,
        compactionCount: 2,
        running: true,
      );
      final snapshot = snapshotFromState(
        state,
        fallbackModel: 'fallback-model',
        fallbackProvider: 'mock',
      );
      expect(snapshot.sessionId, 's1');
      expect(snapshot.model, 'fallback-model');
      expect(snapshot.provider, 'mock');
      expect(snapshot.mode, PermissionModeOption.plan);
      expect(snapshot.thinkingLevel, ThinkingOption.high);
      expect(snapshot.todos.single.activeForm, 'doing a');
      expect(snapshot.usage.total, 18);
      expect(snapshot.cost, 0.25);
      expect(snapshot.compactionCount, 2);
      expect(snapshot.running, isTrue);
    });

    test('权限模式与思考强度双向映射', () {
      for (final mode in PermissionModeOption.values) {
        expect(permissionModeOptionFrom(permissionModeFromOption(mode)), mode);
      }
      for (final option in ThinkingOption.values) {
        expect(thinkingOptionFrom(thinkingLevelFromOption(option)), option);
      }
      expect(thinkingLevelFromOption(ThinkingOption.max), ThinkingLevel.max);
    });

    test('SessionMeta 转为 SessionSummary', () {
      final created = DateTime.utc(2026, 1, 1);
      final updated = DateTime.utc(2026, 1, 2);
      final meta = SessionMeta(
        sessionId: 's1',
        cwd: '/w',
        model: 'm',
        provider: 'p',
        createdAt: created,
        updatedAt: updated,
        eventCount: 4,
        title: 'T',
      );
      final summary = sessionSummaryFromMeta(meta);
      expect(summary.sessionId, 's1');
      expect(summary.title, 'T');
      expect(summary.cwd, '/w');
      expect(summary.model, 'm');
      expect(summary.provider, 'p');
      expect(summary.createdAt, created);
      expect(summary.updatedAt, updated);
      expect(summary.eventCount, 4);
    });
  });

  group('子代理卡片映射', () {
    test('pending 映射为 queued 且活动为排队文案', () {
      final card = agentCardFrom(_agent(files: ['lib/a.dart']), nowMs: 1000);
      expect(card.agentId, 'a1');
      expect(card.index, 1);
      expect(card.name, 'core-engine');
      expect(card.role, 'implementer');
      expect(card.status, AgentStatus.queued);
      expect(card.activity.kicker, I18n.t('gui.orch.status.queued'));
      expect(card.files, ['lib/a.dart']);
      expect(card.durationMs, isNull);
      expect(card.errorMessage, isNull);
    });

    test('running 按末尾事件推导活动与耗时', () {
      final agent = _agent()
        ..status = OrchestratorAgentStatus.running
        ..startedAtMs = 1000;
      agent.events.add(_event(1, EventTypes.userMessage, {'text': 'task'}));
      expect(
        agentCardFrom(agent, nowMs: 1500).activity.kicker,
        I18n.t('gui.orch.activity.reading_task'),
      );
      agent.events.add(_event(2, EventTypes.thinkingDelta, {'text': '...'}));
      expect(
        agentCardFrom(agent, nowMs: 1500).activity.kicker,
        I18n.t('gui.orch.activity.thinking'),
      );
      agent.events.add(_event(3, EventTypes.assistantDelta, {'text': 'hi'}));
      expect(
        agentCardFrom(agent, nowMs: 1500).activity.kicker,
        I18n.t('gui.orch.activity.generating'),
      );
      agent.events.add(_event(4, EventTypes.assistantMessage, {'blocks': []}));
      expect(
        agentCardFrom(agent, nowMs: 1500).activity.kicker,
        I18n.t('gui.orch.activity.organizing'),
      );
      final card = agentCardFrom(agent, nowMs: 1500);
      expect(card.status, AgentStatus.working);
      expect(card.durationMs, 500);
    });

    test('tool_call 与 tool_result 产出摘要与状态', () {
      final agent = _agent()
        ..status = OrchestratorAgentStatus.running
        ..startedAtMs = 0;
      agent.events.add(
        _event(1, EventTypes.toolCall, {
          'id': 't1',
          'name': 'Read',
          'input': {'file_path': 'a.dart'},
        }),
      );
      final callCard = agentCardFrom(agent, nowMs: 10);
      expect(callCard.activity.activeTool, 'Read');
      expect(callCard.activity.detail, contains('Read('));
      agent.events.add(
        _event(2, EventTypes.toolResult, {
          'id': 't1',
          'name': 'Read',
          'content': 'ok',
          'isError': false,
        }),
      );
      expect(agentCardFrom(agent, nowMs: 10).activity.detail, 'Read');
      expect(
        agentCardFrom(agent, nowMs: 10).activity.kicker,
        I18n.t('gui.orch.activity.tool_done'),
      );
      agent.events.add(
        _event(3, EventTypes.toolResult, {
          'id': 't2',
          'name': 'Write',
          'content': 'bad',
          'isError': true,
        }),
      );
      expect(
        agentCardFrom(agent, nowMs: 10).activity.kicker,
        I18n.t('gui.orch.activity.tool_failed'),
      );
    });

    test('未决权限请求映射为 waitingPermission，决定后回到 working', () {
      final agent = _agent()
        ..status = OrchestratorAgentStatus.running
        ..startedAtMs = 0;
      agent.events.add(
        _event(1, EventTypes.permissionRequested, {
          'id': 'p1',
          'tool': 'Bash',
          'target': 'rm -rf build',
        }),
      );
      final waiting = agentCardFrom(agent, nowMs: 20);
      expect(waiting.status, AgentStatus.waitingPermission);
      expect(
        waiting.activity.kicker,
        I18n.t('gui.orch.status.waiting_permission'),
      );
      expect(waiting.activity.activeTool, 'Bash');
      expect(waiting.activity.detail, 'Bash → rm -rf build');
      agent.events.add(
        _event(2, EventTypes.permissionDecided, {'id': 'p1', 'allow': true}),
      );
      final resumed = agentCardFrom(agent, nowMs: 30);
      expect(resumed.status, AgentStatus.working);
      expect(resumed.durationMs, 30);
    });

    test('done/error/cancelled 使用 agent 字段', () {
      final done = _agent()
        ..status = OrchestratorAgentStatus.done
        ..durationMs = 3000;
      final doneCard = agentCardFrom(done, nowMs: 9999);
      expect(doneCard.status, AgentStatus.done);
      expect(doneCard.durationMs, 3000);
      expect(doneCard.activity.kicker, I18n.t('gui.orch.status.done'));

      final failed = _agent()
        ..status = OrchestratorAgentStatus.error
        ..error = '第一行错误\n第二行';
      final errorCard = agentCardFrom(failed, nowMs: 0);
      expect(errorCard.status, AgentStatus.error);
      expect(errorCard.errorMessage, '第一行错误');
      expect(errorCard.activity.detail, '第一行错误');

      final cancelled = _agent()..status = OrchestratorAgentStatus.cancelled;
      expect(agentCardFrom(cancelled, nowMs: 0).status, AgentStatus.cancelled);
    });

    test('任务提示词预览截断到 220 个字符', () {
      final longPrompt = 'a' * 300;
      final card = agentCardFrom(_agent(taskPrompt: longPrompt), nowMs: 0);
      expect(card.taskPromptPreview.runes.length, 220);
      final shortCard = agentCardFrom(_agent(taskPrompt: 'short'), nowMs: 0);
      expect(shortCard.taskPromptPreview, 'short');
    });
  });

  group('Dart 类型', () {
    test('GatewayException 保留 message 与 detail', () {
      const e = GatewayException(message: 'boom', detail: 'cause');
      expect(e.toString(), contains('boom'));
      expect(e.toString(), contains('cause'));
      expect(const GatewayException(message: 'x').detail, isNull);
    });
  });
}
