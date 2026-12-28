import 'package:flutter_test/flutter_test.dart';
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/infrastructure/engine_gateway.dart';

import '../support/support.dart';

Future<void> flushMicrotasks() => Future<void>.delayed(Duration.zero);

AppController createApp(FakeEngineGateway gateway) =>
    AppController(gateway: gateway, cwd: '/work');

void main() {
  group('AppController 初始化', () {
    test('需要引导时只加载设置、应用语言并切到 onboarding', () async {
      final gateway = FakeEngineGateway(
        settings: EventFixtures.defaultSettings(
          theme: AppThemeMode.dark,
          language: AppLanguage.zh,
        ),
      )..onboardingNeeded = true;
      final app = createApp(gateway);

      await app.initialize();

      expect(app.nav, AppNav.onboarding);
      expect(app.needsOnboarding, isTrue);
      expect(app.isBooting, isFalse);
      expect(app.themeMode, AppThemeMode.dark);
      expect(app.language, AppLanguage.zh);
      expect(app.binding, isNull);
      expect(gateway.openRequests, isEmpty);
      expect(gateway.appliedLanguage, AppLanguage.zh);
      expect(gateway.calls.take(3), [
        'loadSettings',
        'setLanguage:zh',
        'needsOnboarding',
      ]);
    });

    test('正常初始化时打开会话、附着聊天控制器并刷新会话列表', () async {
      final gateway = FakeEngineGateway()..onboardingNeeded = false;
      gateway.sessions = [
        EventFixtures.sessionSummary(sessionId: 's1', title: '历史'),
      ];
      final app = createApp(gateway);
      final notifications = <String>[];
      app.addListener(() {
        notifications.add('boot=${app.isBooting}');
      });

      await app.initialize();

      expect(app.nav, AppNav.chat);
      expect(app.isBooting, isFalse);
      expect(app.bootError, isNull);
      expect(app.needsOnboarding, isFalse);
      expect(app.binding, isNotNull);
      expect(app.chat.isAttached, isTrue);
      expect(app.sessions.activeSessionId, 'session-1');
      expect(app.sessions.items.single.sessionId, 's1');
      expect(gateway.openRequests.single.cwd, '/work');
      expect(gateway.openRequests.single.resumeSessionId, isNull);
      expect(gateway.openRequests.single.askUser, isNotNull);
      expect(gateway.openRequests.single.onStatus, isNotNull);
      expect(gateway.calls, contains('openSession:new'));
      expect(gateway.calls, contains('listSessions:'));
      expect(notifications.first, 'boot=true');
      expect(notifications.last, 'boot=false');

      final binding = gateway.lastBinding!;
      binding.emit(EventFixtures.userMessage('来自绑定'));
      await flushMicrotasks();
      expect(app.chat.items, hasLength(1));
    });

    test('启动失败写入 bootError，重试失败保留错误，成功清空', () async {
      final gateway = FakeEngineGateway();
      gateway.fail('openSession', const GatewayException(message: '引擎启动失败'));
      final app = createApp(gateway);

      await app.initialize();
      expect(app.bootError, '引擎启动失败');
      expect(app.isBooting, isFalse);
      expect(app.binding, isNull);

      await app.retryBootstrap();
      expect(app.bootError, '引擎启动失败');

      gateway.clearFailure('openSession');
      await app.retryBootstrap();
      expect(app.bootError, isNull);
      expect(app.binding, isNotNull);
      expect(app.nav, AppNav.chat);
    });

    test('设置加载失败写入 bootError 且不打开会话', () async {
      final gateway = FakeEngineGateway();
      gateway.fail('loadSettings', const GatewayException(message: '设置文件损坏'));
      final app = createApp(gateway);

      await app.initialize();

      expect(app.bootError, '设置文件损坏');
      expect(gateway.openRequests, isEmpty);
      expect(app.isBooting, isFalse);
    });
  });

  group('AppController 主题与语言', () {
    test('setThemeMode 先持久化再更新状态并通知', () async {
      final gateway = FakeEngineGateway();
      final app = createApp(gateway);
      await app.initialize();
      gateway.calls.clear();
      var notifications = 0;
      app.addListener(() => notifications++);

      await app.setThemeMode(AppThemeMode.dark);

      expect(gateway.calls, ['saveTheme:dark']);
      expect(gateway.settings.theme, AppThemeMode.dark);
      expect(app.themeMode, AppThemeMode.dark);
      expect(notifications, 1);
    });

    test('setThemeMode 持久化失败保留旧值并写入 settingsError', () async {
      final gateway = FakeEngineGateway(
        settings: EventFixtures.defaultSettings(theme: AppThemeMode.light),
      );
      final app = createApp(gateway);
      await app.initialize();
      gateway.fail('saveTheme', const GatewayException(message: '文件只读'));

      await app.setThemeMode(AppThemeMode.dark);

      expect(app.themeMode, AppThemeMode.light);
      expect(app.settingsError, '文件只读');
    });

    test('setLanguage 先写盘再应用翻译覆盖最后更新状态', () async {
      final gateway = FakeEngineGateway();
      final app = createApp(gateway);
      await app.initialize();
      gateway.calls.clear();
      final order = <String>[];
      app.addListener(() {
        order.add('notify:${app.language.code}');
      });

      await app.setLanguage(AppLanguage.en);

      expect(gateway.calls, ['saveLanguage:en', 'setLanguage:en']);
      expect(gateway.appliedLanguage, AppLanguage.en);
      expect(app.language, AppLanguage.en);
      expect(order, ['notify:en']);
    });

    test('setLanguage 写盘失败不应用翻译覆盖并写入 settingsError', () async {
      final gateway = FakeEngineGateway();
      final app = createApp(gateway);
      await app.initialize();
      gateway.fail('saveLanguage', const GatewayException(message: '写入失败'));

      await app.setLanguage(AppLanguage.zh);

      expect(app.language, AppLanguage.system);
      expect(gateway.appliedLanguage, AppLanguage.system);
      expect(app.settingsError, '写入失败');
    });

    test('saveSettings 保存后重新加载设置视图并同步主题语言', () async {
      final gateway = FakeEngineGateway();
      final app = createApp(gateway);
      await app.initialize();
      gateway.calls.clear();

      await app.saveSettings(
        const GuiSettingsPatch(model: 'gpt-5-codex', theme: AppThemeMode.dark),
      );

      expect(gateway.calls, contains('saveSettings'));
      expect(app.settings!.model, 'gpt-5-codex');
      expect(app.themeMode, AppThemeMode.dark);
      expect(app.settingsError, isNull);
    });

    test('saveSettings 失败写入 settingsError', () async {
      final gateway = FakeEngineGateway();
      final app = createApp(gateway);
      await app.initialize();
      gateway.fail('saveSettings', const GatewayException(message: '无写入权限'));

      await app.saveSettings(const GuiSettingsPatch(model: 'x'));

      expect(app.settingsError, '无写入权限');
      expect(app.settings!.model, 'claude-sonnet-4-5');
    });

    test('reloadSettings 读取最新设置并应用主题与语言', () async {
      final gateway = FakeEngineGateway();
      final app = createApp(gateway);
      await app.initialize();
      gateway.settings = EventFixtures.defaultSettings(
        theme: AppThemeMode.dark,
        language: AppLanguage.en,
      );

      await app.reloadSettings();

      expect(app.themeMode, AppThemeMode.dark);
      expect(app.language, AppLanguage.en);
      expect(gateway.appliedLanguage, AppLanguage.en);
    });
  });

  group('AppController 导航与外壳状态', () {
    test('setNav、侧栏、检查器与页签互相独立切换并通知', () async {
      final app = createApp(FakeEngineGateway());
      var notifications = 0;
      app.addListener(() => notifications++);

      app.setNav(AppNav.settings);
      app.setNav(AppNav.settings);
      app.toggleSidebar();
      app.toggleSidebar();
      app.toggleInspector();
      app.setInspectorTab(InspectorTab.todos);

      expect(app.nav, AppNav.settings);
      expect(app.sidebarCollapsed, isFalse);
      expect(app.inspectorCollapsed, isTrue);
      expect(app.inspectorTab, InspectorTab.todos);
      expect(notifications, 5);
    });
  });

  group('AppController 会话生命周期', () {
    test('switchSession 释放旧绑定、打开新会话并清空队列', () async {
      final gateway = FakeEngineGateway();
      final app = createApp(gateway);
      await app.initialize();
      final first = gateway.lastBinding!;
      first.emitAll([
        EventFixtures.userMessage('旧会话'),
        EventFixtures.permissionRequested(id: 'p1'),
      ]);
      await flushMicrotasks();
      expect(app.chat.permissionQueue, hasLength(1));

      await app.switchSession('s2');

      expect(first.disposeCount, 1);
      expect(first.disposedWithListeners, isFalse);
      expect(gateway.calls, contains('openSession:s2'));
      final second = gateway.lastBinding!;
      expect(second.sessionId, 's2');
      expect(app.binding, same(second));
      expect(app.sessions.activeSessionId, 's2');
      expect(app.chat.permissionQueue, isEmpty);
      expect(second.hasEventListeners, isTrue);
      expect(gateway.calls.last, 'listSessions:');

      first.emit(EventFixtures.userMessage('旧绑定不应再投递'));
      second.emit(EventFixtures.userMessage('新会话消息'));
      await flushMicrotasks();
      expect(app.chat.items.whereType<UserItem>().map((item) => item.text), [
        '新会话消息',
      ]);
      expect(app.chat.items, hasLength(1));
    });

    test('switchSession 失败记录 bootError 并向上抛出供调用方展示', () async {
      final gateway = FakeEngineGateway();
      final app = createApp(gateway);
      await app.initialize();
      gateway.fail('openSession', const GatewayException(message: '会话文件损坏'));

      await expectLater(
        app.switchSession('broken'),
        throwsA(
          isA<GatewayException>().having(
            (error) => error.message,
            'message',
            '会话文件损坏',
          ),
        ),
      );
      expect(app.bootError, '会话文件损坏');
      expect(app.binding, isNull);
    });

    test('newSession 以无 resumeId 的请求打开新绑定', () async {
      final gateway = FakeEngineGateway();
      final app = createApp(gateway);
      await app.initialize();
      final first = gateway.lastBinding!;

      await app.newSession();

      expect(gateway.openRequests.last.resumeSessionId, isNull);
      expect(gateway.lastBinding, isNot(same(first)));
      expect(first.disposeCount, 1);
      expect(app.binding, same(gateway.lastBinding));
      expect(app.nav, AppNav.chat);
    });

    test('forkCurrent 分叉当前会话并用新 id 重新打开', () async {
      final gateway = FakeEngineGateway();
      final app = createApp(gateway);
      await app.initialize();
      final first = gateway.lastBinding!..forkResult = 'forked-7';

      await app.forkCurrent();

      expect(first.calls, contains('fork'));
      expect(first.disposeCount, 1);
      expect(gateway.openRequests.last.resumeSessionId, 'forked-7');
      expect(app.binding!.sessionId, 'forked-7');
      expect(app.sessions.activeSessionId, 'forked-7');
      expect(gateway.calls.last, 'listSessions:');
    });

    test('forkCurrent 失败写入 bootError 且不释放原绑定', () async {
      final gateway = FakeEngineGateway();
      final app = createApp(gateway);
      await app.initialize();
      final first = gateway.lastBinding!;
      first.fail('fork', const GatewayException(message: '无法分叉'));

      await app.forkCurrent();

      expect(app.bootError, '无法分叉');
      expect(first.disposeCount, 0);
      expect(app.binding, same(first));
    });

    test('rewindTo 回退后以同一 sessionId 重新打开', () async {
      final gateway = FakeEngineGateway();
      final app = createApp(gateway);
      await app.initialize();
      final first = gateway.lastBinding!;
      final originalId = first.sessionId;

      await app.rewindTo(5);

      expect(first.lastRewindSeq, 5);
      expect(first.disposeCount, 1);
      expect(gateway.openRequests.last.resumeSessionId, originalId);
      expect(app.binding!.sessionId, originalId);
      expect(app.sessions.activeSessionId, originalId);
    });

    test('rewindTo 失败写入 bootError', () async {
      final gateway = FakeEngineGateway();
      final app = createApp(gateway);
      await app.initialize();
      gateway.lastBinding!.fail(
        'rewindTo',
        const GatewayException(message: '序号超出范围'),
      );

      await app.rewindTo(999);

      expect(app.bootError, '序号超出范围');
    });

    test('completeOnboarding 刷新设置、打开会话并切回 chat', () async {
      final gateway = FakeEngineGateway()..onboardingNeeded = true;
      final app = createApp(gateway);
      await app.initialize();
      expect(app.nav, AppNav.onboarding);

      gateway.onboardingNeeded = false;
      gateway.settings = EventFixtures.defaultSettings(
        theme: AppThemeMode.dark,
        language: AppLanguage.en,
      );
      await app.completeOnboarding();

      expect(app.needsOnboarding, isFalse);
      expect(app.nav, AppNav.chat);
      expect(app.themeMode, AppThemeMode.dark);
      expect(app.language, AppLanguage.en);
      expect(app.binding, isNotNull);
      expect(app.bootError, isNull);
    });
  });

  group('AppController ChatHost 与释放', () {
    test('ChatHost 回调请求弹层并委托 Orchestrator 启动', () async {
      final gateway = FakeEngineGateway();
      final orchestratorBinding = FakeOrchestratorBinding(
        timeline: gateway.timeline,
      );
      gateway.orchestratorBinding = orchestratorBinding;
      final app = createApp(gateway);
      await app.initialize();

      app.requestQuit();
      expect(app.chat.takeDialogRequest()!.kind, ChatDialogKind.quitConfirm);

      app.openSessionPicker('关键字');
      final picker = app.chat.takeDialogRequest()!;
      expect(picker.kind, ChatDialogKind.sessionPicker);
      expect(picker.query, '关键字');

      await app.startOrchestrator('重构');
      expect(gateway.lastBinding!.orchestratorWishes, ['重构']);
      expect(app.orchestrator.view.active, isTrue);
    });

    test('dispose 依次解绑、释放绑定与网关并清理子控制器', () async {
      final gateway = FakeEngineGateway();
      gateway.orchestratorBinding = FakeOrchestratorBinding(
        timeline: gateway.timeline,
      );
      final app = createApp(gateway);
      await app.initialize();
      await app.startOrchestrator('愿望');
      final binding = gateway.lastBinding!;
      expect(binding.hasEventListeners, isTrue);
      expect(app.orchestrator.view.active, isTrue);

      await app.dispose();

      expect(app.isDisposed, isTrue);
      expect(binding.disposeCount, 1);
      expect(binding.disposedWithListeners, isFalse);
      expect(gateway.disposeCount, 1);
      expect(app.orchestrator.view.active, isFalse);
      expect(app.orchestrator.selectedAgentId, isNull);
      expect(app.chat.isAttached, isFalse);
      expect(
        gateway.timeline.indexOf('binding.dispose'),
        lessThan(gateway.timeline.indexOf('gateway.dispose')),
      );

      await app.dispose();
      expect(gateway.disposeCount, 1);
      expect(binding.disposeCount, 1);
    });

    test('dispose 后异步公开方法立即返回且不再修改状态', () async {
      final gateway = FakeEngineGateway();
      final app = createApp(gateway);
      await app.initialize();
      await app.dispose();
      gateway.calls.clear();

      await app.initialize();
      await app.setThemeMode(AppThemeMode.dark);
      await app.setLanguage(AppLanguage.en);
      await app.switchSession('s9');
      await app.forkCurrent();
      await app.rewindTo(1);
      await app.completeOnboarding();
      await app.reloadSettings();
      await app.saveSettings(const GuiSettingsPatch(model: 'x'));
      app.setNav(AppNav.settings);

      expect(app.themeMode, AppThemeMode.system);
      expect(app.language, AppLanguage.system);
      expect(app.nav, AppNav.chat);
      expect(gateway.calls, isEmpty);
    });

    test('initialize 与 switchSession 串行执行，不并发 bootstrap', () async {
      final gateway = FakeEngineGateway();
      final app = createApp(gateway);
      final first = app.initialize();
      final second = app.switchSession('s2');
      await Future.wait([first, second]);

      expect(gateway.calls.where((call) => call.startsWith('openSession')), [
        'openSession:new',
        'openSession:s2',
      ]);
      expect(app.binding!.sessionId, 's2');
    });
  });

  group('AppController 会话标题', () {
    test('sessionTitleFromItems 取首条用户消息并压缩空白截断 40 字', () {
      expect(sessionTitleFromItems(const <TranscriptItem>[]), isNull);
      expect(
        sessionTitleFromItems([
          UserItem(text: '  你好\n\t世界  ', at: DateTime(2026)),
        ]),
        '你好 世界',
      );
      final long = 'a' * 50;
      expect(
        sessionTitleFromItems([UserItem(text: long, at: DateTime(2026))]),
        'a' * 40,
      );
    });

    test('首条用户消息到达后更新活动会话标题并刷新列表', () async {
      final gateway = FakeEngineGateway();
      gateway.sessions = [
        EventFixtures.sessionSummary(sessionId: 'session-1', title: ''),
      ];
      final app = createApp(gateway);
      await app.initialize();
      final before = gateway.calls.where((c) => c == 'listSessions:').length;

      gateway.lastBinding!.emit(EventFixtures.userMessage('第一条消息', seq: 1));
      await flushMicrotasks();

      expect(app.sessions.items.single.title, '第一条消息');
      expect(
        gateway.calls.where((c) => c == 'listSessions:').length,
        greaterThan(before),
      );
    });
  });
}
