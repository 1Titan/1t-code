// Work mode (工作模式 · PPT-first): switching between programming mode
// (`agent`) and work mode (`work`), the per-turn PPT notes injected into
// `KernelTurn.notes`, and the composer's mode picker entry.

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
  _FakeWorkKernel(this.descriptor, {required this.options, this.sid = 'fake-work-session'});

  @override
  final KernelDescriptor descriptor;
  final List<KernelOption> options;
  final String sid;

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
  String? get sessionId => sid;

  @override
  void send(KernelTurn turn) {
    sentTurns.add(turn);
    _events.add(TurnStarted(++_seq, turn.id));
    _events.add(ItemUpserted(++_seq, turn.id, UserMessageItem(text: turn.text)));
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

({
  ChatSession session,
  _FakeWorkKernel kernel,
})
_createSession({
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

void _pickAgent(ChatSession session) => session.modes!.onSelected(
  session.modes!.options.firstWhere((option) => option.id == 'agent'),
);

void main() {
  test('switches between programming and work mode without losing the '
      'conversation', () async {
    final env = _createSession();
    addTearDown(env.session.dispose);

    // Work mode sits right after programming mode, so Shift+Tab moves
    // agent -> work -> ask -> plan.
    expect(env.session.modes!.options.map((o) => o.id), [
      'agent',
      'work',
      'ask',
      'plan',
    ]);
    expect(env.session.isWorkMode, isFalse);
    expect(env.session.selected(KernelChoiceKind.mode), 'agent');

    env.session.send(const ComposerMessage(text: '写一段代码'));
    await pumpEventQueue();
    final itemsBefore = env.session.itemCount;
    expect(itemsBefore, greaterThan(0));

    _pickWork(env.session);
    expect(env.session.isWorkMode, isTrue);
    expect(env.kernel.currentModeId, 'work');
    expect(env.session.modes!.selected.id, 'work');
    expect(env.session.selected(KernelChoiceKind.mode), 'work');
    // The same conversation stays open: same session id and the same items.
    expect(env.session.sessionId, 'fake-work-session');
    expect(env.session.itemCount, itemsBefore);

    env.session.send(const ComposerMessage(text: '做一份 PPT'));
    await pumpEventQueue();
    expect(env.kernel.sentTurns, hasLength(2));
    expect(env.session.itemCount, greaterThan(itemsBefore));

    _pickAgent(env.session);
    expect(env.session.isWorkMode, isFalse);
    expect(env.kernel.currentModeId, 'agent');
    expect(env.session.selected(KernelChoiceKind.mode), 'agent');
    expect(env.session.sessionId, 'fake-work-session');
    expect(env.kernel.sentTurns, hasLength(2));
  });

  test('kernels without a native work option keep work as a local overlay '
      'while the kernel stays in agent', () async {
    final env = _createSession(options: const [_agent, _ask, _plan]);
    addTearDown(env.session.dispose);

    expect(env.session.modes!.options.map((o) => o.id), [
      'agent',
      'work',
      'ask',
      'plan',
    ]);

    // Picking work from plan drops the kernel to agent (programming) but
    // the session reports work mode.
    env.session.modes!.onSelected(
      env.session.modes!.options.firstWhere((o) => o.id == 'plan'),
    );
    expect(env.kernel.currentModeId, 'plan');

    _pickWork(env.session);
    expect(env.session.isWorkMode, isTrue);
    expect(env.kernel.currentModeId, 'agent');
    expect(env.kernel.selectedCalls.last, 'agent');

    _pickAgent(env.session);
    expect(env.session.isWorkMode, isFalse);
    expect(env.kernel.currentModeId, 'agent');
    expect(env.session.modes!.selected.id, 'agent');
  });

  test('restores local work overlay from the session settings', () async {
    final env = _createSession(
      options: const [_agent, _ask, _plan],
      context: const KernelContext(cwd: '/workspace/work', settings: {'mode': 'work'}),
    );
    addTearDown(env.session.dispose);

    expect(env.session.isWorkMode, isTrue);
    expect(env.session.modes!.selected.id, 'work');
    expect(env.kernel.currentModeId, 'agent');
  });

  test('work mode notes go to the kernel with each turn: entry + reminder '
      'once, then exit note back in programming mode', () async {
    final env = _createSession();
    addTearDown(env.session.dispose);

    Iterable<String> workNotesOf(KernelTurn turn) => turn.notes.where(
      (note) => note.contains('Work Mode') || note.contains('工作模式'),
    );

    // Programming mode: no work notes at all.
    env.session.send(const ComposerMessage(text: '普通编程任务'));
    await pumpEventQueue();
    expect(workNotesOf(env.kernel.sentTurns.last), isEmpty);

    // Entering work mode: the full workflow entry note plus the short
    // per-turn reminder are attached to this turn.
    _pickWork(env.session);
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
    expect(
      firstNotes.any((n) => n.contains('工作模式提醒')),
      isTrue,
    );

    // Staying in work mode: only the short reminder next turn, not the
    // full entry note again.
    env.session.send(const ComposerMessage(text: '再改第 4 页'));
    await pumpEventQueue();
    final secondNotes = workNotesOf(env.kernel.sentTurns.last).toList();
    expect(secondNotes, hasLength(1));
    expect(secondNotes.single, contains('工作模式提醒'));
    expect(secondNotes.single, contains('render'));
    expect(secondNotes.single, isNot(contains('强制工作流程')));

    // Back to programming mode: one shot exit note, then nothing.
    _pickAgent(env.session);
    env.session.send(const ComposerMessage(text: '回到写代码'));
    await pumpEventQueue();
    final exitNotes = workNotesOf(env.kernel.sentTurns.last).toList();
    expect(exitNotes, hasLength(1));
    expect(exitNotes.single, contains('已退出工作模式'));

    env.session.send(const ComposerMessage(text: '继续写代码'));
    await pumpEventQueue();
    expect(workNotesOf(env.kernel.sentTurns.last), isEmpty);
  });

  test('entering Orchestrator leaves work mode; picking work from '
      'Orchestrator exits it', () async {
    final store = OrchestratorBoardStore(storage: MemoryOrchestratorBoardStorage());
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

  testWidgets('composer mode picker shows the localized 工作模式 option and '
      'switches to it and back', (tester) async {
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

    expect(env.session.isWorkMode, isFalse);
    final pill = find.byType(ComposerPicker).first;
    expect(
      find.descendant(of: pill, matching: find.text('Agent')),
      findsWidgets,
    );

    // Open the mode picker: the work option is offered in the app language.
    await tester.tap(pill);
    await tester.pumpAndSettle();
    expect(find.text('工作模式'), findsOneWidget);

    await tester.tap(find.text('工作模式'));
    await tester.pumpAndSettle();
    expect(env.session.isWorkMode, isTrue);
    expect(env.kernel.currentModeId, 'work');
    expect(
      find.descendant(of: pill, matching: find.text('工作模式')),
      findsOneWidget,
    );

    // Pick Agent back from the same picker.
    await tester.tap(pill);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agent').last);
    await tester.pumpAndSettle();
    expect(env.session.isWorkMode, isFalse);
    expect(env.kernel.currentModeId, 'agent');
    expect(
      find.descendant(of: pill, matching: find.text('Agent')),
      findsWidgets,
    );
  });
}
