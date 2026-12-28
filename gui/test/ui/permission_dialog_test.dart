import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/dialogs/permission_dialog.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

const Map<String, String> _templates = {
  'gui.dialog.permission.title': 'Allow?',
  'gui.dialog.permission.queue': '{current} / {total}',
  'gui.dialog.permission.reason': 'Reason',
  'gui.dialog.permission.inputSummary': 'params {count}',
  'gui.dialog.permission.allowOnce': 'Allow once',
  'gui.dialog.permission.allowAlways': 'Always allow',
  'gui.dialog.permission.deny': 'Deny',
  'gui.dialog.permission.risk.low': 'Low risk',
  'gui.dialog.permission.risk.medium': 'Medium risk',
  'gui.dialog.permission.risk.high': 'High risk',
  'gui.dialog.permission.risk.low.hint': 'Low risk: read-only',
  'gui.dialog.permission.risk.medium.hint': 'Medium risk: writes files',
  'gui.dialog.permission.risk.high.hint': 'High risk: may modify system',
};

/// 语法高亮辅助：按模板表翻译。
String _tr(String key) => _templates[key] ?? key;

PermissionRequestView _request(RiskLevel risk) => PermissionRequestView(
  id: 'p1',
  tool: 'Bash',
  target: 'ls -la',
  reason: 'inspect files',
  risk: risk,
  input: const {'command': 'ls -la'},
);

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

  testWidgets('risk bar has 2px tone line, icon, label and hint text', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final cases = <(RiskLevel, String, String, IconData, Color)>[
      (
        RiskLevel.low,
        'Low risk',
        _tr('gui.dialog.permission.risk.low.hint'),
        Icons.verified_user_outlined,
        AppTokens.light.success,
      ),
      (
        RiskLevel.medium,
        'Medium risk',
        _tr('gui.dialog.permission.risk.medium.hint'),
        Icons.warning_amber_rounded,
        AppTokens.light.warning,
      ),
      (
        RiskLevel.high,
        'High risk',
        _tr('gui.dialog.permission.risk.high.hint'),
        Icons.error_outline,
        AppTokens.light.danger,
      ),
    ];
    for (final (risk, label, hint, icon, color) in cases) {
      await _open(
        tester,
        PermissionDialog(
          request: _request(risk),
          onAnswer: (id, allow, {always = false}) async {},
        ),
      );
      final banner = find.byKey(const Key('permission-risk-banner'));
      expect(find.descendant(of: banner, matching: find.text(label)), findsOne);
      expect(find.descendant(of: banner, matching: find.text(hint)), findsOne);
      expect(
        find.descendant(of: banner, matching: find.byIcon(icon)),
        findsOne,
      );
      final bar = find.descendant(
        of: banner,
        matching: find.byWidgetPredicate(
          (w) => w is ColoredBox && w.color == color,
        ),
      );
      expect(bar, findsOne);
      expect(tester.getSize(bar).width, 2);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
    }
    handle.dispose();
  });

  testWidgets('high risk focuses deny and Enter denies', (tester) async {
    final answers = <(bool, bool)>[];
    await _open(
      tester,
      PermissionDialog(
        request: _request(RiskLevel.high),
        queueLength: 2,
        onAnswer: (id, allow, {always = false}) async {
          answers.add((allow, always));
        },
      ),
    );
    expect(find.byKey(const Key('permission-queue')), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(answers, [(false, false)]);
    expect(find.byType(PermissionDialog), findsNothing);
  });

  testWidgets('meets text contrast guideline in light theme', (tester) async {
    final handle = tester.ensureSemantics();
    await _open(
      tester,
      PermissionDialog(
        request: _request(RiskLevel.low),
        onAnswer: (id, allow, {always = false}) async {},
      ),
    );
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });
}
