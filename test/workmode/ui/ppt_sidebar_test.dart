// Widget tests for the sidebar PPT work panel (PptWorkSidebar): empty state,
// new/open actions, slide chips, inline editing via the controller, live
// "model is editing" activity and light/dark theme builds without overflow.

import 'dart:convert';
import 'dart:io';

import 'package:baocode/l10n/l10n.dart';
import 'package:baocode/theme/app_theme.dart';
import 'package:baocode/theme/workbench_theme.dart';
import 'package:baocode/workmode/ui/ppt_sidebar.dart';
import 'package:baocode/workmode/workmode.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../ppt_test_support.dart';

/// FakePptService with synchronous temp JSON writes, so controller edits
/// complete on microtasks inside widget tests (no real async file I/O).
class _SyncFakeService extends FakePptService {
  _SyncFakeService({super.tempRoot, super.outlines});

  int _counter = 0;

  @override
  Future<String> writeTempJson(
    Object content, {
    String prefix = 'action',
  }) async {
    final base = tempRoot ?? Directory.systemTemp;
    final dir = Directory(p.join(base.path, 'tmp'))
      ..createSync(recursive: true);
    final file = File(p.join(dir.path, '${prefix}_${_counter++}.json'));
    file.writeAsStringSync(jsonEncode(content));
    return file.path;
  }
}

/// Records calls made by the sidebar and optionally short-circuits them.
class _SpyController extends PptWorkController {
  _SpyController({required PptService service, super.debounce})
    : super(service: service);

  int createNewCalls = 0;
  String? lastNewTitle;
  final List<
    ({int page, String? title, String? bulletsText, String? notesText})
  >
  updates = [];

  @override
  Future<void> createNew({String title = '未命名演示文稿', String? savePath}) async {
    createNewCalls++;
    lastNewTitle = title;
  }

  @override
  Future<void> updateSlide(
    int page, {
    String? title,
    String? bulletsText,
    String? notesText,
    bool debounce = true,
  }) {
    updates.add((
      page: page,
      title: title,
      bulletsText: bulletsText,
      notesText: notesText,
    ));
    return super.updateSlide(
      page,
      title: title,
      bulletsText: bulletsText,
      notesText: notesText,
      debounce: debounce,
    );
  }
}

void main() {
  late Directory tmp;
  late String deckAbs;
  late FakePptService fake;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('wm-ppt-sidebar-');
    deckAbs = p.normalize(p.join(tmp.path, 'deck.pptx'));
    fake = _SyncFakeService(
      tempRoot: tmp,
      outlines: {deckAbs: makeOutline(deckAbs, 2)},
    );
    File(deckAbs).writeAsBytesSync([0]);
    // Materialize the fake rendered PNGs so Image.file has real files.
    for (var i = 1; i <= 4; i++) {
      File(p.join(tmp.path, 'slide-${i.toString().padLeft(2, '0')}.png'))
          .writeAsBytesSync(kTestPngBytes);
    }
    PptWorkBus.instance.setActivePath(null);
  });

  tearDown(() async {
    PptWorkBus.instance.setActivePath(null);
    await Future<void>.delayed(Duration.zero);
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  Widget wrap(PptWorkController c, {double width = 320, double height = 760}) {
    return MaterialApp(
      theme: buildAppTheme(),
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            height: height,
            child: PptWorkSidebar(controller: c),
          ),
        ),
      ),
    );
  }

  Future<void> pumpUntil(
    WidgetTester tester,
    bool Function() ready, {
    int tries = 100,
  }) async {
    for (var i = 0; i < tries && !ready(); i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(ready(), isTrue);
  }

  testWidgets('empty state shows hint, New and Open; New calls createNew', (
    tester,
  ) async {
    final c = _SpyController(service: fake, debounce: Duration.zero);
    addTearDown(c.dispose);
    await tester.pumpWidget(wrap(c));
    await tester.pump();

    expect(find.text('PPT 工作台'), findsOneWidget);
    expect(find.text('在对话中让模型创建或修改 PPT，或点击新建/打开'), findsOneWidget);
    expect(find.text('新建演示文稿'), findsOneWidget);
    expect(find.text('打开 PPT…'), findsOneWidget);
    expect(find.text('标题'), findsNothing);

    await tester.tap(find.text('新建演示文稿'));
    await tester.pump();
    expect(c.createNewCalls, 1);
    expect(c.lastNewTitle, '未命名演示文稿');
  });

  testWidgets('Open dialog accepts a path and opens the presentation', (
    tester,
  ) async {
    final c = _SpyController(service: fake, debounce: Duration.zero);
    addTearDown(c.dispose);
    await tester.pumpWidget(wrap(c));
    await tester.pump();

    await tester.tap(find.text('打开 PPT…'));
    await tester.pumpAndSettle();
    expect(find.text('打开 PPT'), findsOneWidget);
    expect(find.text('输入 .pptx 文件路径'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, deckAbs);
    await tester.tap(find.text('打开').last);
    await pumpUntil(tester, () => c.isOpen);
    await pumpUntil(tester, () => find.text('标题').evaluate().isNotEmpty);
    expect(c.activePath, deckAbs);
    expect(find.text('deck.pptx'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('opened deck shows slide chips, fields and preview; editing a '
      'title calls controller.updateSlide', (tester) async {
    final c = _SpyController(service: fake, debounce: Duration.zero);
    addTearDown(c.dispose);
    await c.open(deckAbs);

    await tester.pumpWidget(wrap(c));
    await tester.pump();

    // Header: title, file name, refresh/close buttons.
    expect(find.text('PPT 工作台'), findsOneWidget);
    expect(find.text('deck.pptx'), findsOneWidget);
    expect(find.byTooltip('刷新'), findsOneWidget);
    expect(find.byTooltip('关闭'), findsOneWidget);

    // Page chips 1 and 2, add/delete actions.
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.byTooltip('添加页'), findsOneWidget);
    expect(find.byTooltip('删除当前页'), findsOneWidget);

    // Editable fields for the selected page.
    expect(find.text('要点（每行一条）'), findsOneWidget);
    expect(find.text('备注'), findsOneWidget);
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(3));
    expect(tester.widget<TextField>(fields.at(0)).controller!.text, '标题 1');
    expect(
      tester.widget<TextField>(fields.at(1)).controller!.text,
      '要点 1a\n要点 1b',
    );

    // Preview area and footer hint.
    expect(find.text('渲染预览'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('模型直接修改当前 PPT；每次修改会自动保存并刷新预览'), findsOneWidget);

    // Typing a title calls updateSlide for page 1 with the whole field set.
    await tester.enterText(fields.at(0), '用户新标题');
    await tester.pump();
    expect(c.updates, isNotEmpty);
    final u = c.updates.last;
    expect(u.page, 1);
    expect(u.title, '用户新标题');
    expect(u.bulletsText, '要点 1a\n要点 1b');
    expect(u.notesText, '');

    await pumpUntil(tester, () => c.outline!.slides.first.title == '用户新标题');
    // Field text is kept (no focus loss / reset).
    expect(tester.widget<TextField>(fields.at(0)).controller!.text, '用户新标题');

    // Switch to page 2: chips select the page and fields follow.
    await tester.tap(find.text('2'));
    await tester.pump();
    expect(c.selectedPage, 2);
    await tester.pump();
    expect(tester.widget<TextField>(fields.at(0)).controller!.text, '标题 2');
    await pumpUntil(tester, () => c.renderPaths.containsKey(2));

    // Add a slide from the strip: appended after the selected (last) page,
    // so the new page 3 becomes selected and gets a chip.
    await tester.tap(find.byTooltip('添加页'));
    await pumpUntil(tester, () => c.outline!.slideCount == 3);
    await tester.pump();
    expect(c.selectedPage, 3);
    expect(find.text('3'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('live activity shows "模型正在编辑第 N 页…" and typing preview, '
      'then clears on completion', (tester) async {
    final c = _SpyController(service: fake, debounce: Duration.zero);
    addTearDown(c.dispose);
    await c.open(deckAbs);

    await tester.pumpWidget(wrap(c));
    await tester.pump();
    expect(find.textContaining('模型正在编辑'), findsNothing);

    PptWorkBus.instance.reportActivity(
      const PptToolActivity(
        phase: PptActivityPhase.started,
        tool: 'ppt_edit',
        path: null,
        action: 'update_slide',
        slide: 1,
        input: {'title': '模型正在写的标题'},
      ),
    );
    await pumpUntil(
      tester,
      () => find.text('模型正在编辑第 1 页…').evaluate().isNotEmpty,
    );
    expect(find.text('模型正在编辑第 1 页…'), findsOneWidget);
    // The unfocused title field previews what the model is writing, revealed
    // progressively like typing.
    expect(find.textContaining('预览中的新内容'), findsWidgets);
    await tester.pump(const Duration(milliseconds: 1600));
    expect(find.textContaining('模型正在写的标题'), findsWidgets);

    fake.outlines[deckAbs] = PptOutline(
      path: deckAbs,
      slides: [
        const PptSlide(index: 1, title: '模型正在写的标题'),
        ...makeOutline(deckAbs, 2).slides.skip(1),
      ],
    );
    PptWorkBus.instance.reportActivity(
      const PptToolActivity(
        phase: PptActivityPhase.completed,
        tool: 'ppt_edit',
        path: null,
        action: 'update_slide',
        slide: 1,
        input: {'title': '模型正在写的标题'},
        ok: true,
        page: 1,
      ),
    );
    await pumpUntil(
      tester,
      () => find.textContaining('模型正在编辑').evaluate().isEmpty,
    );
    await pumpUntil(tester, () => c.outline!.slides.first.title == '模型正在写的标题');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('模型正在编辑'), findsNothing);
    final titleField = find.byType(TextField).first;
    await pumpUntil(
      tester,
      () => tester.widget<TextField>(titleField).controller!.text == '模型正在写的标题',
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('renders in a light theme at narrow width without overflow', (
    tester,
  ) async {
    final previous = WorkbenchThemeService.instance;
    final light = WorkbenchThemeService()
      ..restore(setting: ThemeSettingDefaults.colorThemeLight);
    WorkbenchThemeService.instance = light;
    addTearDown(() {
      WorkbenchThemeService.instance = previous;
      light.dispose();
    });
    expect(light.colors.dark, isFalse);

    final c = _SpyController(service: fake, debounce: Duration.zero);
    addTearDown(c.dispose);
    await c.open(deckAbs);

    await tester.pumpWidget(wrap(c, width: 280, height: 720));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('PPT 工作台'), findsOneWidget);
    expect(find.text('标题'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('dark theme build keeps the same structure without exceptions', (
    tester,
  ) async {
    final c = _SpyController(service: fake, debounce: Duration.zero);
    addTearDown(c.dispose);
    await c.open(deckAbs);

    await tester.pumpWidget(wrap(c, width: 280, height: 720));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(WorkbenchThemeService.instance.colors.dark, isTrue);
    expect(find.text('deck.pptx'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
