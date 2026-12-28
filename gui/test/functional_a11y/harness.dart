import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/shell/app_shell.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';

import '../support/support.dart';

/// 屏幕尺寸固定为逻辑像素，避免测试受宿主机 DPI 影响。
void setView(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

/// 在 [child] 外覆一层可控的 [MediaQuery]（文本缩放、减少动画、高对比）。
Widget media(
  Widget child, {
  TextScaler textScaler = TextScaler.noScaling,
  bool disableAnimations = false,
  bool highContrast = false,
}) {
  return Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: textScaler,
        disableAnimations: disableAnimations,
        highContrast: highContrast,
      ),
      child: child,
    ),
  );
}

/// 泵出真实 `AppShell` + `AppController`（FakeEngineGateway）。
Future<({AppController controller, FakeEngineGateway gateway})> pumpShell(
  WidgetTester tester, {
  Size size = const Size(1400, 900),
  AppThemeMode themeMode = AppThemeMode.light,
  TextScaler textScaler = TextScaler.noScaling,
  bool disableAnimations = false,
  bool highContrast = false,
  FakeEngineGateway? gateway,
}) async {
  setView(tester, size);
  final gw =
      gateway ??
      (FakeEngineGateway()
        ..sessions = [
          EventFixtures.sessionSummary(sessionId: 'session-1', title: '当前会话'),
          EventFixtures.sessionSummary(sessionId: 'session-2', title: '历史会话'),
        ]);
  final controller = AppController(gateway: gw, cwd: '/work');
  addTearDown(controller.dispose);
  await controller.initialize();
  await pumpApp(
    tester,
    themeMode: themeMode,
    home: Builder(
      builder: (context) {
        // pumpApp 默认把翻译器绑成恒等映射；AppShell 的徽章文案较长，
        // 恒等 key 会超出真实本地化长度导致假性溢出，这里改绑短文案。
        bindKeyTranslator();
        return media(
          AppShell(controller: controller),
          textScaler: textScaler,
          disableAnimations: disableAnimations,
          highContrast: highContrast,
        );
      },
    ),
  );
  await tester.pumpAndSettle();
  return (controller: controller, gateway: gw);
}

/// 不经 `AppShell`、直接泵出单个组件（设置页、ToolCard 等）。
Future<void> pumpStandalone(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(1400, 900),
  AppThemeMode themeMode = AppThemeMode.light,
  TextScaler textScaler = TextScaler.noScaling,
  bool disableAnimations = false,
  bool highContrast = false,
}) async {
  setView(tester, size);
  await pumpApp(
    tester,
    themeMode: themeMode,
    home: Builder(
      builder: (context) {
        bindKeyTranslator();
        return media(
          child,
          textScaler: textScaler,
          disableAnimations: disableAnimations,
          highContrast: highContrast,
        );
      },
    ),
  );
  await tester.pumpAndSettle();
}

/// 按下 Ctrl(+Shift)+key 并等待界面稳定。
Future<void> pressCtrl(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool shift = false,
}) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(key);
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

/// 发送一次 Tab 并返回新的焦点描述。
Future<String> pressTab(WidgetTester tester, {bool shift = false}) async {
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pump();
  return describeFocus();
}

/// 把当前主焦点描述为稳定可读的字符串（debugLabel + 最近祖先 key）。
String describeFocus() {
  final node = FocusManager.instance.primaryFocus;
  if (node == null) return '<none>';
  final parts = <String>[];
  final label = node.debugLabel;
  if (label != null && label.isNotEmpty) parts.add(label);
  final context = node.context;
  if (context != null) {
    final keys = <String>[];
    context.visitAncestorElements((element) {
      final key = element.widget.key;
      if (key is ValueKey<String>) {
        keys.add(key.value);
      } else if (key is ValueKey<int>) {
        keys.add('#${key.value}');
      } else if (key is Key && key.toString().contains('composer-input')) {
        keys.add('composer-input');
      }
      return keys.length < 3;
    });
    parts.addAll(keys);
    if (parts.isEmpty) parts.add(context.widget.runtimeType.toString());
  }
  return parts.isEmpty ? '<unknown>' : parts.join(' | ');
}

/// 连续按 Tab 直到焦点落在 [key] 命中的控件上（最多 [max] 次）。
Future<void> focusKey(WidgetTester tester, String key, {int max = 40}) async {
  for (var i = 0; i < max; i++) {
    await pressTab(tester);
    if (describeFocus().startsWith(key)) return;
  }
  fail('未能通过 Tab 聚焦 $key，当前焦点：${describeFocus()}');
}

/// 当前焦点所在最近的 [AppButton] 文案；不在按钮内时为 null。
String? focusedAppButtonLabel() {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return null;
  String? label;
  context.visitAncestorElements((element) {
    final widget = element.widget;
    if (widget is AppButton) {
      label = widget.label;
      return false;
    }
    return true;
  });
  return label;
}

/// 当前主焦点是否位于 [finder] 命中的子树内。
bool focusWithin(WidgetTester tester, Finder finder) {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return false;
  final elements = finder.evaluate().toSet();
  var inside = false;
  context.visitAncestorElements((element) {
    if (elements.contains(element)) {
      inside = true;
      return false;
    }
    return true;
  });
  return inside;
}

/// 读取绑定在当前界面上的根翻译函数（测试里为恒等或自定义映射）。
String translateKey(String key, {Map<String, String>? vars}) =>
    tr(key, vars: vars);

/// 绑定短文案翻译器：未覆盖的 key 只取末段（模拟真实本地化长度）。
void bindKeyTranslator([Map<String, String> overrides = const {}]) {
  bindTranslator((key, {Map<String, String>? vars}) {
    var text = overrides[key] ?? key.split('.').last;
    if (vars != null) {
      for (final entry in vars.entries) {
        text = text.replaceAll('{${entry.key}}', entry.value);
      }
    }
    return text;
  });
}
