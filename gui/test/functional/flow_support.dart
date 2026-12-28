/// 真实引擎功能集成测试的公共支持：临时数据目录隔离、脚本化 MockProvider、
/// 真实 `OneTEngineGateway` + `AppController` + `OneTApp` 的装配与等待工具。
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code/one_t_code.dart'
    hide
        TranscriptModel,
        ToolItem,
        toolSummary,
        UserItem,
        AssistantItem,
        InfoItem;
import 'package:one_t_code_gui/src/app.dart';
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/infrastructure/engine_gateway.dart';
import 'package:one_t_code_gui/src/l10n.dart';

/// 根包向导使用的 API Key 环境变量名（与 `OneTEngineGateway` 保持一致）。
const List<String> kApiKeyEnvNames = [
  'ANTHROPIC_API_KEY',
  'OPENAI_API_KEY',
  'ONE_T_API_KEY',
];

/// 当前测试进程环境是否带有任一 API Key 环境变量。
bool get hasEnvApiKey => kApiKeyEnvNames.any(
  (name) => (Platform.environment[name] ?? '').trim().isNotEmpty,
);

/// 脚本化 MockProvider：只拦截根包回合结束后的记忆维护辅助请求，
/// 避免它们消费主对话脚本；支持在首个文本分片后暂停（用于观察流式与取消）。
class ScriptedMockProvider extends MockProvider {
  /// 创建脚本提供方；主对话按轮次消费脚本。
  ScriptedMockProvider(super.script, {this.chunkSize = 40});

  /// 文本分片大小。
  final int chunkSize;

  final List<ModelRequest> _dialogueRequests = [];
  int _cursor = 0;

  /// 已发给引擎的文本分片总数。
  int emittedChunks = 0;

  /// 首个文本分片之后的暂停闸门；非 null 时在产出第一个分片后等待其完成。
  Completer<void>? pauseAfterFirstChunk;

  /// 仅主对话请求（不含记忆维护等辅助请求）。
  List<ModelRequest> get dialogueRequests =>
      List<ModelRequest>.unmodifiable(_dialogueRequests);

  bool _isMemoryHelper(ModelRequest request) =>
      request.system.contains('记忆维护助手');

  @override
  Stream<ModelEvent> stream(ModelRequest request) async* {
    if (_isMemoryHelper(request)) {
      // 返回空文本让记忆校验跳过，不写入记忆文件，也不消耗主脚本。
      yield const UsageEvent(TokenUsage(inputTokens: 1, outputTokens: 1));
      yield const DoneEvent('end_turn');
      return;
    }
    _dialogueRequests.add(request);
    requests.add(request);
    final turn = _cursor < script.length
        ? script[_cursor++]
        : const MockTurn(text: '(mock: script exhausted)');
    if (turn.thinking != null) {
      for (final chunk in _chunks(turn.thinking!)) {
        if (request.cancel?.isCancelled ?? false) return;
        yield ThinkingDelta(chunk);
      }
    }
    if (turn.error != null) {
      yield ModelErrorEvent(turn.error!);
      return;
    }
    if (turn.text != null) {
      final chunks = _chunks(turn.text!);
      for (var i = 0; i < chunks.length; i++) {
        if (request.cancel?.isCancelled ?? false) return;
        yield TextDelta(chunks[i]);
        emittedChunks++;
        if (i == 0) {
          final gate = pauseAfterFirstChunk;
          if (gate != null) await gate.future;
        }
      }
    }
    for (final c in turn.toolCalls) {
      yield ToolCallEvent(c.id, c.name, c.input);
    }
    yield UsageEvent(
      TokenUsage(
        inputTokens: turn.inputTokens,
        outputTokens: turn.outputTokens,
      ),
    );
    yield DoneEvent(turn.toolCalls.isNotEmpty ? 'tool_use' : 'end_turn');
  }

  List<String> _chunks(String s) {
    if (s.isEmpty) return const [];
    final out = <String>[];
    for (var i = 0; i < s.length; i += chunkSize) {
      out.add(
        s.substring(i, i + chunkSize > s.length ? s.length : i + chunkSize),
      );
    }
    return out;
  }
}

/// 每个测试独占的临时根包数据目录与工作目录。
final class FlowHarness {
  FlowHarness._(this.root);

  /// 临时根目录。
  final Directory root;

  /// 创建临时目录并完成全局隔离钩子设置。
  static Future<FlowHarness> create() async {
    final root = await Directory.systemTemp.createTemp('one_t_gui_flow_');
    final harness = FlowHarness._(root);
    await Directory(harness.cwd).create(recursive: true);
    await Directory(harness.dataHome).create(recursive: true);
    harness.activate();
    return harness;
  }

  /// 工作目录（会话按 cwd 归属）。
  String get cwd => '${root.path}${Platform.pathSeparator}work';

  /// 隔离的 `~/.1t-code` 数据目录。
  String get dataHome => '${root.path}${Platform.pathSeparator}data_home';

  /// 启用隔离：数据目录覆盖、根包 i18n 复位、GUI 翻译器绑定为真实翻译器。
  void activate() {
    setDataHomeOverride(dataHome);
    I18n.setOverride(null);
    bindTranslator(I18n.t);
  }

  /// 写入 Mock provider 用户配置，使 `needsOnboarding` 为假。
  Future<void> saveMockSettings() =>
      Settings.saveUserSettings({'provider': 'mock', 'model': 'mock-1'});

  /// 清理隔离钩子并删除临时目录（Windows 下文件句柄可能延迟释放，重试几次）。
  Future<void> dispose() async {
    setDataHomeOverride(null);
    I18n.setOverride(null);
    for (var attempt = 0; attempt < 5; attempt++) {
      try {
        if (await root.exists()) await root.delete(recursive: true);
        return;
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 150));
      }
    }
  }
}

/// 委托真实网关、仅强制 `needsOnboarding=true` 的薄包装。
///
/// 当宿主机环境存在 `ANTHROPIC_API_KEY` 等变量时，真实 `needsOnboarding` 按设计
/// 返回 false，无法进入首次引导；该包装只覆盖这一判定，其余全部走真实实现。
final class ForceOnboardingGateway implements EngineGateway {
  /// 包装真实网关 [inner]。
  ForceOnboardingGateway(this.inner);

  /// 被包装的真实网关。
  final OneTEngineGateway inner;

  @override
  Future<bool> needsOnboarding(String cwd) async => true;

  @override
  Future<GuiSettings> loadSettings(String cwd) => inner.loadSettings(cwd);

  @override
  Future<void> saveSettings(GuiSettingsPatch patch) =>
      inner.saveSettings(patch);

  @override
  Future<void> saveTheme(AppThemeMode theme) => inner.saveTheme(theme);

  @override
  Future<AppLanguage> loadLanguage() => inner.loadLanguage();

  @override
  Future<void> saveLanguage(AppLanguage language) =>
      inner.saveLanguage(language);

  @override
  Future<CredentialStatus> credentialStatus(String envName) =>
      inner.credentialStatus(envName);

  @override
  Future<void> saveCredential(String envName, String value) =>
      inner.saveCredential(envName, value);

  @override
  Future<List<SessionSummary>> listSessions({
    required String cwd,
    String? query,
  }) => inner.listSessions(cwd: cwd, query: query);

  @override
  Future<List<ModelOption>> listModels() => inner.listModels();

  @override
  Future<EngineBinding> openSession(OpenSessionRequest request) =>
      inner.openSession(request);

  @override
  void setLanguage(AppLanguage language) => inner.setLanguage(language);

  @override
  String translate(String key, {Map<String, String>? vars}) =>
      inner.translate(key, vars: vars);

  @override
  Future<void> dispose() => inner.dispose();
}

/// 已装配的真实应用句柄。
final class RealAppHandle {
  /// 创建句柄。
  RealAppHandle({
    required this.controller,
    required this.gateway,
    required this.provider,
    required this.harness,
  });

  /// 应用控制器。
  final AppController controller;

  /// 真实引擎网关（或包装它的测试网关）。
  final EngineGateway gateway;

  /// 脚本化 Mock provider。
  final ScriptedMockProvider provider;

  /// 隔离环境。
  final FlowHarness harness;

  /// 卸载应用并等待控制器释放资源。
  Future<void> dispose(WidgetTester tester) =>
      disposeController(tester, controller);
}

/// 卸载真实应用并推进控制器/引擎的异步释放，确保无遗留定时器。
Future<void> disposeController(
  WidgetTester tester,
  AppController controller,
) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await pumpUntil(
    tester,
    () => controller.isDisposed,
    description: 'controller dispose',
  );
  // 释放链含多段 await 与真实文件 I/O：交替让出真实事件循环并泵帧推进。
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
  // Engine.dispose 的 5 秒超时保护定时器需在测试结束前到期或被取消。
  await tester.pump(const Duration(seconds: 6));
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// 在真实事件循环中创建隔离环境（`testWidgets` 内直接做文件 I/O 会挂起）。
Future<FlowHarness> createHarness(WidgetTester tester) async {
  final harness = await tester.runAsync(FlowHarness.create);
  return harness!;
}

/// 真实引擎 + 真实控制器 + 真实 `OneTApp` 的 widget 装配。
///
/// 默认注入隔离并保存 Mock 配置后的网关；[forceOnboarding]/[prepare] 可定制启动前状态。
Future<RealAppHandle> pumpRealApp(
  WidgetTester tester,
  FlowHarness harness,
  ScriptedMockProvider provider, {
  bool forceOnboarding = false,
  bool saveMockSettings = true,
  Future<void> Function()? prepare,
  Size size = const Size(1400, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.runAsync(() async {
    if (saveMockSettings) await harness.saveMockSettings();
    if (prepare != null) await prepare();
  });
  final real = OneTEngineGateway(cwd: harness.cwd, mock: provider);
  final EngineGateway gateway = forceOnboarding
      ? ForceOnboardingGateway(real)
      : real;
  final controller = AppController(gateway: gateway, cwd: harness.cwd);
  await tester.pumpWidget(OneTApp(controller: controller));
  await waitForBoot(tester, controller);
  return RealAppHandle(
    controller: controller,
    gateway: gateway,
    provider: provider,
    harness: harness,
  );
}

/// 等待应用启动完成（离开 loading，并得出会话/引导/错误之一）。
Future<void> waitForBoot(WidgetTester tester, AppController controller) async {
  await pumpUntil(
    tester,
    () =>
        !controller.isBooting &&
        (controller.binding != null ||
            controller.bootError != null ||
            controller.needsOnboarding),
    description: 'app boot',
  );
  await tester.pumpAndSettle();
}

/// 反复让出真实事件循环并泵帧，直到 [condition] 为真或超时。
Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 30),
  String description = 'condition',
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('pumpUntil timed out waiting for $description');
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 10));
  }
  await tester.pump();
}

/// 在 ComposerBar 输入文本并按 Enter 发送（不等待回合结束）。
Future<void> typeAndSend(WidgetTester tester, String text) async {
  final input = find.byKey(const Key('composer-input'));
  expect(input, findsOneWidget);
  tester.widget<TextField>(input).focusNode?.requestFocus();
  await tester.pump();
  await tester.enterText(input, text);
  await tester.pump();
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pump();
}

/// 等待对话中出现指定助手回复文本且回合结束。
Future<void> waitForAssistant(
  WidgetTester tester,
  AppController controller,
  String expectedText, {
  int index = -1,
}) async {
  await pumpUntil(tester, () {
    final assistants = controller.chat.items
        .whereType<AssistantItem>()
        .toList();
    if (assistants.isEmpty) return false;
    final resolved = index < 0 ? assistants.last : assistants[index];
    return !resolved.isStreaming &&
        resolved.text == expectedText &&
        !controller.chat.isRunning;
  }, description: 'assistant reply "$expectedText"');
  await tester.pumpAndSettle();
}

/// 等待对话区条目数达到 [count]（用于断言用户消息/错误条目等）。
Future<void> waitForItems(
  WidgetTester tester,
  AppController controller,
  int count,
) async {
  await pumpUntil(
    tester,
    () => controller.chat.items.length >= count,
    description: 'transcript items >= $count',
  );
}

/// 对话区可见的用户/助手/错误条目摘要，便于顺序断言。
List<String> transcriptSummary(AppController controller) => [
  for (final item in controller.chat.items)
    switch (item) {
      UserItem() => 'user:${item.text}',
      AssistantItem() => 'assistant:${item.text}',
      ErrorItem() => 'error:${item.message}',
      InfoItem() => 'info:${item.text}',
      ToolItem() => 'tool:${item.name}',
      ThinkingItem() => 'thinking:${item.text}',
    },
];
