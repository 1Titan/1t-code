import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code/one_t_code.dart' show I18n;
import 'package:one_t_code_gui/src/app.dart';
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/l10n.dart';

import '../support/support.dart';

/// 截图统一视口尺寸（逻辑像素，dpr 1）。
const Size kScreenshotSize = Size(1280, 860);

/// 相对测试文件的 golden 输出目录（`gui/docs/screenshots/before/golden`）。
const String kGoldenDir = '../../docs/screenshots/before/golden/';

/// 截图测试默认隔离：仅在 `--update-goldens` 或 `SCREENSHOTS=1` 时运行，
/// 避免常规 `flutter test` 因设计改版导致 golden 对比失败。
bool get screenshotsEnabled =>
    autoUpdateGoldenFiles || Platform.environment['SCREENSHOTS'] == '1';

/// 一次性加载真实字体：Roboto/Inter 作为拉丁字形、MaterialIcons 图标，
/// 以及系统中的中文字体（DengXian / 微软雅黑 / 黑体）作为 fallback。
Future<void> loadScreenshotFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final materialFonts = _findMaterialFontsDir();
  if (materialFonts != null) {
    final dir = materialFonts;
    await _loadFamily('MaterialIcons', ['$dir/materialicons-regular.otf']);
    final roboto = [
      '$dir/roboto-regular.ttf',
      '$dir/roboto-medium.ttf',
      '$dir/roboto-bold.ttf',
    ];
    await _loadFamily('Roboto', roboto);
    await _loadFamily('Inter', roboto);
  }
  final cjkFiles = _findCjkFontFiles();
  if (cjkFiles != null) {
    for (final family in const [
      'Segoe UI',
      'Segoe UI Variable',
      'Microsoft YaHei UI',
      'PingFang SC',
      'system-ui',
      'sans-serif',
    ]) {
      await _loadFamily(family, cjkFiles);
    }
  }
  final monoFiles = _findMonoFontFiles();
  if (monoFiles != null) {
    final combined = [...monoFiles, ...?cjkFiles];
    for (final family in const [
      'monospace',
      'Consolas',
      'Cascadia Code',
      'Cascadia Mono',
      'JetBrains Mono',
    ]) {
      await _loadFamily(family, combined);
    }
  }
}

List<String>? _findMonoFontFiles() {
  const candidates = <List<String>>[
    ['C:/Windows/Fonts/consola.ttf', 'C:/Windows/Fonts/consolab.ttf'],
    ['C:/Windows/Fonts/CascadiaMono.ttf'],
    ['/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf'],
    ['/System/Library/Fonts/Menlo.ttc'],
  ];
  for (final group in candidates) {
    final existing = group.where((path) => File(path).existsSync()).toList();
    if (existing.isNotEmpty) return existing;
  }
  return null;
}

String? _findMaterialFontsDir() {
  final roots = <String>[
    if (Platform.environment['FLUTTER_ROOT'] case final String root) root,
  ];
  var current = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 8; i++) {
    roots.add(current.path);
    final parent = current.parent;
    if (parent.path == current.path) break;
    current = parent;
  }
  for (final root in roots) {
    final candidate = Directory(
      '$root${Platform.pathSeparator}bin'
      '${Platform.pathSeparator}cache${Platform.pathSeparator}artifacts'
      '${Platform.pathSeparator}material_fonts',
    );
    if (candidate.existsSync()) return candidate.path;
    final local = Directory('$root${Platform.pathSeparator}material_fonts');
    if (local.existsSync()) return local.path;
  }
  return null;
}

List<String>? _findCjkFontFiles() {
  const candidates = <List<String>>[
    ['C:/Windows/Fonts/Deng.ttf', 'C:/Windows/Fonts/Dengb.ttf'],
    ['C:/Windows/Fonts/msyh.ttc', 'C:/Windows/Fonts/msyhbd.ttc'],
    ['C:/Windows/Fonts/simhei.ttf'],
    ['C:/Windows/Fonts/NotoSansSC-VF.ttf'],
    ['/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc'],
    ['/usr/share/fonts/truetype/wqy/wqy-microhei.ttc'],
    ['/System/Library/Fonts/PingFang.ttc'],
  ];
  for (final group in candidates) {
    final existing = group.where((path) => File(path).existsSync()).toList();
    if (existing.isNotEmpty) return existing;
  }
  return null;
}

Future<void> _loadFamily(String family, List<String> paths) async {
  final existing = paths.where((path) => File(path).existsSync()).toList();
  if (existing.isEmpty) return;
  final loader = FontLoader(family);
  for (final path in existing) {
    final bytes = await File(path).readAsBytes();
    loader.addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

/// 绑定根包中文翻译器，使截图呈现真实中文文案。
void bindChineseTranslator() {
  I18n.setOverride('zh');
  bindTranslator(I18n.t);
}

/// 构造带示例会话列表的假网关；主题与语言通过 [theme] 控制。
FakeEngineGateway createScreenshotGateway({
  AppThemeMode theme = AppThemeMode.light,
  bool onboarding = false,
  List<SessionSummary>? sessions,
  FakeOrchestratorBinding? orchestratorBinding,
}) {
  final gateway = FakeEngineGateway(
    settings: EventFixtures.defaultSettings(
      theme: theme,
      language: AppLanguage.zh,
    ),
  );
  gateway.onboardingNeeded = onboarding;
  gateway.sessions = sessions ?? sampleSessions();
  gateway.orchestratorBinding = orchestratorBinding;
  return gateway;
}

/// 示例历史会话列表。
List<SessionSummary> sampleSessions() => [
  EventFixtures.sessionSummary(
    sessionId: 'session-1',
    title: '重构设置页布局',
    updatedAt: DateTime.utc(2026, 12, 28, 10, 30),
  ),
  EventFixtures.sessionSummary(
    sessionId: 'session-2',
    title: '排查事件流重放问题',
    model: 'claude-opus-4-5',
    updatedAt: DateTime.utc(2026, 12, 27, 18, 5),
  ),
  EventFixtures.sessionSummary(
    sessionId: 'session-3',
    title: '补齐 Orchestrator 面板测试',
    model: 'claude-sonnet-4-5',
    updatedAt: DateTime.utc(2026, 12, 26, 9, 12),
  ),
  EventFixtures.sessionSummary(
    sessionId: 'session-4',
    title: '优化深色主题对比度',
    model: 'claude-haiku-4-5',
    updatedAt: DateTime.utc(2026, 12, 24, 15, 48),
  ),
];

/// 以截图视口泵出完整 `OneTApp`，等待启动与首帧动画结束。
Future<AppController> pumpDesktopApp(
  WidgetTester tester, {
  required FakeEngineGateway gateway,
  Size size = kScreenshotSize,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  bindChineseTranslator();
  final controller = AppController(
    gateway: gateway,
    cwd: '/work',
    orchestratorTuning: const OrchestratorTuning(
      tickInterval: Duration(hours: 1),
      throttle: Duration.zero,
    ),
  );
  await tester.pumpWidget(OneTApp(controller: controller));
  await tester.pumpAndSettle();
  return controller;
}

/// 卸载应用树，触发 `OneTApp` 中的控制器释放并排空微任务。
Future<void> disposeDesktopApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 10));
}

/// 断言整个 `MaterialApp` 与 golden PNG 一致。
Future<void> captureScreen(WidgetTester tester, String name) async {
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('$kGoldenDir$name.png'),
  );
}

/// 对话事件序列夹具：用户消息、思考、工具调用/结果、助手 Markdown、回合结束。
List<EngineEventView> conversationEvents() => [
  EventFixtures.sessionStarted(model: 'claude-sonnet-4-5', seq: 0),
  EventFixtures.userMessage('帮我检查设置页在深色主题下的对比度，并列出需要调整的颜色令牌。', seq: 1),
  EventFixtures.turnStarted(seq: 2),
  EventFixtures.thinkingDelta('先定位设置页使用的颜色令牌，再核对深色主题下文字与背景的对比度……', seq: 3),
  EventFixtures.toolCall('tool-1', 'Read', {
    'file_path': 'lib/src/ui/features/settings/settings_page.dart',
  }, seq: 4),
  EventFixtures.toolResult(
    'tool-1',
    content: '已读取 205 行',
    durationMs: 42,
    seq: 5,
  ),
  EventFixtures.assistantDelta(
    '## 检查结果\n\n'
    '- **主按钮**：深色下对比度 7.2:1，符合 WCAG AA。\n'
    '- **次要文本**：`textMuted` 偏暗，建议提高到 4.5:1 以上。\n'
    '- **卡片边框**：与背景区分度不足，建议提高 `borderSubtle` 亮度。\n\n'
    '下一步可以统一调整 `AppTokens.dark` 中的 `textMuted` 与 `borderSubtle`，'
    '并补充一组对比度回归测试。',
    seq: 6,
  ),
  EventFixtures.turnCompleted(
    inputTokens: 1200,
    outputTokens: 320,
    cost: 0.013,
    seq: 7,
  ),
];

/// 子代理卡片夹具：覆盖运行中、等待权限、已完成、出错、排队五种状态。
List<AgentCardView> sampleAgentCards() => [
  EventFixtures.agentCard(
    agentId: 'a1',
    index: 1,
    name: 'core-impl',
    role: 'implementer',
    status: AgentStatus.working,
    durationMs: 42000,
    activity: 'gui.orch.activity.reading_task',
    files: ['lib/src/application/chat_controller.dart'],
  ),
  EventFixtures.agentCard(
    agentId: 'a2',
    index: 2,
    name: 'ui-panel',
    role: 'implementer',
    status: AgentStatus.waitingPermission,
    durationMs: 18000,
    activity: 'gui.orch.status.waiting_permission',
    detail: 'Bash → flutter test',
    files: ['lib/src/ui/features/orchestrator/_agent_card.dart'],
  ),
  EventFixtures.agentCard(
    agentId: 'a3',
    index: 3,
    name: 'docs-writer',
    role: 'writer',
    status: AgentStatus.done,
    durationMs: 65000,
    activity: 'gui.orch.activity.tool_done',
    files: ['docs/design/orchestrator.md', 'CHANGELOG.md'],
  ),
  EventFixtures.agentCard(
    agentId: 'a4',
    index: 4,
    name: 'qa-review',
    role: 'reviewer',
    status: AgentStatus.error,
    durationMs: 1200,
    activity: '',
    errorMessage: '工具执行失败：测试退出码 1',
  ),
  EventFixtures.agentCard(
    agentId: 'a5',
    index: 5,
    name: 'perf-check',
    role: 'tester',
    status: AgentStatus.queued,
    activity: '',
  ),
];
