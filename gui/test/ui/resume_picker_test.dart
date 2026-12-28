import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/dialogs/resume_picker_dialog.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

import '../support/support.dart';

const Map<String, String> _templates = {
  'gui.dialog.resume.title': 'Resume a session',
  'gui.dialog.resume.search': 'Search sessions',
  'gui.dialog.resume.eventsCount': '{count} events',
  'gui.dialog.resume.newSession': 'New session',
  'gui.dialog.resume.fork': 'Fork',
  'gui.dialog.resume.switchFailed': 'Switch failed: {error}',
  'gui.dialog.resume.updatedJustNow': 'Updated just now',
  'gui.dialog.common.cancel': 'Cancel',
  'gui.dialog.common.retry': 'Retry',
  'gui.dialog.common.current': 'Current',
  'gui.shared.current': 'Current',
  'gui.session.empty': 'No sessions in this directory yet',
  'gui.shared.error.unknown': 'unknown',
};

Future<void> _open(WidgetTester tester, Widget dialog) async {
  tester.view.physicalSize = const Size(900, 720);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: AppTheme.light(),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () =>
                  showAppDialog<void>(context: context, builder: (_) => dialog),
              child: const Text('open-dialog'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open-dialog'));
  await tester.pumpAndSettle();
}

SessionSummary _summary(String id, String title) => SessionSummary(
  sessionId: id,
  title: title,
  cwd: '/repo',
  model: 'claude',
  provider: 'anthropic',
  createdAt: DateTime(2026, 12, 1),
  updatedAt: DateTime.now().subtract(const Duration(minutes: 5)),
  eventCount: 3,
);

void main() {
  setUpAll(() {
    bindTranslator((key, {vars}) {
      var text = _templates[key] ?? key;
      for (final entry in (vars ?? const {}).entries) {
        text = text.replaceAll('{${entry.key}}', entry.value);
      }
      return text;
    });
  });

  testWidgets(
    'rows show title, combined meta and current micro label in 52px',
    (tester) async {
      final gateway = FakeEngineGateway()
        ..sessions = [
          _summary('session-aaaa1111', 'Alpha chat'),
          _summary('session-bbbb2222', 'Beta chat'),
        ];
      final controller = SessionController(
        gateway: gateway,
        cwd: '/repo',
        host: FakeSessionHost(),
        debounce: const Duration(milliseconds: 50),
      );
      addTearDown(controller.dispose);
      controller.setActiveSession('session-aaaa1111');
      await _open(
        tester,
        ResumePickerDialog(
          sessions: controller,
          onSelect: (id) async {},
          onNew: () {},
        ),
      );
      expect(find.byKey(const Key('resume-search')), findsOneWidget);
      expect(find.text('Search sessions'), findsOneWidget);
      expect(find.text('Alpha chat'), findsOneWidget);
      expect(find.text('Current'), findsOneWidget);
      expect(find.textContaining('3 events'), findsWidgets);
      expect(find.textContaining(' · '), findsWidgets);
      final row = find.byKey(const ValueKey('session-session-aaaa1111'));
      expect(tester.getSize(row).height, inInclusiveRange(44, 52));
      expect(
        find.descendant(of: row, matching: find.text('Current')),
        findsOneWidget,
      );
      expect(
        tester.getSize(find.byKey(const Key('resume-search'))).height,
        inInclusiveRange(36, 44),
      );
      expect(find.byType(SurfaceCard), findsNothing);
      expect(find.byType(StatusBadge), findsNothing);
    },
  );

  testWidgets('empty state shows message and new session action', (
    tester,
  ) async {
    final gateway = FakeEngineGateway()..sessions = const [];
    final controller = SessionController(
      gateway: gateway,
      cwd: '/repo',
      host: FakeSessionHost(),
      debounce: const Duration(milliseconds: 50),
    );
    addTearDown(controller.dispose);
    var created = 0;
    await _open(
      tester,
      ResumePickerDialog(
        sessions: controller,
        onSelect: (id) async {},
        onNew: () => created++,
      ),
    );
    expect(find.text('No sessions in this directory yet'), findsOneWidget);
    await tester.tap(find.byKey(const Key('resume-new')));
    await tester.pumpAndSettle();
    expect(created, 1);
    expect(find.byType(ResumePickerDialog), findsNothing);
  });
}
