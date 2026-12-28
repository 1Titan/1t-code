import 'package:flutter_test/flutter_test.dart';
import 'package:one_t_code_gui/src/domain/engine_contract.dart';
import 'package:one_t_code_gui/src/domain/orchestrator_view.dart';

AgentCardView card(String id, {int index = 1, bool selected = false}) =>
    AgentCardView(
      agentId: id,
      index: index,
      name: 'worker-$id',
      role: 'implementer',
      status: AgentStatus.working,
      activity: const AgentActivity(
        kicker: 'gui.orch.activity.thinking',
        detail: '思考中',
      ),
      durationMs: 1200,
      startedAtMs: 1000,
      files: const ['lib/a.dart'],
      taskPromptPreview: 'do something',
      isSelected: selected,
    );

void main() {
  group('AgentStatus', () {
    test('覆盖六种状态', () {
      expect(AgentStatus.values, [
        AgentStatus.queued,
        AgentStatus.working,
        AgentStatus.waitingPermission,
        AgentStatus.done,
        AgentStatus.error,
        AgentStatus.cancelled,
      ]);
    });
  });

  group('AgentCardView', () {
    test('字段保留默认值', () {
      final view = card('a1');
      expect(view.isSelected, isFalse);
      expect(view.errorMessage, isNull);
      expect(view.files, ['lib/a.dart']);
      expect(view.activity.activeTool, isNull);
    });

    test('copyWith 仅替换指定字段', () {
      final view = card('a2', index: 2).copyWith(
        status: AgentStatus.done,
        durationMs: 3400,
        isSelected: true,
        activity: const AgentActivity(
          kicker: 'k',
          detail: 'd',
          activeTool: 'Read',
        ),
      );
      expect(view.agentId, 'a2');
      expect(view.index, 2);
      expect(view.status, AgentStatus.done);
      expect(view.durationMs, 3400);
      expect(view.isSelected, isTrue);
      expect(view.activity.activeTool, 'Read');
      expect(view.startedAtMs, 1000);
      expect(view.files, ['lib/a.dart']);
    });
  });

  group('OrchestratorView', () {
    test('默认值：未激活、无子代理、主会话选中', () {
      const view = OrchestratorView();
      expect(view.active, isFalse);
      expect(view.wish, '');
      expect(view.permissionMode, PermissionModeOption.defaultMode);
      expect(view.agents, isEmpty);
      expect(view.selectedAgentId, isNull);
      expect(view.selected, isNull);
      expect(view.batchSummary, isNull);
    });

    test('selectedAgentId 为 null 时 selected 返回 null（主会话卡片）', () {
      final view = OrchestratorView(
        active: true,
        wish: 'refactor',
        agents: [card('a1', selected: false), card('a2', index: 2)],
      );
      expect(view.selected, isNull);
    });

    test('selected 返回匹配的卡片', () {
      final view = OrchestratorView(
        active: true,
        permissionMode: PermissionModeOption.auto,
        agents: [card('a1'), card('a2', index: 2, selected: true)],
        selectedAgentId: 'a2',
        batchSummary: '1 完成 · 0 出错 · 0 取消',
      );
      expect(view.selected?.agentId, 'a2');
      expect(view.selected?.index, 2);
      expect(view.selected?.isSelected, isTrue);
      expect(view.permissionMode, PermissionModeOption.auto);
      expect(view.batchSummary, '1 完成 · 0 出错 · 0 取消');
    });

    test('selectedAgentId 未命中时 selected 返回 null', () {
      final view = OrchestratorView(
        agents: [card('a1')],
        selectedAgentId: 'a9',
      );
      expect(view.selected, isNull);
    });
  });
}
