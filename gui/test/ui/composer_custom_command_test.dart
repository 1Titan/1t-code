import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/composer/composer_bar.dart';
import 'package:one_t_code_gui/src/ui/features/composer/slash_palette.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

import '../support/support.dart';

const Map<String, String> _messages = {
  'gui.composer.placeholder': 'Type a message, / for commands',
  'gui.composer.placeholder.orchestrator': 'Describe your wish, / for commands',
  'gui.composer.disabled.hint': 'Complete setup to start chatting',
  'gui.composer.send': 'Send',
  'gui.composer.stop': 'Stop',
  'gui.composer.shortcut.send': 'Enter to send',
  'gui.composer.shortcut.newline': 'Shift+Enter for a new line',
  'gui.composer.shortcut.slash': '/ for commands',
  'gui.composer.shortcut.palette': 'Ctrl+K to open the command palette',
  'gui.composer.error.submitFailed':
      'Failed to send the message. Check your connection and try again.',
  'gui.composer.error.unknownCommand':
      'Unknown command /{name}. Type /help to see available commands.',
  'gui.slash.empty': 'No matching commands. Press Esc to close.',
  'gui.slash.source.builtin': 'Built-in',
  'gui.slash.source.custom': 'Custom',
  'gui.slash.source.skill': 'Skill',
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
};

const _inputKey = Key('composer-input');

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
  binding.customCommandsResult.addAll(const [
    CustomCommandInfo(
      name: 'review',
      description: 'Review current changes',
      isSkill: false,
    ),
    CustomCommandInfo(
      name: 'release',
      description: 'Prepare a release',
      isSkill: true,
    ),
  ]);
  binding.expansions['review'] = 'Expanded review prompt';
  binding.expansions['release'] = 'Expanded release prompt';
  final chat = ChatController(binding: binding, host: FakeChatHost());
  return (chat: chat, binding: binding);
}

Future<void> _pumpComposer(WidgetTester tester, ChatController chat) async {
  tester.view.physicalSize = const Size(900, 700);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [ComposerBar(chat: chat)],
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(_inputKey), text);
  await tester.pumpAndSettle();
}

void main() {
  setUp(_bindMessages);
  tearDown(() => bindTranslator((key, {vars}) => key));

  testWidgets('输入 / 时斜杠面板合并自定义命令与 skill 命令', (tester) async {
    final (:chat, :binding) = _createChat();
    addTearDown(chat.dispose);
    await _pumpComposer(tester, chat);

    await _type(tester, '/');
    final palette = tester.widget<SlashPalette>(find.byType(SlashPalette));
    expect(
      palette.items.where((item) => item.id == 'review').single.source,
      SlashPaletteSource.custom,
    );
    expect(
      palette.items.where((item) => item.id == 'release').single.source,
      SlashPaletteSource.skill,
    );

    await _type(tester, '/rev');
    expect(find.byKey(const ValueKey('slash-tile-review')), findsOneWidget);
    expect(find.text('/review'), findsOneWidget);
    expect(find.text('Review current changes'), findsOneWidget);
    expect(find.text('Custom'), findsOneWidget);
    expect(find.text('Skill'), findsNothing);
    expect(find.byKey(const ValueKey('slash-tile-release')), findsNothing);
    expect(find.byKey(const ValueKey('slash-tile-mode')), findsNothing);

    await _type(tester, '/rel');
    expect(find.byKey(const ValueKey('slash-tile-release')), findsOneWidget);
    expect(find.text('Prepare a release'), findsOneWidget);
    expect(find.text('Skill'), findsOneWidget);
    expect(find.text('Custom'), findsNothing);

    await _type(tester, '/zzz');
    expect(
      find.text('No matching commands. Press Esc to close.'),
      findsOneWidget,
    );
  });

  testWidgets('选中自定义命令后提交展开后的内容并清空输入框', (tester) async {
    final (:chat, :binding) = _createChat();
    addTearDown(chat.dispose);
    await _pumpComposer(tester, chat);

    await _type(tester, '/rev');
    await tester.tap(find.byKey(const ValueKey('slash-tile-review')));
    await tester.pumpAndSettle();

    expect(binding.expandedCommands, [(name: 'review', args: '')]);
    expect(binding.submitted, ['Expanded review prompt']);
    expect(
      tester.widget<TextField>(find.byKey(_inputKey)).controller!.text,
      isEmpty,
    );
    expect(find.byKey(const Key('slash-palette')), findsNothing);
  });

  testWidgets('键盘 Enter 确认自定义命令，直接输入 /name 也能展开提交', (tester) async {
    final (:chat, :binding) = _createChat();
    addTearDown(chat.dispose);
    await _pumpComposer(tester, chat);

    await _type(tester, '/release');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(binding.submitted, ['Expanded release prompt']);

    await _type(tester, '/review focus');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(binding.expandedCommands.last, (name: 'review', args: 'focus'));
    expect(binding.submitted, [
      'Expanded release prompt',
      'Expanded review prompt',
    ]);
  });

  testWidgets('自定义命令列表加载失败时静默降级为内置命令', (tester) async {
    final binding = FakeEngineBinding();
    binding.fail('customCommands', StateError('boom'));
    final chat = ChatController(binding: binding, host: FakeChatHost());
    addTearDown(chat.dispose);
    await _pumpComposer(tester, chat);

    await _type(tester, '/');
    expect(find.byKey(const ValueKey('slash-tile-mode')), findsOneWidget);
    expect(find.byKey(const ValueKey('slash-tile-review')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('loadCustomCommands 缓存结果，失败返回空列表且不抛出', () async {
    final binding = FakeEngineBinding();
    binding.customCommandsResult.add(
      const CustomCommandInfo(
        name: 'review',
        description: 'Review current changes',
        isSkill: false,
      ),
    );
    final chat = ChatController(binding: binding, host: FakeChatHost());
    addTearDown(chat.dispose);

    final first = await chat.loadCustomCommands();
    final second = await chat.loadCustomCommands();
    expect(first.single.name, 'review');
    expect(identical(first, second), isTrue);
    expect(binding.calls.where((c) => c == 'customCommands').length, 1);

    final failing = FakeEngineBinding();
    failing.fail('customCommands', StateError('boom'));
    final failingChat = ChatController(binding: failing, host: FakeChatHost());
    addTearDown(failingChat.dispose);
    expect(await failingChat.loadCustomCommands(), isEmpty);
  });

  test('runCustomCommand 未命中返回 false，未附着也不抛出', () async {
    final binding = FakeEngineBinding();
    binding.expansions['review'] = 'Expanded review prompt';
    final chat = ChatController(binding: binding, host: FakeChatHost());
    addTearDown(chat.dispose);

    expect(await chat.runCustomCommand('/missing arg'), isFalse);
    expect(binding.submitted, isEmpty);
    expect(await chat.runCustomCommand('not-a-slash'), isFalse);

    final detached = ChatController(binding: binding, host: FakeChatHost());
    detached.detach();
    addTearDown(detached.dispose);
    expect(await detached.runCustomCommand('/review'), isFalse);
  });
}
