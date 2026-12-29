import 'dart:convert';
import 'dart:io';

import 'package:baocode/chat/chat_models.dart' show ToolKind;
import 'package:baocode/kernel/claude_code/claude_sdk_tools.dart';
import 'package:baocode/workmode/workmode.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:one_t_engine/one_t_engine.dart';
import 'package:path/path.dart' as p;

import 'ppt_test_support.dart';

void main() {
  late Directory tmp;
  late String deckAbs;
  late FakePptService fake;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('wm-ppt-tools-');
    deckAbs = p.normalize(p.join(tmp.path, 'deck.pptx'));
    fake = FakePptService(
      tempRoot: tmp,
      outlines: {deckAbs: makeOutline(deckAbs, 2)},
    );
    File(deckAbs).writeAsBytesSync([]);
    PptWorkBus.instance.setActivePath(null);
  });
  tearDown(() {
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  group('runPptView (ppt tool core)', () {
    test('outline returns text only, resolves path against cwd', () async {
      final out = await runPptView(
        cwd: tmp.path,
        input: {'path': 'deck.pptx', 'action': 'outline'},
        service: fake,
      );
      expect(out.isError, isFalse);
      expect(out.images, isEmpty);
      expect(out.text, contains('共 2 页'));
      expect(out.text, contains('标题 1'));
      expect(out.text, contains('要点 2b'));
      expect(out.text, contains('16:9'));
      expect(fake.renderCalls, isEmpty);
    });

    test('render returns PNG images (base64 + path) and slide text', () async {
      final out = await runPptView(
        cwd: tmp.path,
        input: {'path': 'deck.pptx', 'action': 'render', 'slides': [2]},
        service: fake,
      );
      expect(out.isError, isFalse);
      expect(fake.renderCalls, [
        [2],
      ]);
      expect(out.images.length, 1);
      final img = out.images.single;
      expect(img.mimeType, 'image/png');
      expect(base64Decode(img.base64), kTestPngBytes);
      expect(p.basename(img.path), 'slide-02.png');
      expect(out.text, contains(img.path));
      expect(out.text, contains('已渲染 1 页 PNG'));
      expect(out.text, contains('标题 2'));
    });

    test('full renders up to 8 slides when slides omitted', () async {
      fake.outlines[deckAbs] = makeOutline(deckAbs, 11);
      final out = await runPptView(
        cwd: tmp.path,
        input: {'path': deckAbs, 'action': 'full'},
        service: fake,
      );
      expect(out.isError, isFalse);
      expect(out.images.length, kPptMaxRenderSlides);
      expect(fake.renderCalls.single, [1, 2, 3, 4, 5, 6, 7, 8]);
      expect(out.text, contains('共 11 页'));
      expect(out.text, contains('其余页可'));
    });

    test('rejects more than 8 slides and out-of-range pages', () async {
      fake.outlines[deckAbs] = makeOutline(deckAbs, 11);
      final tooMany = await runPptView(
        cwd: tmp.path,
        input: {
          'path': 'deck.pptx',
          'action': 'render',
          'slides': [1, 2, 3, 4, 5, 6, 7, 8, 9],
        },
        service: fake,
      );
      expect(tooMany.isError, isTrue);
      expect(tooMany.text, contains('单次最多渲染 8 页'));
      expect(tooMany.images, isEmpty);
      expect(fake.renderCalls, isEmpty);

      final oob = await runPptView(
        cwd: tmp.path,
        input: {'path': 'deck.pptx', 'action': 'render', 'slides': [99]},
        service: fake,
      );
      expect(oob.isError, isTrue);
      expect(oob.text, contains('超出范围'));
    });

    test('page renders a single slide (default slide 1)', () async {
      final out = await runPptView(
        cwd: tmp.path,
        input: {'path': 'deck.pptx', 'action': 'page'},
        service: fake,
      );
      expect(out.isError, isFalse);
      expect(fake.renderCalls.single, [1]);
      expect(out.images.length, 1);

      final multi = await runPptView(
        cwd: tmp.path,
        input: {'path': 'deck.pptx', 'action': 'page', 'slides': [1, 2]},
        service: fake,
      );
      expect(multi.isError, isTrue);
      expect(multi.text, contains('只渲染 1 页'));
    });

    test('errors: missing path, unknown action, bad width, no PowerPoint',
        () async {
      final noPath = await runPptView(
        cwd: tmp.path,
        input: {'action': 'outline'},
        service: fake,
      );
      expect(noPath.isError, isTrue);
      expect(noPath.text, contains('未打开 PPT'));

      final badAction = await runPptView(
        cwd: tmp.path,
        input: {'path': 'deck.pptx', 'action': 'zoom'},
        service: fake,
      );
      expect(badAction.isError, isTrue);
      expect(badAction.text, contains('不支持的 action'));

      final badWidth = await runPptView(
        cwd: tmp.path,
        input: {'path': 'deck.pptx', 'action': 'render', 'width': 10},
        service: fake,
      );
      expect(badWidth.isError, isTrue);
      expect(badWidth.text, contains('width'));

      final missing = await runPptView(
        cwd: tmp.path,
        input: {'path': 'nope.pptx', 'action': 'outline'},
        service: fake,
      );
      expect(missing.isError, isTrue);

      fake.failRenderWith = 'PowerPoint 不可用/未安装：无法渲染';
      final noPpt = await runPptView(
        cwd: tmp.path,
        input: {'path': 'deck.pptx', 'action': 'render'},
        service: fake,
      );
      expect(noPpt.isError, isTrue);
      expect(noPpt.text, contains('PowerPoint 不可用/未安装'));
      // Outline still included for text-mode fallback.
      expect(noPpt.text, contains('标题 1'));
      expect(noPpt.images, isEmpty);
    });
  });

  group('runPptEdit (ppt_edit tool core)', () {
    test('update_slide edits, re-renders affected slide, returns images',
        () async {
      final out = await runPptEdit(
        cwd: tmp.path,
        input: {
          'path': 'deck.pptx',
          'action': 'update_slide',
          'slide': 2,
          'title': '新标题',
          'bullets': ['新要点一', '新要点二'],
        },
        service: fake,
      );
      expect(out.isError, isFalse);
      expect(fake.editCalls.single['action'], 'update_slide');
      expect(fake.editCalls.single['slide'], 2);
      expect(fake.renderCalls.single, [2]);
      expect(out.images.length, 1);
      expect(p.basename(out.images.single.path), 'slide-02.png');
      expect(out.text, contains('PPT 编辑完成'));
      expect(out.text, contains('第 2 页'));
      expect(out.text, contains('新标题'));
      expect(out.text, contains('新要点二'));
      expect(out.text, contains('请仔细检查'));
    });

    test('create builds a new deck from outline and renders it', () async {
      final out = await runPptEdit(
        cwd: tmp.path,
        input: {
          'path': 'out/newdeck', // .pptx appended
          'action': 'create',
          'outline': [
            {'title': '封面', 'subtitle': '副标题'},
            {'title': '第二页', 'bullets': ['甲', '乙'], 'notes': '备注'},
          ],
        },
        service: fake,
      );
      expect(out.isError, isFalse);
      final created = p.normalize(p.join(tmp.path, 'out', 'newdeck.pptx'));
      expect(fake.createCalls, [created]);
      expect(fake.createSlideCount, 2);
      expect(out.images.length, 2);
      expect(out.text, contains('PPT 创建完成'));
      expect(out.text, contains('封面'));
      expect(out.text, contains('第二页'));
      expect(out.text, contains('备注'));
    });

    test('create accepts {slides, theme} object and validates outline', () async {
      final ok = await runPptEdit(
        cwd: tmp.path,
        input: {
          'path': 'styled.pptx',
          'action': 'create',
          'outline': {
            'theme': {'background': '#FFFFFF', 'font': 'Microsoft YaHei'},
            'slides': [
              {'title': '样式页', 'bullets': ['要点']},
            ],
          },
        },
        service: fake,
      );
      expect(ok.isError, isFalse);
      expect(ok.images.length, 1);

      final empty = await runPptEdit(
        cwd: tmp.path,
        input: {'path': 'x.pptx', 'action': 'create', 'outline': []},
        service: fake,
      );
      expect(empty.isError, isTrue);
      final missing = await runPptEdit(
        cwd: tmp.path,
        input: {'path': 'x.pptx', 'action': 'create'},
        service: fake,
      );
      expect(missing.isError, isTrue);
      expect(missing.text, contains('outline'));
    });

    test('add_slide, delete_slide, set_title, set_layout, replace_text', () async {
      final added = await runPptEdit(
        cwd: tmp.path,
        input: {
          'path': 'deck.pptx',
          'action': 'add_slide',
          'afterSlide': 1,
          'title': '插入页',
          'bullets': ['新要点'],
        },
        service: fake,
      );
      expect(added.isError, isFalse);
      expect(fake.editCalls.last['afterSlide'], 1);
      expect(added.images.single.path, endsWith('slide-02.png'));
      expect(added.text, contains('插入页'));

      final deleted = await runPptEdit(
        cwd: tmp.path,
        input: {'path': 'deck.pptx', 'action': 'delete_slide', 'slide': 2},
        service: fake,
      );
      expect(deleted.isError, isFalse);
      expect(deleted.images.length, 1);
      expect(deleted.text, contains('已删除第 2 页'));

      final titled = await runPptEdit(
        cwd: tmp.path,
        input: {
          'path': 'deck.pptx',
          'action': 'set_title',
          'slide': 1,
          'title': '改后标题',
        },
        service: fake,
      );
      expect(titled.isError, isFalse);
      expect(titled.text, contains('改后标题'));

      final layout = await runPptEdit(
        cwd: tmp.path,
        input: {
          'path': 'deck.pptx',
          'action': 'set_layout',
          'slide': 1,
          'layout': 'title_only',
        },
        service: fake,
      );
      expect(layout.isError, isFalse);
      expect(fake.editCalls.last['layout'], 'title_only');

      final replaced = await runPptEdit(
        cwd: tmp.path,
        input: {
          'path': 'deck.pptx',
          'action': 'replace_text',
          'find': '要点',
          'replace': '关键点',
        },
        service: fake,
      );
      expect(replaced.isError, isFalse);
      expect(fake.renderCalls.last, [1, 2]);
      expect(replaced.images.length, 2);
      expect(replaced.text, contains('关键点'));
    });

    test('replace_text with no match reports error and does not render',
        () async {
      final out = await runPptEdit(
        cwd: tmp.path,
        input: {
          'path': 'deck.pptx',
          'action': 'replace_text',
          'find': '不存在XYZ',
          'replace': 'y',
        },
        service: fake,
      );
      expect(out.isError, isTrue);
      expect(out.text, contains('未找到要替换的文本'));
      expect(out.images, isEmpty);
      expect(fake.renderCalls, isEmpty);
    });

    test('validation errors do not call PowerPoint', () async {
      final cases = <Map<String, Object?>>[
        {'action': 'update_slide', 'slide': 1},
        {'action': 'update_slide', 'title': 'x'},
        {'action': 'set_title', 'slide': 1},
        {'action': 'replace_text', 'find': ''},
        {'action': 'delete_slide'},
        {'action': 'set_layout', 'slide': 1},
        {'action': 'bogus', 'path': 'deck.pptx'},
        {'action': 'update_slide', 'path': 'missing.pptx', 'slide': 1, 'title': 'x'},
      ];
      for (final input in cases) {
        final out = await runPptEdit(
          cwd: tmp.path,
          input: {'path': 'deck.pptx', ...input},
          service: fake,
        );
        expect(out.isError, isTrue, reason: '$input');
      }
      expect(fake.editCalls, isEmpty);

      fake.failEdit = true;
      final noPpt = await runPptEdit(
        cwd: tmp.path,
        input: {'path': 'deck.pptx', 'action': 'delete_slide', 'slide': 2},
        service: fake,
      );
      expect(noPpt.isError, isTrue);
      expect(noPpt.text, contains('PowerPoint 不可用/未安装'));
    });
  });

  group('oneTEngineWorkTools', () {
    test('returns ppt (readOnly) and ppt_edit (write) BaseTools', () {
      final tools = oneTEngineWorkTools(cwd: tmp.path, service: fake);
      expect(tools.length, 2);
      expect(tools.map((t) => t.spec.name), ['ppt', 'ppt_edit']);
      expect(tools[0].spec.risk, Risk.readOnly);
      expect(tools[1].spec.risk, Risk.write);
      expect(tools[0].spec.description, contains('单次最多渲染 8 页'));
      expect(tools[1].spec.description, contains('修改前必须先调用 ppt'));
    });

    test('execute returns ToolResult with images attached', () async {
      final tools = oneTEngineWorkTools(cwd: tmp.path, service: fake);
      final ctx = ToolContext(cwd: tmp.path, cancel: CancelToken());

      final view = await tools[0].execute(
        {'path': 'deck.pptx', 'action': 'render', 'slides': [1, 2]},
        ctx,
      );
      expect(view.isError, isFalse);
      expect(view.images.length, 2);
      expect(view.images.first.mediaType, 'image/png');
      expect(base64Decode(view.images.first.base64), kTestPngBytes);
      expect(view.content, contains('标题 1'));

      final edit = await tools[1].execute(
        {
          'path': 'deck.pptx',
          'action': 'update_slide',
          'slide': 1,
          'title': '工具改标题',
        },
        ctx,
      );
      expect(edit.isError, isFalse);
      expect(edit.images.length, 1);
      expect(edit.content, contains('工具改标题'));

      // Schema validation rejects unknown enum / extra fields.
      final invalid = await tools[0].execute(
        {'path': 'deck.pptx', 'action': 'nope'},
        ctx,
      );
      expect(invalid.isError, isTrue);
      expect(invalid.content, contains('参数校验失败'));
      final extra = await tools[0].execute(
        {'path': 'deck.pptx', 'action': 'outline', 'bogus': 1},
        ctx,
      );
      expect(extra.isError, isTrue);
    });
  });

  group('claudeSdkWorkTools', () {
    test('returns SDK tools with expected metadata', () {
      final tools = claudeSdkWorkTools(cwd: tmp.path, service: fake);
      expect(tools.map((t) => t.name), ['ppt', 'ppt_edit']);
      expect(tools.every((t) => t.alwaysLoad), isTrue);
      expect(tools[0].kind, ToolKind.read);
      expect(tools[1].kind, ToolKind.edit);
      // `path` is optional now: omitted means the sidebar's active PPT.
      expect(tools[0].inputSchema['required'], isNot(contains('path')));
      expect(tools[0].inputSchema['required'], contains('action'));
      expect(tools[1].inputSchema['required'], isNot(contains('path')));
      expect(tools[0].inputSchema['properties'], contains('path'));
      expect(tools[1].inputSchema['properties'], contains('outline'));
    });

    test('run returns MCP text + image content blocks', () async {
      final tools = claudeSdkWorkTools(cwd: tmp.path, service: fake);
      final answer = await tools[0].run(
        {'path': 'deck.pptx', 'action': 'full', 'slides': [1]},
        ClaudeSdkCall(cwd: tmp.path),
      );
      expect(answer, isA<List<Object?>>());
      final blocks = answer as List<Object?>;
      expect(blocks.length, 2);
      final text = blocks[0] as Map<String, Object?>;
      expect(text['type'], 'text');
      expect('${text['text']}', contains('标题 1'));
      final image = blocks[1] as Map<String, Object?>;
      expect(image['type'], 'image');
      expect(image['mimeType'], 'image/png');
      expect(base64Decode('${image['data']}'), kTestPngBytes);

      final editAnswer = await tools[1].run(
        {
          'path': 'deck.pptx',
          'action': 'update_slide',
          'slide': 2,
          'title': 'SDK 改标题',
        },
        ClaudeSdkCall(cwd: tmp.path),
      ) as List<Object?>;
      expect(editAnswer.length, 2);
      expect('${(editAnswer[0] as Map)['text']}', contains('SDK 改标题'));
      expect((editAnswer[1] as Map)['type'], 'image');
    });

    test('errors throw PptException (reported as isError by the server)',
        () async {
      final tools = claudeSdkWorkTools(cwd: tmp.path, service: fake);
      await expectLater(
        tools[0].run(
          {'path': 'missing.pptx', 'action': 'outline'},
          ClaudeSdkCall(cwd: tmp.path),
        ),
        throwsA(isA<PptException>()),
      );
    });

    test('register + tools/call through ClaudeSdkTools.handle', () async {
      final tools = claudeSdkWorkTools(cwd: tmp.path, service: fake);
      for (final t in tools) {
        ClaudeSdkTools.register(t);
      }
      addTearDown(() {
        for (final t in tools) {
          ClaudeSdkTools.unregister(t.name);
        }
      });
      final response = await ClaudeSdkTools.handle(
        {
          'jsonrpc': '2.0',
          'id': 7,
          'method': 'tools/call',
          'params': {
            'name': 'ppt',
            'arguments': {'path': 'deck.pptx', 'action': 'render', 'slides': [2]},
          },
        },
        const ClaudeSdkCall(cwd: ''),
      );
      final result = response['result'] as Map<String, Object?>;
      expect(result['isError'], isNot(true));
      final content = (result['content'] as List).cast<Map>();
      expect(content.first['type'], 'text');
      expect('${content.first['text']}', contains('标题 2'));
      final image = content.firstWhere((b) => b['type'] == 'image');
      expect(image['mimeType'], 'image/png');
      expect(base64Decode('${image['data']}'), kTestPngBytes);
    });
  });

  group('resolvePptPath', () {
    test('joins relative paths and normalises', () {
      expect(
        resolvePptPath(r'C:\work', 'sub\\deck.pptx'),
        p.normalize(p.join(r'C:\work', 'sub\\deck.pptx')),
      );
      expect(resolvePptPath(r'C:\work', r'D:\abs\a.pptx'), p.normalize(r'D:\abs\a.pptx'));
      expect(resolvePptPath(r'C:\work', '  '), '');
    });
  });
}
