import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/infrastructure/engine_gateway.dart';

import '../support/support.dart';

SessionController createSessions(
  FakeEngineGateway gateway, {
  FakeSessionHost? host,
  Duration debounce = const Duration(milliseconds: 20),
}) => SessionController(
  gateway: gateway,
  cwd: '/work',
  host: host ?? FakeSessionHost(),
  debounce: debounce,
);

Future<void> waitMs(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  group('SessionController 列表与搜索', () {
    test('refresh 加载会话列表并维护 loading 状态', () async {
      final gateway = FakeEngineGateway();
      gateway.sessions = [
        EventFixtures.sessionSummary(sessionId: 's1', title: '重构'),
        EventFixtures.sessionSummary(sessionId: 's2', title: '修复'),
      ];
      final controller = createSessions(gateway);
      final loadingStates = <bool>[];
      controller.addListener(() => loadingStates.add(controller.isLoading));

      await controller.refresh();

      expect(controller.items.map((item) => item.sessionId), ['s1', 's2']);
      expect(controller.isLoading, isFalse);
      expect(controller.error, isNull);
      expect(gateway.calls.single, 'listSessions:');
      expect(loadingStates.first, isTrue);
      expect(loadingStates.last, isFalse);
    });

    test('refresh 传入查询词并过滤返回结果', () async {
      final gateway = FakeEngineGateway();
      gateway.sessions = [
        EventFixtures.sessionSummary(sessionId: 's1', title: '重构模块'),
        EventFixtures.sessionSummary(sessionId: 's2', title: '修复测试'),
      ];
      final controller = createSessions(gateway);

      await controller.refresh(query: '重构');

      expect(controller.query, '重构');
      expect(controller.items.single.sessionId, 's1');
      expect(gateway.calls.single, 'listSessions:重构');
    });

    test('refresh 失败写入 error 并保留已有列表', () async {
      final gateway = FakeEngineGateway();
      gateway.sessions = [EventFixtures.sessionSummary(sessionId: 's1')];
      final controller = createSessions(gateway);
      await controller.refresh();
      gateway.fail('listSessions', const GatewayException(message: '会话目录不可读'));

      await controller.refresh();

      expect(controller.error, '会话目录不可读');
      expect(controller.isLoading, isFalse);
      expect(controller.items.single.sessionId, 's1');
    });

    test('setQuery 防抖 200ms 合并多次输入只刷新一次', () async {
      final gateway = FakeEngineGateway();
      final controller = createSessions(
        gateway,
        debounce: const Duration(milliseconds: 30),
      );
      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.setQuery('a');
      controller.setQuery('ab');
      controller.setQuery('abc');
      expect(notifications, 3);
      expect(gateway.calls, isEmpty);

      await waitMs(60);

      expect(gateway.calls, ['listSessions:abc']);
      expect(controller.query, 'abc');
      expect(controller.isLoading, isFalse);
    });

    test('清空搜索词后以 null 查询刷新全量列表', () async {
      final gateway = FakeEngineGateway();
      final controller = createSessions(
        gateway,
        debounce: const Duration(milliseconds: 20),
      );

      controller.setQuery('  ');
      await waitMs(50);

      expect(gateway.calls.single, 'listSessions:');
    });

    test('过期响应不会覆盖更新的查询结果', () async {
      final gateway = FakeEngineGateway();
      final controller = createSessions(gateway);
      final first = controller.refresh(query: 'old');
      final second = controller.refresh(query: 'new');
      await Future.wait([first, second]);

      expect(controller.query, 'new');
      expect(controller.isLoading, isFalse);
    });

    test('dispose 取消防抖定时器不再发起请求', () async {
      final gateway = FakeEngineGateway();
      final controller = createSessions(
        gateway,
        debounce: const Duration(milliseconds: 20),
      );

      controller.setQuery('late');
      controller.dispose();
      await waitMs(50);

      expect(gateway.calls, isEmpty);
    });
  });

  group('SessionController 切换会话', () {
    test('open 期间 isSwitching/switchingTo 为真，完成后记录活动会话', () async {
      final host = FakeSessionHost();
      final gate = Completer<void>();
      host.openGate = gate;
      final controller = createSessions(FakeEngineGateway(), host: host);
      final summary = EventFixtures.sessionSummary(sessionId: 's2');

      final future = controller.open(summary);
      expect(controller.isSwitching, isTrue);
      expect(controller.switchingTo, 's2');
      expect(controller.error, isNull);

      gate.complete();
      await future;

      expect(controller.isSwitching, isFalse);
      expect(controller.switchingTo, isNull);
      expect(controller.activeSessionId, 's2');
      expect(host.openedSessions, ['s2']);
    });

    test('open 失败写入 error 并保持原活动会话', () async {
      final host = FakeSessionHost()
        ..openError = const GatewayException(message: '无法打开会话');
      final controller = createSessions(FakeEngineGateway(), host: host);
      controller.setActiveSession('s1');

      await controller.openById('s2');

      expect(controller.error, '无法打开会话');
      expect(controller.isSwitching, isFalse);
      expect(controller.activeSessionId, 's1');
      expect(host.openedSessions, ['s2']);
    });

    test('切换中再次调用 open 被忽略', () async {
      final host = FakeSessionHost();
      final gate = Completer<void>();
      host.openGate = gate;
      final controller = createSessions(FakeEngineGateway(), host: host);

      final first = controller.openById('s1');
      await controller.openById('s2');
      gate.complete();
      await first;

      expect(host.openedSessions, ['s1']);
    });

    test('createNew 委托 host.newSession 并清空活动会话', () async {
      final host = FakeSessionHost();
      final controller = createSessions(FakeEngineGateway(), host: host);
      controller.setActiveSession('s1');

      await controller.createNew();

      expect(host.newSessionCount, 1);
      expect(controller.activeSessionId, isNull);
      expect(controller.isSwitching, isFalse);
    });

    test('createNew 失败写入 error', () async {
      final host = FakeSessionHost()
        ..newSessionError = const GatewayException(message: '无法新建会话');
      final controller = createSessions(FakeEngineGateway(), host: host);

      await controller.createNew();

      expect(controller.error, '无法新建会话');
      expect(controller.isSwitching, isFalse);
    });

    test('setActiveSession 同步活动会话并通知', () {
      final controller = createSessions(FakeEngineGateway());
      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.setActiveSession('s7');

      expect(controller.activeSessionId, 's7');
      expect(notifications, 1);
    });

    test('updateTitle 本地更新会话标题并通知', () async {
      final gateway = FakeEngineGateway();
      gateway.sessions = [
        EventFixtures.sessionSummary(sessionId: 's1', title: ''),
        EventFixtures.sessionSummary(sessionId: 's2', title: '其他'),
      ];
      final controller = createSessions(gateway);
      await controller.refresh();
      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.updateTitle('s1', '新标题');

      expect(controller.items.first.title, '新标题');
      expect(controller.items.last.title, '其他');
      expect(notifications, 1);

      controller.updateTitle('s1', '新标题');
      expect(notifications, 1);
      controller.updateTitle('missing', '忽略');
      expect(controller.items.first.title, '新标题');
    });
  });
}
