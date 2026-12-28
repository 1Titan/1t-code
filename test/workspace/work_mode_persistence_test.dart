// Work mode kept in workspace settings: the mode picked on one session is
// saved per session (choices) and as the default for the next new
// conversation, and survives a workspace restart.

import 'dart:io';

import 'package:baocode/kernel/agent_kernel.dart';
import 'package:baocode/kernel/mock/mock_kernels.dart';
import 'package:baocode/workspace/preference_store.dart';
import 'package:baocode/workspace/workspace.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  late String app;
  late String other;

  setUp(() {
    root = Directory(
      Directory.systemTemp
          .createTempSync('work-mode-persistence-')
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

  test('picking work mode on a session saves it as the default for the next '
      'conversation and across a workspace restart', () async {
    final store = MemoryPreferenceStore();
    final workspace = await loaded(store);
    var disposed = false;
    addTearDown(() {
      if (!disposed) workspace.dispose();
    });

    final thread = workspace.startAgent(workspace.projectAt(app));
    final modes = thread.session.modes!;
    expect(modes.options.map((o) => o.id), contains('work'));
    expect(thread.session.isWorkMode, isFalse);
    expect(thread.session.selected(KernelChoiceKind.mode), 'agent');

    modes.onSelected(modes.options.firstWhere((o) => o.id == 'work'));
    expect(thread.session.isWorkMode, isTrue);
    expect(thread.session.selected(KernelChoiceKind.mode), 'work');

    // Kept in the workspace preferences as the global mode default.
    await until(
      () => (store.preferences['settings'] as Map?)?['mode'] == 'work',
    );

    // A new conversation starts in work mode: the kernel itself offers
    // `work`, so it is restored from the session settings.
    final next = workspace.startAgent(workspace.projectAt(other));
    expect(next.session.isWorkMode, isTrue);
    expect(next.session.selected(KernelChoiceKind.mode), 'work');

    // Restart: a fresh Workspace over the same preferences still starts new
    // conversations in work mode.
    workspace.dispose();
    disposed = true;
    final restarted = await loaded(store);
    addTearDown(restarted.dispose);
    final afterRestart = restarted.startAgent(restarted.projectAt(app));
    expect(afterRestart.session.isWorkMode, isTrue);
    expect(afterRestart.session.selected(KernelChoiceKind.mode), 'work');
  });

  test('switching back to programming mode clears the default again', () async {
    final store = MemoryPreferenceStore();
    final workspace = await loaded(store);
    addTearDown(workspace.dispose);

    final thread = workspace.startAgent(workspace.projectAt(app));
    var modes = thread.session.modes!;
    modes.onSelected(modes.options.firstWhere((o) => o.id == 'work'));
    await until(
      () => (store.preferences['settings'] as Map?)?['mode'] == 'work',
    );

    modes = thread.session.modes!;
    modes.onSelected(modes.options.firstWhere((o) => o.id == 'agent'));
    expect(thread.session.isWorkMode, isFalse);
    await until(
      () => (store.preferences['settings'] as Map?)?['mode'] == 'agent',
    );

    final next = workspace.startAgent(workspace.projectAt(other));
    expect(next.session.isWorkMode, isFalse);
    expect(next.session.selected(KernelChoiceKind.mode), 'agent');
  });
}
