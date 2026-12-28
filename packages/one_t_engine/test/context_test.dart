import 'dart:io';

import 'package:one_t_engine/one_t_engine.dart';
import 'package:test/test.dart';

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('1t_ctx_');
  });
  tearDown(() async {
    try {
      await tmp.delete(recursive: true);
    } on FileSystemException {
      // ignore
    }
  });

  test('记忆文件分层：用户 ~/.1t-code/1t.md → 项目外层 → 项目内层 → 本地覆盖', () async {
    final home = Directory('${tmp.path}/home')..createSync();
    Directory('${home.path}/.1t-code').createSync();
    File('${home.path}/.1t-code/1t.md').writeAsStringSync('user memory');
    final ws = Directory('${tmp.path}/repo/packages/app')..createSync(recursive: true);
    File('${tmp.path}/repo/AGENTS.md').writeAsStringSync('root agents');
    File('${tmp.path}/repo/packages/app/CLAUDE.md').writeAsStringSync('app claude');
    File('${tmp.path}/repo/packages/app/AGENTS.local.md').writeAsStringSync('local override');
    final files = await loadMemoryFiles(ws.path, dataHomeOverride: '${home.path}/.1t-code', home: home.path);
    final contents = files.map((f) => f.content).toList();
    expect(contents, ['user memory', 'root agents', 'app claude', 'local override']);
  });

  test('只读取 ~/.1t-code/1t.md（旧的 ~/.1t 不再读取）；项目 1t.md 也会被加载', () async {
    final home = Directory('${tmp.path}/home')..createSync();
    Directory('${home.path}/.1t').createSync();
    File('${home.path}/.1t/1t.md').writeAsStringSync('legacy memory');
    final ws = Directory('${tmp.path}/ws')..createSync();
    File('${ws.path}/1t.md').writeAsStringSync('project 1t');
    var files = await loadMemoryFiles(ws.path, dataHomeOverride: '${home.path}/.1t-code', home: home.path);
    expect(files.map((f) => f.content).toList(), ['project 1t']);
    Directory('${home.path}/.1t-code').createSync();
    File('${home.path}/.1t-code/1t.md').writeAsStringSync('new memory');
    files = await loadMemoryFiles(ws.path, dataHomeOverride: '${home.path}/.1t-code', home: home.path);
    expect(files.map((f) => f.content).toList(), ['new memory', 'project 1t']);
  });

  test('loadProjectInstructionFiles 实时读取 CLAUDE.md / AGENTS.md / 1t.md', () async {
    final ws = Directory('${tmp.path}/proj')..createSync();
    File('${ws.path}/CLAUDE.md').writeAsStringSync('claude rules');
    File('${ws.path}/AGENTS.md').writeAsStringSync('  ');
    File('${ws.path}/1t.md').writeAsStringSync('one-t rules');
    var files = await loadProjectInstructionFiles(ws.path);
    expect(files.map((f) => f.content).toList(), ['claude rules', 'one-t rules']);
    expect(files.first.path, endsWith('CLAUDE.md'));
    // 修改、新增、删除后再次读取立即反映
    File('${ws.path}/CLAUDE.md').writeAsStringSync('claude v2');
    File('${ws.path}/AGENTS.md').writeAsStringSync('agents rules');
    File('${ws.path}/1t.md').deleteSync();
    files = await loadProjectInstructionFiles(ws.path);
    expect(files.map((f) => f.content).toList(), ['claude v2', 'agents rules']);
  });

  test('不存在的目录不报错；空文件被跳过', () async {
    final home = Directory('${tmp.path}/home')..createSync();
    Directory('${home.path}/.1t-code').createSync();
    File('${home.path}/.1t-code/1t.md').writeAsStringSync('   \n');
    final files = await loadMemoryFiles('${tmp.path}/does/not/exist', home: home.path);
    expect(files, isEmpty);
  });

  test('系统提示词包含环境、模式、记忆与 skills 索引', () {
    final prompt = buildSystemPrompt(PromptInput(
      cwd: '/work/proj',
      mode: PermissionMode.plan,
      memoryFiles: const [MemoryFile('/work/proj/AGENTS.md', '用 Dart 写')],
      skills: const [(name: 'demo', description: '演示 skill', source: 'project')],
    ));
    expect(prompt, contains('/work/proj'));
    expect(prompt, contains('plan 模式'));
    expect(prompt, contains('用 Dart 写'));
    expect(prompt, contains('demo: 演示 skill'));
    expect(prompt, contains('Skill'));
    expect(prompt, contains('untrusted_external_content'));
  });

  test('token 估算：ASCII 与 CJK 分别计价', () {
    expect(estimateTokens('a' * 400), 100);
    expect(estimateTokens('中' * 100), 100);
    expect(estimateTokens(''), 0);
    final msgs = [Message.user('hello'), Message(Role.tool, [ToolResultBlock(toolUseId: 'x', content: 'a' * 400)])];
    expect(estimateContextTokens(system: '', messages: msgs, tools: const []), greaterThan(100));
  });

  test('微压缩只截断较早的大段工具输出，保留最近消息', () {
    final messages = <Message>[
      Message(Role.assistant, [ToolUseBlock(id: 'a', name: 'Read', input: {})]),
      Message(Role.tool, [ToolResultBlock(toolUseId: 'a', content: 'x' * 5000)]),
      for (var i = 0; i < 6; i++) Message.user('m$i'),
    ];
    final out = microCompactMessages(messages, keepRecent: 6, maxToolResultChars: 100);
    final oldResult = out[1].blocks.single as ToolResultBlock;
    expect(oldResult.content.length, lessThan(300));
    expect(oldResult.content, contains('旧工具输出已压缩'));
    expect(out.length, messages.length);
    // 未超过阈值时原样返回
    final small = <Message>[
      Message(Role.tool, [ToolResultBlock(toolUseId: 'a', content: 'short')]),
      for (var i = 0; i < 6; i++) Message.user('m$i'),
    ];
    expect((microCompactMessages(small)[0].blocks.single as ToolResultBlock).content, 'short');
  });

  test('摘要压缩：调用 summarize 并保留最近消息', () async {
    final messages = [for (var i = 0; i < 10; i++) Message.user('message $i')];
    String? capturedPrompt;
    final res = await summarizeMessages(
      messages: messages,
      keepRecent: 3,
      summarize: (prompt) async {
        capturedPrompt = prompt;
        return 'SUMMARY';
      },
    );
    expect(capturedPrompt, contains('message 0'));
    expect(capturedPrompt, isNot(contains('message 9')));
    expect(res.keepFrom, 7);
    expect(res.messages.length, 4);
    expect(res.messages.first.plainText, contains('SUMMARY'));
    expect(res.messages.last.plainText, 'message 9');
  });

  test('摘要压缩：消息过短时不调用 summarize', () async {
    var called = false;
    final res = await summarizeMessages(
      messages: [Message.user('a')],
      keepRecent: 4,
      summarize: (p) async {
        called = true;
        return 'x';
      },
    );
    expect(called, isFalse);
    expect(res.messages.length, 1);
  });

  group('Settings 分层加载', () {
    test('用户 → 项目 → 本地 合并，规则按来源标记', () async {
      final home = Directory('${tmp.path}/home')..createSync();
      Directory('${home.path}/.1t-code').createSync();
      File('${home.path}/.1t-code/settings.json').writeAsStringSync('''
{
  "provider": "openai",
  "model": "gpt-5",
  "permissions": {"allow": ["Read"], "deny": ["Bash(rm *)"]},
  "providers": {
    "openai": {"type": "openai", "baseUrl": "https://api.example.com/v1"},
    "local": {"type": "openai-compatible", "baseUrl": "http://localhost:11434/v1", "defaultModel": "qwen"}
  },
  "hooks": {"PreToolUse": [{"command": "echo a"}]}
}
''');
      final ws = Directory('${tmp.path}/ws')..createSync();
      Directory('${ws.path}/.1t-code').createSync();
      File('${ws.path}/.1t-code/settings.json').writeAsStringSync('''
{
  "model": "gpt-5-codex",
  "permissions": {"allow": ["Bash(git status*)"], "ask": ["Write"]},
  "hooks": {"PreToolUse": [{"command": "echo b"}], "Stop": [{"command": "echo stop"}]}
}
''');
      File('${ws.path}/.1t-code/settings.local.json').writeAsStringSync('{"sandbox": false, "maxTurns": 7}');

      final s = await Settings.load(ws.path, home: home.path);
      expect(s.provider, 'openai');
      expect(s.model, 'gpt-5-codex');
      expect(s.effectiveModel, 'gpt-5-codex');
      expect(s.providerConfig.baseUrl, 'https://api.example.com/v1');
      expect(s.providers['local']!.baseUrl, 'http://localhost:11434/v1');
      expect(s.sandbox, false);
      expect(s.maxTurns, 7);
      expect(s.rules.map((r) => '${r.source}:${r.action.name}:${r.tool}:${r.targetPattern}').toList(), [
        'user:allow:Read:null',
        'user:deny:Bash:rm *',
        'project:allow:Bash:git status*',
        'project:ask:Write:null',
      ]);
      expect(s.hooksFor('PreToolUse').map((h) => h.command), ['echo a', 'echo b']);
      expect(s.hooksFor('Stop').single.command, 'echo stop');
      expect(s.loadedFrom.length, 3);
    });

    test('非法 JSON 抛 ConfigError；未知字段告警但不失败', () async {
      final home = Directory('${tmp.path}/home')..createSync();
      Directory('${home.path}/.1t-code').createSync();
      File('${home.path}/.1t-code/settings.json').writeAsStringSync('{not json');
      await expectLater(Settings.load(tmp.path, home: home.path), throwsA(isA<ConfigError>()));

      File('${home.path}/.1t-code/settings.json').writeAsStringSync('{"unknownField": 1, "model": "m"}');
      final s = await Settings.load(tmp.path, home: home.path);
      expect(s.model, 'm');
    });

    test('persistRuleToProject 追加规则并去重', () async {
      final ws = Directory('${tmp.path}/ws2')..createSync();
      await Settings.persistRuleToProject(ws.path, 'Bash', 'git *');
      await Settings.persistRuleToProject(ws.path, 'Bash', 'git *');
      await Settings.persistRuleToProject(ws.path, 'Write', null);
      final s = await Settings.load(ws.path, home: '${tmp.path}/nohome');
      final allow = s.rules.where((r) => r.action == DecisionKind.allow).map((r) => r.tool).toList();
      expect(allow.where((t) => t == 'Bash').length, 1);
      expect(allow, contains('Write'));
    });

    test('provider 合并保留未覆盖字段', () {
      final a = ProviderConfig.fromJson({'type': 'openai', 'baseUrl': 'u1', 'apiKeyEnv': 'K1'});
      final b = ProviderConfig.fromJson({'type': 'openai', 'defaultModel': 'm2'});
      final merged = a.merge(b);
      expect(merged.baseUrl, 'u1');
      expect(merged.apiKeyEnv, 'K1');
      expect(merged.defaultModel, 'm2');
    });
  });

  group('扩展发现', () {
    test('skills 发现与 frontmatter 解析', () async {
      final ws = Directory('${tmp.path}/ws')..createSync();
      final home = Directory('${tmp.path}/home')..createSync();
      Directory('${ws.path}/.agent/skills/alpha').createSync(recursive: true);
      File('${ws.path}/.agent/skills/alpha/SKILL.md')
          .writeAsStringSync('---\nname: alpha\ndescription: "Alpha 技能"\n---\n正文 A');
      Directory('${home.path}/.1t-code/skills/beta').createSync(recursive: true);
      File('${home.path}/.1t-code/skills/beta/SKILL.md').writeAsStringSync('# 没有 frontmatter\n正文 B');
      final reg = await SkillRegistry.discover(ws.path, home: home.path);
      expect(reg.all.map((s) => s.name).toList(), ['alpha', 'beta']);
      expect(reg.find('alpha')!.description, 'Alpha 技能');
      expect(reg.find('alpha')!.body, '正文 A');
      expect(reg.find('beta')!.body, contains('正文 B'));
    });

    test('自定义命令与子代理定义', () async {
      final ws = Directory('${tmp.path}/ws')..createSync();
      final home = Directory('${tmp.path}/home')..createSync();
      Directory('${ws.path}/.1t-code/commands').createSync(recursive: true);
      File('${ws.path}/.1t-code/commands/review.md')
          .writeAsStringSync('---\ndescription: 代码评审\n---\n请评审 \$1，重点：\$ARGUMENTS');
      Directory('${home.path}/.1t-code/agents').createSync(recursive: true);
      File('${home.path}/.1t-code/agents/researcher.md')
          .writeAsStringSync('---\nname: researcher\ndescription: 调研\ntools: Read, Grep, Glob\nmodel: fast\n---\n你是调研子代理');
      final reg = await CommandRegistry.discover(ws.path, home: home.path);
      final cmd = reg.findCommand('review')!;
      expect(cmd.expand('src/a.dart 安全性'), '请评审 src/a.dart，重点：src/a.dart 安全性');
      final agent = reg.findAgent('researcher')!;
      expect(agent.tools, ['Read', 'Grep', 'Glob']);
      expect(agent.model, 'fast');
      expect(agent.systemPrompt, '你是调研子代理');
    });

    test('HookRunner：通过返回 pass，非零退出不阻断，block 决策阻断', () async {
      final ws = Directory('${tmp.path}/ws')..createSync();
      final fixture = File('test/fixtures/hook_block.dart').absolute.path.replaceAll('/', Platform.pathSeparator);
      final s = Settings(
        hooks: {
          'PreToolUse': [HookConfig(command: '${Platform.resolvedExecutable} "$fixture"', timeoutMs: 20000)],
          'Stop': [HookConfig(command: Platform.isWindows ? 'exit /b 0' : 'exit 0')],
        },
      );
      final runner = HookRunner(s, ws.path);
      final blocked = await runner.run('PreToolUse', {'tool_name': 'Bash'});
      expect(blocked.blocked, isTrue);
      expect(blocked.reason, contains('blocked by test hook'));
      final pass = await runner.run('Stop', {});
      expect(pass.blocked, isFalse);
      final none = await runner.run('Unknown', {});
      expect(none.blocked, isFalse);
    }, timeout: const Timeout(Duration(seconds: 60)));

    test('解析 frontmatter 边界情况', () {
      final r = parseFrontmatter('no frontmatter');
      expect(r.frontmatter, isEmpty);
      expect(r.body, 'no frontmatter');
      final r2 = parseFrontmatter("---\nname: 'q'\ndescription: d\n---\nbody\nmore");
      expect(r2.frontmatter['name'], 'q');
      expect(r2.body, 'body\nmore');
    });
  });

  test('Sandbox.detect 返回平台信息且 wrap 不崩溃', () async {
    final info = await Sandbox.detect();
    expect(info.platform, isNotEmpty);
    expect(info.summary, isNotEmpty);
    final wrapped = info.wrap(['echo', 'hi'], tmp.path);
    expect(wrapped, isNotEmpty);
    if (!info.available) {
      expect(wrapped, ['echo', 'hi']);
      expect(info.degradedReason, isNotNull);
    }
  });
}
