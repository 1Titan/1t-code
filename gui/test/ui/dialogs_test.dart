import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/infrastructure/engine_gateway.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/dialogs/info_dialog.dart';
import 'package:one_t_code_gui/src/ui/features/dialogs/model_picker_dialog.dart';
import 'package:one_t_code_gui/src/ui/features/dialogs/permission_dialog.dart';
import 'package:one_t_code_gui/src/ui/features/dialogs/question_dialog.dart';
import 'package:one_t_code_gui/src/ui/features/dialogs/resume_picker_dialog.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

import '../support/support.dart';

const Map<String, String> _templates = {
  'gui.dialog.permission.queue': '{current}/{total}',
  'gui.dialog.permission.inputSummary': 'params {count}',
  'gui.dialog.permission.modelNote': 'model note: {note}',
  'gui.dialog.permission.submitError': 'submit failed: {error}',
  'gui.dialog.resume.eventsCount': '{count} events',
  'gui.dialog.resume.switchFailed': 'switch failed: {error}',
  'gui.dialog.model.loadError': 'load failed: {error}',
  'gui.dialog.model.switchFailed': 'model failed: {error}',
  'gui.shared.error.unknown': 'unknown error',
  'gui.shared.announce.copied': 'copied announce',
  'gui.dialog.permission.allowOnce': 'Allow once',
  'gui.dialog.permission.allowAlways': 'Always allow',
  'gui.dialog.permission.deny': 'Deny',
  'gui.dialog.permission.risk.low': 'Low risk',
  'gui.dialog.permission.risk.medium': 'Medium risk',
  'gui.dialog.permission.risk.high': 'High risk',
  'gui.dialog.permission.risk.low.hint': 'Low risk: read-only',
  'gui.dialog.permission.risk.medium.hint': 'Medium risk: writes files',
  'gui.dialog.permission.risk.high.hint': 'High risk: may modify system',
  'gui.dialog.permission.allowAlwaysHint': 'allow always hint',
  'gui.dialog.permission.redacted': 'Redacted',
  'gui.dialog.resume.updatedJustNow': 'Updated just now',
  'gui.dialog.question.empty': 'No options available',
  'gui.dialog.model.empty': 'No models',
  'gui.dialog.question.other': 'Other',
  'gui.dialog.question.submit': 'Submit',
  'gui.dialog.common.cancel': 'Cancel',
  'gui.dialog.common.close': 'Close',
  'gui.dialog.common.copy': 'Copy',
  'gui.dialog.common.copied': 'Copied',
  'gui.dialog.common.current': 'Current',
  'gui.dialog.model.useModel': 'Use model',
  'gui.dialog.resume.newSession': 'New session',
  'gui.dialog.resume.fork': 'Fork',
  'gui.shared.current': 'Current',
};

void _bindTestTranslator() {
  bindTranslator((key, {vars}) {
    var text = _templates[key] ?? key;
    if (vars != null) {
      for (final entry in vars.entries) {
        text = text.replaceAll('{${entry.key}}', entry.value);
      }
    }
    return text;
  });
}

Future<void> _pumpHost(
  WidgetTester tester, {
  required WidgetBuilder dialog,
  Brightness brightness = Brightness.light,
  bool disableAnimations = false,
  TextScaler textScaler = TextScaler.noScaling,
  Size size = const Size(900, 700),
  FocusNode? trigger,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final theme = brightness == Brightness.dark
      ? AppTheme.dark()
      : AppTheme.light();
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: theme,
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: textScaler,
            disableAnimations: disableAnimations,
            size: size,
          ),
          child: Scaffold(
            body: Center(
              child: ElevatedButton(
                focusNode: trigger,
                onPressed: () =>
                    showAppDialog<void>(context: context, builder: dialog),
                child: const Text('open-dialog'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.text('open-dialog'));
  await tester.pumpAndSettle();
}

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

bool _selectableContains(WidgetTester tester, String needle) {
  for (final element in find.byType(SelectableText).evaluate()) {
    final widget = element.widget as SelectableText;
    final text = widget.textSpan?.toPlainText() ?? widget.data ?? '';
    if (text.contains(needle)) return true;
  }
  return false;
}

PermissionRequestView _request({
  RiskLevel risk = RiskLevel.low,
  Map<String, dynamic>? input,
  String? modelNote,
}) => PermissionRequestView(
  id: 'p1',
  tool: 'Bash',
  target: 'rm -rf build',
  reason: 'clean build output',
  risk: risk,
  input: input ?? const {'command': 'ls', 'apiKey': 'sk-secret-1234'},
  modelNote: modelNote,
);

void main() {
  setUpAll(_bindTestTranslator);

  group('PermissionDialog', () {
    testWidgets('renders details, risk, queue and redacts secrets', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final trigger = FocusNode();
      addTearDown(trigger.dispose);
      await _pumpHost(
        tester,
        trigger: trigger,
        dialog: (_) => PermissionDialog(
          request: _request(modelNote: 'needs cleanup'),
          currentIndex: 2,
          queueLength: 3,
          onAnswer: (id, allow, {always = false}) async {},
        ),
      );
      await _open(tester);
      expect(find.byType(PermissionDialog), findsOneWidget);
      expect(find.text('Bash'), findsOneWidget);
      expect(find.text('rm -rf build'), findsOneWidget);
      expect(find.text('clean build output'), findsOneWidget);
      expect(find.text('Low risk: read-only'), findsOneWidget);
      expect(find.text('2/3'), findsOneWidget);
      expect(find.textContaining('needs cleanup'), findsOneWidget);
      expect(find.bySemanticsLabel('2/3'), findsOneWidget);
      expect(find.text('Allow once'), findsOneWidget);
      expect(find.text('Always allow'), findsOneWidget);
      expect(find.text('Deny'), findsWidgets);
      expect(find.textContaining('sk-secret-1234'), findsNothing);
      await tester.tap(find.text('params 2'));
      await tester.pumpAndSettle();
      expect(_selectableContains(tester, '••••••'), isTrue);
      expect(_selectableContains(tester, 'sk-secret-1234'), isFalse);
      expect(find.text(tr('gui.dialog.permission.redacted')), findsOneWidget);
      handle.dispose();
    });

    testWidgets('digit keys answer allow once, always and deny', (
      tester,
    ) async {
      for (final entry in <(LogicalKeyboardKey, bool, bool)>[
        (LogicalKeyboardKey.digit1, true, false),
        (LogicalKeyboardKey.digit2, true, true),
        (LogicalKeyboardKey.digit3, false, false),
      ]) {
        final answers = <(bool, bool)>[];
        await _pumpHost(
          tester,
          dialog: (_) => PermissionDialog(
            request: _request(),
            onAnswer: (id, allow, {always = false}) async {
              answers.add((allow, always));
            },
          ),
        );
        await _open(tester);
        await _press(tester, entry.$1);
        expect(find.byType(PermissionDialog), findsNothing);
        expect(answers, [(entry.$2, entry.$3)]);
      }
    });

    testWidgets('high risk focuses deny and Enter denies', (tester) async {
      final handle = tester.ensureSemantics();
      final answers = <(bool, bool)>[];
      await _pumpHost(
        tester,
        dialog: (_) => PermissionDialog(
          request: _request(risk: RiskLevel.high),
          onAnswer: (id, allow, {always = false}) async {
            answers.add((allow, always));
          },
        ),
      );
      await _open(tester);
      expect(find.text('High risk: may modify system'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsWidgets);
      expect(
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<PermissionDialog>(),
        isNotNull,
      );
      await _press(tester, LogicalKeyboardKey.enter);
      expect(answers, [(false, false)]);
      expect(find.byType(PermissionDialog), findsNothing);
      handle.dispose();
    });

    testWidgets('low risk Enter allows once and Esc denies', (tester) async {
      final answers = <(bool, bool)>[];
      await _pumpHost(
        tester,
        dialog: (_) => PermissionDialog(
          request: _request(),
          onAnswer: (id, allow, {always = false}) async {
            answers.add((allow, always));
          },
        ),
      );
      await _open(tester);
      await _press(tester, LogicalKeyboardKey.enter);
      expect(answers, [(true, false)]);
      expect(find.byType(PermissionDialog), findsNothing);

      answers.clear();
      await _pumpHost(
        tester,
        dialog: (_) => PermissionDialog(
          request: _request(risk: RiskLevel.medium),
          onAnswer: (id, allow, {always = false}) async {
            answers.add((allow, always));
          },
        ),
      );
      await _open(tester);
      expect(find.text('Medium risk: writes files'), findsOneWidget);
      await _press(tester, LogicalKeyboardKey.escape);
      expect(answers, [(false, false)]);
      expect(find.byType(PermissionDialog), findsNothing);
    });

    testWidgets('blocks duplicate submit and holds dark 200% layout', (
      tester,
    ) async {
      final gate = Completer<void>();
      var calls = 0;
      await _pumpHost(
        tester,
        dialog: (_) => PermissionDialog(
          request: _request(risk: RiskLevel.high),
          onAnswer: (id, allow, {always = false}) async {
            calls++;
            await gate.future;
          },
        ),
      );
      await _open(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
      await tester.pump();
      expect(calls, 1);
      expect(find.byType(PermissionDialog), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(PermissionDialog), findsNothing);

      for (final brightness in Brightness.values) {
        await _pumpHost(
          tester,
          brightness: brightness,
          disableAnimations: true,
          textScaler: const TextScaler.linear(2),
          size: const Size(600, 700),
          dialog: (_) => PermissionDialog(
            request: _request(risk: RiskLevel.medium, modelNote: 'note'),
            currentIndex: 1,
            queueLength: 2,
            onAnswer: (id, allow, {always = false}) async {},
          ),
        );
        await _open(tester);
        expect(tester.takeException(), isNull);
        expect(find.byType(PermissionDialog), findsOneWidget);
      }
    });

    testWidgets('risk banner encodes tone with icon, text and 2px bar', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final cases = <(RiskLevel, String, IconData, Color)>[
        (
          RiskLevel.low,
          'Low risk: read-only',
          Icons.verified_user_outlined,
          AppTokens.light.success,
        ),
        (
          RiskLevel.medium,
          'Medium risk: writes files',
          Icons.warning_amber_rounded,
          AppTokens.light.warning,
        ),
        (
          RiskLevel.high,
          'High risk: may modify system',
          Icons.error_outline,
          AppTokens.light.danger,
        ),
      ];
      for (final (risk, hint, icon, color) in cases) {
        await _pumpHost(
          tester,
          dialog: (_) => PermissionDialog(
            request: _request(risk: risk),
            onAnswer: (id, allow, {always = false}) async {},
          ),
        );
        await _open(tester);
        final banner = find.byKey(const Key('permission-risk-banner'));
        expect(banner, findsOneWidget);
        expect(find.text(hint), findsOneWidget);
        expect(
          find.descendant(of: banner, matching: find.byIcon(icon)),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel(hint), findsOneWidget);
        final bar = find.descendant(
          of: banner,
          matching: find.byWidgetPredicate(
            (w) => w is ColoredBox && w.color == color,
          ),
        );
        expect(bar, findsOneWidget);
        expect(tester.getSize(bar).width, 2);
        // 风险条不再是整块卡片：横幅内无阴影/圆角大底。
        expect(
          find.descendant(of: banner, matching: find.byType(SurfaceCard)),
          findsNothing,
        );
        await _press(tester, LogicalKeyboardKey.escape);
      }
      handle.dispose();
    });

    testWidgets('meets text contrast guideline in light theme', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpHost(
        tester,
        dialog: (_) => PermissionDialog(
          request: _request(modelNote: 'note'),
          currentIndex: 1,
          queueLength: 2,
          onAnswer: (id, allow, {always = false}) async {},
        ),
      );
      await _open(tester);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });

    testWidgets('Tab stays inside and Esc restores trigger focus', (
      tester,
    ) async {
      final trigger = FocusNode();
      addTearDown(trigger.dispose);
      await _pumpHost(
        tester,
        trigger: trigger,
        dialog: (_) => PermissionDialog(
          request: _request(),
          onAnswer: (id, allow, {always = false}) async {},
        ),
      );
      trigger.requestFocus();
      await tester.pump();
      await _open(tester);
      for (var i = 0; i < 12; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          FocusManager.instance.primaryFocus?.context
              ?.findAncestorWidgetOfExactType<PermissionDialog>(),
          isNotNull,
          reason: 'Tab #$i escaped the dialog',
        );
      }
      await _press(tester, LogicalKeyboardKey.escape);
      expect(find.byType(PermissionDialog), findsNothing);
      expect(trigger.hasFocus, isTrue);
    });

    testWidgets('submit failure keeps dialog open with inline error', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      var calls = 0;
      await _pumpHost(
        tester,
        dialog: (_) => PermissionDialog(
          request: _request(),
          onAnswer: (id, allow, {always = false}) async {
            calls++;
            throw 'network down';
          },
        ),
      );
      await _open(tester);
      await _press(tester, LogicalKeyboardKey.digit1);
      expect(calls, 1);
      expect(find.byType(PermissionDialog), findsOneWidget);
      expect(find.text('submit failed: network down'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('submit failed')), findsWidgets);
      handle.dispose();
    });
  });

  group('QuestionDialog', () {
    AskUserPrompt prompt({
      List<String>? options,
      bool allowCustom = true,
      AskUserKind kind = AskUserKind.question,
    }) => AskUserPrompt(
      id: 'q1',
      question: 'Which option?',
      options: options,
      allowCustom: allowCustom,
      kind: kind,
    );

    testWidgets('selects an option and Enter submits', (tester) async {
      final answers = <String?>[];
      await _pumpHost(
        tester,
        dialog: (_) => QuestionDialog(
          prompt: prompt(options: const ['Alpha', 'Beta']),
          onAnswer: (id, answer) => answers.add(answer),
        ),
      );
      await _open(tester);
      expect(find.text('Which option?'), findsOneWidget);
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('Beta'), findsOneWidget);
      await tester.tap(find.text('Beta'));
      await tester.pump();
      await _press(tester, LogicalKeyboardKey.enter);
      expect(answers, ['Beta']);
      expect(find.byType(QuestionDialog), findsNothing);
    });

    testWidgets('D-07 Enter on focused option selects and submits', (
      tester,
    ) async {
      final answers = <String?>[];
      await _pumpHost(
        tester,
        dialog: (_) => QuestionDialog(
          prompt: prompt(options: const ['Alpha', 'Beta']),
          onAnswer: (id, answer) => answers.add(answer),
        ),
      );
      await _open(tester);
      await _press(tester, LogicalKeyboardKey.enter);
      expect(answers, ['Alpha']);
      expect(find.byType(QuestionDialog), findsNothing);

      final tabAnswers = <String?>[];
      await _pumpHost(
        tester,
        dialog: (_) => QuestionDialog(
          prompt: prompt(options: const ['Alpha', 'Beta']),
          onAnswer: (id, answer) => tabAnswers.add(answer),
        ),
      );
      await _open(tester);
      await _press(tester, LogicalKeyboardKey.tab);
      await _press(tester, LogicalKeyboardKey.enter);
      expect(tabAnswers, ['Beta']);
      expect(find.byType(QuestionDialog), findsNothing);
    });

    testWidgets('Enter in custom input confirms the typed answer', (
      tester,
    ) async {
      final answers = <String?>[];
      await _pumpHost(
        tester,
        dialog: (_) => QuestionDialog(
          prompt: prompt(options: const ['Alpha']),
          onAnswer: (id, answer) => answers.add(answer),
        ),
      );
      await _open(tester);
      await tester.tap(find.byKey(const ValueKey('question-option-other')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('question-custom-input')),
        '  custom answer  ',
      );
      await tester.pump();
      await _press(tester, LogicalKeyboardKey.enter);
      expect(answers, ['custom answer']);
      expect(find.byType(QuestionDialog), findsNothing);
    });

    testWidgets('custom input disabled when empty and Ctrl+Enter submits', (
      tester,
    ) async {
      final answers = <String?>[];
      await _pumpHost(
        tester,
        dialog: (_) => QuestionDialog(
          prompt: prompt(options: const ['Alpha']),
          onAnswer: (id, answer) => answers.add(answer),
        ),
      );
      await _open(tester);
      await tester.tap(find.byKey(const ValueKey('question-option-other')));
      await tester.pump();
      final input = find.byKey(const Key('question-custom-input'));
      expect(input, findsOneWidget);
      expect(
        tester
            .widget<AppButton>(find.byKey(const Key('question-submit')))
            .onPressed,
        isNull,
      );
      await tester.enterText(input, '  my custom  ');
      await tester.pump();
      expect(
        tester
            .widget<AppButton>(find.byKey(const Key('question-submit')))
            .onPressed,
        isNotNull,
      );
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(answers, ['my custom']);
      expect(find.byType(QuestionDialog), findsNothing);
    });

    testWidgets('Esc returns null and empty options show empty message', (
      tester,
    ) async {
      final answers = <String?>[];
      await _pumpHost(
        tester,
        dialog: (_) => QuestionDialog(
          prompt: prompt(options: const ['Only'], allowCustom: false),
          onAnswer: (id, answer) => answers.add(answer),
        ),
      );
      await _open(tester);
      await _press(tester, LogicalKeyboardKey.escape);
      expect(answers, [null]);
      expect(find.byType(QuestionDialog), findsNothing);

      final emptyAnswers = <String?>[];
      await _pumpHost(
        tester,
        dialog: (_) => QuestionDialog(
          prompt: prompt(options: const [], allowCustom: false),
          onAnswer: (id, answer) => emptyAnswers.add(answer),
        ),
      );
      await _open(tester);
      expect(find.text(tr('gui.dialog.question.empty')), findsOneWidget);
      expect(find.text('Other'), findsNothing);
      await tester.tap(find.byKey(const Key('question-cancel')));
      await tester.pumpAndSettle();
      expect(emptyAnswers, [null]);
    });

    testWidgets('subagent permission variant maps labels and answers', (
      tester,
    ) async {
      final answers = <String?>[];
      await _pumpHost(
        tester,
        dialog: (_) => QuestionDialog(
          prompt: prompt(
            options: const ['允许', '始终允许', '拒绝'],
            allowCustom: false,
            kind: AskUserKind.subagentPermission,
          ),
          onAnswer: (id, answer) => answers.add(answer),
        ),
      );
      await _open(tester);
      expect(find.text(tr('gui.dialog.permission.title')), findsOneWidget);
      expect(find.text('Allow once'), findsOneWidget);
      expect(find.text('Always allow'), findsOneWidget);
      expect(find.text('Deny'), findsOneWidget);
      expect(find.text('Other'), findsNothing);
      await tester.tap(find.text('Always allow'));
      await tester.pump();
      await _press(tester, LogicalKeyboardKey.enter);
      expect(answers, ['始终允许']);
    });

    testWidgets('dark theme and 200% scale do not overflow', (tester) async {
      for (final brightness in Brightness.values) {
        await _pumpHost(
          tester,
          brightness: brightness,
          disableAnimations: true,
          textScaler: const TextScaler.linear(2),
          size: const Size(600, 700),
          dialog: (_) => QuestionDialog(
            prompt: prompt(options: const ['Alpha', 'Beta']),
            onAnswer: (id, answer) {},
          ),
        );
        await _open(tester);
        expect(tester.takeException(), isNull);
        expect(find.text('Alpha'), findsOneWidget);
        await tester.tap(find.text('Beta'));
        await tester.pump();
        await _press(tester, LogicalKeyboardKey.escape);
      }
    });

    testWidgets('Tab stays inside and focus returns to trigger', (
      tester,
    ) async {
      final trigger = FocusNode();
      addTearDown(trigger.dispose);
      await _pumpHost(
        tester,
        trigger: trigger,
        dialog: (_) => QuestionDialog(
          prompt: prompt(options: const ['Alpha', 'Beta']),
          onAnswer: (id, answer) {},
        ),
      );
      trigger.requestFocus();
      await tester.pump();
      await _open(tester);
      for (var i = 0; i < 10; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          FocusManager.instance.primaryFocus?.context
              ?.findAncestorWidgetOfExactType<QuestionDialog>(),
          isNotNull,
          reason: 'Tab #$i escaped',
        );
      }
      await _press(tester, LogicalKeyboardKey.escape);
      expect(trigger.hasFocus, isTrue);
    });
  });

  group('InfoDialog', () {
    InfoReport report({InfoKind kind = InfoKind.stats}) => InfoReport(
      kind: kind,
      titleKey: 'gui.dialog.info.title.${kind.name}',
      sections: const [
        InfoSection(heading: 'Session', lines: ['id: s1', '', 'model: claude']),
        InfoSection(lines: ['cost: \$0.01']),
      ],
    );

    testWidgets('renders sections, copies plain text and announces', (
      tester,
    ) async {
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
      await _pumpHost(tester, dialog: (_) => InfoDialog(report: report()));
      await _open(tester);
      expect(find.text(tr('gui.dialog.info.title.stats')), findsOneWidget);
      expect(find.text('Session'), findsOneWidget);
      expect(_selectableContains(tester, 'id: s1'), isTrue);
      expect(_selectableContains(tester, '—'), isTrue);
      await tester.tap(find.byKey(const Key('info-copy')));
      await tester.pumpAndSettle();
      expect(copied, 'Session\nid: s1\n\nmodel: claude\n\ncost: \$0.01');
      expect(find.bySemanticsLabel('Copied'), findsOneWidget);
      expect(
        tester.takeAnnouncements().map((a) => a.message),
        contains('copied announce'),
      );
      handle.dispose();
    });

    testWidgets('shows loading skeleton then content', (tester) async {
      await _pumpHost(
        tester,
        dialog: (_) => InfoDialog(report: report(), isLoading: true),
      );
      await tester.tap(find.text('open-dialog'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(LoadingState), findsOneWidget);
      expect(find.text('Session'), findsNothing);
      await _pumpHost(tester, dialog: (_) => InfoDialog(report: report()));
      await _open(tester);
      expect(find.text('Session'), findsOneWidget);
    });

    testWidgets('shows error with retry and empty message', (tester) async {
      var retries = 0;
      await _pumpHost(
        tester,
        dialog: (_) => InfoDialog(
          report: report(),
          error: 'offline',
          onRetry: () => retries++,
        ),
      );
      await _open(tester);
      expect(find.text('offline'), findsOneWidget);
      await tester.tap(find.text(tr('gui.shared.retry')));
      await tester.pump();
      expect(retries, 1);

      await _pumpHost(
        tester,
        dialog: (_) => InfoDialog(
          report: const InfoReport(
            kind: InfoKind.skills,
            titleKey: 'gui.dialog.info.title.skills',
            sections: [],
          ),
        ),
      );
      await _open(tester);
      expect(find.text(tr('gui.dialog.info.empty.skills')), findsOneWidget);
    });

    testWidgets('Esc closes, returns focus, scales and dark theme hold', (
      tester,
    ) async {
      final trigger = FocusNode();
      addTearDown(trigger.dispose);
      for (final brightness in Brightness.values) {
        await _pumpHost(
          tester,
          trigger: trigger,
          brightness: brightness,
          disableAnimations: true,
          textScaler: const TextScaler.linear(2),
          size: const Size(600, 700),
          dialog: (_) => InfoDialog(
            report: const InfoReport(
              kind: InfoKind.help,
              titleKey: 'gui.dialog.info.title.help',
              sections: [
                InfoSection(
                  heading: 'A very long heading for scaling checks',
                  lines: [
                    'a very long monospaced line that wraps across multiple lines under 200 percent text scaling to verify scrolling and layout',
                    'second line',
                  ],
                ),
              ],
            ),
          ),
        );
        trigger.requestFocus();
        await tester.pump();
        await _open(tester);
        expect(tester.takeException(), isNull);
        await _press(tester, LogicalKeyboardKey.escape);
        expect(find.byType(InfoDialog), findsNothing);
        expect(trigger.hasFocus, isTrue);
      }
    });
  });

  group('ModelPickerDialog', () {
    const models = [
      ModelOption(id: 'm1', label: 'Model One'),
      ModelOption(id: 'm2', label: 'Model Two'),
      ModelOption(id: 'm3', label: 'Other X'),
    ];

    testWidgets('shows delayed skeleton, filters and selects with keyboard', (
      tester,
    ) async {
      final completer = Completer<List<ModelOption>>();
      final selected = <String>[];
      await _pumpHost(
        tester,
        dialog: (_) => ModelPickerDialog(
          loadModels: () => completer.future,
          currentModel: 'm1',
          onSelect: (id) async => selected.add(id),
        ),
      );
      await tester.tap(find.text('open-dialog'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byKey(const Key('model-skeleton')), findsOneWidget);
      completer.complete(models);
      await tester.pumpAndSettle();
      expect(find.text('Model One'), findsOneWidget);
      expect(find.text('Model Two'), findsOneWidget);
      expect(find.text('Current'), findsOneWidget);
      expect(find.text('Other X'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('model-search')), 'two');
      await tester.pump();
      expect(find.text('Model Two'), findsOneWidget);
      expect(find.text('Model One'), findsNothing);
      await _press(tester, LogicalKeyboardKey.enter);
      expect(selected, ['m2']);
      expect(find.byType(ModelPickerDialog), findsNothing);
    });

    testWidgets('arrow keys move highlight and row tap selects', (
      tester,
    ) async {
      final selected = <String>[];
      await _pumpHost(
        tester,
        dialog: (_) => ModelPickerDialog(
          loadModels: () async => models,
          currentModel: 'm1',
          onSelect: (id) async => selected.add(id),
        ),
      );
      await _open(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await _press(tester, LogicalKeyboardKey.enter);
      expect(selected, ['m2']);
      expect(find.byType(ModelPickerDialog), findsNothing);

      selected.clear();
      await _pumpHost(
        tester,
        dialog: (_) => ModelPickerDialog(
          loadModels: () async => models,
          currentModel: 'm1',
          onSelect: (id) async => selected.add(id),
        ),
      );
      await _open(tester);
      await tester.tap(find.byKey(const ValueKey('model-option-m3')));
      await tester.pumpAndSettle();
      expect(selected, ['m3']);
      expect(find.byType(ModelPickerDialog), findsNothing);
    });

    testWidgets('load failure shows retry and manual model input', (
      tester,
    ) async {
      var calls = 0;
      final selected = <String>[];
      Future<List<ModelOption>> load() async {
        calls++;
        if (calls == 1) throw 'provider offline';
        return models;
      }

      await _pumpHost(
        tester,
        dialog: (_) => ModelPickerDialog(
          loadModels: load,
          currentModel: 'm1',
          onSelect: (id) async => selected.add(id),
        ),
      );
      await _open(tester);
      expect(find.text('load failed: provider offline'), findsOneWidget);
      await tester.tap(find.byKey(const Key('model-retry')));
      await tester.pumpAndSettle();
      expect(calls, 2);
      expect(find.text('Model One'), findsOneWidget);

      final manualSelected = <String>[];
      Future<List<ModelOption>> failing() async {
        throw 'provider offline';
      }

      await _pumpHost(
        tester,
        dialog: (_) => ModelPickerDialog(
          loadModels: failing,
          currentModel: 'm1',
          onSelect: (id) async => manualSelected.add(id),
        ),
      );
      await _open(tester);
      expect(find.text('Current'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('model-manual-input')),
        'my-model',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('model-use')));
      await tester.pumpAndSettle();
      expect(manualSelected, ['my-model']);
      expect(find.byType(ModelPickerDialog), findsNothing);
    });

    testWidgets('empty list, switch failure and Esc behavior', (tester) async {
      await _pumpHost(
        tester,
        dialog: (_) => ModelPickerDialog(
          loadModels: () async => const [],
          currentModel: null,
          onSelect: (id) async {},
        ),
      );
      await _open(tester);
      expect(find.text(tr('gui.dialog.model.empty')), findsOneWidget);
      expect(find.byKey(const Key('model-manual-input')), findsOneWidget);

      await _pumpHost(
        tester,
        trigger: null,
        dialog: (_) => ModelPickerDialog(
          loadModels: () async => models,
          currentModel: 'm1',
          onSelect: (id) async => throw 'denied',
        ),
      );
      await _open(tester);
      await tester.tap(find.byKey(const ValueKey('model-option-m2')));
      await tester.pumpAndSettle();
      expect(find.text('model failed: denied'), findsOneWidget);
      expect(find.byType(ModelPickerDialog), findsOneWidget);
      await _press(tester, LogicalKeyboardKey.escape);
      expect(find.byType(ModelPickerDialog), findsNothing);
    });

    testWidgets('dark theme, 200% scale and reduced motion do not overflow', (
      tester,
    ) async {
      for (final brightness in Brightness.values) {
        await _pumpHost(
          tester,
          brightness: brightness,
          disableAnimations: true,
          textScaler: const TextScaler.linear(2),
          size: const Size(600, 700),
          dialog: (_) => ModelPickerDialog(
            loadModels: () async => models,
            currentModel: 'm1',
            onSelect: (id) async {},
          ),
        );
        await _open(tester);
        expect(tester.takeException(), isNull);
        expect(find.text('Model One'), findsOneWidget);
        await _press(tester, LogicalKeyboardKey.escape);
      }
    });
  });

  group('ResumePickerDialog', () {
    Future<SessionController> buildController(
      FakeEngineGateway gateway,
      FakeSessionHost host, {
      List<SessionSummary> sessions = const [],
      String? active,
    }) async {
      gateway.sessions = sessions;
      final controller = SessionController(
        gateway: gateway,
        cwd: '/repo',
        host: host,
        debounce: const Duration(milliseconds: 50),
      );
      addTearDown(controller.dispose);
      if (active != null) controller.setActiveSession(active);
      return controller;
    }

    SessionSummary summary(
      String id, {
      String title = '',
      String model = 'claude',
      int events = 4,
      DateTime? updatedAt,
    }) => SessionSummary(
      sessionId: id,
      title: title,
      cwd: '/repo',
      model: model,
      provider: 'anthropic',
      createdAt: DateTime(2026, 12, 1),
      updatedAt:
          updatedAt ?? DateTime.now().subtract(const Duration(minutes: 5)),
      eventCount: events,
    );

    testWidgets('empty state offers new session', (tester) async {
      final gateway = FakeEngineGateway();
      final host = FakeSessionHost();
      final controller = await buildController(gateway, host);
      var created = 0;
      await _pumpHost(
        tester,
        dialog: (_) => ResumePickerDialog(
          sessions: controller,
          onSelect: (id) async {},
          onNew: () => created++,
        ),
      );
      await _open(tester);
      expect(find.text(tr('gui.session.empty')), findsOneWidget);
      await tester.tap(find.byKey(const Key('resume-new')));
      await tester.pumpAndSettle();
      expect(created, 1);
      expect(find.byType(ResumePickerDialog), findsNothing);
    });

    testWidgets('lists sessions, marks current, selects and forks', (
      tester,
    ) async {
      final gateway = FakeEngineGateway();
      final host = FakeSessionHost();
      final controller = await buildController(
        gateway,
        host,
        sessions: [
          summary('session-11111111', title: 'First'),
          summary('session-22222222', title: '', events: 9),
        ],
        active: 'session-11111111',
      );
      final selected = <String>[];
      final forked = <String>[];
      await _pumpHost(
        tester,
        dialog: (_) => ResumePickerDialog(
          sessions: controller,
          onSelect: (id) async => selected.add(id),
          onNew: () {},
          onFork: (id) async => forked.add(id),
        ),
      );
      await _open(tester);
      expect(find.text('First'), findsOneWidget);
      expect(find.text('session-'), findsOneWidget);
      expect(find.text('Current'), findsOneWidget);
      expect(find.textContaining('events'), findsWidgets);

      await tester.tap(find.byKey(const ValueKey('session-session-11111111')));
      await tester.pumpAndSettle();
      expect(selected, isEmpty);
      expect(find.byType(ResumePickerDialog), findsNothing);

      await _open(tester);
      await tester.tap(
        find.byKey(const ValueKey('session-fork-session-22222222')),
      );
      await tester.pumpAndSettle();
      expect(forked, ['session-22222222']);
      expect(find.byType(ResumePickerDialog), findsNothing);

      await _open(tester);
      await tester.tap(find.byKey(const ValueKey('session-session-22222222')));
      await tester.pumpAndSettle();
      expect(selected, ['session-22222222']);
    });

    testWidgets('search debounces through controller and shows loading', (
      tester,
    ) async {
      final gateway = FakeEngineGateway();
      final host = FakeSessionHost();
      final controller = await buildController(
        gateway,
        host,
        sessions: [summary('s1', title: 'Alpha')],
      );
      await _pumpHost(
        tester,
        dialog: (_) => ResumePickerDialog(
          sessions: controller,
          onSelect: (id) async {},
          onNew: () {},
        ),
      );
      await _open(tester);
      expect(gateway.calls, contains('listSessions:'));
      await tester.enterText(find.byKey(const Key('resume-search')), 'alp');
      await tester.pump();
      expect(controller.query, 'alp');
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();
      expect(gateway.calls, contains('listSessions:alp'));

      final gate = Completer<void>();
      host.openGate = gate;
      final selected = <String>[];
      await tester.tap(find.byKey(const ValueKey('session-s1')));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsWidgets);
      gate.complete();
      await tester.pumpAndSettle();
      expect(selected, isEmpty);
    });

    testWidgets('fails to load with retry and fails to switch inline', (
      tester,
    ) async {
      final gateway = FakeEngineGateway();
      gateway.fail(
        'listSessions',
        const GatewayException(message: 'disk error'),
      );
      final host = FakeSessionHost();
      final controller = await buildController(gateway, host);
      await _pumpHost(
        tester,
        dialog: (_) => ResumePickerDialog(
          sessions: controller,
          onSelect: controller.openById,
          onNew: () {},
        ),
      );
      await _open(tester);
      expect(find.textContaining('disk error'), findsWidgets);
      gateway.clearFailure('listSessions');
      gateway.sessions = [summary('s1', title: 'Alpha')];
      await tester.tap(find.byKey(const Key('resume-retry')));
      await tester.pumpAndSettle();
      expect(find.text('Alpha'), findsOneWidget);

      host.openError = const GatewayException(message: 'locked');
      await tester.tap(find.byKey(const ValueKey('session-s1')));
      await tester.pumpAndSettle();
      expect(find.text('switch failed: locked'), findsOneWidget);
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.byType(ResumePickerDialog), findsOneWidget);
    });

    testWidgets('switching uses controller loading, returns focus and scales', (
      tester,
    ) async {
      final trigger = FocusNode();
      addTearDown(trigger.dispose);
      for (final brightness in Brightness.values) {
        final gateway = FakeEngineGateway();
        final host = FakeSessionHost();
        final controller = await buildController(
          gateway,
          host,
          sessions: [
            summary('s1', title: 'Alpha'),
            summary('s2', title: 'Beta'),
          ],
          active: 's1',
        );
        await _pumpHost(
          tester,
          trigger: trigger,
          brightness: brightness,
          disableAnimations: true,
          textScaler: const TextScaler.linear(2),
          size: const Size(600, 700),
          dialog: (_) => ResumePickerDialog(
            sessions: controller,
            onSelect: controller.openById,
            onNew: () {},
          ),
        );
        await _open(tester);
        expect(tester.takeException(), isNull);
        final gate = Completer<void>();
        host.openGate = gate;
        await tester.tap(find.byKey(const ValueKey('session-s2')));
        await tester.pump();
        expect(find.byType(CircularProgressIndicator), findsWidgets);
        gate.complete();
        await tester.pumpAndSettle();
        expect(host.openedSessions, contains('s2'));
        expect(find.byType(ResumePickerDialog), findsNothing);
        trigger.requestFocus();
        await tester.pump();
        await _open(tester);
        await _press(tester, LogicalKeyboardKey.escape);
        expect(trigger.hasFocus, isTrue);
      }
    });
  });

  group('v3 弹层结构', () {
    BoxDecoration inkDecoration(WidgetTester tester, Finder scope) {
      final ink = find.descendant(of: scope, matching: find.byType(Ink)).first;
      return tester.widget<Ink>(ink).decoration! as BoxDecoration;
    }

    Finder primaryBar(Finder scope) => find.descendant(
      of: scope,
      matching: find.byWidgetPredicate((w) {
        if (w is! DecoratedBox) return false;
        final d = w.decoration;
        return d is BoxDecoration &&
            d.color == AppTokens.light.primary &&
            d.borderRadius == BorderRadius.circular(1);
      }),
    );

    testWidgets('overlay is surfaceRaised r20 shadowLg without nested cards', (
      tester,
    ) async {
      await _pumpHost(
        tester,
        dialog: (_) => PermissionDialog(
          request: _request(modelNote: 'note'),
          currentIndex: 1,
          queueLength: 3,
          onAnswer: (id, allow, {always = false}) async {},
        ),
      );
      await _open(tester);
      final card = find.byWidgetPredicate((w) {
        if (w is! DecoratedBox) return false;
        final d = w.decoration;
        return d is BoxDecoration &&
            d.color == AppTokens.light.surfaceRaised &&
            d.borderRadius == BorderRadius.circular(20);
      });
      expect(card, findsOneWidget);
      final deco =
          tester.widget<DecoratedBox>(card).decoration as BoxDecoration;
      expect(deco.border, isNull);
      expect(deco.boxShadow, isNotEmpty);
      expect(find.byType(SurfaceCard), findsNothing);
      expect(find.byType(StatusBadge), findsNothing);
      final queue = find.byKey(const Key('permission-queue'));
      expect(
        find.descendant(of: queue, matching: find.byType(Text)),
        findsOneWidget,
      );
      await tester.tap(find.text('params 2'));
      await tester.pumpAndSettle();
      expect(_selectableContains(tester, '••••••'), isTrue);
      expect(find.byType(SurfaceCard), findsNothing);
      await _press(tester, LogicalKeyboardKey.escape);
    });

    testWidgets('question options are row style with rowSelected and bar', (
      tester,
    ) async {
      await _pumpHost(
        tester,
        dialog: (_) => QuestionDialog(
          prompt: const AskUserPrompt(
            id: 'q1',
            question: 'Which option?',
            options: ['Alpha', 'Beta'],
          ),
          onAnswer: (id, answer) {},
        ),
      );
      await _open(tester);
      final alpha = find.byKey(const ValueKey('question-option-Alpha'));
      final beta = find.byKey(const ValueKey('question-option-Beta'));
      expect(tester.getSize(alpha).height, greaterThanOrEqualTo(44));
      expect(inkDecoration(tester, beta).color, AppTokens.light.transparent);
      expect(primaryBar(alpha), findsNothing);
      await tester.tap(alpha);
      await tester.pumpAndSettle();
      expect(inkDecoration(tester, alpha).color, AppTokens.light.rowSelected);
      expect(tester.getSize(primaryBar(alpha)).width, 2);
      expect(inkDecoration(tester, beta).color, AppTokens.light.transparent);
      expect(find.byType(SurfaceCard), findsNothing);
      expect(find.byType(StatusBadge), findsNothing);
      await _press(tester, LogicalKeyboardKey.escape);
    });

    testWidgets('model picker rows are 44-52 with micro label and no cards', (
      tester,
    ) async {
      const models = [
        ModelOption(id: 'm1', label: 'Model One'),
        ModelOption(id: 'm2', label: 'Model Two'),
      ];
      await _pumpHost(
        tester,
        dialog: (_) => ModelPickerDialog(
          loadModels: () async => models,
          currentModel: 'm1',
          onSelect: (id) async {},
        ),
      );
      await _open(tester);
      final row = find.byKey(const ValueKey('model-option-m1'));
      expect(tester.getSize(row).height, inInclusiveRange(44, 52));
      final search = find.byKey(const Key('model-search'));
      expect(tester.getSize(search).height, inInclusiveRange(36, 44));
      expect(
        find.descendant(of: row, matching: find.text('Current')),
        findsOneWidget,
      );
      expect(inkDecoration(tester, row).color, AppTokens.light.rowSelected);
      expect(tester.getSize(primaryBar(row)).width, 2);
      expect(
        inkDecoration(
          tester,
          find.byKey(const ValueKey('model-option-m2')),
        ).color,
        AppTokens.light.transparent,
      );
      expect(find.byType(SurfaceCard), findsNothing);
      expect(find.byType(StatusBadge), findsNothing);
      expect(
        find.byWidgetPredicate(
          (w) => w is ColoredBox && w.color == AppTokens.light.divider,
        ),
        findsWidgets,
      );
      await _press(tester, LogicalKeyboardKey.escape);
    });

    testWidgets('resume rows are 44-52 with meta, bar and no cards', (
      tester,
    ) async {
      final gateway = FakeEngineGateway()
        ..sessions = [
          SessionSummary(
            sessionId: 's1',
            title: 'Alpha chat',
            cwd: '/repo',
            model: 'claude',
            provider: 'anthropic',
            createdAt: DateTime(2026, 12, 1),
            updatedAt: DateTime.now().subtract(const Duration(minutes: 5)),
            eventCount: 3,
          ),
        ];
      final controller = SessionController(
        gateway: gateway,
        cwd: '/repo',
        host: FakeSessionHost(),
        debounce: const Duration(milliseconds: 50),
      );
      addTearDown(controller.dispose);
      controller.setActiveSession('s1');
      await _pumpHost(
        tester,
        dialog: (_) => ResumePickerDialog(
          sessions: controller,
          onSelect: (id) async {},
          onNew: () {},
        ),
      );
      await _open(tester);
      final row = find.byKey(const ValueKey('session-s1'));
      expect(tester.getSize(row).height, inInclusiveRange(44, 52));
      final search = find.byKey(const Key('resume-search'));
      expect(tester.getSize(search).height, inInclusiveRange(36, 44));
      expect(
        find.descendant(of: row, matching: find.text('Current')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row, matching: find.textContaining(' · ')),
        findsWidgets,
      );
      expect(inkDecoration(tester, row).color, AppTokens.light.rowSelected);
      expect(tester.getSize(primaryBar(row)).width, 2);
      expect(find.byType(SurfaceCard), findsNothing);
      expect(find.byType(StatusBadge), findsNothing);
      await _press(tester, LogicalKeyboardKey.escape);
    });

    testWidgets('info dialog uses meta headings and mono content, no cards', (
      tester,
    ) async {
      const report = InfoReport(
        kind: InfoKind.stats,
        titleKey: 'gui.dialog.info.title.stats',
        sections: [
          InfoSection(heading: 'Session', lines: ['id: s1', 'model: claude']),
        ],
      );
      await _pumpHost(tester, dialog: (_) => const InfoDialog(report: report));
      await _open(tester);
      final heading = tester.widget<Text>(find.text('Session'));
      expect(heading.style?.fontSize, 12);
      expect(heading.style?.color, AppTokens.light.textMuted);
      final line = tester
          .widgetList<SelectableText>(find.byType(SelectableText))
          .firstWhere((w) => (w.data ?? '').contains('id: s1'));
      expect(line.style?.fontFamily, AppTokens.fontMono.first);
      expect(
        line.style?.fontFamilyFallback,
        AppTokens.fontMono.skip(1).toList(),
      );
      expect(find.byType(SurfaceCard), findsNothing);
      expect(find.byType(StatusBadge), findsNothing);
      await _press(tester, LogicalKeyboardKey.escape);
    });
  });
}
