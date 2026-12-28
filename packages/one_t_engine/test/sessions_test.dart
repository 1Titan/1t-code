import 'dart:convert';
import 'dart:io';

import 'package:one_t_engine/one_t_engine.dart';
import 'package:test/test.dart';

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('1t_sessions_');
  });
  tearDown(() async {
    try {
      await tmp.delete(recursive: true);
    } on FileSystemException {
      // ignore
    }
  });

  test('会话事件追加、重放、元数据与标题', () async {
    final store = await SessionStore.create(cwd: tmp.path, model: 'm', provider: 'mock', home: '${tmp.path}/home');
    await store.append(AgentEvent.draft(EventTypes.sessionStarted, {'sessionId': store.sessionId}));
    await store.append(AgentEvent.draft(EventTypes.userMessage, {'text': '帮我修复登录 bug'}));
    final events = await store.loadEvents();
    expect(events.map((e) => e.seq).toList(), [1, 2]);
    expect(store.meta.title, '帮我修复登录 bug');
    expect(store.meta.eventCount, 2);

    final reopened = await SessionStore.open(store.sessionId, home: '${tmp.path}/home');
    final again = await reopened.loadEvents();
    expect(again.length, 2);
    final third = await reopened.append(AgentEvent.draft(EventTypes.info, {'message': 'x'}));
    expect(third.seq, 3);

    final list = await SessionStore.listSessions(home: '${tmp.path}/home');
    expect(list.map((m) => m.sessionId), contains(store.sessionId));
  });

  test('会话路径规范：<home>/session/<project>/<timestamp>/<sessionId>.json 单文件 JSON', () async {
    final home = '${tmp.path}/home';
    final store = await SessionStore.create(cwd: tmp.path, model: 'm', provider: 'mock', home: home);
    await store.append(AgentEvent.draft(EventTypes.userMessage, {'text': 'hi'}));
    final normalized = store.filePath.replaceAll('\\', '/');
    final homeNorm = home.replaceAll('\\', '/');
    expect(normalized, startsWith('$homeNorm/session/'));
    final parts = normalized.substring('$homeNorm/session/'.length).split('/');
    expect(parts.length, 3);
    expect(parts[0], matches(RegExp(r'^[a-z0-9._一-鿿-]+-[0-9a-f]{8}$')));
    expect(parts[1], matches(RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}-\d{2}-\d{2}\.\d{6}$')));
    expect(parts[2], '${store.sessionId}.json');
    final json = jsonDecode(File(store.filePath).readAsStringSync()) as Map;
    expect((json['meta'] as Map)['sessionId'], store.sessionId);
    expect((json['events'] as List).length, 1);
    expect(json.containsKey('snapshots'), isTrue);
    // 同一目录的 project 编码由目录名 + 路径哈希组成（不同路径不会冲突）
    final subDir = Directory('${tmp.path}/sub')..createSync();
    final other = await SessionStore.create(cwd: subDir.path, model: 'm', provider: 'mock', home: home);
    expect(SessionStore.projectDirName(other.cwd), isNot(SessionStore.projectDirName(store.cwd)));
  });

  test('损坏的会话文件打开时抛 SessionStorageError 而非崩溃', () async {
    final home = '${tmp.path}/home';
    final store = await SessionStore.create(cwd: tmp.path, model: 'm', provider: 'mock', home: home);
    await store.append(AgentEvent.draft(EventTypes.userMessage, {'text': 'a'}));
    File(store.filePath).writeAsStringSync('{"broken');
    await expectLater(SessionStore.open(store.sessionId, home: home), throwsA(isA<SessionStorageError>()));
  });

  test('快照与回退：恢复被修改文件、删除新建文件、截断事件日志', () async {
    final store = await SessionStore.create(cwd: tmp.path, model: 'm', provider: 'mock', home: '${tmp.path}/home');
    await store.append(AgentEvent.draft(EventTypes.sessionStarted, {'sessionId': store.sessionId}));
    await store.append(AgentEvent.draft(EventTypes.userMessage, {'text': '改文件'}));
    final targetSeq = store.lastSeq;

    final existing = File('${tmp.path}/keep.txt')..writeAsStringSync('v1');
    final snap1 = await store.snapshot(existing.path);
    await store.append(AgentEvent.draft(EventTypes.checkpoint, snap1));
    existing.writeAsStringSync('v2');

    final created = File('${tmp.path}/new.txt');
    final snap2 = await store.snapshot(created.path);
    expect(snap2['existed'], false);
    await store.append(AgentEvent.draft(EventTypes.checkpoint, snap2));
    created.writeAsStringSync('new file');

    await store.append(AgentEvent.draft(EventTypes.toolResult, {'id': 'c1', 'content': 'ok'}));
    expect(existing.readAsStringSync(), 'v2');
    expect(created.existsSync(), isTrue);

    final kept = await store.rewindTo(targetSeq);
    expect(kept.length, targetSeq);
    expect(existing.readAsStringSync(), 'v1');
    expect(created.existsSync(), isFalse);
    expect((await store.loadEvents()).length, targetSeq);
    // 回退后追加 seq 继续递增
    final next = await store.append(AgentEvent.draft(EventTypes.info, {'message': 'after rewind'}));
    expect(next.seq, targetSeq + 1);
  });

  test('分叉会话复制历史并记录 session_forked', () async {
    final store = await SessionStore.create(cwd: tmp.path, model: 'm', provider: 'mock', home: '${tmp.path}/home');
    await store.append(AgentEvent.draft(EventTypes.userMessage, {'text': '原始消息'}));
    final forked = await store.fork();
    expect(forked.sessionId, isNot(store.sessionId));
    final events = await forked.loadEvents();
    expect(events.first.data['text'], '原始消息');
    expect(events.last.type, EventTypes.sessionForked);
    expect(events.last.data['from'], store.sessionId);
    // 分叉后各自独立追加
    await forked.append(AgentEvent.draft(EventTypes.userMessage, {'text': '分叉消息'}));
    expect((await store.loadEvents()).length, 1);
    expect((await forked.loadEvents()).length, 3);
  });

  test('会话全文搜索', () async {
    final store = await SessionStore.create(cwd: tmp.path, model: 'm', provider: 'mock', home: '${tmp.path}/home');
    await store.append(AgentEvent.draft(EventTypes.userMessage, {'text': '实现一个登录限流器'}));
    await store.append(AgentEvent.draft(EventTypes.assistantMessage, {
      'blocks': [
        {'type': 'text', 'text': '已完成令牌桶限流'}
      ]
    }));
    final hits = await SessionStore.searchSessions('令牌桶', home: '${tmp.path}/home');
    expect(hits.length, 1);
    expect(hits.single.meta.sessionId, store.sessionId);
    expect(hits.single.snippet, contains('令牌桶'));
    expect(await SessionStore.searchSessions('不存在的词', home: '${tmp.path}/home'), isEmpty);
  });

  test('listSessions 按 cwd 过滤只返回当前目录的会话', () async {
    final home = '${tmp.path}/home';
    final a = await SessionStore.create(cwd: tmp.path, model: 'm', provider: 'mock', home: home);
    final sub = Directory('${tmp.path}/sub')..createSync();
    final b = await SessionStore.create(cwd: sub.path, model: 'm', provider: 'mock', home: home);
    final all = await SessionStore.listSessions(home: home);
    expect(all.map((m) => m.sessionId), containsAll([a.sessionId, b.sessionId]));
    final onlyA = await SessionStore.listSessions(home: home, cwd: tmp.path);
    expect(onlyA.map((m) => m.sessionId), [a.sessionId]);
    final onlyB = await SessionStore.listSessions(home: home, cwd: '${sub.path}/');
    expect(onlyB.map((m) => m.sessionId), [b.sessionId]);
    expect(await SessionStore.listSessions(home: home, cwd: '${tmp.path}/other'), isEmpty);
  });

  test('打开不存在的会话抛 SessionStorageError', () async {
    expect(() => SessionStore.open('nope', home: '${tmp.path}/home'), throwsA(isA<SessionStorageError>()));
  });
}
