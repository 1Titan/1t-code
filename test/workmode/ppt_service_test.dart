import 'dart:convert';
import 'dart:io';

import 'package:baocode/workmode/workmode.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'ppt_test_support.dart' show PptComLock, acquirePptComLock;

final String? kNoPowerPointSkip =
    Platform.isWindows && PptService.detectPowerPoint()
    ? null
    : 'Requires Windows + Microsoft PowerPoint';

void main() {
  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('wm-ppt-service-');
  });
  tearDown(() {
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  group('PptService (no COM)', () {
    test('scriptPath finds bundled scripts and honours scriptsDir', () {
      final service = PptService(scriptsDir: p.join(Directory.current.path, 'assets', 'workmode'));
      for (final name in ['ppt_render.ps1', 'ppt_build.ps1', 'ppt_edit.ps1']) {
        final path = service.scriptPath(name);
        expect(File(path).existsSync(), isTrue, reason: path);
        expect(p.basename(path), name);
      }
      // Scripts are UTF-8 with BOM so Windows PowerShell 5.1 parses Chinese.
      final bytes = File(service.scriptPath('ppt_edit.ps1')).readAsBytesSync();
      expect(bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
    });

    test('scriptPath reports missing scripts', () {
      final service = PptService(scriptsDir: p.join(tmp.path, 'nowhere'));
      expect(
        () => service.scriptPath('does_not_exist.ps1'),
        throwsA(
          isA<PptException>().having(
            (e) => e.message,
            'message',
            contains('找不到 PPT 脚本'),
          ),
        ),
      );
    });

    test('edit/create/render reject missing files and unavailable PowerPoint',
        () async {
      final service = PptService(tempRoot: tmp, powerPointAvailable: false);
      expect(
        () => service.outline(p.join(tmp.path, 'missing.pptx')),
        throwsA(isA<PptException>()),
      );
      final txt = File(p.join(tmp.path, 'note.txt'))..writeAsStringSync('x');
      expect(
        () => service.outline(txt.path),
        throwsA(
          isA<PptException>().having((e) => e.message, 'message', contains('.pptx')),
        ),
      );
      final fake = File(p.join(tmp.path, 'fake.pptx'))..writeAsBytesSync([1, 2, 3]);
      final action = File(p.join(tmp.path, 'action.json'))
        ..writeAsStringSync(jsonEncode({'action': 'delete_slide', 'slide': 1}));
      await expectLater(
        service.edit(fake.path, action.path),
        throwsA(
          isA<PptException>().having(
            (e) => e.message,
            'message',
            contains('PowerPoint 不可用/未安装'),
          ),
        ),
      );
      await expectLater(
        service.render(fake.path),
        throwsA(
          isA<PptException>().having(
            (e) => e.message,
            'message',
            contains('PowerPoint 不可用/未安装'),
          ),
        ),
      );
      final outline = File(p.join(tmp.path, 'o.json'))..writeAsStringSync('[]');
      await expectLater(
        service.create(outline.path, p.join(tmp.path, 'out.pptx')),
        throwsA(
          isA<PptException>().having(
            (e) => e.message,
            'message',
            contains('PowerPoint 不可用/未安装'),
          ),
        ),
      );
      await expectLater(
        service.render(p.join(tmp.path, 'nope.pptx')),
        throwsA(isA<PptException>()),
      );
    });
  });

  group('PptService (PowerPoint COM)', () {
    late PptService service;
    late String deckPath;
    PptComLock? comLock;
    tearDown(() async {
      await comLock?.release();
      comLock = null;
    });

    setUp(() async {
      comLock = await acquirePptComLock();
      service = PptService(tempRoot: tmp);
      deckPath = p.join(tmp.path, 'deck.pptx');
      final outlineJson = File(p.join(tmp.path, 'outline.json'))
        ..writeAsStringSync(
          jsonEncode({
            'theme': {
              'background': '#F7F9FC',
              'titleColor': '#1E293B',
              'textColor': '#334155',
              'font': 'Microsoft YaHei',
            },
            'slides': [
              {'title': '工作模式 PPT 测试', 'subtitle': 'Work Mode Deck'},
              {
                'title': '核心要点',
                'bullets': ['模型先看图，再改稿', '每页导出 PNG 供模型查看', 'PowerPoint COM 渲染'],
                'notes': '先看后改，改后必看',
              },
            ],
          }),
          encoding: utf8,
        );
      await service.create(outlineJson.path, deckPath);
    });

    test('create → render produces real PNG files (1280x720, >5KB)', () async {
      expect(File(deckPath).existsSync(), isTrue);
      expect(File(deckPath).lengthSync(), greaterThan(10000));

      final images = await service.render(deckPath, width: 1280);
      expect(images.map((i) => i.slide), [1, 2]);
      for (final img in images) {
        expect(img.width, 1280);
        expect(img.height, 720);
        expect(File(img.path).existsSync(), isTrue);
        expect(img.path, contains('1t-code-ppt'));
        expect(p.basename(img.path), matches(RegExp(r'^slide-0\d\.png$')));
        expect(img.bytes.length, greaterThan(5 * 1024));
        // PNG signature.
        expect(img.bytes.sublist(0, 8),
            [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
        final dims = pngDimensions(img.bytes);
        expect(dims?.width, 1280);
        expect(dims?.height, 720);
      }
      // Different slides render differently.
      expect(images[0].bytes, isNot(equals(images[1].bytes)));

      // Slide subset + custom 16:9 width.
      final only2 = await service.render(deckPath, slides: [2], width: 960);
      expect(only2.length, 1);
      expect(only2.single.slide, 2);
      expect(only2.single.width, 960);
      expect(only2.single.height, 540);
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('edit update_slide changes text and re-render differs', () async {
      final before = await service.outline(deckPath);
      expect(before.slides[1].title, '核心要点');
      final beforePng = await service.render(deckPath, slides: [2]);

      final actionFile = await service.writeTempJson({
        'action': 'update_slide',
        'slide': 2,
        'title': '新标题：看图改稿',
        'bullets': ['改后要点甲', '改后要点乙'],
        'notes': '改后备注',
      }, prefix: 'edit');
      final summary = await service.edit(deckPath, actionFile);
      expect(summary, contains('slide 2'));

      final after = await service.outline(deckPath);
      expect(after.slides[1].title, '新标题：看图改稿');
      expect(after.slides[1].bullets, ['改后要点甲', '改后要点乙']);
      expect(after.slides[1].notes, '改后备注');
      // Other slide untouched.
      expect(after.slides[0].title, '工作模式 PPT 测试');

      final afterPng = await service.render(deckPath, slides: [2]);
      expect(afterPng.single.bytes.length, greaterThan(5 * 1024));
      expect(afterPng.single.bytes, isNot(equals(beforePng.single.bytes)));
      expect(File(afterPng.single.path).existsSync(), isTrue);
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('edit replace_text / add_slide / delete_slide / set_layout', () async {
      // replace_text
      final replaceJson = await service.writeTempJson({
        'action': 'replace_text',
        'find': '改后要点',
        'replace': '替换后要点',
      });
      // First add a slide whose bullets contain the needle.
      final addJson = await service.writeTempJson({
        'action': 'add_slide',
        'afterSlide': 1,
        'title': '幻灯片三',
        'bullets': ['改后要点丙'],
        'notes': '新页备注',
      });
      final editResult = await service.editAction(deckPath, addJson);
      expect(editResult.summary, contains('added slide'));
      expect(editResult.affectedSlides, [2]);
      expect(editResult.slideCount, 3);
      var outline = await service.outline(deckPath);
      expect(outline.slideCount, 3);
      expect(outline.slides[1].title, '幻灯片三');
      expect(outline.slides[1].notes, '新页备注');
      expect(outline.slides[2].title, '核心要点');

      final replaceResult = await service.editAction(deckPath, replaceJson);
      expect(replaceResult.affectedSlides, [2]);
      outline = await service.outline(deckPath);
      expect(outline.slides[1].bullets, contains('替换后要点丙'));

      // set_title
      final setTitle = await service.writeTempJson({
        'action': 'set_title',
        'slide': 1,
        'title': '封面（已改）',
      });
      await service.edit(deckPath, setTitle);
      outline = await service.outline(deckPath);
      expect(outline.slides[0].title, '封面（已改）');

      // set_layout (default Office theme: Chinese or English layout name)
      final setLayout = await service.writeTempJson({
        'action': 'set_layout',
        'slide': 2,
        'layout': 'title_only',
      });
      final layoutResult = await service.editAction(deckPath, setLayout);
      expect(layoutResult.affectedSlides, [2]);

      // delete_slide
      final del = await service.writeTempJson({'action': 'delete_slide', 'slide': 2});
      final delResult = await service.editAction(deckPath, del);
      expect(delResult.slideCount, 2);
      expect(delResult.affectedSlides, [2]);
      outline = await service.outline(deckPath);
      expect(outline.slideCount, 2);
      expect(outline.slides[1].title, '核心要点');
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('edit errors: bad slide index, bad action, no match replace', () async {
      final badSlide = await service.writeTempJson({
        'action': 'update_slide',
        'slide': 99,
        'title': 'x',
      });
      await expectLater(
        service.edit(deckPath, badSlide),
        throwsA(
          isA<PptException>().having((e) => e.message, 'message', contains('out of range')),
        ),
      );
      final badAction = await service.writeTempJson({'action': 'explode'});
      await expectLater(
        service.edit(deckPath, badAction),
        throwsA(isA<PptException>()),
      );
      final noMatch = await service.writeTempJson({
        'action': 'replace_text',
        'find': '不存在的文本XYZ',
        'replace': 'y',
      });
      final r = await service.editAction(deckPath, noMatch);
      expect(r.affectedSlides, isEmpty);
      // Deck is unchanged and still readable.
      final outline = await service.outline(deckPath);
      expect(outline.slideCount, 2);
    }, timeout: const Timeout(Duration(minutes: 3)));
  }, skip: kNoPowerPointSkip);
}
