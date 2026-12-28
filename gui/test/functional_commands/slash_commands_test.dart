/// 斜杠命令真实链路（AppController + ChatController + OneTEngineGateway + MockProvider）。
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:one_t_code/one_t_code.dart'
    hide AssistantItem, ToolItem, TranscriptModel, UserItem, toolSummary;
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';

import '_harness.dart';

const _infoCommands = <String>[
  'help',
  'stats',
  'context',
  'cost',
  'todos',
  'skills',
  'agents',
  'mcp',
  'doctor',
];

void main() {
  late FunctionalEnv env;

  setUp(() {
    env = FunctionalEnv.create();
  });

  tearDown(() {
    env.dispose();
  });

  group('信息类斜杠命令', () {
    test('9 条信息命令均触发 dialogRequest 且真实报告非空', () async {
      final controller = await env.createController(MockProvider(const []));
      addTearDown(controller.dispose);
      final chat = controller.chat;

      for (final name in _infoCommands) {
        final result = await chat.executeSlashCommand('/$name');
        expect(result.ok, isTrue, reason: name);
        expect(result.openedDialog, isTrue, reason: name);
        expect(result.commandId, name, reason: name);

        final request = chat.takeDialogRequest();
        expect(request, isNotNull, reason: name);
        expect(request!.kind, ChatDialogKind.values.byName(name), reason: name);
        expect(request.infoKind, InfoKind.values.byName(name), reason: name);

        final report = await chat.loadInfoReport(request.infoKind!);
        expect(report.kind, InfoKind.values.byName(name), reason: name);
        expect(report.sections, isNotEmpty, reason: name);
        final text = report.sections
            .expand((section) => section.lines)
            .join('\n')
            .trim();
        expect(text, isNotEmpty, reason: name);
        expect(chat.dialogRequest, isNull, reason: name);
      }
    });

    test('/permissions 已注册为内置斜杠命令并打开权限信息弹窗', () async {
      final controller = await env.createController(MockProvider(const []));
      addTearDown(controller.dispose);
      final chat = controller.chat;

      expect(kBuiltinSlashCommands, hasLength(19));
      expect(findSlashCommand('permissions'), isNotNull);

      final report = await chat.loadInfoReport(InfoKind.permissions);
      expect(report.kind, InfoKind.permissions);
      expect(
        report.sections.expand((s) => s.lines).join('\n').trim(),
        isNotEmpty,
      );

      final result = await chat.executeSlashCommand('/permissions');
      expect(result.ok, isTrue);
      expect(result.openedDialog, isTrue);
      expect(result.commandId, 'permissions');
      final request = chat.takeDialogRequest();
      expect(request?.kind, ChatDialogKind.permissions);
      expect(request?.infoKind, InfoKind.permissions);
    });
  });

  group('模式、思考强度与模型切换', () {
    test('/mode auto 切换真实引擎模式并更新 snapshot.mode', () async {
      final controller = await env.createController(MockProvider(const []));
      addTearDown(controller.dispose);
      final chat = controller.chat;
      expect(chat.mode, PermissionModeOption.defaultMode);

      final result = await chat.executeSlashCommand('/mode auto');
      expect(result.ok, isTrue);
      expect(chat.mode, PermissionModeOption.auto);
      expect(controller.binding!.snapshot.mode, PermissionModeOption.auto);

      final invalid = await chat.executeSlashCommand('/mode no-such-mode');
      expect(invalid.ok, isFalse);
      expect(invalid.errorKey, 'gui.composer.error.unknownCommand');
      expect(chat.mode, PermissionModeOption.auto);
    });

    test('/thinking high 切换真实引擎思考强度并更新 snapshot', () async {
      final controller = await env.createController(MockProvider(const []));
      addTearDown(controller.dispose);
      final chat = controller.chat;

      final result = await chat.executeSlashCommand('/thinking high');
      expect(result.ok, isTrue);
      expect(chat.thinkingLevel, ThinkingOption.high);
      expect(controller.binding!.snapshot.thinkingLevel, ThinkingOption.high);

      final invalid = await chat.executeSlashCommand('/thinking turbo');
      expect(invalid.ok, isFalse);
      expect(invalid.errorKey, 'gui.composer.error.unknownCommand');
      expect(chat.thinkingLevel, ThinkingOption.high);
    });

    test('/model mock-2 切换模型，后续请求使用新模型', () async {
      final mock = MockProvider([const MockTurn(text: '已切换模型后回复')]);
      final controller = await env.createController(mock);
      addTearDown(controller.dispose);
      final chat = controller.chat;
      expect(chat.model, 'mock-1');

      final result = await chat.executeSlashCommand('/model mock-2');
      expect(result.ok, isTrue);
      expect(chat.model, 'mock-2');
      expect(controller.binding!.snapshot.model, 'mock-2');

      await chat.submit('你好');
      expect(mock.requests.first.model, 'mock-2');
    });
  });

  group('上下文压缩 / 清空 / 退出', () {
    test('/compact 短对话由真实引擎抛错并写入错误提示', () async {
      final controller = await env.createController(MockProvider(const []));
      addTearDown(controller.dispose);
      final chat = controller.chat;

      final result = await chat.executeSlashCommand('/compact');
      expect(result.ok, isFalse);
      // 真实网关把根包 ContextOverflowError 转成 GatewayException；
      // 控制器把「对话过短 / too short」统一映射为本地化错误 key。
      expect(result.errorKey, 'gui.composer.error.compactTooShort');
      expect(chat.lastCommandError, 'gui.composer.error.compactTooShort');
      expect(chat.compactionCount, 0);
    });

    test('/compact 长对话（3 轮 6 条消息）由真实引擎摘要压缩成功', () async {
      final mock = MockProvider([
        const MockTurn(text: '回复一'),
        const MockTurn(text: 'skip'),
        const MockTurn(text: '回复二'),
        const MockTurn(text: 'skip'),
        const MockTurn(text: '回复三'),
        const MockTurn(text: 'skip'),
        const MockTurn(text: '# 摘要\n- 前两轮内容'),
      ]);
      final controller = await env.createController(mock);
      addTearDown(controller.dispose);
      final chat = controller.chat;

      await chat.submit('第一轮');
      await waitForCondition(
        () => mock.requests.length >= 2,
        reason: '第一轮记忆维护请求',
      );
      await chat.submit('第二轮');
      await waitForCondition(
        () => mock.requests.length >= 4,
        reason: '第二轮记忆维护请求',
      );
      await chat.submit('第三轮');
      await waitForCondition(
        () => mock.requests.length >= 6,
        reason: '第三轮记忆维护请求',
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));

      final result = await chat.executeSlashCommand('/compact');
      expect(result.ok, isTrue, reason: result.errorKey);
      expect(chat.compactionCount, 1);
      expect(controller.binding!.snapshot.compactionCount, 1);
      expect(chat.lastCommandError, isNull);
    });

    test('/clear 空对话直接清空；非空时请求确认且确认前保留内容', () async {
      final mock = MockProvider([const MockTurn(text: '你好呀')]);
      final controller = await env.createController(mock);
      addTearDown(controller.dispose);
      final chat = controller.chat;

      final emptyResult = await chat.executeSlashCommand('/clear');
      expect(emptyResult.ok, isTrue);
      expect(emptyResult.openedDialog, isFalse);
      expect(chat.dialogRequest, isNull);

      await chat.submit('hello');
      expect(chat.items, isNotEmpty);
      final count = chat.items.length;

      final result = await chat.executeSlashCommand('/clear');
      expect(result.ok, isTrue);
      expect(result.openedDialog, isTrue);
      final request = chat.takeDialogRequest();
      expect(request?.kind, ChatDialogKind.clearConfirm);
      expect(request?.count, count);
      // 确认前不清空。
      expect(chat.items, hasLength(count));

      await chat.clearTranscript();
      expect(chat.items, isEmpty);
    });

    test('/exit 请求 quitConfirm 弹层且不直接改变会话状态', () async {
      final controller = await env.createController(MockProvider(const []));
      addTearDown(controller.dispose);
      final chat = controller.chat;
      final sessionId = chat.sessionId;

      final result = await chat.executeSlashCommand('/exit');
      expect(result.ok, isTrue);
      expect(result.openedDialog, isTrue);
      final request = chat.takeDialogRequest();
      expect(request?.kind, ChatDialogKind.quitConfirm);
      expect(chat.sessionId, sessionId);
      expect(chat.isAttached, isTrue);
    });

    test('未知命令与空斜杠返回 unknownCommand 错误', () async {
      final controller = await env.createController(MockProvider(const []));
      addTearDown(controller.dispose);
      final chat = controller.chat;

      final unknown = await chat.executeSlashCommand('/no-such cmd');
      expect(unknown.ok, isFalse);
      expect(unknown.commandId, 'no-such');
      expect(unknown.errorKey, 'gui.composer.error.unknownCommand');
      expect(chat.lastCommandError, 'gui.composer.error.unknownCommand');

      final bare = await chat.executeSlashCommand('/');
      expect(bare.ok, isFalse);
      expect(bare.errorKey, 'gui.composer.error.unknownCommand');
      expect(chat.dialogRequest, isNull);
    });
  });

  group('自定义命令', () {
    test('/review foo 展开模板并提交产生真实对话', () async {
      env.writeProjectFile(
        '.1t-code/commands/review.md',
        '---\ndescription: Review changes\n---\nReview: \$ARGUMENTS',
      );
      final mock = MockProvider([const MockTurn(text: '评审完成：没有发现问题')]);
      final controller = await env.createController(mock);
      addTearDown(controller.dispose);
      final chat = controller.chat;

      final commands = await chat.loadCustomCommands();
      final review = commands.firstWhere((c) => c.name == 'review');
      expect(review.isSkill, isFalse);
      expect(review.description, 'Review changes');

      final result = await chat.executeSlashCommand('/review foo bar');
      expect(result.ok, isTrue, reason: result.errorKey);
      expect(result.submitted, isTrue);
      expect(result.commandId, 'review');

      final expansion = await controller.binding!.expandCommand(
        'review',
        'foo bar',
      );
      expect(expansion, 'Review: foo bar');

      final userMessages = mock.requests
          .expand((req) => req.messages)
          .where((m) => m.role == Role.user && m.plainText == 'Review: foo bar')
          .toList();
      expect(userMessages, isNotEmpty);

      final users = chat.items.whereType<UserItem>().toList();
      expect(users.map((item) => item.text), contains('Review: foo bar'));
      final assistants = chat.items.whereType<AssistantItem>().toList();
      expect(
        assistants.map((item) => item.text).join('\n'),
        contains('评审完成：没有发现问题'),
      );

      final help = await controller.binding!.buildInfoReport(InfoKind.help);
      expect(
        help.sections.expand((s) => s.lines).join('\n'),
        contains('/review'),
      );
    });
  });

  group('Orchestrator 斜杠命令', () {
    test('/orchestrator 缺愿望报错；on/off 切换 Orchestrator 视图激活状态', () async {
      final controller = await env.createController(MockProvider(const []));
      addTearDown(controller.dispose);
      final chat = controller.chat;

      final missing = await chat.executeSlashCommand('/orchestrator');
      expect(missing.ok, isFalse);
      expect(missing.errorKey, 'gui.composer.error.orchestratorNeedsWish');
      expect(controller.orchestrator.view.active, isFalse);

      final on = await chat.executeSlashCommand('/orchestrator on');
      expect(on.ok, isTrue);
      expect(controller.orchestrator.view.active, isTrue);
      expect(controller.orchestrator.view.wish, isEmpty);

      final off = await chat.executeSlashCommand('/orchestrator off');
      expect(off.ok, isTrue);
      expect(controller.orchestrator.view.active, isFalse);
      expect(controller.orchestrator.view.agents, isEmpty);

      // 未激活时再次 off 也不报错。
      final again = await chat.executeSlashCommand('/orchestrator off');
      expect(again.ok, isTrue);

      final standby = await chat.executeSlashCommand('/mode orchestrator');
      expect(standby.ok, isTrue);
      expect(controller.orchestrator.view.active, isTrue);
      await chat.executeSlashCommand('/orchestrator off');
      expect(controller.orchestrator.view.active, isFalse);
    });
  });
}
