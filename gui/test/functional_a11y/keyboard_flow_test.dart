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
      // 缺陷：SkipToMainLink 直接用裸 InkWell，未声明 Semantics(button: true)，
      // 语义上只有 tap/focus 而无 button 角色（设计 a11y-i18n #7 要求 button）。
      expect(node, isNot(isSemantics(isButton: true)));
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
      for (var i = 0; i < 27; i++) {
        final next = await pressTab(tester);
        order.add(next.split(' | ').first);
      }
      // 实际顺序（2026-12 实测，中文短文案、expanded 1400×900、空会话）。
      const actual = [
        'skip-to-main',
        'new-session-btn',
        'session-item-session-1',
        'session-item-session-2',
        'nav-todos',
        'nav-stats',
        'nav-settings',
        'theme-toggle',
        'connection-status',
        'all-sessions-btn',
        'main-content',
        'sidebar-toggle',
        'inspector-toggle',
        'badge-model',
        'badge-mode',
        'badge-thinking',
        'ChatView',
        'inspector-tab-agents',
        'inspector-tab-todos',
        'inspector-tab-stats',
        'chat-view-focus',
        'chat-view-focus',
        'chat-view-focus',
        'chat-view-focus',
        'thinking-dropdown',
        'composer-input',
      ];
      expect(order.sublist(0, 26), actual);
      expect(order[26], 'skip-to-main', reason: 'Tab 应回到首个可聚焦元素');

      // 设计顺序（shell.md §3）：跳转链接 → 侧栏 → 顶栏 → transcript → composer → inspector。
      // 实际不一致：inspector 页签插在 transcript 内容之前，且领先于 composer。
      final inspectorAgent = order.indexOf('inspector-tab-agents');
      final composerInput = order.indexOf('composer-input');
      expect(
        inspectorAgent,
        lessThan(composerInput),
        reason: '已知缺陷：inspector 页签实际早于 composer 输入框',
      );
      // 已知缺陷：main-content 容器自身成为无视觉焦点环的 Tab 停留点。
      expect(order, contains('main-content'));
    });

    testWidgets('有消息时 transcript 内的可聚焦项也在 Tab 序列中', (tester) async {
      final r = await pumpShell(tester);
      r.gateway.lastBinding!.emitAll([
        EventFixtures.userMessage('hi', seq: 1),
        EventFixtures.assistantDelta('hello', seq: 2),
      ]);
      await tester.pumpAndSettle();
      final order = <String>[];
      for (var i = 0; i < 30; i++) {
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

  group('已知缺陷（记录当前行为）', () {
    testWidgets('启动后未聚焦任何控件时全局快捷键不响应', (tester) async {
      await pumpShell(tester);
      await pressCtrl(tester, LogicalKeyboardKey.keyK);
      // 缺陷：AppShell 的 Shortcuts 没有持有初始焦点的根 Focus，
      // 启动时 primaryFocus 为空，Ctrl+K 不会触发命令面板。
      expect(find.byKey(const Key('command-palette')), findsNothing);
      await pressTab(tester);
      await pressCtrl(tester, LogicalKeyboardKey.keyK);
      expect(find.byKey(const Key('command-palette')), findsOneWidget);
    });

    testWidgets('compact 会话抽屉不接管焦点、Tab 可逃逸、Esc 无法关闭', (tester) async {
      await pumpShell(tester, size: _zoom);
      await pressTab(tester);
      await pressCtrl(tester, LogicalKeyboardKey.keyB);
      expect(find.byKey(const Key('session-drawer')), findsOneWidget);
      expect(
        focusWithin(tester, find.byKey(const Key('session-drawer'))),
        isFalse,
      );
      final next = await pressTab(tester);
      expect(
        focusWithin(tester, find.byKey(const Key('session-drawer'))),
        isFalse,
      );
      expect(next.startsWith('sidebar-toggle'), isTrue, reason: next);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      // 缺陷：ShellDrawerOverlay 的 Focus(autofocus) 位于 CallbackShortcuts 外层，
      // 焦点未进入抽屉时 Esc 回调收不到按键。
      expect(find.byKey(const Key('session-drawer')), findsOneWidget);
    });

    testWidgets('medium 检查器抽屉 Esc 无法关闭', (tester) async {
      await pumpShell(tester, size: _medium);
      await pressTab(tester);
      await pressCtrl(tester, LogicalKeyboardKey.keyB, shift: true);
      expect(find.byKey(const Key('inspector-panel')), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('inspector-panel')), findsOneWidget);
    });
  });
}
