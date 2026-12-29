// The "编程 | 工作" sidebar switch (WorkSurfaceToggle): labels, selected
// state (including semantics), tap callbacks, compact mode, and a minimal
// Sidebar mount proving the switch swaps the sidebar to the PPT work panel
// and back without touching the workspace's conversations.

import 'dart:io';

import 'package:baocode/l10n/l10n.dart';
import 'package:baocode/sidebar/sidebar.dart';
import 'package:baocode/sidebar/work_surface_toggle.dart';
import 'package:baocode/theme/app_theme.dart';
import 'package:baocode/workmode/workmode.dart';
import 'package:baocode/workspace/workspace.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../workmode/ppt_test_support.dart';

Widget _wrap(Widget child, {Locale locale = const Locale('zh')}) {
  return MaterialApp(
    theme: buildAppTheme(),
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: Center(child: SizedBox(width: 280, child: child)),
    ),
  );
}

bool? _selectedOf(WidgetTester tester, String key) {
  final semantics = tester
      .widgetList<Semantics>(
        find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(Semantics),
        ),
      )
      .toList();
  for (final s in semantics) {
    if (s.properties.selected != null) return s.properties.selected;
  }
  return null;
}

void main() {
  testWidgets('shows 编程/工作 with the picked segment selected', (tester) async {
    final semantics = tester.ensureSemantics();

    var work = false;
    var calls = <bool>[];
    await tester.pumpWidget(
      _wrap(
        StatefulBuilder(
          builder: (context, setState) => WorkSurfaceToggle(
            work: work,
            onChanged: (value) {
              calls.add(value);
              setState(() => work = value);
            },
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('编程'), findsOneWidget);
    expect(find.text('工作'), findsOneWidget);
    expect(_selectedOf(tester, 'workSurfaceCoding'), isTrue);
    expect(_selectedOf(tester, 'workSurfaceWork'), isFalse);
    // Screen readers get both segments as buttons with labels.
    expect(find.bySemanticsLabel('编程'), findsOneWidget);
    expect(find.bySemanticsLabel('工作'), findsOneWidget);

    // Tapping the already selected segment does not fire.
    await tester.tap(find.byKey(const ValueKey('workSurfaceCoding')));
    await tester.pump();
    expect(calls, isEmpty);

    // Tap 工作 → onChanged(true), selected state flips.
    await tester.tap(find.byKey(const ValueKey('workSurfaceWork')));
    await tester.pump();
    expect(calls, [true]);
    expect(_selectedOf(tester, 'workSurfaceCoding'), isFalse);
    expect(_selectedOf(tester, 'workSurfaceWork'), isTrue);
    expect(work, isTrue);

    // Tap 编程 → onChanged(false), back to coding.
    await tester.tap(find.byKey(const ValueKey('workSurfaceCoding')));
    await tester.pump();
    expect(calls, [true, false]);
    expect(_selectedOf(tester, 'workSurfaceCoding'), isTrue);
    expect(_selectedOf(tester, 'workSurfaceWork'), isFalse);

    final node = tester.getSemantics(
      find.byKey(const ValueKey('workSurfaceWork')),
    );
    expect(node.label, contains('工作'));
    semantics.dispose();
  });

  testWidgets('labels follow the app language (en: Code / Work)', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        WorkSurfaceToggle(work: true, onChanged: (_) {}),
        locale: const Locale('en'),
      ),
    );
    await tester.pump();
    expect(find.text('Code'), findsOneWidget);
    expect(find.text('Work'), findsOneWidget);
    expect(_selectedOf(tester, 'workSurfaceCoding'), isFalse);
    expect(_selectedOf(tester, 'workSurfaceWork'), isTrue);
  });

  testWidgets('compact mode is a single toggle button', (tester) async {
    final semantics = tester.ensureSemantics();

    Semantics toggleSemantics() => tester
        .widgetList<Semantics>(
          find.descendant(
            of: find.byType(WorkSurfaceToggle),
            matching: find.byType(Semantics),
          ),
        )
        .firstWhere((s) => s.properties.toggled != null);

    var work = false;
    await tester.pumpWidget(
      _wrap(
        StatefulBuilder(
          builder: (context, setState) => WorkSurfaceToggle(
            work: work,
            compact: true,
            onChanged: (value) => setState(() => work = value),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('编程'), findsNothing);
    expect(find.byIcon(Icons.code), findsOneWidget);
    expect(toggleSemantics().properties.toggled, isFalse);
    expect(toggleSemantics().properties.button, isTrue);

    await tester.tap(find.byIcon(Icons.code));
    await tester.pump();
    expect(work, isTrue);
    expect(find.byIcon(Icons.work_outline), findsOneWidget);
    expect(toggleSemantics().properties.toggled, isTrue);
    semantics.dispose();
  });

  testWidgets('Sidebar mount: the switch swaps the regular list for the PPT '
      'work panel and back, and syncs open conversations', (tester) async {
    tester.view.physicalSize = const Size(900, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final workspace = Workspace.mock();
    addTearDown(workspace.dispose);
    final tmp = Directory.systemTemp.createTempSync('wm-toggle-sidebar-');
    addTearDown(() {
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    });
    final controller = PptWorkController(
      service: FakePptService(tempRoot: tmp),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Row(
            children: [
              SizedBox(
                width: 300,
                height: 820,
                child: Sidebar(
                  workspace: workspace,
                  onCollapse: () {},
                  pptController: controller,
                ),
              ),
              const Expanded(child: SizedBox.shrink()),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('编程'), findsOneWidget);
    expect(find.text('工作'), findsOneWidget);
    expect(find.text('PPT 工作台'), findsNothing);
    expect(workspace.isWorkSurface, isFalse);

    // Switch to the work surface: the PPT panel replaces the regular list.
    await tester.tap(find.byKey(const ValueKey('workSurfaceWork')));
    await tester.pump();
    await tester.pump();
    expect(workspace.isWorkSurface, isTrue);
    expect(find.text('PPT 工作台'), findsOneWidget);
    expect(find.text('在对话中让模型创建或修改 PPT，或点击新建/打开'), findsOneWidget);
    for (final thread in workspace.threads) {
      if (thread.isOpen) expect(thread.session.workSurface, isTrue);
    }

    // The switch back restores the regular sidebar without losing threads.
    final threadCount = workspace.threads.length;
    await tester.tap(find.byKey(const ValueKey('workSurfaceCoding')));
    await tester.pump();
    await tester.pump();
    expect(workspace.isWorkSurface, isFalse);
    expect(find.text('PPT 工作台'), findsNothing);
    expect(workspace.threads.length, threadCount);
    for (final thread in workspace.threads) {
      if (thread.isOpen) expect(thread.session.workSurface, isFalse);
    }

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
