/// Orchestrator 多代理真实链路（OneTEngineGateway + OrchestratorManager +
/// 脚本化 MockProvider 返回 DispatchTasks）：启动 → view.active → 子代理卡片出现 → 退出清理。
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code/one_t_code.dart'
    hide
        AssistantItem,
        Theme,
        ToolItem,
        TranscriptModel,
        UserItem,
        toolSummary,
        tr;
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/l10n.dart';

import '_harness.dart';

const _wish = '做一个包含 alpha 与 beta 的小工具';

MockProvider _orchestratorMock() => MockProvider([
  MockTurn(
    toolCalls: [
      (
        id: 'dispatch-1',
        name: 'DispatchTasks',
        input: {
          'summary': '搭建两个模块',
          'context': 'alpha 与 beta 互不依赖',
          'tasks': [
            {
              'name': 'alpha',
              'role': 'implementer',
              'prompt': '实现 alpha 模块并汇报',
              'files': ['alpha.txt'],
            },
            {
              'name': 'beta',
              'role': 'tester',
              'prompt': '检查 beta 模块并汇报',
              'files': ['beta.txt'],
            },
          ],
        },
      ),
    ],
  ),
  const MockTurn(text: '子代理完成：alpha'),
  const MockTurn(text: '子代理完成：beta'),
  const MockTurn(text: '主代理汇总：两个子代理均已完成'),
]);

void main() {
  test('真实链路：/orchestrator 启动 → DispatchTasks 派发 → 子代理视图完成 → off 清理', () async {
    final env = FunctionalEnv.create();
    addTearDown(env.dispose);
    final mock = _orchestratorMock();
    final controller = await env.createController(mock);
    addTearDown(controller.dispose);
    final chat = controller.chat;

    final started = await chat.executeSlashCommand('/orchestrator $_wish');
    expect(started.ok, isTrue, reason: started.errorKey);
    final view = controller.orchestrator.view;
    expect(view.active, isTrue);
    expect(view.wish, _wish);
    expect(view.agents, isEmpty);

    // 提交愿望文本触发主代理请求 → DispatchTasks。
    await chat.submit(_wish);
    await waitForCondition(
      () => controller.orchestrator.view.agents.length == 2,
      reason: '两个子代理卡片出现',
    );
    final active = controller.orchestrator.view;
    expect(active.active, isTrue);
    expect(active.agents.map((card) => card.name).toList(), ['alpha', 'beta']);
    expect(active.agents[0].role, 'implementer');
    expect(active.agents[1].role, 'tester');
    expect(
      active.agents.every((card) => card.status == AgentStatus.done),
      isTrue,
    );
    expect(active.agents[0].files, ['alpha.txt']);
    expect(active.agents[1].files, ['beta.txt']);
    expect(active.batchSummary, isNotNull);

    // 主代理请求带 Orchestrator 系统提示词，第二轮收到子代理汇报。
    final mainRequests = mock.requests
        .where((req) => req.system.contains('Orchestrator 主代理'))
        .toList();
    expect(mainRequests.length, 2);
    expect(mainRequests.first.system, contains(_wish));
    expect(mainRequests.first.system, contains('DispatchTasks'));
    final toolResults = mainRequests.last.messages
        .expand((message) => message.blocks.whereType<ToolResultBlock>())
        .map((block) => block.content)
        .join('\n');
    expect(toolResults, contains('alpha'));
    expect(toolResults, contains('beta'));
    expect(toolResults, contains('子代理完成：alpha'));

    // 子代理使用独立系统提示词与任务提示词。
    final workerRequests = mock.requests
        .where((req) => req.system.contains('子代理「'))
        .toList();
    expect(workerRequests.length, 2);
    expect(
      workerRequests.map((req) => req.system).join('\n'),
      contains('子代理「alpha」'),
    );
    expect(
      workerRequests.map((req) => req.system).join('\n'),
      contains('子代理「beta」'),
    );

    // 退出多代理模式并清理视图。
    final exited = await chat.executeSlashCommand('/orchestrator off');
    expect(exited.ok, isTrue);
    await waitForCondition(
      () => !controller.orchestrator.view.active,
      reason: 'Orchestrator 视图退出',
    );
    expect(controller.orchestrator.view.agents, isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });

  testWidgets('真实 UI 链路：/orchestrator 启动后子代理卡片出现在面板，退出按钮清理', (tester) async {
    final env = FunctionalEnv.create();
    addTearDown(env.dispose);
    final mock = _orchestratorMock();
    final controller = await pumpRealApp(tester, env, mock);
    expect(find.byKey(const Key('orch-main-card')), findsNothing);

    await enterComposer(tester, '/orchestrator $_wish');
    await tester.tap(find.byKey(const Key('composer-send')));
    await pumpReal(
      tester,
      () => controller.orchestrator.view.active,
      reason: 'Orchestrator 启动',
      settle: false,
    );
    expect(find.byKey(const Key('orch-main-card')), findsOneWidget);

    await enterComposer(tester, _wish);
    await tester.tap(find.byKey(const Key('composer-send')));
    await pumpReal(
      tester,
      () =>
          controller.orchestrator.view.agents.length == 2 &&
          controller.orchestrator.view.agents.every(
            (card) => card.status == AgentStatus.done,
          ),
      reason: '子代理卡片出现并完成',
    );

    expect(find.byKey(const ValueKey('orch-agent-a1')), findsOneWidget);
    expect(find.byKey(const ValueKey('orch-agent-a2')), findsOneWidget);
    expect(find.text('#1 alpha'), findsOneWidget);
    expect(find.text('#2 beta'), findsOneWidget);
    expect(
      find.text(tr('gui.orch.badge.count', vars: const {'count': '2'})),
      findsWidgets,
    );
    expect(find.byKey(const Key('agent-chip-a1')), findsOneWidget);
    expect(find.byKey(const Key('agent-chip-a2')), findsOneWidget);

    await tester.tap(find.byKey(const Key('orch-exit-btn')));
    await pumpReal(
      tester,
      () => !controller.orchestrator.view.active,
      reason: '点击退出按钮清理 Orchestrator',
    );
    expect(find.byKey(const ValueKey('orch-agent-a1')), findsNothing);
    expect(find.byKey(const ValueKey('orch-agent-a2')), findsNothing);
    expect(find.byKey(const Key('orch-main-card')), findsNothing);
    expect(find.byKey(const Key('agent-chip-a1')), findsNothing);
    expect(controller.orchestrator.view.active, isFalse);

    await unmountRealApp(tester, controller);
  });
}
