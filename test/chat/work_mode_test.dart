// Work mode (工作模式 · PPT-first): the sidebar work surface
// (`ChatSession.setWorkSurface`) drives `isWorkMode` and the per-turn PPT
// notes injected into `KernelTurn.notes`, while the composer's mode picker no
// longer offers work mode. Legacy local-overlay behaviour is kept for
// kernels whose modes still carry `work`.

import 'dart:async';

import 'package:baocode/chat/chat_models.dart';
import 'package:baocode/chat/chat_screen.dart';
import 'package:baocode/chat/chat_session.dart';
import 'package:baocode/chat/composer/composer_picker.dart';
import 'package:baocode/kernel/agent_kernel.dart';
import 'package:baocode/kernel/kernel_event.dart';
import 'package:baocode/kernel/kernel_types.dart';
import 'package:baocode/l10n/l10n.dart';
import 'package:baocode/orchestrator/orchestrator_runtime.dart';
import 'package:baocode/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _ModeSource implements KernelChoiceSource {
  _ModeSource(this._kernel);

  final _FakeWorkKernel _kernel;

  @override
  List<KernelOption> get options => _kernel.options;

  @override
  String? get selected => _kernel._selectedMode;

  @override
  void select(String id) {
    _kernel.selectedCalls.add(id);
    _kernel._selectedMode = id;
    _kernel._events.add(KernelInfoChanged(++_kernel._seq));
  }
}

class _FakeWorkKernel implements AgentKernel, SelectsMode {
  _FakeWorkKernel(this.descriptor, {required this.options});

  @override
  final KernelDescriptor descriptor;
  final List<KernelOption> options;

  final StreamController<KernelEvent> _events =
      StreamController<KernelEvent>.broadcast();
  final List<KernelTurn> sentTurns = [];
  final List<String> selectedCalls = [];
  int _seq = 0;
  String _selectedMode = 'agent';

  @override
  late final KernelChoiceSource mode = _ModeSource(this);

  String get currentModeId => _selectedMode;

  @override
  Stream<KernelEvent> get events => _events.stream;

  @override
  KernelHealth get health => KernelHealth.ready;

  @override
  String? get sessionId => 'fake-work-session';

  @override
  void send(KernelTurn turn) {
    sentTurns.add(turn);
    _events.add(TurnStarted(++_seq, turn.id));
    _events.add(
      ItemUpserted(++_seq, turn.id, UserMessageItem(text: turn.text)),
    );
    _events.add(TurnEnded(++_seq, turn.id));
  }

  @override
  void answer(String requestId, InteractionAnswer answer) {}

  @override
  void cancel() {}

  @override
  void restart() {}

  @override
  void prepare() {}

  @override
  void release() {}

  @override
  void dispose() {
    unawaited(_events.close());
  }

  @override
  Future<void> get stopped => Future.value();
}

const _agent = KernelOption(
  'agent',
  'Agent',
  Icons.all_inclusive_rounded,
  'Plan, edit and run code',
);
const _ask = KernelOption(
  'ask',
  'Ask',
  Icons.chat_bubble_outline_rounded,
  'Talk it through, suggest changes',
);
const _plan = KernelOption(
  'plan',
  'Plan',
  Icons.checklist_rounded,
  'Research and plan, then build',
);
const _work = KernelOption(
  'work',
  'Work',
  Icons.work_outline,
  'Work on slides and documents (PPT-first)',
);

({ChatSession session, _FakeWorkKernel kernel}) _createSession({
  List<KernelOption> options = const [_agent, _ask, _plan, _work],
  KernelContext context = const KernelContext(cwd: '/workspace/work'),
  OrchestratorBoardStore? boardStore,
}) {
  late _FakeWorkKernel kernel;
  late final KernelDescriptor descriptor;
  descriptor = KernelDescriptor(
    id: 'claude-code',
    label: 'Claude Code',
    icon: Icons.auto_awesome_rounded,
    description: '',
    create: (_) => kernel = _FakeWorkKernel(descriptor, options: options),
  );
  final session = ChatSession(
    kernel: descriptor,
    kernels: [descriptor],
    kernelContext: context,
    historyCount: 0,
    orchestratorBoardStore: boardStore,
  );
  return (session: session, kernel: kernel);
}

void _pickWork(ChatSession session) => session.modes!.onSelected(
  session.modes!.options.firstWhere((option) => option.id == 'work'),
);

void main() {
  test('work surface switch drives isWorkMode without changing the kernel '
      'mode or losing the conversation', () async {
    final env = _createSession();
    addTearDown(env.session.dispose);

    // The session still exposes `work` in its options for compatibility,
    // but only the sidebar surface determines it now.
    expect(env.session.modes!.options.map((o) => o.id), [
      'agent',
      'work',
      'ask',
      'plan',
    ]);
    expect(env.session.workSurface, isFalse);
    expect(env.session.isWorkMode, isFalse);
    expect(env.session.selected(KernelChoiceKind.mode), 'agent');

    env.session.send(const ComposerMessage(text: '写一段代码'));
    await pumpEventQueue();
    final itemsBefore = env.session.itemCount;
    expect(itemsBefore, greaterThan(0));

    env.session.setWorkSurface(true);
    expect(env.session.workSurface, isTrue);
    expect(env.session.isWorkMode, isTrue);
    // The kernel's own mode is left alone: surface is a sidebar state.
    expect(env.kernel.currentModeId, 'agent');
    expect(env.kernel.selectedCalls, isEmpty);
    // The same conversation stays open: same session id and the same items.
    expect(env.session.sessionId, 'fake-work-session');
    expect(env.session.itemCount, itemsBefore);

    env.session.send(const ComposerMessage(text: '做一份 PPT'));
    await pumpEventQueue();
    expect(env.kernel.sentTurns, hasLength(2));
    expect(env.session.itemCount, greaterThan(itemsBefore));

    env.session.setWorkSurface(false);
    expect(env.session.workSurface, isFalse);
    expect(env.session.isWorkMode, isFalse);
    expect(env.kernel.currentModeId, 'agent');
    expect(env.session.sessionId, 'fake-work-session');
    expect(env.kernel.sentTurns, hasLength(2));
  });

  test('kernels without a native work option keep the legacy local overlay '
      'while the kernel stays in agent; the surface replaces it', () async {
    final env = _createSession(options: const [_agent, _ask, _plan]);
    addTearDown(env.session.dispose);

    expect(env.session.modes!.options.map((o) => o.id), [
      'agent',
      'work',
      'ask',
      'plan',
    ]);

    env.session.modes!.onSelected(
      env.session.modes!.options.firstWhere((o) => o.id == 'plan'),
    );
    expect(env.kernel.currentModeId, 'plan');

    _pickWork(env.session);
    expect(env.session.isWorkMode, isTrue);
    expect(env.kernel.currentModeId, 'agent');
    expect(env.kernel.selectedCalls.last, 'agent');

    // Switching the surface on drops the legacy overlay but stays in work
    // mode and keeps the kernel on agent.
    env.session.setWorkSurface(true);
    expect(env.session.isWorkMode, isTrue);
    expect(env.session.workSurface, isTrue);
    expect(env.session.modes!.selected.id, 'agent');
    expect(env.kernel.currentModeId, 'agent');

    env.session.setWorkSurface(false);
    expect(env.session.isWorkMode, isFalse);
  });

  test('restores local work overlay from the session settings', () async {
    final env = _createSession(
      options: const [_agent, _ask, _plan],
      context: const KernelContext(
        cwd: '/workspace/work',
        settings: {'mode': 'work'},
      ),
    );
    addTearDown(env.session.dispose);

    expect(env.session.isWorkMode, isTrue);
    expect(env.session.modes!.selected.id, 'work');
    expect(env.kernel.currentModeId, 'agent');
    expect(env.session.workSurface, isFalse);
  });

  test('work surface notes go to the kernel with each turn: entry + reminder '
      'once, then exit note back in coding mode', () async {
    final env = _createSession();
    addTearDown(env.session.dispose);

    Iterable<String> workNotesOf(KernelTurn turn) => turn.notes.where(
      (note) => note.contains('Work Mode') || note.contains('工作模式'),
    );

    // Programming surface: no work notes at all.
    env.session.send(const ComposerMessage(text: '普通编程任务'));
    await pumpEventQueue();
    expect(workNotesOf(env.kernel.sentTurns.last), isEmpty);

    // Switching the surface on: the full workflow entry note plus the short
    // per-turn reminder are attached to this turn.
    env.session.setWorkSurface(true);
    env.session.send(const ComposerMessage(text: '把第 3 页标题改一下'));
    await pumpEventQueue();
    final firstNotes = workNotesOf(env.kernel.sentTurns.last).toList();
    expect(firstNotes, hasLength(2));
    final entry = firstNotes.firstWhere((n) => n.contains('强制工作流程'));
    expect(entry, contains('工作模式'));
    expect(entry, contains('`ppt`'));
    expect(entry, contains('`ppt_edit`'));
    expect(entry, contains('改前先看'));
    expect(entry, contains('改后必看'));
    expect(entry, contains('渲染'));
    expect(entry, contains('never blind-edit'));
    expect(firstNotes.any((n) => n.contains('工作模式提醒')), isTrue);

    // Staying on the work surface: only the short reminder next turn, not
    // the full entry note again.
    env.session.send(const ComposerMessage(text: '再改第 4 页'));
    await pumpEventQueue();
    final secondNotes = workNotesOf(env.kernel.sentTurns.last).toList();
    expect(secondNotes, hasLength(1));
    expect(secondNotes.single, contains('工作模式提醒'));
    expect(secondNotes.single, contains('render'));
    expect(secondNotes.single, isNot(contains('强制工作流程')));

    // Back to programming surface: one shot exit note, then nothing.
    env.session.setWorkSurface(false);
    env.session.send(const ComposerMessage(text: '回到写代码'));
    await pumpEventQueue();
    final exitNotes = workNotesOf(env.kernel.sentTurns.last).toList();
    expect(exitNotes, hasLength(1));
    expect(exitNotes.single, contains('已退出工作模式'));

    env.session.send(const ComposerMessage(text: '继续写代码'));
    await pumpEventQueue();
    expect(workNotesOf(env.kernel.sentTurns.last), isEmpty);
  });

  test('entering Orchestrator leaves the legacy work overlay; picking work '
      'from Orchestrator exits it', () async {
    final store = OrchestratorBoardStore(
      storage: MemoryOrchestratorBoardStorage(),
    );
    final env = _createSession(boardStore: store);
    addTearDown(env.session.dispose);

    _pickWork(env.session);
    expect(env.session.isWorkMode, isTrue);

    env.session.enterOrchestratorMode();
    expect(env.session.isOrchestratorMode, isTrue);
    expect(env.session.isWorkMode, isFalse);
    expect(env.kernel.currentModeId, 'agent');

    _pickWork(env.session);
    expect(env.session.isOrchestratorMode, isFalse);
    expect(env.session.isWorkMode, isTrue);
    expect(env.kernel.currentModeId, 'work');
  });

  testWidgets('composer mode picker hides 工作模式 and Shift+Tab skips it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1100, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final env = _createSession();
    addTearDown(env.session.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ChatScreen(session: env.session, title: '模式测试'),
      ),
    );
    await tester.pumpAndSettle();

    final pill = find.byType(ComposerPicker).first;
    expect(
      find.descendant(of: pill, matching: find.text('Agent')),
      findsWidgets,
    );

    // Open the mode picker: work mode is not offered here any more.
    await tester.tap(pill);
    await tester.pumpAndSettle();
    expect(find.text('工作模式'), findsNothing);
    expect(find.text('Agent'), findsWidgets);
    expect(find.text('Ask'), findsOneWidget);
    expect(find.text('Plan'), findsOneWidget);

    // Close the picker.
    await tester.tap(pill);
    await tester.pumpAndSettle();

    // Shift+Tab cycles through the visible modes only: agent → ask → plan
    // → Orchestrator → agent.
    Future<String> next() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      return tester
          .widgetList<Text>(
            find.descendant(of: pill, matching: find.byType(Text)),
          )
          .first
          .data!;
    }

    expect(
      [await next(), await next(), await next(), await next()],
      ['Ask', 'Plan', 'Orchestrator', 'Agent'],
    );
    expect(env.session.isWorkMode, isFalse);
  });

  testWidgets('turning the work surface on does not add work to the composer '
      'mode picker', (tester) async {
    tester.view.physicalSize = const Size(1100, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final env = _createSession();
    addTearDown(env.session.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ChatScreen(session: env.session, title: '模式测试'),
      ),
    );
    await tester.pumpAndSettle();

    env.session.setWorkSurface(true);
    await tester.pumpAndSettle();
    expect(env.session.isWorkMode, isTrue);
    final pill = find.byType(ComposerPicker).first;
    // The pill keeps showing the real kernel mode (Agent); work lives in the
    // sidebar switch instead of the composer.
    expect(
      find.descendant(of: pill, matching: find.text('Agent')),
      findsWidgets,
    );
    await tester.tap(pill);
    await tester.pumpAndSettle();
    expect(find.text('工作模式'), findsNothing);
    expect(find.text('Ask'), findsOneWidget);
    expect(find.text('Plan'), findsOneWidget);
  });
}
