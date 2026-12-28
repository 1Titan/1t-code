// End-to-end proof that Work Mode lets the model "see" a PPT:
// real PowerPoint COM renders slides to PNG via the `ppt` / `ppt_edit`
// tools, and those PNG bytes end up as image content blocks in the next
// model request (one_t_engine messages + Claude SDK MCP content blocks).
//
// Requires Windows + Microsoft PowerPoint; skipped elsewhere.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:baocode/kernel/claude_code/claude_sdk_tools.dart';
import 'package:baocode/workmode/workmode.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:one_t_engine/one_t_engine.dart';
import 'package:path/path.dart' as p;

final String? kNoPowerPointSkip =
    Platform.isWindows && PptService.detectPowerPoint()
        ? null
        : 'Requires Windows + Microsoft PowerPoint';

const _pngSignature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

int _u32(Uint8List b, int o) =>
    (b[o] << 24) | (b[o + 1] << 16) | (b[o + 2] << 8) | b[o + 3];

/// PNG width/height from the IHDR chunk.
({int width, int height}) pngDims(Uint8List bytes) {
  expect(bytes.sublist(0, 8), _pngSignature, reason: 'PNG signature');
  expect(bytes.sublist(12, 16), 'IHDR'.codeUnits);
  return (width: _u32(bytes, 16), height: _u32(bytes, 20));
}

String pngHeadHex(Uint8List bytes) => bytes
    .sublist(0, 16)
    .map((b) => b.toRadixString(16).padLeft(2, '0'))
    .join(' ');

/// PIDs of running POWERPNT.EXE processes (empty if none / not Windows).
Future<Set<int>> powerPointPids() async {
  if (!Platform.isWindows) return {};
  final r = await Process.run(
    'tasklist',
    ['/FI', 'IMAGENAME eq POWERPNT.EXE', '/FO', 'CSV', '/NH'],
  );
  final out = '${r.stdout}';
  return {
    for (final m in RegExp(r'"POWERPNT\.EXE","(\d+)"').allMatches(out))
      int.parse(m.group(1)!),
  };
}

/// Collects the image blocks the model would receive in [request].
List<ImageBlock> imagesAfterToolResult(ModelRequest request) {
  final msgs = request.messages;
  final lastTool = msgs.lastIndexWhere((m) => m.role == Role.tool);
  expect(lastTool, greaterThanOrEqualTo(0), reason: 'tool result present');
  expect(msgs[lastTool].blocks.single, isA<ToolResultBlock>());
  return [
    for (final m in msgs.sublist(lastTool + 1))
      for (final b in m.blocks)
        if (b is ImageBlock) b,
  ];
}

void main() {
  test(
    'work mode: real PowerPoint PNGs from ppt/ppt_edit reach next model request',
    () async {
      final repoRoot = Directory.current.path;
      final scriptsDir = p.join(repoRoot, 'assets', 'workmode');
      final examplesDir = p.join(repoRoot, 'examples', 'workmode');
      final renderedDir = p.join(examplesDir, 'rendered');
      final deckRel = 'examples/workmode/demo.pptx';
      final deckAbs = p.join(repoRoot, deckRel);

      final outline =
          jsonDecode(File(p.join(examplesDir, 'demo-outline.json')).readAsStringSync())
              as Map<String, dynamic>;
      final slideCount = (outline['slides'] as List).length;
      expect(slideCount, 3);

      final pptBefore = await powerPointPids();
      final tmp = Directory.systemTemp.createTempSync('wm-ppt-e2e-');
      final beforePptxBytes = File(deckAbs).existsSync()
          ? File(deckAbs).readAsBytesSync()
          : null;

      final service = PptService(
        scriptsDir: scriptsDir,
        tempRoot: tmp,
        timeout: const Duration(seconds: 150),
      );
      expect(service.powerPointAvailable, isTrue);
      expect(File(service.scriptPath('ppt_edit.ps1')).existsSync(), isTrue);

      final provider = MockProvider([
        MockTurn(toolCalls: [
          (
            id: 'c1',
            name: 'ppt_edit',
            input: {
              'path': deckRel,
              'action': 'create',
              'outline': outline,
            },
          ),
        ]),
        MockTurn(toolCalls: [
          (
            id: 'c2',
            name: 'ppt',
            input: {'path': deckRel, 'action': 'full'},
          ),
        ]),
        MockTurn(toolCalls: [
          (
            id: 'c3',
            name: 'ppt_edit',
            input: {
              'path': deckRel,
              'action': 'update_slide',
              'slide': 2,
              'title': '核心要点（已更新）',
              'bullets': [
                '更新后要点甲：模型看到了新渲染图',
                '更新后要点乙：版式核对通过',
              ],
              'notes': '更新后的备注',
            },
          ),
        ]),
        const MockTurn(text: '我已看到 3 页渲染图，并核对了第 2 页的更新结果。'),
      ]);

      final store = await SessionStore.create(
        cwd: repoRoot,
        model: 'mock-1',
        provider: 'mock',
        home: p.join(tmp.path, 'home'),
      );
      final tools = ToolRegistry()
        ..registerAll(oneTEngineWorkTools(cwd: repoRoot, service: service));
      final engine = Engine(EngineOptions(
        cwd: repoRoot,
        settings: Settings(provider: 'mock', model: 'mock-1'),
        provider: provider,
        store: store,
        tools: tools,
        permissions: PermissionEngine(cwd: repoRoot),
        sleep: (d) async {},
      ));
      final events = <AgentEvent>[];
      engine.events.listen((e) {
        events.add(e);
        if (e.type == EventTypes.permissionRequested) {
          engine.answerPermission(true);
        }
      });

      await engine.start();
      await engine.submit('按大纲创建示例 PPT，查看全部渲染图，并把第 2 页更新后再次确认。');

      // --- Event layer: tool results carry real PNG images ---
      final toolResults =
          events.where((e) => e.type == EventTypes.toolResult).toList();
      expect(toolResults.length, 3);
      for (final tr in toolResults) {
        expect(tr.data['isError'], isFalse);
      }
      final fullEventImages =
          (toolResults[1].data['images'] as List).cast<Map>();
      expect(fullEventImages.length, slideCount);

      // --- Model request layer ---
      expect(provider.requests.length, 4);

      // Request after `ppt_edit create`: 3 auto-rendered PNGs.
      final createImages = imagesAfterToolResult(provider.requests[1]);
      expect(createImages.length, slideCount);

      // Request after `ppt action=full`: 3 real PNGs from PowerPoint.
      final fullImages = imagesAfterToolResult(provider.requests[2]);
      expect(fullImages.length, slideCount);
      Directory(renderedDir).createSync(recursive: true);
      final fullBytes = <Uint8List>[];
      for (var i = 0; i < fullImages.length; i++) {
        final img = fullImages[i];
        expect(img.mediaType, 'image/png');
        final bytes = base64Decode(img.base64);
        fullBytes.add(bytes);
        expect(bytes.sublist(0, 8), _pngSignature);
        final dims = pngDims(bytes);
        expect(dims.width, 1280);
        expect(dims.height, 720);
        expect(bytes.length, greaterThan(5 * 1024));
        // Matches the image handed to the model via the tool_result event.
        expect(img.base64, fullEventImages[i]['data']);
        File(p.join(renderedDir, 'slide-0${i + 1}.png')).writeAsBytesSync(bytes);
      }
      // Different slides → different images (not a mocked constant).
      expect(fullBytes[0], isNot(equals(fullBytes[1])));
      expect(fullBytes[1], isNot(equals(fullBytes[2])));

      // Provider serialization (what actually goes over the wire).
      final anthropic =
          AnthropicProvider.toAnthropicMessages(provider.requests[2].messages);
      final anthContent =
          (anthropic.last['content'] as List).cast<Map<String, dynamic>>();
      final anthImages =
          anthContent.where((b) => b['type'] == 'image').toList();
      expect(anthImages.length, slideCount);
      expect(
        anthImages.first['source'],
        {
          'type': 'base64',
          'media_type': 'image/png',
          'data': fullImages.first.base64,
        },
      );
      final openai = OpenAiChatProvider.toChatMessages(
        '',
        provider.requests[2].messages,
      );
      expect(
        openai.any(
          (m) =>
              m['role'] == 'user' &&
              m['content'] is List &&
              (m['content'] as List).any(
                (c) =>
                    c is Map &&
                    c['type'] == 'image_url' &&
                    (c['image_url'] as Map)['url'] ==
                        'data:image/png;base64,${fullImages.first.base64}',
              ),
        ),
        isTrue,
      );

      // --- Update round: re-rendered slide PNG differs ---
      final updateImages = imagesAfterToolResult(provider.requests[3]);
      expect(updateImages.length, 1);
      final updatedBytes = base64Decode(updateImages.single.base64);
      expect(updatedBytes.sublist(0, 8), _pngSignature);
      expect(pngDims(updatedBytes), (width: 1280, height: 720));
      expect(updatedBytes, isNot(equals(fullBytes[1])),
          reason: 'updated slide 2 PNG must differ from before');
      File(p.join(renderedDir, 'slide-02-after-update.png'))
          .writeAsBytesSync(updatedBytes);

      // Deck on disk really changed.
      final parsed = await service.outline(deckAbs);
      expect(parsed.slideCount, 3);
      expect(parsed.slides[0].title, contains('工作模式'));
      expect(parsed.slides[1].title, '核心要点（已更新）');
      expect(parsed.slides[2].title, '总结');

      // --- Claude SDK tool layer: same PNG as MCP image content block ---
      final sdkTools = claudeSdkWorkTools(cwd: repoRoot, service: service);
      final sdkPpt = sdkTools.firstWhere((t) => t.name == 'ppt');
      final blocks = await sdkPpt.run(
        {'path': deckRel, 'action': 'page', 'slides': [2]},
        ClaudeSdkCall(cwd: repoRoot),
      );
      expect(blocks, isA<List<Object?>>());
      final sdkResult = blocks as List<Object?>;
      expect((sdkResult.first as Map)['type'], 'text');
      final sdkImages = sdkResult
          .whereType<Map>()
          .where((b) => b['type'] == 'image')
          .toList();
      expect(sdkImages.length, 1);
      expect(sdkImages.single['mimeType'], 'image/png');
      final sdkBytes = base64Decode(sdkImages.single['data'] as String);
      expect(sdkBytes.sublist(0, 8), _pngSignature);
      expect(pngDims(sdkBytes), (width: 1280, height: 720));
      expect(sdkBytes, isNot(equals(fullBytes[1])));

      await engine.dispose();

      // --- No leftover POWERPNT launched by this test ---
      final pptAfter = await powerPointPids();
      expect(pptAfter.difference(pptBefore), isEmpty,
          reason: 'no POWERPNT process left behind');

      // Cleanup temp render dir except the deck copy in examples/.
      final deckBytes = File(deckAbs).readAsBytesSync();
      if (beforePptxBytes == null || beforePptxBytes.isEmpty) {
        expect(deckBytes.length, greaterThan(10000));
      }
      try {
        tmp.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows may briefly hold files; the OS cleans temp.
      }

      // Evidence for the report.
      // ignore: avoid_print
      print('E2E_EVIDENCE deck=$deckAbs bytes=${deckBytes.length}');
      for (var i = 0; i < fullBytes.length; i++) {
        final d = pngDims(fullBytes[i]);
        // ignore: avoid_print
        print('E2E_EVIDENCE slide-0${i + 1}.png ${d.width}x${d.height} '
            'bytes=${fullBytes[i].length} head=${pngHeadHex(fullBytes[i])}');
      }
      // ignore: avoid_print
      print('E2E_EVIDENCE update slide-02.png bytes=${updatedBytes.length} '
          'head=${pngHeadHex(updatedBytes)}');
      // ignore: avoid_print
      print('E2E_EVIDENCE request2 image blocks=${fullImages.length} '
          'tool_result_event_images=${fullEventImages.length} '
          'anthropic_image_blocks=${anthImages.length}');
      // ignore: avoid_print
      print('E2E_EVIDENCE sdk image block type=${sdkImages.single['type']} '
          'mimeType=${sdkImages.single['mimeType']} bytes=${sdkBytes.length}');
    },
    skip: kNoPowerPointSkip,
    timeout: const Timeout(Duration(minutes: 4)),
  );
}
