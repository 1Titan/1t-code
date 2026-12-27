import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:one_t_code/one_t_code.dart';
import 'package:test/test.dart';

class _Capture {
  final StreamController<List<int>> c = StreamController<List<int>>();
  late final IOSink sink = IOSink(c.sink);
  late final Future<String> text;
  _Capture() {
    text = c.stream.transform(utf8.decoder).join();
  }

  Future<String> finish() async {
    await sink.flush();
    await sink.close();
    await c.close();
    return text;
  }
}

void main() {
  group('本地凭据存储', () {
    test('save / get / remove 与文件内容', () async {
      final tmp = await Directory.systemTemp.createTemp('1t_cred_');
      final store = CredentialStore(home: tmp.path);
      expect(store.get('ANTHROPIC_API_KEY'), isNull);
      store.save('ANTHROPIC_API_KEY', 'sk-ant-abc');
      store.save('OPENAI_API_KEY', 'sk-openai-xyz');
      expect(store.get('ANTHROPIC_API_KEY'), 'sk-ant-abc');
      expect(store.has('OPENAI_API_KEY'), isTrue);
      final file = File('${tmp.path}/.1t-code/credentials.json');
      expect(file.existsSync(), isTrue);
      expect((jsonDecode(file.readAsStringSync()) as Map)['ANTHROPIC_API_KEY'], 'sk-ant-abc');
      store.remove('ANTHROPIC_API_KEY');
      expect(store.get('ANTHROPIC_API_KEY'), isNull);
      expect(store.get('OPENAI_API_KEY'), 'sk-openai-xyz');
      // 损坏文件按空处理
      file.writeAsStringSync('{broken');
      expect(store.get('OPENAI_API_KEY'), isNull);
      await tmp.delete(recursive: true);
    });
  });

  group('首次运行配置向导', () {
    late Directory tmp;
    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('1t_onboard_');
    });
    tearDown(() async {
      try {
        await tmp.delete(recursive: true);
      } on FileSystemException {
        // ignore
      }
    });

    Future<({Settings? settings, String out})> run(List<String?> inputs, {String? reason}) async {
      final cap = _Capture();
      var i = 0;
      final s = await runSetupWizard(
        cwd: tmp.path,
        reason: reason,
        readLine: () => i < inputs.length ? inputs[i++] : null,
        out: cap.sink,
        userHome: tmp.path,
      );
      final out = await cap.finish();
      return (settings: s, out: out);
    }

    test('选择 Anthropic：写 settings 与 credentials，默认模型生效', () async {
      final r = await run(['1', '', 'sk-ant-test-key-123456'], reason: '未找到 ANTHROPIC_API_KEY');
      expect(r.out, contains('欢迎使用 1t-code'));
      expect(r.out, contains('未找到 ANTHROPIC_API_KEY'));
      expect(r.settings, isNotNull);
      expect(r.settings!.provider, 'anthropic');
      expect(r.settings!.model, 'claude-sonnet-4-5');
      final settingsJson =
          jsonDecode(File('${tmp.path}/.1t-code/settings.json').readAsStringSync()) as Map<String, dynamic>;
      expect(settingsJson['provider'], 'anthropic');
      expect(settingsJson['providers']['anthropic']['apiKeyEnv'], 'ANTHROPIC_API_KEY');
      final creds = CredentialStore(home: tmp.path);
      expect(creds.get('ANTHROPIC_API_KEY'), 'sk-ant-test-key-123456');
      expect(r.out, contains('已保存到'));
      expect(r.out, isNot(contains('sk-ant-test-key-123456'))); // 输出中不打印完整密钥
    });

    test('选择 OpenAI 并自定义模型名', () async {
      final r = await run(['2', 'gpt-5-mini', 'sk-openai-key-0001']);
      expect(r.settings!.provider, 'openai');
      expect(r.settings!.model, 'gpt-5-mini');
      expect(CredentialStore(home: tmp.path).get('OPENAI_API_KEY'), 'sk-openai-key-0001');
    });

    test('选择 OpenAI 兼容端点：保存 baseUrl 与模型，跳过 Key 也可完成', () async {
      final r = await run(['3', 'http://localhost:11434/v1', 'qwen3-coder', '']);
      expect(r.settings, isNotNull);
      expect(r.settings!.provider, 'openai-compatible');
      expect(r.settings!.model, 'qwen3-coder');
      expect(r.settings!.providerConfig.baseUrl, 'http://localhost:11434/v1');
      expect(r.settings!.providerConfig.defaultModel, 'qwen3-coder');
      expect(CredentialStore(home: tmp.path).get('ONE_T_API_KEY'), isNull);
      expect(r.out, contains('已跳过 API Key'));
      // 缺少 baseUrl 或模型名时取消
      final noBase = await run(['3', '']);
      expect(noBase.settings, isNull);
      final noModel = await run(['3', 'http://localhost:11434/v1', '']);
      expect(noModel.settings, isNull);
    });

    test('Mock 演示模式无需密钥；直接回车取消；无效选择取消', () async {
      final mock = await run(['4']);
      expect(mock.settings!.provider, 'mock');
      expect(mock.settings!.model, 'mock-1');
      final cancelled = await run(['']);
      expect(cancelled.settings, isNull);
      expect(cancelled.out, contains('欢迎使用'));
      final invalid = await run(['9']);
      expect(invalid.settings, isNull);
      expect(invalid.out, contains('无效选择'));
    });

    test('长原因文本在引导框内自动折行，边框对齐不溢出；选项顺序为 1-4', () async {
      final longReason = 'API Key 无效或未设置：未找到 ANTHROPIC_API_KEY（或 ONE_T_API_KEY）（运行 /config 检查 provider 配置）';
      final r = await run([''], reason: longReason);
      expect(r.settings, isNull);
      final lines = r.out.split('\n');
      final boxLines = lines.where((l) => l.startsWith('╭') || l.startsWith('│') || l.startsWith('╰')).toList();
      expect(boxLines.length, greaterThan(4));
      for (final l in boxLines) {
        expect(displayWidth(l), 60, reason: l);
      }
      // 长文本完整保留（折到多行）
      final joined = boxLines.join();
      expect(joined.replaceAll('│', '').replaceAll(' ', ''), contains('ANTHROPIC_API_KEY'));
      // 选项顺序 1 / 2 / 3 / 4
      final i1 = r.out.indexOf('1) Anthropic');
      final i2 = r.out.indexOf('2) OpenAI');
      final i3 = r.out.indexOf('3) 兼容端点');
      final i4 = r.out.indexOf('4) Mock');
      expect(i1, greaterThanOrEqualTo(0));
      expect(i2, greaterThan(i1));
      expect(i3, greaterThan(i2));
      expect(i4, greaterThan(i3));
    });

    test('已有用户配置时合并写入，不丢失其他字段', () async {
      Directory('${tmp.path}/.1t-code').createSync(recursive: true);
      File('${tmp.path}/.1t-code/settings.json').writeAsStringSync('{"theme":"noColor","permissions":{"deny":["Bash(rm *)"]}}');
      final r = await run(['4']);
      expect(r.settings!.provider, 'mock');
      final saved = jsonDecode(File('${tmp.path}/.1t-code/settings.json').readAsStringSync()) as Map<String, dynamic>;
      expect(saved['theme'], 'noColor');
      expect(saved['permissions']['deny'], ['Bash(rm *)']);
      expect(saved['provider'], 'mock');
    });
  });

  test('EchoMockProvider 回显用户消息并给出演示说明', () async {
    final p = EchoMockProvider();
    final events = await p
        .stream(ModelRequest(model: 'mock-1', system: '', messages: [Message.user('你好 1t')], tools: const []))
        .toList();
    final text = events.whereType<TextDelta>().map((e) => e.text).join();
    expect(text, contains('Mock 演示模式'));
    expect(text, contains('收到：你好 1t'));
    expect(events.whereType<UsageEvent>(), isNotEmpty);
    expect(events.last, isA<DoneEvent>());
    expect(createProvider(type: 'mock'), isA<EchoMockProvider>());
  });
}
