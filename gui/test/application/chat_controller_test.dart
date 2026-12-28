import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/infrastructure/engine_gateway.dart';

import '../support/support.dart';

Future<void> flushMicrotasks() => Future<void>.delayed(Duration.zero);

ChatController createChat({
  FakeEngineBinding? binding,
  FakeChatHost? host,
  OrchestratorController? orchestrator,
}) => ChatController(
  binding: binding ?? FakeEngineBinding(),
  host: host ?? FakeChatHost(),
  orchestrator: orchestrator,
);

void main() {
  group('ChatController 提交与取消', () {
    test('空白消息被忽略且不触发绑定提交或通知', () async {
      final binding = FakeEngineBinding();
      final chat = createChat(binding: binding);
      var notifications = 0;
      chat.addListener(() => notifications++);

      await chat.submit('   ');
      await chat.submit('\n\t');

      expect(binding.submitted, isEmpty);
      expect(binding.submitCount, 0);
      expect(notifications, 0);
    });

    test('提交时去除首尾空白并委托给绑定', () async {
      final binding = FakeEngineBinding();
      final chat = createChat(binding: binding);

      await chat.submit('  hello world  ');

      expect(binding.submitted, ['hello world']);
    });

    test('提交失败时把 GatewayException.message 写入 lastCommandError', () async {
      final binding = FakeEngineBinding();
      binding.fail('submit', const GatewayException(message: '网络不可用'));
      final chat = createChat(binding: binding);

      await chat.submit('hello');

      expect(chat.lastCommandError, '网络不可用');
    });

    test('未知异常回退到 submitFailed 文案 key', () async {
      final binding = FakeEngineBinding();
      binding.fail('submit', StateError('boom'));
      final chat = createChat(binding: binding);

      await chat.submit('hello');

      expect(chat.lastCommandError, 'gui.composer.error.submitFailed');
    });

    test('cancel 直接委托给绑定', () {
      final binding = FakeEngineBinding();
      final chat = createChat(binding: binding);

      chat.cancel();

      expect(binding.cancelCount, 1);
    });

    test('retry 重发最近一条用户消息，运行中忽略', () async {
      final binding = FakeEngineBinding();
      final chat = createChat(binding: binding);
      binding.emit(EventFixtures.userMessage('修复测试'));
      binding.emit(EventFixtures.turnCompleted());
      await flushMicrotasks();

      await chat.retry();
      expect(binding.submitted, ['修复测试']);

      binding.emit(EventFixtures.userMessage('第二轮'));
      await flushMicrotasks();
      await chat.retry();
      expect(binding.submitted, ['修复测试']);
    });
  });

  group('ChatController 事件投影与通知', () {
    test('同一事件循环内的多个流式事件只触发一次通知', () async {
      final binding = FakeEngineBinding();
      final chat = createChat(binding: binding);
      var notifications = 0;
      chat.addListener(() => notifications++);

      binding.emitAll([
        EventFixtures.userMessage('你好'),
        EventFixtures.assistantDelta('你'),
        EventFixtures.assistantDelta('好'),
      ]);
      expect(notifications, 0);

      await flushMicrotasks();

      expect(notifications, 1);
      expect(chat.isRunning, isTrue);
      expect(chat.items, hasLength(2));
      final assistant = chat.items.last as AssistantItem;
      expect(assistant.text, '你好');
      expect(assistant.isStreaming, isTrue);
    });

    test('回合完成后 isRunning 为假且用量写入快照', () async {
      final binding = FakeEngineBinding();
      final chat = createChat(binding: binding);

      binding.emit(EventFixtures.userMessage('hi'));
      await flushMicrotasks();
      expect(chat.isRunning, isTrue);

      binding.emit(
        EventFixtures.turnCompleted(
          inputTokens: 120,
          outputTokens: 30,
          cost: 0.5,
        ),
      );
      await flushMicrotasks();

      expect(chat.isRunning, isFalse);
      expect(chat.usage.inputTokens, 120);
      expect(chat.usage.outputTokens, 30);
      expect(chat.cost, 0.5);
    });

    test('模式、模型、思考与待办事件覆盖绑定快照', () async {
      final binding = FakeEngineBinding(
        snapshot: const EngineSessionSnapshot(
          sessionId: 's1',
          model: 'base-model',
          mode: PermissionModeOption.defaultMode,
          thinkingLevel: ThinkingOption.medium,
        ),
      );
      final chat = createChat(binding: binding);

      binding.emitAll([
        EventFixtures.modeChanged('auto'),
        EventFixtures.modelChanged('new-model'),
        EventFixtures.thinkingLevelChanged('high'),
        EventFixtures.todoUpdated([
          {'content': '写测试', 'status': 'in_progress'},
        ]),
      ]);
      await flushMicrotasks();

      expect(chat.mode, PermissionModeOption.auto);
      expect(chat.model, 'new-model');
      expect(chat.thinkingLevel, ThinkingOption.high);
      expect(chat.todos.single.content, '写测试');
      expect(chat.snapshot.sessionId, 's1');
    });

    test('attach 时重放历史事件并重建条目', () async {
      final history = [
        EventFixtures.sessionStarted(sessionId: 'old'),
        EventFixtures.userMessage('历史消息'),
        EventFixtures.turnCompleted(),
      ];
      final binding = FakeEngineBinding(history: history, timeline: []);
      final chat = createChat(binding: binding);

      expect(chat.items, hasLength(1));
      expect((chat.items.single as UserItem).text, '历史消息');
      expect(chat.sessionId, 'old');
      expect(chat.isRunning, isFalse);
    });

    test('启动阶段 onStatus 写入的提示在 attach 后保留，detach 时清空', () async {
      final host = FakeChatHost();
      final chat = ChatController(host: host);

      chat.onStatus('MCP 服务 docs 连接失败');
      chat.attach(FakeEngineBinding());
      await flushMicrotasks();

      expect(chat.connectionStatus, 'MCP 服务 docs 连接失败');
      expect(chat.partialFailures, ['MCP 服务 docs 连接失败']);

      chat.detach();
      expect(chat.connectionStatus, isNull);
      expect(chat.partialFailures, isEmpty);
    });

    test('detach 后不再接收事件，重新 attach 换绑新会话', () async {
      final first = FakeEngineBinding();
      final chat = createChat(binding: first);
      first.emit(EventFixtures.userMessage('一'));
      await flushMicrotasks();

      chat.detach();
      first.emit(EventFixtures.userMessage('二'));
      await flushMicrotasks();
      expect(chat.items, hasLength(1));
      expect(chat.isAttached, isFalse);

      final second = FakeEngineBinding(
        sessionId: 's2',
        history: [EventFixtures.userMessage('历史')],
      );
      chat.attach(second);
      expect(chat.items, hasLength(1));
      expect((chat.items.single as UserItem).text, '历史');
      expect(chat.isAttached, isTrue);
      expect(first.hasEventListeners, isFalse);
    });
  });

  group('ChatController 权限队列', () {
    test('权限请求按到达顺序入队并可串行回答', () async {
      final binding = FakeEngineBinding();
      final chat = createChat(binding: binding);

      binding.emitAll([
        EventFixtures.permissionRequested(id: 'p1', tool: 'Bash'),
        EventFixtures.permissionRequested(
          id: 'p2',
          tool: 'Write',
          risk: 'high',
        ),
      ]);
      await flushMicrotasks();

      expect(chat.permissionQueue.map((item) => item.id), ['p1', 'p2']);
      expect(chat.currentPermission!.tool, 'Bash');
      expect(chat.permissionQueue[1].risk, RiskLevel.high);

      await chat.answerPermission('p1', true);
      expect(chat.permissionQueue.map((item) => item.id), ['p2']);
      expect(binding.permissionAnswers.single.id, 'p1');
      expect(binding.permissionAnswers.single.allow, isTrue);
      expect(binding.permissionAnswers.single.always, isFalse);

      await chat.answerPermission('p2', false, always: true);
      expect(chat.permissionQueue, isEmpty);
      expect(chat.currentPermission, isNull);
      expect(binding.permissionAnswers[1].allow, isFalse);
      expect(binding.permissionAnswers[1].always, isTrue);
    });

    test('permission_decided 事件把请求移出队列', () async {
      final binding = FakeEngineBinding();
      final chat = createChat(binding: binding);

      binding.emit(EventFixtures.permissionRequested(id: 'p1'));
      await flushMicrotasks();
      binding.emit(EventFixtures.permissionDecided('p1'));
      await flushMicrotasks();

      expect(chat.permissionQueue, isEmpty);
    });

    test('回答权限失败时请求回队并暴露 permissionError', () async {
      final binding = FakeEngineBinding();
      binding.fail(
        'answerPermission',
        const GatewayException(message: '权限通道已关闭'),
      );
      final chat = createChat(binding: binding);
      binding.emit(EventFixtures.permissionRequested(id: 'p1'));
      await flushMicrotasks();

      await chat.answerPermission('p1', true);

      expect(chat.permissionQueue.map((item) => item.id), ['p1']);
      expect(chat.permissionError, '权限通道已关闭');
    });

    test('取消事件清空权限与提问队列', () async {
      final binding = FakeEngineBinding();
      final chat = createChat(binding: binding);
      binding.emit(EventFixtures.permissionRequested(id: 'p1'));
      final pending = chat.enqueueAskUser(
        const AskUserPrompt(id: 'q1', question: '继续？'),
      );
      await flushMicrotasks();

      binding.emit(EventFixtures.cancelled());
      await flushMicrotasks();

      expect(chat.permissionQueue, isEmpty);
      expect(chat.questionQueue, isEmpty);
      expect(await pending, isNull);
    });
  });

  group('ChatController askUser 提问队列', () {
    test('入队后由 answerQuestion 完成对应 Completer', () async {
      final binding = FakeEngineBinding();
      final chat = createChat(binding: binding);

      final first = chat.enqueueAskUser(
        const AskUserPrompt(id: 'q1', question: '选哪个？', options: ['A', 'B']),
      );
      final second = chat.enqueueAskUser(
        const AskUserPrompt(id: 'q2', question: '确认？'),
      );
      await flushMicrotasks();

      expect(chat.questionQueue.map((item) => item.id), ['q1', 'q2']);
      expect(chat.currentQuestion!.question, '选哪个？');

      chat.answerQuestion('q1', 'A');
      expect(await first, 'A');
      expect(chat.questionQueue.map((item) => item.id), ['q2']);

      chat.answerQuestion('q2', null);
      expect(await second, isNull);
      expect(chat.questionQueue, isEmpty);
    });

    test('detach 时未决提问以 null 完成并清空', () async {
      final chat = createChat();
      final pending = chat.enqueueAskUser(
        const AskUserPrompt(id: 'q1', question: '还在吗？'),
      );

      chat.detach();

      expect(await pending, isNull);
      expect(chat.questionQueue, isEmpty);
    });
  });

  group('ChatController 斜杠命令', () {
    test('信息类命令请求对应弹层并在取走后清空', () async {
      final chat = createChat();
      const cases = {
        '/help': ChatDialogKind.help,
        '/stats': ChatDialogKind.stats,
        '/context': ChatDialogKind.context,
        '/cost': ChatDialogKind.cost,
        '/todos': ChatDialogKind.todos,
        '/skills': ChatDialogKind.skills,
        '/agents': ChatDialogKind.agents,
        '/mcp': ChatDialogKind.mcp,
        '/doctor': ChatDialogKind.doctor,
        '/permissions': ChatDialogKind.permissions,
      };
      for (final entry in cases.entries) {
        final result = await chat.executeSlashCommand(entry.key);
        expect(result.ok, isTrue, reason: entry.key);
        expect(result.openedDialog, isTrue, reason: entry.key);
        final request = chat.takeDialogRequest();
        expect(request!.kind, entry.value, reason: entry.key);
        expect(request.infoKind!.name, entry.value.name, reason: entry.key);
        expect(chat.dialogRequest, isNull);
        expect(chat.takeDialogRequest(), isNull);
      }
    });

    test('无参弹层命令请求对应选择器', () async {
      final chat = createChat();
      expect((await chat.executeSlashCommand('/mode')).openedDialog, isTrue);
      expect(chat.takeDialogRequest()!.kind, ChatDialogKind.modeMenu);
      await chat.executeSlashCommand('/model');
      expect(chat.takeDialogRequest()!.kind, ChatDialogKind.modelPicker);
      await chat.executeSlashCommand('/thinking');
      expect(chat.takeDialogRequest()!.kind, ChatDialogKind.thinkingSelector);
      await chat.executeSlashCommand('/exit');
      expect(chat.takeDialogRequest()!.kind, ChatDialogKind.quitConfirm);
    });

    test('有参命令直接切换模式、模型与思考强度', () async {
      final binding = FakeEngineBinding();
      final chat = createChat(binding: binding);

      final mode = await chat.executeSlashCommand('/mode acceptEdits');
      final model = await chat.executeSlashCommand('/model gpt-5-codex');
      final thinking = await chat.executeSlashCommand('/thinking high');

      expect(mode.ok, isTrue);
      expect(model.ok, isTrue);
      expect(thinking.ok, isTrue);
      expect(binding.modes, [PermissionModeOption.acceptEdits]);
      expect(binding.modelSelections, ['gpt-5-codex']);
      expect(binding.thinkingSelections, [ThinkingOption.high]);
      expect(chat.dialogRequest, isNull);
    });

    test('非法参数返回 unknownCommand 且不触发绑定调用', () async {
      final binding = FakeEngineBinding();
      final chat = createChat(binding: binding);

      final mode = await chat.executeSlashCommand('/mode foo');
      final thinking = await chat.executeSlashCommand('/thinking xx');

      expect(mode.ok, isFalse);
      expect(mode.errorKey, 'gui.composer.error.unknownCommand');
      expect(thinking.errorKey, 'gui.composer.error.unknownCommand');
      expect(chat.lastCommandError, 'gui.composer.error.unknownCommand');
      expect(binding.modes, isEmpty);
      expect(binding.thinkingSelections, isEmpty);
    });

    test('/new 与 /resume 通过 ChatHost 执行', () async {
      final host = FakeChatHost();
      final chat = createChat(host: host);

      final newResult = await chat.executeSlashCommand('/new');
      final resumeResult = await chat.executeSlashCommand('/resume 修复');

      expect(newResult.ok, isTrue);
      expect(host.newSessionCount, 1);
      expect(resumeResult.openedDialog, isTrue);
      expect(host.pickerQueries, ['修复']);
    });

    test('/clear 无条目直接清空，有条目时请求确认并携带数量', () async {
      final binding = FakeEngineBinding();
      final chat = createChat(binding: binding);

      final empty = await chat.executeSlashCommand('/clear');
      expect(empty.ok, isTrue);
      expect(chat.takeDialogRequest(), isNull);
      expect(chat.items, isEmpty);

      binding.emit(EventFixtures.userMessage('保留我'));
      binding.emit(EventFixtures.turnCompleted());
      await flushMicrotasks();
      final withItems = await chat.executeSlashCommand('/clear');
      expect(withItems.openedDialog, isTrue);
      final request = chat.takeDialogRequest()!;
      expect(request.kind, ChatDialogKind.clearConfirm);
      expect(request.count, 1);
      expect(chat.items, hasLength(1));

      await chat.clearTranscript();
      expect(chat.items, isEmpty);
    });

    test('/compact 调用绑定压缩并维护 isCompacting', () async {
      final binding = FakeEngineBinding();
      final chat = createChat(binding: binding);
      final gate = Completer<void>();
      binding.compactGate = gate;

      final future = chat.executeSlashCommand('/compact');
      expect(chat.isCompacting, isTrue);
      gate.complete();
      final result = await future;

      expect(result.ok, isTrue);
      expect(chat.isCompacting, isFalse);
      expect(binding.compactCount, 1);
    });

    test('/compact 上下文过短错误映射到 compactTooShort', () async {
      final binding = FakeEngineBinding();
      binding.fail(
        'compact',
        const GatewayException(message: '上下文已满：对话过短，无法继续压缩'),
      );
      final chat = createChat(binding: binding);

      final result = await chat.executeSlashCommand('/compact');

      expect(result.ok, isFalse);
      expect(result.errorKey, 'gui.composer.error.compactTooShort');
      expect(chat.lastCommandError, 'gui.composer.error.compactTooShort');
      expect(chat.isCompacting, isFalse);

      binding.clearFailure('compact');
      binding.fail('compact', StateError('ContextOverflowError: too short'));
      await chat.executeSlashCommand('/compact');
      expect(chat.lastCommandError, 'gui.composer.error.compactTooShort');
    });

    test('/compact 其他错误保留原始用户文案', () async {
      final binding = FakeEngineBinding();
      binding.fail('compact', const GatewayException(message: '压缩服务不可用'));
      final chat = createChat(binding: binding);

      final result = await chat.executeSlashCommand('/compact');

      expect(result.ok, isFalse);
      expect(result.errorKey, '压缩服务不可用');
      expect(chat.lastCommandError, '压缩服务不可用');
    });

    test('运行中禁用 /clear /new /resume，只读命令仍可用', () async {
      final binding = FakeEngineBinding();
      final host = FakeChatHost();
      final chat = createChat(binding: binding, host: host);
      binding.emit(EventFixtures.userMessage('运行中'));
      await flushMicrotasks();

      final clear = await chat.executeSlashCommand('/clear');
      final resume = await chat.executeSlashCommand('/resume');
      final help = await chat.executeSlashCommand('/help');

      expect(clear.errorKey, 'gui.composer.error.busy');
      expect(resume.errorKey, 'gui.composer.error.busy');
      expect(help.ok, isTrue);
      expect(host.pickerQueries, isEmpty);
      expect(chat.takeDialogRequest()!.kind, ChatDialogKind.help);
    });

    test('/orchestrator 分派愿望、待命、退出与缺参报错', () async {
      final host = FakeChatHost();
      final orchestratorBinding = FakeOrchestratorBinding();
      final orchestrator = OrchestratorController(
        starter: (_) async => orchestratorBinding,
      );
      await orchestrator.start('初始化');
      final chat = createChat(host: host, orchestrator: orchestrator);

      final missing = await chat.executeSlashCommand('/orchestrator');
      expect(missing.errorKey, 'gui.composer.error.orchestratorNeedsWish');

      final started = await chat.executeSlashCommand('/orchestrator 重构模块');
      expect(started.ok, isTrue);
      expect(host.startedWishes, ['重构模块']);

      await chat.executeSlashCommand('/orchestrator on');
      expect(host.startedWishes, ['重构模块', '']);

      final off = await chat.executeSlashCommand('/orchestrator off');
      expect(off.ok, isTrue);
      expect(orchestratorBinding.exitCount, 1);
    });

    test('未知命令命中自定义命令后展开并作为消息提交', () async {
      final binding = FakeEngineBinding();
      binding.customCommandsResult.add(
        const CustomCommandInfo(
          name: 'deploy',
          description: '部署',
          isSkill: false,
        ),
      );
      binding.expansions['deploy'] = '请按 runbook 部署 prod';
      final chat = createChat(binding: binding);

      final result = await chat.executeSlashCommand('/deploy prod');

      expect(result.ok, isTrue);
      expect(result.submitted, isTrue);
      expect(binding.expandedCommands.single.name, 'deploy');
      expect(binding.expandedCommands.single.args, 'prod');
      expect(binding.submitted, ['请按 runbook 部署 prod']);
    });

    test('skill 命令以 /skill 前缀命中并展开', () async {
      final binding = FakeEngineBinding();
      binding.customCommandsResult.add(
        const CustomCommandInfo(
          name: 'review',
          description: '评审',
          isSkill: true,
        ),
      );
      binding.expansions['review'] = '请评审 PR';
      final chat = createChat(binding: binding);

      final result = await chat.executeSlashCommand('/skill review 42');

      expect(result.ok, isTrue);
      expect(result.submitted, isTrue);
      expect(binding.expandedCommands.single.name, 'review');
      expect(binding.expandedCommands.single.args, '42');
      expect(binding.submitted, ['请评审 PR']);
    });

    test('完全未知的命令写入 unknownCommand 且不提交消息', () async {
      final binding = FakeEngineBinding();
      final chat = createChat(binding: binding);

      final result = await chat.executeSlashCommand('/nope arg');

      expect(result.ok, isFalse);
      expect(result.submitted, isFalse);
      expect(result.errorKey, 'gui.composer.error.unknownCommand');
      expect(chat.lastCommandError, 'gui.composer.error.unknownCommand');
      expect(binding.submitted, isEmpty);
    });

    test('非斜杠输入视为非法命令', () async {
      final chat = createChat();
      final result = await chat.executeSlashCommand('hello');
      expect(result.ok, isFalse);
      expect(result.errorKey, 'gui.composer.error.unknownCommand');
    });
  });

  group('ChatController 模型、信息报告与状态', () {
    test('loadModels 透传模型列表', () async {
      final binding = FakeEngineBinding();
      binding.modelsResult.add(const ModelOption(id: 'm1', label: 'Model 1'));
      final chat = createChat(binding: binding);

      final models = await chat.loadModels();

      expect(models.single.id, 'm1');
    });

    test('loadModels 失败抛出 GatewayException 且保留可读消息', () async {
      final binding = FakeEngineBinding();
      binding.fail(
        'listModels',
        const GatewayException(message: '当前提供方不支持模型列表'),
      );
      final chat = createChat(binding: binding);

      await expectLater(
        chat.loadModels(),
        throwsA(
          isA<GatewayException>().having(
            (error) => error.message,
            'message',
            '当前提供方不支持模型列表',
          ),
        ),
      );
    });

    test('loadInfoReport 返回绑定生成的报告并透传失败', () async {
      final binding = FakeEngineBinding();
      final chat = createChat(binding: binding);
      final report = await chat.loadInfoReport(InfoKind.stats);
      expect(report.kind, InfoKind.stats);
      expect(binding.infoRequests, [InfoKind.stats]);

      binding.fail(
        'buildInfoReport',
        const GatewayException(message: '读取快照失败'),
      );
      await expectLater(
        chat.loadInfoReport(InfoKind.cost),
        throwsA(
          isA<GatewayException>().having(
            (error) => error.message,
            'message',
            '读取快照失败',
          ),
        ),
      );
    });

    test('setMode/setModel/setThinkingLevel 失败写入 lastCommandError', () async {
      final binding = FakeEngineBinding();
      binding.fail('setMode', const GatewayException(message: '模式切换失败'));
      binding.fail('setModel', const GatewayException(message: '模型不可用'));
      binding.fail(
        'setThinkingLevel',
        const GatewayException(message: '思考强度切换失败'),
      );
      final chat = createChat(binding: binding);

      await chat.setMode(PermissionModeOption.auto);
      expect(chat.lastCommandError, '模式切换失败');
      await chat.setModel('missing');
      expect(chat.lastCommandError, '模型不可用');
      await chat.setThinkingLevel(ThinkingOption.max);
      expect(chat.lastCommandError, '思考强度切换失败');

      binding.clearFailure('setThinkingLevel');
      await chat.setThinkingLevel(ThinkingOption.low);
      expect(chat.lastCommandError, isNull);
      expect(binding.thinkingSelections.last, ThinkingOption.low);
    });

    test('onStatus 记录连接状态与去重的部分失败，可逐条关闭', () async {
      final chat = createChat();
      var notifications = 0;
      chat.addListener(() => notifications++);

      chat.onStatus('MCP 服务 files 连接失败');
      chat.onStatus('MCP 服务 files 连接失败');
      chat.onStatus('  ');
      await flushMicrotasks();

      expect(chat.connectionStatus, 'MCP 服务 files 连接失败');
      expect(chat.partialFailures, ['MCP 服务 files 连接失败']);
      expect(notifications, 1);

      chat.dismissPartialFailure('MCP 服务 files 连接失败');
      await flushMicrotasks();
      expect(chat.partialFailures, isEmpty);
    });

    test('startOrchestrator 空愿望报错，非空委托 ChatHost', () async {
      final host = FakeChatHost();
      final chat = createChat(host: host);

      await chat.startOrchestrator('  ');
      expect(chat.lastCommandError, 'gui.composer.error.orchestratorNeedsWish');
      expect(host.startedWishes, isEmpty);

      await chat.startOrchestrator(' 写文档 ');
      expect(host.startedWishes, ['写文档']);
      expect(chat.lastCommandError, isNull);
    });

    test('clearCommandError 清除内联错误', () async {
      final chat = createChat();
      await chat.executeSlashCommand('/nope');
      expect(chat.lastCommandError, isNotNull);
      chat.clearCommandError();
      expect(chat.lastCommandError, isNull);
    });
  });
}
