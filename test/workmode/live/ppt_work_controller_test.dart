// PptWorkController: the change notifier behind the sidebar PPT panel.
// In-memory logic tests use FakePptService (no PowerPoint needed); the COM
// integration test drives a real PowerPoint through PptService and is
// skipped on machines without it.

import 'dart:async';
import 'dart:io';

import 'package:baocode/workmode/workmode.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../ppt_test_support.dart';

void main() {
  late Directory tmp;
  late String deckAbs;
  late FakePptService fake;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('wm-ppt-controller-');
    deckAbs = p.normalize(p.join(tmp.path, 'deck.pptx'));
    fake = FakePptService(
      tempRoot: tmp,
      outlines: {deckAbs: makeOutline(deckAbs, 2)},
    );
    File(deckAbs).writeAsBytesSync([0]);
    PptWorkBus.instance.setActivePath(null);
  });

  tearDown(() async {
    PptWorkBus.instance.setActivePath(null);
    await Future<void>.delayed(Duration.zero);
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  Future<void> until(bool Function() ready) async {
    for (var i = 0; i < 300 && !ready(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(ready(), isTrue);
  }

  group('controller with FakePptService', () {
    test(
      'open loads outline + first render and marks the bus active path',
      () async {
        final c = PptWorkController(service: fake);
        addTearDown(c.dispose);
        var notified = 0;
        c.addListener(() => notified++);

        await c.open(deckAbs);
        expect(c.isOpen, isTrue);
        expect(c.activePath, deckAbs);
        expect(c.outline!.slideCount, 2);
        expect(c.outline!.slides.first.title, '标题 1');
        expect(c.selectedPage, 1);
        expect(c.renderPaths[1], endsWith('slide-01.png'));
        expect(c.error, isNull);
        expect(c.busy, isFalse);
        expect(PptWorkBus.instance.activePath, deckAbs);
        expect(notified, greaterThan(0));

        await c.close();
        expect(c.isOpen, isFalse);
        expect(c.activePath, isNull);
        expect(c.outline, isNull);
        expect(c.renderPaths, isEmpty);
        expect(PptWorkBus.instance.activePath, isNull);
      },
    );

    test(
      'open rejects non-pptx and missing files with a clear error',
      () async {
        final c = PptWorkController(service: fake);
        addTearDown(c.dispose);
        final txt = p.join(tmp.path, 'notes.txt');
        File(txt).writeAsStringSync('hi');

        await c.open(txt);
        expect(c.isOpen, isFalse);
        expect(c.error, contains('不是 .pptx'));

        await c.open(p.join(tmp.path, 'missing.pptx'));
        expect(c.isOpen, isFalse);
        expect(c.error, contains('不存在'));
      },
    );

    test('selectPage clamps and lazily renders uncached pages', () async {
      final c = PptWorkController(service: fake);
      addTearDown(c.dispose);
      await c.open(deckAbs);
      fake.renderCalls.clear();

      c.selectPage(2);
      expect(c.selectedPage, 2);
      await until(() => c.renderPaths.containsKey(2));
      expect(fake.renderCalls, [
        [2],
      ]);

      c.selectPage(99);
      expect(c.selectedPage, 2);
      c.selectPage(0);
      expect(c.selectedPage, 1);
    });

    test(
      'updateSlide with debounce merges consecutive typing into one edit',
      () async {
        final c = PptWorkController(
          service: fake,
          debounce: const Duration(milliseconds: 60),
        );
        addTearDown(c.dispose);
        await c.open(deckAbs);
        fake.editCalls.clear();
        final changed = <String>[];
        final sub = PptWorkBus.instance.filesChanged.listen(changed.add);
        addTearDown(sub.cancel);

        await c.updateSlide(1, title: '新');
        await c.updateSlide(1, title: '新标');
        await c.updateSlide(1, title: '新标题');
        expect(fake.editCalls, isEmpty, reason: 'still inside the debounce');

        await until(() => c.outline!.slides.first.title == '新标题');
        expect(fake.editCalls, hasLength(1));
        expect(fake.editCalls.single['action'], 'update_slide');
        expect(fake.editCalls.single['slide'], 1);
        expect(fake.editCalls.single['title'], '新标题');
        // Merged typing mentions bullets/notes too (unchanged fields are not
        // sent by the UI) — only title was sent here.
        expect(fake.editCalls.single.containsKey('bullets'), isFalse);
        expect(c.renderPaths[1], endsWith('slide-01.png'));
        await pumpEventQueue();
        expect(changed, [deckAbs]);

        // Unchanged values do nothing.
        fake.editCalls.clear();
        await c.updateSlide(1, title: '新标题', debounce: false);
        expect(fake.editCalls, isEmpty);
      },
    );

    test(
      'updateSlide saves bullets line-per-item and notes; add/delete slide',
      () async {
        final c = PptWorkController(service: fake, debounce: Duration.zero);
        addTearDown(c.dispose);
        await c.open(deckAbs);

        await c.updateSlide(1, bulletsText: '甲\n\n乙\n丙', notesText: '演讲备注');
        expect(fake.editCalls.last['bullets'], ['甲', '乙', '丙']);
        expect(fake.editCalls.last['notes'], '演讲备注');
        expect(c.outline!.slides.first.bullets, ['甲', '乙', '丙']);
        expect(c.outline!.slides.first.notes, '演讲备注');

        await c.addSlide(after: 1);
        expect(c.outline!.slideCount, 3);
        expect(c.selectedPage, 2);
        expect(c.renderPaths[2], endsWith('slide-02.png'));

        await c.deleteSlide(2);
        expect(c.outline!.slideCount, 2);
        // Deleting the selected page keeps the selection at the same index
        // (the next slide moved into it) and re-renders it.
        expect(c.selectedPage, 2);
        expect(c.renderPaths[2], endsWith('slide-02.png'));

        await c.deleteSlide(2);
        expect(c.outline!.slideCount, 1);
        expect(c.selectedPage, 1);
        expect(c.renderPaths.containsKey(2), isFalse);

        // Deleting the last remaining slide is refused.
        await c.deleteSlide(1);
        expect(c.outline!.slideCount, 1);
        expect(c.error, contains('至少保留 1 页'));
      },
    );

    test(
      'refresh rereads the outline and re-renders the selected page',
      () async {
        final c = PptWorkController(service: fake);
        addTearDown(c.dispose);
        await c.open(deckAbs);
        fake.outlines[deckAbs] = makeOutline(deckAbs, 4);
        fake.renderCalls.clear();

        await c.refresh();
        expect(c.outline!.slideCount, 4);
        expect(fake.renderCalls, [
          [1],
        ]);
        expect(c.renderPaths[1], endsWith('slide-01.png'));
      },
    );

    test(
      'bus activity drives liveActivity and refreshes on completion',
      () async {
        final c = PptWorkController(service: fake);
        addTearDown(c.dispose);
        await c.open(deckAbs);
        fake.renderCalls.clear();
        fake.outlines[deckAbs] = PptOutline(
          path: deckAbs,
          slides: [
            const PptSlide(index: 1, title: '模型改后的标题'),
            ...makeOutline(deckAbs, 2).slides.skip(1),
          ],
        );

        var notified = 0;
        c.addListener(() => notified++);
        PptWorkBus.instance.reportActivity(
          PptToolActivity(
            phase: PptActivityPhase.started,
            tool: 'ppt_edit',
            path: deckAbs,
            action: 'update_slide',
            slide: 1,
            input: const {'title': '模型改后的标题'},
          ),
        );
        await until(() => c.liveActivity != null);
        expect(c.liveActivity!.phase, PptActivityPhase.started);
        expect(c.liveActivity!.slide, 1);
        expect(c.liveActivity!.input['title'], '模型改后的标题');
        expect(notified, greaterThan(0));

        PptWorkBus.instance.reportActivity(
          PptToolActivity(
            phase: PptActivityPhase.completed,
            tool: 'ppt_edit',
            path: deckAbs,
            action: 'update_slide',
            slide: 1,
            input: const {'title': '模型改后的标题'},
            ok: true,
            page: 1,
          ),
        );
        // Live activity clears; the controller refreshes the outline/render.
        await until(() => c.liveActivity == null);
        await until(() => c.outline!.slides.first.title == '模型改后的标题');
        expect(c.error, isNull);
        expect(fake.renderCalls, isNotEmpty);
      },
    );

    test('activity for another path or another tool is ignored', () async {
      final c = PptWorkController(service: fake);
      addTearDown(c.dispose);
      await c.open(deckAbs);

      PptWorkBus.instance.reportActivity(
        PptToolActivity(
          phase: PptActivityPhase.started,
          tool: 'ppt_edit',
          path: p.join(tmp.path, 'other.pptx'),
          action: 'update_slide',
          slide: 1,
        ),
      );
      PptWorkBus.instance.reportActivity(
        const PptToolActivity(
          phase: PptActivityPhase.started,
          tool: 'ppt',
          path: null,
          action: 'render',
        ),
      );
      await pumpEventQueue();
      expect(c.liveActivity, isNull);
    });

    test('failed tool completion surfaces the error and keeps liveActivity '
        'cleared', () async {
      final c = PptWorkController(service: fake);
      addTearDown(c.dispose);
      await c.open(deckAbs);

      PptWorkBus.instance.reportActivity(
        const PptToolActivity(
          phase: PptActivityPhase.started,
          tool: 'ppt_edit',
          path: null,
          action: 'update_slide',
          slide: 2,
        ),
      );
      await until(() => c.liveActivity != null);

      PptWorkBus.instance.reportActivity(
        const PptToolActivity(
          phase: PptActivityPhase.completed,
          tool: 'ppt_edit',
          path: null,
          action: 'update_slide',
          slide: 2,
          ok: false,
          message: 'PowerPoint 不可用/未安装',
        ),
      );
      await until(() => c.liveActivity == null);
      expect(c.error, contains('PowerPoint 不可用/未安装'));
    });

    test(
      'external filesChanged refreshes the active deck (debounced)',
      () async {
        final c = PptWorkController(service: fake);
        addTearDown(c.dispose);
        await c.open(deckAbs);
        fake.outlines[deckAbs] = makeOutline(deckAbs, 3);
        fake.renderCalls.clear();
        fake.editCalls.clear();

        PptWorkBus.instance.reportFilesChanged(deckAbs);
        PptWorkBus.instance.reportFilesChanged(p.join(tmp.path, 'other.pptx'));
        await until(() => c.outline!.slideCount == 3);
        expect(fake.renderCalls, [
          [1],
        ]);
        expect(fake.editCalls, isEmpty);
      },
    );
  });

  group('controller with real PowerPoint (COM)', () {
    final hasPowerPoint =
        Platform.isWindows && PptService().powerPointAvailable;
    final skipReason = hasPowerPoint
        ? null
        : 'Requires Windows with Microsoft PowerPoint installed';

    test(
      'createNew → updateSlide → addSlide → deleteSlide → refresh',
      () async {
        await withPptComLock(() async {
          final service = PptService(tempRoot: tmp);
          final c = PptWorkController(
            service: service,
            debounce: Duration.zero,
          );
          addTearDown(c.dispose);
          final saved = p.join(tmp.path, 'com-deck.pptx');
          final changed = <String>[];
          final sub = PptWorkBus.instance.filesChanged.listen(changed.add);
          addTearDown(sub.cancel);

          await c.createNew(title: '初始标题', savePath: saved);
          expect(c.error, isNull);
          expect(c.isOpen, isTrue);
          expect(c.activePath, p.normalize(p.absolute(saved)));
          expect(File(saved).existsSync(), isTrue);
          expect(PptWorkBus.instance.activePath, c.activePath);
          expect(c.outline!.slideCount, 1);
          expect(c.outline!.slides.first.title, contains('初始标题'));
          final firstPng = c.renderPaths[1];
          expect(firstPng, isNotNull);
          expect(File(firstPng!).existsSync(), isTrue);
          expect(File(firstPng).lengthSync(), greaterThan(2048));

          // Edit the title: the pptx outline changes and the PNG is re-rendered.
          final beforeEdit = File(c.activePath!).lengthSync();
          final pngBefore = File(firstPng).readAsBytesSync();
          await c.updateSlide(
            1,
            title: '改后的标题',
            bulletsText: '第一条\n第二条',
            debounce: false,
          );
          expect(c.error, isNull);
          expect(c.outline!.slides.first.title, '改后的标题');
          expect(c.outline!.slides.first.bullets, contains('第一条'));
          expect(c.outline!.slides.first.bullets, contains('第二条'));
          expect(File(c.activePath!).lengthSync(), isNot(0));
          expect(beforeEdit, greaterThan(0));
          final editedPng = c.renderPaths[1]!;
          expect(File(editedPng).existsSync(), isTrue);
          expect(File(editedPng).lengthSync(), greaterThan(2048));
          // The re-rendered slide image differs from the one before the edit.
          expect(File(editedPng).readAsBytesSync(), isNot(equals(pngBefore)));

          // Add a slide → 2 pages, with the new page selected and rendered.
          await c.addSlide();
          expect(c.error, isNull);
          expect(c.outline!.slideCount, 2);
          expect(c.selectedPage, 2);
          // Give the new blank slide text so its render carries content.
          await c.updateSlide(
            2,
            title: '第二页标题',
            bulletsText: '要点甲\n要点乙',
            debounce: false,
          );
          expect(c.error, isNull);
          expect(c.outline!.slides[1].title, '第二页标题');
          expect(c.renderPaths[2], isNotNull);
          expect(File(c.renderPaths[2]!).existsSync(), isTrue);
          expect(File(c.renderPaths[2]!).lengthSync(), greaterThan(2048));

          // Delete it again → back to 1 slide.
          await c.deleteSlide(2);
          expect(c.error, isNull);
          expect(c.outline!.slideCount, 1);
          expect(c.selectedPage, 1);

          // Refresh re-renders the selected page.
          await c.refresh();
          expect(c.error, isNull);
          expect(File(c.renderPaths[1]!).existsSync(), isTrue);
          expect(File(c.renderPaths[1]!).lengthSync(), greaterThan(2048));

          await pumpEventQueue();
          expect(changed, isNotEmpty);
          expect(changed.toSet(), {c.activePath});
        });
      },
      skip: skipReason,
      timeout: const Timeout(Duration(minutes: 3)),
    );
  });
}
