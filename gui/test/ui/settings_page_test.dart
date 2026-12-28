import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/application/application.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/infrastructure/engine_gateway.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/settings/settings_page.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

import '../support/support.dart';

const Map<String, String> _shortMessages = {
  'gui.settings.title': 'Settings',
  'gui.settings.subtitle': 'Configure models, appearance, and permissions',
  'gui.settings.back': 'Back',
  'gui.settings.unsaved': 'Unsaved changes',
  'gui.settings.loadedFrom': 'Config sources',
  'gui.settings.group.appearance': 'Appearance',
  'gui.settings.group.model': 'Model and provider',
  'gui.settings.group.model.desc': 'Provider, model, and API key',
  'gui.settings.group.behavior': 'Behavior',
  'gui.settings.group.behavior.desc': 'Permission mode, context, and sandbox',
  'gui.settings.group.update': 'Updates',
  'gui.settings.group.update.desc': 'Update checks and update URL',
  'gui.settings.group.advanced': 'Advanced options',
  'gui.settings.group.advanced.desc': 'Output style and search settings',
  'gui.settings.group.about': 'About',
  'gui.settings.group.about.desc': 'Version and config sources',
  'gui.settings.save': 'Save changes',
  'gui.settings.saved': 'Saved',
  'gui.settings.advanced': 'Advanced',
  'gui.settings.discard.title': 'Discard unsaved changes?',
  'gui.settings.discard.confirm': 'Discard changes',
  'gui.settings.discard.keepEditing': 'Keep editing',
  'gui.settings.theme': 'Theme',
  'gui.settings.theme.auto': 'Follow system',
  'gui.settings.theme.light': 'Light',
  'gui.settings.theme.dark': 'Dark',
  'gui.settings.language': 'Language',
  'gui.settings.language.auto': 'Follow system',
  'gui.settings.language.zh': '中文',
  'gui.settings.language.en': 'English',
  'gui.settings.provider': 'Provider',
  'gui.settings.model': 'Model',
  'gui.settings.baseUrl': 'Base URL',
  'gui.settings.apiKeyEnv': 'API key env',
  'gui.settings.permissionMode': 'Permission mode',
  'gui.settings.maxTurns': 'Max turns',
  'gui.settings.autoCompact': 'Auto-compact',
  'gui.settings.compactThreshold': 'Compact threshold',
  'gui.settings.sandbox': 'Sandbox',
  'gui.settings.allowPrivateFetch': 'Allow private fetch',
  'gui.settings.allowedDirs': 'Allowed dirs',
  'gui.settings.updateUrl': 'Update URL',
  'gui.settings.outputStyle': 'Output style',
  'gui.settings.searchUrl': 'Search URL',
  'gui.shared.close': 'Close',
  'gui.shared.retry': 'Retry',
  'gui.permissionMode.default': 'Default (ask every time)',
  'gui.permissionMode.acceptEdits': 'Accept edits',
  'gui.permissionMode.auto': 'Auto-approve low risk',
  'gui.permissionMode.plan': 'Read-only planning',
  'gui.permissionMode.bypassPermissions': 'Bypass permissions',
  'mode.default.name': 'default',
  'mode.acceptEdits.name': 'acceptEdits',
  'mode.auto.name': 'auto',
  'mode.plan.name': 'plan',
  'mode.bypassPermissions.name': 'bypassPermissions',
  'mode.default.desc': 'Confirm each time',
  'mode.acceptEdits.desc': 'Auto-accept edits',
  'mode.auto.desc': 'Auto-approve low risk',
  'mode.plan.desc': 'Read-only planning',
  'mode.bypassPermissions.desc': 'Allow all',
  'gui.dialog.permission.risk.high': 'High risk',
};

void _bindShortTranslator() {
  bindTranslator((key, {vars}) {
    var text = _shortMessages[key] ?? key;
    if (vars != null) {
      for (final entry in vars.entries) {
        text = text.replaceAll('{${entry.key}}', entry.value);
      }
    }
    return text;
  });
}

Future<void> _pumpPage(
  WidgetTester tester,
  AppController controller, {
  AppThemeMode themeMode = AppThemeMode.light,
  Size size = const Size(1000, 900),
  TextScaler textScaler = TextScaler.noScaling,
  bool disableAnimations = false,
  VoidCallback? onBack,
}) async {
  _bindShortTranslator();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final dark = themeMode == AppThemeMode.dark;
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: textScaler,
            disableAnimations: disableAnimations,
          ),
          child: SettingsPage(controller: controller, onBack: onBack),
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<({AppController controller, FakeEngineGateway gateway})> _pumpLoaded(
  WidgetTester tester, {
  GuiSettings? settings,
  AppThemeMode themeMode = AppThemeMode.light,
  Size size = const Size(1000, 900),
  TextScaler textScaler = TextScaler.noScaling,
  bool disableAnimations = false,
  VoidCallback? onBack,
}) async {
  final gateway = FakeEngineGateway(settings: settings);
  final controller = AppController(gateway: gateway, cwd: '/work');
  addTearDown(controller.dispose);
  await controller.initialize();
  await _pumpPage(
    tester,
    controller,
    themeMode: themeMode,
    size: size,
    textScaler: textScaler,
    disableAnimations: disableAnimations,
    onBack: onBack,
  );
  await tester.pumpAndSettle();
  return (controller: controller, gateway: gateway);
}

Finder _field(String name) => find.descendant(
  of: find.byKey(Key('settings-field-$name')),
  matching: find.byType(EditableText),
);

String _fieldText(WidgetTester tester, String name) =>
    tester.widget<EditableText>(_field(name)).controller.text;

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  group('加载与空态', () {
    testWidgets('设置未加载时显示 LoadingState，加载后渲染表单且无保存栏', (tester) async {
      final gateway = FakeEngineGateway();
      final controller = AppController(gateway: gateway, cwd: '/work');
      addTearDown(controller.dispose);
      await _pumpPage(tester, controller);
      expect(find.byKey(const Key('skeleton-shimmer')), findsNothing);

      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(LoadingState), findsOneWidget);
      expect(find.byKey(const Key('skeleton-shimmer')), findsOneWidget);
      expect(find.byKey(const Key('settings-save')), findsNothing);

      await controller.initialize();
      await tester.pumpAndSettle();
      expect(find.byType(LoadingState), findsNothing);
      expect(find.byKey(const Key('settings-field-provider')), findsOneWidget);
      // 无未保存更改时不显示保存栏。
      expect(find.byKey(const Key('settings-save')), findsNothing);
      expect(find.byKey(const Key('settings-discard')), findsNothing);
    });

    testWidgets('加载失败显示 ErrorState，重试后加载成功', (tester) async {
      final gateway = FakeEngineGateway();
      gateway.fail('loadSettings', const GatewayException(message: 'broken'));
      final controller = AppController(gateway: gateway, cwd: '/work');
      addTearDown(controller.dispose);
      await controller.initialize();
      await _pumpPage(tester, controller);
      await tester.pump();

      expect(find.byType(ErrorState), findsOneWidget);
      expect(find.text('gui.settings.saveFailed'), findsOneWidget);

      gateway.clearFailure('loadSettings');
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.byType(ErrorState), findsNothing);
      expect(find.byKey(const Key('settings-field-provider')), findsOneWidget);
    });

    testWidgets('加载成功渲染分组字段、只读路径与当前值（定义列表）', (tester) async {
      final settings = EventFixtures.defaultSettings().copyWith(
        provider: 'openai',
        model: 'gpt-5-codex',
        baseUrl: 'https://api.example.com/v1',
        allowedDirs: const ['/tmp/a'],
        loadedFrom: const ['/home/u/.1t-code/settings.json'],
      );
      await _pumpLoaded(tester, settings: settings);

      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Theme'), findsOneWidget);
      expect(find.text('Language'), findsOneWidget);
      expect(_fieldText(tester, 'provider'), 'openai');
      expect(_fieldText(tester, 'model'), 'gpt-5-codex');
      expect(_fieldText(tester, 'baseUrl'), 'https://api.example.com/v1');
      expect(_fieldText(tester, 'allowedDirs'), '/tmp/a');
      final paths = tester
          .widgetList<SelectableText>(find.byType(SelectableText))
          .map((widget) => widget.data)
          .toList();
      expect(paths, contains('/home/u/.1t-code/settings.json'));
      // 版本号在「关于」定义列表，不在页头。
      expect(find.text('v0.3.0'), findsOneWidget);
      expect(find.text('1t-code'), findsOneWidget);
    });
  });

  group('v3 去卡片布局', () {
    testWidgets('设置页 0 卡片：内容区不用 SurfaceCard/Card 包裹分组', (tester) async {
      await _pumpLoaded(tester);
      expect(find.byType(SurfaceCard), findsNothing);
      expect(find.byType(Card), findsNothing);
      // 分区标题与说明直接铺在 canvas 上。
      final title = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const Key('settings-scroll')),
          matching: find.text('Model and provider'),
        ),
      );
      expect(title.style?.fontSize, 15);
      expect(title.style?.fontWeight, FontWeight.w600);
      final desc = tester.widget<Text>(
        find.text('Provider, model, and API key'),
      );
      expect(desc.style?.fontSize, 12);
      expect(desc.style?.color, isNotNull);
      // 行间用 1px divider 分隔。
      final dividers = tester.widgetList<Divider>(
        find.descendant(
          of: find.byKey(const Key('settings-scroll')),
          matching: find.byType(Divider),
        ),
      );
      expect(dividers, isNotEmpty);
      for (final divider in dividers) {
        expect(divider.thickness, 1);
        expect(divider.height, 1);
      }
    });

    testWidgets('两栏布局：左侧 200px 导航顶部对齐 + 右侧 maxWidth 720 内容列', (tester) async {
      await _pumpLoaded(tester);
      for (final id in const [
        'appearance',
        'model',
        'behavior',
        'update',
        'advanced',
        'about',
      ]) {
        expect(find.byKey(Key('settings-nav-$id')), findsOneWidget, reason: id);
      }
      final nav = find.byKey(const Key('settings-nav-appearance'));
      final scroll = find.byKey(const Key('settings-scroll'));
      final navSize = tester.getSize(nav);
      expect(navSize.height, 36);
      expect(navSize.width, closeTo(176, 1));
      expect(tester.getTopLeft(nav).dx, lessThan(tester.getTopLeft(scroll).dx));
      // 导航与内容首组标题顶部对齐（距顶 24）。
      expect(
        tester.getTopLeft(nav).dy - tester.getTopLeft(scroll).dy,
        closeTo(24, 2),
      );
      // 内容列 maxWidth 720（表单行宽 ≤ 720）。
      expect(
        tester.getSize(find.byKey(const Key('settings-field-model'))).width,
        lessThanOrEqualTo(720),
      );
      expect(find.text('Appearance'), findsWidgets);
      expect(find.text('Model and provider'), findsWidgets);
      expect(find.text('Provider, model, and API key'), findsOneWidget);
      expect(
        find.text('Configure models, appearance, and permissions'),
        findsOneWidget,
      );
    });

    testWidgets('行式表单：label 左、320 输入框右、行高 ≥56、聚焦 2px 输入边框', (tester) async {
      await _pumpLoaded(tester);
      final row = find.byKey(const Key('settings-field-provider'));
      final label = find.text('Provider');
      final textField = find.descendant(
        of: row,
        matching: find.byType(TextField),
      );
      final hoverRow = find
          .ancestor(of: row, matching: find.byType(AnimatedContainer))
          .first;
      expect(tester.getSize(hoverRow).height, greaterThanOrEqualTo(56));
      expect(tester.getSize(textField).width, 320);
      final labelCenter = tester.getCenter(label);
      final fieldCenter = tester.getCenter(textField);
      // 同一行：垂直中心近似对齐，label 在输入框左侧。
      expect((labelCenter.dy - fieldCenter.dy).abs(), lessThan(8));
      expect(labelCenter.dx, lessThan(fieldCenter.dx));

      final t = tester.element(row).tokens;
      final decoration = tester.widget<TextField>(textField).decoration!;
      expect(decoration.filled, isTrue);
      expect(decoration.fillColor, t.inputBg);
      final enabled = decoration.enabledBorder! as OutlineInputBorder;
      expect(enabled.borderSide.color, t.inputBorder);
      final focused = decoration.focusedBorder! as OutlineInputBorder;
      expect(focused.borderSide.color, t.inputBorderFocus);
      expect(focused.borderSide.width, 2);
    });

    testWidgets('分段控件扁平：无外框，选中项 rowSelected 底且无描边', (tester) async {
      await _pumpLoaded(tester);
      final t = tester.element(find.byType(SettingsPage)).tokens;
      final box = tester.widget<AnimatedContainer>(
        find.descendant(
          of: find.byKey(const Key('settings-theme-auto')),
          matching: find.byType(AnimatedContainer),
        ),
      );
      final decoration = box.decoration! as BoxDecoration;
      expect(decoration.color, t.rowSelected);
      expect(decoration.border, isNull);
      expect(box.constraints?.minHeight ?? box.constraints?.maxHeight, 32);
    });

    testWidgets('权限模式为单选行列表：本地化名称、无整行描边、选中态', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpLoaded(tester);
      final bypass = find.byKey(
        const Key('settings-permission-bypassPermissions'),
      );
      expect(find.text('Default (ask every time)'), findsOneWidget);
      expect(find.text('default'), findsNothing);
      await _tapVisible(tester, bypass);
      expect(find.text('High risk'), findsOneWidget);
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
      expect(find.text('Allow all'), findsOneWidget);
      expect(find.text('Confirm each time'), findsOneWidget);
      expect(
        tester.getSemantics(bypass),
        isSemantics(label: 'Bypass permissions', isSelected: true),
      );
      final t = tester.element(find.byType(SettingsPage)).tokens;
      final box = tester.widget<AnimatedContainer>(
        find.descendant(of: bypass, matching: find.byType(AnimatedContainer)),
      );
      final decoration = box.decoration! as BoxDecoration;
      expect(decoration.color, t.rowSelected);
      expect(decoration.border, isNull);
      handle.dispose();
    });

    testWidgets('点击分组导航切换选中并滚动到对应分组', (tester) async {
      await _pumpLoaded(tester);
      final scrollView = tester.widget<SingleChildScrollView>(
        find.byKey(const Key('settings-scroll')),
      );
      expect(scrollView.primary, isFalse);
      expect(scrollView.controller, isNotNull);
      expect(scrollView.controller!.offset, 0);

      await tester.tap(find.byKey(const Key('settings-nav-behavior')));
      await tester.pumpAndSettle();
      expect(scrollView.controller!.offset, greaterThan(0));
      final handle = tester.ensureSemantics();
      expect(
        tester.getSemantics(find.byKey(const Key('settings-nav-behavior'))),
        isSemantics(label: 'Behavior', isSelected: true, isButton: true),
      );
      expect(
        tester.getSemantics(find.byKey(const Key('settings-nav-appearance'))),
        isSemantics(label: 'Appearance', isSelected: false, isButton: true),
      );
      handle.dispose();

      await tester.tap(find.byKey(const Key('settings-nav-appearance')));
      await tester.pumpAndSettle();
      expect(scrollView.controller!.offset, 0);
    });

    testWidgets('进入设置页初始滚动在顶部（重建后仍归零）', (tester) async {
      final loaded = await _pumpLoaded(tester);
      var scrollView = tester.widget<SingleChildScrollView>(
        find.byKey(const Key('settings-scroll')),
      );
      expect(scrollView.controller!.offset, 0);
      await tester.drag(
        find.byKey(const Key('settings-scroll')),
        const Offset(0, -600),
      );
      await tester.pumpAndSettle();
      expect(scrollView.controller!.offset, greaterThan(0));
      // 重新挂载（模拟从侧栏 / Ctrl+, 再次进入）应回到顶部。
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(size: const Size(1000, 900)),
              child: SettingsPage(controller: loaded.controller),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      scrollView = tester.widget<SingleChildScrollView>(
        find.byKey(const Key('settings-scroll')),
      );
      expect(scrollView.controller!.offset, 0);
    });

    testWidgets('宽度 <900 时左侧导航变为顶部横向 chips 且可切换', (tester) async {
      await _pumpLoaded(tester, size: const Size(700, 800));
      final nav = find.byKey(const Key('settings-nav-behavior'));
      expect(nav, findsOneWidget);
      final scroll = find.byKey(const Key('settings-scroll'));
      expect(tester.getTopLeft(nav).dy, lessThan(tester.getTopLeft(scroll).dy));
      // chip 高 32、无描边。
      expect(tester.getSize(nav).height, 32);
      final chipBox = tester.widget<Container>(
        find.descendant(of: nav, matching: find.byType(Container)).first,
      );
      final decoration = chipBox.decoration! as BoxDecoration;
      expect(decoration.border, isNull);
      await tester.tap(nav);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.widget<SingleChildScrollView>(scroll).controller!.offset,
        greaterThan(0),
      );
    });

    testWidgets('宽度 =900 时保持两栏布局', (tester) async {
      await _pumpLoaded(tester, size: const Size(900, 800));
      final nav = find.byKey(const Key('settings-nav-appearance'));
      final scroll = find.byKey(const Key('settings-scroll'));
      expect(tester.getTopLeft(nav).dx, lessThan(tester.getTopLeft(scroll).dx));
      expect(
        tester.getTopLeft(nav).dy,
        closeTo(tester.getTopLeft(scroll).dy + 24, 2),
      );
    });
  });

  group('保存栏（仅 dirty 时出现）', () {
    testWidgets('未保存更改出现保存栏与提示，放弃后保存栏消失', (tester) async {
      await _pumpLoaded(tester);
      expect(find.byKey(const Key('settings-save')), findsNothing);
      expect(find.byKey(const Key('settings-discard')), findsNothing);
      expect(find.text('Unsaved changes'), findsNothing);

      await tester.enterText(_field('model'), 'dirty-model');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings-save')), findsOneWidget);
      expect(find.byKey(const Key('settings-discard')), findsOneWidget);
      expect(find.text('Unsaved changes'), findsOneWidget);

      await tester.tap(find.byKey(const Key('settings-discard')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(ConfirmDialog),
          matching: find.text('Discard changes'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings-save')), findsNothing);
      expect(find.text('Unsaved changes'), findsNothing);
    });

    testWidgets('保存栏 sticky 底栏：surface 底 + 顶部 1px hairline、无阴影', (
      tester,
    ) async {
      await _pumpLoaded(tester);
      await tester.enterText(_field('model'), 'dirty-model');
      await tester.pumpAndSettle();
      final t = tester.element(find.byType(SettingsPage)).tokens;
      final bar = find.ancestor(
        of: find.byKey(const Key('settings-save')),
        matching: find.byWidgetPredicate(
          (w) =>
              w is DecoratedBox &&
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).color == t.surface &&
              (w.decoration as BoxDecoration).border != null,
        ),
      );
      expect(bar, findsOneWidget);
      final decoration =
          tester.widget<DecoratedBox>(bar.first).decoration as BoxDecoration;
      expect(decoration.boxShadow, isNull);
      final border = decoration.border! as Border;
      expect(border.top.width, 1);
      expect(border.top.color, t.borderHairline);
      // 位于页面底部：按钮中心在滚动区下方。
      expect(
        tester.getCenter(find.byKey(const Key('settings-save'))).dy,
        greaterThan(
          tester.getBottomLeft(find.byKey(const Key('settings-scroll'))).dy - 1,
        ),
      );
    });
  });

  group('校验', () {
    testWidgets('提交时校验非法 URL、maxTurns 越界、阈值越界并就近显示', (tester) async {
      final loaded = await _pumpLoaded(tester);
      await tester.enterText(_field('baseUrl'), 'ftp://bad');
      await tester.enterText(_field('maxTurns'), '0');
      await tester.enterText(_field('compactThreshold'), '2');
      await tester.pump();

      expect(find.byKey(const Key('settings-save')), findsOneWidget);
      await tester.tap(find.byKey(const Key('settings-save')));
      await tester.pumpAndSettle();

      expect(loaded.gateway.calls, isNot(contains('saveSettings')));
      expect(find.byKey(const Key('settings-error-baseUrl')), findsOne);
      expect(find.byKey(const Key('settings-error-maxTurns')), findsOne);
      expect(
        find.byKey(const Key('settings-error-compactThreshold')),
        findsOne,
      );
      expect(find.text('gui.settings.fieldUrl'), findsOneWidget);
      expect(find.text('gui.settings.fieldIntRange'), findsOneWidget);
      expect(find.text('gui.settings.fieldThresholdRange'), findsOneWidget);
      final inputBottom = tester.getBottomLeft(_field('baseUrl')).dy;
      final errorTop = tester
          .getTopLeft(find.byKey(const Key('settings-error-baseUrl')))
          .dy;
      expect(errorTop, greaterThanOrEqualTo(inputBottom));
      expect(
        find.descendant(
          of: find.byKey(const Key('settings-field-baseUrl')),
          matching: find.byKey(const Key('settings-error-baseUrl')),
        ),
        findsOneWidget,
      );
    });

    testWidgets('必填字段为空时提示 fieldRequired，修改后错误清除', (tester) async {
      await _pumpLoaded(tester);
      await tester.enterText(_field('model'), '   ');
      await tester.pump();
      await tester.tap(find.byKey(const Key('settings-save')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings-error-model')), findsOneWidget);
      expect(find.text('gui.settings.fieldRequired'), findsOneWidget);

      await tester.enterText(_field('model'), 'next-model');
      await tester.pump();
      expect(find.byKey(const Key('settings-error-model')), findsNothing);
    });

    testWidgets('字段失焦时校验 URL 格式', (tester) async {
      await _pumpLoaded(tester);
      await tester.enterText(_field('baseUrl'), 'not-a-url');
      await tester.pump();
      expect(find.byKey(const Key('settings-error-baseUrl')), findsNothing);

      await tester.tap(_field('model'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings-error-baseUrl')), findsOneWidget);
      expect(find.text('gui.settings.fieldUrl'), findsOneWidget);
    });

    testWidgets('关闭自动压缩后阈值错误清除且阈值输入禁用', (tester) async {
      await _pumpLoaded(tester);
      await tester.enterText(_field('compactThreshold'), '2');
      await tester.pump();
      await tester.tap(find.byKey(const Key('settings-save')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('settings-error-compactThreshold')),
        findsOneWidget,
      );

      await _tapVisible(
        tester,
        find.byKey(const Key('settings-switch-autoCompact')),
      );
      expect(
        find.byKey(const Key('settings-error-compactThreshold')),
        findsNothing,
      );
      final field = tester.widget<TextField>(
        find.descendant(
          of: find.byKey(const Key('settings-field-compactThreshold')),
          matching: find.byType(TextField),
        ),
      );
      expect(field.enabled, isFalse);
    });
  });

  group('保存', () {
    testWidgets('保存成功写盘、显示 SnackBar 且保存栏消失', (tester) async {
      final loaded = await _pumpLoaded(tester);
      await tester.enterText(_field('model'), 'gpt-new');
      await tester.pump();
      await tester.tap(find.byKey(const Key('settings-save')));
      await tester.pumpAndSettle();

      expect(loaded.gateway.calls, contains('saveSettings'));
      expect(loaded.gateway.settings.model, 'gpt-new');
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Saved'), findsOneWidget);
      expect(find.byKey(const Key('settings-save')), findsNothing);
      expect(_fieldText(tester, 'model'), 'gpt-new');
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });

    testWidgets('保存失败保留输入、内联报错并可重试成功', (tester) async {
      final loaded = await _pumpLoaded(tester);
      loaded.gateway.fail(
        'saveSettings',
        const GatewayException(message: 'disk full'),
      );
      await tester.enterText(_field('model'), 'kept-model');
      await tester.pump();
      await tester.tap(find.byKey(const Key('settings-save')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('settings-save-error')), findsOneWidget);
      expect(find.text('gui.settings.saveFailed'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsWidgets);
      expect(_fieldText(tester, 'model'), 'kept-model');
      // 保存失败仍 dirty：保存栏保留。
      expect(find.byKey(const Key('settings-save')), findsOneWidget);

      loaded.gateway.clearFailure('saveSettings');
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('settings-save-error')),
          matching: find.text('Retry'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings-save-error')), findsNothing);
      expect(loaded.gateway.settings.model, 'kept-model');
      expect(find.byKey(const Key('settings-save')), findsNothing);
      expect(
        loaded.gateway.calls.where((c) => c == 'saveSettings'),
        hasLength(2),
      );
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });

    testWidgets('高级分组字段直接显示，可编辑搜索地址并校验', (tester) async {
      final loaded = await _pumpLoaded(tester);
      expect(find.byKey(const Key('settings-field-searchUrl')), findsOneWidget);
      expect(
        find.byKey(const Key('settings-field-outputStyle')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('settings-advanced-toggle')), findsNothing);
      await tester.enterText(_field('searchUrl'), 'bad');
      await tester.enterText(_field('updateUrl'), 'bad');
      await tester.pump();
      await tester.tap(find.byKey(const Key('settings-save')));
      await tester.pumpAndSettle();
      expect(loaded.gateway.calls, isNot(contains('saveSettings')));
      expect(find.byKey(const Key('settings-error-searchUrl')), findsOneWidget);
      expect(find.byKey(const Key('settings-error-updateUrl')), findsOneWidget);
    });
  });

  group('主题与语言', () {
    testWidgets('切换主题立即调用 setThemeMode 并写盘', (tester) async {
      final handle = tester.ensureSemantics();
      final loaded = await _pumpLoaded(tester);
      await tester.tap(find.byKey(const Key('settings-theme-dark')));
      await tester.pumpAndSettle();

      expect(loaded.gateway.calls, contains('saveTheme:dark'));
      expect(loaded.controller.themeMode, AppThemeMode.dark);
      expect(
        tester.getSemantics(find.byKey(const Key('settings-theme-dark'))),
        isSemantics(label: 'Dark', isSelected: true, isButton: true),
      );
      // 主题即时生效，不产生未保存更改，不出现保存栏。
      expect(find.byKey(const Key('settings-save')), findsNothing);
      handle.dispose();
    });

    testWidgets('主题切换失败时回滚选择并展示 settingsError', (tester) async {
      final handle = tester.ensureSemantics();
      final loaded = await _pumpLoaded(tester);
      loaded.gateway.fail(
        'saveTheme',
        const GatewayException(message: 'denied'),
      );
      await tester.tap(find.byKey(const Key('settings-theme-dark')));
      await tester.pumpAndSettle();

      expect(loaded.controller.themeMode, AppThemeMode.system);
      expect(find.byKey(const Key('settings-save-error')), findsOneWidget);
      expect(find.text('gui.settings.saveFailed'), findsOneWidget);
      expect(
        tester.getSemantics(find.byKey(const Key('settings-theme-auto'))),
        isSemantics(label: 'Follow system', isSelected: true, isButton: true),
      );
      handle.dispose();
    });

    testWidgets('切换语言立即调用 setLanguage 并写盘', (tester) async {
      final settings = EventFixtures.defaultSettings(language: AppLanguage.zh);
      final loaded = await _pumpLoaded(tester, settings: settings);
      expect(loaded.controller.language, AppLanguage.zh);

      await tester.tap(find.byKey(const Key('settings-language-en')));
      await tester.pumpAndSettle();

      expect(loaded.gateway.calls, contains('saveLanguage:en'));
      expect(loaded.controller.language, AppLanguage.en);
      expect(find.byKey(const Key('settings-save')), findsNothing);
    });
  });

  group('放弃更改与返回', () {
    testWidgets('放弃更改弹出确认，确认后恢复原值且不保存', (tester) async {
      final loaded = await _pumpLoaded(tester);
      await tester.enterText(_field('model'), 'edited-model');
      await tester.pump();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('settings-discard')));
      await tester.pumpAndSettle();
      expect(find.byType(ConfirmDialog), findsOneWidget);
      expect(find.text('Discard unsaved changes?'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(ConfirmDialog),
          matching: find.text('Discard changes'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ConfirmDialog), findsNothing);
      expect(_fieldText(tester, 'model'), 'claude-sonnet-4-5');
      expect(loaded.gateway.calls, isNot(contains('saveSettings')));
    });

    testWidgets('继续编辑保留输入；无改动时不显示放弃按钮', (tester) async {
      await _pumpLoaded(tester);
      expect(find.byKey(const Key('settings-discard')), findsNothing);

      await tester.enterText(_field('model'), 'keep-me');
      await tester.pumpAndSettle();
      final discard = tester.widget<AppButton>(
        find.byKey(const Key('settings-discard')),
      );
      expect(discard.onPressed, isNotNull);
      await tester.tap(find.byKey(const Key('settings-discard')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(ConfirmDialog),
          matching: find.text('Keep editing'),
        ),
      );
      await tester.pumpAndSettle();
      expect(_fieldText(tester, 'model'), 'keep-me');
    });

    testWidgets('返回按钮：有未保存改动先确认，确认后回调 onBack', (tester) async {
      var backs = 0;
      await _pumpLoaded(tester, onBack: () => backs++);
      await tester.enterText(_field('model'), 'dirty');
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('settings-back')));
      await tester.pumpAndSettle();
      expect(find.byType(ConfirmDialog), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(ConfirmDialog),
          matching: find.text('Discard changes'),
        ),
      );
      await tester.pumpAndSettle();
      expect(backs, 1);
      expect(_fieldText(tester, 'model'), 'claude-sonnet-4-5');

      await tester.tap(find.byKey(const Key('settings-back')));
      await tester.pumpAndSettle();
      expect(backs, 2);
    });

    testWidgets('无 onBack 时返回按钮将导航切回聊天页', (tester) async {
      final loaded = await _pumpLoaded(tester);
      expect(loaded.controller.nav, AppNav.chat);
      loaded.controller.setNav(AppNav.settings);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings-back')));
      await tester.pumpAndSettle();
      expect(loaded.controller.nav, AppNav.chat);
    });
  });

  group('无障碍与自适应', () {
    testWidgets('Tab 键可遍历到保存按钮，顺序与视觉一致', (tester) async {
      await _pumpLoaded(tester);
      await tester.enterText(_field('model'), 'tab-model');
      await tester.pumpAndSettle();
      var reachedField = false;
      var reachedSave = false;
      for (var i = 0; i < 80 && !reachedSave; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final context = FocusManager.instance.primaryFocus?.context;
        if (context == null) continue;
        if (context.findAncestorWidgetOfExactType<TextField>() != null) {
          reachedField = true;
        }
        final button = context.findAncestorWidgetOfExactType<AppButton>();
        if (button?.key == const Key('settings-save')) reachedSave = true;
      }
      expect(reachedField, isTrue);
      expect(reachedSave, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('保存按钮与主题选项具备语义标签与选中状态', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpLoaded(tester);
      expect(
        tester.getSemantics(find.byKey(const Key('settings-theme-auto'))),
        isSemantics(label: 'Follow system', isSelected: true),
      );
      expect(
        tester.getSemantics(find.byKey(const Key('settings-theme-light'))),
        isSemantics(label: 'Light', isSelected: false),
      );
      await tester.enterText(_field('model'), 'semantics-model');
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(find.byKey(const Key('settings-save'))),
        isSemantics(label: 'Save changes', isButton: true),
      );
      handle.dispose();
    });

    testWidgets('亮/暗双主题下渲染正常并应用对应令牌与对比度', (tester) async {
      for (final mode in [AppThemeMode.light, AppThemeMode.dark]) {
        await _pumpLoaded(tester, themeMode: mode);
        expect(tester.takeException(), isNull);
        final theme = Theme.of(tester.element(find.byType(SettingsPage)));
        final t = theme.extension<AppTokens>();
        expect(t, isNotNull);
        expect(
          theme.brightness,
          mode == AppThemeMode.dark ? Brightness.dark : Brightness.light,
        );
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, t!.canvas);
        // 对比度：正文/辅助文本 ≥4.5，控件边框与焦点 ≥3。
        expect(_contrast(t.text, t.canvas), greaterThanOrEqualTo(4.5));
        expect(_contrast(t.textMuted, t.canvas), greaterThanOrEqualTo(4.5));
        expect(_contrast(t.text, t.rowSelected), greaterThanOrEqualTo(4.5));
        expect(_contrast(t.text, t.surface), greaterThanOrEqualTo(4.5));
        expect(_contrast(t.inputBorder, t.inputBg), greaterThanOrEqualTo(3));
        expect(
          _contrast(t.inputBorderFocus, t.inputBg),
          greaterThanOrEqualTo(3),
        );
        expect(_contrast(t.primaryOn, t.primary), greaterThanOrEqualTo(4.5));
        expect(_contrast(t.warningText, t.surface), greaterThanOrEqualTo(4.5));
      }
    });

    testWidgets('textScaler 2.0 窄窗口（含 dirty 保存栏）下可滚动且不溢出', (tester) async {
      for (final mode in [AppThemeMode.light, AppThemeMode.dark]) {
        await _pumpLoaded(
          tester,
          themeMode: mode,
          size: const Size(600, 800),
          textScaler: const TextScaler.linear(2.0),
          disableAnimations: true,
        );
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('settings-scroll')), findsOneWidget);
        await tester.drag(
          find.byKey(const Key('settings-scroll')),
          const Offset(0, -1200),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.drag(
          find.byKey(const Key('settings-scroll')),
          const Offset(0, -1200),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.enterText(_field('model'), 'scaled-model');
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('settings-save')), findsOneWidget);
        expect(find.text('Unsaved changes'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });
  });
}

extension on GuiSettings {
  GuiSettings copyWith({
    String? provider,
    String? model,
    String? baseUrl,
    List<String>? allowedDirs,
    List<String>? loadedFrom,
  }) => GuiSettings(
    theme: theme,
    language: language,
    provider: provider ?? this.provider,
    model: model ?? this.model,
    baseUrl: baseUrl ?? this.baseUrl,
    apiKeyEnv: apiKeyEnv,
    permissionMode: permissionMode,
    maxTurns: maxTurns,
    autoCompact: autoCompact,
    compactThreshold: compactThreshold,
    sandbox: sandbox,
    allowPrivateFetch: allowPrivateFetch,
    allowedDirs: allowedDirs ?? this.allowedDirs,
    updateUrl: updateUrl,
    outputStyle: outputStyle,
    searchUrl: searchUrl,
    loadedFrom: loadedFrom ?? this.loadedFrom,
  );
}
