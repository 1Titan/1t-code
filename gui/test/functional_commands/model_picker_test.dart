/// 模型选择器真实链路：OneTEngineGateway.listModels → ModelPickerDialog → 切换模型；
/// 失败态使用 FakeEngineGateway（无法离线构造真实 provider 失败会话，见报告说明）。
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code/one_t_code.dart'
    hide AssistantItem, ToolItem, TranscriptModel, UserItem, toolSummary, tr;
import 'package:one_t_code_gui/src/app.dart';
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/infrastructure/engine_gateway.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/dialogs/model_picker_dialog.dart';

import '../support/support.dart';
import '_harness.dart';

Future<void> _openModelPickerFromComposer(WidgetTester tester) async {
  await enterComposer(tester, '/model');
  await tester.tap(find.byKey(const Key('composer-send')));
  await tester.pump();
}

void main() {
  test('OneTEngineGateway.listModels 返回 MockProvider 的 mock-1..3', () async {
    final env = FunctionalEnv.create();
    addTearDown(env.dispose);
    final gateway = env.createGateway(MockProvider(const []));
    addTearDown(gateway.dispose);

    final models = await gateway.listModels();
    expect(models.map((m) => m.id).toList(), ['mock-1', 'mock-2', 'mock-3']);

    final binding = await gateway.openSession(OpenSessionRequest(cwd: env.cwd));
    final fromBinding = await binding.listModels();
    expect(fromBinding.map((m) => m.id).toList(), [
      'mock-1',
      'mock-2',
      'mock-3',
    ]);
    await binding.dispose();
  });

  test('真实网关 listModels 失败转换为 GatewayException', () async {
    final env = FunctionalEnv.create(
      settings: {'provider': 'openai-compatible', 'model': 'no-base-url'},
    );
    addTearDown(env.dispose);
    final gateway = env.createGateway(MockProvider(const []));
    addTearDown(gateway.dispose);

    await expectLater(
      gateway.listModels(),
      throwsA(
        isA<GatewayException>().having(
          (error) => error.message,
          'message',
          contains('baseUrl'),
        ),
      ),
    );
  });

  testWidgets('真实模型选择器列出 mock-1..3，点选 mock-2 切换模型并用于后续请求', (tester) async {
    final env = FunctionalEnv.create();
    addTearDown(env.dispose);
    final mock = MockProvider([const MockTurn(text: '切换后的回复')]);
    final controller = await pumpRealApp(tester, env, mock);
    final chat = controller.chat;
    expect(chat.model, 'mock-1');

    await _openModelPickerFromComposer(tester);
    await pumpReal(
      tester,
      () =>
          find.byType(ModelPickerDialog).evaluate().isNotEmpty &&
          find
              .byKey(const ValueKey('model-option-mock-1'))
              .evaluate()
              .isNotEmpty,
      reason: '模型选择器加载列表',
    );

    for (final id in ['mock-1', 'mock-2', 'mock-3']) {
      expect(
        find.byKey(ValueKey('model-option-$id')),
        findsOneWidget,
        reason: id,
      );
    }
    expect(find.text('mock-2  —  Mock 演示模型 2'), findsOneWidget);
    expect(
      tester
          .widget<ModelPickerDialog>(find.byType(ModelPickerDialog))
          .currentModel,
      'mock-1',
    );

    await tester.tap(find.byKey(const ValueKey('model-option-mock-2')));
    await pumpReal(
      tester,
      () =>
          find.byType(ModelPickerDialog).evaluate().isEmpty &&
          chat.model == 'mock-2',
      reason: '选择 mock-2 后对话框关闭并切模型',
    );
    expect(controller.binding!.snapshot.model, 'mock-2');
    expect(
      find.descendant(
        of: find.byKey(const Key('badge-model')),
        matching: find.text('mock-2'),
      ),
      findsOneWidget,
    );

    await enterComposer(tester, '你好');
    await tester.tap(find.byKey(const Key('composer-send')));
    await pumpReal(
      tester,
      () =>
          !chat.isRunning &&
          chat.items.whereType<AssistantItem>().any(
            (item) => item.text == '切换后的回复',
          ),
      reason: '模型切换后的真实请求完成',
    );
    expect(mock.requests.first.model, 'mock-2');

    // 再次打开选择器，用搜索 + 「使用此模型」选择 mock-3。
    await _openModelPickerFromComposer(tester);
    await pumpReal(
      tester,
      () =>
          find.byType(ModelPickerDialog).evaluate().isNotEmpty &&
          find
              .byKey(const ValueKey('model-option-mock-3'))
              .evaluate()
              .isNotEmpty,
      reason: '第二次打开模型选择器',
    );
    await tester.enterText(find.byKey(const Key('model-search')), 'mock-3');
    await tester.pump();
    expect(find.byKey(const ValueKey('model-option-mock-1')), findsNothing);
    expect(find.byKey(const ValueKey('model-option-mock-3')), findsOneWidget);
    await tester.tap(find.byKey(const Key('model-use')));
    await pumpReal(
      tester,
      () =>
          find.byType(ModelPickerDialog).evaluate().isEmpty &&
          chat.model == 'mock-3',
      reason: '经搜索与使用按钮选择 mock-3',
    );
    expect(controller.binding!.snapshot.model, 'mock-3');

    await unmountRealApp(tester, controller);
  });

  testWidgets('模型选择器失败态（Fake 网关）：加载失败重试、手动输入与切换失败回显', (tester) async {
    late FakeEngineBinding binding;
    final gateway = FakeEngineGateway();
    gateway.translations.addAll(const {
      'gui.dialog.model.title': 'Choose a model',
      'gui.dialog.model.search': 'Search models',
      'gui.dialog.model.useModel': 'Use this model',
      'gui.dialog.model.manualPlaceholder': 'Enter a model name',
      'gui.dialog.model.loadError': 'Failed to load models: {error}',
      'gui.dialog.model.empty': 'No models returned',
      'gui.dialog.model.switchFailed': 'Switch failed: {error}',
      'gui.dialog.common.retry': 'Retry',
      'gui.dialog.common.cancel': 'Cancel',
      'gui.dialog.common.loading': 'Loading',
      'gui.shared.current': 'Current',
      'gui.shared.error.unknown': 'Unknown error',
      'gui.stats.model': 'Model',
      'gui.app.title': '1t-code',
      'gui.shell.connection.connected': 'Connected',
      'gui.shell.connection.connecting': 'Connecting',
      'gui.shell.connection.mcpWarning': 'MCP warning',
      'gui.shell.connection.disconnected': 'Disconnected',
      'mode.default.name': 'default',
      'gui.thinking.medium': 'Medium',
    });
    gateway.bindingFactory = (request) {
      binding = FakeEngineBinding(
        sessionId: 'fake-session',
        snapshot: const EngineSessionSnapshot(
          sessionId: 'fake-session',
          model: 'mock-1',
        ),
      );
      binding.fail(
        'listModels',
        const GatewayException(message: 'mock list failure'),
      );
      return binding;
    };
    I18n.setOverride('zh');
    addTearDown(() {
      I18n.setOverride(null);
      bindTranslator((String key, {Map<String, String>? vars}) => key);
    });
    bindTranslator((String key, {Map<String, String>? vars}) {
      if (gateway.translations.containsKey(key)) {
        return gateway.translate(key, vars: vars);
      }
      return I18n.t(key, vars: vars);
    });
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final controller = AppController(gateway: gateway, cwd: '/work');
    addTearDown(controller.dispose);
    await tester.pumpWidget(OneTApp(controller: controller));
    await tester.pumpAndSettle();
    expect(find.byType(ModelPickerDialog), findsNothing);

    await tester.tap(find.byKey(const Key('badge-model')));
    await tester.pumpAndSettle();
    expect(find.byType(ModelPickerDialog), findsOneWidget);
    expect(
      find.text('Failed to load models: mock list failure'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('model-retry')), findsOneWidget);
    expect(find.byKey(const Key('model-manual-input')), findsOneWidget);

    // 清空列表失败后重试：模型列表为空 → 空态 + 手动输入。
    binding.clearFailure('listModels');
    await tester.tap(find.byKey(const Key('model-retry')));
    await tester.pumpAndSettle();
    expect(find.text('No models returned'), findsOneWidget);
    expect(find.byKey(const Key('model-manual-input')), findsOneWidget);

    // 手动切换模型失败：错误回显且弹窗不关闭。
    binding.fail('setModel', const GatewayException(message: 'cannot switch'));
    await tester.enterText(
      find.byKey(const Key('model-manual-input')),
      'mock-x',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('model-use')));
    await tester.pumpAndSettle();
    expect(find.text('Switch failed: cannot switch'), findsOneWidget);
    expect(find.byType(ModelPickerDialog), findsOneWidget);
    expect(binding.modelSelections, isEmpty);

    // 清除失败后重试手动切换成功。
    binding.clearFailure('setModel');
    await tester.tap(find.byKey(const Key('model-use')));
    await tester.pumpAndSettle();
    expect(find.byType(ModelPickerDialog), findsNothing);
    expect(binding.modelSelections, ['mock-x']);
    expect(binding.modelSelections.last, 'mock-x');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
