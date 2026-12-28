/// 功能集成测试共用夹具：临时目录 + 真实 OneTEngineGateway + 脚本化 MockProvider。
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code/one_t_code.dart'
    hide AssistantItem, ToolItem, TranscriptModel, UserItem, toolSummary;
import 'package:one_t_code_gui/src/app.dart';
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/infrastructure/engine_gateway.dart';
import 'package:one_t_code_gui/src/l10n.dart';

/// 隔离环境：独立数据目录（`setDataHomeOverride`）与工作目录，互不污染。
final class FunctionalEnv {
  FunctionalEnv._(this.root, this.home, this.cwd);

  /// 临时根目录。
  final Directory root;

  /// 根包数据目录（`settings.json`、会话、凭据等都写在这里）。
  final String home;

  /// 会话工作目录。
  final String cwd;

  static int _seq = 0;

  /// 创建临时环境并写入 `provider: mock, model: mock-1` 的初始设置。
  static FunctionalEnv create({Map<String, dynamic>? settings}) {
    final root = Directory.systemTemp.createTempSync(
      'one_t_gui_flow_${_seq++}_',
    );
    final sep = Platform.pathSeparator;
    final home = '${root.path}${sep}data_home';
    final cwd = '${root.path}${sep}work';
    Directory(home).createSync(recursive: true);
    Directory(cwd).createSync(recursive: true);
    setDataHomeOverride(home);
    I18n.setOverride('zh');
    File('$home${sep}settings.json').writeAsStringSync(
      jsonEncode(settings ?? const {'provider': 'mock', 'model': 'mock-1'}),
    );
    return FunctionalEnv._(root, home, cwd);
  }

  /// 用户级 `settings.json` 路径。
  String get settingsPath => '$home${Platform.pathSeparator}settings.json';

  /// 同步读取当前 `settings.json` 内容。
  Map<String, dynamic> readSettingsJson() =>
      (jsonDecode(File(settingsPath).readAsStringSync()) as Map)
          .cast<String, dynamic>();

  /// 在工作目录写入项目文件（如 `.1t-code/commands/review.md`）。
  void writeProjectFile(String relativePath, String content) {
    final normalized = relativePath.replaceAll('/', Platform.pathSeparator);
    final file = File('$cwd${Platform.pathSeparator}$normalized');
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(content);
  }

  /// 构造真实网关并绑定根包翻译器。
  OneTEngineGateway createGateway(MockProvider mock) {
    final gateway = OneTEngineGateway(cwd: cwd, mock: mock);
    gateway.setLanguage(AppLanguage.zh);
    bindTranslator(gateway.translate);
    return gateway;
  }

  /// 纯 Dart 测试用：构造并完成初始化的 [AppController]。
  Future<AppController> createController(MockProvider mock) async {
    final controller = AppController(gateway: createGateway(mock), cwd: cwd);
    await controller.initialize();
    return controller;
  }

  /// 清理全局覆盖与临时目录。
  void dispose() {
    setDataHomeOverride(null);
    I18n.setOverride(null);
    bindTranslator((String key, {Map<String, String>? vars}) => key);
    try {
      root.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows 上偶发文件占用，忽略清理失败。
    }
  }
}

/// 轮询等待条件成立（真实异步环境使用）。
Future<void> waitForCondition(
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 20),
  String reason = 'condition',
}) async {
  final watch = Stopwatch()..start();
  while (!condition()) {
    if (watch.elapsed > timeout) {
      fail('waitForCondition 超时：$reason');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

/// 在 `testWidgets` 中推动真实 I/O / 引擎异步：交替让出真实事件循环并泵一帧。
Future<void> pumpReal(
  WidgetTester tester,
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 20),
  String reason = 'condition',
  bool settle = true,
}) async {
  final watch = Stopwatch()..start();
  while (!condition()) {
    if (watch.elapsed > timeout) {
      fail('pumpReal 超时：$reason');
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 16));
  }
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// 泵出真实 [OneTApp] 并等待启动引导与会话打开完成。
Future<AppController> pumpRealApp(
  WidgetTester tester,
  FunctionalEnv env,
  MockProvider mock, {
  Size size = const Size(1600, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final controller = AppController(
    gateway: env.createGateway(mock),
    cwd: env.cwd,
  );
  await tester.pumpWidget(OneTApp(controller: controller));
  await pumpReal(
    tester,
    () => !controller.isBooting && controller.binding != null,
    reason: '应用启动并打开会话',
  );
  return controller;
}

/// 卸载应用并等待真实资源释放（OneTApp.dispose 在假异步区启动释放链，
/// 交替让出真实事件循环并推进假时钟，确保 5 秒 timeout 定时器被取消/过期）。
Future<void> unmountRealApp(
  WidgetTester tester,
  AppController controller,
) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
  await tester.pump(const Duration(seconds: 6));
  await tester.runAsync(() => controller.dispose());
  await tester.pump();
}

/// 通过输入框输入文本（先清空再键入）。
Future<void> enterComposer(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const Key('composer-input')), text);
  await tester.pump();
}
