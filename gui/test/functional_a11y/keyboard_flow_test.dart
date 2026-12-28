import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';

import '../support/support.dart';
import 'harness.dart';

const _zoom = Size(480, 800);
const _medium = Size(900, 800);

void main() {
  group('键盘主流程', () {
    testWidgets('Enter 发送消息', (tester) async {
      final r = await pumpShell(tester);
      await tester.enterText(find.byKey(const Key('composer-input')), 'hello');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(r.gateway.lastBinding!.submitted, ['hello']);
      final field = tester.widget<TextField>(
        find.byKey(const Key('composer-input')),
      );
      expect(field.controller!.text, isEmpty);
    });

    testWidgets('Shift+Enter 插入换行且不发送', (tester) async {
      final r = await pumpShell(tester);
      await tester.enterText(find.byKey(const Key('composer-input')), 'line1');
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      final field = tester.widget<TextField>(
        find.byKey(const Key('composer-input')),
      );
      expect(field.controller!.text, 'line1\n');
      expect(r.gateway.lastBinding!.submitted, isEmpty);
      expect(r.controller.chat.items, isEmpty);
    });

    testWidgets('Esc 关闭斜杠面板且保留草稿', (tester) async {
      final r = await pumpShell(tester);
      await tester.enterText(find.byKey(const Key('composer-input')), '/');
      await tester.pump();
      expect(find.byKey(const Key('slash-palette')), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.byKey(const Key('slash-palette')), findsNothing);
      final field = tester.widget<TextField>(
        find.byKey(const Key('composer-input')),
      );
      expect(field.controller!.text, '/');
      expect(r.gateway.lastBinding!.submitted, isEmpty);
    });

    testWidgets('Esc 关闭确认对话框', (tester) async {
      final r = await pumpShell(tester);
      r.gateway.lastBinding!.emit(EventFixtures.turnStarted(seq: 1));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('stop-btn')));
      await tester.pumpAndSettle();
      expect(find.byType(ConfirmDialog), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(ConfirmDialog), findsNothing);
      expect(r.gateway.lastBinding!.cancelCount, 0);
    });

    testWidgets('Ctrl+K 打开命令面板、Esc 关闭', (tester) async {
      await pumpShell(tester);
      await pressTab(tester);
      await pressCtrl(tester, LogicalKeyboardKey.keyK);
      expect(find.byKey(const Key('command-palette')), findsOneWidget);
      expect(describeFocus().startsWith('command-palette'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('command-palette')), findsNothing);
    });

    testWidgets('Ctrl+B 折叠/展开侧栏，Ctrl+Shift+B 折叠/展开 inspector', (tester) async {
      final r = await pumpShell(tester);
      await pressTab(tester);
      await pressCtrl(tester, LogicalKeyboardKey.keyB);
      expect(r.controller.sidebarCollapsed, isTrue);
      expect(find.byKey(const Key('sidebar-expanded')), findsNothing);
      await pressCtrl(tester, LogicalKeyboardKey.keyB);
      expect(r.controller.sidebarCollapsed, isFalse);
      expect(find.byKey(const Key('sidebar-expanded')), findsOneWidget);

      await pressCtrl(tester, LogicalKeyboardKey.keyB, shift: true);
      expect(r.controller.inspectorCollapsed, isTrue);
      expect(find.byKey(const Key('inspector-panel')), findsNothing);
      await pressCtrl(tester, LogicalKeyboardKey.keyB, shift: true);
      expect(r.controller.inspectorCollapsed, isFalse);
      expect(find.byKey(const Key('inspector-panel')), findsOneWidget);
    });

    testWidgets('compact 档 Ctrl+B 打开会话抽屉、Ctrl+Shift+B 打开检查器抽屉', (tester) async {
      final r = await pumpShell(tester, size: _zoom);
      await pressTab(tester);
      await pressCtrl(tester, LogicalKeyboardKey.keyB);
      expect(find.byKey(const Key('session-drawer')), findsOneWidget);
      await tester.tap(find.byKey(const Key('session-drawer-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('session-drawer')), findsNothing);

      await pressTab(tester);
      await pressCtrl(tester, LogicalKeyboardKey.keyB, shift: true);
      expect(find.byKey(const Key('inspector-panel')), findsOneWidget);
      expect(r.controller.sidebarCollapsed, isFalse);
      expect(r.controller.inspectorCollapsed, isFalse);
    });

    testWidgets('medium 档 Ctrl+Shift+B 打开检查器抽屉、Ctrl+B 打开会话抽屉', (tester) async {
      final r = await pumpShell(tester, size: _medium);
      await pressTab(tester);
      await pressCtrl(tester, LogicalKeyboardKey.keyB, shift: true);
      expect(find.byKey(const Key('inspector-panel')), findsOneWidget);
      expect(find.byKey(const Key('inspector-close')), findsOneWidget);
      await tester.tap(find.byKey(const Key('inspector-close')));
      await tester.pumpAndSettle();

      await pressTab(tester);
      await pressCtrl(tester, LogicalKeyboardKey.keyB);
      expect(find.byKey(const Key('session-drawer')), findsOneWidget);
      expect(r.controller.sidebarCollapsed, isFalse);
    });

    testWidgets('Skip to main content 是首个可聚焦元素，Enter 激活后焦点移到 main-content', (
      tester,
    ) async {
      await pumpShell(tester);
      final first = await pressTab(tester);
      expect(first.startsWith('skip-to-main'), isTrue, reason: first);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(describeFocus().startsWith('main-content'), isTrue);
    });

    testWidgets('Skip to main content 可用空格激活且带 button 语义', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpShell(tester);
      await pressTab(tester);
      await tester.pumpAndSettle();
      final node = tester.getSemantics(find.byKey(const Key('skip-to-main')));
      expect(
        node,
        isSemantics(
          hasTapAction: true,
          isFocusable: true,
          label: tr('gui.shell.skipToMain'),
        ),
      );
      // D-09 已修复：跳转链接声明 button 语义，读屏识别为按钮。
      expect(node, isSemantics(isButton: true));
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(describeFocus().startsWith('main-content'), isTrue);
      handle.dispose();
    });
  });

  group('Tab 焦点顺序', () {
    testWidgets('记录 expanded 档实际焦点顺序并与设计顺序比对', (tester) async {
      await pumpShell(tester);
      final order = <String>[];
      for (var i = 0; i < 45; i++) {
        final next = await pressTab(tester);
        order.add(next.split(' | ').first);
      }
      // 实际顺序（2026-12 实测，中文短文案、expanded 1400×900、空会话）。
      const actual = [
        'skip-to-main',
        'new-session-btn',
        'sidebar-session-search',
        'all-sessions-btn',
        'session-item-session-1',
        'session-item-session-2',
        'nav-todos',
        'nav-stats',
        'nav-settings',
        'theme-option-system',
        'theme-option-light',
        'theme-option-dark',
        'connection-status',
        'badge-model',
        'badge-mode',
        'badge-thinking',
        'inspector-toggle',
        'ChatView',
        'chat-suggestion-1',
        'chat-suggestion-2',
        'chat-suggestion-3',
        'chat-suggestion-4',
        'composer-input',
        'thinking-dropdown',
        'composer-hints',
        'inspector-collapse',
        'inspector-tab-agents',
        'inspector-tab-todos',
        'inspector-tab-stats',
        'orch-empty-copy',
      ];
      expect(order.sublist(0, 30), actual);
      expect(order[30], 'skip-to-main', reason: 'Tab 循环回到首个可聚焦元素');

      // 设计顺序（shell.md §3）：跳转链接 → 侧栏 → 顶栏 → transcript → composer → inspector。
      // 修复后 composer 输入框先于 inspector 页签，顺序与设计一致。
      final inspectorAgent = order.indexOf('inspector-tab-agents');
      final composerInput = order.indexOf('composer-input');
      expect(
        composerInput,
        lessThan(inspectorAgent),
        reason: 'composer 输入框应早于 inspector 页签',
      );
      // main-content 是跳转链接落点容器（skipTraversal），不占用 Tab 序列；
      // 由「Skip to main content 激活后焦点移到 main-content」用例验证聚焦行为。
      expect(order, isNot(contains('main-content')));
    });

    testWidgets('有消息时 transcript 内的可聚焦项也在 Tab 序列中', (tester) async {
      final r = await pumpShell(tester);
      r.gateway.lastBinding!.emitAll([
        EventFixtures.userMessage('hi', seq: 1),
        EventFixtures.assistantDelta('hello', seq: 2),
      ]);
      await tester.pumpAndSettle();
      final order = <String>[];
      for (var i = 0; i < 45; i++) {
        order.add((await pressTab(tester)).split(' | ').first);
      }
      expect(order.first, 'skip-to-main');
      expect(order.any((e) => e.startsWith('user-')), isTrue);
      expect(order.any((e) => e.startsWith('assistant-')), isTrue);
      expect(order, contains('SelectableRegion'));
      expect(order, contains('composer-input'));
      // 循环回到 skip-to-main。
      expect(order.where((e) => e == 'skip-to-main').length, greaterThan(1));
    });
  });

  group('已修复缺陷回归', () {
    testWidgets('启动后未聚焦任何控件时全局快捷键仍响应', (tester) async {
      await pumpShell(tester);
      await pressCtrl(tester, LogicalKeyboardKey.keyK);
      // D-06 已修复：AppShell 持有根 Focus，启动时 primaryFocus 不为空。
      expect(find.byKey(const Key('command-palette')), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('command-palette')), findsNothing);
    });

    testWidgets('compact 会话抽屉接管焦点、Tab 不逃逸、Esc 可关闭', (tester) async {
      await pumpShell(tester, size: _zoom);
      await pressTab(tester);
      await pressCtrl(tester, LogicalKeyboardKey.keyB);
      expect(find.byKey(const Key('session-drawer')), findsOneWidget);
      // D-07 已修复：打开抽屉后焦点进入抽屉，Tab 只在抽屉内循环，Esc 关闭。
      expect(
        focusWithin(tester, find.byKey(const Key('session-drawer'))),
        isTrue,
      );
      for (var i = 0; i < 4; i++) {
        await pressTab(tester);
        expect(
          focusWithin(tester, find.byKey(const Key('session-drawer'))),
          isTrue,
          reason: 'Tab#$i 逃出会话抽屉',
        );
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('session-drawer')), findsNothing);
    });

    testWidgets('medium 检查器抽屉 Esc 可关闭', (tester) async {
      await pumpShell(tester, size: _medium);
      await pressTab(tester);
      await pressCtrl(tester, LogicalKeyboardKey.keyB, shift: true);
      expect(find.byKey(const Key('inspector-panel')), findsOneWidget);
      // D-08 已修复：检查器抽屉 Esc 关闭并归还焦点。
      expect(
        focusWithin(tester, find.byKey(const Key('inspector-panel'))),
        isTrue,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('inspector-panel')), findsNothing);
    });
  });
}
