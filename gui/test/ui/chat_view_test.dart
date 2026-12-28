import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/ui/features/chat/chat_view.dart';
import 'package:one_t_code_gui/src/ui/features/chat/thinking_panel.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

import '../support/support.dart';

Future<void> _pumpView(
  WidgetTester tester,
  ChatView view, {
  AppThemeMode themeMode = AppThemeMode.light,
  TextScaler textScaler = TextScaler.noScaling,
  bool disableAnimations = false,
  Size size = const Size(800, 600),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await pumpApp(
    tester,
    themeMode: themeMode,
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: textScaler,
          disableAnimations: disableAnimations,
        ),
        child: Scaffold(body: view),
      ),
    ),
  );
}

({ChatController chat, FakeEngineBinding binding}) _createChat() {
  final binding = FakeEngineBinding();
  final chat = ChatController(binding: binding, host: FakeChatHost());
  addTearDown(chat.dispose);
  return (chat: chat, binding: binding);
}

ScrollController _scrollOf(WidgetTester tester) =>
    tester.widget<ListView>(find.byKey(const Key('chat-list'))).controller!;

Future<void> _emitMany(
  WidgetTester tester,
  FakeEngineBinding binding,
  int count,
) async {
  for (var i = 0; i < count; i++) {
    binding.emit(EventFixtures.userMessage('消息 $i', seq: i));
  }
  await tester.pump();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('空状态为行式建议列表（无卡片），点击回填 composer', (tester) async {
    final c = _createChat();
    final suggestions = <String>[];
    await _pumpView(
      tester,
      ChatView(controller: c.chat, onSuggestion: suggestions.add),
    );

    expect(find.text('gui.chat.empty.title'), findsWidgets);
    expect(find.text('gui.chat.empty.body'), findsOneWidget);
    expect(find.byType(ActionChip), findsNothing);
    // v3：去掉 2×2 卡片与 60px 圆底大图标。
    expect(find.byType(SurfaceCard), findsNothing);
    expect(find.byType(CircleAvatar), findsNothing);
    final title = tester.widget<Text>(find.text('gui.chat.empty.title').first);
    expect(title.style?.fontSize, 24);
    expect(title.style?.fontWeight, FontWeight.w600);
    for (var i = 1; i <= 4; i++) {
      expect(find.text('gui.chat.empty.chip$i'), findsOneWidget);
      final row = find.byKey(Key('chat-suggestion-$i'));
      expect(row, findsOneWidget);
      expect(tester.getSize(row).height, greaterThanOrEqualTo(40));
    }
    expect(
      find.descendant(
        of: find.byType(ChatView),
        matching: find.byType(FocusableAction),
      ),
      findsNWidgets(4),
    );
    expect(find.text('↵'), findsNWidgets(4));

    await tester.tap(find.byKey(const Key('chat-suggestion-2')));
    await tester.pump();
    expect(suggestions, ['gui.chat.empty.chip2']);
    await tester.tap(find.text('gui.chat.empty.chip4'));
    await tester.pump();
    expect(suggestions, ['gui.chat.empty.chip2', 'gui.chat.empty.chip4']);
  });

  testWidgets('助手消息直接铺画布：无 SurfaceCard、无 chatAssistantSurface', (tester) async {
    final c = _createChat();
    await _pumpView(tester, ChatView(controller: c.chat));
    c.binding.emitAll([
      EventFixtures.userMessage('问题', seq: 1),
      EventFixtures.assistantDelta('## 回答\n\n正文段落。', seq: 2),
    ]);
    await tester.pump();
    await tester.pump();

    expect(find.byType(SurfaceCard), findsNothing);
    for (final element
        in find
            .descendant(
              of: find.byKey(const Key('chat-list')),
              matching: find.byType(Container),
            )
            .evaluate()) {
      final decoration = (element.widget as Container).decoration;
      if (decoration is BoxDecoration) {
        expect(decoration.color, isNot(AppTokens.light.chatAssistantSurface));
      }
    }
    final markdown = tester.getRect(find.byType(MarkdownView));
    expect(markdown.width, lessThanOrEqualTo(660));
  });

  testWidgets('D-01 ChatView 渲染 ToolCard：流式占位、运行、进度与完成', (tester) async {
    final c = _createChat();
    await _pumpView(tester, ChatView(controller: c.chat));
    c.binding.emit(EventFixtures.turnStarted(seq: 1));
    c.binding.emit(EventFixtures.toolInputDelta('{"command":"ls"}', seq: 2));
    await tester.pump();

    expect(find.byType(ToolCard), findsOneWidget);
    expect(find.textContaining('Bash'), findsOneWidget);
    expect(find.text('gui.chat.tool.status.pending'), findsOneWidget);

    c.binding.emit(
      EventFixtures.toolCall('t1', 'Bash', {'command': 'ls'}, seq: 3),
    );
    c.binding.emit(EventFixtures.toolProgress('t1', 1, 3, seq: 4));
    await tester.pump();
    expect(find.text('gui.chat.tool.status.running'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(ToolCard),
        matching: find.byType(FocusableAction),
      ),
    );
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    c.binding.emit(EventFixtures.toolResult('t1', content: 'ok', seq: 5));
    await tester.pump();
    expect(find.byType(ToolCard), findsOneWidget);
    expect(find.text('gui.chat.tool.status.success'), findsOneWidget);
  });

  testWidgets('有内容时渲染 user/assistant/info/error 与思考面板', (tester) async {
    final c = _createChat();
    final retried = <String>[];
    await _pumpView(
      tester,
      ChatView(controller: c.chat, onRetry: () => retried.add('retry')),
    );
    c.binding.emitAll([
      EventFixtures.userMessage('你好', seq: 1),
      EventFixtures.thinkingDelta('先想想', seq: 2),
    ]);
    await tester.pump();
    await tester.pump();
    expect(find.text('你好'), findsOneWidget);
    expect(find.text('先想想'), findsOneWidget);

    c.binding.emitAll([
      EventFixtures.assistantDelta('## 回答\n\n内容', seq: 3),
      EventFixtures.info('后台任务完成', seq: 4),
    ]);
    await tester.pump();
    await tester.pump();

    expect(find.byType(ThinkingPanel), findsOneWidget);
    expect(find.text('回答'), findsOneWidget);
    expect(find.text('后台任务完成'), findsOneWidget);
    expect(find.byKey(const Key('markdown-streaming-cursor')), findsWidgets);
  });

  testWidgets('错误条目重试调用 onRetry 或 controller.retry', (tester) async {
    final c = _createChat();
    await _pumpView(tester, ChatView(controller: c.chat));
    c.binding.emit(EventFixtures.userMessage('请回答', seq: 1));
    c.binding.emit(EventFixtures.error('网络中断', seq: 2));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('网络中断'), findsOneWidget);
    await tester.tap(find.byKey(const Key('chat-error-retry')));
    await tester.pump();
    expect(c.binding.submitted, contains('请回答'));
  });

  testWidgets('上滚超过阈值停止贴底并显示跳到最新，点击回底', (tester) async {
    final c = _createChat();
    await _pumpView(tester, ChatView(controller: c.chat));
    await _emitMany(tester, c.binding, 30);
    final scroll = _scrollOf(tester);
    expect(scroll.position.pixels, scroll.position.maxScrollExtent);
    expect(find.byKey(const Key('chat-jump-to-latest')), findsNothing);

    await tester.drag(find.byKey(const Key('chat-list')), const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('chat-jump-to-latest')), findsOneWidget);
    final upOffset = scroll.position.pixels;
    expect(upOffset, lessThan(scroll.position.maxScrollExtent));

    c.binding.emit(EventFixtures.userMessage('新消息', seq: 99));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, closeTo(upOffset, 1));
    expect(find.byKey(const Key('chat-jump-to-latest')), findsOneWidget);

    await tester.tap(find.byKey(const Key('chat-jump-to-latest')));
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, closeTo(scroll.position.maxScrollExtent, 1));
    expect(find.byKey(const Key('chat-jump-to-latest')), findsNothing);
  });

  testWidgets('流式增量在贴底时自动跟随', (tester) async {
    final c = _createChat();
    await _pumpView(tester, ChatView(controller: c.chat));
    await _emitMany(tester, c.binding, 20);
    c.binding.emit(EventFixtures.assistantDelta('增量', seq: 50));
    await tester.pump();
    await tester.pumpAndSettle();
    final scroll = _scrollOf(tester);
    expect(scroll.position.pixels, closeTo(scroll.position.maxScrollExtent, 1));
    expect(find.byKey(const Key('chat-jump-to-latest')), findsNothing);
  });

  testWidgets('键盘 Home/End/PageUp/PageDown 滚动', (tester) async {
    final c = _createChat();
    await _pumpView(tester, ChatView(controller: c.chat));
    await _emitMany(tester, c.binding, 30);
    final scroll = _scrollOf(tester);
    final focus = tester.widget<Focus>(
      find.byKey(const Key('chat-view-focus')),
    );
    focus.focusNode!.requestFocus();
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, 0);
    expect(find.byKey(const Key('chat-jump-to-latest')), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, greaterThan(0));

    final beforePageUp = scroll.position.pixels;
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, lessThan(beforePageUp));

    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, closeTo(scroll.position.maxScrollExtent, 1));
    expect(find.byKey(const Key('chat-jump-to-latest')), findsNothing);
  });

  testWidgets('运行结束播报助手回复完成', (tester) async {
    final c = _createChat();
    await _pumpView(tester, ChatView(controller: c.chat));
    c.binding.emit(EventFixtures.userMessage('问题', seq: 1));
    c.binding.emit(EventFixtures.turnStarted(seq: 2));
    await tester.pump();
    expect(c.chat.isRunning, isTrue);
    tester.takeAnnouncements();

    c.binding.emit(EventFixtures.turnCompleted(seq: 3));
    await tester.pump();
    expect(
      tester.takeAnnouncements().map((a) => a.message),
      contains('gui.chat.assistantDone'),
    );
  });

  testWidgets('亮/暗双主题、200% 缩放与减少动画不溢出', (tester) async {
    for (final mode in [AppThemeMode.light, AppThemeMode.dark]) {
      final c = _createChat();
      await _pumpView(
        tester,
        ChatView(controller: c.chat),
        themeMode: mode,
        textScaler: const TextScaler.linear(2.0),
        disableAnimations: true,
        size: const Size(600, 800),
      );
      c.binding.emitAll([
        EventFixtures.userMessage('用户消息内容较长' * 3, seq: 1),
        EventFixtures.thinkingDelta('思考过程', seq: 2),
        EventFixtures.assistantDelta('助手回复内容' * 5, seq: 3),
        EventFixtures.toolCall(
          't1',
          'Write',
          {'path': 'lib/a.dart'},
          diff: {'oldText': 'a', 'newText': 'b', 'isNewFile': true},
          seq: 4,
        ),
        EventFixtures.toolProgress('t1', 2, 5, seq: 5),
        EventFixtures.info('提示信息', seq: 6),
        EventFixtures.error('错误信息', seq: 7),
      ]);
      await tester.pump();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('可访问性：文本对比度与有标签点击目标达标', (tester) async {
    final handle = tester.ensureSemantics();
    final c = _createChat();
    await _pumpView(tester, ChatView(controller: c.chat, onRetry: () {}));
    c.binding.emitAll([
      EventFixtures.userMessage('用户问题', seq: 1),
      EventFixtures.thinkingDelta('思考', seq: 2),
      EventFixtures.assistantDelta('助手回复', seq: 3),
      EventFixtures.toolCall('t1', 'Bash', {'command': 'ls'}, seq: 4),
      EventFixtures.toolResult('t1', content: 'ok', seq: 5),
      EventFixtures.info('提示', seq: 6),
      EventFixtures.error('出错了', seq: 7),
    ]);
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('gui.chat.transcriptLabel'), findsWidgets);
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}
