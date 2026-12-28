import 'package:flutter_test/flutter_test.dart';
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/infrastructure/engine_gateway.dart';

import '../support/support.dart';

Future<void> waitMs(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  group('OrchestratorController 视图映射与附着', () {
    test('start 调用 starter、附着绑定并映射快照与实时耗时', () async {
      var now = 5000;
      final binding = FakeOrchestratorBinding(
        snapshot: EventFixtures.orchestratorView(
          wish: '实现登录',
          permissionMode: PermissionModeOption.auto,
          agents: [
            EventFixtures.agentCard(
              agentId: 'a1',
              index: 1,
              name: 'core',
              status: AgentStatus.working,
              startedAtMs: 4000,
              files: const ['lib/a.dart'],
            ),
            EventFixtures.agentCard(
              agentId: 'a2',
              index: 2,
              name: 'docs',
              status: AgentStatus.queued,
            ),
            EventFixtures.agentCard(
              agentId: 'a3',
              index: 3,
              name: 'tests',
              status: AgentStatus.done,
              durationMs: 800,
            ),
          ],
        ),
      );
      final wishes = <String>[];
      final controller = OrchestratorController(
        starter: (wish) async {
          wishes.add(wish);
          return binding;
        },
        tuning: OrchestratorTuning(nowMs: () => now),
      );

      await controller.start('实现登录');

      expect(wishes, ['实现登录']);
      expect(controller.error, isNull);
      expect(controller.view.active, isTrue);
      expect(controller.view.wish, '实现登录');
      expect(controller.view.permissionMode, PermissionModeOption.auto);
      expect(controller.view.agents.map((card) => card.agentId), [
        'a1',
        'a2',
        'a3',
      ]);
      expect(controller.view.agents[0].status, AgentStatus.working);
      expect(controller.view.agents[0].durationMs, 1000);
      expect(controller.view.agents[0].files, ['lib/a.dart']);
      expect(controller.view.agents[1].status, AgentStatus.queued);
      expect(controller.view.agents[2].durationMs, 800);
      expect(controller.selectedAgentId, isNull);
      expect(binding.hasUpdateListeners, isTrue);

      now = 5250;
      expect(controller.view.agents[0].durationMs, 1000);
      await waitMs(320);
      expect(controller.view.agents[0].durationMs, 1250);
    });

    test('构造时传入 binding 可直接映射视图', () {
      final binding = FakeOrchestratorBinding(
        snapshot: EventFixtures.orchestratorView(
          agents: [
            EventFixtures.agentCard(
              agentId: 'a1',
              status: AgentStatus.waitingPermission,
              durationMs: 300,
            ),
          ],
        ),
      );

      final controller = OrchestratorController(binding: binding);

      expect(controller.view.active, isTrue);
      expect(
        controller.view.agents.single.status,
        AgentStatus.waitingPermission,
      );
      expect(controller.view.agents.single.durationMs, 300);
      controller.dispose();
    });

    test('start 失败写入 GatewayException.message', () async {
      final controller = OrchestratorController(
        starter: (_) async => throw const GatewayException(message: '主引擎不可用'),
      );

      await controller.start('愿望');

      expect(controller.error, '主引擎不可用');
      expect(controller.view.active, isFalse);
    });

    test('starter 返回 null 时写入错误且保持未激活', () async {
      final controller = OrchestratorController(starter: (_) async => null);

      await controller.start('愿望');

      expect(controller.error, 'gui.shared.error.unknown');
      expect(controller.view.active, isFalse);
    });

    test('setWish 委托绑定并刷新本地愿望', () async {
      final binding = FakeOrchestratorBinding();
      final controller = OrchestratorController(binding: binding);

      controller.setWish('新的愿望');

      expect(binding.wishes, ['新的愿望']);
      expect(controller.view.wish, '新的愿望');
    });
  });

  group('OrchestratorController 选中与循环', () {
    OrchestratorController create({int Function()? nowMs}) =>
        OrchestratorController(
          binding: FakeOrchestratorBinding(
            snapshot: EventFixtures.orchestratorView(
              agents: [
                EventFixtures.agentCard(
                  agentId: 'a1',
                  status: AgentStatus.done,
                  durationMs: 100,
                ),
                EventFixtures.agentCard(
                  agentId: 'a2',
                  status: AgentStatus.error,
                  durationMs: 200,
                  errorMessage: '失败',
                ),
              ],
            ),
          ),
          tuning: OrchestratorTuning(nowMs: nowMs),
        );

    test('selectAgent 标记 isSelected，null 选回主会话，未知 id 忽略', () {
      final controller = create();

      controller.selectAgent('a1');
      expect(controller.selectedAgentId, 'a1');
      expect(controller.view.selectedAgentId, 'a1');
      expect(controller.view.selected!.agentId, 'a1');
      expect(controller.view.agents[0].isSelected, isTrue);
      expect(controller.view.agents[1].isSelected, isFalse);

      controller.selectAgent('missing');
      expect(controller.selectedAgentId, 'a1');

      controller.selectAgent(null);
      expect(controller.selectedAgentId, isNull);
      expect(controller.view.selected, isNull);
      expect(controller.view.agents.every((card) => !card.isSelected), isTrue);
    });

    test('cycleSelection 按主会话 → a1 → a2 → 主会话循环', () {
      final controller = create();

      controller.cycleSelection();
      expect(controller.selectedAgentId, 'a1');
      controller.cycleSelection();
      expect(controller.selectedAgentId, 'a2');
      controller.cycleSelection();
      expect(controller.selectedAgentId, isNull);
    });

    test('无子代理时 cycleSelection 保持主会话', () {
      final controller = OrchestratorController(
        binding: FakeOrchestratorBinding(
          snapshot: EventFixtures.orchestratorView(),
        ),
      );

      controller.cycleSelection();

      expect(controller.selectedAgentId, isNull);
    });

    test('选中子代理后该子代理被移除时自动回到主会话', () async {
      final binding = FakeOrchestratorBinding(
        snapshot: EventFixtures.orchestratorView(
          agents: [
            EventFixtures.agentCard(agentId: 'a1', status: AgentStatus.done),
          ],
        ),
      );
      final controller = OrchestratorController(binding: binding);
      controller.selectAgent('a1');

      binding.push(EventFixtures.orchestratorView(agents: const []));

      expect(controller.selectedAgentId, isNull);
      expect(controller.view.selected, isNull);
    });
  });

  group('OrchestratorController 更新节流与计时', () {
    test('状态迁移立即刷新，仅活动变化的更新按节流合并', () async {
      final binding = FakeOrchestratorBinding(
        snapshot: EventFixtures.orchestratorView(
          agents: [
            EventFixtures.agentCard(
              agentId: 'a1',
              status: AgentStatus.working,
              startedAtMs: 1000,
            ),
          ],
        ),
      );
      final controller = OrchestratorController(
        binding: binding,
        tuning: OrchestratorTuning(
          nowMs: () => 2000,
          tickInterval: const Duration(hours: 1),
          throttle: const Duration(milliseconds: 40),
        ),
      );
      await waitMs(5);
      var notifications = 0;
      controller.addListener(() => notifications++);

      binding.push(
        EventFixtures.orchestratorView(
          agents: [
            EventFixtures.agentCard(
              agentId: 'a1',
              status: AgentStatus.working,
              startedAtMs: 1000,
              activity: '思考中…',
            ),
          ],
        ),
      );
      expect(notifications, 0);

      binding.push(
        EventFixtures.orchestratorView(
          agents: [
            EventFixtures.agentCard(
              agentId: 'a1',
              status: AgentStatus.done,
              durationMs: 1000,
            ),
          ],
        ),
      );
      expect(notifications, 1);
      expect(controller.view.agents.single.status, AgentStatus.done);

      await waitMs(80);
      expect(notifications, 1);
    });

    test('连续活动更新在节流窗口内只刷新一次', () async {
      final binding = FakeOrchestratorBinding(
        snapshot: EventFixtures.orchestratorView(
          agents: [
            EventFixtures.agentCard(
              agentId: 'a1',
              status: AgentStatus.done,
              durationMs: 100,
            ),
          ],
        ),
      );
      final controller = OrchestratorController(
        binding: binding,
        tuning: const OrchestratorTuning(
          throttle: Duration(milliseconds: 40),
          tickInterval: Duration(hours: 1),
        ),
      );
      var notifications = 0;
      controller.addListener(() => notifications++);

      for (var i = 0; i < 4; i++) {
        binding.push(
          EventFixtures.orchestratorView(
            agents: [
              EventFixtures.agentCard(
                agentId: 'a1',
                status: AgentStatus.done,
                durationMs: 100,
                activity: '活动 $i',
              ),
            ],
          ),
        );
      }
      expect(notifications, 0);
      await waitMs(80);

      expect(notifications, 1);
      expect(controller.view.agents.single.activity.kicker, '活动 3');
    });

    test('存在 working 卡片时按注入时钟周期刷新耗时，结束后停止计时', () async {
      var now = 1000;
      final binding = FakeOrchestratorBinding(
        snapshot: EventFixtures.orchestratorView(
          agents: [
            EventFixtures.agentCard(
              agentId: 'a1',
              status: AgentStatus.working,
              startedAtMs: 1000,
            ),
          ],
        ),
      );
      final controller = OrchestratorController(
        binding: binding,
        tuning: OrchestratorTuning(
          nowMs: () => now,
          tickInterval: const Duration(milliseconds: 20),
        ),
      );
      var notifications = 0;
      controller.addListener(() => notifications++);
      expect(controller.view.agents.single.durationMs, 0);

      now = 1450;
      await waitMs(45);
      expect(controller.view.agents.single.durationMs, 450);
      expect(notifications, greaterThanOrEqualTo(1));

      binding.push(
        EventFixtures.orchestratorView(
          agents: [
            EventFixtures.agentCard(
              agentId: 'a1',
              status: AgentStatus.done,
              durationMs: 900,
            ),
          ],
        ),
      );
      expect(controller.view.agents.single.durationMs, 900);
      final afterDone = notifications;
      now = 2500;
      await waitMs(60);
      expect(notifications, afterDone);
    });

    test('nowMs 未注入时使用系统时钟并产生正耗时', () async {
      final before = DateTime.now().millisecondsSinceEpoch;
      final binding = FakeOrchestratorBinding(
        snapshot: EventFixtures.orchestratorView(
          agents: [
            EventFixtures.agentCard(
              agentId: 'a1',
              status: AgentStatus.working,
              startedAtMs: before - 50,
            ),
          ],
        ),
      );
      final controller = OrchestratorController(binding: binding);

      expect(
        controller.view.agents.single.durationMs,
        greaterThanOrEqualTo(50),
      );
      await controller.dispose();
    });
  });

  group('OrchestratorController 退出与释放', () {
    test('detach 取消订阅、清空视图与计时并回到未激活', () async {
      final binding = FakeOrchestratorBinding(
        snapshot: EventFixtures.orchestratorView(
          agents: [
            EventFixtures.agentCard(
              agentId: 'a1',
              status: AgentStatus.working,
              startedAtMs: 0,
            ),
          ],
        ),
      );
      final controller = OrchestratorController(
        binding: binding,
        tuning: const OrchestratorTuning(
          tickInterval: Duration(milliseconds: 20),
          nowMs: _zeroNow,
        ),
      );
      controller.selectAgent('a1');

      controller.detach();

      expect(controller.view.active, isFalse);
      expect(controller.view.agents, isEmpty);
      expect(controller.selectedAgentId, isNull);
      expect(binding.hasUpdateListeners, isFalse);
      expect(binding.exitCount, 0);
      expect(binding.disposeCount, 0);
      binding.emitUpdate();
      await waitMs(40);
      expect(controller.view.agents, isEmpty);
    });

    test('exit 调用绑定退出并清空卡片、选中与计时', () async {
      final binding = FakeOrchestratorBinding(
        snapshot: EventFixtures.orchestratorView(
          agents: [
            EventFixtures.agentCard(
              agentId: 'a1',
              status: AgentStatus.working,
              startedAtMs: 0,
            ),
          ],
        ),
      );
      final controller = OrchestratorController(
        binding: binding,
        tuning: const OrchestratorTuning(
          tickInterval: Duration(milliseconds: 20),
          nowMs: _zeroNow,
        ),
      );
      controller.selectAgent('a1');
      var notifications = 0;
      controller.addListener(() => notifications++);

      await controller.exit();

      expect(binding.exitCount, 1);
      expect(controller.error, isNull);
      expect(controller.view.active, isFalse);
      expect(controller.view.agents, isEmpty);
      expect(controller.selectedAgentId, isNull);
      expect(binding.hasUpdateListeners, isFalse);
      final afterExit = notifications;
      await waitMs(40);
      expect(notifications, afterExit);
    });

    test('exit 失败写入 error 但仍清理视图', () async {
      final binding = FakeOrchestratorBinding()
        ..exitError = const GatewayException(message: '退出失败');
      final controller = OrchestratorController(binding: binding);

      await controller.exit();

      expect(binding.exitCount, 1);
      expect(controller.error, '退出失败');
      expect(controller.view.active, isFalse);
    });

    test('无绑定调用 exit 直接重置', () async {
      final controller = OrchestratorController();

      await controller.exit();

      expect(controller.view.active, isFalse);
    });

    test('dispose 释放附着绑定并停止计时，可安全重复调用', () async {
      final binding = FakeOrchestratorBinding(
        snapshot: EventFixtures.orchestratorView(
          agents: [
            EventFixtures.agentCard(
              agentId: 'a1',
              status: AgentStatus.working,
              startedAtMs: 0,
            ),
          ],
        ),
      );
      final controller = OrchestratorController(
        binding: binding,
        tuning: const OrchestratorTuning(
          tickInterval: Duration(milliseconds: 20),
          nowMs: _zeroNow,
        ),
      );

      await controller.dispose();
      await controller.dispose();

      expect(binding.disposeCount, 1);
      expect(binding.hasUpdateListeners, isFalse);
      expect(controller.view.agents, isNotEmpty);
    });
  });
}

int _zeroNow() => 0;
