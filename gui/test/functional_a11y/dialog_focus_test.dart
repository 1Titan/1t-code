import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/application/application.dart';

import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/dialogs/model_picker_dialog.dart';
import 'package:one_t_code_gui/src/ui/features/dialogs/permission_dialog.dart';
import 'package:one_t_code_gui/src/ui/features/dialogs/question_dialog.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';

import '../support/support.dart';
import 'harness.dart';

/// 聚焦顶部停止按钮并用键盘打开确认弹窗。
Future<void> _openStopConfirm(
  WidgetTester tester,
  ({AppController controller, FakeEngineGateway gateway}) r,
) async {
  r.gateway.lastBinding!.emit(EventFixtures.turnStarted(seq: 1));
  await tester.pumpAndSettle();
  await focusKey(tester, 'stop-btn');
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pumpAndSettle();
  expect(find.byType(ConfirmDialog), findsOneWidget);
}

Future<void> _focusComposer(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('composer-input')));
  await tester.pump();
  expect(describeFocus().startsWith('composer-input'), isTrue);
}

void main() {
  group('ConfirmDialog', () {
    testWidgets('打开后焦点在对话框内且默认落在取消按钮，Tab/Shift+Tab 不逃逸', (tester) async {
      final r = await pumpShell(tester);
      await _openStopConfirm(tester, r);
      expect(focusWithin(tester, find.byType(ConfirmDialog)), isTrue);
      expect(focusedAppButtonLabel(), tr('gui.shared.cancel'));

      final labels = <String?>[];
      for (var i = 0; i < 6; i++) {
        await pressTab(tester);
        expect(
          focusWithin(tester, find.byType(ConfirmDialog)),
          isTrue,
          reason: 'Tab#$i 逃出 ConfirmDialog',
        );
        labels.add(focusedAppButtonLabel());
      }
      expect(labels, [
        tr('gui.confirm.stopRun.action'),
        tr('gui.shared.cancel'),
        tr('gui.confirm.stopRun.action'),
        tr('gui.shared.cancel'),
        tr('gui.confirm.stopRun.action'),
        tr('gui.shared.cancel'),
      ]);

      for (var i = 0; i < 4; i++) {
        await pressTab(tester, shift: true);
        expect(
          focusWithin(tester, find.byType(ConfirmDialog)),
          isTrue,
          reason: 'Shift+Tab#$i 逃出 ConfirmDialog',
        );
      }
    });

    testWidgets('Esc 取消关闭且焦点回到触发按钮', (tester) async {
      final r = await pumpShell(tester);
      await _openStopConfirm(tester, r);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(ConfirmDialog), findsNothing);
      expect(r.gateway.lastBinding!.cancelCount, 0);
      expect(describeFocus().startsWith('stop-btn'), isTrue);
    });
  });

  group('PermissionDialog', () {
    testWidgets('低风险默认聚焦允许一次，Tab 循环在三种操作内，Esc 拒绝并归还焦点', (tester) async {
      final r = await pumpShell(tester);
      await _focusComposer(tester);
      r.gateway.lastBinding!.emit(
        EventFixtures.permissionRequested(
          id: 'perm-1',
          tool: 'Bash',
          target: 'ls',
          risk: 'medium',
          seq: 1,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PermissionDialog), findsOneWidget);
      expect(focusWithin(tester, find.byType(PermissionDialog)), isTrue);
      expect(focusedAppButtonLabel(), tr('gui.dialog.permission.allowOnce'));

      final labels = <String?>[];
      for (var i = 0; i < 6; i++) {
        await pressTab(tester);
        expect(
          focusWithin(tester, find.byType(PermissionDialog)),
          isTrue,
          reason: 'Tab#$i 逃出 PermissionDialog',
        );
        labels.add(focusedAppButtonLabel());
      }
      expect(labels, [
        tr('gui.dialog.permission.deny'),
        tr('gui.dialog.permission.allowAlways'),
        tr('gui.dialog.permission.allowOnce'),
        tr('gui.dialog.permission.deny'),
        tr('gui.dialog.permission.allowAlways'),
        tr('gui.dialog.permission.allowOnce'),
      ]);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(PermissionDialog), findsNothing);
      final answer = r.gateway.lastBinding!.permissionAnswers.single;
      expect(answer.id, 'perm-1');
      expect(answer.allow, isFalse);
      expect(
        focusWithin(tester, find.byKey(const Key('composer-input'))),
        isTrue,
      );
    });

    testWidgets('高风险默认聚焦拒绝，数字快捷键 1 允许一次', (tester) async {
      final r = await pumpShell(tester);
      await _focusComposer(tester);
      r.gateway.lastBinding!.emit(
        EventFixtures.permissionRequested(
          id: 'perm-high',
          tool: 'Bash',
          target: 'rm -rf /',
          risk: 'high',
          seq: 1,
        ),
      );
      await tester.pumpAndSettle();
      expect(focusWithin(tester, find.byType(PermissionDialog)), isTrue);
      expect(focusedAppButtonLabel(), tr('gui.dialog.permission.deny'));

      await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
      await tester.pumpAndSettle();
      expect(find.byType(PermissionDialog), findsNothing);
      final answer = r.gateway.lastBinding!.permissionAnswers.single;
      expect(answer.id, 'perm-high');
      expect(answer.allow, isTrue);
      expect(answer.always, isFalse);
      expect(
        focusWithin(tester, find.byKey(const Key('composer-input'))),
        isTrue,
      );
    });
  });

  group('QuestionDialog', () {
    testWidgets('默认聚焦首个选项，Tab 循环不逃逸，Esc 取消并归还焦点', (tester) async {
      final r = await pumpShell(tester);
      await _focusComposer(tester);
      final askUser = r.gateway.openRequests.single.askUser!;
      final answer = askUser(
        const AskUserPrompt(
          id: 'q-1',
          question: 'Pick one',
          options: ['Alpha', 'Beta'],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(QuestionDialog), findsOneWidget);
      expect(focusWithin(tester, find.byType(QuestionDialog)), isTrue);
      expect(
        focusWithin(
          tester,
          find.byKey(const ValueKey('question-option-Alpha')),
        ),
        isTrue,
      );

      final stops = <String>[];
      for (var i = 0; i < 8; i++) {
        await pressTab(tester);
        expect(
          focusWithin(tester, find.byType(QuestionDialog)),
          isTrue,
          reason: 'Tab#$i 逃出 QuestionDialog',
        );
        stops.add(describeFocus().split(' | ').first);
      }
      expect(stops, [
        'question-option-Beta',
        'question-option-other',
        'question-cancel',
        'question-option-Alpha',
        'question-option-Beta',
        'question-option-other',
        'question-cancel',
        'question-option-Alpha',
      ]);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(QuestionDialog), findsNothing);
      expect(await answer, isNull);
      expect(
        focusWithin(tester, find.byKey(const Key('composer-input'))),
        isTrue,
      );
    });

    testWidgets('键盘可选选项并提交答案', (tester) async {
      final r = await pumpShell(tester);
      final askUser = r.gateway.openRequests.single.askUser!;
      final answer = askUser(
        const AskUserPrompt(
          id: 'q-2',
          question: 'Pick one',
          options: ['Alpha', 'Beta'],
        ),
      );
      await tester.pumpAndSettle();
      expect(
        focusWithin(
          tester,
          find.byKey(const ValueKey('question-option-Alpha')),
        ),
        isTrue,
      );
      // 空格选中当前聚焦选项（Enter 会被 _onKey 吞掉，见下方已知缺陷用例）。
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();

      var reachedSubmit = false;
      for (var i = 0; i < 6; i++) {
        await pressTab(tester);
        if (focusWithin(tester, find.byKey(const Key('question-submit')))) {
          reachedSubmit = true;
          break;
        }
      }
      expect(reachedSubmit, isTrue, reason: '无法通过 Tab 到达提交按钮');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(QuestionDialog), findsNothing);
      expect(await answer, 'Alpha');
    });
  });

  group('ModelPickerDialog', () {
    testWidgets('打开后聚焦搜索框，Tab 循环不逃逸，Esc 关闭并归还焦点到模型徽章', (tester) async {
      final r = await pumpShell(tester);
      r.gateway.lastBinding!.modelsResult.addAll(const [
        ModelOption(id: 'm-1', label: 'Model 1'),
        ModelOption(id: 'm-2', label: 'Model 2'),
      ]);
      await focusKey(tester, 'badge-model');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(ModelPickerDialog), findsOneWidget);
      expect(focusWithin(tester, find.byType(ModelPickerDialog)), isTrue);
      expect(
        focusWithin(tester, find.byKey(const Key('model-search'))),
        isTrue,
      );

      final stops = <String>[];
      for (var i = 0; i < 10; i++) {
        await pressTab(tester);
        expect(
          focusWithin(tester, find.byType(ModelPickerDialog)),
          isTrue,
          reason: 'Tab#$i 逃出 ModelPickerDialog',
        );
        stops.add(
          focusedAppButtonLabel() ?? describeFocus().split(' | ').first,
        );
      }
      expect(stops, [
        'model-option-m-1',
        'model-option-m-2',
        tr('gui.dialog.common.cancel'),
        tr('gui.dialog.model.useModel'),
        'model-search',
        'model-option-m-1',
        'model-option-m-2',
        tr('gui.dialog.common.cancel'),
        tr('gui.dialog.model.useModel'),
        'model-search',
      ]);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(ModelPickerDialog), findsNothing);
      expect(focusWithin(tester, find.byKey(const Key('badge-model'))), isTrue);
    });
  });

  group('已知缺陷（记录当前行为）', () {
    testWidgets('无前置可恢复焦点时关闭权限/提问弹窗焦点落回根作用域而非 composer', (tester) async {
      final r = await pumpShell(tester);
      expect(
        focusWithin(tester, find.byKey(const Key('composer-input'))),
        isFalse,
      );
      r.gateway.lastBinding!.emit(
        EventFixtures.permissionRequested(id: 'p1', tool: 'Bash', target: 'ls'),
      );
      await tester.pumpAndSettle();
      expect(focusWithin(tester, find.byType(PermissionDialog)), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(PermissionDialog), findsNothing);
      // 缺陷：overlay 弹窗关闭后没有把焦点显式交还 composer，而是落回根 ModalScope。
      expect(
        focusWithin(tester, find.byKey(const Key('composer-input'))),
        isFalse,
      );
      expect(describeFocus(), contains('_ModalScopeState'));

      final askUser = r.gateway.openRequests.single.askUser!;
      final answer = askUser(
        const AskUserPrompt(
          id: 'q-3',
          question: 'Pick one',
          options: ['Alpha', 'Beta'],
        ),
      );
      await tester.pumpAndSettle();
      expect(focusWithin(tester, find.byType(QuestionDialog)), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(await answer, isNull);
      expect(
        focusWithin(tester, find.byKey(const Key('composer-input'))),
        isFalse,
      );
      expect(describeFocus(), contains('_ModalScopeState'));
    });

    testWidgets('QuestionDialog 中 Enter 被 _onKey 吞掉，无法选中聚焦选项', (tester) async {
      final handle = tester.ensureSemantics();
      final r = await pumpShell(tester);
      final askUser = r.gateway.openRequests.single.askUser!;
      final answer = askUser(
        const AskUserPrompt(
          id: 'q-4',
          question: 'Pick one',
          options: ['Alpha', 'Beta'],
        ),
      );
      await tester.pumpAndSettle();
      expect(
        focusWithin(
          tester,
          find.byKey(const ValueKey('question-option-Alpha')),
        ),
        isTrue,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      // 缺陷：_onKey 对 Enter 无条件返回 handled，但 _value 为空时 _submit 是空操作，
      // 结果聚焦选项既没被选中、弹窗也没提交。
      expect(find.byType(QuestionDialog), findsOneWidget);
      expect(
        tester.getSemantics(
          find.byKey(const ValueKey('question-option-Alpha')),
        ),
        isSemantics(isSelected: false),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(await answer, isNull);
      handle.dispose();
    });
  });
}
