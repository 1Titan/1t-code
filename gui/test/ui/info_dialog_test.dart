import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/dialogs/info_dialog.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

const Map<String, String> _templates = {
  'gui.dialog.info.title.stats': 'Session stats',
  'gui.dialog.common.close': 'Close',
  'gui.dialog.common.copy': 'Copy',
  'gui.dialog.common.copied': 'Copied',
  'gui.shared.error.unknown': 'unknown',
  'gui.shared.retry': 'Retry',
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

const InfoReport _report = InfoReport(
  kind: InfoKind.stats,
  titleKey: 'gui.dialog.info.title.stats',
  sections: [
    InfoSection(heading: 'Session', lines: ['id: s1', 'model: claude']),
  ],
);

void main() {
  setUpAll(() {
    bindTranslator((key, {vars}) => _templates[key] ?? key);
  });

  testWidgets('renders sections, copies text, then closes', (tester) async {
    final handle = tester.ensureSemantics();
    String? copied;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await _open(tester, const InfoDialog(report: _report));
    expect(find.text('Session stats'), findsOneWidget);
    expect(find.text('Session'), findsOneWidget);
    expect(find.byType(SurfaceCard), findsNothing);
    expect(find.byType(StatusBadge), findsNothing);
    final heading = tester.widget<Text>(find.text('Session'));
    expect(heading.style?.fontSize, 12);
    expect(heading.style?.color, AppTokens.light.textMuted);
    final line = tester
        .widgetList<SelectableText>(find.byType(SelectableText))
        .firstWhere((w) => (w.data ?? '').contains('id: s1'));
    expect(line.style?.fontFamily, AppTokens.fontMono.first);
    expect(line.style?.fontFamilyFallback, AppTokens.fontMono.skip(1).toList());
    await tester.tap(find.byKey(const Key('info-copy')));
    await tester.pumpAndSettle();
    expect(copied, 'Session\nid: s1\nmodel: claude');
    expect(find.bySemanticsLabel('Copied'), findsOneWidget);
    await tester.tap(find.byKey(const Key('info-close')));
    await tester.pumpAndSettle();
    expect(find.byType(InfoDialog), findsNothing);
    handle.dispose();
  });

  testWidgets('error state offers retry', (tester) async {
    var retries = 0;
    await _open(
      tester,
      InfoDialog(report: _report, error: 'offline', onRetry: () => retries++),
    );
    expect(find.text('offline'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(retries, 1);
  });
}
