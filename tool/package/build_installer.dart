import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:one_t_code/one_t_code.dart';

/// 把编译好的 1t.exe 作为负载追加到安装程序末尾（自解压安装程序），
/// 并生成仓库根目录的 manifest.json（供自动更新检查；指向最新 Release 的 1t-setup.exe）。
///
/// 用法：
///   dart run tool/package/build_installer.dart \
///     --binary build/1t.exe --installer build/1t-setup-base.exe \
///     --out dist/1t-setup.exe --version 0.2.0 --notes "..." [--manifest manifest.json]
Future<void> main(List<String> argv) async {
  var binary = 'build/1t.exe';
  var installer = 'build/1t-setup-base.exe';
  var out = 'dist/1t-setup.exe';
  var version = appVersion;
  var notes = '';
  String? manifestPath = 'manifest.json';
  const baseUrl = 'https://github.com/1Titan/1t-code/releases/latest/download';
  for (var i = 0; i < argv.length; i++) {
    String next() => i + 1 < argv.length ? argv[++i] : '';
    switch (argv[i]) {
      case '--binary':
        binary = next();
      case '--installer':
        installer = next();
      case '--out':
        out = next();
      case '--version':
        version = next();
      case '--notes':
        notes = next();
      case '--manifest':
        manifestPath = next();
      default:
        stderr.writeln('未知参数：${argv[i]}');
        exit(64);
    }
  }
  final binFile = File(binary);
  final installerFile = File(installer);
  if (!await binFile.exists()) {
    stderr.writeln('未找到 1t.exe：$binary');
    exit(1);
  }
  if (!await installerFile.exists()) {
    stderr.writeln('未找到安装程序基座：$installer（先 dart compile exe tool/installer/installer.dart -o $installer）');
    exit(1);
  }
  final payload = await binFile.readAsBytes();
  final base = await installerFile.readAsBytes();
  final builder = BytesBuilder(copy: false)
    ..add(base)
    ..add(payload)
    ..add(const [0x31, 0x54, 0x53, 0x45, 0x54, 0x55, 0x50, 0x31]); // "1TSETUP1"
  final lenBytes = ByteData(8)..setUint64(0, payload.length, Endian.little);
  builder.add(lenBytes.buffer.asUint8List());
  final bytes = builder.takeBytes();
  final outFile = File(out);
  await outFile.parent.create(recursive: true);
  await outFile.writeAsBytes(bytes, flush: true);
  final hash = sha256Hex(bytes);
  stdout.writeln('已生成自解压安装程序：$out（${(bytes.length / 1024 / 1024).toStringAsFixed(1)} MB，sha256=${hash.substring(0, 16)}…）');

  if (manifestPath != null && manifestPath.trim().isNotEmpty) {
    final manifest = {
      'version': version,
      'notes': notes,
      'url': '$baseUrl/1t-setup.exe',
      'sha256': hash,
      'files': {
        'windows-x64': {
          'platform': 'windows-x64',
          'file': '1t-setup.exe',
          'size': bytes.length,
          'sha256': hash,
          'url': '$baseUrl/1t-setup.exe',
        }
      },
    };
    final mf = File(manifestPath);
    await mf.writeAsString('${const JsonEncoder.withIndent('  ').convert(manifest)}\n');
    stdout.writeln('已更新更新清单：${mf.path}');
  }
}
