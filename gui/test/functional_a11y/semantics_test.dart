import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/dialogs/permission_dialog.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';

import '../support/support.dart';
import 'harness.dart';

ToolItem _tool({
  ToolStatus status = ToolStatus.success,
  String name = 'Bash',
  String summary = 'ls',
  String output = 'ok',
}) => ToolItem(
  id: 'tool-1',
  name: name,
  summary: summary,
  input: const {'command': 'ls'},
  status: status,
  output: output,
);

void main() {
  group('发送/停止按钮', () {
    testWidgets('空输入禁用、有文本启用、运行中变为停止', (tester) async {
      final handle = tester.ensureSemantics();
      final r = await pumpShell(tester);

      expect(
        tester.getSemantics(find.byKey(const Key('composer-send'))),
        isSemantics(
          label: tr('gui.composer.send'),
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
          hasTapAction: false,
        ),
      );

      await tester.enterText(find.byKey(const Key('composer-input')), 'hi');
      await tester.pump();
      expect(
        tester.getSemantics(find.byKey(const Key('composer-send'))),
        isSemantics(
          label: tr('gui.composer.send'),
          isButton: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );

      r.gateway.lastBinding!.emit(EventFixtures.turnStarted(seq: 1));
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(find.byKey(const Key('composer-send'))),
        isSemantics(
          label: tr('gui.composer.stop'),
          isButton: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
      expect(
        tester.getSemantics(find.byKey(const Key('stop-btn'))),
        isSemantics(
          label: tr('gui.shell.stop'),
          isButton: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
      handle.dispose();
    });
  });

  group('会话列表项', () {
    testWidgets('按钮/label/tap 达标；选中态位于按钮自身且标题不重复', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpShell(tester);

      final selected = tester.getSemantics(
        find.byKey(const Key('session-item-session-1')),
      );
      expect(
        selected,
        isSemantics(
          isButton: true,
          isEnabled: true,
          hasTapAction: true,
          isSelected: true,
          hasSelectedState: true,
        ),
      );
      expect(selected.label, contains('当前会话'));
      expect(selected.label, contains('claude-sonnet-4-5'));
      // D-04 已修复：selected 语义位于按钮节点自身，而非无 label 的父节点。
      expect(
        '当前会话'.allMatches(selected.label).length,
        1,
        reason: '会话标题在语义 label 中只应出现一次',
      );

      final other = tester.getSemantics(
        find.byKey(const Key('session-item-session-2')),
      );
      expect(other, isSemantics(isButton: true, hasTapAction: true));
      expect(other.label, contains('历史会话'));
      expect(other, isNot(isSemantics(isSelected: true)));

      // 选中态不只靠颜色：当前会话标题加粗，且行左侧有选中指示条。
      final selectedTitle = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const Key('session-item-session-1')),
          matching: find.text('当前会话'),
        ),
      );
      final otherTitle = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const Key('session-item-session-2')),
          matching: find.text('历史会话'),
        ),
      );
      expect(
        selectedTitle.style?.fontWeight,
        isNot(otherTitle.style?.fontWeight),
      );
      handle.dispose();
    });
  });

  group('模型徽章', () {
    testWidgets('带模型名 label、button 与 tap 语义', (tester) async {
      final handle = tester.ensureSemantics();
      final r = await pumpShell(tester);
      r.gateway.lastBinding!.emit(
        EventFixtures.modelChanged('claude-sonnet-4-5', seq: 1),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(find.byKey(const Key('badge-model'))),
        isSemantics(
          label: 'claude-sonnet-4-5',
          isButton: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
      handle.dispose();
    });
  });

  group('权限对话框', () {
    testWidgets('三个操作按钮均带 label/button/tap，风险等级由图标+文字+语义共同表达', (tester) async {
      final handle = tester.ensureSemantics();
      final r = await pumpShell(tester);
      r.gateway.lastBinding!.emit(
        EventFixtures.permissionRequested(
          id: 'p1',
          tool: 'Bash',
          target: 'ls',
          risk: 'medium',
          seq: 1,
        ),
      );
      await tester.pumpAndSettle();
      for (final entry in {
        'permission-allow-once': tr('gui.dialog.permission.allowOnce'),
        'permission-allow-always': tr('gui.dialog.permission.allowAlways'),
        'permission-deny': tr('gui.dialog.permission.deny'),
      }.entries) {
        expect(
          tester.getSemantics(find.byKey(Key(entry.key))),
          isSemantics(
            label: entry.value,
            isButton: true,
            isEnabled: true,
            hasTapAction: true,
          ),
          reason: entry.key,
        );
      }
      // 风险等级：图标 + 文字 + 语义 label，不仅靠颜色（新版风险横幅显示提示文案）。
      final riskHint = tr('gui.dialog.permission.risk.medium.hint');
      expect(
        find.descendant(
          of: find.byType(PermissionDialog),
          matching: find.text(riskHint),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(PermissionDialog),
          matching: find.byIcon(Icons.warning_amber_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(riskHint),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('队列提示带 1/N label 语义', (tester) async {
      final handle = tester.ensureSemantics();
      final r = await pumpShell(tester);
      r.gateway.lastBinding!.emitAll([
        EventFixtures.permissionRequested(id: 'p1', tool: 'Bash', seq: 1),
        EventFixtures.permissionRequested(id: 'p2', tool: 'Write', seq: 2),
      ]);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('permission-queue')), findsOneWidget);
      expect(
        tester.getSemantics(find.byKey(const Key('permission-queue'))),
        isSemantics(
          label: tr(
            'gui.dialog.permission.queue',
            vars: {'current': '1', 'total': '2'},
          ),
        ),
      );
      handle.dispose();
    });
  });

  group('提问对话框', () {
    testWidgets('选项带 selected 语义且互斥', (tester) async {
      final handle = tester.ensureSemantics();
      final r = await pumpShell(tester);
      final askUser = r.gateway.openRequests.single.askUser!;
      final answer = askUser(
        const AskUserPrompt(
          id: 'q1',
          question: 'Pick one',
          options: ['Alpha', 'Beta'],
        ),
      );
      await tester.pumpAndSettle();
      final alpha = tester.getSemantics(
        find.byKey(const ValueKey('question-option-Alpha')),
      );
      expect(alpha, isSemantics(label: 'Alpha', isSelected: false));
      expect(
        alpha,
        isSemantics(isInMutuallyExclusiveGroup: true, hasTapAction: true),
      );
      // 空格选中当前聚焦选项（Enter 被 QuestionDialog 的 _onKey 吞掉，见缺陷记录）。
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      final alphaSelected = tester.getSemantics(
        find.byKey(const ValueKey('question-option-Alpha')),
      );
      expect(alphaSelected, isSemantics(isSelected: true));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(await answer, isNull);
      handle.dispose();
    });
  });

  group('工具卡片（组件级）', () {
    testWidgets('状态徽标带图标+文字，头部为带 expanded 语义的按钮', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpStandalone(
        tester,
        Scaffold(
          body: Center(
            child: SizedBox(width: 640, child: ToolCard(item: _tool())),
          ),
        ),
      );
      final header = find
          .descendant(
            of: find.byType(ToolCard),
            matching: find.byType(FocusableAction),
          )
          .first;
      final headerNode = tester.getSemantics(header);
      expect(
        headerNode,
        isSemantics(
          isButton: true,
          hasTapAction: true,
          hasExpandedState: true,
          isExpanded: false,
        ),
      );
      // D-10 已修复：头部 label 只拼接一次摘要与状态，不再重复名称。
      expect(
        headerNode.label,
        'Bash ls, ${tr('gui.chat.tool.status.success')}',
      );
      expect('Bash ls'.allMatches(headerNode.label).length, 1);
      expect(find.text(tr('gui.chat.tool.status.success')), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(ToolCard),
          matching: find.text('Bash ls'),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getSemantics(header), isSemantics(isExpanded: true));
      expect(
        find.byWidgetPredicate(
          (widget) => widget is SelectableText && widget.data == 'ok',
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('五种工具状态均由图标+文字+label 表达（不仅靠颜色）', (tester) async {
      final handle = tester.ensureSemantics();
      const icons = {
        ToolStatus.pending: Icons.schedule,
        ToolStatus.running: Icons.autorenew,
        ToolStatus.success: Icons.check_circle_outline,
        ToolStatus.error: Icons.error_outline,
        ToolStatus.denied: Icons.block,
      };
      for (final status in ToolStatus.values) {
        await pumpStandalone(
          tester,
          Scaffold(
            body: Center(
              child: SizedBox(
                width: 640,
                child: ToolCard(item: _tool(status: status)),
              ),
            ),
          ),
        );
        final label = tr('gui.chat.tool.status.${status.name}');
        expect(find.text(label), findsOneWidget, reason: status.name);
        expect(
          find.descendant(
            of: find.byType(ToolCard),
            matching: find.byIcon(icons[status]!),
          ),
          findsOneWidget,
          reason: status.name,
        );
        final header = find
            .descendant(
              of: find.byType(ToolCard),
              matching: find.byType(FocusableAction),
            )
            .first;
        expect(
          tester.getSemantics(header).label,
          contains(label),
          reason: status.name,
        );
      }
      handle.dispose();
    });
  });

  group('已修复缺陷回归', () {
    testWidgets('ChatView 渲染 ToolItem，对话中显示工具卡片', (tester) async {
      final r = await pumpShell(tester);
      final binding = r.gateway.lastBinding!;
      binding.emitAll([
        EventFixtures.turnStarted(seq: 1),
        EventFixtures.toolCall('t1', 'Bash', {'command': 'ls'}, seq: 2),
        EventFixtures.toolResult('t1', content: 'ok', seq: 3),
        EventFixtures.turnCompleted(seq: 4),
      ]);
      await tester.pumpAndSettle();
      expect(r.controller.chat.items.whereType<ToolItem>(), hasLength(1));
      // D-01 已修复：MessageTile 渲染 ToolItem 分支，transcript 内出现工具卡片。
      expect(
        find.descendant(
          of: find.byKey(const Key('chat-list')),
          matching: find.byType(ToolCard),
        ),
        findsOneWidget,
      );
    });
  });
}
