/// 真实引擎（OneTEngineGateway + 根包 SessionStore + 脚本化 MockProvider）驱动的
/// 会话持久化与多会话流程测试：新建确认、历史会话列表、切换重放、重启恢复与 fork。
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code/one_t_code.dart'
    hide
        TranscriptModel,
        ToolItem,
        toolSummary,
        UserItem,
        AssistantItem,
        InfoItem;

import 'flow_support.dart';

void main() {
  testWidgets('新建会话需确认，会话列表出现历史会话，切换后 transcript 重放正确', (tester) async {
    final harness = await createHarness(tester);
    addTearDown(harness.dispose);
    final provider = ScriptedMockProvider([
      const MockTurn(text: '会话一回复'),
      const MockTurn(text: '会话二回复'),
    ]);
    final handle = await pumpRealApp(tester, harness, provider);
    final controller = handle.controller;

    await typeAndSend(tester, '会话一问题');
    await waitForAssistant(tester, controller, '会话一回复');
    final sessionId1 = controller.chat.sessionId!;
    expect(sessionId1, isNotEmpty);

    // 新建会话前弹出确认对话框，取消不改变当前会话。
    await tester.tap(find.byKey(const Key('new-session-btn')));
    await tester.pumpAndSettle();
    expect(find.text(I18n.t('gui.confirm.newSession.title')), findsOneWidget);
    expect(find.text(I18n.t('gui.confirm.newSession.action')), findsOneWidget);
    await tester.tap(find.text(I18n.t('gui.shared.cancel')));
    await tester.pumpAndSettle();
    expect(find.text(I18n.t('gui.confirm.newSession.title')), findsNothing);
    expect(controller.chat.sessionId, sessionId1);
    expect(controller.chat.items, hasLength(2));

    // 再次新建并确认：进入新的空白会话。
    await tester.tap(find.byKey(const Key('new-session-btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(I18n.t('gui.confirm.newSession.action')));
    await tester.pump();
    await pumpUntil(
      tester,
      () =>
          !controller.sessions.isSwitching &&
          controller.chat.sessionId != sessionId1 &&
          controller.chat.items.isEmpty &&
          controller.sessions.items.length >= 2 &&
          controller.sessions.items.any(
            (item) => item.sessionId == sessionId1 && item.title == '会话一问题',
          ),
      description: 'new empty session opened and sessions refreshed',
    );
    await tester.pumpAndSettle();

    final sessionId2 = controller.chat.sessionId!;
    expect(sessionId2, isNotEmpty);
    expect(sessionId2, isNot(sessionId1));
    expect(controller.chat.items, isEmpty);
    expect(find.text(I18n.t('gui.chat.empty.title')), findsWidgets);

    // 会话列表已刷新并出现历史会话（标题取首条用户消息）。
    expect(
      controller.sessions.items.map((item) => item.sessionId),
      containsAll([sessionId1, sessionId2]),
    );
    final historyItem = controller.sessions.items.firstWhere(
      (item) => item.sessionId == sessionId1,
    );
    expect(historyItem.title, '会话一问题');
    expect(find.byKey(Key('session-item-$sessionId1')), findsOneWidget);
    expect(find.text('会话一问题'), findsOneWidget);

    // 在第二个会话里继续一轮。
    await typeAndSend(tester, '会话二问题');
    await waitForAssistant(tester, controller, '会话二回复');
    expect(controller.chat.items, hasLength(2));

    // 从侧栏切回历史会话：无需确认，transcript 按持久化事件重放。
    await tester.tap(find.byKey(Key('session-item-$sessionId1')));
    await tester.pump();
    await pumpUntil(
      tester,
      () =>
          !controller.sessions.isSwitching &&
          controller.chat.sessionId == sessionId1 &&
          controller.chat.items.any((item) => item is AssistantItem) &&
          !controller.chat.isRunning,
      description: 'switched back to session 1',
    );
    await tester.pumpAndSettle();

    expect(transcriptSummary(controller), ['user:会话一问题', 'assistant:会话一回复']);
    expect(find.text('会话一回复'), findsOneWidget);
    // 第二个会话的回复不应出现在当前 transcript。
    expect(find.text('会话二回复'), findsNothing);
    // 重新打开同一会话后仍带完整历史事件。
    expect(
      controller.binding!.history.map((event) => event.type),
      containsAll([EventTypes.userMessage, EventTypes.assistantMessage]),
    );

    await handle.dispose(tester);
  });

  testWidgets('重启应用后历史会话仍在列表中，恢复后可重放并继续对话', (tester) async {
    final harness = await createHarness(tester);
    addTearDown(harness.dispose);
    final provider = ScriptedMockProvider([const MockTurn(text: '持久化后的回复')]);
    final first = await pumpRealApp(tester, harness, provider);
    await typeAndSend(tester, '持久化测试消息');
    await waitForAssistant(tester, first.controller, '持久化后的回复');
    final sessionId1 = first.controller.chat.sessionId!;
    await first.dispose(tester);

    // 模拟重启：全新网关/控制器/会话，同一隔离数据目录与工作目录。
    final restartedProvider = ScriptedMockProvider([
      const MockTurn(text: '重启后继续的回复'),
    ]);
    final second = await pumpRealApp(
      tester,
      harness,
      restartedProvider,
      saveMockSettings: false,
    );
    final controller = second.controller;
    expect(controller.chat.sessionId, isNot(sessionId1));

    // 侧栏会话列表包含上次会话及其标题。
    expect(
      controller.sessions.items.map((item) => item.sessionId),
      contains(sessionId1),
    );
    expect(find.byKey(Key('session-item-$sessionId1')), findsOneWidget);

    // 点击恢复历史会话：transcript 重放上次的用户与助手消息。
    await tester.tap(find.byKey(Key('session-item-$sessionId1')));
    await tester.pump();
    await pumpUntil(
      tester,
      () =>
          !controller.sessions.isSwitching &&
          controller.chat.sessionId == sessionId1 &&
          controller.chat.items.length == 2 &&
          !controller.chat.isRunning,
      description: 'restored persisted session',
    );
    await tester.pumpAndSettle();
    expect(transcriptSummary(controller), [
      'user:持久化测试消息',
      'assistant:持久化后的回复',
    ]);
    expect(find.text('持久化后的回复'), findsOneWidget);

    // 恢复后可继续对话：真实引擎把历史消息一并带上。
    await typeAndSend(tester, '重启后继续');
    await waitForAssistant(tester, controller, '重启后继续的回复');
    expect(restartedProvider.dialogueRequests, hasLength(1));
    expect(
      restartedProvider.dialogueRequests.single.messages
          .where((m) => m.role == Role.user)
          .map((m) => m.plainText),
      ['持久化测试消息', '重启后继续'],
    );
    expect(
      restartedProvider.dialogueRequests.single.messages
          .where((m) => m.role == Role.assistant)
          .map((m) => m.plainText),
      contains('持久化后的回复'),
    );

    await second.dispose(tester);
  });

  testWidgets('从会话选择器 fork 当前会话：复制历史为新会话且与原会话相互独立', (tester) async {
    final harness = await createHarness(tester);
    addTearDown(harness.dispose);
    final provider = ScriptedMockProvider([
      const MockTurn(text: '分叉前的回复'),
      const MockTurn(text: '分叉后的新回复'),
    ]);
    final handle = await pumpRealApp(tester, harness, provider);
    final controller = handle.controller;

    await typeAndSend(tester, '分叉前的问题');
    await waitForAssistant(tester, controller, '分叉前的回复');
    final sourceId = controller.chat.sessionId!;

    // 打开“全部会话”选择器（ResumePickerDialog），点击当前会话的分叉按钮。
    await tester.tap(find.byKey(const Key('all-sessions-btn')));
    await tester.pumpAndSettle();
    expect(find.text(I18n.t('gui.dialog.resume.title')), findsOneWidget);
    final forkButton = find.byKey(ValueKey('session-fork-$sourceId'));
    await pumpUntil(
      tester,
      () => forkButton.evaluate().isNotEmpty,
      description: 'fork button for current session',
    );
    await tester.tap(forkButton);
    await tester.pump();

    await pumpUntil(
      tester,
      () =>
          !controller.sessions.isSwitching &&
          controller.chat.sessionId != null &&
          controller.chat.sessionId != sourceId &&
          controller.chat.items.length == 2 &&
          !controller.chat.isRunning &&
          find.text(I18n.t('gui.dialog.resume.title')).evaluate().isEmpty,
      description: 'forked session opened and picker closed',
    );
    await tester.pumpAndSettle();
    final forkedId = controller.chat.sessionId!;

    // 选择器已关闭，新会话重放被复制的历史。
    expect(find.text(I18n.t('gui.dialog.resume.title')), findsNothing);
    expect(transcriptSummary(controller), ['user:分叉前的问题', 'assistant:分叉前的回复']);
    expect(find.text('分叉前的回复'), findsOneWidget);
    expect(
      controller.sessions.items.map((item) => item.sessionId),
      containsAll([sourceId, forkedId]),
    );

    // 磁盘上 fork 会话带有 session_forked 事件。
    final forkedEvents = await tester.runAsync(
      () async => (await SessionStore.open(forkedId)).loadEvents(),
    );
    expect(
      forkedEvents!.any((event) => event.type == EventTypes.sessionForked),
      isTrue,
    );

    // 在 fork 会话里继续对话，不影响原会话。
    await typeAndSend(tester, '分叉后的新问题');
    await waitForAssistant(tester, controller, '分叉后的新回复');
    expect(transcriptSummary(controller), [
      'user:分叉前的问题',
      'assistant:分叉前的回复',
      'user:分叉后的新问题',
      'assistant:分叉后的新回复',
    ]);
    final sourceEvents = await tester.runAsync(
      () async => (await SessionStore.open(sourceId)).loadEvents(),
    );
    expect(
      sourceEvents!
          .where((event) => event.type == EventTypes.userMessage)
          .map((event) => event.data['text']),
      ['分叉前的问题'],
    );

    await handle.dispose(tester);
  });
}
