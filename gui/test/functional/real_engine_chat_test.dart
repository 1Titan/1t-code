/// 真实引擎（OneTEngineGateway + 根包 Engine + 脚本化 MockProvider）驱动的
/// 对话主流程 widget 集成测试：首次配置、流式回复、停止取消、多轮顺序与错误重试。
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code/one_t_code.dart'
    hide
        TranscriptModel,
        ToolItem,
        toolSummary,
        UserItem,
        AssistantItem,
        InfoItem;
import 'package:one_t_code_gui/src/app.dart';
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/infrastructure/engine_gateway.dart';

import 'flow_support.dart';

/// 限定在对话列表内查找文本：侧栏会话标题与顶栏标题也会显示首条用户消息。
Finder _inChat(Finder finder) =>
    find.descendant(of: find.byKey(const Key('chat-list')), matching: finder);

/// 按 Semantics 标签查找节点（消息条目的角色语义与输入区按钮标签）。
Finder _semanticLabel(String label) => find.byWidgetPredicate(
  (widget) => widget is Semantics && widget.properties.label == label,
);

/// 输入区发送/停止按钮当前的无障碍标签。
String _composerActionLabel(WidgetTester tester) => tester
    .widget<Semantics>(find.byKey(const Key('composer-send')))
    .properties
    .label!;

void main() {
  testWidgets('真实网关：无配置时按环境变量决定是否进入首次引导', (tester) async {
    final harness = await createHarness(tester);
    addTearDown(harness.dispose);
    final provider = ScriptedMockProvider([const MockTurn(text: '你好')]);
    final gateway = OneTEngineGateway(cwd: harness.cwd, mock: provider);
    final controller = AppController(gateway: gateway, cwd: harness.cwd);
    await tester.pumpWidget(OneTApp(controller: controller));
    await waitForBoot(tester, controller);

    if (hasEnvApiKey) {
      // 宿主环境已配置 API Key 环境变量：真实网关按设计跳过引导。
      expect(controller.needsOnboarding, isFalse);
      expect(controller.binding, isNotNull);
      expect(find.byKey(const Key('composer-input')), findsOneWidget);
    } else {
      expect(controller.needsOnboarding, isTrue);
      expect(find.byKey(const Key('onboarding-next')), findsOneWidget);
      expect(find.byKey(const Key('composer-input')), findsNothing);
    }
    await disposeController(tester, controller);
  });

  testWidgets('首次配置：完成 Mock 向导后进入对话空状态并可发送首条消息', (tester) async {
    final harness = await createHarness(tester);
    addTearDown(harness.dispose);
    final provider = ScriptedMockProvider([
      const MockTurn(text: '向导完成后的第一条回复'),
    ]);
    final handle = await pumpRealApp(
      tester,
      harness,
      provider,
      forceOnboarding: true,
      saveMockSettings: false,
    );
    final controller = handle.controller;

    expect(controller.needsOnboarding, isTrue);
    expect(find.byKey(const Key('onboarding-next')), findsOneWidget);

    // 选择 Mock 提供方 → 默认模型 → 无需 API Key → 完成。
    await tester.tap(find.byKey(const ValueKey('onboarding-provider-mock')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();
    final modelField = tester.widget<TextField>(
      find.byKey(const Key('onboarding-model')),
    );
    expect(modelField.controller?.text, 'mock-1');
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('onboarding-api-key')), findsNothing);
    await tester.tap(find.byKey(const Key('onboarding-finish')));
    await tester.pump();

    await pumpUntil(
      tester,
      () =>
          !controller.needsOnboarding &&
          controller.nav == AppNav.chat &&
          controller.binding != null &&
          !controller.sessions.isLoading &&
          controller.sessions.items.isNotEmpty,
      description: 'onboarding completed and session opened',
    );
    await tester.pumpAndSettle();

    // 已进入对话空状态。
    expect(controller.bootError, isNull);
    expect(controller.chat.isAttached, isTrue);
    expect(controller.chat.items, isEmpty);
    expect(find.byKey(const Key('composer-input')), findsOneWidget);
    expect(find.text(I18n.t('gui.chat.empty.title')), findsWidgets);

    // 配置已持久化到隔离数据目录。
    final loaded = await tester.runAsync(() => Settings.load(harness.cwd));
    expect(loaded!.provider, 'mock');
    expect(loaded.effectiveModel, 'mock-1');

    // 空状态下可直接发送首条消息并收到真实引擎回复。
    await typeAndSend(tester, '你好');
    await waitForAssistant(tester, controller, '向导完成后的第一条回复');
    expect(_inChat(find.text('你好')), findsOneWidget);
    expect(_inChat(find.text('向导完成后的第一条回复')), findsOneWidget);

    await handle.dispose(tester);
  });

  testWidgets('输入回车后真实引擎流式渲染：先出现中间态，再定稿最终回复', (tester) async {
    final harness = await createHarness(tester);
    addTearDown(harness.dispose);
    const reply = '第一段流式回复内容，用于验证中间状态。\n\n第二段最终回复内容。';
    final provider = ScriptedMockProvider([
      const MockTurn(text: reply),
    ], chunkSize: 8);
    final gate = Completer<void>();
    provider.pauseAfterFirstChunk = gate;
    final handle = await pumpRealApp(tester, harness, provider);
    final controller = handle.controller;

    expect(controller.chat.items, isEmpty);
    expect(find.byKey(const Key('composer-input')), findsOneWidget);

    await typeAndSend(tester, '你好，请介绍一下自己');
    // 首个分片：8 个字符，流式中间状态。
    await pumpUntil(
      tester,
      () =>
          controller.chat.items.any(
            (item) => item is UserItem && item.text == '你好，请介绍一下自己',
          ) &&
          controller.chat.items.any(
            (item) =>
                item is AssistantItem &&
                item.isStreaming &&
                item.text == '第一段流式回复内',
          ) &&
          controller.chat.isRunning,
      description: 'streaming intermediate state',
    );

    expect(controller.chat.isRunning, isTrue);
    expect(_inChat(find.text('你好，请介绍一下自己')), findsOneWidget);
    expect(_inChat(find.text('第一段流式回复内')), findsOneWidget);
    expect(_inChat(find.text('第二段最终回复内容。')), findsNothing);
    expect(find.text(I18n.t('gui.chat.role.user')), findsOneWidget);
    expect(_inChat(find.text('1t-code')), findsOneWidget);
    expect(_semanticLabel(I18n.t('gui.chat.role.assistant')), findsOneWidget);
    expect(find.byKey(const Key('markdown-streaming-cursor')), findsOneWidget);
    // 消息头与顶部栏都显示流式进行中。
    expect(find.text(I18n.t('gui.chat.streaming')), findsWidgets);
    // 运行中输入按钮切换为停止（标签仅在语义与提示中，不显示可见文本）。
    expect(_composerActionLabel(tester), I18n.t('gui.composer.stop'));
    expect(find.byKey(const Key('composer-send')), findsOneWidget);

    // 放行剩余分片，回复定稿。
    gate.complete();
    await waitForAssistant(tester, controller, reply);

    expect(controller.chat.isRunning, isFalse);
    expect(controller.chat.items.length, 2);
    expect(transcriptSummary(controller), [
      'user:你好，请介绍一下自己',
      'assistant:$reply',
    ]);
    expect(
      _inChat(find.text('第一段流式回复内容，用于验证中间状态。')),
      findsOneWidget,
    );
    expect(_inChat(find.text('第二段最终回复内容。')), findsOneWidget);
    expect(find.byKey(const Key('markdown-streaming-cursor')), findsNothing);
    expect(find.text(I18n.t('gui.chat.streaming')), findsNothing);
    expect(_composerActionLabel(tester), I18n.t('gui.composer.send'));
    expect(find.byKey(const Key('stop-btn')), findsNothing);

    // 真实引擎向 MockProvider 发出的请求内容正确。
    expect(provider.dialogueRequests, hasLength(1));
    final request = provider.dialogueRequests.single;
    expect(request.model, 'mock-1');
    expect(
      request.messages
          .where((m) => m.role == Role.user)
          .map((m) => m.plainText),
      contains('你好，请介绍一下自己'),
    );
    expect(controller.chat.usage.inputTokens, 100);
    expect(controller.chat.usage.outputTokens, 50);

    await handle.dispose(tester);
  });

  testWidgets('运行中点击停止取消回合，状态回到空闲并可再次发送', (tester) async {
    final harness = await createHarness(tester);
    addTearDown(harness.dispose);
    const cancelledReply = '这一段回复会在中途被取消，之后不应继续出现。';
    final provider = ScriptedMockProvider([
      const MockTurn(text: cancelledReply),
      const MockTurn(text: '取消后的第二轮正常回复。'),
    ], chunkSize: 10);
    final gate = Completer<void>();
    provider.pauseAfterFirstChunk = gate;
    final handle = await pumpRealApp(tester, harness, provider);
    final controller = handle.controller;

    await typeAndSend(tester, '开始一个会被停止的任务');
    await pumpUntil(
      tester,
      () =>
          controller.chat.isRunning &&
          controller.chat.items.any(
            (item) =>
                item is AssistantItem &&
                item.isStreaming &&
                item.text.isNotEmpty,
          ),
      description: 'running with partial output',
    );
    expect(_composerActionLabel(tester), I18n.t('gui.composer.stop'));

    // 运行中点击 Composer 的停止按钮（取消当前回合）。
    await tester.tap(find.byKey(const Key('composer-send')));
    await tester.pump();
    gate.complete();

    await pumpUntil(
      tester,
      () =>
          !controller.chat.isRunning &&
          controller.chat.items.any(
            (item) => item is InfoItem && item.text == '已取消当前任务',
          ),
      description: 'cancelled and idle',
    );
    await tester.pumpAndSettle();

    // 已回到空闲：显示取消提示，助手消息被截断且不再接收后续分片。
    final assistants = controller.chat.items
        .whereType<AssistantItem>()
        .toList();
    expect(assistants, hasLength(1));
    expect(assistants.single.isStreaming, isFalse);
    expect(assistants.single.text, isNotEmpty);
    expect(assistants.single.text.length, lessThan(cancelledReply.length));
    expect(assistants.single.text, isNot(contains('之后不应继续出现')));
    expect(find.text('已取消当前任务'), findsOneWidget);
    expect(_composerActionLabel(tester), I18n.t('gui.composer.send'));
    expect(find.byKey(const Key('stop-btn')), findsNothing);
    expect(find.byKey(const Key('markdown-streaming-cursor')), findsNothing);

    // 取消后可继续发送新消息并正常完成。
    await typeAndSend(tester, '取消后的新消息');
    await waitForAssistant(tester, controller, '取消后的第二轮正常回复。');
    expect(controller.chat.isRunning, isFalse);
    expect(
      transcriptSummary(controller).where((line) => line.startsWith('user:')),
      ['user:开始一个会被停止的任务', 'user:取消后的新消息'],
    );
    expect(provider.dialogueRequests, hasLength(2));
    expect(find.text('取消后的第二轮正常回复。'), findsOneWidget);

    await handle.dispose(tester);
  });

  testWidgets('连续两轮消息按顺序渲染，第二轮请求携带首轮上下文', (tester) async {
    final harness = await createHarness(tester);
    addTearDown(harness.dispose);
    final provider = ScriptedMockProvider([
      const MockTurn(text: '第一轮回复'),
      const MockTurn(text: '第二轮回复'),
    ]);
    final handle = await pumpRealApp(tester, harness, provider);
    final controller = handle.controller;

    await typeAndSend(tester, '第一问');
    await waitForAssistant(tester, controller, '第一轮回复');
    await typeAndSend(tester, '第二问');
    await waitForAssistant(tester, controller, '第二轮回复');

    expect(transcriptSummary(controller), [
      'user:第一问',
      'assistant:第一轮回复',
      'user:第二问',
      'assistant:第二轮回复',
    ]);
    expect(_inChat(find.text('第一问')), findsOneWidget);
    expect(_inChat(find.text('第一轮回复')), findsOneWidget);
    expect(_inChat(find.text('第二问')), findsOneWidget);
    expect(_inChat(find.text('第二轮回复')), findsOneWidget);
    expect(controller.chat.isRunning, isFalse);

    // 脚本按轮次消费，第二次请求带上了首轮用户与助手消息。
    expect(provider.dialogueRequests, hasLength(2));
    final second = provider.dialogueRequests[1];
    expect(
      second.messages.where((m) => m.role == Role.user).map((m) => m.plainText),
      ['第一问', '第二问'],
    );
    expect(
      second.messages
          .where((m) => m.role == Role.assistant)
          .map((m) => m.plainText),
      contains('第一轮回复'),
    );

    // 会话事件已持久化到隔离数据目录。
    final sessionId = controller.chat.sessionId!;
    final events = await tester.runAsync(
      () async => (await SessionStore.open(sessionId)).loadEvents(),
    );
    final userTexts = events!
        .where((e) => e.type == EventTypes.userMessage)
        .map((e) => e.data['text'])
        .toList();
    expect(userTexts, ['第一问', '第二问']);
    expect(
      events.where((e) => e.type == EventTypes.assistantMessage),
      hasLength(2),
    );
    expect(
      events.where((e) => e.type == EventTypes.turnCompleted),
      hasLength(2),
    );

    await handle.dispose(tester);
  });

  testWidgets('Mock 抛出 ProviderError 时显示错误条目，可点击重试并恢复', (tester) async {
    final harness = await createHarness(tester);
    addTearDown(harness.dispose);
    final provider = ScriptedMockProvider([
      const MockTurn(error: ProviderError('模型服务暂时不可用', status: 500)),
      const MockTurn(text: '重试成功回复'),
    ]);
    final handle = await pumpRealApp(tester, harness, provider);
    final controller = handle.controller;

    await typeAndSend(tester, '触发一次模型错误');
    await pumpUntil(
      tester,
      () => controller.chat.items.any((item) => item is ErrorItem),
      description: 'error item shown',
    );
    await tester.pumpAndSettle();

    // 错误条目不崩溃：展示标题、可读消息与重试按钮。
    expect(controller.chat.isRunning, isFalse);
    expect(controller.chat.lastCommandError, isNull);
    final error = controller.chat.items.whereType<ErrorItem>().single;
    expect(error.message, '模型服务错误（500）：模型服务暂时不可用');
    expect(error.canRetry, isTrue);
    expect(find.text(I18n.t('gui.chat.error.title')), findsOneWidget);
    expect(find.text('模型服务错误（500）：模型服务暂时不可用'), findsOneWidget);
    expect(find.byKey(const Key('chat-error-retry')), findsOneWidget);
    expect(find.text(I18n.t('gui.chat.error.retry')), findsOneWidget);
    expect(_inChat(find.text('触发一次模型错误')), findsOneWidget);
    expect(_composerActionLabel(tester), I18n.t('gui.composer.send'));

    // 点击重试重新提交最近一条用户消息，第二次脚本成功返回。
    await tester.tap(find.byKey(const Key('chat-error-retry')));
    await tester.pump();
    await waitForAssistant(tester, controller, '重试成功回复');

    expect(controller.chat.isRunning, isFalse);
    expect(find.text('重试成功回复'), findsOneWidget);
    expect(provider.dialogueRequests, hasLength(2));
    expect(transcriptSummary(controller).sublist(0, 2), [
      'user:触发一次模型错误',
      'error:模型服务错误（500）：模型服务暂时不可用',
    ]);
    expect(transcriptSummary(controller).last, 'assistant:重试成功回复');

    await handle.dispose(tester);
  });
}
