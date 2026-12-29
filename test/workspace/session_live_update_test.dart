// A conversation running elsewhere (BaoCode, Claude Code in a terminal)
// shows up here as it happens: a new session is listed, one open here is
// read anew when its transcript grows, and its title and last message
// follow.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:baocode/chat/chat_models.dart';
import 'package:baocode/chat/chat_session.dart';
import 'package:baocode/kernel/agent_kernel.dart';
import 'package:baocode/kernel/claude_code/claude_code_kernel.dart';
import 'package:baocode/kernel/claude_code/mock_claude_code_transport.dart';
import 'package:baocode/workspace/workspace.dart';
import 'package:flutter/widgets.dart' show IconData;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'project_workspace_test.dart' show FakeWorkspaceDirectories;

class _LiveCatalog implements SessionCatalog {
  final List<ProjectRecord> records = [];

  @override
  Future<List<ProjectRecord>> projects() async => [...records];

  @override
  Future<List<SessionRecord>> sessionsIn(String cwd) async => const [];

  @override
  Future<void> delete(String id) async {}
}

Future<void> _until(
  FutureOr<bool> Function() condition, {
  Duration timeout = const Duration(seconds: 8),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!await condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('timed out waiting for condition');
    }
    await Future<void>.delayed(const Duration(milliseconds: 30));
  }
}

String _userLine(String cwd, String id, String uuid, String text) =>
    jsonEncode({
      'parentUuid': null,
      'isSidechain': false,
      'type': 'user',
      'uuid': uuid,
      'message': {
        'role': 'user',
        'content': [
          {'type': 'text', 'text': text},
        ],
      },
      'cwd': cwd,
      'sessionId': id,
    });

String _assistantLine(
  String cwd,
  String id,
  String uuid,
  String parent,
  String messageId,
  String text,
) => jsonEncode({
  'parentUuid': parent,
  'isSidechain': false,
  'type': 'assistant',
  'uuid': uuid,
  'message': {
    'id': messageId,
    'type': 'message',
    'role': 'assistant',
    'model': 'claude-sonnet-5',
    'content': [
      {'type': 'text', 'text': text},
    ],
  },
  'cwd': cwd,
  'sessionId': id,
});

List<String> _texts(ChatSession session) => [
  for (var i = 0; i < session.itemCount; i++)
    switch (session.itemAt(i)) {
      UserMessageItem(:final text) => text,
      AssistantTextItem(:final text) => text,
      _ => '',
    },
];

Future<List<Map<String, Object?>>> _readHistory(SessionRecord session) async =>
    [
      for (final line in File(session.path!).readAsLinesSync())
        if (line.isNotEmpty) (jsonDecode(line) as Map).cast<String, Object?>(),
    ];

void main() {
  test(
    'a session changed elsewhere is listed live and an open one is read anew',
    () async {
      final root = await Directory.systemTemp.createTemp('live-sessions-');
      addTearDown(() => root.delete(recursive: true));
      final cwd = p.join(root.path, 'project');
      await Directory(cwd).create(recursive: true);
      final id = 'eafc328b-0be0-4b23-bbaa-962b545ecb51';
      final file = File(p.join(cwd, '$id.jsonl'));
      const u1 = '11111111-2222-4333-8444-555555555555';
      const a1 = '22222222-3333-4444-8555-666666666666';
      file.writeAsStringSync(
        '${_userLine(cwd, id, u1, 'First question')}\n'
        '${_assistantLine(cwd, id, a1, u1, 'msg_1', 'First answer')}\n',
        flush: true,
      );

      final catalog = _LiveCatalog();
      catalog.records.add(
        ProjectRecord(
          path: cwd,
          sessions: [
            SessionRecord(
              id: id,
              title: 'First question',
              updatedAt: DateTime(2026, 12, 29, 10),
              cwd: cwd,
              path: file.path,
              lastUserMessage: 'First question',
            ),
          ],
        ),
      );

      late final KernelDescriptor kernel;
      kernel = KernelDescriptor(
        id: 'claude-code',
        label: 'Claude Code',
        icon: const IconData(0xe000),
        description: '',
        catalog: catalog,
        create: (context) => ClaudeCodeKernel(
          kernel,
          context,
          start: MockClaudeCodeTransport.start,
          readHistory: _readHistory,
        ),
      );
      final workspace = Workspace(
        kernels: [kernel],
        workspaceDirectories: FakeWorkspaceDirectories(),
        sessionWatchRoots: () => [root.path],
      );
      addTearDown(workspace.dispose);
      await workspace.load();

      final thread = workspace.threads.firstWhere(
        (t) => t.record?.id == id,
      );
      // Opened here, its conversation read from the transcript.
      final was = thread.session;
      await _until(() => !was.loadingHistory && was.itemCount >= 2);
      expect(_texts(was), contains('First question'));
      expect(_texts(was), contains('First answer'));

      // What the other program (BaoCode) writes next: a further turn.
      const u2 = '33333333-4444-4555-8666-777777777777';
      const a2 = '44444444-5555-4666-8777-888888888888';
      file.writeAsStringSync(
        '${_userLine(cwd, id, u2, 'Second question')}\n'
        '${_assistantLine(cwd, id, a2, u2, 'msg_2', 'Second answer')}\n',
        mode: FileMode.append,
        flush: true,
      );
      // Listed anew: its last message and time follow.
      catalog.records[0] = ProjectRecord(
        path: cwd,
        sessions: [
          SessionRecord(
            id: id,
            title: 'Renamed out here',
            updatedAt: DateTime(2026, 12, 29, 11),
            cwd: cwd,
            path: file.path,
            lastUserMessage: 'Second question',
          ),
        ],
      );

      await _until(() {
        final session = thread.session;
        return !identical(session, was) &&
            !session.loadingHistory &&
            session.itemCount >= 4;
      });
      final now = thread.session;
      expect(_texts(now), contains('Second question'));
      expect(_texts(now), contains('Second answer'));
      // The same thread stays in place, with what changed out here.
      expect(workspace.threads, contains(thread));
      expect(thread.title, 'Renamed out here');
      expect(thread.lastUserMessage, 'Second question');

      // A conversation started out here meanwhile: listed without asking.
      final otherId = 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee';
      final other = File(p.join(cwd, '$otherId.jsonl'));
      other.writeAsStringSync(
        '${_userLine(cwd, otherId, u1, 'Started elsewhere')}\n',
        flush: true,
      );
      catalog.records[0] = ProjectRecord(
        path: cwd,
        sessions: [
          SessionRecord(
            id: otherId,
            title: 'Started elsewhere',
            updatedAt: DateTime(2026, 12, 29, 12),
            cwd: cwd,
            path: other.path,
            lastUserMessage: 'Started elsewhere',
          ),
          catalog.records[0].sessions.first,
        ],
      );
      await _until(
        () => workspace.threads.any((t) => t.record?.id == otherId),
      );
      final started = workspace.threads.firstWhere(
        (t) => t.record?.id == otherId,
      );
      expect(started.title, 'Started elsewhere');
      expect(started.lastUserMessage, 'Started elsewhere');
      // Shown as running while the other program was just writing it.
      expect(started.status, ThreadStatus.running);
      await _until(() => started.status == ThreadStatus.idle);
    },
  );
}
