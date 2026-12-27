import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:one_t_code/one_t_code.dart';
import 'package:test/test.dart';

import 'helpers.dart';

Future<void> git(List<String> args, String cwd) async {
  final r = await Process.run('git', args, workingDirectory: cwd, runInShell: false);
  if (r.exitCode != 0) {
    throw StateError('git ${args.join(' ')} 失败：${r.stderr}');
  }
}

class _ParallelProvider implements ModelProvider {
  int subCalls = 0;
  final Completer<void> firstSub = Completer<void>();

  @override
  String get name => 'parallel-test';
  @override
  ProviderCapabilities capabilities(String model) => const ProviderCapabilities();
  @override
  Stream<ModelEvent> stream(ModelRequest request) async* {
    final last = request.messages.last;
    final text = last.plainText;
    if (last.role == Role.user && text.startsWith('请并行委派')) {
      yield const ToolCallEvent('t1', 'Task', {'prompt': '子任务 A', 'description': 'A'});
      yield const ToolCallEvent('t2', 'Task', {'prompt': '子任务 B', 'description': 'B'});
      yield const UsageEvent(TokenUsage(inputTokens: 10, outputTokens: 5));
      yield const DoneEvent('tool_use');
      return;
    }
    if (text == '子任务 A' || text == '子任务 B') {
      subCalls++;
      if (subCalls == 1) firstSub.complete();
      // 两个子代理互相等待对方开始：串行执行会死锁（由测试超时捕获）
      await firstSub.future.timeout(const Duration(seconds: 5));
      await Future<void>.delayed(const Duration(milliseconds: 80));
      yield TextDelta(text == '子任务 A' ? '结果-A' : '结果-B');
      yield const UsageEvent(TokenUsage(inputTokens: 5, outputTokens: 2));
      yield const DoneEvent('end_turn');
      return;
    }
    yield const TextDelta('全部完成');
    yield const DoneEvent('end_turn');
  }
}

void main() {
  group('脱敏、日志与 SHA-256', () {
    test('Redact 覆盖常见密钥形态', () {
      expect(Redact.apply('key is sk-ant-abcdef1234567890'), isNot(contains('abcdef1234567890')));
      expect(Redact.apply('Authorization: Bearer abcdefghijklmnop'), contains('[REDACTED]'));
      expect(Redact.apply('{"api_key": "supersecretvalue"}'), contains('[REDACTED]'));
      expect(Redact.apply('password=hunter2hunter2'), isNot(contains('hunter2')));
      expect(Redact.apply('token: ghp_abcdefghijklmnopqrstuvwxyz123456'), contains('[REDACTED_TOKEN]'));
      expect(Redact.apply('postgres://user:pass@host/db'), contains('://[REDACTED]@'));
      const pem = '-----BEGIN PRIVATE KEY-----\nabc\n-----END PRIVATE KEY-----';
      expect(Redact.apply(pem), '[REDACTED_PRIVATE_KEY]');
      expect(Redact.apply('普通文本没有密钥'), '普通文本没有密钥');
    });

    test('HarnessLogger 写入已脱敏的日志', () async {
      final dir = await Directory.systemTemp.createTemp('1t_log_');
      final path = '${dir.path}/log/1t.log';
      final logger = HarnessLogger(filePath: path);
      logger.error('failed with key sk-ant-1234567890abcdef', requestId: 'r1', fields: {'token': 'abcdef123456'});
      final text = File(path).readAsStringSync();
      expect(text, contains('[ERROR]'));
      expect(text, contains('req=r1'));
      expect(text, isNot(contains('1234567890abcdef')));
      expect(text, isNot(contains('abcdef123456')));
      await dir.delete(recursive: true);
    });

    test('SHA-256 标准测试向量', () {
      expect(sha256Hex(utf8.encode('')), 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855');
      expect(sha256Hex(utf8.encode('abc')), 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
      expect(sha256Hex(utf8.encode('hello world')),
          'b94d27b9934d3e08a52e52d7da7dabfac484efe37a5380ee9088f7ace2efcde9');
      expect(
          sha256Hex(utf8.encode('a' * 1000)),
          '41edece42d63e8d9bf515a9ba6932e1c20cbc9f5a5d134645adb5db1b9737ea3');
    });
  });

  group('全文索引', () {
    test('tokenize 生成 ASCII 词与 CJK 单字/二元组', () {
      expect(SearchIndex.tokenize('Hello World foo_bar'), containsAll(['hello', 'world', 'foo_bar']));
      final cjk = SearchIndex.tokenize('令牌桶限流');
      expect(cjk, containsAll(['令', '令牌', '牌桶', '桶', '限流']));
    });

    test('会话写入后倒排索引可检索，并返回摘要', () async {
      final tmp = await Directory.systemTemp.createTemp('1t_idx_');
      final home = '${tmp.path}/home';
      final store = await SessionStore.create(cwd: tmp.path, model: 'm', provider: 'mock', home: home);
      await store.append(AgentEvent.draft(EventTypes.userMessage, {'text': '实现一个令牌桶限流器'}));
      await store.append(AgentEvent.draft(EventTypes.assistantMessage, {
        'blocks': [
          {'type': 'text', 'text': '实现了 rate limiter with token bucket'}
        ]
      }));
      expect(File(store.indexPath).existsSync(), isTrue);
      final idx = await SearchIndex.open(store.indexPath);
      expect(idx.search('令牌桶'), {store.sessionId});
      expect(idx.search('token bucket'), {store.sessionId});
      expect(idx.search('不存在的东西'), isEmpty);

      final hits = await SessionStore.searchSessions('令牌桶', home: home);
      expect(hits.single.meta.sessionId, store.sessionId);
      expect(hits.single.snippet, contains('令牌桶'));
      final en = await SessionStore.searchSessions('token bucket', home: home);
      expect(en.single.snippet, contains('token bucket'));
      await tmp.delete(recursive: true);
    });

    test('回退后索引重建，不再命中被移除的内容', () async {
      final tmp = await Directory.systemTemp.createTemp('1t_idx2_');
      final home = '${tmp.path}/home';
      final store = await SessionStore.create(cwd: tmp.path, model: 'm', provider: 'mock', home: home);
      await store.append(AgentEvent.draft(EventTypes.userMessage, {'text': '保留的消息'}));
      final keep = store.lastSeq;
      await store.append(AgentEvent.draft(EventTypes.userMessage, {'text': '将被回退的独特词 zebra'}));
      expect(await SessionStore.searchSessions('zebra', home: home), isNotEmpty);
      await store.rewindTo(keep);
      expect(await SessionStore.searchSessions('zebra', home: home), isEmpty);
      expect(await SessionStore.searchSessions('保留', home: home), isNotEmpty);
      await tmp.delete(recursive: true);
    });
  });

  group('后台任务', () {
    test('Bash(run_in_background) → BashOutput → KillShell 全流程', () async {
      final tmp = await Directory.systemTemp.createTemp('1t_bg_');
      final reg = buildBuiltinRegistry();
      final events = <({String type, Map<String, dynamic> data})>[];
      final bg = BackgroundManager(onEvent: (type, data) => events.add((type: type, data: data)));
      ToolContext ctx({CancelToken? cancel}) =>
          ToolContext(cwd: tmp.path, cancel: cancel ?? CancelToken(), background: bg);
      final cmd = Platform.isWindows ? 'ping -n 6 127.0.0.1' : 'sh -c "for i in 1 2 3 4 5; do echo line\$i; sleep 0.4; done"';
      final start = await reg['Bash']!.execute({'command': cmd, 'run_in_background': true}, ctx());
      expect(start.isError, isFalse);
      final id = start.metadata['taskId'] as String;
      expect(id, 'bg_1');
      expect(events.first.type, EventTypes.taskStarted);
      await Future<void>.delayed(const Duration(milliseconds: 900));

      final out1 = await reg['BashOutput']!.execute({'task_id': id, 'clear': true}, ctx());
      expect(out1.isError, isFalse);
      expect(out1.content, contains('[task $id running]'));
      // clear 之后再次读取：只包含新增输出
      await Future<void>.delayed(const Duration(milliseconds: 600));
      final out2 = await reg['BashOutput']!.execute({'task_id': id, 'clear': true}, ctx());
      expect(out2.isError, isFalse);
      expect(out1.content.length, greaterThan(0));
      expect(out2.content, isNot(equals(out1.content)));

      // 终止（KillShell 需要审批，这里直接调用工具本身）
      final kill = await reg['KillShell']!.execute({'task_id': id}, ctx());
      expect(kill.content, contains('已终止'));
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(bg.get(id)?.done, isTrue);
      expect(events.any((e) => e.type == EventTypes.taskCompleted), isTrue);
      final missing = await reg['BashOutput']!.execute({'task_id': 'bg_404'}, ctx());
      expect(missing.isError, isTrue);
      final noBg = await reg['Bash']!.execute({'command': 'echo hi', 'run_in_background': true}, ctx());
      expect(noBg.isError, isFalse); // 有 manager 时正常
      await bg.killAll();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      try {
        await tmp.delete(recursive: true);
      } on FileSystemException {
        // Windows 上进程句柄释放有延迟，忽略清理失败
      }
    }, timeout: const Timeout(Duration(seconds: 40)));

    test('后台任务 Schema 校验与无 manager 时的错误', () async {
      final reg = buildBuiltinRegistry();
      final ctx = ToolContext(cwd: Directory.systemTemp.path, cancel: CancelToken());
      expect((await reg['BashOutput']!.execute({'task_id': 'x'}, ctx)).content, contains('不支持后台任务'));
      expect((await reg['KillShell']!.execute({'task_id': 'x'}, ctx)).isError, isTrue);
      expect((await reg['Bash']!.execute({'command': 'echo 1', 'run_in_background': true}, ctx)).content, contains('不支持后台任务'));
      expect((await reg['BashOutput']!.execute({}, ctx)).isError, isTrue);
    });
  });

  group('git worktree 隔离', () {
    test('createWorktree / worktreeHasChanges / cleanupWorktree', () async {
      final tmp = await Directory.systemTemp.createTemp('1t_wt_');
      await git(['init', '-q'], tmp.path);
      await git(['config', 'user.email', 'test@example.com'], tmp.path);
      await git(['config', 'user.name', 'test'], tmp.path);
      File('${tmp.path}/a.txt').writeAsStringSync('v1');
      await git(['add', '.'], tmp.path);
      await git(['commit', '-q', '-m', 'init'], tmp.path);
      // 非 git 目录返回 null
      final plain = await Directory.systemTemp.createTemp('1t_nogit_');
      expect(await createWorktree(plain.path), isNull);

      final info = await createWorktree(tmp.path, worktreesRoot: '${tmp.path}/../1t_wt_root_${DateTime.now().microsecondsSinceEpoch}');
      expect(info, isNotNull);
      expect(File('${info!.path}/a.txt').readAsStringSync(), 'v1');
      expect(info.branch, startsWith('1t/wt-'));
      expect(await worktreeHasChanges(info), isFalse);
      File('${info.path}/a.txt').writeAsStringSync('v2-worktree');
      expect(await worktreeHasChanges(info), isTrue);
      expect(File('${tmp.path}/a.txt').readAsStringSync(), 'v1'); // 主工作区不受影响
      // 有改动时不清理
      expect(await cleanupWorktree(info, hasChanges: true), isFalse);
      expect(Directory(info.path).existsSync(), isTrue);
      // 强制清理
      expect(await cleanupWorktree(info, hasChanges: false), isTrue);
      expect(Directory(info.path).existsSync(), isFalse);
      // 清理父目录
      try {
        await Directory(info.path).parent.delete(recursive: true);
      } on FileSystemException {
        // ignore
      }
      await tmp.delete(recursive: true);
      await plain.delete(recursive: true);
    }, timeout: const Timeout(Duration(seconds: 60)));

    test('Task(isolation: worktree)：改动落在 worktree 而不是当前工作区', () async {
      final h = await EngineHarness.create([
        MockTurn(toolCalls: [
          (id: 'c1', name: 'Task', input: {'prompt': '在隔离环境里改文件', 'description': '隔离修改', 'isolation': 'worktree'})
        ]),
        MockTurn(toolCalls: [
          (id: 'w1', name: 'Write', input: {'file_path': 'a.txt', 'content': 'changed in worktree'})
        ]),
        const MockTurn(text: '已修改 a.txt'),
        const MockTurn(text: '主代理完成'),
      ]);
      await git(['init', '-q'], h.dir.path);
      await git(['config', 'user.email', 'test@example.com'], h.dir.path);
      await git(['config', 'user.name', 'test'], h.dir.path);
      File('${h.dir.path}/a.txt').writeAsStringSync('original');
      await git(['add', '.'], h.dir.path);
      await git(['commit', '-q', '-m', 'init'], h.dir.path);
      h.autoAllow = true;
      await h.engine.submit('请隔离修改');
      expect(File('${h.dir.path}/a.txt').readAsStringSync(), 'original');
      final tr = h.events.firstWhere((e) => e.type == EventTypes.toolResult && e.data['name'] == 'Task');
      expect(tr.data['isError'], isFalse);
      expect(tr.data['content'], contains('已修改 a.txt'));
      expect(tr.data['content'], contains('1t/wt-'));
      // worktree 目录里是修改后的内容
      final m = RegExp(r'worktree: ([^（]+)').firstMatch(tr.data['content'] as String);
      expect(m, isNotNull);
      final wtPath = m!.group(1)!.trim();
      expect(File('$wtPath/a.txt').readAsStringSync(), 'changed in worktree');
      // 清理
      await Process.run('git', ['worktree', 'remove', '--force', wtPath], workingDirectory: h.dir.path);
      await h.dispose();
    }, timeout: const Timeout(Duration(seconds: 90)));
  });

  group('多模态图片', () {
    test('引擎 submit(images) 写入事件与状态，并传给 provider', () async {
      final h = await EngineHarness.create([const MockTurn(text: '看到了图片')]);
      const img = ImageAttachment(mediaType: 'image/png', base64: 'iVBORw0KGgo=');
      await h.engine.submit('看看这张图', images: [img]);
      final ev = h.events.firstWhere((e) => e.type == EventTypes.userMessage);
      expect((ev.data['images'] as List).single['media_type'], 'image/png');
      final msg = h.engine.state.messages.first;
      expect(msg.blocks.whereType<ImageBlock>().single.base64, 'iVBORw0KGgo=');
      expect(h.provider.lastRequest.messages.first.blocks.whereType<ImageBlock>().length, 1);
      await h.dispose();
    });

    test('三个 provider 的请求体包含图片', () {
      final msg = Message(Role.user, [
        TextBlock('描述'),
        ImageBlock(mediaType: 'image/png', base64: 'QUJD'),
      ]);
      final a = AnthropicProvider.toAnthropicMessages([msg]);
      final aBlocks = a.first['content'] as List;
      expect(aBlocks[1]['type'], 'image');
      expect(aBlocks[1]['source']['media_type'], 'image/png');
      expect(aBlocks[1]['source']['data'], 'QUJD');

      final r = OpenAiResponsesProvider.toInputItems([msg]);
      // Responses 的 input 是条目列表：文本与图片各占一个条目
      expect(r[0]['content'][0]['type'], 'input_text');
      expect(r[1]['content'][0]['type'], 'input_image');
      expect(r[1]['content'][0]['image_url'], 'data:image/png;base64,QUJD');

      final c = OpenAiChatProvider.toChatMessages('', [msg]);
      final cContent = c.first['content'] as List;
      expect(cContent[0], {'type': 'text', 'text': '描述'});
      expect(cContent[1]['type'], 'image_url');
      expect(cContent[1]['image_url']['url'], 'data:image/png;base64,QUJD');
    });

    test('图片协议探测与编码', () async {
      expect(detectImageProtocol({'TERM': 'xterm-kitty'}), ImageProtocol.kitty);
      expect(detectImageProtocol({'TERM_PROGRAM': 'iTerm.app'}), ImageProtocol.iterm2);
      expect(detectImageProtocol({'TERM_PROGRAM': 'WezTerm'}), ImageProtocol.iterm2);
      expect(detectImageProtocol({'TERM': 'xterm-256color'}), ImageProtocol.none);
      final kitty = kittyImageSequence('QUJD' * 2000, columns: 30);
      expect(kitty, contains('\x1b_Ga=T,f=100,c=30,m=1;'));
      expect(kitty, contains('m=0;'));
      expect('\x1b_G'.allMatches(kitty).length, 2); // 8000 字符 base64 分 2 块
      expect(iterm2ImageSequence('QUJD', columns: 10, rows: 5), contains('\x1b]1337;File=inline=1;'));
      expect(encodeImageForTerminal(ImageProtocol.none, 'QUJD'), '');
      expect(mediaTypeForPath('a.PNG'), 'image/png');
      expect(mediaTypeForPath('a.bmp'), '');

      final dir = await Directory.systemTemp.createTemp('1t_img_');
      File('${dir.path}/p.png').writeAsBytesSync([137, 80, 78, 71]);
      final att = await loadImageAttachment(dir.path, 'p.png');
      expect(att.mediaType, 'image/png');
      expect(att.base64, 'iVBORw==');
      expect(() => loadImageAttachment(dir.path, 'missing.png'), throwsA(isA<FileSystemException>()));
      File('${dir.path}/bad.txt').writeAsStringSync('x');
      expect(() => loadImageAttachment(dir.path, 'bad.txt'), throwsA(isA<FormatException>()));
      await dir.delete(recursive: true);
    });
  });

  group('输出风格', () {
    test('发现、解析并注入系统提示词；setOutputStyle 切换', () async {
      final ws = await Directory.systemTemp.createTemp('1t_style_');
      final home = '${ws.path}/home';
      Directory('${ws.path}/.1t-code/output-styles').createSync(recursive: true);
      File('${ws.path}/.1t-code/output-styles/concise.md').writeAsStringSync('回答控制在三句话以内。');
      Directory('${home}/.1t-code/output-styles').createSync(recursive: true);
      File('${home}/.1t-code/output-styles/concise.md').writeAsStringSync('用户级版本');
      final reg = await OutputStyleRegistry.discover(ws.path, home: home);
      expect(reg.names, ['concise']);
      expect(reg.find('concise'), '回答控制在三句话以内。'); // 项目级覆盖用户级
      expect(reg.resolve('concise'), '回答控制在三句话以内。');
      expect(reg.resolve('内联风格文本'), '内联风格文本');
      expect(reg.resolve(null), isNull);

      final styles = OutputStyleRegistry({'concise': '回答控制在三句话以内。'});
      final h = await EngineHarness.create([const MockTurn(text: 'r1'), const MockTurn(text: 'r2')],
          outputStyles: styles, settings: Settings(provider: 'mock', model: 'mock-1', outputStyle: 'concise'));
      await h.engine.submit('one');
      expect(h.provider.lastRequest.system, contains('回答控制在三句话以内。'));
      await h.engine.setOutputStyle(null);
      await h.engine.submit('two');
      expect(h.provider.lastRequest.system, isNot(contains('回答控制在三句话以内。')));
      await h.dispose();
      await ws.delete(recursive: true);
    });
  });

  group('插件管理', () {
    test('list / install / remove，并被 skills 与 commands 发现', () async {
      final tmp = await Directory.systemTemp.createTemp('1t_plugin_');
      final home = '${tmp.path}/home';
      final src = Directory('${tmp.path}/my-plugin')..createSync();
      File('${src.path}/plugin.json').writeAsStringSync('{"name":"my-plugin","version":"1.2.0","description":"测试插件"}');
      Directory('${src.path}/skills/hello').createSync(recursive: true);
      File('${src.path}/skills/hello/SKILL.md').writeAsStringSync('---\nname: plugin-skill\ndescription: 来自插件的 skill\n---\n正文');
      Directory('${src.path}/commands').createSync();
      File('${src.path}/commands/deploy.md').writeAsStringSync('部署 \$ARGUMENTS');
      Directory('${src.path}/agents').createSync();
      File('${src.path}/agents/auditor.md').writeAsStringSync('你是审计子代理');

      expect(await listPlugins(home: home), isEmpty);
      expect(() => installPlugin('${tmp.path}/missing', home: home), throwsA(isA<ConfigError>()));
      final name = await installPlugin(src.path, home: home);
      expect(name, 'my-plugin');
      expect(() => installPlugin(src.path, home: home), throwsA(isA<ConfigError>()));
      expect(await installPlugin(src.path, home: home, force: true), 'my-plugin');

      final list = await listPlugins(home: home);
      expect(list.single.name, 'my-plugin');
      expect(list.single.version, '1.2.0');
      expect(list.single.skills, ['hello']);
      expect(list.single.commands, ['deploy']);
      expect(list.single.agents, ['auditor']);

      final ws = Directory('${tmp.path}/ws')..createSync();
      final skills = await SkillRegistry.discover(ws.path, home: home);
      expect(skills.find('plugin-skill')?.source, 'plugin');
      final commands = await CommandRegistry.discover(ws.path, home: home);
      expect(commands.findCommand('deploy')?.expand('prod'), '部署 prod');
      expect(commands.findAgent('auditor'), isNotNull);

      expect(await removePlugin('my-plugin', home: home), isTrue);
      expect(await removePlugin('my-plugin', home: home), isFalse);
      expect(await listPlugins(home: home), isEmpty);
      await tmp.delete(recursive: true);
    });
  });

  group('并行子代理编排', () {
    test('同一轮多个 Task 并发执行（串行会死锁）', () async {
      final dir = await Directory.systemTemp.createTemp('1t_par_');
      final store = await SessionStore.create(cwd: dir.path, model: 'm', provider: 'p', home: '${dir.path}/h');
      final engine = Engine(EngineOptions(
        cwd: dir.path,
        settings: Settings(provider: 'mock', model: 'm'),
        provider: _ParallelProvider(),
        store: store,
        tools: buildBuiltinRegistry(),
        permissions: PermissionEngine(cwd: dir.path, mode: PermissionMode.bypassPermissions),
      ));
      await engine.start();
      await engine.submit('请并行委派').timeout(const Duration(seconds: 8));
      final results = engine.state.messages
          .where((m) => m.role == Role.tool)
          .expand((m) => m.blocks.whereType<ToolResultBlock>())
          .map((b) => b.content)
          .toList();
      expect(results.length, 2);
      expect(results.any((r) => r.contains('结果-A')), isTrue);
      expect(results.any((r) => r.contains('结果-B')), isTrue);
      expect(engine.state.messages.last.plainText, '全部完成');
      await engine.dispose();
      await dir.delete(recursive: true);
    }, timeout: const Timeout(Duration(seconds: 30)));
  });

  group('MCP Streamable HTTP', () {
    test('initialize / tools/list / tools/call / 会话头 / Bearer 鉴权', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final seenHeaders = <String?>[];
      final seenMethods = <String>[];
      server.listen((req) async {
        if (req.method != 'POST') {
          req.response.statusCode = 405;
          await req.response.close();
          return;
        }
        final body = (jsonDecode(await utf8.decoder.bind(req).join()) as Map).cast<String, dynamic>();
        final id = body['id'];
        final method = body['method'] as String?;
        seenMethods.add(method ?? '');
        seenHeaders.add(req.headers.value('authorization'));
        if (id == null) {
          req.response.statusCode = 202;
          await req.response.close();
          return;
        }
        Map<String, dynamic> result;
        switch (method) {
          case 'initialize':
            req.response.headers.set('mcp-session-id', 'sess-123');
            result = {'protocolVersion': '2024-11-05', 'capabilities': {'tools': {}}};
          case 'tools/list':
            expect(req.headers.value('mcp-session-id'), 'sess-123');
            result = {
              'tools': [
                {
                  'name': 'http_echo',
                  'description': 'HTTP echo',
                  'inputSchema': {
                    'type': 'object',
                    'properties': {
                      'text': {'type': 'string'}
                    },
                    'required': ['text'],
                    'additionalProperties': false,
                  },
                }
              ]
            };
          case 'tools/call':
            final args = (body['params'] as Map)['arguments'] as Map;
            // 第二次调用用 SSE 响应，验证两种响应格式
            if (args['text'] == 'sse') {
              req.response.headers.set('mcp-session-id', 'sess-123');
              req.response.headers.contentType = ContentType('text', 'event-stream', charset: 'utf-8');
              final payload = jsonEncode({
                'jsonrpc': '2.0',
                'id': id,
                'result': {
                  'content': [
                    {'type': 'text', 'text': 'via-sse'}
                  ]
                }
              });
              req.response.write('event: message\ndata: $payload\n\n');
              await req.response.close();
              return;
            }
            result = {
              'content': [
                {'type': 'text', 'text': 'http:${args['text']}'}
              ]
            };
          default:
            result = <String, dynamic>{};
        }
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode({'jsonrpc': '2.0', 'id': id, 'result': result}));
        await req.response.close();
      });
      final cfg = McpServerConfig(
        type: 'http',
        url: 'http://127.0.0.1:${server.port}/mcp',
        authTokenEnv: 'ONE_T_TEST_MCP_TOKEN',
      );
      final client = McpHttpClient(serverName: 'h', config: cfg);
      // authTokenEnv 未设置时不带 Authorization；设置后带 Bearer
      final oldEnv = Platform.environment['ONE_T_TEST_MCP_TOKEN'];
      await client.start();
      expect(client.protocolVersion, '2024-11-05');
      expect(client.isRunning, isTrue);
      final tools = await client.listTools();
      expect(tools.single.name, 'http_echo');
      final call1 = await client.callTool('http_echo', {'text': 'hi'});
      expect(call1.text, 'http:hi');
      expect(call1.isError, isFalse);
      final call2 = await client.callTool('http_echo', {'text': 'sse'});
      expect(call2.text, 'via-sse');
      expect(seenMethods, containsAllInOrder(['initialize', 'notifications/initialized', 'tools/list', 'tools/call', 'tools/call']));
      if (oldEnv == null) {
        expect(seenHeaders.where((h) => h != null), isEmpty);
      }
      await client.stop();

      // 错误的 url 报错；连接失败的服务器由 McpManager 隔离
      final bad = McpHttpClient(serverName: 'bad', config: const McpServerConfig(type: 'http', url: 'ftp://x'));
      expect(() => bad.start(), throwsA(isA<PlatformError>()));
      final manager = await McpManager.connectAll({
        'h': cfg,
        'dead': McpServerConfig(type: 'http', url: 'http://127.0.0.1:1/mcp'),
      }, cwd: Directory.systemTemp.path);
      expect(manager.clients.map((c) => c.serverName), ['h']);
      expect(manager.errors.single, contains('dead'));
      final discovered = await manager.discoverTools();
      expect(discovered.tools.single.spec.name, 'mcp__h__http_echo');
      await manager.close();
      await server.close(force: true);
    }, timeout: const Timeout(Duration(seconds: 60)));
  });

  group('/review 提示词', () {
    test('非 git 目录给出说明；git diff 被包含', () async {
      final plain = await Directory.systemTemp.createTemp('1t_rev_');
      final noGit = await buildReviewPrompt(plain.path);
      expect(noGit, contains('未检测到'));
      await git(['init', '-q'], plain.path);
      await git(['config', 'user.email', 'test@example.com'], plain.path);
      await git(['config', 'user.name', 'test'], plain.path);
      File('${plain.path}/a.dart').writeAsStringSync('void main() {}\n');
      await git(['add', '.'], plain.path);
      await git(['commit', '-q', '-m', 'init'], plain.path);
      File('${plain.path}/a.dart').writeAsStringSync('void main() { print("hi"); }\n');
      final prompt = await buildReviewPrompt(plain.path, focus: '安全性');
      expect(prompt, contains('重点关注：安全性'));
      expect(prompt, contains('+void main() { print("hi"); }'));
      await plain.delete(recursive: true);
    }, timeout: const Timeout(Duration(seconds: 60)));
  });
}
