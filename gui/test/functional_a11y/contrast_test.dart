import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/ui/features/dialogs/model_picker_dialog.dart';
import 'package:one_t_code_gui/src/ui/features/orchestrator/orchestrator_panel.dart';

import '../support/support.dart';
import 'harness.dart';

const _modes = [AppThemeMode.light, AppThemeMode.dark];

void main() {
  for (final mode in _modes) {
    testWidgets('Orchestrator 面板对比度与可点标签达标（${mode.name}）', (tester) async {
      final handle = tester.ensureSemantics();
      final gw = FakeEngineGateway()
        ..orchestratorBinding = FakeOrchestratorBinding(
          snapshot: EventFixtures.orchestratorView(
            active: true,
            wish: '重构登录模块',
            agents: [
              EventFixtures.agentCard(
                agentId: 'a1',
                index: 1,
                name: 'core',
                role: 'implementer',
                status: AgentStatus.working,
                activity: 'gui.orch.activity.reading_task',
                durationMs: 2300,
                files: ['lib/a.dart'],
              ),
              EventFixtures.agentCard(
                agentId: 'a2',
                index: 2,
                name: 'docs',
                role: 'writer',
                status: AgentStatus.done,
                durationMs: 1200,
              ),
              EventFixtures.agentCard(
                agentId: 'a3',
                index: 3,
                name: 'lint',
                role: 'reviewer',
                status: AgentStatus.error,
                errorMessage: 'boom',
              ),
            ],
          ),
        );
      final r = await pumpShell(
        tester,
        themeMode: mode,
        gateway: gw,
        disableAnimations: true,
      );
      await r.controller.startOrchestrator('重构登录模块');
      await tester.pumpAndSettle();
      expect(r.controller.orchestrator.view.active, isTrue);
      expect(find.byType(OrchestratorPanel), findsOneWidget);
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });

    testWidgets('模型选择器对比度与可点标签达标（${mode.name}）', (tester) async {
      final handle = tester.ensureSemantics();
      final r = await pumpShell(tester, themeMode: mode);
      r.gateway.lastBinding!.modelsResult.addAll(const [
        ModelOption(id: 'm-1', label: 'Model 1'),
        ModelOption(id: 'm-2', label: 'Model 2'),
      ]);
      await focusKey(tester, 'badge-model');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(ModelPickerDialog), findsOneWidget);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });

    testWidgets('命令面板对比度与可点标签达标（${mode.name}）', (tester) async {
      final handle = tester.ensureSemantics();
      final r = await pumpShell(tester, themeMode: mode);
      r.gateway.lastBinding!.modelsResult.add(
        const ModelOption(id: 'm-1', label: 'Model 1'),
      );
      await pressTab(tester);
      await pressCtrl(tester, LogicalKeyboardKey.keyK);
      expect(find.byKey(const Key('command-palette')), findsOneWidget);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  }
}
