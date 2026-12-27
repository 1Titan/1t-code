import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:one_t_code/one_t_code.dart';
import 'package:test/test.dart';

class SinkCapture {
  final StreamController<List<int>> controller = StreamController<List<int>>();
  late final IOSink sink = IOSink(controller.sink);
  late final Future<String> text;

  SinkCapture() {
    text = controller.stream.transform(utf8.decoder).join();
  }

  Future<String> finish() async {
    await sink.flush();
    await sink.close();
    await controller.close();
    return text;
  }
}

void main() {
  // 隔离数据目录：extras 里的 runPlainRepl / runHeadless 测试不应写入用户真实的 ~/.1t-code
  late Directory dataHome;
  setUp(() async {
    dataHome = await Directory.systemTemp.createTemp('1t_extras_home_');
    setDataHomeOverride(dataHome.path);
  });
  tearDown(() async {
    setDataHomeOverride(null);
    try {
      await dataHome.delete(recursive: true);
    } on FileSystemException {
      // ignore
    }
  });

  group('自更新', () {
    test('版本比较', () {
      expect(compareVersions('0.2.0', '0.1.0'), greaterThan(0));
      expect(compareVersions('v1.0.0', '1.0.0'), 0);
      expect(compareVersions('1.0.0', '1.0.1'), lessThan(0));
      expect(compareVersions('1.2', '1.2.0'), 0);
      expect(compareVersions('2.0.0-beta', '1.9.9'), greaterThan(0));
      expect(compareVersions('1.10.0', '1.9.0'), greaterThan(0));
    });

    test('检查、校验失败与安装替换', () async {
      final dir = await Directory.systemTemp.createTemp('1t_upd_');
      final payload = utf8.encode('NEW-BINARY-CONTENT-${'x' * 64}');
      final goodSha = sha256Hex(payload);
      var advertisedSha = goodSha;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        final base = 'http://127.0.0.1:${server.port}';
        if (req.uri.path == '/manifest.json') {
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode({
            'version': '9.9.9',
            'url': '$base/pkg.bin',
            'sha256': advertisedSha,
            'notes': '测试更新说明',
          }));
        } else if (req.uri.path == '/pkg.bin') {
          req.response.add(payload);
        } else {
          req.response.statusCode = 404;
        }
        await req.response.close();
      });
      final manifestUrl = 'http://127.0.0.1:${server.port}/manifest.json';
      final exe = '${dir.path}${Platform.pathSeparator}1t_test_bin';
      File(exe).writeAsStringSync('OLD');

      final check = await runUpdate(currentVersion: '0.1.0', manifestUrl: manifestUrl, currentExe: exe, apply: false);
      expect(check.exitCode, 0);
      expect(check.message, contains('发现新版本 9.9.9'));
      expect(check.message, contains('测试更新说明'));
      expect(File(exe).readAsStringSync(), 'OLD'); // 未 apply 不修改

      final same = await runUpdate(currentVersion: '9.9.9', manifestUrl: manifestUrl, currentExe: exe, apply: false);
      expect(same.message, contains('已是最新版本'));

      advertisedSha = '0' * 64;
      final bad = await runUpdate(currentVersion: '0.1.0', manifestUrl: manifestUrl, currentExe: exe, apply: true);
      expect(bad.exitCode, 1);
      expect(bad.message, contains('校验失败'));
      expect(File(exe).readAsStringSync(), 'OLD');

      advertisedSha = goodSha;
      final applied = await runUpdate(currentVersion: '0.1.0', manifestUrl: manifestUrl, currentExe: exe, apply: true);
      expect(applied.exitCode, 0, reason: applied.message);
      expect(applied.message, contains('已更新'));
      final current = Platform.isWindows ? File('$exe.old') : File(exe);
      // Windows：旧文件被重命名为 .old，新文件在 exe 路径
      expect(File(exe).readAsBytesSync(), payload);
      if (Platform.isWindows) expect(current.readAsStringSync(), 'OLD');

      final missing = await runUpdate(currentVersion: '0.1.0', manifestUrl: 'http://127.0.0.1:1/m.json', currentExe: exe);
      expect(missing.exitCode, 1);
      await server.close(force: true);
      await dir.delete(recursive: true);
    }, timeout: const Timeout(Duration(seconds: 60)));
  });

  group('键位配置', () {
    test('默认键位匹配', () {
      expect(matchesSpec(const KeyEvent(KeyType.enter, alt: true), 'alt+enter'), isTrue);
      expect(matchesSpec(const KeyEvent(KeyType.enter), 'alt+enter'), isFalse);
      expect(matchesSpec(const KeyEvent(KeyType.shiftTab), 'shift+tab'), isTrue);
      expect(matchesSpec(const KeyEvent(KeyType.tab), 'shift+tab'), isFalse);
      expect(matchesSpec(const KeyEvent(KeyType.ctrlO), 'ctrl+o'), isTrue);
      expect(matchesSpec(const KeyEvent(KeyType.ctrlZ), 'ctrl+z'), isTrue);
      expect(matchesSpec(const KeyEvent(KeyType.escape), 'esc'), isTrue);
      expect(matchesSpec(const KeyEvent(KeyType.pageUp), 'pageup'), isTrue);
      expect(matchesSpec(const KeyEvent(KeyType.char, text: 'x'), 'x'), isTrue);
      expect(matchesSpec(const KeyEvent(KeyType.char, text: 'x'), 'y'), isFalse);
      final d = KeyBindings.defaultsOnly();
      expect(d.matches(const KeyEvent(KeyType.ctrlZ), 'undo'), isTrue);
      expect(d.matches(const KeyEvent(KeyType.escape), 'interrupt'), isTrue);
      expect(d.matches(const KeyEvent(KeyType.enter, alt: true), 'newline'), isTrue);
      expect(matchesSpec(const KeyEvent(KeyType.char, text: 'a'), 'ctrl+'), isFalse);
    });

    test('分层加载覆盖动作', () async {
      final tmp = await Directory.systemTemp.createTemp('1t_keys_');
      final home = '${tmp.path}/home';
      Directory('$home/.1t-code').createSync(recursive: true);
      File('$home/.1t-code/keybindings.json')
          .writeAsStringSync('{"newline": "ctrl+j", "expand_tools": ["ctrl+o", "f1"]}');
      final ws = Directory('${tmp.path}/ws')..createSync();
      Directory('${ws.path}/.1t-code').createSync();
      File('${ws.path}/.1t-code/keybindings.json').writeAsStringSync('{"expand_tools": "ctrl+e"}');
      final kb = await KeyBindings.load(ws.path, home: home);
      expect(kb.actions['newline'], ['ctrl+j']);
      expect(kb.actions['expand_tools'], ['ctrl+e']);
      expect(kb.actions['interrupt'], ['esc']); // 默认值保留
      expect(kb.matches(const KeyEvent(KeyType.ctrlO), 'expand_tools'), isFalse);
      // 损坏文件被忽略
      File('${ws.path}/.1t-code/keybindings.json').writeAsStringSync('{bad json');
      final kb2 = await KeyBindings.load(ws.path, home: home);
      expect(kb2.actions['expand_tools'], ['ctrl+o', 'f1']);
      await tmp.delete(recursive: true);
    });
  });

  group('输入编辑器撤销', () {
    test('insert / backspace / clear 可逐步撤销', () {
      final e = InputEditor();
      e.insert('ab');
      e.insert('c');
      expect(e.text, 'abc');
      expect(e.undo(), isTrue);
      expect(e.text, 'ab');
      e.backspace();
      expect(e.text, 'a');
      expect(e.undo(), isTrue);
      expect(e.text, 'ab');
      e.clear();
      expect(e.text, '');
      expect(e.undo(), isTrue);
      expect(e.text, 'ab');
      expect(e.cursor, 2);
      e.undo();
      e.undo();
      expect(e.text, '');
      expect(e.undo(), isFalse);
    });
  });

  group('plain 线性 REPL', () {
    test('读取输入、流式输出、命令与退出', () async {
      final tmp = await Directory.systemTemp.createTemp('1t_plain_');
      final out = SinkCapture();
      final err = SinkCapture();
      final code = await runPlainRepl(
        cwd: tmp.path,
        settings: Settings(provider: 'mock', model: 'mock-1'),
        mock: MockProvider([
          const MockTurn(text: '你好，plain 模式'),
          // 每轮结束后的记忆更新（草稿 + 校对）
          const MockTurn(text: '# 项目记忆\n- 你好'),
          const MockTurn(text: '# 项目记忆\n- 你好'),
          const MockTurn(text: '第二轮'),
          const MockTurn(text: '# 项目记忆\n- 第二轮'),
          const MockTurn(text: '# 项目记忆\n- 第二轮'),
        ]),
        input: Stream.fromIterable(['你好', '/cost', '/mode', '再来', '/quit']),
        output: out.sink,
        errorOutput: err.sink,
        interactive: false,
        loadMcp: false,
      );
      final text = await out.finish();
      final errText = await err.finish();
      expect(code, 0);
      expect(text, contains('plain 模式'));
      expect(text, contains('你好，plain 模式'));
      expect(text, contains('第二轮'));
      expect(text, contains('tokens'));
      expect(text, contains('当前权限模式'));
      expect(text.contains('\x1b['), isFalse);
      expect(errText, isNot(contains('\x1b[')));
      await tmp.delete(recursive: true);
    });

    test('非交互模式下权限询问自动拒绝', () async {
      final tmp = await Directory.systemTemp.createTemp('1t_plain2_');
      final out = SinkCapture();
      final err = SinkCapture();
      await runPlainRepl(
        cwd: tmp.path,
        settings: Settings(provider: 'mock', model: 'mock-1'),
        mock: MockProvider([
          MockTurn(toolCalls: [
            (id: 'c1', name: 'Write', input: {'file_path': 'x.txt', 'content': 'x'})
          ]),
          const MockTurn(text: '没有权限'),
        ]),
        input: Stream.fromIterable(['写文件', '/quit']),
        output: out.sink,
        errorOutput: err.sink,
        interactive: false,
        loadMcp: false,
      );
      await out.finish();
      final errText = await err.finish();
      expect(File('${tmp.path}/x.txt').existsSync(), isFalse);
      expect(errText, contains('[需要确认]'));
      await tmp.delete(recursive: true);
    });
  });

  group('headless 超时', () {
    test('exec 超时返回退出码 3 并取消请求', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        await Future<void>.delayed(const Duration(seconds: 3));
        try {
          req.response.statusCode = 200;
          req.response.write('data: [DONE]\n\n');
          await req.response.close();
        } on Object {
          // 客户端已断开
        }
      });
      final tmp = await Directory.systemTemp.createTemp('1t_timeout_');
      final out = SinkCapture();
      final err = SinkCapture();
      final result = await runHeadless(
        cwd: tmp.path,
        prompt: '慢请求',
        outputFormat: 'json',
        settings: Settings(
          provider: 'openai-compatible',
          model: 'slow',
          baseUrl: 'http://127.0.0.1:${server.port}',
          maxTurns: 3,
        ),
        out: out.sink,
        err: err.sink,
        loadMcp: false,
        timeout: const Duration(milliseconds: 500),
      );
      await out.finish();
      final errText = await err.finish();
      expect(result.exitCode, 3);
      expect(result.timedOut, isTrue);
      expect(errText, contains('超时'));
      await server.close(force: true);
      await tmp.delete(recursive: true);
    }, timeout: const Timeout(Duration(seconds: 30)));
  });

  group('插件事件类型与 transcript', () {
    test('后台任务事件渲染为提示行', () {
      final m = TranscriptModel();
      m.apply(AgentEvent(1, EventTypes.taskStarted, {'id': 'bg_1', 'command': 'npm run dev'}));
      m.apply(AgentEvent(2, EventTypes.taskCompleted, {'id': 'bg_1', 'exitCode': 0, 'killed': false}));
      final lines = m.renderLines(80, Theme.noColor);
      expect(lines.join('\n'), contains('后台任务 bg_1 已启动：npm run dev'));
      expect(lines.join('\n'), contains('后台任务 bg_1 已结束（退出码 0）'));
    });
  });
}
