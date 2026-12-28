import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:one_t_code/one_t_code.dart'
    hide TranscriptModel, ToolItem, toolSummary;
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/infrastructure/engine_gateway.dart';

const _apiKeyEnvNames = [
  'ANTHROPIC_API_KEY',
  'OPENAI_API_KEY',
  'ONE_T_API_KEY',
];

void main() {
  late Directory tempRoot;
  late String home;
  late String cwd;

  String child(String name) => '${tempRoot.path}${Platform.pathSeparator}$name';

  Future<void> useMockSettings() async {
    await Settings.saveUserSettings({'provider': 'mock', 'model': 'mock-1'});
  }

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('one_t_gui_gw_');
    home = child('data_home');
    cwd = child('work');
    await Directory(home).create(recursive: true);
    await Directory(cwd).create(recursive: true);
    setDataHomeOverride(home);
    I18n.setOverride(null);
  });

  tearDown(() async {
    setDataHomeOverride(null);
    I18n.setOverride(null);
    try {
      await tempRoot.delete(recursive: true);
    } on FileSystemException {
      // 临时目录清理失败不影响断言结果。
    }
  });

  group('设置、语言与凭据', () {
    test('loadSettings 映射根包字段并读写主题与语言', () async {
      await Settings.saveUserSettings({
        'theme': 'dark',
        'maxTurns': 12,
        'sandbox': false,
        'allowedDirs': [cwd],
      });
      final gateway = OneTEngineGateway(cwd: cwd);
      final settings = await gateway.loadSettings(cwd);
      expect(settings.theme, AppThemeMode.dark);
      expect(settings.language, AppLanguage.system);
      expect(settings.maxTurns, 12);
      expect(settings.sandbox, isFalse);
      expect(settings.allowedDirs, [cwd]);
      expect(settings.loadedFrom, isNotEmpty);

      await gateway.saveTheme(AppThemeMode.light);
      expect((await gateway.loadSettings(cwd)).theme, AppThemeMode.light);

      await gateway.saveLanguage(AppLanguage.en);
      expect(await gateway.loadLanguage(), AppLanguage.en);
      await gateway.saveLanguage(AppLanguage.zh);
      expect(await gateway.loadLanguage(), AppLanguage.zh);

      await gateway.saveSettings(
        const GuiSettingsPatch(maxTurns: 20, language: AppLanguage.en),
      );
      final updated = await gateway.loadSettings(cwd);
      expect(updated.maxTurns, 20);
      expect(updated.language, AppLanguage.en);
      await gateway.dispose();
    });

    test('translate 委托根包 I18n 并替换占位符', () async {
      final gateway = OneTEngineGateway(cwd: cwd);
      gateway.setLanguage(AppLanguage.en);
      expect(
        gateway.translate('gui.orch.badge.count', vars: {'count': '3'}),
        '3 agents',
      );
      gateway.setLanguage(AppLanguage.zh);
      expect(
        gateway.translate('gui.orch.badge.count', vars: {'count': '3'}),
        '3 个子代理',
      );
      expect(gateway.translate('missing.key'), 'missing.key');
      gateway.setLanguage(AppLanguage.system);
      await gateway.dispose();
    });

    test('needsOnboarding 在无配置、无凭据、无环境变量密钥时为真', () async {
      final gateway = OneTEngineGateway(cwd: cwd);
      final env = Platform.environment;
      final hasEnvKey = _apiKeyEnvNames.any(
        (name) => (env[name] ?? '').trim().isNotEmpty,
      );
      expect(await gateway.needsOnboarding(cwd), !hasEnvKey);

      CredentialStore().save('ANTHROPIC_API_KEY', 'sk-test');
      expect(await gateway.needsOnboarding(cwd), isFalse);

      final otherHome = child('other_home');
      await Directory(otherHome).create(recursive: true);
      setDataHomeOverride(otherHome);
      await Settings.saveUserSettings({'provider': 'mock'});
      expect(await gateway.needsOnboarding(cwd), isFalse);
      await gateway.dispose();
    });

    test('credentialStatus 与 saveCredential 读写本地凭据', () async {
      final gateway = OneTEngineGateway(cwd: cwd);
      final before = await gateway.credentialStatus('ONE_T_TEST_KEY');
      expect(before.envName, 'ONE_T_TEST_KEY');
      expect(before.fromLocalStore, isFalse);

      await gateway.saveCredential('ONE_T_TEST_KEY', '  secret-value  ');
      final after = await gateway.credentialStatus('ONE_T_TEST_KEY');
      expect(after.fromLocalStore, isTrue);
      expect(CredentialStore().get('ONE_T_TEST_KEY'), 'secret-value');
      await gateway.dispose();
    });
  });

  group('会话生命周期', () {
    test('openSession 返回绑定、快照、历史与事件流', () async {
      await useMockSettings();
      final gateway = OneTEngineGateway(cwd: cwd);
      final binding = await gateway.openSession(OpenSessionRequest(cwd: cwd));
      expect(binding.sessionId, isNotEmpty);
      expect(binding.history, isNotEmpty);
      expect(binding.history.first.type, EventTypes.sessionStarted);

      final snapshot = binding.snapshot;
      expect(snapshot.sessionId, binding.sessionId);
      expect(snapshot.provider, 'mock');
      expect(snapshot.model, 'mock-1');
      expect(snapshot.mode, PermissionModeOption.defaultMode);

      final events = <EngineEventView>[];
      final sub = binding.events.listen(events.add);
      await binding.setMode(PermissionModeOption.plan);
      await binding.setThinkingLevel(ThinkingOption.high);
      await binding.setModel('mock-2');
      await Future<void>.delayed(Duration.zero);
      expect(events.map((e) => e.type), contains(EventTypes.modeChanged));
      expect(binding.snapshot.mode, PermissionModeOption.plan);
      expect(binding.snapshot.thinkingLevel, ThinkingOption.high);
      expect(binding.snapshot.model, 'mock-2');

      await sub.cancel();
      await binding.dispose();
      await gateway.dispose();
    });

    test('listModels、customCommands、expandCommand 与 listSessions', () async {
      await useMockSettings();
      final gateway = OneTEngineGateway(cwd: cwd);
      final models = await gateway.listModels();
      expect(models.every((m) => m.id.isNotEmpty), isTrue);

      final binding = await gateway.openSession(OpenSessionRequest(cwd: cwd));
      final fromBinding = await binding.listModels();
      expect(fromBinding.map((m) => m.id), models.map((m) => m.id));
      expect(await binding.customCommands(), isEmpty);
      expect(await binding.expandCommand('unknown-command', 'args'), isNull);

      final sessions = await gateway.listSessions(cwd: cwd);
      expect(sessions, hasLength(1));
      expect(sessions.single.sessionId, binding.sessionId);
      expect(
        await gateway.listSessions(
          cwd: cwd,
          query: binding.sessionId.substring(0, 6),
        ),
        hasLength(1),
      );
      expect(
        await gateway.listSessions(cwd: cwd, query: 'no-such-query'),
        isEmpty,
      );

      await binding.dispose();
      await gateway.dispose();
    });

    test('customCommands 与 expandCommand 覆盖自定义命令和 skill 命令', () async {
      await useMockSettings();
      final commandDir = Directory(
        '$cwd${Platform.pathSeparator}.1t-code${Platform.pathSeparator}commands',
      )..createSync(recursive: true);
      File('${commandDir.path}${Platform.pathSeparator}review.md')
          .writeAsStringSync(
            '---\ndescription: Review changes\n---\nReview: \$ARGUMENTS',
          );
      final skillDir = Directory(
        '$cwd${Platform.pathSeparator}.agent${Platform.pathSeparator}skills${Platform.pathSeparator}demo',
      )..createSync(recursive: true);
      File('${skillDir.path}${Platform.pathSeparator}SKILL.md')
          .writeAsStringSync('---\ndescription: Demo skill\n---\nSkill body');

      final gateway = OneTEngineGateway(cwd: cwd);
      final binding = await gateway.openSession(OpenSessionRequest(cwd: cwd));
      final commands = await binding.customCommands();
      expect(commands.map((c) => c.name), containsAll(['review', 'demo']));
      expect(commands.firstWhere((c) => c.name == 'review').isSkill, isFalse);
      expect(commands.firstWhere((c) => c.name == 'demo').isSkill, isTrue);
      expect(await binding.expandCommand('/review', 'abc'), 'Review: abc');
      expect(
        await binding.expandCommand('demo', 'go'),
        contains('<skill name="demo"'),
      );
      expect(await binding.expandCommand('missing', 'x'), isNull);

      final help = await binding.buildInfoReport(InfoKind.help);
      final helpText = help.sections.expand((s) => s.lines).join('\n');
      expect(helpText, contains('/review'));
      expect(helpText, contains('/demo'));

      await binding.dispose();
      await gateway.dispose();
    });

    test('fork 返回新会话 id，rewindTo 截断事件', () async {
      await useMockSettings();
      final gateway = OneTEngineGateway(cwd: cwd);
      final binding = await gateway.openSession(OpenSessionRequest(cwd: cwd));
      await binding.setModel('mock-2');
      final forkedId = await binding.fork();
      expect(forkedId, isNot(binding.sessionId));
      final forked = await gateway.openSession(
        OpenSessionRequest(cwd: cwd, resumeSessionId: forkedId),
      );
      expect(forked.sessionId, forkedId);
      expect(
        forked.history.map((e) => e.type),
        contains(EventTypes.sessionForked),
      );
      expect(forked.snapshot.model, 'mock-2');

      final lastSeq = forked.history.last.seq;
      await forked.rewindTo(lastSeq - 1);
      final sessions = await gateway.listSessions(cwd: cwd, query: forkedId);
      expect(sessions.single.eventCount, forked.history.length - 1);

      await forked.dispose();
      await gateway.dispose();
    });

    test('buildInfoReport 为每种类型生成标题与内容', () async {
      await useMockSettings();
      final gateway = OneTEngineGateway(cwd: cwd);
      final binding = await gateway.openSession(OpenSessionRequest(cwd: cwd));
      for (final kind in InfoKind.values) {
        final report = await binding.buildInfoReport(kind);
        expect(report.kind, kind);
        expect(report.titleKey, 'gui.dialog.info.title.${kind.name}');
        expect(report.sections, isNotEmpty, reason: kind.name);
        final lines = report.sections.expand((s) => s.lines).toList();
        expect(lines, isNotEmpty, reason: kind.name);
        expect(
          lines.every((line) => line.isNotEmpty),
          isTrue,
          reason: kind.name,
        );
      }
      final stats = await binding.buildInfoReport(InfoKind.stats);
      expect(
        stats.sections.single.lines.join('\n'),
        contains(binding.sessionId),
      );
      final permissions = await binding.buildInfoReport(InfoKind.permissions);
      expect(permissions.sections.single.lines.first, contains('default'));
      await binding.dispose();
      await gateway.dispose();
    });

    test('openSession 失败转换为 GatewayException', () async {
      await Settings.saveUserSettings({
        'provider': 'openai-compatible',
        'baseUrl': '',
      });
      final gateway = OneTEngineGateway(cwd: cwd);
      await expectLater(
        gateway.openSession(OpenSessionRequest(cwd: cwd)),
        throwsA(isA<GatewayException>()),
      );
      await expectLater(gateway.listModels(), throwsA(isA<GatewayException>()));
      await gateway.dispose();
    });
  });

  group('Orchestrator 绑定', () {
    test('startOrchestrator 注册工具并可按 snapshot 读取愿望，exit 清理', () async {
      await useMockSettings();
      final gateway = OneTEngineGateway(cwd: cwd);
      final binding = await gateway.openSession(OpenSessionRequest(cwd: cwd));
      final orchestrator = await binding.startOrchestrator('ship it');
      expect(orchestrator, isNotNull);
      final view = orchestrator!.snapshot;
      expect(view.active, isTrue);
      expect(view.wish, 'ship it');
      expect(view.agents, isEmpty);
      expect(view.batchSummary, isNull);

      orchestrator.setWish('ship it faster');
      expect(orchestrator.snapshot.wish, 'ship it faster');

      final updates = <void>[];
      final sub = orchestrator.updates.listen(updates.add);
      await orchestrator.exit();
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();
      expect(orchestrator.snapshot.active, isFalse);
      expect(orchestrator.snapshot.agents, isEmpty);

      await orchestrator.dispose();
      await binding.dispose();
      await gateway.dispose();
    });
  });
}
