import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';

import 'package:one_t_code_gui/src/ui/features/dialogs/model_picker_dialog.dart';
import 'package:one_t_code_gui/src/ui/features/dialogs/permission_dialog.dart';
import 'package:one_t_code_gui/src/ui/features/dialogs/question_dialog.dart';
import 'package:one_t_code_gui/src/ui/features/settings/settings_page.dart';
import 'package:one_t_code_gui/src/ui/features/shell/app_shell.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';

import '../support/support.dart';
import 'harness.dart';

const _minWindow = Size(960, 640);
const _scaled = TextScaler.linear(2.0);

void main() {
  group('200% 文本缩放 + 960×640 最小窗口', () {
    testWidgets('主界面空态与消息态不溢出（亮/暗）', (tester) async {
      for (final mode in [AppThemeMode.light, AppThemeMode.dark]) {
        final r = await pumpShell(
          tester,
          size: _minWindow,
          themeMode: mode,
          textScaler: _scaled,
          disableAnimations: true,
        );
        expect(tester.takeException(), isNull, reason: '${mode.name} 空态');
        r.gateway.lastBinding!.emitAll([
          EventFixtures.userMessage('请解释这段代码', seq: 1),
          EventFixtures.assistantDelta('这是解释内容。', seq: 2),
          EventFixtures.info('后台任务完成', seq: 3),
          EventFixtures.error('网络中断', seq: 4),
        ]);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '${mode.name} 消息态');
      }
    });

    testWidgets('设置页不溢出（亮/暗，含滚动到底部）', (tester) async {
      for (final mode in [AppThemeMode.light, AppThemeMode.dark]) {
        final gateway = FakeEngineGateway();
        final controller = AppController(gateway: gateway, cwd: '/work');
        addTearDown(controller.dispose);
        await controller.initialize();
        await pumpStandalone(
          tester,
          SettingsPage(controller: controller, onBack: () {}),
          size: _minWindow,
          themeMode: mode,
          textScaler: _scaled,
          disableAnimations: true,
        );
        expect(tester.takeException(), isNull, reason: '${mode.name} 初始');
        await tester.drag(
          find.byKey(const Key('settings-scroll')),
          const Offset(0, -1200),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '${mode.name} 滚动后');
      }
    });

    testWidgets('四类对话框不溢出（亮/暗）', (tester) async {
      for (final mode in [AppThemeMode.light, AppThemeMode.dark]) {
        final r = await pumpShell(
          tester,
          size: _minWindow,
          themeMode: mode,
          textScaler: _scaled,
          disableAnimations: true,
        );
        expect(tester.takeException(), isNull, reason: '${mode.name} 主界面');
        final binding = r.gateway.lastBinding!;

        // ConfirmDialog：通过停止按钮打开。
        binding.emit(EventFixtures.turnStarted(seq: 1));
        await tester.pumpAndSettle();
        await focusKey(tester, 'stop-btn');
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.byType(ConfirmDialog), findsOneWidget, reason: mode.name);
        expect(
          tester.takeException(),
          isNull,
          reason: '${mode.name} ConfirmDialog',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();

        // PermissionDialog。
        binding.emit(
          EventFixtures.permissionRequested(
            id: 'p1',
            tool: 'Bash',
            target: 'rm -rf build',
            reason: '需要清理构建目录并重新生成全部产物',
            risk: 'medium',
            input: const {'command': 'rm -rf build'},
            seq: 2,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byType(PermissionDialog),
          findsOneWidget,
          reason: mode.name,
        );
        expect(
          tester.takeException(),
          isNull,
          reason: '${mode.name} PermissionDialog',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();

        // QuestionDialog。
        final askUser = r.gateway.openRequests.single.askUser!;
        final answer = askUser(
          const AskUserPrompt(
            id: 'q1',
            question: '请选择要使用的方案',
            options: ['保留现有实现', '替换为推荐方案'],
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(QuestionDialog), findsOneWidget, reason: mode.name);
        expect(
          tester.takeException(),
          isNull,
          reason: '${mode.name} QuestionDialog',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(await answer, isNull);

        // ModelPickerDialog。
        binding.modelsResult.addAll(const [
          ModelOption(id: 'claude-sonnet-4-5', label: 'Claude Sonnet 4.5'),
          ModelOption(id: 'claude-opus-5-5', label: 'Claude Opus 5.5'),
        ]);
        await tester.tap(find.byKey(const Key('badge-model')));
        await tester.pumpAndSettle();
        expect(
          find.byType(ModelPickerDialog),
          findsOneWidget,
          reason: mode.name,
        );
        expect(
          tester.takeException(),
          isNull,
          reason: '${mode.name} ModelPickerDialog',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('disableAnimations=true', () {
    testWidgets('主界面/斜杠面板/命令面板/权限弹窗的 pumpAndSettle 在合理时长内完成', (tester) async {
      setView(tester, const Size(1400, 900));
      final gateway = FakeEngineGateway()
        ..sessions = [
          EventFixtures.sessionSummary(sessionId: 'session-1', title: '当前会话'),
        ];
      final controller = AppController(gateway: gateway, cwd: '/work');
      addTearDown(controller.dispose);
      await controller.initialize();
      await pumpApp(
        tester,
        home: Builder(
          builder: (context) {
            bindKeyTranslator();
            return media(
              AppShell(controller: controller),
              disableAnimations: true,
            );
          },
        ),
      );

      const timeout = Duration(seconds: 5);
      Future<void> settle(String label) async {
        final watch = Stopwatch()..start();
        final frames = await tester.pumpAndSettle(
          const Duration(milliseconds: 16),
          EnginePhase.sendSemanticsUpdate,
          timeout,
        );
        watch.stop();
        expect(tester.takeException(), isNull, reason: label);
        expect(frames, lessThan(200), reason: '$label 帧数');
        expect(watch.elapsedMilliseconds, lessThan(5000), reason: '$label 耗时');
      }

      await settle('主界面');

      // 斜杠面板：reduce-motion 下条目过渡时长为 0。
      await tester.enterText(find.byKey(const Key('composer-input')), '/');
      await settle('斜杠面板');
      expect(find.byKey(const Key('slash-palette')), findsOneWidget);
      final tile = tester.widget<AnimatedContainer>(
        find
            .descendant(
              of: find.byKey(const Key('slash-palette')),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      expect(tile.duration, Duration.zero);
      await tester.enterText(find.byKey(const Key('composer-input')), '');
      await settle('关闭斜杠面板');

      // 命令面板（Ctrl+K 需要先有焦点）。
      await pressTab(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await settle('命令面板');
      expect(find.byKey(const Key('command-palette')), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle('关闭命令面板');

      // 权限弹窗。
      gateway.lastBinding!.emit(
        EventFixtures.permissionRequested(id: 'p1', tool: 'Bash', target: 'ls'),
      );
      await settle('权限弹窗');
      expect(find.byType(PermissionDialog), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle('关闭权限弹窗');
    });
  });
}
