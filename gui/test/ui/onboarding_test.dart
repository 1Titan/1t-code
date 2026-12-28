import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/infrastructure/engine_gateway.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/dialogs/onboarding_screen.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

const Map<String, String> _templates = {
  'gui.onboarding.title': 'Welcome',
  'gui.onboarding.tagline': 'Work with your coding agent',
  'gui.onboarding.point1': 'Point one',
  'gui.onboarding.point2': 'Point two',
  'gui.onboarding.point3': 'Point three',
  'gui.onboarding.skip': 'Skip',
  'gui.onboarding.step.provider': 'Provider',
  'gui.onboarding.step.model': 'Model',
  'gui.onboarding.step.key': 'API key',
  'gui.onboarding.provider.anthropic': 'Anthropic',
  'gui.onboarding.provider.openai': 'OpenAI',
  'gui.onboarding.provider.compatible': 'Compatible',
  'gui.onboarding.provider.mock': 'Mock',
  'gui.onboarding.provider.anthropic.desc': 'Claude models',
  'gui.onboarding.provider.openai.desc': 'GPT models',
  'gui.onboarding.provider.compatible.desc': 'DeepSeek',
  'gui.onboarding.provider.mock.desc': 'No key needed',
  'gui.settings.model': 'Model name',
  'gui.onboarding.baseUrl': 'Base URL',
  'gui.onboarding.baseUrlInvalid': 'invalid url',
  'gui.onboarding.modelRequired': 'model required',
  'gui.onboarding.keyDetectedEnv': 'detected env {name}',
  'gui.onboarding.keyDetectedLocal': 'detected local',
  'gui.onboarding.keyPlaceholder': 'key placeholder',
  'gui.onboarding.keyShow': 'show key',
  'gui.onboarding.keyHide': 'hide key',
  'gui.onboarding.keySkipHint': 'can skip key',
  'gui.onboarding.saveFailed': 'save failed: {error}',
  'gui.onboarding.back': 'Back',
  'gui.onboarding.next': 'Next',
  'gui.onboarding.finish': 'Finish',
  'gui.dialog.model.manualPlaceholder': 'enter model',
  'gui.dialog.common.loading': 'Loading',
  'gui.shared.error.unknown': 'unknown error',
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

Future<void> _pumpOnboarding(
  WidgetTester tester, {
  required Future<void> Function(OnboardingDraft draft) onSubmit,
  VoidCallback? onSkip,
  Future<CredentialStatus> Function(String envName)? checkCredential,
  Brightness brightness = Brightness.light,
  bool disableAnimations = false,
  TextScaler textScaler = TextScaler.noScaling,
  Size size = const Size(900, 800),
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
          child: OnboardingScreen(
            key: UniqueKey(),
            onSubmit: onSubmit,
            onSkip: onSkip ?? () {},
            checkCredential: checkCredential,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _toKeyStep(WidgetTester tester) async {
  await _tapKey(tester, 'onboarding-next');
  await _tapKey(tester, 'onboarding-next');
}

void main() {
  setUpAll(_bindTestTranslator);

  testWidgets('navigates steps, prefills model per provider and validates', (
    tester,
  ) async {
    final drafts = <OnboardingDraft>[];
    await _pumpOnboarding(tester, onSubmit: (draft) async => drafts.add(draft));
    expect(find.text('Welcome'), findsOneWidget);
    expect(
      find.byKey(const Key('onboarding-provider-anthropic')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('onboarding-provider-openai')), findsOneWidget);
    expect(
      find.byKey(const Key('onboarding-provider-compatible')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('onboarding-provider-mock')), findsOneWidget);
    expect(find.byKey(const Key('onboarding-back')), findsNothing);

    await _tapKey(tester, 'onboarding-next');
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('onboarding-model')))
          .controller
          ?.text,
      'claude-sonnet-4-5',
    );
    expect(find.byKey(const Key('onboarding-base-url')), findsNothing);
    await _tapKey(tester, 'onboarding-back');
    expect(find.byKey(const Key('onboarding-provider-openai')), findsOneWidget);

    await tester.tap(find.byKey(const Key('onboarding-provider-openai')));
    await tester.pumpAndSettle();
    await _tapKey(tester, 'onboarding-next');
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('onboarding-model')))
          .controller
          ?.text,
      'gpt-5-codex',
    );

    await _tapKey(tester, 'onboarding-back');
    await tester.tap(find.byKey(const Key('onboarding-provider-compatible')));
    await tester.pumpAndSettle();
    await _tapKey(tester, 'onboarding-next');
    expect(find.byKey(const Key('onboarding-base-url')), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('onboarding-model')))
          .controller
          ?.text,
      '',
    );
    await _tapKey(tester, 'onboarding-next');
    expect(find.text('model required'), findsOneWidget);
    expect(find.text('invalid url'), findsOneWidget);
    expect(find.byKey(const Key('onboarding-base-url')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('onboarding-model')),
      'qwen-max',
    );
    await tester.enterText(
      find.byKey(const Key('onboarding-base-url')),
      'ftp://bad',
    );
    await tester.pump();
    expect(find.text('model required'), findsNothing);
    await _tapKey(tester, 'onboarding-next');
    expect(find.text('invalid url'), findsOneWidget);
    expect(find.byKey(const Key('onboarding-base-url')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('onboarding-base-url')),
      'https://api.example.com/v1',
    );
    await tester.pump();
    await _tapKey(tester, 'onboarding-next');
    expect(find.byKey(const Key('onboarding-api-key')), findsOneWidget);
    await _tapKey(tester, 'onboarding-finish');
    expect(drafts, hasLength(1));
    final draft = drafts.single;
    expect(draft.provider, OnboardingProvider.compatible);
    expect(draft.model, 'qwen-max');
    expect(draft.baseUrl, 'https://api.example.com/v1');
    expect(draft.apiKey, '');
    final json = draft.toSettingsJson();
    expect(json['provider'], 'openai-compatible');
    expect(json['apiKeyEnv'], 'ONE_T_API_KEY');
    final providers = json['providers'] as Map<String, dynamic>;
    final entry = providers['openai-compatible'] as Map<String, dynamic>;
    expect(entry['type'], 'openai-compatible');
    expect(entry['baseUrl'], 'https://api.example.com/v1');
    expect(entry['defaultModel'], 'qwen-max');
  });

  testWidgets('detects environment and local credentials', (tester) async {
    final requested = <String>[];
    var mode = 'env';
    await _pumpOnboarding(
      tester,
      onSubmit: (draft) async {},
      checkCredential: (envName) async {
        requested.add(envName);
        return CredentialStatus(
          envName: envName,
          fromEnvironment: mode == 'env',
          fromLocalStore: mode == 'local',
        );
      },
    );
    await _toKeyStep(tester);
    expect(requested, ['ANTHROPIC_API_KEY']);
    expect(find.text('detected env ANTHROPIC_API_KEY'), findsOneWidget);
    expect(find.byKey(const Key('onboarding-api-key')), findsNothing);

    await _tapKey(tester, 'onboarding-back');
    await _tapKey(tester, 'onboarding-back');
    await tester.tap(find.byKey(const Key('onboarding-provider-openai')));
    await tester.pumpAndSettle();
    mode = 'local';
    await _toKeyStep(tester);
    expect(requested, ['ANTHROPIC_API_KEY', 'OPENAI_API_KEY']);
    expect(find.text('detected local'), findsOneWidget);
    expect(find.byKey(const Key('onboarding-api-key')), findsNothing);
  });

  testWidgets('key field toggles visibility, masks preview and submits', (
    tester,
  ) async {
    final draft = <OnboardingDraft>[];
    await _pumpOnboarding(
      tester,
      onSubmit: (d) async => draft.add(d),
      checkCredential: (envName) async => CredentialStatus(
        envName: envName,
        fromEnvironment: false,
        fromLocalStore: false,
      ),
    );
    await _toKeyStep(tester);
    final keyField = find.byKey(const Key('onboarding-api-key'));
    expect(keyField, findsOneWidget);
    expect(find.text('can skip key'), findsOneWidget);
    expect(tester.widget<TextField>(keyField).obscureText, isTrue);
    await tester.enterText(keyField, '  sk-1234567890abcd  ');
    await tester.pump();
    expect(find.text('sk-1…abcd'), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding-key-toggle')));
    await tester.pump();
    expect(tester.widget<TextField>(keyField).obscureText, isFalse);
    expect(find.bySemanticsLabel('hide key'), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding-key-toggle')));
    await tester.pump();
    expect(tester.widget<TextField>(keyField).obscureText, isTrue);
    await _tapKey(tester, 'onboarding-finish');
    expect(draft, hasLength(1));
    expect(draft.single.provider, OnboardingProvider.anthropic);
    expect(draft.single.apiKey, 'sk-1234567890abcd');
    expect(draft.single.apiKeyEnv, 'ANTHROPIC_API_KEY');
  });

  testWidgets('save failure keeps input and shows inline error', (
    tester,
  ) async {
    var attempts = 0;
    await _pumpOnboarding(
      tester,
      onSubmit: (draft) async {
        attempts++;
        throw const GatewayException(message: 'disk full');
      },
      checkCredential: null,
    );
    await _toKeyStep(tester);
    await tester.enterText(
      find.byKey(const Key('onboarding-api-key')),
      'secret-key-value',
    );
    await tester.pump();
    await _tapKey(tester, 'onboarding-finish');
    expect(attempts, 1);
    expect(find.text('save failed: disk full'), findsOneWidget);
    expect(find.byKey(const Key('onboarding-api-key')), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('onboarding-api-key')))
          .controller
          ?.text,
      'secret-key-value',
    );
    expect(find.byKey(const Key('onboarding-finish')), findsOneWidget);
  });

  testWidgets('mock flow skips base url and keys, skip callback works', (
    tester,
  ) async {
    final drafts = <OnboardingDraft>[];
    var skipped = 0;
    await _pumpOnboarding(
      tester,
      onSubmit: (draft) async => drafts.add(draft),
      onSkip: () => skipped++,
    );
    await _tapKey(tester, 'onboarding-skip');
    expect(skipped, 1);

    await tester.tap(find.byKey(const Key('onboarding-provider-mock')));
    await tester.pumpAndSettle();
    await _tapKey(tester, 'onboarding-next');
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('onboarding-model')))
          .controller
          ?.text,
      'mock-1',
    );
    expect(find.byKey(const Key('onboarding-base-url')), findsNothing);
    await _tapKey(tester, 'onboarding-next');
    expect(find.byKey(const Key('onboarding-api-key')), findsNothing);
    expect(find.text('can skip key'), findsOneWidget);
    await _tapKey(tester, 'onboarding-finish');
    expect(drafts, hasLength(1));
    expect(drafts.single.provider, OnboardingProvider.mock);
    expect(drafts.single.toSettingsJson(), {
      'provider': 'mock',
      'model': 'mock-1',
    });
  });

  testWidgets('semantics, dark theme, 200% scale and reduced motion hold', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    for (final brightness in Brightness.values) {
      await _pumpOnboarding(
        tester,
        onSubmit: (draft) async {},
        checkCredential: (envName) async => CredentialStatus(
          envName: envName,
          fromEnvironment: false,
          fromLocalStore: false,
        ),
        brightness: brightness,
        disableAnimations: true,
        textScaler: const TextScaler.linear(2),
        size: const Size(600, 800),
      );
      expect(tester.takeException(), isNull);
      expect(find.bySemanticsLabel(RegExp('Welcome')), findsWidgets);
      expect(
        tester.getSemantics(
          find.byKey(const Key('onboarding-provider-anthropic')),
        ),
        isSemantics(isSelected: true),
      );
      await _toKeyStep(tester);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('onboarding-api-key')), findsOneWidget);
    }
    handle.dispose();
  });

  testWidgets('single column, zero cards, 52px provider rows at all widths', (
    tester,
  ) async {
    for (final size in const [Size(1200, 860), Size(700, 800)]) {
      await _pumpOnboarding(tester, onSubmit: (draft) async {}, size: size);
      expect(tester.takeException(), isNull);
      expect(find.byType(SurfaceCard), findsNothing);
      expect(
        find.byWidgetPredicate((w) {
          if (w is! DecoratedBox) return false;
          final d = w.decoration;
          return d is BoxDecoration && (d.boxShadow?.isNotEmpty ?? false);
        }),
        findsNothing,
      );
      expect(find.text('Work with your coding agent'), findsOneWidget);
      expect(find.text('Welcome'), findsOneWidget);
      expect(find.text('Point one'), findsNothing);
      expect(find.text('Point two'), findsNothing);
      expect(find.text('Point three'), findsNothing);
      expect(find.text('v0.3.0'), findsOneWidget);
      expect(find.text('Claude models'), findsOneWidget);

      final title = tester.widget<Text>(find.text('Welcome'));
      expect(title.style?.fontSize, 24);
      expect(title.style?.fontWeight, FontWeight.w600);

      Rect rect(String key) =>
          tester.getRect(find.byKey(ValueKey('onboarding-provider-$key')));
      final anthropic = rect('anthropic');
      final openai = rect('openai');
      final compatible = rect('compatible');
      final mock = rect('mock');
      for (final row in [anthropic, openai, compatible, mock]) {
        expect(row.height, greaterThanOrEqualTo(52));
        expect(row.width, lessThanOrEqualTo(560));
      }
      expect(anthropic.left, moreOrLessEquals(openai.left, epsilon: 1));
      expect(openai.left, moreOrLessEquals(compatible.left, epsilon: 1));
      expect(compatible.left, moreOrLessEquals(mock.left, epsilon: 1));
      expect(openai.top, greaterThanOrEqualTo(anthropic.bottom - 1));
      expect(compatible.top, greaterThanOrEqualTo(openai.bottom - 1));
      expect(mock.top, greaterThanOrEqualTo(compatible.bottom - 1));

      final skip = tester.getRect(find.byKey(const Key('onboarding-skip')));
      expect(skip.top, lessThan(60));
      // 窄屏不塌成两列：所有行仍同宽单列。
      if (size.width < 960) {
        expect(anthropic.width, greaterThan(size.width * 0.6));
      }
    }
  });

  testWidgets('meets text contrast guideline in light theme', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpOnboarding(tester, onSubmit: (draft) async {});
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  testWidgets('provider rows support arrow keys, Tab and Enter/Space', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final drafts = <OnboardingDraft>[];
    await _pumpOnboarding(
      tester,
      onSubmit: (draft) async => drafts.add(draft),
      size: const Size(1200, 860),
    );
    expect(
      tester.getSemantics(
        find.byKey(const Key('onboarding-provider-anthropic')),
      ),
      isSemantics(isSelected: true),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.byKey(const Key('onboarding-provider-openai'))),
      isSemantics(isSelected: true),
    );
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'onboarding-provider-1',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'onboarding-provider-2',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.byKey(const Key('onboarding-provider-mock'))),
      isSemantics(isSelected: true),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await _tapKey(tester, 'onboarding-next');
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('onboarding-model')))
          .controller
          ?.text,
      'mock-1',
    );
    await _tapKey(tester, 'onboarding-next');
    await _tapKey(tester, 'onboarding-finish');
    expect(drafts, hasLength(1));
    expect(drafts.single.provider, OnboardingProvider.mock);
    handle.dispose();
  });
}
