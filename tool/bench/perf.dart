import 'dart:convert';
import 'dart:io';

import 'package:one_t_code/one_t_code.dart';

String _ms(Stopwatch sw, int iterations) => '${(sw.elapsedMicroseconds / 1000 / iterations).toStringAsFixed(3)} ms';

Future<void> main() async {
  stdout.writeln('1t-code 性能基准（${Platform.operatingSystem} ${Platform.version.split(' ').first}，${DateTime.now().toIso8601String()}）\n');

  // 1. 启动耗时：编译后的二进制（若存在）
  final exe = File('build/${Platform.isWindows ? '1t.exe' : '1t'}');
  if (exe.existsSync()) {
    final sw = Stopwatch()..start();
    const n = 5;
    for (var i = 0; i < n; i++) {
      await Process.run(exe.absolute.path, ['--version'], runInShell: false);
    }
    sw.stop();
    stdout.writeln('- 二进制冷启动 `1t --version`（${exe.path}）：${_ms(sw, n)}');
  } else {
    stdout.writeln('- 二进制冷启动：跳过（未找到 build/1t，先运行 dart compile exe）');
  }

  // 2. Transcript 渲染 1000 条消息
  final model = TranscriptModel();
  for (var i = 0; i < 250; i++) {
    model.apply(AgentEvent(i * 4 + 1, EventTypes.userMessage, {'text': '请帮我检查第 $i 个模块的登录限流逻辑是否正确，并给出修改建议'}));
    model.apply(AgentEvent(i * 4 + 2, EventTypes.assistantDelta, {'text': '我先读取相关代码：\n```dart\nclass RateLimiter { bool allow() => true; }\n```\n然后修复问题。'}));
    model.apply(AgentEvent(i * 4 + 3, EventTypes.toolCall, {'id': 't$i', 'name': 'Read', 'input': {'file_path': 'lib/module_$i.dart'}}));
    model.apply(AgentEvent(i * 4 + 4, EventTypes.toolResult, {'id': 't$i', 'name': 'Read', 'content': 'line ' * 40, 'isError': false, 'durationMs': 3}));
  }
  var sw = Stopwatch()..start();
  const renderIters = 20;
  int lineCount = 0;
  for (var i = 0; i < renderIters; i++) {
    lineCount = model.renderLines(100, Theme.dark).length;
  }
  sw.stop();
  stdout.writeln('- Transcript 渲染（1000 条事件 → $lineCount 行，宽 100）：${_ms(sw, renderIters)} / 次');

  // 3. FrameRenderer 120x40 一帧
  final screen = Screen(cols: 120, rows: 40);
  for (var r = 0; r < 40; r++) {
    screen.put(r, 0, '第 $r 行 ' * 10);
  }
  final renderer = FrameRenderer();
  renderer.render(screen, forceFull: true); // 预热
  sw = Stopwatch()..start();
  const frameIters = 500;
  for (var i = 0; i < frameIters; i++) {
    screen.put(0, 0, 'frame $i');
    renderer.render(screen);
  }
  sw.stop();
  stdout.writeln('- FrameRenderer 单行变化整帧 diff（120×40）：${_ms(sw, frameIters)} / 帧');

  // 4. 事件重放 10,000 条
  final events = <AgentEvent>[];
  for (var i = 0; i < 2500; i++) {
    events.add(AgentEvent(i * 4 + 1, EventTypes.userMessage, {'text': '消息 $i'}));
    events.add(AgentEvent(i * 4 + 2, EventTypes.assistantDelta, {'text': '回答'}));
    events.add(AgentEvent(i * 4 + 3, EventTypes.assistantMessage, {'blocks': [{'type': 'text', 'text': '回答内容 $i'}]}));
    events.add(AgentEvent(i * 4 + 4, EventTypes.turnCompleted, {'usage': {'input_tokens': 10, 'output_tokens': 5}, 'cost': 0.0001}));
  }
  sw = Stopwatch()..start();
  const seed = SessionState(sessionId: 's', cwd: '/', model: 'm', providerName: 'p');
  final replayed = replayEvents(seed, events);
  sw.stop();
  stdout.writeln('- 事件重放 ${events.length} 条 → ${replayed.messages.length} 条消息：${(sw.elapsedMicroseconds / 1000).toStringAsFixed(1)} ms');

  // 5. JSONL 加载 2000 条事件
  final tmp = await Directory.systemTemp.createTemp('1t_perf_');
  final store = await SessionStore.create(cwd: tmp.path, model: 'm', provider: 'p', home: '${tmp.path}/h');
  for (var i = 0; i < 500; i++) {
    await store.append(AgentEvent.draft(EventTypes.userMessage, {'text': '消息 $i'}));
    await store.append(AgentEvent.draft(EventTypes.assistantMessage, {'blocks': [{'type': 'text', 'text': '回复 $i'}]}));
    await store.append(AgentEvent.draft(EventTypes.toolResult, {'id': 't$i', 'content': 'x' * 100}));
    await store.append(AgentEvent.draft(EventTypes.turnCompleted, {'usage': {}, 'cost': 0}));
  }
  sw = Stopwatch()..start();
  final loaded = await store.loadEvents();
  sw.stop();
  stdout.writeln('- 会话 JSONL 加载 ${loaded.length} 条事件：${(sw.elapsedMicroseconds / 1000).toStringAsFixed(1)} ms');

  // 6. 权限评估 10,000 次
  final perm = PermissionEngine(cwd: tmp.path, rules: [
    PermissionRule.parse('Bash(git *)', 'allow'),
    PermissionRule.parse('Bash(rm -rf *)', 'deny'),
  ]);
  const bash = ToolSpec(name: 'Bash', description: '', inputSchema: {}, risk: Risk.exec);
  sw = Stopwatch()..start();
  const permIters = 10000;
  for (var i = 0; i < permIters; i++) {
    perm.evaluate(bash, {'command': i.isEven ? 'git status' : 'rm -rf /'});
  }
  sw.stop();
  stdout.writeln('- 权限评估（含规则匹配与危险命令检测）：${_ms(sw, permIters)} / 次');

  // 7. 文本处理：100KB 中文 token 估算、宽度/截断、索引
  final zh = '中文内容测试abcd ' * 5000; // 约 100KB
  sw = Stopwatch()..start();
  final t = estimateTokens(zh);
  sw.stop();
  stdout.writeln('- estimateTokens（${(utf8.encode(zh).length / 1024).toStringAsFixed(0)}KB 中英混合，结果 $t）：${_ms(sw, 1)}');

  sw = Stopwatch()..start();
  for (var i = 0; i < 1000; i++) {
    truncateToWidth(zh, 80);
    wrapToWidth(zh.substring(0, 200), 60);
  }
  sw.stop();
  stdout.writeln('- displayWidth/truncate/wrap（1000 行中英混合）：${_ms(sw, 1).replaceAll(' ms', ' ms 总计')}');

  sw = Stopwatch()..start();
  final tokens = SearchIndex.tokenize(zh);
  sw.stop();
  stdout.writeln('- SearchIndex.tokenize（约 100KB，${tokens.length} 个唯一 token）：${_ms(sw, 1)}');

  // 8. 工具：Glob/Grep 扫描 1000 个文件
  final many = Directory('${tmp.path}/many')..createSync();
  for (var i = 0; i < 1000; i++) {
    File('${many.path}/f$i.dart').writeAsStringSync('class C$i { int value = $i; }\n' * 5);
  }
  final reg = buildBuiltinRegistry();
  final ctx = ToolContext(cwd: many.path, cancel: CancelToken());
  sw = Stopwatch()..start();
  final g = await reg['Glob']!.execute({'pattern': '**/*.dart'}, ctx);
  sw.stop();
  stdout.writeln('- Glob 扫描 1000 个文件（命中 ${g.metadata['count']}）：${(sw.elapsedMicroseconds / 1000).toStringAsFixed(1)} ms');
  sw = Stopwatch()..start();
  final gr = await reg['Grep']!.execute({'pattern': 'value = 999'}, ctx);
  sw.stop();
  stdout.writeln('- Grep 扫描 1000 个文件（匹配 ${gr.metadata['count']}）：${(sw.elapsedMicroseconds / 1000).toStringAsFixed(1)} ms');

  try {
    await tmp.delete(recursive: true);
  } on FileSystemException {
    // 忽略清理失败
  }
}
