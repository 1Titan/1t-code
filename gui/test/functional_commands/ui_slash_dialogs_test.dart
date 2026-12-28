/// 斜杠命令 → 外壳弹层 → InfoDialog / 确认弹层 / 自定义命令 / 错误提示 的真实 UI 链路。
library;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code/one_t_code.dart'
    hide AssistantItem, ToolItem, TranscriptModel, UserItem, toolSummary, tr;
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/dialogs/info_dialog.dart';
import 'package:one_t_code_gui/src/ui/features/shell/sidebar_common.dart';

import '_harness.dart';

const _infoCommands = <String>[
  'help',
  'stats',
  'context',
  'cost',
  'todos',
  'skills',
  'agents',
  'mcp',
  'doctor',
];

Future<void> _sendViaComposer(WidgetTester tester, String text) async {
  await enterComposer(tester, text);
  await tester.tap(find.byKey(const Key('composer-send')));
  await tester.pump();
}

Finder _dialogCloseButton() => find.byKey(const Key('info-close'));

Finder _inDialogText(String text) =>
    find.descendant(of: find.byType(Dialog), matching: find.text(text));

void main() {
  testWidgets('9 条信息命令经输入区提交后打开非空 InfoDialog 且可关闭', (tester) async {
    final env = FunctionalEnv.create();
    addTearDown(env.dispose);
    final controller = await pumpRealApp(tester, env, MockProvider(const []));
    final chat = controller.chat;

    for (final name in _infoCommands) {
      await _sendViaComposer(tester, '/$name');
      await pumpReal(
        tester,
        () =>
            find.byType(InfoDialog).evaluate().isNotEmpty &&
            !tester.widget<InfoDialog>(find.byType(InfoDialog)).isLoading,
        reason: '/$name 打开信息弹窗',
      );

      final dialog = tester.widget<InfoDialog>(find.byType(InfoDialog));
      expect(dialog.error, isNull, reason: name);
      expect(dialog.report.kind, InfoKind.values.byName(name), reason: name);
      expect(dialog.report.sections, isNotEmpty, reason: name);
      final body = dialog.report.sections
          .expand((section) => section.lines)
          .join('\n')
          .trim();
      expect(body, isNotEmpty, reason: name);
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text(tr(dialog.report.titleKey)),
        ),
        findsOneWidget,
        reason: name,
      );
      if (name == 'help') {
        expect(body, contains('/help'));
        expect(body, contains('/orchestrator'));
      }
      if (name == 'stats') {
        expect(body, contains(chat.sessionId!));
      }
      if (name == 'doctor') {
        expect(body, contains('mock'));
      }
      final selectables = tester
          .widgetList<SelectableText>(find.byType(SelectableText))
          .where((widget) => widget.data?.trim().isNotEmpty ?? false);
      expect(selectables, isNotEmpty, reason: name);

      await tester.tap(_dialogCloseButton());
      await pumpReal(
        tester,
        () => find.byType(InfoDialog).evaluate().isEmpty,
        reason: '/$name 关闭信息弹窗',
      );
      expect(chat.dialogRequest, isNull, reason: name);
    }

    await unmountRealApp(tester, controller);
  });

  testWidgets('InfoKind.permissions 弹窗内容非空且可关闭（当前无斜杠入口）', (tester) async {
    final env = FunctionalEnv.create();
    addTearDown(env.dispose);
    final controller = await pumpRealApp(tester, env, MockProvider(const []));
    final chat = controller.chat;

    chat.requestDialog(
      const ChatDialogRequest(
        kind: ChatDialogKind.permissions,
        infoKind: InfoKind.permissions,
      ),
    );
    await pumpReal(
      tester,
      () =>
          find.byType(InfoDialog).evaluate().isNotEmpty &&
          !tester.widget<InfoDialog>(find.byType(InfoDialog)).isLoading,
      reason: 'permissions 信息弹窗',
    );
    final dialog = tester.widget<InfoDialog>(find.byType(InfoDialog));
    final body = dialog.report.sections
        .expand((section) => section.lines)
        .join('\n');
    expect(body, contains('default'));
    expect(body, isNotEmpty);

    await tester.tap(_dialogCloseButton());
    await pumpReal(
      tester,
      () => find.byType(InfoDialog).evaluate().isEmpty,
      reason: '关闭 permissions 弹窗',
    );
    await unmountRealApp(tester, controller);
  });

  testWidgets('/mode auto 与 /thinking high 通过输入区提交后顶栏状态即时更新', (tester) async {
    final env = FunctionalEnv.create();
    addTearDown(env.dispose);
    final controller = await pumpRealApp(
      tester,
      env,
      MockProvider(const []),
      size: const Size(1600, 900),
    );
    final chat = controller.chat;

    await _sendViaComposer(tester, '/mode auto');
    await pumpReal(
      tester,
      () => chat.mode == PermissionModeOption.auto,
      reason: 'mode auto',
    );
    expect(controller.binding!.snapshot.mode, PermissionModeOption.auto);
    // 顶栏模式药丸显示本地化短标签（去掉括号说明），完整名称在语义与提示中。
    expect(
      permissionModeShortLabel(PermissionModeOption.auto),
      tr('gui.permissionMode.auto'),
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('badge-mode')),
        matching: find.text(
          permissionModeShortLabel(PermissionModeOption.auto),
        ),
      ),
      findsOneWidget,
    );

    await _sendViaComposer(tester, '/thinking high');
    await pumpReal(
      tester,
      () => chat.thinkingLevel == ThinkingOption.high,
      reason: 'thinking high',
    );
    expect(controller.binding!.snapshot.thinkingLevel, ThinkingOption.high);
    expect(
      find.descendant(
        of: find.byKey(const Key('badge-thinking')),
        matching: find.text(
          '${tr('gui.thinking.shortLabel')}：${tr('gui.thinking.high')}',
        ),
      ),
      findsOneWidget,
    );

    await unmountRealApp(tester, controller);
  });

  testWidgets('/compact 短对话在输入区显示真实引擎错误提示，可关闭', (tester) async {
    final env = FunctionalEnv.create();
    addTearDown(env.dispose);
    final controller = await pumpRealApp(tester, env, MockProvider(const []));
    final chat = controller.chat;

    await _sendViaComposer(tester, '/compact');
    await pumpReal(
      tester,
      () => find.byKey(const Key('composer-error')).evaluate().isNotEmpty,
      reason: 'compact 错误提示出现',
    );
    expect(chat.lastCommandError, 'gui.composer.error.compactTooShort');
    final errorText = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byKey(const Key('composer-error')),
            matching: find.byType(Text),
          ),
        )
        .map((widget) => widget.data ?? '')
        .join('\n');
    expect(errorText, tr('gui.composer.error.compactTooShort'));
    expect(chat.compactionCount, 0);

    await tester.tap(find.byKey(const Key('composer-error-dismiss')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('composer-error')), findsNothing);
    expect(chat.lastCommandError, isNull);

    await unmountRealApp(tester, controller);
  });

  testWidgets('/clear 非空对话需确认：取消保留条目，确认后清空', (tester) async {
    final env = FunctionalEnv.create();
    addTearDown(env.dispose);
    final mock = MockProvider([const MockTurn(text: '这是助手回复')]);
    final controller = await pumpRealApp(tester, env, mock);
    final chat = controller.chat;

    await _sendViaComposer(tester, '你好');
    await pumpReal(
      tester,
      () =>
          !chat.isRunning &&
          chat.items.whereType<AssistantItem>().any(
            (item) => item.text == '这是助手回复',
          ),
      reason: '真实回合完成',
    );
    final count = chat.items.length;
    expect(count, greaterThan(0));

    await _sendViaComposer(tester, '/clear');
    await pumpReal(
      tester,
      () => find.byType(Dialog).evaluate().isNotEmpty,
      reason: 'clear 确认弹窗出现',
    );
    expect(
      find.text(tr('gui.composer.confirm.clear', vars: {'count': '$count'})),
      findsOneWidget,
    );
    await tester.tap(_inDialogText(tr('gui.shared.cancel')));
    await pumpReal(
      tester,
      () => find.byType(Dialog).evaluate().isEmpty,
      reason: 'clear 取消关闭弹窗',
    );
    expect(chat.items, hasLength(count));

    await _sendViaComposer(tester, '/clear');
    await pumpReal(
      tester,
      () => find.byType(Dialog).evaluate().isNotEmpty,
      reason: 'clear 再次确认弹窗出现',
    );
    await tester.tap(_inDialogText(tr('gui.cmd.clear')));
    await pumpReal(
      tester,
      () => chat.items.isEmpty && find.byType(Dialog).evaluate().isEmpty,
      reason: 'clear 确认后清空',
    );

    await unmountRealApp(tester, controller);
  });

  testWidgets('/exit 需确认：取消不退出，确认调用 SystemNavigator.pop', (tester) async {
    final env = FunctionalEnv.create();
    addTearDown(env.dispose);
    var popCalls = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') popCalls++;
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    final controller = await pumpRealApp(tester, env, MockProvider(const []));
    final chat = controller.chat;

    await _sendViaComposer(tester, '/exit');
    await pumpReal(
      tester,
      () => find.text(tr('gui.composer.confirm.exit')).evaluate().isNotEmpty,
      reason: 'exit 确认弹窗出现',
    );
    await tester.tap(_inDialogText(tr('gui.shared.cancel')));
    await pumpReal(
      tester,
      () => find.byType(Dialog).evaluate().isEmpty,
      reason: 'exit 取消关闭弹窗',
    );
    expect(popCalls, 0);
    expect(chat.isAttached, isTrue);

    await _sendViaComposer(tester, '/exit');
    await pumpReal(
      tester,
      () => find.text(tr('gui.composer.confirm.exit')).evaluate().isNotEmpty,
      reason: 'exit 再次确认弹窗出现',
    );
    await tester.tap(_inDialogText(tr('gui.confirm.quitRunning.action')));
    await pumpReal(
      tester,
      () => popCalls == 1,
      reason: '确认退出调用 SystemNavigator.pop',
    );

    await unmountRealApp(tester, controller);
  });

  testWidgets('未知命令显示内联错误、恢复草稿，并可关闭错误', (tester) async {
    final env = FunctionalEnv.create();
    addTearDown(env.dispose);
    final controller = await pumpRealApp(tester, env, MockProvider(const []));
    final chat = controller.chat;

    await _sendViaComposer(tester, '/nope arg');
    await pumpReal(
      tester,
      () => find.byKey(const Key('composer-error')).evaluate().isNotEmpty,
      reason: '未知命令错误出现',
    );
    expect(
      find.text(
        tr('gui.composer.error.unknownCommand', vars: {'name': 'nope'}),
      ),
      findsOneWidget,
    );
    expect(chat.dialogRequest, isNull);
    final field = tester.widget<TextField>(
      find.byKey(const Key('composer-input')),
    );
    expect(field.controller!.text, '/nope arg');

    await tester.tap(find.byKey(const Key('composer-error-dismiss')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('composer-error')), findsNothing);

    await unmountRealApp(tester, controller);
  });

  testWidgets('自定义命令 /review foo：面板可见、展开模板并提交产生对话', (tester) async {
    final env = FunctionalEnv.create();
    addTearDown(env.dispose);
    env.writeProjectFile(
      '.1t-code/commands/review.md',
      '---\ndescription: Review changes\n---\nReview: \$ARGUMENTS',
    );
    final mock = MockProvider([const MockTurn(text: '评审回复：通过')]);
    final controller = await pumpRealApp(tester, env, mock);
    final chat = controller.chat;

    await enterComposer(tester, '/rev');
    await pumpReal(
      tester,
      () =>
          find.byKey(const ValueKey('slash-tile-review')).evaluate().isNotEmpty,
      reason: '自定义命令出现在斜杠面板',
    );
    expect(find.text('Review changes'), findsOneWidget);

    await enterComposer(tester, '/review foo');
    await tester.tap(find.byKey(const Key('composer-send')));
    await pumpReal(
      tester,
      () =>
          !chat.isRunning &&
          chat.items.whereType<AssistantItem>().any(
            (item) => item.text == '评审回复：通过',
          ),
      reason: '自定义命令提交后收到回复',
    );

    final userTexts = chat.items
        .whereType<UserItem>()
        .map((item) => item.text)
        .toList();
    expect(userTexts, contains('Review: foo'));
    expect(
      mock.requests
          .expand((request) => request.messages)
          .where((message) => message.role == Role.user)
          .map((message) => message.plainText),
      contains('Review: foo'),
    );

    await unmountRealApp(tester, controller);
  });
}
