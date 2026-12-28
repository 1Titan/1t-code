import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/composer/composer_bar.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

import '../support/support.dart';

const Map<String, String> _messages = {
  'gui.composer.placeholder': 'Type a message, or type / for commands',
  'gui.composer.placeholder.orchestrator':
      'Describe your wish, or type / for commands',
  'gui.composer.disabled.hint': 'Complete setup to start chatting',
  'gui.composer.send': 'Send',
  'gui.composer.stop': 'Stop',
  'gui.composer.shortcut.send': 'Enter to send',
  'gui.composer.shortcut.newline': 'Shift+Enter for a new line',
  'gui.composer.shortcut.slash': 'Press / for commands',
  'gui.composer.shortcut.palette': 'Ctrl+K for command palette',
  'gui.composer.error.submitFailed':
      'Failed to send the message. Check your connection and try again.',
  'gui.composer.error.unknownCommand':
      'Unknown command /{name}. Type /help to see available commands.',
  'gui.shared.close': 'Close',
  'gui.slash.empty': 'No matching commands. Press Esc to close.',
  'gui.slash.source.builtin': 'Built-in',
  'gui.slash.source.custom': 'Custom',
  'gui.slash.source.skill': 'Skill',
  'gui.thinking.label': 'Thinking',
  'gui.thinking.shortLabel': 'Thinking',
  'gui.thinking.off': 'Off',
  'gui.thinking.low': 'Low',
  'gui.thinking.medium': 'Medium',
  'gui.thinking.high': 'High',
  'gui.thinking.max': 'Max',
  'thinking.desc.off': 'No extended thinking; answer directly',
  'thinking.desc.low': 'Light thinking',
  'thinking.desc.medium': 'Balanced thinking',
  'thinking.desc.high': 'Deep thinking',
  'thinking.desc.max': 'Maximum budget',
  'gui.cmd.help': 'Show help and shortcuts',
  'gui.cmd.clear': 'Clear the transcript on screen',
  'gui.cmd.new': 'Start a new session',
  'gui.cmd.mode': 'Switch permission mode',
  'gui.cmd.model': 'Switch model',
  'gui.cmd.thinking': 'Adjust thinking level',
  'gui.cmd.resume': 'Resume a past session',
  'gui.cmd.compact': 'Compact context',
  'gui.cmd.stats': 'Show session stats',
  'gui.cmd.context': 'Show context usage',
  'gui.cmd.cost': 'Show usage and cost',
  'gui.cmd.todos': 'Show the to-do list',
  'gui.cmd.skills': 'List available skills',
  'gui.cmd.agents': 'List subagent definitions',
  'gui.cmd.mcp': 'Show MCP server status',
  'gui.cmd.doctor': 'Environment and capability self-check',
  'gui.cmd.permissions': 'View permission rules',
  'gui.cmd.orchestrator': 'Multi-agent wish mode: /orchestrator <wish>',
  'gui.cmd.exit': 'Quit the app',
};

const _inputKey = Key('composer-input');
const _sendKey = Key('composer-send');

void _bindMessages() {
  bindTranslator((key, {vars}) {
    var text = _messages[key] ?? key;
    if (vars != null) {
      vars.forEach((k, v) => text = text.replaceAll('{$k}', v));
    }
    return text;
  });
}

({ChatController chat, FakeEngineBinding binding}) _createChat() {
  final binding = FakeEngineBinding();
  final chat = ChatController(binding: binding, host: FakeChatHost());
  return (chat: chat, binding: binding);
}

Future<void> _pumpComposer(
  WidgetTester tester,
  ChatController chat, {
  bool disabled = false,
  VoidCallback? onOpenPalette,
  VoidCallback? onDismissError,
  Brightness brightness = Brightness.light,
  TextScaler textScaler = TextScaler.noScaling,
  bool disableAnimations = false,
  Size size = const Size(900, 700),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final theme = brightness == Brightness.dark
      ? AppTheme.dark()
      : AppTheme.light();
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: textScaler,
            disableAnimations: disableAnimations,
            size: size,
          ),
          child: Scaffold(
            body: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ComposerBar(
                  chat: chat,
                  disabled: disabled,
                  onOpenPalette: onOpenPalette,
                  onDismissError: onDismissError,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

TextField _field(WidgetTester tester) =>
    tester.widget<TextField>(find.byKey(_inputKey));

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(_inputKey), text);
  await tester.pump();
}

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump();
}

void main() {
  setUp(_bindMessages);

  testWidgets('空消息或纯空白不发送，发送按钮禁用且 Enter 无操作', (tester) async {
    final handle = tester.ensureSemantics();
    final (:chat, :binding) = _createChat();
    addTearDown(chat.dispose);
    await _pumpComposer(tester, chat);

    expect(find.text('Type a message, or type / for commands'), findsOneWidget);
    expect(
      tester.getSemantics(find.byKey(_sendKey)),
      matchesSemantics(
        label: 'Send',
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
      ),
    );
    _field(tester).focusNode!.requestFocus();
    await tester.pump();
    await _key(tester, LogicalKeyboardKey.enter);
    await _type(tester, '   ');
    await _key(tester, LogicalKeyboardKey.enter);
    expect(binding.submitCount, 0);
    expect(binding.submitted, isEmpty);
    handle.dispose();
  });

  testWidgets('字符输入更新输入框与按钮语义，Enter 发送并清空', (tester) async {
    final handle = tester.ensureSemantics();
    final (:chat, :binding) = _createChat();
    addTearDown(chat.dispose);
    await _pumpComposer(tester, chat);

    await _type(tester, 'hello');
    expect(_field(tester).controller!.text, 'hello');
    expect(
      tester.getSemantics(find.byKey(_sendKey)),
      isSemantics(label: 'Send', isButton: true, isEnabled: true),
    );
    await _key(tester, LogicalKeyboardKey.enter);
    await tester.pump();
    expect(binding.submitted, ['hello']);
    expect(_field(tester).controller!.text, isEmpty);
    handle.dispose();
  });

  testWidgets('点击发送按钮提交，Shift+Enter 插入换行且不发送', (tester) async {
    final (:chat, :binding) = _createChat();
    addTearDown(chat.dispose);
    await _pumpComposer(tester, chat);

    await _type(tester, 'line');
    _field(tester).controller!.selection = const TextSelection.collapsed(
      offset: 4,
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await _key(tester, LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(binding.submitCount, 0);
    expect(_field(tester).controller!.text, 'line\n');

    await tester.tap(find.byKey(_sendKey));
    await tester.pump();
    expect(binding.submitted, ['line']);
  });

  testWidgets('IME composing 期间 Enter 与 Ctrl+Enter 不发送', (tester) async {
    final (:chat, :binding) = _createChat();
    addTearDown(chat.dispose);
    await _pumpComposer(tester, chat);
    _field(tester).controller!.value = const TextEditingValue(
      text: 'nihao',
      selection: TextSelection.collapsed(offset: 5),
      composing: TextRange(start: 0, end: 5),
    );
    _field(tester).focusNode!.requestFocus();
    await tester.pump();

    await _key(tester, LogicalKeyboardKey.enter);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await _key(tester, LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(binding.submitCount, 0);
  });

  testWidgets('运行中显示停止按钮并调用 cancel，Enter 不提交', (tester) async {
    final handle = tester.ensureSemantics();
    final (:chat, :binding) = _createChat();
    addTearDown(chat.dispose);
    await _pumpComposer(tester, chat);

    binding.emit(EventFixtures.turnStarted());
    await tester.idle();
    await tester.pump();
    expect(
      tester.getSemantics(find.byKey(_sendKey)),
      isSemantics(label: 'Stop', isButton: true, isEnabled: true),
    );
    expect(find.byTooltip('Stop'), findsOneWidget);
    expect(find.byIcon(Icons.stop_rounded), findsOneWidget);

    await _type(tester, 'queued');
    await _key(tester, LogicalKeyboardKey.enter);
    expect(binding.submitCount, 0);

    await tester.tap(find.byKey(_sendKey));
    await tester.pump();
    expect(binding.cancelCount, 1);
    expect(_field(tester).controller!.text, 'queued');
    handle.dispose();
  });

  testWidgets('disabled 态灰化、显示禁用提示且不响应快捷键与点击', (tester) async {
    final handle = tester.ensureSemantics();
    final (:chat, :binding) = _createChat();
    addTearDown(chat.dispose);
    var opened = 0;
    await _pumpComposer(
      tester,
      chat,
      disabled: true,
      onOpenPalette: () => opened++,
    );
    expect(find.text('Complete setup to start chatting'), findsOneWidget);
    expect(_field(tester).enabled, isFalse);
    expect(
      tester.getSemantics(find.byKey(_sendKey)),
      matchesSemantics(
        label: 'Send',
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
      ),
    );
    await tester.tap(find.byKey(_sendKey), warnIfMissed: false);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await _key(tester, LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(opened, 0);
    expect(binding.submitCount, 0);
    handle.dispose();
  });

  testWidgets('斜杠面板：弹出、过滤、上下键选择、Enter 确认与参数提示项', (tester) async {
    final (:chat, :binding) = _createChat();
    addTearDown(chat.dispose);
    await _pumpComposer(tester, chat);

    await _type(tester, '/');
    expect(find.byKey(const Key('slash-palette')), findsOneWidget);
    expect(find.text('/help'), findsOneWidget);

    await _type(tester, '/mo');
    expect(find.text('/mode'), findsOneWidget);
    expect(find.text('/model'), findsOneWidget);
    expect(find.text('/help'), findsNothing);

    await _key(tester, LogicalKeyboardKey.arrowDown);
    await _key(tester, LogicalKeyboardKey.enter);
    await tester.pump();
    expect(chat.takeDialogRequest()?.kind, ChatDialogKind.modelPicker);
    expect(_field(tester).controller!.text, isEmpty);
    expect(find.byKey(const Key('slash-palette')), findsNothing);

    await _type(tester, '/orch');
    await _key(tester, LogicalKeyboardKey.enter);
    expect(_field(tester).controller!.text, '/orchestrator ');
    expect(find.byKey(const Key('slash-palette')), findsNothing);
    expect(binding.submitCount, 0);
    expect(chat.dialogRequest, isNull);
  });

  testWidgets('斜杠面板：Tab 确认、鼠标点击确认与 Esc 关闭', (tester) async {
    final (:chat, :binding) = _createChat();
    addTearDown(chat.dispose);
    await _pumpComposer(tester, chat);

    await _type(tester, '/he');
    await _key(tester, LogicalKeyboardKey.tab);
    await tester.pump();
    expect(chat.takeDialogRequest()?.kind, ChatDialogKind.help);

    await _type(tester, '/st');
    await tester.tap(find.byKey(const ValueKey('slash-tile-stats')));
    await tester.pump();
    expect(chat.takeDialogRequest()?.kind, ChatDialogKind.stats);

    await _type(tester, '/');
    expect(find.byKey(const Key('slash-palette')), findsOneWidget);
    await _key(tester, LogicalKeyboardKey.escape);
    expect(find.byKey(const Key('slash-palette')), findsNothing);
    expect(_field(tester).controller!.text, '/');
    expect(binding.cancelCount, 0);
  });

  testWidgets('Ctrl+K 调用 onOpenPalette，未提供回调时本地填入斜杠', (tester) async {
    final (:chat, :binding) = _createChat();
    addTearDown(chat.dispose);
    var opened = 0;
    await _pumpComposer(tester, chat, onOpenPalette: () => opened++);
    _field(tester).focusNode!.requestFocus();
    await tester.pump();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await _key(tester, LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(opened, 1);

    final second = _createChat();
    addTearDown(second.chat.dispose);
    await _pumpComposer(tester, second.chat);
    _field(tester).focusNode!.requestFocus();
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await _key(tester, LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(_field(tester).controller!.text, '/');
    expect(find.byKey(const Key('slash-palette')), findsOneWidget);
  });

  testWidgets('未知命令展示内联错误、保留原文并可关闭', (tester) async {
    final handle = tester.ensureSemantics();
    final (:chat, :binding) = _createChat();
    addTearDown(chat.dispose);
    var dismissed = 0;
    await _pumpComposer(tester, chat, onDismissError: () => dismissed++);

    await _type(tester, '/zzz');
    expect(
      find.text('No matching commands. Press Esc to close.'),
      findsOneWidget,
    );
    await _key(tester, LogicalKeyboardKey.enter);
    await tester.pump();
    expect(chat.lastCommandError, 'gui.composer.error.unknownCommand');
    expect(find.byKey(const Key('composer-error')), findsOneWidget);
    expect(
      find.text('Unknown command /zzz. Type /help to see available commands.'),
      findsOneWidget,
    );
    expect(_field(tester).controller!.text, '/zzz');
    expect(find.byKey(const Key('slash-palette')), findsNothing);
    expect(binding.submitCount, 0);

    await tester.tap(find.byKey(const Key('composer-error-dismiss')));
    await tester.pump();
    expect(dismissed, 1);
    expect(chat.lastCommandError, isNull);
    expect(find.byKey(const Key('composer-error')), findsNothing);
    expect(_field(tester).controller!.text, '/zzz');
    handle.dispose();
  });

  testWidgets('发送失败回填草稿并内联显示 submitFailed', (tester) async {
    final (:chat, :binding) = _createChat();
    addTearDown(chat.dispose);
    binding.fail('submit', StateError('boom'));
    await _pumpComposer(tester, chat);

    await _type(tester, 'hello');
    await _key(tester, LogicalKeyboardKey.enter);
    await tester.pump();
    expect(
      find.text(
        'Failed to send the message. Check your connection and try again.',
      ),
      findsOneWidget,
    );
    expect(_field(tester).controller!.text, 'hello');
  });

  testWidgets('切换思考强度经控制器写入绑定', (tester) async {
    final (:chat, :binding) = _createChat();
    addTearDown(chat.dispose);
    await _pumpComposer(tester, chat);
    expect(find.byKey(const Key('thinking-dropdown')), findsOneWidget);
    expect(find.byKey(const Key('thinking-segmented')), findsNothing);
    await tester.tap(find.byKey(const Key('thinking-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('High'));
    await tester.pumpAndSettle();
    expect(binding.thinkingSelections, [ThinkingOption.high]);
  });

  testWidgets('底部提示合并为单行并保留点击打开命令面板', (tester) async {
    final (:chat, :binding) = _createChat();
    addTearDown(chat.dispose);
    var opened = 0;
    await _pumpComposer(tester, chat, onOpenPalette: () => opened++);

    const merged =
        'Enter to send · Shift+Enter for a new line · '
        'Ctrl+K for command palette · Press / for commands';
    expect(find.text(merged), findsOneWidget);
    expect(find.byKey(const Key('composer-hints')), findsOneWidget);
    expect(find.byKey(const Key('composer-palette-hint')), findsOneWidget);
    expect(find.byKey(const Key('composer-slash-hint')), findsNothing);
    final hintText = tester.widget<Text>(
      find.byKey(const Key('composer-palette-hint')),
    );
    expect(hintText.style!.fontSize, AppTokens.light.textMicro);
    expect(hintText.style!.color, AppTokens.light.textMuted);

    await tester.tap(find.byKey(const Key('composer-palette-hint')));
    await tester.pump();
    expect(opened, 1);
  });

  testWidgets('聚焦输入框时卡片边框切换 2px focusRing，无阴影叠层', (tester) async {
    final (:chat, :binding) = _createChat();
    addTearDown(chat.dispose);
    await _pumpComposer(tester, chat);
    BoxDecoration decoration() =>
        tester
                .widget<AnimatedContainer>(
                  find.byKey(const Key('composer-card')),
                )
                .decoration!
            as BoxDecoration;

    final idle = decoration();
    expect((idle.border! as Border).top.color, AppTokens.light.borderHairline);
    expect((idle.border! as Border).top.width, 1);
    expect(idle.boxShadow, isNull);
    expect(idle.color, AppTokens.light.surface);
    expect(idle.borderRadius, BorderRadius.circular(AppTokens.light.radiusLg));

    _field(tester).focusNode!.requestFocus();
    await tester.pumpAndSettle();
    final focused = decoration();
    expect(
      (focused.border! as Border).top.color,
      AppTokens.light.inputBorderFocus,
    );
    expect((focused.border! as Border).top.width, 2);
    expect(focused.boxShadow, isNull);

    _field(tester).focusNode!.unfocus();
    await tester.pumpAndSettle();
    expect(
      (decoration().border! as Border).top.color,
      AppTokens.light.borderHairline,
    );
  });

  testWidgets('单层容器：maxWidth 720 居中、唯一边框、输入无框、无 border+shadow 叠加', (
    tester,
  ) async {
    final (:chat, :binding) = _createChat();
    addTearDown(chat.dispose);
    await _pumpComposer(tester, chat, size: const Size(900, 700));

    final card = find.byKey(const Key('composer-card'));
    expect(tester.getSize(card).width, 720);
    final box = find.descendant(
      of: find.byType(ComposerBar),
      matching: find.byType(DecoratedBox),
    );
    final visibleDecorations = tester
        .widgetList<DecoratedBox>(box)
        .map((widget) => widget.decoration)
        .where((decoration) {
          if (decoration is! BoxDecoration) return false;
          final hasShadow = decoration.boxShadow?.isNotEmpty ?? false;
          return decoration.border != null || hasShadow;
        })
        .toList();
    expect(visibleDecorations.length, 1, reason: '只允许输入卡片一层视觉边框');
    final only = visibleDecorations.single as BoxDecoration;
    expect(only.border, isNotNull);
    expect(only.boxShadow, isNull, reason: 'border 与 shadow 不叠加');

    final field = _field(tester);
    expect(field.decoration!.border, InputBorder.none);
    expect(field.decoration!.enabledBorder, InputBorder.none);
    expect(field.decoration!.focusedBorder, InputBorder.none);
    expect(field.decoration!.filled, isFalse);
    expect(field.maxLines, 8);
    expect(field.minLines, 1);
  });

  testWidgets('工具栏：扁平命令触发与思考按钮无描边，点击触发插入斜杠', (tester) async {
    final (:chat, :binding) = _createChat();
    addTearDown(chat.dispose);
    await _pumpComposer(tester, chat);

    final trigger = find.byTooltip('Press / for commands');
    expect(trigger, findsOneWidget);
    await tester.tap(trigger);
    await tester.pump();
    expect(_field(tester).controller!.text, '/');
    expect(find.byKey(const Key('slash-palette')), findsOneWidget);

    final thinking = find.byKey(const Key('thinking-dropdown'));
    final material = tester.widget<Material>(
      find.descendant(of: thinking, matching: find.byType(Material)).first,
    );
    expect(material.type, MaterialType.transparency);
    expect(material.shape, isNull);
  });

  testWidgets('亮/暗主题关键前景背景对比度达标', (tester) async {
    for (final tokens in [AppTokens.light, AppTokens.dark]) {
      expect(
        _contrast(tokens.textMuted, tokens.surface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(tokens.textMuted, tokens.canvas),
        greaterThanOrEqualTo(4.5),
      );
      expect(_contrast(tokens.text, tokens.surface), greaterThanOrEqualTo(4.5));
      expect(
        _contrast(tokens.primaryOn, tokens.primary),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(tokens.dangerOn, tokens.danger),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(tokens.dangerText, tokens.surface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(tokens.badgeNeutralText, tokens.badgeNeutralBg),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(tokens.focusRing, tokens.surface),
        greaterThanOrEqualTo(3.0),
      );
    }
  });

  testWidgets('亮/暗主题发送按钮：空闲 primary 实心，运行中 danger 停止', (tester) async {
    for (final brightness in Brightness.values) {
      final tokens = brightness == Brightness.dark
          ? AppTokens.dark
          : AppTokens.light;
      final (:chat, :binding) = _createChat();
      addTearDown(chat.dispose);
      await tester.pumpWidget(const SizedBox());
      await _pumpComposer(tester, chat, brightness: brightness);
      await _type(tester, 'hello');
      await tester.pumpAndSettle();
      final idle = tester.widget<AnimatedContainer>(
        find
            .descendant(
              of: find.byKey(_sendKey),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      expect((idle.decoration! as BoxDecoration).color, tokens.primary);

      binding.emit(EventFixtures.turnStarted());
      await tester.idle();
      await tester.pumpAndSettle();
      final running = tester.widget<AnimatedContainer>(
        find
            .descendant(
              of: find.byKey(_sendKey),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      expect((running.decoration! as BoxDecoration).color, tokens.danger);
      expect(find.byIcon(Icons.stop_rounded), findsOneWidget);
    }
  });

  testWidgets('圆形发送按钮：36px 视觉、44px 命中区与箭头图标', (tester) async {
    final (:chat, :binding) = _createChat();
    addTearDown(chat.dispose);
    await _pumpComposer(tester, chat);
    expect(tester.getSize(find.byKey(_sendKey)), const Size(44, 44));
    final visual = find.descendant(
      of: find.byKey(_sendKey),
      matching: find.byType(AnimatedContainer),
    );
    expect(tester.getSize(visual), const Size(36, 36));
    expect(
      find.descendant(
        of: find.byKey(_sendKey),
        matching: find.byIcon(Icons.arrow_upward),
      ),
      findsOneWidget,
    );
  });

  testWidgets('亮/暗主题 + 2.0 文本缩放 + 关闭动画下不溢出', (tester) async {
    for (final brightness in Brightness.values) {
      final (:chat, :binding) = _createChat();
      addTearDown(chat.dispose);
      await _pumpComposer(
        tester,
        chat,
        brightness: brightness,
        textScaler: const TextScaler.linear(2.0),
        disableAnimations: true,
        size: const Size(600, 800),
      );
      await _type(tester, '/');
      expect(find.byKey(const Key('slash-palette')), findsOneWidget);
      await tester.pump();
      expect(
        tester.takeException(),
        isNull,
        reason: '${brightness.name} palette',
      );
      await _type(tester, '/zzz');
      await _key(tester, LogicalKeyboardKey.enter);
      await tester.pump();
      expect(tester.takeException(), isNull, reason: brightness.name);
      expect(find.byKey(const Key('composer-error')), findsOneWidget);
    }
  });

  testWidgets('输入框语义：文本框与提示文案', (tester) async {
    final handle = tester.ensureSemantics();
    final (:chat, :binding) = _createChat();
    addTearDown(chat.dispose);
    await _pumpComposer(tester, chat);
    final node = tester.getSemantics(find.byKey(_inputKey));
    expect(
      node,
      isSemantics(
        isTextField: true,
        label: 'Type a message, or type / for commands',
      ),
    );
    handle.dispose();
  });
}

double _luminance(Color color) {
  final argb = color.toARGB32();
  double channel(int value) {
    final s = value / 255.0;
    return s <= 0.04045
        ? s / 12.92
        : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  }

  final r = channel((argb >> 16) & 0xFF);
  final g = channel((argb >> 8) & 0xFF);
  final b = channel(argb & 0xFF);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

double _contrast(Color foreground, Color background) {
  final a = _luminance(foreground);
  final b = _luminance(background);
  final hi = math.max(a, b);
  final lo = math.min(a, b);
  return (hi + 0.05) / (lo + 0.05);
}
