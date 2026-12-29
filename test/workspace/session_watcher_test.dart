import 'dart:io';

import 'package:baocode/workspace/session_watcher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

Future<void> _until(
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 5),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('timed out waiting for condition');
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

void main() {
  test('reports a transcript appended to elsewhere, after it settles', () async {
    final root = await Directory.systemTemp.createTemp('session-watch-');
    addTearDown(() => root.delete(recursive: true));
    final file = File(p.join(root.path, 'project', 'a.jsonl'));
    await file.parent.create(recursive: true);
    await file.writeAsString('{"type":"user"}\n');
    // Not a transcript: its changes are never reported.
    final other = File(p.join(root.path, 'project', 'notes.txt'));
    await other.writeAsString('hi');

    final batches = <Set<String>>[];
    final watcher = SessionFileWatcher(
      onChanged: batches.add,
      debounce: const Duration(milliseconds: 150),
      pollEvery: const Duration(milliseconds: 200),
    );
    addTearDown(watcher.dispose);
    watcher.addRoot(root.path);

    // What was there when watching began is not a change.
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(batches, isEmpty);

    await other.writeAsString('more', mode: FileMode.append, flush: true);
    await Future<void>.delayed(const Duration(milliseconds: 350));
    expect(batches, isEmpty);

    await file.writeAsString(
      '{"type":"assistant"}\n',
      mode: FileMode.append,
      flush: true,
    );
    await _until(
      () => batches.any(
        (batch) => batch.any((path) => p.equals(path, file.path)),
      ),
    );
    for (final batch in batches) {
      for (final path in batch) {
        expect(path.toLowerCase().endsWith('.jsonl'), isTrue, reason: path);
      }
    }
  });

  test('the scan catches changes when file events are off', () async {
    final root = await Directory.systemTemp.createTemp('session-scan-');
    addTearDown(() => root.delete(recursive: true));
    final file = File(p.join(root.path, 'nested', 'b.jsonl'));
    await file.parent.create(recursive: true);
    await file.writeAsString('{"type":"user"}\n');

    final batches = <Set<String>>[];
    final watcher = SessionFileWatcher(
      onChanged: batches.add,
      debounce: const Duration(milliseconds: 100),
      pollEvery: const Duration(milliseconds: 150),
      nativeEvents: false,
    );
    addTearDown(watcher.dispose);
    watcher.addRoot(root.path);

    await Future<void>.delayed(const Duration(milliseconds: 350));
    expect(batches, isEmpty);

    await file.writeAsString(
      '{"type":"assistant"}\n',
      mode: FileMode.append,
      flush: true,
    );
    await _until(
      () => batches.any(
        (batch) => batch.any((path) => p.equals(path, file.path)),
      ),
    );
  });

  test('batching: only the last change of a burst is reported', () async {
    final root = await Directory.systemTemp.createTemp('session-burst-');
    addTearDown(() => root.delete(recursive: true));
    final a = File(p.join(root.path, 'a.jsonl'));
    final b = File(p.join(root.path, 'b.jsonl'));
    await a.writeAsString('{}\n');
    await b.writeAsString('{}\n');

    final batches = <Set<String>>[];
    final watcher = SessionFileWatcher(
      onChanged: batches.add,
      debounce: const Duration(milliseconds: 250),
      pollEvery: const Duration(seconds: 10),
    );
    addTearDown(watcher.dispose);
    watcher.addRoot(root.path);
    await Future<void>.delayed(const Duration(milliseconds: 100));

    for (var i = 0; i < 4; i++) {
      await a.writeAsString('{"n":$i}\n', mode: FileMode.append, flush: true);
      await b.writeAsString('{"n":$i}\n', mode: FileMode.append, flush: true);
      await Future<void>.delayed(const Duration(milliseconds: 40));
    }
    await _until(
      () => batches.any(
        (batch) =>
            batch.any((path) => p.equals(path, a.path)) &&
            batch.any((path) => p.equals(path, b.path)),
      ),
    );
    // The burst came as a single batch, both files together.
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final withBoth = batches
        .where(
          (batch) =>
              batch.any((path) => p.equals(path, a.path)) &&
              batch.any((path) => p.equals(path, b.path)),
        )
        .length;
    expect(withBoth, 1);
  });
}
