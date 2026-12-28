import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/dialogs/model_picker_dialog.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

const Map<String, String> _templates = {
  'gui.dialog.model.title': 'Choose a model',
  'gui.dialog.model.search': 'Search models',
  'gui.dialog.model.useModel': 'Use this model',
  'gui.dialog.model.manualPlaceholder': 'Enter a model name',
  'gui.dialog.model.loadError': 'Could not load models: {error}',
  'gui.dialog.model.empty': 'No models',
  'gui.dialog.model.switchFailed': 'Switch failed: {error}',
  'gui.dialog.common.retry': 'Retry',
  'gui.dialog.common.cancel': 'Cancel',
  'gui.dialog.common.loading': 'Loading',
  'gui.shared.current': 'Current',
  'gui.shared.error.unknown': 'unknown',
  'gui.dialog.common.current': 'Current',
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
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump();
}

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

  testWidgets('shows skeleton then sticky search and 48px row list', (
    tester,
  ) async {
    final completer = Completer<List<ModelOption>>();
    await _open(
      tester,
      ModelPickerDialog(
        loadModels: () => completer.future,
        currentModel: 'm1',
        onSelect: (id) async {},
      ),
    );
    expect(find.byKey(const Key('model-skeleton')), findsOneWidget);
    completer.complete(const [
      ModelOption(id: 'm1', label: 'Model One'),
      ModelOption(id: 'm2', label: 'Model Two'),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('Search models'), findsOneWidget);
    expect(find.byKey(const Key('model-search')), findsOneWidget);
    expect(find.text('Current'), findsOneWidget);
    final row = find.byKey(const ValueKey('model-option-m1'));
    expect(tester.getSize(row).height, inInclusiveRange(44, 52));
    expect(
      tester.getSize(find.byKey(const Key('model-search'))).height,
      inInclusiveRange(36, 44),
    );
    expect(
      find.descendant(of: row, matching: find.text('Current')),
      findsOneWidget,
    );
    expect(find.byType(SurfaceCard), findsNothing);
    expect(find.byType(StatusBadge), findsNothing);
    final searchTop = tester.getTopLeft(find.byKey(const Key('model-search')));
    final rowTop = tester.getTopLeft(row);
    expect(searchTop.dy, lessThan(rowTop.dy));
  });

  testWidgets('load failure offers retry and manual model input', (
    tester,
  ) async {
    var calls = 0;
    final selected = <String>[];
    await _open(
      tester,
      ModelPickerDialog(
        loadModels: () async {
          calls++;
          if (calls == 1) throw 'offline';
          return const [ModelOption(id: 'm2', label: 'Model Two')];
        },
        currentModel: 'm1',
        onSelect: (id) async => selected.add(id),
      ),
    );
    expect(find.text('Could not load models: offline'), findsOneWidget);
    expect(find.byKey(const Key('model-manual-input')), findsOneWidget);
    await tester.tap(find.byKey(const Key('model-retry')));
    await tester.pumpAndSettle();
    expect(find.text('Model Two'), findsOneWidget);
  });

  testWidgets('arrow keys and Enter select the highlighted model', (
    tester,
  ) async {
    final selected = <String>[];
    await _open(
      tester,
      ModelPickerDialog(
        loadModels: () async => const [
          ModelOption(id: 'm1', label: 'Model One'),
          ModelOption(id: 'm2', label: 'Model Two'),
        ],
        currentModel: 'm1',
        onSelect: (id) async => selected.add(id),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(selected, ['m2']);
  });
}
