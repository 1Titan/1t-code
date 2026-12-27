import 'dart:convert';
import 'dart:io';

import 'package:one_t_code/one_t_code.dart';
import 'package:test/test.dart';

void main() {
  test('buildRelease：二进制、sha256、更新清单与 brew/scoop/winget 清单', () async {
    final tmp = await Directory.systemTemp.createTemp('1t_rel_');
    final win = File('${tmp.path}/win.bin')..writeAsBytesSync(utf8.encode('WINDOWS-BINARY-${'w' * 100}'));
    final lin = File('${tmp.path}/lin.bin')..writeAsBytesSync(utf8.encode('LINUX-BINARY-${'l' * 100}'));
    final mac = File('${tmp.path}/mac.bin')..writeAsBytesSync(utf8.encode('MAC-BINARY-${'m' * 100}'));
    final out = Directory('${tmp.path}/dist');
    final res = await buildRelease(
      version: '1.2.3',
      outDir: out,
      baseUrl: 'https://dl.example.com/1t/',
      notes: '测试版本',
      binaries: {'windows-x64': win, 'linux-x64': lin, 'macos-arm64': mac},
    );
    expect(res.artifacts.length, 3);
    for (final a in res.artifacts) {
      final f = File('${out.path}/${a.fileName}');
      expect(f.existsSync(), isTrue);
      expect(sha256Hex(f.readAsBytesSync()), a.sha256);
      expect(File('${f.path}.sha256').readAsStringSync().trim(), '${a.sha256}  ${a.fileName}');
      expect(a.url, 'https://dl.example.com/1t/v1.2.3/${a.fileName}');
    }

    final manifest = jsonDecode(File('${out.path}/manifest.json').readAsStringSync()) as Map<String, dynamic>;
    expect(manifest['version'], '1.2.3');
    expect(manifest['notes'], '测试版本');
    expect(manifest['sha256'], sha256Hex(win.readAsBytesSync()));
    expect(manifest['url'], 'https://dl.example.com/1t/v1.2.3/1t-windows-x64.exe');
    expect((manifest['files'] as Map).keys, containsAll(['windows-x64', 'linux-x64', 'macos-arm64']));

    final brew = File('${out.path}/homebrew/1t.rb').readAsStringSync();
    expect(brew, contains('class OneTCode < Formula'));
    expect(brew, contains('version "1.2.3"'));
    expect(brew, contains('sha256 "${sha256Hex(mac.readAsBytesSync())}"'));
    expect(brew, contains('sha256 "${sha256Hex(lin.readAsBytesSync())}"'));
    expect(brew, contains('on_macos do'));
    expect(brew, contains('on_linux do'));

    final scoop = jsonDecode(File('${out.path}/scoop/1t.json').readAsStringSync()) as Map<String, dynamic>;
    expect(scoop['version'], '1.2.3');
    expect(scoop['architecture']['64bit']['hash'], sha256Hex(win.readAsBytesSync()));
    expect(scoop['bin'], '1t.exe');

    final installer = File('${out.path}/winget/BaoCode.1tCode.installer.yaml').readAsStringSync();
    expect(installer, contains('PackageVersion: 1.2.3'));
    expect(installer, contains('InstallerSha256: ${sha256Hex(win.readAsBytesSync()).toUpperCase()}'));
    expect(installer, contains('InstallerType: portable'));
    expect(File('${out.path}/winget/BaoCode.1tCode.yaml').existsSync(), isTrue);
    expect(File('${out.path}/winget/BaoCode.1tCode.locale.en-US.yaml').readAsStringSync(), contains('PackageName: 1t-code'));

    // 发布清单可直接被 1t update 使用：启动本地服务器完成一次端到端更新
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final hostPlatform = Platform.isWindows ? 'windows-x64' : (Platform.isMacOS ? 'macos-arm64' : 'linux-x64');
    final hostArtifact = res.artifacts.firstWhere((a) => a.platform == hostPlatform);
    server.listen((req) async {
      if (req.uri.path == '/manifest.json') {
        final m = Map<String, dynamic>.of(manifest)
          ..['url'] = 'http://127.0.0.1:${server.port}/pkg'
          ..['sha256'] = hostArtifact.sha256;
        req.response.write(jsonEncode(m));
      } else if (req.uri.path == '/pkg') {
        final f = File('${out.path}/${hostArtifact.fileName}');
        req.response.add(f.readAsBytesSync());
      } else {
        req.response.statusCode = 404;
      }
      await req.response.close();
    });
    final currentExe = '${tmp.path}/current_1t';
    File(currentExe).writeAsStringSync('OLD');
    final upd = await runUpdate(
      currentVersion: '1.0.0',
      manifestUrl: 'http://127.0.0.1:${server.port}/manifest.json',
      currentExe: currentExe,
      apply: true,
    );
    expect(upd.exitCode, 0, reason: upd.message);
    expect(upd.message, contains('已更新'));
    expect(File(currentExe).readAsBytesSync(), File('${out.path}/${hostArtifact.fileName}').readAsBytesSync());
    await server.close(force: true);

    // 校验与错误分支
    expect(() => buildRelease(version: 'bad', outDir: out, binaries: {'windows-x64': win}), throwsA(isA<ConfigError>()));
    expect(() => buildRelease(version: '1.0.0', outDir: out, binaries: {}), throwsA(isA<ConfigError>()));
    expect(
        () => buildRelease(version: '1.0.0', outDir: out, binaries: {'linux-x64': File('${tmp.path}/nope')}),
        throwsA(isA<ConfigError>()));
    await tmp.delete(recursive: true);
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('更新检查、流式下载进度与进度条显示', () async {
    final payload = utf8.encode('NEW-BINARY-${'x' * 5000}');
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      if (req.uri.path == '/manifest.json') {
        req.response.write(jsonEncode({
          'version': '9.9.9',
          'url': 'http://127.0.0.1:${server.port}/pkg',
          'sha256': sha256Hex(payload),
          'notes': '测试更新',
        }));
      } else if (req.uri.path == '/pkg') {
        req.response.headers.contentLength = payload.length;
        for (var i = 0; i < payload.length; i += 700) {
          req.response.add(payload.sublist(i, i + 700 > payload.length ? payload.length : i + 700));
          await req.response.flush();
          await Future<void>.delayed(const Duration(milliseconds: 15));
        }
      } else {
        req.response.statusCode = 404;
      }
      await req.response.close();
    });
    final base = 'http://127.0.0.1:${server.port}';
    final info = await checkForUpdate(currentVersion: '0.1.0', manifestUrl: '$base/manifest.json');
    expect(info, isNotNull);
    expect(info!.version, '9.9.9');
    expect(await checkForUpdate(currentVersion: '9.9.9', manifestUrl: '$base/manifest.json'), isNull);

    final tmp = await Directory.systemTemp.createTemp('1t_upd_');
    final progress = <int>[];
    int? total;
    final file = await downloadUpdateToFile('$base/pkg', destPath: '${tmp.path}/1t-new.exe', onProgress: (received, t) {
      progress.add(received);
      total = t;
    });
    expect(File(file.path).readAsBytesSync(), payload);
    expect(progress, isNotEmpty);
    expect(progress.last, payload.length);
    expect(total, payload.length);
    await verifyUpdateFile(file.path, sha256Hex(payload));
    await expectLater(verifyUpdateFile(file.path, '0' * 64), throwsA(isA<ProviderError>()));

    // 下载并校验的新文件
    final verified = await downloadVerifiedUpdate(info, destPath: '${tmp.path}/verified.exe');
    expect(File(verified.path).existsSync(), isTrue);

    // 进度条：已知总量按百分比填充，未知总量为滚动条
    final bar = progressBar(50, 100, width: 20);
    expect(bar, contains('█' * 10));
    expect(bar, contains('░' * 10));
    expect(bar, contains(' 50%'));
    expect(progressBar(0, 0, width: 12).length, 12);
    expect(progressBar(123456, null, width: 16).length, 16);
    await server.close(force: true);
    await tmp.delete(recursive: true);
  }, timeout: const Timeout(Duration(seconds: 60)));
}
