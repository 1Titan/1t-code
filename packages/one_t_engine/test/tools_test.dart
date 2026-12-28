import 'dart:io';

import 'package:one_t_engine/one_t_engine.dart';
import 'package:test/test.dart';

void main() {
  late Directory tmp;
  late ToolRegistry reg;
  ToolContext ctx({void Function(String)? snapshot, Future<void> Function(List<TodoItem>)? setTodos}) =>
      ToolContext(cwd: tmp.path, cancel: CancelToken(), snapshot: snapshot, setTodos: setTodos);

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('1t_tools_');
    reg = buildBuiltinRegistry();
  });
  tearDown(() async {
    try {
      await tmp.delete(recursive: true);
    } on FileSystemException {
      // ignore
    }
  });

  test('Write 创建文件并创建父目录，Read 带行号分页读取', () async {
    final w = await reg['Write']!.execute({'file_path': 'a/b/hello.txt', 'content': 'l1\nl2\nl3\n'}, ctx());
    expect(w.isError, isFalse);
    expect(File('${tmp.path}/a/b/hello.txt').existsSync(), isTrue);

    final r = await reg['Read']!.execute({'file_path': 'a/b/hello.txt', 'offset': 2, 'limit': 1}, ctx());
    expect(r.isError, isFalse);
    expect(r.content, contains('2\tl2'));
    expect(r.content, isNot(contains('l1')));
    expect(r.content, contains('offset=3'));
  });

  test('Write 落盘字节与传入 content 完全一致', () async {
    for (final content in ['a\n', 'a', 'a\nb\n', 'a\nb', '', '\n', 'a\n\n']) {
      final path = '${tmp.path}/exact.txt';
      final r = await reg['Write']!.execute({'file_path': path, 'content': content}, ctx());
      expect(r.isError, isFalse, reason: 'content=$content');
      expect(File(path).readAsStringSync(), content, reason: 'content=$content');
      expect(File(path).readAsBytesSync(), content.codeUnits, reason: 'content=$content');
    }
  });

  test('Write 逐行回调进度', () async {
    final events = <Map<String, dynamic>>[];
    final ctx2 = ToolContext(
      cwd: tmp.path,
      cancel: CancelToken(),
      onProgress: (e) async => events.add(e),
    );
    final r = await reg['Write']!.execute({'file_path': 'p.txt', 'content': 'a\nb\n'}, ctx2);
    expect(r.isError, isFalse);
    expect(events.map((e) => e['line']).toList(), [1, 2]);
    expect(events.every((e) => e['total'] == 2 && e['phase'] == 'write'), isTrue);
  });

  test('Read 不存在的文件返回错误结果而不是抛异常', () async {
    final r = await reg['Read']!.execute({'file_path': 'missing.txt'}, ctx());
    expect(r.isError, isTrue);
    expect(r.content, contains('不存在'));
  });

  test('Read 参数校验：缺少必填或多余字段', () async {
    final r1 = await reg['Read']!.execute({}, ctx());
    expect(r1.isError, isTrue);
    expect(r1.content, contains('file_path'));
    final r2 = await reg['Read']!.execute({'file_path': 'x', 'bogus': 1}, ctx());
    expect(r2.isError, isTrue);
    expect(r2.content, contains('不允许'));
  });

  test('Edit 唯一匹配、不唯一报错、replace_all、写前快照回调', () async {
    File('${tmp.path}/f.txt').writeAsStringSync('foo bar foo\nbaz\n');
    final snaps = <String>[];
    final r1 = await reg['Edit']!.execute({'file_path': 'f.txt', 'old_string': 'foo', 'new_string': 'x'}, ctx(snapshot: snaps.add));
    expect(r1.isError, isTrue);
    expect(r1.content, contains('2 次'));
    expect(snaps, isEmpty);

    final r2 = await reg['Edit']!.execute({'file_path': 'f.txt', 'old_string': 'baz', 'new_string': 'qux'}, ctx(snapshot: snaps.add));
    expect(r2.isError, isFalse);
    expect(snaps.single, endsWith('f.txt'));
    expect(File('${tmp.path}/f.txt').readAsStringSync(), 'foo bar foo\nqux\n');

    final r3 = await reg['Edit']!.execute({'file_path': 'f.txt', 'old_string': 'foo', 'new_string': 'y', 'replace_all': true}, ctx());
    expect(r3.isError, isFalse);
    expect(File('${tmp.path}/f.txt').readAsStringSync(), 'y bar y\nqux\n');

    final r4 = await reg['Edit']!.execute({'file_path': 'f.txt', 'old_string': 'nope', 'new_string': 'z'}, ctx());
    expect(r4.isError, isTrue);
  });

  test('MultiEdit 原子性：任一条失败则整体不写入', () async {
    File('${tmp.path}/m.txt').writeAsStringSync('alpha beta\n');
    final snaps = <String>[];
    final bad = await reg['MultiEdit']!.execute({
      'file_path': 'm.txt',
      'edits': [
        {'old_string': 'alpha', 'new_string': 'A'},
        {'old_string': 'missing', 'new_string': 'B'},
      ],
    }, ctx(snapshot: snaps.add));
    expect(bad.isError, isTrue);
    expect(snaps, isEmpty);
    expect(File('${tmp.path}/m.txt').readAsStringSync(), 'alpha beta\n');

    final ok = await reg['MultiEdit']!.execute({
      'file_path': 'm.txt',
      'edits': [
        {'old_string': 'alpha', 'new_string': 'A'},
        {'old_string': 'beta', 'new_string': 'B'},
      ],
    }, ctx(snapshot: snaps.add));
    expect(ok.isError, isFalse);
    expect(File('${tmp.path}/m.txt').readAsStringSync(), 'A B\n');
  });

  test('Glob 支持 ** 与 * 并按修改时间排序', () async {
    Directory('${tmp.path}/lib/src').createSync(recursive: true);
    File('${tmp.path}/lib/src/a.dart').writeAsStringSync('a');
    File('${tmp.path}/lib/b.dart').writeAsStringSync('b');
    File('${tmp.path}/README.md').writeAsStringSync('r');
    final r = await reg['Glob']!.execute({'pattern': '**/*.dart'}, ctx());
    expect(r.isError, isFalse);
    expect(r.content, contains('lib/src/a.dart'));
    expect(r.content, contains('lib/b.dart'));
    expect(r.content, isNot(contains('README.md')));
    final top = await reg['Glob']!.execute({'pattern': '*.md'}, ctx());
    expect(top.content.trim(), 'README.md');
    expect(pathGlobToRegExp('lib/**/*.dart').hasMatch('lib/a.dart'), isTrue);
    expect(pathGlobToRegExp('lib/**/*.dart').hasMatch('lib/x/y/a.dart'), isTrue);
  });

  test('Grep 正则、大小写与 glob 过滤', () async {
    Directory('${tmp.path}/src').createSync();
    File('${tmp.path}/src/a.dart').writeAsStringSync('class Foo {}\nint x = 1;\n');
    File('${tmp.path}/src/b.txt').writeAsStringSync('foo bar\n');
    final r = await reg['Grep']!.execute({'pattern': 'foo', 'case_insensitive': true}, ctx());
    expect(r.content, contains('src/a.dart:1:class Foo'));
    expect(r.content, contains('src/b.txt:1:foo bar'));
    final r2 = await reg['Grep']!.execute({'pattern': 'foo', 'glob': '*.dart'}, ctx());
    expect(r2.content.trim(), 'No matches found');
    final bad = await reg['Grep']!.execute({'pattern': '(['}, ctx());
    expect(bad.isError, isTrue);
  });

  test('Bash 执行命令、返回退出码，失败时 isError', () async {
    final ok = await reg['Bash']!.execute({'command': 'echo hello_1t'}, ctx());
    expect(ok.isError, isFalse);
    expect(ok.content, contains('hello_1t'));
    expect(ok.content, contains('exit code: 0'));
    final fail = await reg['Bash']!.execute({'command': 'exit 3'}, ctx());
    expect(fail.isError, isTrue);
    expect(fail.metadata['exitCode'], 3);
  });

  test('Bash 超时终止', () async {
    final cmd = Platform.isWindows ? 'ping -n 10 127.0.0.1 > nul' : 'sleep 10';
    final r = await reg['Bash']!.execute({'command': cmd, 'timeout_ms': 1200}, ctx());
    expect(r.isError, isTrue);
    expect(r.content, contains('超时'));
  }, timeout: const Timeout(Duration(seconds: 20)));

  test('Bash 取消令牌终止命令', () async {
    final token = CancelToken();
    final cmd = Platform.isWindows ? 'ping -n 10 127.0.0.1 > nul' : 'sleep 10';
    Future.delayed(const Duration(milliseconds: 300), token.cancel);
    final r = await reg['Bash']!.execute(
        {'command': cmd},
        ToolContext(cwd: tmp.path, cancel: token));
    expect(r.isError, isTrue);
    expect(r.content, contains('已取消'));
  }, timeout: const Timeout(Duration(seconds: 20)));

  test('TodoWrite 更新清单并校验上限', () async {
    List<TodoItem>? saved;
    final r = await reg['TodoWrite']!.execute({
      'todos': [
        {'content': '写测试', 'status': 'in_progress'},
        {'content': '提交', 'status': 'pending'},
      ]
    }, ctx(setTodos: (t) async => saved = t));
    expect(saved?.length, 2);
    expect(r.content, contains('[~] 写测试'));
    final r2 = await reg['TodoWrite']!.execute({'todos': []}, ctx());
    expect(r2.isError, isFalse);
  });

  test('Skill 工具通过回调加载 skill 正文', () async {
    final r = await reg['Skill']!.execute({'name': 'demo'}, ToolContext(
      cwd: tmp.path,
      cancel: CancelToken(),
      loadSkill: (n) => n == 'demo' ? '这是 demo 的说明' : null,
    ));
    expect(r.content, contains('这是 demo 的说明'));
    final miss = await reg['Skill']!.execute({'name': 'nope'}, ctx());
    expect(miss.isError, isTrue);
  });

  test('Task 工具在无子代理能力时返回错误', () async {
    final r = await reg['Task']!.execute({'prompt': 'do'}, ctx());
    expect(r.isError, isTrue);
  });

  test('WebFetch 拒绝非法 URL 与环回地址', () async {
    final r = await reg['WebFetch']!.execute({'url': 'file:///etc/passwd'}, ctx());
    expect(r.isError, isTrue);
    final r2 = await reg['WebFetch']!.execute({'url': 'http://127.0.0.1:8080/'}, ctx());
    expect(r2.isError, isTrue);
    expect(r2.content, contains('拒绝'));
    final r3 = await reg['WebFetch']!.execute({'url': 'http://localhost/'}, ctx());
    expect(r3.isError, isTrue);
    expect(isLoopbackOrPrivateHost('192.168.1.1'), isTrue);
    expect(isLoopbackOrPrivateHost('8.8.8.8'), isFalse);
    expect(stripHtml('<html><body><h1>Hi</h1><script>x</script><p>A &amp; B</p></body></html>'), contains('Hi'));
    expect(stripHtml('<script>evil()</script>'), isNot(contains('evil')));
  });

  test('WebSearch 未配置后端时明确报错', () async {
    final reg2 = buildBuiltinRegistry(searchUrl: '');
    final old = Platform.environment['ONE_T_SEARCH_URL'];
    if (old == null) {
      final r = await reg2['WebSearch']!.execute({'query': 'dart'}, ctx());
      expect(r.isError, isTrue);
      expect(r.content, contains('未配置'));
    }
  });

  test('NotebookEdit 追加与替换 cell', () async {
    final nb = '${tmp.path}/n.ipynb';
    File(nb).writeAsStringSync('{"cells":[],"metadata":{},"nbformat":4,"nbformat_minor":5}');
    final r = await reg['NotebookEdit']!.execute({'notebook_path': 'n.ipynb', 'new_source': 'print(1)', 'cell_type': 'code'}, ctx());
    expect(r.isError, isFalse);
    final r2 = await reg['NotebookEdit']!.execute({'notebook_path': 'n.ipynb', 'cell_id': 'missing', 'new_source': 'x'}, ctx());
    expect(r2.isError, isTrue);
    expect(File(nb).readAsStringSync(), contains('print(1)'));
  });

  test('未知工具字段与类型错误被 schema 拦截', () async {
    final r = await reg['Bash']!.execute({'command': ''}, ctx());
    expect(r.isError, isTrue);
    final r2 = await reg['Grep']!.execute({'pattern': 'x', 'case_insensitive': 'yes'}, ctx());
    expect(r2.isError, isTrue);
  });
}
