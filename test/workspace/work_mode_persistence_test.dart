// Work surface kept in workspace settings: the sidebar "编程 | 工作" switch
// (Workspace.isWorkSurface / setWorkSurface) is persisted under
// `ui.workSurface` and survives a workspace restart; applying the surface
// brings every open conversation along so its prompt notes follow.

import 'dart:io';

import 'package:baocode/kernel/agent_kernel.dart';
import 'package:baocode/kernel/mock/mock_kernels.dart';
import 'package:baocode/sidebar/work_surface_toggle.dart';
import 'package:baocode/workspace/preference_store.dart';
import 'package:baocode/workspace/workspace.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  late String app;
  late String other;

  setUp(() {
    root = Directory(
      Directory.systemTemp
          .createTempSync('work-surface-persistence-')
          .resolveSymbolicLinksSync(),
    );
    app = '${root.path}/app';
    other = '${root.path}/other';
    Directory(app).createSync();
    Directory(other).createSync();
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  Future<Workspace> loaded(MemoryPreferenceStore store) async {
    final workspace = Workspace(
      kernels: [MockKernels.claudeCode],
      projects: [Project('app', app), Project('other', other)],
      preferences: store,
    );
    await workspace.load();
    return workspace;
  }

  Future<void> until(bool Function() ready) async {
    for (var i = 0; i < 200 && !ready(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(ready(), isTrue);
  }

  test('work surface is saved under ui.workSurface and restored across a '
      'workspace restart', () async {
    final store = MemoryPreferenceStore();
    final workspace = await loaded(store);

    expect(workspace.isWorkSurface, isFalse);

    await workspace.setWorkSurface(true);
    expect(workspace.isWorkSurface, isTrue);
    await until(
      () => (store.preferences['ui'] as Map?)?['workSurface'] == true,
    );

    // Restart: a fresh Workspace over the same preferences restores it.
    workspace.dispose();
    final restarted = await loaded(store);
    expect(restarted.isWorkSurface, isTrue);

    await restarted.setWorkSurface(false);
    await until(
      () => (store.preferences['ui'] as Map?)?['workSurface'] == false,
    );
    restarted.dispose();
    final again = await loaded(store);
    addTearDown(again.dispose);
    expect(again.isWorkSurface, isFalse);
  });

  test('a legacy top-level workSurface preference is read as well', () async {
    final store = MemoryPreferenceStore({'workSurface': true});
    final workspace = await loaded(store);
    addTearDown(workspace.dispose);
    expect(workspace.isWorkSurface, isTrue);
  });

  test('applyWorkSurface brings open conversations along; no conversation '
      'is advanced to the kernel work mode', () async {
    final store = MemoryPreferenceStore();
    final workspace = await loaded(store);
    addTearDown(workspace.dispose);

    final first = workspace.startAgent(workspace.projectAt(app));
    final second = workspace.startAgent(workspace.projectAt(other));
    expect(first.session.workSurface, isFalse);
    expect(first.session.isWorkMode, isFalse);

    await applyWorkSurface(workspace, true);
    expect(workspace.isWorkSurface, isTrue);
    expect(first.session.workSurface, isTrue);
    expect(first.session.isWorkMode, isTrue);
    expect(second.session.workSurface, isTrue);
    expect(second.session.isWorkMode, isTrue);
    // The kernel's own mode is untouched (surface is sidebar state).
    expect(first.session.selected(KernelChoiceKind.mode), 'agent');

    await applyWorkSurface(workspace, false);
    expect(first.session.workSurface, isFalse);
    expect(first.session.isWorkMode, isFalse);
    expect(second.session.workSurface, isFalse);
    expect(second.session.isWorkMode, isFalse);
  });
}
