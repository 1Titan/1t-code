import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/ui/features/chat/message_tile.dart';
import 'package:one_t_code_gui/src/ui/features/chat/thinking_panel.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

import '../support/support.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  AppThemeMode themeMode = AppThemeMode.light,
  TextScaler textScaler = TextScaler.noScaling,
  bool disableAnimations = false,
  Size size = const Size(800, 700),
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
        child: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: child,
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('MessageTile', () {
    testWidgets('用户消息显示角色、文本、时间与附件数', (tester) async {
      final item = UserItem(
        text: '解释这段代码',
        images: const [ChatImage(mediaType: 'image/png', dataBase64: 'AA==')],
        at: DateTime(2026, 3, 4, 9, 30),
      );
      await _pump(tester, MessageTile(item: item, onRetry: () {}));

      expect(find.text('解释这段代码'), findsOneWidget);
      expect(find.text('gui.chat.role.user'), findsOneWidget);
      expect(find.text('gui.chat.attachmentCount'), findsOneWidget);
      expect(find.byTooltip('gui.chat.copyMessage'), findsOneWidget);
    });

    testWidgets('助手消息用 MarkdownView 渲染并显示流式光标', (tester) async {
      final item = AssistantItem(
        text: '## 标题\n\n- 第一项\n- 第二项',
        isStreaming: true,
      );
      await _pump(tester, MessageTile(item: item));

      expect(find.byType(MarkdownView), findsOneWidget);
      expect(find.text('标题'), findsOneWidget);
      expect(find.text('gui.chat.streaming'), findsOneWidget);
      expect(
        find.byKey(const Key('markdown-streaming-cursor')),
        findsOneWidget,
      );
    });

    testWidgets('用户气泡右对齐并使用 chatUserBubble 与 chatUserText 令牌', (tester) async {
      final item = UserItem(text: '短问题', at: DateTime(2026, 3, 4, 9, 30));
      await _pump(tester, MessageTile(item: item));

      final bubble = tester.widget<Container>(
        find
            .ancestor(of: find.text('短问题'), matching: find.byType(Container))
            .first,
      );
      final decoration = bubble.decoration! as BoxDecoration;
      expect(decoration.color, AppTokens.light.chatUserBubble);
      expect(
        decoration.borderRadius,
        const BorderRadius.only(
          topLeft: Radius.circular(14),
          topRight: Radius.circular(14),
          bottomLeft: Radius.circular(14),
          bottomRight: Radius.circular(4),
        ),
      );
      expect(decoration.border, isNull);
      expect(decoration.boxShadow, isNull);
      final bubbleText = tester.widget<Text>(find.text('短问题'));
      expect(bubbleText.style?.color, AppTokens.light.chatUserText);

      final tileRect = tester.getRect(find.byType(MessageTile));
      final bubbleRect = tester.getRect(find.byWidget(bubble));
      expect(bubbleRect.right, closeTo(tileRect.right, 0.5));
      expect(bubbleRect.left, greaterThan(tileRect.left + 40));
    });

    testWidgets('助手消息：24px 字标头像、1t-code 名称、正文直接铺画布无卡片', (tester) async {
      await _pump(tester, MessageTile(item: AssistantItem(text: '回复正文')));

      expect(find.text('1t-code'), findsOneWidget);
      final avatar = find
          .ancestor(of: find.text('1t'), matching: find.byType(Container))
          .first;
      expect(tester.getSize(avatar), const Size(24, 24));
      final avatarDecoration = tester.widget<Container>(avatar).decoration!;
      expect(
        (avatarDecoration as BoxDecoration).color,
        AppTokens.light.primarySubtle,
      );
      expect(avatarDecoration.borderRadius, BorderRadius.circular(6));

      // v3：助手正文不再使用 chatAssistantSurface 卡片/边框/阴影。
      expect(find.byType(SurfaceCard), findsNothing);
      for (final element
          in find
              .descendant(
                of: find.byType(MessageTile),
                matching: find.byType(Container),
              )
              .evaluate()) {
        final decoration = (element.widget as Container).decoration;
        if (decoration is BoxDecoration) {
          expect(decoration.color, isNot(AppTokens.light.chatAssistantSurface));
          expect(decoration.boxShadow, isNull);
          expect(decoration.border, isNull);
        }
      }
      expect(find.byType(MarkdownView), findsOneWidget);
    });

    testWidgets('助手正文列最大宽 660，超出画布时受限', (tester) async {
      await _pump(tester, MessageTile(item: AssistantItem(text: '回复正文')));
      final markdown = tester.getRect(find.byType(MarkdownView));
      expect(markdown.width, lessThanOrEqualTo(660));
    });

    testWidgets('D-01 ToolItem 在 MessageTile 中渲染 ToolCard 五状态', (tester) async {
      for (final status in ToolStatus.values) {
        await _pump(
          tester,
          MessageTile(
            item: ToolItem(
              id: 't1',
              name: 'Bash',
              summary: 'ls',
              status: status,
              output: 'ok',
            ),
          ),
        );
        expect(find.byType(ToolCard), findsOneWidget, reason: status.name);
        expect(
          find.text('gui.chat.tool.status.${status.name}'),
          findsOneWidget,
          reason: status.name,
        );
      }
    });

    testWidgets('提示条目按语气渲染图标与文本', (tester) async {
      for (final tone in InfoTone.values) {
        await _pump(
          tester,
          MessageTile(
            item: InfoItem(text: '提示-${tone.name}', tone: tone),
          ),
        );
        expect(find.text('提示-${tone.name}'), findsOneWidget);
        expect(find.text('gui.chat.role.info'), findsNothing);
      }
    });

    testWidgets('错误条目显示标题、信息与重试按钮并可点击', (tester) async {
      var retried = 0;
      await _pump(
        tester,
        MessageTile(
          item: ErrorItem(message: '网络连接失败，请检查网络后重试', canRetry: true),
          onRetry: () => retried++,
        ),
      );

      expect(find.text('gui.chat.error.title'), findsOneWidget);
      expect(find.text('网络连接失败，请检查网络后重试'), findsOneWidget);
      expect(find.text('gui.chat.error.retry'), findsOneWidget);
      // v3：错误条目无红卡，只用左侧 danger 竖线 + 行内文案。
      for (final element
          in find
              .descendant(
                of: find.byType(MessageTile),
                matching: find.byType(Container),
              )
              .evaluate()) {
        final decoration = (element.widget as Container).decoration;
        if (decoration is BoxDecoration) {
          expect(decoration.color, isNot(AppTokens.light.dangerSubtle));
          expect(decoration.boxShadow, isNull);
        }
      }
      expect(find.byIcon(Icons.error_outline), findsOneWidget);

      await tester.tap(find.byKey(const Key('chat-error-retry')));
      await tester.pump();
      expect(retried, 1);
    });

    testWidgets('错误条目不可重试时不显示按钮，运行中显示重试中', (tester) async {
      await _pump(
        tester,
        MessageTile(
          item: ErrorItem(message: '中断'),
          onRetry: () {},
        ),
      );
      expect(find.byKey(const Key('chat-error-retry')), findsNothing);

      await _pump(
        tester,
        MessageTile(
          item: ErrorItem(message: '中断', canRetry: true),
          isRunning: true,
          onRetry: () {},
        ),
      );
      expect(find.text('gui.chat.error.retrying'), findsWidgets);
      await tester.tap(find.byKey(const Key('chat-error-retry')));
      await tester.pump();
      expect(find.text('gui.chat.error.retrying'), findsWidgets);
    });

    testWidgets('复制按钮写入剪贴板并播报已复制', (tester) async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            calls.add(call);
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );

      await _pump(tester, MessageTile(item: AssistantItem(text: '可复制的回复')));
      await tester.tap(find.byTooltip('gui.chat.copyMessage'));
      await tester.pump();

      final setData = calls.firstWhere((c) => c.method == 'Clipboard.setData');
      expect((setData.arguments as Map)['text'], '可复制的回复');
      expect(
        tester.takeAnnouncements().map((a) => a.message),
        contains('gui.chat.copied'),
      );
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('亮/暗双主题与无溢出渲染', (tester) async {
      for (final mode in [AppThemeMode.light, AppThemeMode.dark]) {
        await _pump(
          tester,
          Column(
            children: [
              MessageTile(
                item: UserItem(text: '问题', at: DateTime(2026)),
                onRetry: () {},
              ),
              MessageTile(item: AssistantItem(text: '**回答**')),
              MessageTile(item: InfoItem(text: '提示')),
              MessageTile(
                item: ErrorItem(message: '错误', canRetry: true),
                onRetry: () {},
              ),
              ThinkingPanel(
                item: ThinkingItem(text: '思考内容', isStreaming: false),
              ),
              MessageTile(
                item: ToolItem(
                  id: 't1',
                  name: 'Bash',
                  summary: 'ls',
                  status: ToolStatus.running,
                  output: 'ok',
                ),
              ),
            ],
          ),
          themeMode: mode,
        );
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('200% 缩放与减少动画不溢出', (tester) async {
      await _pump(
        tester,
        Column(
          children: [
            MessageTile(
              item: UserItem(text: '很长的问题' * 10, at: DateTime(2026)),
            ),
            MessageTile(item: AssistantItem(text: '回答' * 50)),
            MessageTile(
              item: ErrorItem(message: '错误信息' * 10, canRetry: true),
              onRetry: () {},
            ),
            MessageTile(
              item: ToolItem(
                id: 't2',
                name: 'Write',
                summary: 'lib/a.dart',
                status: ToolStatus.error,
                output: '写入失败',
                input: const {'path': 'lib/a.dart'},
              ),
            ),
          ],
        ),
        textScaler: const TextScaler.linear(2.0),
        disableAnimations: true,
        size: const Size(600, 800),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('可访问性：文本对比度与有标签点击目标', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        Column(
          children: [
            MessageTile(
              item: UserItem(text: '用户问题', at: DateTime(2026)),
              onRetry: () {},
            ),
            MessageTile(item: AssistantItem(text: '助手回复', isStreaming: false)),
            MessageTile(item: InfoItem(text: '信息提示')),
            MessageTile(
              item: ErrorItem(message: '出错了，请重试', canRetry: true),
              onRetry: () {},
            ),
            ThinkingPanel(
              item: ThinkingItem(
                text: '思考过程',
                duration: const Duration(seconds: 2),
              ),
            ),
          ],
        ),
      );
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  });
}
