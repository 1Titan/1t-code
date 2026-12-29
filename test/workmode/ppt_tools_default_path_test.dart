// The `ppt` / `ppt_edit` tools default to the presentation currently open in
// the sidebar (PptWorkBus.activePath) when `path` is omitted, report their
// live activity on the bus (started → completed) and announce saved changes.

import 'dart:io';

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
  late List<PptToolActivity> activity;
  late List<String> filesChanged;
  late List<void Function()> cleanups;

  void listenToBus() {
    final a = PptWorkBus.instance.activity.listen(activity.add);
    final f = PptWorkBus.instance.filesChanged.listen(filesChanged.add);
    cleanups.add(() => a.cancel());
    cleanups.add(() => f.cancel());
  }

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('wm-ppt-default-');
    deckAbs = p.normalize(p.join(tmp.path, 'deck.pptx'));
    fake = FakePptService(
      tempRoot: tmp,
      outlines: {deckAbs: makeOutline(deckAbs, 2)},
    );
    File(deckAbs).writeAsBytesSync([0]);
    PptWorkBus.instance.setActivePath(null);
    activity = [];
    filesChanged = [];
    cleanups = [];
    listenToBus();
  });

  tearDown(() async {
    for (final c in cleanups) {
      c();
    }
    PptWorkBus.instance.setActivePath(null);
    await Future<void>.delayed(Duration.zero);
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  test('schema marks path optional and says how it defaults', () {
    expect(kPptToolSchema['required'], ['action']);
    expect(kPptEditToolSchema['required'], ['action']);
    expect(
      '${(kPptToolSchema['properties'] as Map)['path']['description']}',
      contains('省略'),
    );
    expect(kPptToolSchema['required'], isNot(contains('path')));
    expect(kPptEditToolSchema['required'], isNot(contains('path')));
  });

  test('ppt without path uses PptWorkBus.activePath', () async {
    PptWorkBus.instance.setActivePath(deckAbs);
    final out = await runPptView(
      cwd: tmp.path,
      input: {'action': 'outline'},
      service: fake,
    );
    expect(out.isError, isFalse);
    expect(out.text, contains('共 2 页'));
    expect(out.text, contains('标题 1'));
    expect(out.text, contains(deckAbs));
  });

  test('ppt_edit without path edits the active deck and broadcasts '
      'started → completed + filesChanged', () async {
    PptWorkBus.instance.setActivePath(deckAbs);
    final out = await runPptEdit(
      cwd: tmp.path,
      input: {'action': 'update_slide', 'slide': 2, 'title': '默认目标新标题'},
      service: fake,
    );
    await pumpEventQueue();
    expect(out.isError, isFalse);
    expect(fake.editCalls.single['action'], 'update_slide');
    expect(out.images.length, 1);
    expect(out.text, contains('默认目标新标题'));

    // Activity: started then completed, both naming the active deck.
    expect(activity.map((a) => a.phase), [
      PptActivityPhase.started,
      PptActivityPhase.completed,
    ]);
    final started = activity.first;
    expect(started.tool, 'ppt_edit');
    expect(started.action, 'update_slide');
    expect(started.slide, 2);
    expect(started.path, deckAbs);
    expect(started.input['title'], '默认目标新标题');
    final completed = activity.last;
    expect(completed.ok, isTrue);
    expect(completed.tool, 'ppt_edit');
    expect(completed.page, 2);
    expect(completed.path, deckAbs);

    // The change is announced for the sidebar to refresh.
    expect(filesChanged, [deckAbs]);
  });

  test('explicit path wins over the active deck', () async {
    final other = p.normalize(p.join(tmp.path, 'other.pptx'));
    fake.outlines[other] = makeOutline(other, 1);
    File(other).writeAsBytesSync([0]);
    PptWorkBus.instance.setActivePath(deckAbs);

    final out = await runPptView(
      cwd: tmp.path,
      input: {'path': other, 'action': 'outline'},
      service: fake,
    );
    await pumpEventQueue();
    expect(out.isError, isFalse);
    expect(out.text, contains('共 1 页'));
    expect(activity, isEmpty);
  });

  test('without an active deck both tools fail with a clear message and do '
      'not report activity', () async {
    final view = await runPptView(
      cwd: tmp.path,
      input: {'action': 'outline'},
      service: fake,
    );
    final edit = await runPptEdit(
      cwd: tmp.path,
      input: {'action': 'update_slide', 'slide': 1, 'title': 'x'},
      service: fake,
    );
    await pumpEventQueue();
    expect(view.isError, isTrue);
    expect(view.text, kPptNoActivePathMessage);
    expect(view.text, contains('未打开 PPT'));
    expect(edit.isError, isTrue);
    expect(edit.text, kPptNoActivePathMessage);
    expect(fake.editCalls, isEmpty);
    expect(activity, isEmpty);
    expect(filesChanged, isEmpty);

    // An empty/whitespace active path is treated as no deck.
    PptWorkBus.instance.setActivePath('   ');
    expect(PptWorkBus.instance.activePath, isNull);
    final again = await runPptView(
      cwd: tmp.path,
      input: {'action': 'outline'},
      service: fake,
    );
    expect(again.isError, isTrue);
    expect(again.text, contains('未打开 PPT'));
  });

  test('a failed edit reports started then completed(ok: false) with the '
      'error message', () async {
    PptWorkBus.instance.setActivePath(deckAbs);
    final out = await runPptEdit(
      cwd: tmp.path,
      input: {'action': 'delete_slide', 'slide': 2},
      service: fake,
    );
    await pumpEventQueue();
    expect(out.isError, isFalse);

    // A bogus action fails validation after the started event.
    activity.clear();
    filesChanged.clear();
    final bad = await runPptEdit(
      cwd: tmp.path,
      input: {'action': 'bogus'},
      service: fake,
    );
    await pumpEventQueue();
    expect(bad.isError, isTrue);
    expect(bad.text, contains('不支持的 action'));
    expect(activity.map((a) => a.phase), [
      PptActivityPhase.started,
      PptActivityPhase.completed,
    ]);
    expect(activity.last.ok, isFalse);
    expect(activity.last.message, contains('不支持的 action'));
    expect(filesChanged, isEmpty);
  });

  test(
    'oneTEngineWorkTools executes without path against the active deck',
    () async {
      PptWorkBus.instance.setActivePath(deckAbs);
      final tools = oneTEngineWorkTools(cwd: tmp.path, service: fake);
      final ctx = ToolContext(cwd: tmp.path, cancel: CancelToken());
      final view = await tools[0].execute({
        'action': 'render',
        'slides': [1],
      }, ctx);
      expect(view.isError, isFalse);
      expect(view.images, hasLength(1));

      final edit = await tools[1].execute({
        'action': 'set_title',
        'slide': 1,
        'title': '引擎默认路径',
      }, ctx);
      await pumpEventQueue();
      expect(edit.isError, isFalse);
      expect(edit.content, contains('引擎默认路径'));
      expect(filesChanged, [deckAbs]);
    },
  );

  test(
    'claudeSdkWorkTools runs without path against the active deck',
    () async {
      PptWorkBus.instance.setActivePath(deckAbs);
      final tools = claudeSdkWorkTools(cwd: tmp.path, service: fake);
      final blocks = await tools[0].run({
        'action': 'outline',
      }, ClaudeSdkCall(cwd: tmp.path)) as List<Object?>;
      expect('${(blocks.first as Map)['text']}', contains('标题 2'));
    },
  );
}
