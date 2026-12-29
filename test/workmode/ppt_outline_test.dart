import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:baocode/workmode/workmode.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'ppt_test_support.dart' show withPptComLock;

/// Skip reason for tests that need real Microsoft PowerPoint.
final String? kNoPowerPointSkip =
    Platform.isWindows && PptService.detectPowerPoint()
    ? null
    : 'Requires Windows + Microsoft PowerPoint';

const _a = 'http://schemas.openxmlformats.org/drawingml/2006/main';
const _p = 'http://schemas.openxmlformats.org/presentationml/2006/main';
const _r = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';

String _sp(String name, String inner, {String ph = ''}) => '''
<p:sp><p:nvSpPr><p:cNvPr id="1" name="$name"/><p:cNvSpPr/>
<p:nvPr>$ph</p:nvPr></p:nvSpPr><p:spPr/><p:txBody><a:bodyPr/><a:lstStyle/>
$inner
</p:txBody></p:sp>''';

String _para(String text) => '<a:p><a:r><a:rPr lang="zh-CN"/><a:t>$text</a:t></a:r></a:p>';

String _slideXml(List<String> shapes) => '''
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<p:sld xmlns:a="$_a" xmlns:p="$_p" xmlns:r="$_r"><p:cSld><p:spTree>
${shapes.join('\n')}
</p:spTree></p:cSld></p:sld>''';

/// Builds a minimal but structurally realistic pptx (no PowerPoint needed).
Uint8List buildSyntheticPptx({bool swapSlideFiles = true}) {
  final archive = Archive();
  void add(String name, String content) {
    archive.addFile(ArchiveFile.bytes(name, utf8.encode(content)));
  }

  // Slide 2 file comes first in the zip, but presentation.xml lists slide2
  // before slide1 via relationships — order must follow p:sldIdLst.
  add('ppt/presentation.xml', '''
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<p:presentation xmlns:a="$_a" xmlns:p="$_p" xmlns:r="$_r">
<p:sldIdLst><p:sldId id="256" r:id="rId2"/><p:sldId id="257" r:id="rId1"/></p:sldIdLst>
<p:sldSz cx="12192000" cy="6858000"/>
</p:presentation>''');
  add('ppt/_rels/presentation.xml.rels', '''
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide" Target="slides/slide1.xml"/>
<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide" Target="slides/slide2.xml"/>
</Relationships>''');
  add('ppt/slides/slide2.xml', _slideXml([
    _sp('Title 1', _para('第二页标题'), ph: '<p:ph type="title"/>'),
    _sp('TextBox 1', '${_para('要点甲')}${_para('要点乙')}'),
  ]));
  add('ppt/slides/_rels/slide2.xml.rels', '''
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
<Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/notesSlide" Target="../notesSlides/notesSlide2.xml"/>
</Relationships>''');
  add('ppt/notesSlides/notesSlide2.xml', '''
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<p:notes xmlns:a="$_a" xmlns:p="$_p" xmlns:r="$_r"><p:cSld><p:spTree>
${_sp('Notes Placeholder', _para('这是演讲者备注'), ph: '<p:ph type="body" idx="1"/>')}
${_sp('Slide Image', '', ph: '<p:ph type="sldImg"/>')}
</p:spTree></p:cSld></p:notes>''');
  add('ppt/slides/slide1.xml', _slideXml([
    _sp('Title 1', _para('封面标题'), ph: '<p:ph type="ctrTitle"/>'),
    _sp('Subtitle 2', _para('封面副标题'), ph: '<p:ph type="subTitle" idx="1"/>'),
    _sp(
      'TextBox 2',
      '<a:p><a:r><a:t>多 run </a:t></a:r><a:r><a:t>拼接文本</a:t></a:r></a:p>'
          '<a:p><a:r><a:t>第二段</a:t></a:r></a:p>',
    ),
  ]));
  add('[Content_Types].xml', '''
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"/>''');
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('wm-ppt-outline-');
  });
  tearDown(() {
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  group('parsePptxOutline (pure Dart zip + XML)', () {
    test('reads title, subtitle, bullets, notes, runs and slide order', () {
      final file = File(p.join(tmp.path, 'synthetic.pptx'));
      file.writeAsBytesSync(buildSyntheticPptx());

      final outline = parsePptxOutline(file.path);

      expect(outline.slideCount, 2);
      expect(outline.slideWidthEmu, 12192000);
      expect(outline.slideHeightEmu, 6858000);
      expect(outline.aspectRatio, '16:9');

      // Order follows p:sldIdLst (slide2 first), not zip/file names.
      final first = outline.slides[0];
      expect(first.index, 1);
      expect(first.title, '第二页标题');
      expect(first.bullets, ['要点甲', '要点乙']);
      expect(first.notes, '这是演讲者备注');

      final second = outline.slides[1];
      expect(second.index, 2);
      expect(second.title, '封面标题');
      expect(second.subtitle, '封面副标题');
      expect(second.bullets, ['多 run 拼接文本', '第二段']);
      expect(second.notes, isEmpty);

      final text = outline.format();
      expect(text, contains('共 2 页'));
      expect(text, contains('第二页标题'));
      expect(text, contains('要点甲'));
      expect(text, contains('这是演讲者备注'));
      expect(text, contains('封面副标题'));
      expect(text, contains('多 run 拼接文本'));
    });

    test('falls back to slideN.xml order when presentation rels are missing',
        () {
      final archive = Archive();
      void add(String name, String content) =>
          archive.addFile(ArchiveFile.bytes(name, utf8.encode(content)));
      add('ppt/slides/slide2.xml', _slideXml([_sp('Title 1', _para('B'))]));
      add('ppt/slides/slide1.xml', _slideXml([_sp('Title 1', _para('A'))]));
      final file = File(p.join(tmp.path, 'no-pres.pptx'));
      file.writeAsBytesSync(ZipEncoder().encode(archive));

      final outline = parsePptxOutline(file.path);
      expect(outline.slides.map((s) => s.title), ['A', 'B']);
      expect(outline.slideWidthEmu, isNull);
    });

    test('rejects missing and non-pptx files with clear errors', () {
      expect(
        () => parsePptxOutline(p.join(tmp.path, 'nope.pptx')),
        throwsA(
          isA<PptException>().having((e) => e.message, 'message', contains('不存在')),
        ),
      );
      final bad = File(p.join(tmp.path, 'bad.pptx'))
        ..writeAsStringSync('not a zip');
      expect(
        () => parsePptxOutline(bad.path),
        throwsA(
          isA<PptException>().having(
            (e) => e.message,
            'message',
            contains('不是有效的 .pptx'),
          ),
        ),
      );
    });

    test('PptService.outline works without PowerPoint', () async {
      final file = File(p.join(tmp.path, 'deck.pptx'));
      file.writeAsBytesSync(buildSyntheticPptx());
      final service = PptService(
        powerPointAvailable: false,
        tempRoot: tmp,
      );
      final outline = await service.outline(file.path);
      expect(outline.slideCount, 2);
      expect(outline.slides.first.title, '第二页标题');

      await expectLater(
        service.render(file.path),
        throwsA(
          isA<PptException>().having(
            (e) => e.message,
            'message',
            contains('PowerPoint 不可用/未安装'),
          ),
        ),
      );
    });
  });

  test(
    'outline parses a real PowerPoint-generated deck (COM create → zip read)',
    () async {
      final service = PptService(tempRoot: tmp);
      final outlineJson = File(p.join(tmp.path, 'outline.json'))
        ..writeAsStringSync(
          jsonEncode({
            'theme': {'background': '#F7F9FC', 'font': 'Microsoft YaHei'},
            'slides': [
              {'title': '工作模式 PPT 样例', 'subtitle': 'Work Mode Sample'},
              {
                'title': '核心要点',
                'bullets': ['模型先看图，再改稿', '每页导出 PNG 供模型查看'],
                'notes': '这是备注：先看后改',
              },
            ],
          }),
          encoding: utf8,
        );
      final outPptx = p.join(tmp.path, 'real.pptx');
      final summary = await withPptComLock(
        () => service.create(outlineJson.path, outPptx),
      );
      expect(summary, contains('2 页'));
      expect(File(outPptx).existsSync(), isTrue);

      final outline = await service.outline(outPptx);
      expect(outline.slideCount, 2);
      expect(outline.slides[0].title, '工作模式 PPT 样例');
      expect(outline.slides[0].subtitle, 'Work Mode Sample');
      expect(outline.slides[1].title, '核心要点');
      expect(outline.slides[1].bullets, containsAll(['模型先看图，再改稿', '每页导出 PNG 供模型查看']));
      expect(outline.slides[1].notes, '这是备注：先看后改');
      expect(outline.aspectRatio, '16:9');
    },
    skip: kNoPowerPointSkip,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
